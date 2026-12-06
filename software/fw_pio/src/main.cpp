// ============================================================
//  26 秋蓝牙小车 · 固件主程序
//  平台：STM32F103C8T6 + STM32duino
//  硬件：自绘 PCB v1（PCB1.epcb2），10 元件零新增方案
//  控制 100 Hz / 遥测 10 Hz / 断连 300 ms 立即停车
//
//  ⚠️ 本板没有蜂鸣器/LED/按键/晶振/电压采样，
//     所有相关代码由 config.h 里的 HW_HAS_* 开关控制，默认不编译。
// ============================================================

#include <Arduino.h>
#include "config.h"
#include "motors.h"
#include "link.h"

// 蓝牙串口：显式绑定 RX/TX（PB11=RX, PB10=TX → USART3）
// BleSerial 定义见 config.h（core 3.x 下 = Serial1）
// ---------------- 运行状态 ----------------
enum Mode { M_IDLE, M_RUN, M_REC_BACK, M_REC_SPIN };

static Mode     g_mode        = M_IDLE;
static uint32_t g_tModeStart  = 0;

static float    g_trim        = PARAM_TRIM;
static float    g_outL        = 0.0f;
static float    g_outR        = 0.0f;

static float    g_cmdThr      = 0.0f;           // −1..1
static float    g_cmdSteer    = 0.0f;           // −1..1
static uint8_t  g_cmdFlags    = 0;

static float    g_vbat        = 0.0f;
static bool     g_lowWarn     = false;
static bool     g_haveFrame   = false;
static bool     g_wasAlive    = false;
static uint32_t g_armUntil    = 0;              // 首次连上后的静默期

static bool     g_recRequest  = false;

static uint32_t tCtrl = 0, tTele = 0, tAdc = 0, tBeep = 0;

// ---------------- 工具函数 ----------------
static inline float clampf(float v, float lo, float hi) {
  return v < lo ? lo : (v > hi ? hi : v);
}

static inline float approach(float cur, float target, float step) {
  float d = target - cur;
  if (d >  step) d =  step;
  if (d < -step) d = -step;
  return cur + d;
}

// ---------------- 提示音（本板无蜂鸣器，空实现）----------------
#if HW_HAS_BUZZER
static void beep(uint16_t ms) {
  digitalWrite(PIN_BUZZ, HIGH);
  tBeep = millis() + ms;
}
#else
static inline void beep(uint16_t) {}
#endif

// ---------------- 上电自检（本板没有蜂鸣器，只能靠 PC13 灯）----------------
static void bootBlink(uint8_t n) {
#if HW_HAS_LED
  for (uint8_t i = 0; i < n; i++) {
    digitalWrite(PIN_LED, LED_ON);  delay(120);
    digitalWrite(PIN_LED, LED_OFF); delay(120);
  }
#else
  (void)n;
#endif
}

// ---------------- 电池采样 ----------------
static void readBattery() {
#if VBAT_SENSE_ENABLE
  uint32_t acc = 0;
  for (uint8_t i = 0; i < 8; i++) acc += analogRead(PIN_VSENSE);
  float adc = acc / 8.0f;
  float v = (adc / 4095.0f) * VBAT_ADC_REF * VBAT_DIV_RATIO;
  g_vbat = (g_vbat <= 0.0f) ? v : (g_vbat * 0.8f + v * 0.2f);
#else
  g_vbat = 0.0f;   // 无分压：置 0，低压保护整段跳过
#endif
}

// ---------------- 在线调参 ----------------
static void handleOnlineParam() {
  if (!link_paramPending) return;
  link_paramPending = false;

  uint8_t id = link_paramId;
  int8_t  raw = link_paramVal;

  switch (id) {
    case 1: g_trim = clampf(raw / 1000.0f, -0.15f, 0.15f); break;  // 方向偏置
    default: break;
  }
  link_sendAck(id, raw);
}

// ---------------- 脱困状态机（防 7 秒罚时）----------------
static void runRecover(uint32_t now) {
  switch (g_mode) {
    case M_REC_BACK:
      g_outL = -REC_BACK_PWR;
      g_outR = -REC_BACK_PWR;
      if (now - g_tModeStart > REC_BACK_MS) {
        g_mode = M_REC_SPIN;
        g_tModeStart = now;
        beep(40);
      }
      break;

    case M_REC_SPIN:
      // 左轮反转、右轮正转 = 原地左转，最容易从墙角脱出
      g_outL = -REC_SPIN_PWR;
      g_outR =  REC_SPIN_PWR;
      if (now - g_tModeStart > REC_SPIN_MS) {
        g_mode = M_RUN;
        g_outL = g_outR = 0.0f;
        beep(60);
      }
      break;

    default:
      break;
  }
}

// ---------------- 急停：立刻切断输出 ----------------
static void hardStop() {
  g_outL = g_outR = 0.0f;
  g_cmdThr = g_cmdSteer = 0.0f;
  g_mode = M_IDLE;
  motors_stop();
}

// ---------------- 控制主逻辑（10 ms 一次）----------------
static void controlStep(uint32_t now) {
  // 1) 断连判断
  bool alive = g_haveFrame && (now - link_lastFrameMs() <= PARAM_FAILSAFE_MS);

  if (!alive && g_mode != M_IDLE) {
    hardStop();               // 断连 = 立刻停，不走斜坡（斜坡会多滑 100ms）
  }
  if (alive && !g_wasAlive) {
    g_armUntil = now + PARAM_ARM_MS;   // 刚连上：先静默 300ms，防上电窜车
    beep(80);
  }
  g_wasAlive = alive;

  // 2) 静默期内不响应油门
  bool armed = alive && (int32_t)(now - g_armUntil) >= 0;

  if (g_mode == M_IDLE && armed && (fabsf(g_cmdThr) > PARAM_STOP_DEAD ||
                                    fabsf(g_cmdSteer) > PARAM_STOP_DEAD)) {
    g_mode = M_RUN;
  }

  // 3) 脱困请求（优先于摇杆，脱困期间忽略输入）
  if (g_recRequest) {
    g_recRequest = false;
    if (armed && g_mode != M_REC_BACK && g_mode != M_REC_SPIN) {
      g_mode = M_REC_BACK;
      g_tModeStart = now;
      beep(30);
    }
  }
  if (g_mode == M_REC_BACK || g_mode == M_REC_SPIN) {
    runRecover(now);
    motors_write(g_outL, g_outR);
    return;
  }

  // 4) 目标值
  //    注意 PARAM_BRAKE_EN=0 时完全不看 flags bit0：
  //    手机端只要把 flags 发成 1 就会被当成"按了刹车"，表现就是
  //    "灯亮（收到帧）但车不走"。断连保护已能停车，这里直接不看 bit0。
  float t = 0.0f, s = 0.0f;
  if (armed && !(PARAM_BRAKE_EN && (g_cmdFlags & FLAG_BRAKE))) {
    t = clampf(g_cmdThr / 100.0f, -1.0f, 1.0f);
    s = clampf(g_cmdSteer / 100.0f, -1.0f, 1.0f);
  }

  // 5) 低压降额 / 切断（本板 VBAT_SENSE_ENABLE=0 时 g_vbat 恒为 0，整段不执行）
  if (g_vbat > 0.5f) {
    if (g_vbat < VBAT_CUTOFF) {
      t = 0.0f; s = 0.0f;
    } else if (g_vbat < VBAT_LOW_LIMIT) {
      t *= VBAT_LOW_GAIN;
      if (!g_lowWarn) { g_lowWarn = true; beep(300); }
    } else if (g_vbat > VBAT_LOW_WARN) {
      g_lowWarn = false;
    }
  }

  // 6) 转向：非线性 + 限幅 + 偏置
  float sSigned = (s >= 0.0f) ? 1.0f : -1.0f;
  s = sSigned * powf(fabsf(s), PARAM_STEER_EXP) * PARAM_STEER_MAX + g_trim;
  s = clampf(s, -PARAM_STEER_MAX, PARAM_STEER_MAX);

  // 7) 差速混控（t=0 时纯原地转）
  float tL = t + s;
  float tR = t - s;

  // 8) 死区补偿：越过电机启动阈值，否则"推一点不动"
  if (fabsf(tL) > PARAM_STOP_DEAD)
    tL = ((tL > 0) ? 1.0f : -1.0f) * (PARAM_DEADBAND + (1.0f - PARAM_DEADBAND) * fabsf(tL));
  else
    tL = 0.0f;

  if (fabsf(tR) > PARAM_STOP_DEAD)
    tR = ((tR > 0) ? 1.0f : -1.0f) * (PARAM_DEADBAND + (1.0f - PARAM_DEADBAND) * fabsf(tR));
  else
    tR = 0.0f;

  tL = clampf(tL, -PARAM_OUT_MAX, PARAM_OUT_MAX);
  tR = clampf(tR, -PARAM_OUT_MAX, PARAM_OUT_MAX);

  // 8.5) 轮速下限：行驶中任一侧都不许被转向压到 0，更不许倒转。
  //      方向跟着油门走，所以前进时是 +PARAM_MIN_WHEEL，倒车时是 -PARAM_MIN_WHEEL。
  //      原地转（油门≈0）不受这条限制，左右照常一正一反。
  //      转弯半径就靠 PARAM_MIN_WHEEL 这个数连续调。
  if (fabsf(t) > PARAM_STOP_DEAD) {
    if (t > 0.0f) {
      if (tL < PARAM_MIN_WHEEL) tL = PARAM_MIN_WHEEL;
      if (tR < PARAM_MIN_WHEEL) tR = PARAM_MIN_WHEEL;
    } else {
      if (tL > -PARAM_MIN_WHEEL) tL = -PARAM_MIN_WHEEL;
      if (tR > -PARAM_MIN_WHEEL) tR = -PARAM_MIN_WHEEL;
    }
  }

  // 9) 斜坡限幅：突变变渐变（防打滑、防电流冲击复位）
  //    注意：断连时走的是 hardStop()，不经过这里，保证"松手即停"
  g_outL = approach(g_outL, tL, PARAM_RAMP);
  g_outR = approach(g_outR, tR, PARAM_RAMP);

  motors_write(g_outL, g_outR);
}

// ---------------- 状态指示（本板无 LED，空实现）----------------
static void updateIndicators(uint32_t now) {
#if HW_HAS_LED
  // PC13 四态诊断灯（本板唯一的反馈，务必记住这四条）：
  //   常亮        = 正在给马达输出  → 电到了轮子
  //   灭          = 收到合法帧但输出为 0 → 指令内容是 S / 油门 0
  //   双闪(哒-哒) = 收到字节，但一帧都没解析出来 → 波特率不对或内容不对
  //   1 Hz 慢闪   = 一个字节都没收到  → 蓝牙链路问题
  //   10 Hz 快闪  = 脱困中
  bool alive = g_haveFrame && (now - link_lastFrameMs() <= PARAM_FAILSAFE_MS);
  float outAbs = fabsf(g_outL) + fabsf(g_outR);
  uint32_t rawMs = link_lastRawByteMs();
  bool rawRecent = (rawMs != 0) && (now - rawMs <= 800);

  if (g_mode == M_REC_BACK || g_mode == M_REC_SPIN) {
    digitalWrite(PIN_LED, ((now / 50) % 2) ? LED_ON : LED_OFF);
  } else if (g_lowWarn) {
    digitalWrite(PIN_LED, ((now / 500) % 2) ? LED_ON : LED_OFF);
  } else if (outAbs > 0.05f) {
    digitalWrite(PIN_LED, LED_ON);          // 有输出
  } else if (alive) {
    digitalWrite(PIN_LED, LED_OFF);         // 有帧、无输出
  } else if (rawRecent) {
    // 有字节但没有一个能解析：哒-哒……停……哒-哒
    uint16_t ph = (uint16_t)(now % 700);
    digitalWrite(PIN_LED, ((ph < 90) || (ph >= 240 && ph < 330)) ? LED_ON : LED_OFF);
  } else {
    digitalWrite(PIN_LED, ((now / 500) % 2) ? LED_ON : LED_OFF);   // 无帧
  }
#endif
#if HW_HAS_BUZZER
  if (tBeep && (int32_t)(now - tBeep) >= 0) {
    digitalWrite(PIN_BUZZ, LOW);
    tBeep = 0;
  }
#endif
  (void)now;
}

// ---------------- 遥测 ----------------
static void sendTelemetry() {
  uint8_t state = 0;
  if (g_haveFrame && (millis() - link_lastFrameMs() <= PARAM_FAILSAFE_MS)) state |= 0x01; // 在线
  if (g_lowWarn) state |= 0x02;                                                          // 低压
  if (g_mode == M_REC_BACK || g_mode == M_REC_SPIN) state |= 0x04;                       // 脱困中
  if (g_mode == M_IDLE) state |= 0x08;                                                   // 静止

  uint16_t mv = (g_vbat > 0.5f) ? (uint16_t)(g_vbat * 1000.0f + 0.5f) : 0;
  link_sendTelemetry(mv, (uint8_t)link_lossPercent(), state);
}

// ============================================================
void setup() {
#if HW_HAS_BUZZER
  pinMode(PIN_BUZZ, OUTPUT);  digitalWrite(PIN_BUZZ, LOW);
#endif
#if HW_HAS_LED
  pinMode(PIN_LED,  OUTPUT);  digitalWrite(PIN_LED,  LED_OFF);
#endif
#if HW_HAS_KEY
  pinMode(PIN_KEY,  INPUT_PULLUP);
#endif

  analogReadResolution(12);

  motors_begin();          // 先让电机处于确定状态（全停）
  motors_stop();
  link_begin();

  bootBlink(3);            // 上电快闪 3 下 = 程序跑起来了（本板唯一的可视反馈）
  beep(150);

#if BOOT_KICK
  // 上电自检：两个轮子朝前抽一下
  //   抽了 → 电池→PPTC→PMOS→VM→TB6612→马达 整条链是通的
  //   不抽 → 逻辑靠 ST-Link/USB 供电、VM 没电（电池没插或没开开关）
  delay(250);
  motors_write(BOOT_KICK_PWR, BOOT_KICK_PWR);
  delay(BOOT_KICK_MS);
  motors_stop();
#endif

  g_vbat = 0.0f;
  uint32_t now = millis();
  tCtrl = tTele = tAdc = now;
}

void loop() {
  uint32_t now = millis();

  // 串口接收（非阻塞）
  link_poll();

  // 指令更新
  Cmd c;
  while (link_takeCmd(&c)) {
    g_cmdThr   = (float)c.throttle;
    g_cmdSteer = (float)c.steer;
    g_cmdFlags = c.flags;
    g_haveFrame = true;
    if (c.flags & FLAG_RECOVER) g_recRequest = true;
  }

  handleOnlineParam();

  // 诊断查询：手机/串口助手发 '?' → 回一帧 Q,油门,转向,flags,左输出,右输出
  //   用例：车里不走时发个 '?'，看看到底是"帧没到"还是"到了但油门是 0"
  if (link_diagPending) {
    link_diagPending = false;
    char qbuf[56];
    int n = snprintf(qbuf, sizeof(qbuf), "Q,%d,%d,%u,%d,%d\n",
                     (int)g_cmdThr, (int)g_cmdSteer, (unsigned)g_cmdFlags,
                     (int)(g_outL * 100.0f), (int)(g_outR * 100.0f));
    if (n > 0) BleSerial.write((const uint8_t *)qbuf, (uint8_t)n);
  }

#if HW_HAS_KEY
  // 板载急停键：按住就清目标
  if (digitalRead(PIN_KEY) == LOW) {
    g_cmdThr = 0.0f;
    g_cmdSteer = 0.0f;
  }
#endif

  if (now - tCtrl >= CTRL_DT_MS) { tCtrl += CTRL_DT_MS; controlStep(now); }
  if (now - tAdc  >= ADC_DT_MS)  { tAdc  += ADC_DT_MS;  readBattery(); }
  if (now - tTele >= TELE_DT_MS) { tTele += TELE_DT_MS; sendTelemetry(); }

  updateIndicators(now);
}
