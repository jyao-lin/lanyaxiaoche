#include "motors.h"
#include "config.h"

// 两驱：TB6612 的 A 路驱动左轮、B 路驱动右轮。
// 每个通道：in1=1,in2=0 正转；in1=0,in2=1 反转。
//           两者都 0 = 滑行（高阻）；两者都 1 = 抱死（短路制动）。
// 用哪一种由 config.h 的 PARAM_IDLE_BRAKE 决定。
static inline void setChannel(uint8_t pwmPin, uint8_t in1, uint8_t in2, float v) {
  float a = fabsf(v);
  if (a < 0.01f) {
#if PARAM_IDLE_BRAKE
    // 抱死：两个 IN 都拉高，输出被短路到地，轮子立刻停住不乱转
    digitalWrite(in1, HIGH);
    digitalWrite(in2, HIGH);
#else
    // 滑行：两个 IN 都拉低，输出高阻，靠惯性溜
    digitalWrite(in1, LOW);
    digitalWrite(in2, LOW);
#endif
    analogWrite(pwmPin, 0);
    return;
  }
  bool fwd = (v > 0.0f);
  digitalWrite(in1, fwd ? HIGH : LOW);
  digitalWrite(in2, fwd ? LOW : HIGH);

  uint16_t duty = (uint16_t)(a * 255.0f + 0.5f);
  if (duty > 255) duty = 255;
  analogWrite(pwmPin, duty);
}

void motors_begin() {
  const uint8_t outs[] = {M_L_IN1, M_L_IN2, M_R_IN1, M_R_IN2};
  for (uint8_t i = 0; i < sizeof(outs); i++) {
    pinMode(outs[i], OUTPUT);
    digitalWrite(outs[i], LOW);
  }

  analogWriteResolution(PWM_BITS);
  analogWriteFrequency(PWM_FREQ);   // core 3.x：全局频率，不再按引脚
  analogWrite(M_L_PWM, 0);
  analogWrite(M_R_PWM, 0);
}

void motors_write(float left, float right) {
#if L_INVERT
  left = -left;
#endif
#if R_INVERT
  right = -right;
#endif

  left  = constrain(left,  -1.0f, 1.0f);
  right = constrain(right, -1.0f, 1.0f);

  setChannel(M_L_PWM, M_L_IN1, M_L_IN2, left);
  setChannel(M_R_PWM, M_R_IN1, M_R_IN2, right);
}

void motors_stop() {
  analogWrite(M_L_PWM, 0);
  analogWrite(M_R_PWM, 0);
#if PARAM_IDLE_BRAKE
  digitalWrite(M_L_IN1, HIGH);
  digitalWrite(M_L_IN2, HIGH);
  digitalWrite(M_R_IN1, HIGH);
  digitalWrite(M_R_IN2, HIGH);
#else
  digitalWrite(M_L_IN1, LOW);
  digitalWrite(M_L_IN2, LOW);
  digitalWrite(M_R_IN1, LOW);
  digitalWrite(M_R_IN2, LOW);
#endif
}
