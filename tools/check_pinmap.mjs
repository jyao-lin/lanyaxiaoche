// 交叉校验：固件 config.h 里的引脚宏  vs  PCB1.epcb2 的实际焊盘网络
// 用法: node check_pinmap.mjs <config.h> <PCB1.epcb2>
import fs from 'node:fs';

const CFG = process.argv[2], PCB = process.argv[3];
const cfgTxt = fs.readFileSync(CFG, 'utf8');
const lines = fs.readFileSync(PCB, 'utf8').split(/\r?\n/).filter(l => l.trim());
const parse = (l) => { const i = l.indexOf('||'); return { head: JSON.parse(l.slice(0, i)), body: JSON.parse(l.slice(i + 2).replace(/\|\s*$/, '')) }; };

// ---- 1. config.h 里的引脚宏 ----
const pins = {};
for (const m of cfgTxt.matchAll(/^#define\s+(\w+)\s+(P[A-Z]\d+)\b.*$/gm)) pins[m[1]] = m[2];

// ---- 2. PCB: 引脚名 → 网络 ----
let pcbStart = -1;
for (let i = 0; i < lines.length; i++) if (/^\{"type":"DOCHEAD"[^\n]*\}\|\|\{"docType":"PCB"/.test(lines[i])) pcbStart = i;
const pcbLines = lines.slice(pcbStart);

const docs = [];
let cur = null;
for (const l of lines) {
  if (l.startsWith('{"type":"DOCHEAD"')) { const b = parse(l).body; cur = { docType: b.docType, uuid: b.uuid, lines: [] }; docs.push(cur); continue; }
  if (cur) cur.lines.push(l);
}
// MCU 符号：引脚号 → 引脚名
const sm = docs.find(d => d.docType === 'SYMBOL' && d.uuid === 'd010c901d03365f1');
const pinById = new Map(), attrs = [];
for (const l of sm.lines) {
  if (l.startsWith('{"type":"PIN"')) pinById.set(parse(l).head.id, {});
  else if (l.startsWith('{"type":"ATTR"')) {
    const { body } = parse(l);
    if (body.key === 'Pin Name' || body.key === 'Pin Number') attrs.push({ p: body.parentId, k: body.key, v: body.value });
  }
}
for (const a of attrs) { const o = pinById.get(a.p); if (o) o[a.k === 'Pin Name' ? 'name' : 'num'] = a.v; }
const numToName = new Map(); for (const [, o] of pinById) if (o.num) numToName.set(String(o.num), o.name);

// MCU 元件实例 + PAD_NET
let mcuId = null, best = 0;
const count = new Map();
for (const l of pcbLines) {
  if (!l.startsWith('{"type":"PAD_NET"')) continue;
  let k = parse(l).head.id; if (typeof k === 'string') k = JSON.parse(k);
  count.set(k[1], (count.get(k[1]) || 0) + 1);
}
for (const [k, v] of count) if (v > best) { best = v; mcuId = k; }

const nameToNet = new Map();
for (const l of pcbLines) {
  if (!l.startsWith('{"type":"PAD_NET"')) continue;
  const { head, body } = parse(l);
  let k = head.id; if (typeof k === 'string') k = JSON.parse(k);
  if (k[1] !== mcuId) continue;
  const nm = numToName.get(String(k[2]));
  if (nm) nameToNet.set(nm, body.padNet || '(未连)');
}

// ---- 3. 期望关系 ----
const EXPECT = [
  ['M_L_PWM', 'PWMA', '左轮 PWM'],
  ['M_R_PWM', 'PWMB', '右轮 PWM'],
  ['M_L_IN1', 'AIN1', '左轮方向 1'],
  ['M_L_IN2', 'AIN2', '左轮方向 2'],
  ['M_R_IN1', 'BIN1', '右轮方向 1'],
  ['M_R_IN2', 'BIN2', '右轮方向 2'],
  ['PIN_BLE_TX', 'TXD', '蓝牙发送'],
  ['PIN_BLE_RX', 'RXD', '蓝牙接收'],
];

console.log('=== 固件引脚宏 vs PCB 实测网络 ===\n');
let fail = 0;
for (const [macro, wantNet, desc] of EXPECT) {
  const gpio = pins[macro];
  if (!gpio) { console.log(`  ✗ ${macro} 在 config.h 里没有定义`); fail++; continue; }
  const got = nameToNet.get(gpio) || '(板上无此脚)';
  const ok = got === wantNet;
  if (!ok) fail++;
  console.log(`  ${ok ? '✅' : '❌'} ${macro.padEnd(10)} ${gpio.padEnd(6)} → 网络 ${got.padEnd(8)} (期望 ${wantNet})  ${desc}`);
}

console.log('\n=== MCU 全部已分配网络 ===');
const rows = [];
for (const [num, name] of numToName) {
  const n = nameToNet.get(name);
  if (n && n !== '(未连)') rows.push([+num, name, n]);
}
rows.sort((a, b) => a[0] - b[0]);
for (const [num, name, n] of rows) console.log(`  pin ${String(num).padStart(2)}  ${name.padEnd(14)} ${n}`);

console.log('\n=== 硬件能力开关 ===');
for (const k of ['HW_HAS_BUZZER', 'HW_HAS_LED', 'HW_HAS_KEY', 'VBAT_SENSE_ENABLE', 'HW_CLOCK_HSI']) {
  const m = cfgTxt.match(new RegExp(`#define\\s+${k}\\s+(\\d+)`));
  console.log(`  ${k.padEnd(20)} = ${m ? m[1] : '(缺)'}`);
}

console.log('\n' + (fail === 0 ? `✅ 全部 ${EXPECT.length} 条引脚关系与 PCB 网表一致` : `❌ ${fail} 条不一致，必须修正`));
process.exit(fail === 0 ? 0 : 1);
