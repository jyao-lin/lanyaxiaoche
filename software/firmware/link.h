#pragma once
#include <Arduino.h>

// ============================================================
//  链路层：ASCII 行协议（以 \n 结尾）
//  ------------------------------------------------------------
//  为什么用 ASCII 而不是二进制 + CRC8：
//   1. 手机端用 MIT App Inventor 搭，积木块没有位运算，算不了 CRC8
//   2. 出了故障可以用任意"蓝牙串口助手"手动发一行指令定位问题
//   3. 延迟代价可忽略：每帧约 15 字节，25 Hz 仅 375 B/s
//  （经典蓝牙 SPP 链路层本身有 CRC，应用层不必再叠一层）
// ============================================================
//
//  下行（手机 → 车），建议 25 Hz
//    C,<throttle>,<steer>,<flags>,<seq>\n
//    例：C,-40,15,0,123
//      throttle / steer : -100..100
//      flags            : bit0 刹车, bit1 喇叭, bit2 一键脱困
//      seq              : 0..255 循环（用于丢包统计）
//
//  上行（车 → 手机），10 Hz
//    T,<vbat_mV>,<loss%>,<state>,<seq>\n
//    例：T,7850,0,0,45
//      state            : bit0 在线, bit1 低压, bit2 脱困中
//
//  参数应答
//    A,<id>,<value>\n

#define FLAG_BRAKE    0x01
#define FLAG_HORN     0x02
#define FLAG_RECOVER  0x04

#define RX_LINE_MAX   48

// 串口实例：在 firmware.ino 中定义
// BleSerial 见 config.h（core 3.x 下 = Serial1）
struct Cmd {
  int8_t  throttle;   // -100..100
  int8_t  steer;      // -100..100
  uint8_t flags;
  bool    fresh;
};

// 在线调参（手机发 P 指令时置位，主程序读取后清标志）
extern volatile bool    link_paramPending;
extern volatile uint8_t link_paramId;
extern volatile int8_t  link_paramVal;

// 诊断查询（手机/串口助手发一个 '?' 时置位，主程序回复一帧 Q,...）
extern volatile bool    link_diagPending;

void     link_begin();
void     link_poll();                  // 每圈调用，内部按行解析
bool     link_takeCmd(Cmd *out);
uint32_t link_lastFrameMs();          // 最近一个**合法帧**的时刻
uint32_t link_lastRawByteMs();        // 最近一个**任意字节**的时刻（含解析不出来的）
bool     link_alive();
uint16_t link_lossPercent();

void     link_sendTelemetry(uint16_t vbatMv, uint8_t loss, uint8_t state);
void     link_sendAck(uint8_t paramId, int8_t value);
