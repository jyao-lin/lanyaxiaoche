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

#define FW_VERSION        "2.9-minwheel"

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
#define BLE_BAUD   9600      // HC-05 出厂默认；若模块已改成 115200 再改回来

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

// ============ 停转方式：抱死 vs 滑行 ============
// 1 = 抱死（TB6612 两个 IN 都拉高 = 短路制动）
//     松手立刻停，不会溜一段；转弯内侧轮也不会空转拖尾
// 0 = 滑行（两个 IN 都拉低 = 输出高阻）
//     车子会顺着惯性继续溜，手感软但过弯难控、容易撞墙
// 2026-12-04 用户要求「避免滑行」→ 1
#define PARAM_IDLE_BRAKE  1

// ============ 电机极性（装反了在这里翻，不用改接线）============
// 判断题：按「前进」，两个轮子都应该朝车头方向转。
// 实测记录（都是"按前进"看到的）：
//   第 1 次：U4（AO1/AO2 = A 通道）反了          → L=1, R=0
//   第 2 次：改完发现两个都反                   → L=1, R=1
//   如果修好一个反而另一个变反，就是改错了行，逐个翻回去即可。
// 另一个等价做法：哪个轮子反就对调那个电机插头的两根线，
//   此时把对应的 INVERT 改回 0（否则反两次 = 还是反的）。
#define L_INVERT   1
#define R_INVERT   1

// ============ 控制参数 ============
#define PARAM_DEADBAND    0.28f
#define PARAM_RAMP        0.15f
// 转向权上限。决定"前进 + 转向"时能分走多少油门：
//   tL = t + s,  tR = t - s  （t=油门, s=转向量, 最大 ±PARAM_STEER_MAX）
//   s=0.70 → 前进满舵时 tL=0.30 tR=1.70，内侧还有半速 → 半径大
//   s=1.00 → 前进满舵时 tL=0.00 tR=2.00，内侧轮停转滑行 → 最小半径（不倒转）
//   s>1.00 → 内侧轮开始倒转（打滑式急转）
//
// ⚠️ 1.00 是个台阶，不是斜坡：因为死区补偿 PARAM_DEADBAND=0.28，
//    内侧轮从 0 一旦变负，会被补偿直接顶到 -0.32 左右。
//    所以 1.00 → 1.12 的手感差别会比数字看起来大得多。
//
// 调节记录：0.70（原）→ 1.00（要求半径小）→ 1.12（要求再紧）→ 1.00（嫌太紧，放回来）
//
// ⚠️ 1.00 和 1.12 之间没有"中间档"：因为死区补偿 PARAM_DEADBAND=0.28，
//    内侧轮一旦跨过 0 变负，就会被补偿直接顶到 -0.32 以上，
//    所以 1.01 / 1.05 / 1.12 的手感几乎一样。想调只能在这条曲线的两端跳。
//
// 为了让半径能"连续"调，不再靠 STEER_MAX 去逼近 0，
// 而是加了一道轮速下限 PARAM_MIN_WHEEL：
//   STEER_MAX 放到上限，由"内侧轮最低保留多少速度"来定半径，越大半径越大。
#define PARAM_STEER_MAX   1.00f
#define PARAM_STEER_EXP   1.60f

// 行驶中单侧轮的最低速度（0~1，直接就是占空比）。
//   转向算出来低于这个值的，一律抬到这个值 —— 永远不会变成 0，也永远不会倒转。
//   只在实际行驶时生效；原地转（油门=0）不受限制，左右照常一正一反。
// 调半径就看这个数：
//   0.35 → 很紧，内侧轮还在慢慢爬
//   0.45 → 中等
//   0.55 → 宽松
//   0.70 → 基本不减速，半径大
#define PARAM_MIN_WHEEL   0.35f
#define PARAM_TRIM        0.00f
#define PARAM_FAILSAFE_MS 300
#define PARAM_STOP_DEAD   0.02f
// ---------- 输出限幅（保护马达）----------
// 电池 7.4V（2S 锂电），TT 马达额定 3~6V。
// 三档可选，比赛前按需要挑一个：
//   0.78f = 5.8V   安全档，马达不发热，速度慢
//   0.92f = 6.8V   比赛档（当前），超额定 13%，跑一分钟没问题
//   1.00f = 7.4V   极限档，只跑一次计时可以，连续跑会烫
// ⚠️ 往上调之前先做这个测试：满油门跑 10 秒，看 PC13 会不会突然变慢闪。
//    变慢闪 = 电池被拉垮、+5V 掉电、蓝牙模块复位 → 失联 → 撞墙。
#define PARAM_OUT_MAX     0.92f
#define PARAM_ARM_MS      300

// ============ 单字符指令 ============
// 单字符 F/B/L/R 的力度。原来 60/70 只用到六成力，现在拉满。
#define LEGACY_SPEED      100
#define LEGACY_STEER      100
// 单字符指令的保持时间。App 是"按一下只发一个字符"，
// 所以车必须靠这个保持窗口撑住。原来是 5000ms ——
// ⚠️ 意味着一按前进超过 5 秒车会自己停！长直道必踩坑，改 15 秒。
#define LEGACY_HOLD_MS    15000

// 转弯方式（单字符 L/R 用哪个）
//   0 = 原地掉头：一边正转一边反转，转弯半径 0，但慢
//   1 = 行进转向：两轮都正转，一边快一边慢，转弯半径大，但快
// 赛道宽敞、追求圈速改 1；弯道多、需要急转保持 0。
#define LEGACY_TURN_MODE  0
#define LEGACY_TURN_THR   70     // 方式 1 时 L/R 带的前进油门

// ============ 诊断开关 ============
// BOOT_KICK 1：每次上电先让两个轮子朝前抽一下（0.60 × 300ms）。
//   作用 ＝ 不接手机就能判断「电源→驱动→马达」这条链是不是通的。
//   上电不抽 = VM 没电（电池没插/开关没开）或驱动没使能。
// ⚠️ 已按 2026-12-04 要求关闭：上电不再抽动，解电就开始跑。
//    需要重新诊断时把这里改回 1 再烧一次即可，代码不用动。
#define BOOT_KICK         0
#define BOOT_KICK_PWR     0.60f
#define BOOT_KICK_MS      300

// 刹车位（flags bit0）。App 用不到刹车，断连保护已经能停车。
// 设 0 = 完全不看 bit0，防止手机发来 flags=1 时"收到指令却不走"。
#define PARAM_BRAKE_EN    0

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