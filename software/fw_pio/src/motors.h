#pragma once
#include <Arduino.h>

// 电机层：只负责把 −1.0 ~ +1.0 的输出变成方向和 PWM
void motors_begin();
void motors_write(float left, float right);   // 输入已限幅在 [-1, 1]
void motors_stop();
