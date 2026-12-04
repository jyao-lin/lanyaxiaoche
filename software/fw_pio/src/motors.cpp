#include "motors.h"
#include "config.h"

// 两驱：TB6612 的 A 路驱动左轮、B 路驱动右轮。
// 每个通道：in1=1,in2=0 正转；in1=0,in2=1 反转；两者都为 0 则滑行。
static inline void setChannel(uint8_t pwmPin, uint8_t in1, uint8_t in2, float v) {
  float a = fabsf(v);
  if (a < 0.01f) {
    digitalWrite(in1, LOW);
    digitalWrite(in2, LOW);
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
  analogWriteFrequency(M_L_PWM, PWM_FREQ);
  analogWriteFrequency(M_R_PWM, PWM_FREQ);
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
  digitalWrite(M_L_IN1, LOW);
  digitalWrite(M_L_IN2, LOW);
  digitalWrite(M_R_IN1, LOW);
  digitalWrite(M_R_IN2, LOW);
}
