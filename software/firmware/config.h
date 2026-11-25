#pragma once
// ============================================================
//  config.h —— 所有可调参数集中在这里（调车只改这个文件）
//
//  【硬件形态】2026-11-25 版工程：核心板模块 + 驱动模块，全部插排母
//     U1  STM32F103C8T6 核心板（40P，插 2×20 排母）
//     U2  TB6612FNG 驱动（插 2×8 排母）
//     DC1 降压模块（直焊 4 焊盘）
//     J1  电池座 1×2.54    J2  HC-05 座 1×5 P2.0
//     J3/J4 电机 XH2.54
//
//  【原理图已确定的连接】（从 11-25 13:06 备份里解析出来的，不用改）
//     核心板插座脚 → 网络：
//       1=AIN2  2=AIN1  3=BIN1  4=BIN2
//       5=PWMA  6=RXD   7=TXD   8=PWMB
//       15=PWM  19=GND  20=+3.3V
//     驱动座 2×8（信号排）：1=PWMA 2=AIN2 3=AIN1 4=STBY 5=BIN1 6=BIN2 7=PWMB 8=GND
//     驱动座 2×8（电源排）：1=VM   2=VCC  3=GND  4=AO1  5=AO2  6=BO2  7=BO1 8=GND
//
//  ⚠️⚠️ 核心板符号只有 1–40 编号，没有 GPIO 名称，
//      所以「插座第 5 脚到底是 PA10 还是别的」在工程文件里查不到。
//      必须按核心板丝印补齐下面 PINMAP 段，否则编译会直接报错停下。
// ============================================================

#define FW_VERSION        "2.0-module"

// ============ 核心板引脚映射（必须填，见 PINMAP.md）============
// 0 = 未确认（编译会 #error 停下，防止刷错引脚把车搞成"看着没问题但不动"）
#define PINMAP_CONFIRMED   0

// 下面 8 个按核心板丝印填。左边是它在原理图里的网络名，右边填 GPIO。
#if PINMAP_CONFIRMED
  #define M_L_PWM    PA10     // 网络 PWMA ← 插座第 5 脚
  #define M_R_PWM    PA11     // 网络 PWMB ← 插座第 8 脚
  #define M_L_IN1    PB12     // 网络 AIN1 ← 插座第 2 脚
  #define M_L_IN2    PB13     // 网络 AIN2 ← 插座第 1 脚
  #define M_R_IN1    PB14     // 网络 BIN1 ← 插座第 3 脚
  #define M_R_IN2    PB15     // 网络 BIN2 ← 插座第 4 脚
  #define PIN_BLE_TX PB10     // 网络 TXD  ← 插座第 7 脚
  #define PIN_BLE_RX PB11     // 网络 RXD  ← 插座第 6 脚
#else
  #error "核心板引脚未确认：按 PINMAP.md 填好这 8 个 GPIO，再把 PINMAP_CONFIRMED 改成 1"
#endif

// ============ 硬件能力 ============
// 核心板自带 8MHz 晶振 → 走默认 HSE，不需要覆盖时钟
#define HW_CLOCK_HSI      0
// 核心板自带 PC13 蓝色 LED（低电平点亮）
#define HW_HAS_LED        1
#define PIN_LED           PC13
// 核心板 PC13 的 LED 是低电平点亮
#define LED_ON            LOW
#define LED_OFF           HIGH
// 板上没有蜂鸣器、没有按键、没有电压采样分压
#define HW_HAS_BUZZER     0
#define HW_HAS_KEY        0
#define VBAT_SENSE_ENABLE 0
#define PIN_BUZZ          PB8
#define PIN_KEY           PB0
#define PIN_VSENSE        PA4

// ============ 控制周期 ============
#define CTRL_HZ           100
#define CTRL_DT_MS        (1000 / CTRL_HZ)
#define TELE_HZ           10
#define TELE_DT_MS        (1000 / TELE_HZ)
#define ADC_DT_MS         100

// ============ 蓝牙 USART3 ============
#define BLE_BAUD          115200

// ============ PWM ============
#define PWM_FREQ    20000
#define PWM_BITS    8

// ============ 电机极性 ============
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
