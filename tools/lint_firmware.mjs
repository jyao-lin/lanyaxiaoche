// 固件静态检查（无 ARM 工具链时的替代方案）
// 用法: node lint_firmware.mjs <firmware目录>
import fs from 'node:fs';
import path from 'node:path';

const DIR = process.argv[2];
const files = fs.readdirSync(DIR).filter(f => /\.(ino|cpp|h)$/i.test(f));
let errs = 0, warns = 0;
const err = (f, m) => { console.log(`  ❌ [${f}] ${m}`); errs++; };
const warn = (f, m) => { console.log(`  ⚠️  [${f}] ${m}`); warns++; };

const src = {}, code = {};
for (const f of files) {
  src[f] = fs.readFileSync(path.join(DIR, f), 'utf8');
  // 去掉注释与字符串内容，只留可执行代码
  code[f] = src[f]
    .replace(/\/\*[\s\S]*?\*\//g, ' ')
    .replace(/\/\/[^\n]*/g, ' ')
    .replace(/"(\\.|[^"\\])*"/g, '""')
    .replace(/'(\\.|[^'\\])*'/g, "''");
}

// ---------- 1. 预处理配对 ----------
console.log(`=== 1. 预处理指令配对（${files.length} 个文件）===`);
for (const f of files) {
  const stack = [];
  code[f].split(/\r?\n/).forEach((l, i) => {
    const t = l.trim();
    if (/^#if/.test(t)) stack.push(i + 1);
    else if (/^#endif/.test(t)) { if (!stack.length) err(f, `第 ${i + 1} 行 #endif 多余`); else stack.pop(); }
  });
  if (stack.length) err(f, `未闭合的 #if（第 ${stack.join(', ')} 行）`);
  else console.log(`  ✅ ${f}`);
}

// ---------- 2. 括号配对 ----------
console.log('\n=== 2. 括号配对 ===');
for (const f of files) {
  let depth = 0, mn = 0, p = 0, pb = 0;
  for (const ch of code[f]) {
    if (ch === '{') depth++; else if (ch === '}') { depth--; mn = Math.min(mn, depth); }
    else if (ch === '(') p++; else if (ch === ')') p--;
    else if (ch === '[') pb++; else if (ch === ']') pb--;
  }
  const bad = depth !== 0 || p !== 0 || pb !== 0 || mn < 0;
  if (bad) err(f, `括号不平衡：{}${depth} ()${p} []${pb}`);
  else console.log(`  ✅ ${f}`);
}

// ---------- 3. 宏引用 ----------
console.log('\n=== 3. 未定义的宏引用 ===');
const defines = new Set();
for (const f of files) for (const m of code[f].matchAll(/^\s*#define\s+(\w+)/gm)) defines.add(m[1]);
// 枚举成员也算"已定义"
for (const f of files) for (const m of code[f].matchAll(/enum\s+\w*\s*\{([^}]*)\}/g)) {
  for (const part of m[1].split(',')) {
    const id = part.trim().split('=')[0].trim();
    if (/^\w+$/.test(id)) defines.add(id);
  }
}
// 编译器/核心/枚举 白名单
const CORE = /^(HAL_|RCC_|FLASH_|GPIO_|NVIC_|USART|SERIAL|__)/;
const ALLOW = new Set(['HIGH', 'LOW', 'OUTPUT', 'INPUT', 'INPUT_PULLUP', 'NULL', 'true', 'false']);
const isPin = s => /^P[A-Z]\d{1,2}$/.test(s);
const missing = new Map();
for (const f of files) {
  for (const m of code[f].matchAll(/(?<![.\w>])([A-Z][A-Z0-9_]{2,})\b/g)) {
    const id = m[1];
    if (defines.has(id) || ALLOW.has(id) || CORE.test(id) || isPin(id)) continue;
    if (!missing.has(id)) missing.set(id, new Set());
    missing.get(id).add(f);
  }
}
if (!missing.size) console.log('  ✅ 全部宏引用都有定义');
else for (const [id, s] of missing) err([...s].join(','), `未定义: ${id}`);

// ---------- 4. 引脚占用 ----------
console.log('\n=== 4. 引脚分配 ===');
const pins = {};
for (const m of code['config.h'].matchAll(/^\s*#define\s+(\w+)\s+(P[A-Z]\d{1,2})\b/gm)) {
  (pins[m[2]] = pins[m[2]] || []).push(m[1]);
}
let dup = 0;
for (const [p, names] of Object.entries(pins)) {
  if (names.length > 1) { err('config.h', `引脚 ${p} 被重复定义: ${names.join(', ')}`); dup++; }
}
if (!dup) console.log(`  ✅ ${Object.keys(pins).length} 个引脚，无冲突`);
console.log('  ' + Object.entries(pins).map(([p, n]) => `${n[0]}=${p}`).join('  '));

// ---------- 5. 协议自洽 ----------
console.log('\n=== 5. 协议自洽（文档 vs 实现）===');
const lh = src['link.h'], lc = src['link.cpp'];
const cmp = (name, docRe, implRe) => {
  const d = docRe.test(lh) || docRe.test(lc);
  const i = implRe.test(lc);
  if (d && i) console.log(`  ✅ ${name}`);
  else err('link', `${name}：文档${d ? '有' : '缺'} / 实现${i ? '有' : '缺'}`);
};
cmp('下行 C 指令', /C,<throttle>/, /"C,%d,%d,%d,%d"/);
cmp('上行 T 遥测', /T,<vbat_mV>/, /"T,%u,%u,%u,%u\\n"/);
cmp('单字符 F/B/L/R/S', /F\/B\/L\/R\/S/, /case 'F'/);
cmp('参数应答 A', /A,<id>/, /"A,%u,%d\\n"/);
if (/FLAG_BRAKE\s+0x01/.test(lh) && /FLAG_BRAKE/.test(lc + src['firmware.ino'])) console.log('  ✅ 标志位定义被使用');

// ---------- 6. 硬件开关 ----------
console.log('\n=== 6. 硬件能力开关（对照 PCB）===');
const expect = { HW_HAS_BUZZER: '0', HW_HAS_LED: '1', HW_HAS_KEY: '0', VBAT_SENSE_ENABLE: '0', HW_CLOCK_HSI: '0' };
for (const [k, v] of Object.entries(expect)) {
  const m = code['config.h'].match(new RegExp(`#define\\s+${k}\\s+(\\S+)`));
  if (!m) { err('config.h', `缺少 ${k}`); continue; }
  if (m[1] === v) console.log(`  ✅ ${k} = ${m[1]}`);
  else err('config.h', `${k} = ${m[1]}，本板应为 ${v}`);
}
// 关掉的器件，其引脚引用必须在 #if 保护内
for (const [k, pin] of [['HW_HAS_BUZZER', 'PIN_BUZZ'], ['HW_HAS_LED', 'PIN_LED'], ['HW_HAS_KEY', 'PIN_KEY']]) {
  const ino = code['firmware.ino'];
  const guarded = new RegExp(`#if\\s+${k}[\\s\\S]*?${pin}[\\s\\S]*?#endif`);
  if (ino.includes(pin) && !guarded.test(ino)) err('firmware.ino', `${pin} 没被 #if ${k} 包住`);
  else if (ino.includes(pin)) console.log(`  ✅ ${pin} 只在 #if ${k} 内出现`);
}

console.log(`\n${errs === 0 ? '✅ 未发现结构性错误' : `❌ ${errs} 个错误`}，${warns} 个提示`);
process.exit(errs === 0 ? 0 : 1);
