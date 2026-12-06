# -*- coding: utf-8 -*-
"""一键：同步固件 + 文档到本地 repo，然后走 GitHub API 提交。

为什么不写成 .bat 调 PowerShell：
    powershell -ExecutionPolicy Bypass -Command "Invoke-Expression (Get-Content xxx.ps1)"
  这套组合是杀毒软件（火绒 / Defender）判"文件式无落地执行"的经典木马特征，
  push_repo.bat 就被火绒直接删了。本脚本全部在 Python 里完成，不起 PowerShell。

用法：
    双击 push_repo.bat
    或：  <python.exe> tools\sync_all.py          # 正常同步并提交
          <python.exe> tools\sync_all.py dry      # 只看会改什么，不提交

凭据来源优先级：
    1) 环境变量 GH_TOKEN
    2) 项目根目录的 github_token.txt（一行，只放 token 本身）
    3) Windows 凭据管理器（git credential fill）
"""

import base64
import os
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent          # ...\蓝牙小车\tools
ROOT = HERE.parent                              # ...\蓝牙小车
REPO = ROOT / "repo"
PIO = Path(r"C:\Users\26332\pio_bluecar")

REPO_FULL = "jyao-lin/lanyaxiaoche"
BRANCH = "main"
MESSAGE = "feat-firmware-2.3-robust-docs-and-motor-polarity"

sys.path.insert(0, str(HERE))
import gh_push  # noqa: E402  复用它的 api / scan / remote_tree（带重试）

try:
    sys.stdout.reconfigure(errors="replace")
except Exception:
    pass


# ---------------------------------------------------------------- 文件同步
def _copy(src: Path, dst: Path) -> None:
    if not src.exists():
        print(f"  ! 缺少源文件 {src}")
        return
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src, dst)
    print(f"  {src.name}  ->  {dst.relative_to(REPO).as_posix()}")


SKIP_DIRS = {".git", "__pycache__", "_w", ".gradle", "build", "node_modules",
             ".idea", ".vscode", ".pytest_cache"}


def _copy_tree(src: Path, dst: Path, exts=None, skip_suffix=()) -> int:
    """整目录复制（跳过缓存/版本库目录）。返回复制了几个文件。"""
    if not src.exists():
        print(f"  ! 缺少目录 {src}")
        return 0
    n = 0
    for p in sorted(src.rglob("*")):
        if not p.is_file():
            continue
        rel = p.relative_to(src)
        if any(part in SKIP_DIRS for part in rel.parts):
            continue
        if p.suffix.lower() in skip_suffix:
            continue
        if exts and p.suffix.lower() not in exts:
            continue
        tgt = dst / rel
        tgt.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(p, tgt)
        n += 1
    print(f"  {src.name}/ -> {dst.relative_to(REPO).as_posix()}/   ({n} files)")
    return n


def sync_files() -> None:
    print("=" * 44)
    print("  STEP 1/4  SYNC FIRMWARE")
    print("=" * 44)

    fw = REPO / "software" / "firmware"
    pio_src = REPO / "software" / "fw_pio" / "src"
    hwt = REPO / "software" / "hw_test"
    src = PIO / "src"
    var = PIO / "variants"

    for name in ("config.h", "link.cpp", "link.h", "motors.cpp",
                 "motors.h", "clock_hsi.cpp"):
        _copy(src / name, fw / name)
        _copy(src / name, pio_src / name)

    _copy(var / "firmware.ino", fw / "firmware.ino")
    _copy(var / "firmware.ino", pio_src / "main.cpp")
    _copy(var / "hw_test.ino", hwt / "hw_test.ino")
    _copy(var / "bt_probe.ino", hwt / "bt_probe.ino")

    print()
    print("=" * 44)
    print("  STEP 2/4  SYNC DOCS  (NN_*.md -> repo\\docs)")
    print("=" * 44)

    docs = REPO / "docs"
    docs.mkdir(parents=True, exist_ok=True)
    n = 0
    for p in sorted(ROOT.glob("*.md")):
        name = p.name
        # 只要 "两位数字 + 下划线" 开头的文档，排除课程备课方案等非交付物
        if len(name) >= 3 and name[0].isdigit() and name[1].isdigit() and name[2] == "_":
            _copy(p, docs / name)
            n += 1
    # 同名 docx（只收 NN_ 开头的，规则.docx / 教案 / 学习指南 属于课程材料，不上传）
    for p in sorted(ROOT.glob("*.docx")):
        name = p.name
        if len(name) >= 3 and name[0].isdigit() and name[1].isdigit() and name[2] == "_":
            _copy(p, docs / name)
    print(f"  docs synced: {n} files")

    print()
    print("=" * 44)
    print("  STEP 3/4  SYNC OTHER ARTIFACTS")
    print("=" * 44)

    # 工具脚本（PCB 出图、固件检查、同步推送脚本本身）
    _copy_tree(ROOT / "tools", REPO / "tools", skip_suffix=(".pyc",))

    # 前后端方向的工作
    _copy_tree(ROOT / "frontend-backend", REPO / "frontend-backend")

    # 嘉立创 EDA 工程源文件（PCB 加分项的原始工程，评委要看的）
    _copy_tree(ROOT / "PCB成品板" / "蓝牙小车_成品板",
               REPO / "hardware" / "eda_project")

    # 硬件配图
    for p in sorted((ROOT / "硬件").glob("*.png")):
        if "旧方案_勿用" in p.name:
            continue
        _copy(p, REPO / "hardware" / p.name)

    # 结构方向：项目根目录散落的零件模型
    #   Windows 的文件名匹配不区分大小写，*.sldprt 和 *.SLDPRT 会命中同一批文件，
    #   这里用集合去重，避免同一个文件被复制两遍（只会多打印一行，不影响结果）
    seen = set()
    for pat in ("*.sldprt", "*.SLDPRT", "*.sldasm", "*.SLDASM"):
        for p in sorted(ROOT.glob(pat)):
            if p.name.lower() in seen:
                continue
            seen.add(p.name.lower())
            _copy(p, REPO / "structure" / "solidworks" / p.name)


# ---------------------------------------------------------------- 凭据
def get_token():
    tok = os.environ.get("GH_TOKEN")
    if tok and tok.strip():
        return tok.strip(), "环境变量 GH_TOKEN"

    tf = ROOT / "github_token.txt"
    if tf.exists():
        t = tf.read_text(encoding="utf-8", errors="ignore").strip()
        if t:
            return t, str(tf)

    git = Path(r"C:\yao\Cherry Studio\resources\app.asar.unpacked"
               r"\resources\binaries\win32-x64\git\cmd\git.exe")
    if not git.exists():
        found = shutil.which("git")
        git = Path(found) if found else None
    if not git or not Path(git).exists():
        return None, None

    print("  从 Windows 凭据管理器取 token ...")
    try:
        r = subprocess.run(
            [str(git), "credential", "fill"],
            input="protocol=https\nhost=github.com\n\n",
            capture_output=True, text=True, timeout=90,
            env={**os.environ, "GIT_TERMINAL_PROMPT": "0"},
        )
        for line in r.stdout.splitlines():
            if line.startswith("password="):
                return line[len("password="):].strip(), "Windows 凭据管理器"
    except Exception as e:
        print(f"  ! git credential fill 失败: {e}")
    return None, None


# ---------------------------------------------------------------- 提交
def push(tok: str) -> int:
    head, tree_sha, remote = gh_push.remote_tree(REPO_FULL, BRANCH, tok)
    local = gh_push.scan(REPO)

    added = sorted(set(local) - set(remote))
    modified = sorted(p for p in set(local) & set(remote) if local[p][0] != remote[p])
    deleted = sorted(set(remote) - set(local))

    print(f"远端 HEAD {head[:8]}   远端文件 {len(remote)}   本地文件 {len(local)}")
    print(f"新增 {len(added)} / 修改 {len(modified)} / 删除 {len(deleted)}")
    for p in added:
        print("  +", p)
    for p in modified:
        print("  ~", p)
    for p in deleted:
        print("  -", p)

    if not (added or modified or deleted):
        print("没有变化，无需提交")
        return 0

    if len(sys.argv) > 1 and sys.argv[1].lower().startswith("dry"):
        print("（dry-run，未提交）")
        return 0

    todo = added + modified
    entries = []
    for i, p in enumerate(todo, 1):
        print(f"  上传 [{i}/{len(todo)}] {p}")
        blob = gh_push.api("POST", f"/repos/{REPO_FULL}/git/blobs", tok,
                           {"content": base64.b64encode(local[p][1]).decode(),
                            "encoding": "base64"})
        entries.append({"path": p, "mode": "100644", "type": "blob",
                        "sha": blob["sha"]})
    for p in deleted:
        entries.append({"path": p, "mode": "100644", "type": "blob", "sha": None})

    tree = gh_push.api("POST", f"/repos/{REPO_FULL}/git/trees", tok,
                       {"base_tree": tree_sha, "tree": entries})
    commit = gh_push.api("POST", f"/repos/{REPO_FULL}/git/commits", tok,
                         {"message": MESSAGE, "tree": tree["sha"],
                          "parents": [head]})
    gh_push.api("PATCH", f"/repos/{REPO_FULL}/git/refs/heads/{BRANCH}", tok,
                {"sha": commit["sha"], "force": False})

    print(f"新 commit {commit['sha'][:8]}  ->  {BRANCH} 已更新")
    print("OK")
    return 0


def main() -> int:
    sync_files()
    print()
    print("=" * 44)
    print("  STEP 4/4  COMMIT VIA GITHUB API")
    print("=" * 44)
    print()

    tok, how = get_token()
    if not tok:
        print("[X] 拿不到 GitHub token。三选一：")
        print("    1) 在项目根目录建 github_token.txt，里面只写一行 token")
        print("    2) 设环境变量 GH_TOKEN")
        print("    3) 让 Windows 凭据管理器里存有 github.com 的账号")
        return 2
    print(f"凭据: {how}")
    print()

    return push(tok)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except SystemExit:
        raise
    except Exception as e:
        print(f"[X] {e.__class__.__name__}: {e}")
        sys.exit(1)
