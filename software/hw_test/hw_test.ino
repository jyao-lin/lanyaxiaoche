// ============================================================
//  hw_test.ino —— 硬件上电自检（烧进板子跑一次，确认接线）
//
//  用途：在刷正式固件之前，逐项验证
//    ① 板子活着（PC13 灯闪）
//    ② 左轮 / 右轮 各自正反转
//    ③ 两轮同向、原地转向
//    ④ 蓝牙能收到字符
//
//  用法：
//    1. 只接电池，不插模块 → 先量 +5V 测试点 = 5.0V
//    2. 插核心板 + 驱动模块，接电机 → 烧这个程序
//    3. 看灯闪 5 下 → 自动跑一遍动作序列 → 然后进蓝牙测试
//    4. 手机连 HC-05，发 F/B/L/R/S，车应响应
//
//  引脚依据：核心板丝印 + PCB 插座网表（与 config.h 完全一致）
// ============================================================

#include <Arduino.h>

// ---- 引脚（与正式固件 config.h 一致）----
#define M_L_PWM   PA8      // PWMA，TIM1_CH1
#define M_L_IN1   PB13     // AIN1
#define M_L_IN2   PB12     // AIN2
#define M_R_PWM   PA11     // PWMB，TIM1_CH4
#define M_R_IN1   PB14     // BIN1
#define M_R_IN2   PB15     // BIN2

#define PIN_BLE_TX  PA9    // USART1_TX → 蓝牙 RXD
#define PIN_BLE_RX  PA10   // USART1_RX ← 蓝牙 TXD
#define BLE_BAUD    115200

#define PIN_LED   PC13     // 核心板蓝灯，低电平点亮
#define LED_ON    LOW
#define LED_OFF   HIGH

#define PWM_FREQ  20000

HardwareSerial BleSerial(PIN_BLE_RX, PIN_BLE_TX);

// ---------------- 电机 ----------------
static void setCh(uint8_t pwm, uint8_t in1, uint8_t in2, float v) {
  if (fabsf(v) < 0.02f) {
    digitalWrite(in1, LOW); digitalWrite(in2, LOW);
    analogWrite(pwm, 0);
    return;
  }
  bool fwd = (v > 0);
  digitalWrite(in1, fwd ? HIGH : LOW);
  digitalWrite(in2, fwd ? LOW : HIGH);
  int duty = (int)(fabsf(v) * 255.0f);
  analogWrite(pwm, duty > 255 ? 255 : duty);
}

static void drive(float l, float r) {
  setCh(M_L_PWM, M_L_IN1, M_L_IN2, l);
  setCh(M_R_PWM, M_R_IN1, M_R_IN2, r);
}

static void stopMotors() {
  analogWrite(M_L_PWM, 0); analogWrite(M_R_PWM, 0);
  digitalWrite(M_L_IN1, LOW); digitalWrite(M_L_IN2, LOW);
  digitalWrite(M_R_IN1, LOW); digitalWrite(M_R_IN2, LOW);
}

static void blink(uint8_t n, uint16_t ms = 150) {
  for (uint8_t i = 0; i < n; i++) {
    digitalWrite(PIN_LED, LED_ON);  delay(ms);
    digitalWrite(PIN_LED, LED_OFF); delay(ms);
  }
}

// ---------------- 单项测试 ----------------
static void step(const char *name, float l, float r, uint16_t ms) {
  BleSerial.print("STEP,"); BleSerial.println(name);
  drive(l, r);
  delay(ms);
  stopMotors();
  delay(400);
}

void setup() {
  pinMode(PIN_LED, OUTPUT); digitalWrite(PIN_LED, LED_OFF);

  pinMode(M_L_IN1, OUTPUT); pinMode(M_L_IN2, OUTPUT);
  pinMode(M_R_IN1, OUTPUT); pinMode(M_R_IN2, OUTPUT);
  stopMotors();

  analogWriteResolution(8);
  analogWriteFrequency(M_L_PWM, PWM_FREQ);
  analogWriteFrequency(M_R_PWM, PWM_FREQ);
  analogWrite(M_L_PWM, 0); analogWrite(M_R_PWM, 0);

  BleSerial.begin(BLE_BAUD);

  // ① 板子活着：闪 5 下
  blink(5, 180);
  delay(500);

  // ② 自动动作序列
  step("L_FWD",  0.55f,  0.0f,  1500);   // 左轮正转
  step("L_REV", -0.55f,  0.0f,  1500);   // 左轮反转
  step("R_FWD",  0.0f,   0.55f, 1500);   // 右轮正转
  step("R_REV",  0.0f,  -0.55f, 1500);   // 右轮反转
  step("BOTH_F", 0.55f,  0.55f, 2000);   // 两轮同向
  step("SPIN_L",-0.5f,   0.5f,  1500);   // 原地左转
  step("SPIN_R", 0.5f,  -0.5f,  1500);   // 原地右转
  step("DONE",   0.0f,   0.0f,  10);

  // ③ 进蓝牙手动测试
  BleSerial.println("READY,BLE_OK");
  blink(3, 80);
}

void loop() {
  static uint32_t lastRx = 0;
  static bool haveCmd = false;

  while (BleSerial.available() > 0) {
    char c = (char)BleSerial.read();
    lastRx = millis();
    haveCmd = true;

    // 回显：手机上能看到自己发的字符，证明双向通
    BleSerial.print("ECHO,");
    BleSerial.println(c);

    switch (c) {
      case 'F': case 'f': drive( 0.55f,  0.55f); break;
      case 'B': case 'b': drive(-0.55f, -0.55f); break;
      case 'L': case 'l': drive(-0.45f,  0.45f); break;
      case 'R': case 'r': drive( 0.45f, -0.45f); break;
      case 'S': case 's': stopMotors(); break;
      default: break;
    }
  }

  // 1 秒没收到指令就停车（安全）
  if (haveCmd && (millis() - lastRx > 1000)) {
    stopMotors();
    haveCmd = false;
    digitalWrite(PIN_LED, ((millis() / 300) % 2) ? LED_ON : LED_OFF);
  }
}
