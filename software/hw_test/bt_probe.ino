// ============================================================
//  bt_probe.ino —— 蓝牙链路探测（一次上电，用 PC13 报三种结果）
//
//  目的：把「PA10 上一个字节都没有」这件事拆成三种可能，
//        不依赖手机 App 的显示、也不需要万用表。
//
//  原理：
//    HC-05 在 **AT / 命令模式** 下会解析 "AT" 并回 "OK"。
//    正常透传模式下 "AT\r\n" 会被当成普通数据丢出去，不会有回复。
//    所以：MCU 发一句 "AT"，如果 PA10 能收到回复 →
//          ① 这根线是通的  ② 模块在 AT 模式
//
//  三种结果（上电后先静默 1 秒，然后）： 
//    ── 连续快闪 20 下（约 2.5 秒）  = 9600 上本来就一直在来数据
//                                      → 线和模块都好，问题在 App 端逻辑
//    ── 双闪（哒-哒 …停 1.5 秒 …）   = 模块回了 AT 应答
//                                      → 线通的，但模块在 AT 模式
//                                      → 把 EN(KEY) 接到 GND 再上电
//    ── 一直 1 Hz 慢闪              = 发 AT 也没回，一个字节都没有
//                                      → TXD 那根线断了，或者模块没进静默监听
//
//  之后进入常驻监听：任何时候收到字节，PC13 常亮 3 秒。
// ============================================================

#include <Arduino.h>

#define PIN_LED   PC13     // 核心板蓝灯，低电平点亮
#define LED_ON    LOW
#define LED_OFF   HIGH

#define PIN_BLE_TX  PA9    // 不用，但标注清楚方向
#define PIN_BLE_RX  PA10   // 模块 TXD 必须接到这里

#define BleSerial Serial1  // core 3.x: USART1 = PA9(TX)/PA10(RX)
#define PROBE_BAUD 9600    // 与 config.h 的 BLE_BAUD 一致

static void blink(uint8_t n, uint16_t ms) {
  for (uint8_t i = 0; i < n; i++) {
    digitalWrite(PIN_LED, LED_ON);  delay(ms);
    digitalWrite(PIN_LED, LED_OFF); delay(ms);
  }
}

void setup() {
  pinMode(PIN_LED, OUTPUT);
  digitalWrite(PIN_LED, LED_OFF);

  BleSerial.begin(PROBE_BAUD);
  delay(100);
  while (BleSerial.available()) BleSerial.read();

  delay(1000);   // 给你时间把手从板子上拿开、眼睛对上灯

  // ---- ① 静听 2 秒：看是否本来就有数据流 ----
  uint16_t nIdle = 0;
  uint32_t t0 = millis();
  while (millis() - t0 < 2000) {
    if (BleSerial.available() > 0) { BleSerial.read(); nIdle++; }
  }

  // ---- ② 主动发 AT，看模块回不回 ----
  uint16_t nAt = 0;
  if (nIdle == 0) {
    while (BleSerial.available()) BleSerial.read();
    BleSerial.print("AT\r\n");
    t0 = millis();
    while (millis() - t0 < 600) {
      if (BleSerial.available() > 0) { BleSerial.read(); nAt++; }
    }
  }

  // ---- ③ 用灯报结果 ----
  if (nIdle > 0) {
    // 有数据一直在来：线好、模块好
    blink(20, 60);
  } else if (nAt > 0) {
    // 模块回 AT：线是通的，但模块在 AT 模式
    for (uint8_t k = 0; k < 4; k++) {
      digitalWrite(PIN_LED, LED_ON);  delay(120);
      digitalWrite(PIN_LED, LED_OFF); delay(120);
      digitalWrite(PIN_LED, LED_ON);  delay(120);
      digitalWrite(PIN_LED, LED_OFF); delay(1500);
    }
  }
  // nIdle==0 && nAt==0：什么都不闪，直接进常驻慢闪
}

void loop() {
  static uint32_t lastByte = 0;

  while (BleSerial.available() > 0) {
    BleSerial.read();
    lastByte = millis();
  }

  // 收到字节后 3 秒内常亮；否则 1 Hz 慢闪
  if (lastByte && (millis() - lastByte < 3000)) {
    digitalWrite(PIN_LED, LED_ON);
  } else {
    digitalWrite(PIN_LED, ((millis() / 500) % 2) ? LED_ON : LED_OFF);
  }
}
