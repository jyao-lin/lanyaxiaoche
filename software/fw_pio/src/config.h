#pragma once
// ============================================================
//  config.h —— 所有可调参数集中在这里（调车只改这个文件）
//
//  【硬件形态】核心板模块 + TB6612 模块 + LM2596 降压模块，全部外接/插排母
//     U1  STM32F103C8T6 核心板（40P，插 2×20 排母）
//     U2  TB6612FNG 驱动模块（插 2×8 排母）
//     DC1 LM2596S-ADJ 降压模块（外接，调到 5.0V）
//     J1  电池座    J2  HC-05 座 1×5 P2.0    J3/J4 电机 XH2.54
//
//  【引脚来源】2026-11-25 14:27 工程备份 + 核心板丝印照片逐字核对
//     核心板丝印（上→下）：
//       左列 B12 B13 B14 B15 A8 A9 A10 A11 A12 A15 B3 B4 B5 B6 B7 B8 B9 5V G 3.3
//       右列 G G 3.3 R B11 B10 B1 B0 A7 A6 A5 A4 A3 A2 A1 A0 C15 C14 C13 VB
//     三处独立印证「插座第 N 脚 = 模块第 N 脚，第 1 脚在左列顶端」：
//       插座19=GND ↔ 左列第19=G         插座20=+3.3V ↔ 左列第20=3.3
//       插座18=+5V ↔ 左列第18=5V
//
//     插座脚 → 网络 → GPIO：
//       1=AIN2→B12(PB12)   2=AIN1→B13(PB13)
//       3=BIN1→B14(PB14)   4=BIN2→B15(PB15)
//       5=PWMA→A8 (PA8)    8=PWMB→A11(PA11)
//       6=RXD →A9 (PA9)    7=TXD →A10(PA10)
// ============================================================

#define FW_VERSION        "2.1-module"

// ============ 引脚（已按丝印确认）============
#define PINMAP_CONFIRMED   1

// 电机：TB6612 A 路 = 左轮，B 路 = 右轮
#define M_L_PWM    PA8      // 网络 PWMA ← 插座第 5 脚 = A8（TIM1_CH1）
#define M_L_IN1    PB13     // 网络 AIN1 ← 插座第 2 脚 = B13
#define M_L_IN2    PB12     // 网络 AIN2 ← 插座第 1 脚 = B12
#define M_R_PWM    PA11     // 网络 PWMB ← 插座第 8 脚 = A11（TIM1_CH4）
#define M_R_IN1    PB14     // 网络 BIN1 ← 插座第 3 脚 = B14
#define M_R_IN2    PB15     // 网络 BIN2 ← 插座第 4 脚 = B15

// 蓝牙：USART1（PA9=TX, PA10=RX）
//   注意方向：PA9(USART1_TX) 接蓝牙的 RXD，PA10(USART1_RX) 接蓝牙的 TXD
#define PIN_BLE_TX PA9
#define PIN_BLE_RX PA10
#define BLE_BAUD   115200

// ============ 硬件能力 ============
#define HW_CLOCK_HSI      0     // 核心板自带 8MHz 晶振，走默认 HSE
#define HW_HAS_LED        1     // 核心板 PC13 蓝灯，低电平点亮
#define PIN_LED           PC13
#define LED_ON            LOW
#define LED_OFF           HIGH
#define HW_HAS_BUZZER     0     // 无蜂鸣器
#define HW_HAS_KEY        0     // 无按键
#define VBAT_SENSE_ENABLE 0     // 无电压采样分压
#define PIN_BUZZ          PB8
#define PIN_KEY           PB0
#define PIN_VSENSE        PA4

// ============ 控制周期 ============
#define CTRL_HZ           100
#define CTRL_DT_MS        (1000 / CTRL_HZ)
#define TELE_HZ           10
#define TELE_DT_MS        (1000 / TELE_HZ)
#define ADC_DT_MS         100

// ============ PWM ============
// PA8 = TIM1_CH1，PA11 = TIM1_CH4，同一只定时器，频率必须一致
#define PWM_FREQ    20000
#define PWM_BITS    8

// ============ 电机极性（装反了在这里翻，不用改接线）============
#define L_INVERT   0
#define R_INVERT   0

// ============ 控制参数 ============
#define PARAM_DEADBAND    0.28f
#define PARAM_RAMP        0.08f
#define PARAM_STEER_MAX   0.70f
#define PARAM_STEER_EXP   1.60f
#define PARAM_TRIM        0.00f
#define PARAM_FAILSAFE_MS 300
#define PARAM_STOP_DEAD   0.02f
// ---------- 输出限幅（保护马达）----------
// 电池 7.4V（2S 锂电），TT 马达额定 3~6V。
// 满占空比 = 7.4V，超额定 23% → 碳刷发热、寿命骤降。
// 0.78 ≈ 5.8V，正好在额定范围内，速度损失很小。
#define PARAM_OUT_MAX     0.78f
#define PARAM_ARM_MS      300

// ============ 单字符指令 ============
#define LEGACY_SPEED      60
#define LEGACY_STEER      70
#define LEGACY_HOLD_MS    5000

// ============ 电池保护（无分压，暂不启用）============
#define PACK_AA4   1
#define PACK_2S    0
#define VBAT_DIV_RATIO    2.7857f
#define VBAT_ADC_REF      3.30f
#if PACK_AA4
  #define VBAT_LOW_WARN   5.60f
  #define VBAT_LOW_LIMIT  5.30f
  #define VBAT_CUTOFF     5.00f
#else
  #define VBAT_LOW_WARN   6.90f
  #define VBAT_LOW_LIMIT  6.60f
  #define VBAT_CUTOFF     6.20f
#endif
#define VBAT_LOW_GAIN     0.60f

// ============ 脱困时序 ============
#define REC_BACK_MS       400
#define REC_SPIN_MS       600
#define REC_BACK_PWR      0.80f
#define REC_SPIN_PWR      0.80f

// ---------- 串口对象（STM32duino core 3.x）----------
// core 3.x 里 HardwareSerial 是抽象基类，实体类是 Uart。
// Serial1 就是 USART1，默认引脚 PA9(TX)/PA10(RX) —— 与本板接线完全一致。
// 所以直接用 Serial1，别名保留为 BleSerial，其余代码不用改。
#define BleSerial Serial1