#include "link.h"
#include "config.h"

static char     rxLine[RX_LINE_MAX];
static uint8_t  rxLen = 0;
static bool     overflow = false;

static Cmd      latestCmd;
static uint32_t lastFrameMs_ = 0;
static bool     everGotFrame = false;

static uint8_t  expectSeq = 0;
static bool     seqInit = false;
static uint16_t goodCount = 0;
static uint16_t lostCount = 0;
static uint32_t legacyHoldUntil = 0;   // 单字符指令的保持截止时间

volatile bool    link_paramPending = false;
volatile uint8_t link_paramId = 0;
volatile int8_t  link_paramVal = 0;
volatile bool    link_diagPending = false;

// 单字符指令回一个 "E,F"，手机上/串口助手上能立刻看到"车收到了"。
// 只在按键那一下发，不会形成流量。
static void echoChar(char c) {
  char buf[8];
  uint8_t n = (uint8_t)snprintf(buf, sizeof(buf), "E,%c\n", c);
  BleSerial.write((const uint8_t *)buf, n);
}

// ---------------- 解析一行 ----------------
static void parseLine(char *line) {
  // '?' = 诊断查询：让主程序回一帧 Q,thr,steer,flags,outL,outR
  if (line[0] == '?' && line[1] == '\0') {
    link_diagPending = true;
    return;
  }

  // ⚠️ 单字符指令：课程统一约定 F/B/L/R/S
  //    方便用任意"蓝牙串口助手"直接点亮/驱动小车，用于调试与兜底
  if (line[1] == '\0') {
    int8_t thr = 0, st = 0;
    bool ok = true;
    switch (line[0]) {
      case 'F': case 'f': thr =  LEGACY_SPEED; break;
      case 'B': case 'b': thr = -LEGACY_SPEED; break;
#if LEGACY_TURN_MODE
      case 'L': case 'l': thr =  LEGACY_TURN_THR; st = -LEGACY_STEER; break;
      case 'R': case 'r': thr =  LEGACY_TURN_THR; st =  LEGACY_STEER; break;
#else
      case 'L': case 'l': st  = -LEGACY_STEER; break;
      case 'R': case 'r': st  =  LEGACY_STEER; break;
#endif
      case 'S': case 's': thr = 0; st = 0; break;
      default: ok = false; break;
    }
    if (ok) {
      latestCmd.throttle = thr;
      latestCmd.steer    = st;
      latestCmd.flags    = 0;
      latestCmd.fresh    = true;
      lastFrameMs_       = millis();
      everGotFrame       = true;
      // 串口助手通常"点一次发一次"，不会持续发流。
      // 因此单字符指令额外保持 5 秒，避免 300 ms 后就被失控保护停车。
      legacyHoldUntil = millis() + LEGACY_HOLD_MS;
      echoChar(line[0]);
      return;
    }
  }

  if (line[0] == 'C' || line[0] == 'c') {
    int t = 0, s = 0, f = 0, q = 0;
    int n = sscanf(line, "C,%d,%d,%d,%d", &t, &s, &f, &q);
    if (n < 2) return;                       // 至少要有油门和转向

    // 丢包统计：seq 缺口
    if (n >= 4) {
      uint8_t seq = (uint8_t)(q & 0xFF);
      if (!seqInit) {
        seqInit = true;
        expectSeq = (uint8_t)(seq + 1);
      } else {
        uint8_t gap = (uint8_t)(seq - expectSeq);
        if (gap > 0 && gap < 32) lostCount += gap;
        expectSeq = (uint8_t)(seq + 1);
      }
    }
    goodCount++;
    if (goodCount == 0xFFFF) { goodCount = 0; lostCount = 0; }

    latestCmd.throttle = (int8_t)constrain(t, -100, 100);
    latestCmd.steer    = (int8_t)constrain(s, -100, 100);
    latestCmd.flags    = (uint8_t)(n >= 3 ? (f & 0xFF) : 0);
    latestCmd.fresh    = true;
    lastFrameMs_       = millis();
    everGotFrame       = true;
    return;
  }

  if (line[0] == 'P' || line[0] == 'p') {
    int id = 0, v = 0;
    if (sscanf(line, "P,%d,%d", &id, &v) >= 2) {
      link_paramId      = (uint8_t)(id & 0xFF);
      link_paramVal     = (int8_t)constrain(v, -100, 100);
      link_paramPending = true;
    }
    return;
  }
  // 未知前缀：丢弃（方便以后扩展）
}

// ---------------- 逐字节收行 ----------------
// 最近一次"收到任意字节"的时刻（用来区分「一个字节都没有」和「有字节但解析不出来」）
static uint32_t lastByteMs_ = 0;

static inline bool isOneShot(char c) {
  return (c=='F'||c=='f'||c=='B'||c=='b'||c=='L'||c=='l'||
          c=='R'||c=='r'||c=='S'||c=='s'||c=='?');
}

static void feed(uint8_t b) {
  lastByteMs_ = millis();

  // 单字符指令（F/B/L/R/S）：**不需要换行**，收到一个字节立刻执行。
  // 这样任何"蓝牙串口助手"点一下按钮就能开车，App 端也最简单。
  //
  // ⚠️ 这里原来有 `if (rxLen == 0)` 的前置条件，是个坑：
  //    只要有一个杂字节（模块上电抖动、握手字节、手机端多发的空格）
  //    把行缓冲区弄脏，后面每一个 'F' 都会被当成普通文本收进缓冲区，
  //    等不到换行就永远不执行；缓冲区塞满后更是全部丢弃。
  //    现象就是「蓝牙明明连着、PC13 一直慢闪、按什么键都不动」，
  //    而 hw_test（无缓冲区、见字节就动作）却一切正常。
  //    现在改成无条件识别：不管缓冲区里有什么，见到就执行并清空缓冲区。
  char c = (char)b;
  if (isOneShot(c)) {
    rxLen = 0;
    overflow = false;
    char one[2]; one[0] = c; one[1] = '\0';
    parseLine(one);
    return;
  }

  if (b == '\r') return;
  if (b == '\n') {
    rxLine[rxLen] = '\0';
    if (rxLen > 0 && !overflow) parseLine(rxLine);
    rxLen = 0;
    overflow = false;
    return;
  }
  if (rxLen < RX_LINE_MAX - 1) {
    rxLine[rxLen++] = (char)b;
  } else {
    overflow = true;   // 行太长：丢到下一个换行，防止卡死
  }
}

void link_begin() {
  BleSerial.begin(BLE_BAUD);
  rxLen = 0;
  overflow = false;
  lastByteMs_ = 0;
  memset(&latestCmd, 0, sizeof(latestCmd));
}

void link_poll() {
  while (BleSerial.available() > 0) {
    feed((uint8_t)BleSerial.read());
  }
  // 半截行超时丢弃：万一 'C,...' 帧只收到一半就断了，别让它一直卡在缓冲区里
  if (rxLen > 0 && (uint32_t)(millis() - lastByteMs_) > 300) {
    rxLen = 0;
    overflow = false;
  }
}

uint32_t link_lastRawByteMs() { return lastByteMs_; }

bool link_takeCmd(Cmd *out) {
  if (!latestCmd.fresh) return false;
  latestCmd.fresh = false;
  *out = latestCmd;
  return true;
}

uint32_t link_lastFrameMs() {
  // 单字符指令落在"保持窗口"内时，视作持续有效，避免被失控保护立刻停车
  if (legacyHoldUntil && (int32_t)(millis() - legacyHoldUntil) < 0) return millis();
  return lastFrameMs_;
}
bool     link_alive()       { return everGotFrame; }

uint16_t link_lossPercent() {
  uint32_t total = (uint32_t)goodCount + lostCount;
  if (total == 0) return 0;
  return (uint16_t)((lostCount * 100UL) / total);
}

void link_sendTelemetry(uint16_t vbatMv, uint8_t loss, uint8_t state) {
  char buf[40];
  uint8_t n = (uint8_t)snprintf(buf, sizeof(buf), "T,%u,%u,%u,%u\n",
                                (unsigned)vbatMv, (unsigned)loss,
                                (unsigned)state, (unsigned)(millis() & 0xFF));
  BleSerial.write((const uint8_t *)buf, n);
}

void link_sendAck(uint8_t paramId, int8_t value) {
  char buf[20];
  uint8_t n = (uint8_t)snprintf(buf, sizeof(buf), "A,%u,%d\n",
                                (unsigned)paramId, (int)value);
  BleSerial.write((const uint8_t *)buf, n);
}
