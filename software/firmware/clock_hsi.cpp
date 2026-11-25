// ============================================================
//  clock_hsi.cpp —— 强制使用内部 HSI 时钟（本板无晶振）
//
//  为什么必须自己写：
//    STM32duino 的 F103 变体默认按"外部 8MHz 晶振 × 9 = 72MHz"启动。
//    这块板子上根本没有晶振，走默认配置会卡在时钟初始化，现象是
//    「灯不闪、串口一个字都不发、程序像没烧进去」。
//
//  做法：覆盖核心里的弱符号 SystemClock_Config()，改用 HSI/2 × PLL16。
//    HSI 8MHz → /2 = 4MHz → ×16 = 64MHz
//    AHB = 64MHz，APB1 = 32MHz（F103 要求 APB1 ≤ 36MHz），APB2 = 64MHz
//    Flash 等待周期 = 2（48 < HCLK ≤ 72 时要求）
//
//  ⚠️ 如果你的核心版本不是弱定义，编译会报
//     "multiple definition of `SystemClock_Config'"
//     此时把本文件删除（或把下面整段用 #if 0 包起来），改在 Arduino IDE 的
//     Tools 菜单里把 Clock source 选成带 HSI 的选项。
// ============================================================

#include <Arduino.h>
#include "config.h"

#if HW_CLOCK_HSI

extern "C" void SystemClock_Config(void) {
  RCC_OscInitTypeDef RCC_OscInitStruct = {0};
  RCC_ClkInitTypeDef RCC_ClkInitStruct = {0};

  // --- 振荡器：HSI 开，PLL 用 HSI/2 作源，×16 → 64MHz ---
  RCC_OscInitStruct.OscillatorType      = RCC_OSCILLATORTYPE_HSI;
  RCC_OscInitStruct.HSIState            = RCC_HSI_ON;
  RCC_OscInitStruct.HSICalibrationValue = RCC_HSICALIBRATION_DEFAULT;
  RCC_OscInitStruct.PLL.PLLState        = RCC_PLL_ON;
  RCC_OscInitStruct.PLL.PLLSource       = RCC_PLLSOURCE_HSI_DIV2;
  RCC_OscInitStruct.PLL.PLLMUL          = RCC_PLL_MUL16;
  if (HAL_RCC_OscConfig(&RCC_OscInitStruct) != HAL_OK) {
    while (1) { }        // 时钟起不来：停在这里（本板无指示灯，只能靠电流表发现）
  }

  // --- 总线分频 ---
  RCC_ClkInitStruct.ClockType      = RCC_CLOCKTYPE_HCLK | RCC_CLOCKTYPE_SYSCLK |
                                     RCC_CLOCKTYPE_PCLK1 | RCC_CLOCKTYPE_PCLK2;
  RCC_ClkInitStruct.SYSCLKSource   = RCC_SYSCLKSOURCE_PLLCLK;
  RCC_ClkInitStruct.AHBCLKDivider  = RCC_SYSCLK_DIV1;    // HCLK = 64MHz
  RCC_ClkInitStruct.APB1CLKDivider = RCC_HCLK_DIV2;      // PCLK1 = 32MHz
  RCC_ClkInitStruct.APB2CLKDivider = RCC_HCLK_DIV1;      // PCLK2 = 64MHz
  if (HAL_RCC_ClockConfig(&RCC_ClkInitStruct, FLASH_LATENCY_2) != HAL_OK) {
    while (1) { }
  }
}

#endif  // HW_CLOCK_HSI
