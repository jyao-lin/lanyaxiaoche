#pragma once
// ============================================================
//  config.h —— 所有可调参数集中在这里（调车只改这个文件）
//
//  【引脚依据】按 `蓝牙小车.epro2` 原理图 v1.0 的实际接线，
//   即 09_原理图审阅报告 之后你确认的版本：
//     左轮 = 驱动 A 路：PWM = PA9 (TIM1_CH2)，方向 PB12/PB13
//     右轮 = 驱动 B 路：PWM = PA10(TIM1_CH3)，方向 PB14/PB15
//     蓝牙 = USART3：TX = PB10，RX = PB11
//   ⚠️ 改引脚 = 改板子，必须与原理图同步，三处（本文件/图纸/PCB）一致
// ============================================================

// ---------- 控制周期 ----------
#define CTRL_HZ            100
#define CTRL_DT_MS         (1000 / CTRL_HZ)     // 10 ms
#define TELE_HZ            10
#define TELE_DT_MS         (1000 / TELE_HZ)     // 100 ms
#define ADC_DT_MS          100

// ---------- 电机（两驱：每路一个轮）----------
// 左轮 = TB6612 的 A 路
#define M_L_PWM    PA9      // TIM1_CH2
#define M_L_IN1    PB12     // AIN1
#define M_L_IN2    PB13     // AIN2

// 右轮 = TB6612 的 B 路
#define M_R_PWM    PA10     // TIM1_CH3
#define M_R_IN1    PB14     // BIN1
#define M_R_IN2    PB15     // BIN2

// ---------- 其他 ----------
#define PIN_VSENSE  PA4     // ADC_IN4，分压 100k/33k
#define PIN_BUZZ    PB8
#define PIN_LED     PB9
#define PIN_KEY     PB0     // 急停键，低有效（内部上拉）
#define PIN_BLE_TX  PB10    // USART3_TX → 蓝牙 RXD
#define PIN_BLE_RX  PB11    // USART3_RX ← 蓝牙 TXD

#define PWM_FREQ    20000   // 20 kHz，超出人耳
#define PWM_BITS    8       // 0..255

// ---------- 电机极性（装反了在这里翻，不用改接线）----------
#define L_INVERT   0
#define R_INVERT   0

// ---------- 控制参数（默认值，按调车记录逐个改）----------
#define PARAM_DEADBAND    0.28f   // 电机启动死区补偿
#define PARAM_RAMP        0.08f   // 每 10ms 最大变化量（0.08 → 满输出约 125ms）
#define PARAM_STEER_MAX   0.70f   // 转向上限
#define PARAM_STEER_EXP   1.60f   // 转向非线性指数（越大，小舵量越精细）
#define PARAM_TRIM        0.00f   // 方向偏置，−0.15~+0.15，修恒定跑偏
#define PARAM_FAILSAFE_MS 300     // 断帧多久后停车
#define PARAM_STOP_DEAD   0.02f   // 目标小于此值视为零

// ---------- 单字符指令（课程统一约定 F/B/L/R/S，用于串口助手调试）----------
#define LEGACY_SPEED      60      // F/B 的油门（%）
#define LEGACY_STEER      70      // L/R 的转向（%），原地转

// ---------- 电池保护 ----------
// 【重要】组织方《物料表》发的是 1.5V 干电池，不是 2S 锂电。
// 两套阈值差别很大，用错会导致"满电也报低压、车不动"。
//   4×1.5V = 6.0V 标称（满 6.4V 空 4.8V）
//   2S 锂电 = 7.4V 标称（满 8.4V 空 6.6V）
#define PACK_AA4   1     // ← 现在用这个（干电池）
#define PACK_2S    0

#define VBAT_DIV_RATIO    2.7857f  // 分压 100k / 56k：(100+56)/56
                                   // 该比值同时兼容 6.4V 与 8.4V（8.4→3.01V，不超 3.3V 量程）
#define VBAT_ADC_REF      3.30f

#if PACK_AA4
  // 干电池：内阻大，负载下压降明显，阈值要比锂电宽松
  #define VBAT_LOW_WARN   5.60f    // 低于此值蜂鸣提醒
  #define VBAT_LOW_LIMIT  5.30f    // 限速
  #define VBAT_CUTOFF     5.00f    // 停车保护
#else
  // 2S 锂电
  #define VBAT_LOW_WARN   6.90f
  #define VBAT_LOW_LIMIT  6.60f
  #define VBAT_CUTOFF     6.20f
#endif

#define VBAT_LOW_GAIN     0.60f    // 限速系数

// ---------- 脱困动作时序（防 7 秒罚时）----------
#define REC_BACK_MS       400
#define REC_SPIN_MS       600
#define REC_BACK_PWR      0.80f
#define REC_SPIN_PWR      0.80f
