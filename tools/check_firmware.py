"""固件静态检查：在没有 ARM 工具链的情况下，尽可能找出会编译失败/逻辑不一致的问题。

检查项：
1. 每个源文件的 {} () 是否配平
2. config.h 里的宏是否都被引用、引用到的宏是否都定义了（排除 Arduino 内置）
3. .h 声明的函数是否都有实现
4. 调用的项目函数是否都有声明
5. pinMode/analogWrite 用到的引脚宏是否定义
"""

import re
import sys
from pathlib import Path

FW = Path("software/firmware")
if not FW.exists():
    print("找不到 software/firmware")
    sys.exit(2)

# Arduino / C++ 内置，不算缺失
BUILTIN = {
    "HIGH", "LOW", "INPUT", "OUTPUT", "INPUT_PULLUP", "LED_BUILTIN",
    "A0", "A1", "A2", "A3", "A4", "A5",
    "NULL", "true", "false", "PI",
}

def strip_comments(s: str) -> str:
    s = re.sub(r"/\*.*?\*/", "", s, flags=re.S)
    s = re.sub(r"//[^\n]*", "", s)
    return s

def balanced(s: str, o: str, c: str) -> bool:
    depth = 0
    in_str = False
    esc = False
    for ch in s:
        if in_str:
            if esc:
                esc = False
            elif ch == "\\":
                esc = True
            elif ch == '"':
                in_str = False
            continue
        if ch == '"':
            in_str = True
            continue
        if ch == o:
            depth += 1
        elif ch == c:
            depth -= 1
            if depth < 0:
                return False
    return depth == 0

files = sorted(list(FW.glob("*.h")) + list(FW.glob("*.cpp")) + list(FW.glob("*.ino")))
texts = {f.name: f.read_text(encoding="utf-8") for f in files}

errors, warns = [], []

# 1) 括号配平
for name, raw in texts.items():
    code = strip_comments(raw)
    for o, c in [("{", "}"), ("(", ")")]:
        if not balanced(code, o, c):
            errors.append(f"{name}: {o}{c} 不配平")

# 2) 宏
defined = set()
for name, raw in texts.items():
    for m in re.finditer(r"^\s*#define\s+([A-Za-z_]\w*)", raw, re.M):
        defined.add(m.group(1))

enum_members = set()
for _n, _r in texts.items():
    for _m in re.finditer(r"enum\s+\w+\s*\{([^}]*)\}", strip_comments(_r)):
        for _item in _m.group(1).split(","):
            _name = _item.strip().split("=")[0].strip()
            if _name:
                enum_members.add(_name)

used_macros = set()
for name, raw in texts.items():
    code = strip_comments(raw)
    code = re.sub(r'"[^"]*"', '""', code)
    for m in re.finditer(r"\b([A-Z][A-Z0-9_]{2,})\b", code):
        used_macros.add(m.group(1))

# 只关心看起来像引脚/参数的宏
candidates = {m for m in used_macros if m.startswith(("PIN_", "PARAM_", "VBAT_", "PACK_", "L_", "R_", "M_", "PWM_", "CTRL_", "TELE_", "ADC_", "REC_", "LEGACY_", "FLAG_"))}
missing = candidates - defined - BUILTIN - enum_members
if missing:
    errors.append("引用了但没定义的宏: " + ", ".join(sorted(missing)))

unused = {d for d in defined if d.startswith(("PIN_", "PARAM_"))} - used_macros
if unused:
    warns.append("定义了但没用到: " + ", ".join(sorted(unused)))

# 3) 头文件声明 vs 实现
decls, impls = {}, {}
for name, raw in texts.items():
    code = strip_comments(raw)
    if name.endswith(".h"):
        for m in re.finditer(r"^\s*(?:void|int|bool|uint\d+_t|int\d+_t|float)\s+(\w+)\s*\([^;]*\)\s*;", code, re.M):
            decls[m.group(1)] = name
    else:
        for m in re.finditer(r"^\s*(?:void|int|bool|uint\d+_t|int\d+_t|float)\s+(\w+)\s*\([^;{]*\)\s*\{", code, re.M):
            impls[m.group(1)] = name

missing_impl = {k: v for k, v in decls.items() if k not in impls}
if missing_impl:
    errors.append("声明了但没有实现: " + ", ".join(f"{k}({v})" for k, v in missing_impl.items()))

# 4) 调用的项目函数是否声明
called = set()
for name, raw in texts.items():
    code = strip_comments(raw)
    for m in re.finditer(r"\b(link_\w+|motors_\w+)\s*\(", code):
        called.add(m.group(1))
known = set(decls) | set(impls)
undeclared = {c for c in called if c not in known}
if undeclared:
    errors.append("调用了但未声明/实现: " + ", ".join(sorted(undeclared)))

# 5) 引脚宏是否都定义
pins = {"M_L_PWM", "M_R_PWM", "PIN_BLE_TX", "PIN_BLE_RX", "PIN_VSENSE", "PIN_BUZZ", "PIN_LED", "PIN_KEY"}
need = {p for p in pins if p in texts["config.h"]}
missing_pin = {p for p in need if p not in defined}
if missing_pin:
    errors.append("配置里引用了未定义的引脚宏: " + ", ".join(sorted(missing_pin)))

# ---- 输出 ----
print(f"检查文件: {', '.join(texts)}")
print(f"宏定义 {len(defined)} 个，其中引脚/参数类 {len(candidates)} 个被引用")
print()
if errors:
    print("❌ 错误：")
    for e in errors:
        print("   -", e)
else:
    print("✅ 未发现结构性错误（括号/宏/函数声明与实现一致）")
if warns:
    print("⚠ 提示：")
    for w in warns:
        print("   -", w)

print()
print("注意：本检查不能替代编译。它只能发现'一定编不过'的问题，")
print("      发现不了类型错误、函数签名不匹配、库 API 用错。")
sys.exit(1 if errors else 0)
