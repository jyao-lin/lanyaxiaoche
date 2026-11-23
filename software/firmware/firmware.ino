// ============================================================
//  26 秋蓝牙小车 · 固件主程序
//  平台：STM32F103C8T6 + STM32duino（Arduino core for STM32）
//  控制周期 100 Hz / 遥测 10 Hz / 断连 300 ms 自动停车
//  作者：单人参赛（结构、硬件、固件、App 全部独立完成）
// ============================================================

#include <Arduino.h>
#include "config.h"
#include "motors.h"
#include "link.h"

// 蓝牙串口：显式绑定 RX/TX，避免依赖核心默认映射
HardwareSerial BleSerial(PIN_BLE_RX, PIN_BLE_TX);

// ---------------- 运行状态 ----------------
enum Mode { M_IDLE, M_RUN, M_REC_BACK, M_REC_SPIN };

static Mode     g_mode        = M_IDLE;
static uint32_t g_tModeStart  = 0;

static float    g_trim        = PARAM_TRIM;     // 方向偏置（可在 App 在线调）
static float    g_outL        = 0.0f;
static float    g_outR        = 0.0f;

static float    g_cmdThr      = 0.0f;           // −1..1
static float    g_cmdSteer    = 0.0f;           // −1..1
static uint8_t  g_cmdFlags    = 0;

static float    g_vbat        = 0.0f;
static bool     g_lowWarn     = false;          // 已报警
static bool     g_haveFrame   = false;          // 曾经收到过指令
static bool     g_wasAlive    = false;          // 上一拍是否在线（用于连接提示音）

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

static void beep(uint16_t ms) {
  digitalWrite(PIN_BUZZ, HIGH);
  tBeep = millis() + ms;
}

// ---------------- 电池采样 ----------------
static void readBattery() {
  uint32_t acc = 0;
  for (uint8_t i = 0; i < 8; i++) acc += analogRead(PIN_VSENSE);
  float adc = acc / 8.0f;
  float v = (adc / 4095.0f) * VBAT_ADC_REF * VBAT_DIV_RATIO;
  // 一阶滤波，避免电机启停时读数抖动
  g_vbat = (g_vbat <= 0.0f) ? v : (g_vbat * 0.8f + v * 0.2f);
}

// ---------------- 在线调参 ----------------
static void handleOnlineParam() {
  if (!link_paramPending) return;
  link_paramPending = false;

  uint8_t id = link_paramId;
  int8_t  raw = link_paramVal;
  float   val = raw / 100.0f;      // −1.00 .. +1.00

  switch (id) {
    case 1: g_trim = clampf(raw / 1000.0f, -0.15f, 0.15f); break;  // 方向偏置
    case 2: /* RAMP 固定为编译期常量，见 config.h */ break;
    default: break;
  }
  link_sendAck(id, (uint8_t)(int8_t)raw);
  (void)val;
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

// ---------------- 控制主逻辑（10 ms 一次）----------------
static void controlStep(uint32_t now) {
  // 1) 断连判断
  bool alive = g_haveFrame && (now - link_lastFrameMs() <= PARAM_FAILSAFE_MS);
  if (!alive && g_mode != M_IDLE) {
    g_mode = M_IDLE;          // 断连立刻退出一切动作（含脱困）
  }
  if (alive && !g_wasAlive) {
    beep(80);                 // 连接建立提示音
  }
  g_wasAlive = alive;

  if (g_mode == M_IDLE && alive && (fabsf(g_cmdThr) > PARAM_STOP_DEAD ||
                                    fabsf(g_cmdSteer) > PARAM_STOP_DEAD)) {
    g_mode = M_RUN;
  }

  // 2) 脱困请求
  if (g_recRequest) {
    g_recRequest = false;
    if (alive && g_mode != M_REC_BACK && g_mode != M_REC_SPIN) {
      g_mode = M_REC_BACK;
      g_tModeStart = now;
      beep(30);
    }
  }
  if (g_mode == M_REC_BACK || g_mode == M_REC_SPIN) {
    runRecover(now);
    motors_write(g_outL, g_outR);
    return;                   // 脱困期间忽略摇杆
  }

  // 3) 目标值
  float t = 0.0f, s = 0.0f;
  if (alive && !(g_cmdFlags & FLAG_BRAKE)) {
    t = clampf((float)g_cmdThr / 100.0f, -1.0f, 1.0f);
    s = clampf((float)g_cmdSteer / 100.0f, -1.0f, 1.0f);
  }

  // 4) 低压降额 / 切断
  if (g_vbat > 0.5f) {
    if (g_vbat < VBAT_CUTOFF) {
      t = 0.0f; s = 0.0f;                       // 保护电池优先
    } else if (g_vbat < VBAT_LOW_LIMIT) {
      t *= VBAT_LOW_GAIN;
      if (!g_lowWarn) { g_lowWarn = true; beep(300); }
    } else if (g_vbat > VBAT_LOW_WARN) {
      g_lowWarn = false;
    }
  }

  // 5) 转向处理：非线性 + 限幅 + 偏置
  float sSigned = (s >= 0.0f) ? 1.0f : -1.0f;
  s = sSigned * powf(fabsf(s), PARAM_STEER_EXP) * PARAM_STEER_MAX + g_trim;
  s = clampf(s, -PARAM_STEER_MAX, PARAM_STEER_MAX);

  // 6) 差速混控（t=0 时纯原地转，用于脱困/掉头）
  float tL = t + s;
  float tR = t - s;

  // 7) 死区补偿：越过电机启动阈值，否则"推一点不动"
  if (fabsf(tL) > PARAM_STOP_DEAD)
    tL = ((tL > 0) ? 1.0f : -1.0f) * (PARAM_DEADBAND + (1.0f - PARAM_DEADBAND) * fabsf(tL));
  else
    tL = 0.0f;

  if (fabsf(tR) > PARAM_STOP_DEAD)
    tR = ((tR > 0) ? 1.0f : -1.0f) * (PARAM_DEADBAND + (1.0f - PARAM_DEADBAND) * fabsf(tR));
  else
    tR = 0.0f;

  tL = clampf(tL, -1.0f, 1.0f);
  tR = clampf(tR, -1.0f, 1.0f);

  // 8) 斜坡限幅：所有突变都变成渐变（防打滑、防电流冲击复位）
  g_outL = approach(g_outL, tL, PARAM_RAMP);
  g_outR = approach(g_outR, tR, PARAM_RAMP);

  motors_write(g_outL, g_outR);
}

// ---------------- 状态指示 ----------------
static void updateIndicators(uint32_t now) {
  bool alive = g_haveFrame && (now - link_lastFrameMs() <= PARAM_FAILSAFE_MS);

  if (g_mode == M_REC_BACK || g_mode == M_REC_SPIN) {
    digitalWrite(PIN_LED, ((now / 100) % 2) ? HIGH : LOW);     // 快闪：脱困中
  } else if (g_lowWarn) {
    digitalWrite(PIN_LED, ((now / 500) % 2) ? HIGH : LOW);     // 慢闪：低压
  } else if (alive) {
    digitalWrite(PIN_LED, HIGH);                               // 常亮：在线
  } else {
    digitalWrite(PIN_LED, LOW);                                // 灭：待机
  }

  if (tBeep && (int32_t)(now - tBeep) >= 0) {
    digitalWrite(PIN_BUZZ, LOW);
    tBeep = 0;
  }
}

// ---------------- 遥测 ----------------
static void sendTelemetry() {
  uint8_t state = 0;
  if (g_haveFrame && (millis() - link_lastFrameMs() <= PARAM_FAILSAFE_MS)) state |= 0x01; // 在线
  if (g_lowWarn) state |= 0x02;                                                          // 低压
  if (g_mode == M_REC_BACK || g_mode == M_REC_SPIN) state |= 0x04;                       // 脱困中

  uint16_t mv = (g_vbat > 0.5f) ? (uint16_t)(g_vbat * 1000.0f + 0.5f) : 0;
  link_sendTelemetry(mv, (uint8_t)link_lossPercent(), state);
}

// ============================================================
void setup() {
  pinMode(PIN_BUZZ, OUTPUT);  digitalWrite(PIN_BUZZ, LOW);
  pinMode(PIN_LED,  OUTPUT);  digitalWrite(PIN_LED,  LOW);
  pinMode(PIN_KEY,  INPUT_PULLUP);

  analogReadResolution(12);

  motors_begin();          // 先让电机处于确定状态（全停）
  motors_stop();
  link_begin();

  beep(150);               // 上电提示
  g_vbat = 0.0f;
  uint32_t now = millis();
  tCtrl = tTele = tAdc = now;
}

void loop() {
  uint32_t now = millis();

  // 串口接收（非阻塞，随时喂状态机）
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

  // 板载急停键：按下立刻清目标（不改变已建立的连接）
  if (digitalRead(PIN_KEY) == LOW) {
    g_cmdThr = 0.0f;
    g_cmdSteer = 0.0f;
  }

  if (now - tCtrl >= CTRL_DT_MS) { tCtrl += CTRL_DT_MS; controlStep(now); }
  if (now - tAdc  >= ADC_DT_MS)  { tAdc  += ADC_DT_MS;  readBattery(); }
  if (now - tTele >= TELE_DT_MS) { tTele += TELE_DT_MS; sendTelemetry(); }

  updateIndicators(now);
}
