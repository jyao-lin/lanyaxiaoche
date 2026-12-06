"""通过 GitHub API 同步本地目录到远端分支（替代 git push）。

为什么不直接 git push：本机 git 到 github.com:443 的连接会被重置，
但 Python 的 HTTPS 正常，所以走 REST API。

用法：
    set GH_TOKEN=xxx            # 或在环境变量里给
    python tools/gh_push.py jyao-lin/lanyaxiaoche main "commit message" [--repo-dir .] [--dry-run]

做了什么：
  1. 取远端分支 HEAD 的 tree（path -> blob sha）
  2. 扫描本地目录，算 git blob sha（sha1("blob <len>\\0" + content)）
  3. 差集 = 新增/修改/删除
  4. 新增/修改的传 blob，删除的置 null，组装新 tree
  5. 建 commit（父提交 = 远端 HEAD），移动分支引用
"""

import argparse
import base64
import hashlib
import json
import os
import ssl
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

API = "https://api.github.com"
SKIP_DIRS = {".git", "__pycache__", ".pytest_cache", ".gradle", "build", "node_modules", "_w", ".idea", ".vscode"}
SKIP_SUFFIX = {".pyc", ".class", ".log", ".tmp"}


def token() -> str:
    env = os.environ.get("GH_TOKEN")
    if env:
        return env.strip()
    raise SystemExit("缺少 GH_TOKEN")


def api(method: str, path: str, tok: str, payload=None, tries: int = 6):
    """调 GitHub REST API。

    ⚠️ 校园网到 api.github.com 很不稳，常见的是传输半截被掐断：
        ssl.SSLEOFError: [SSL: UNEXPECTED_EOF_WHILE_READING]
        urllib.error.URLError: <urlopen error [WinError 10054] 远程主机强迫关闭>
    一次提交要发几十个请求（每个文件一个 blob），只要有一个被掐就全废。
    所以这里做指数退避重试：1s / 2s / 4s / 8s / 16s，最多 6 次。
    这些请求本身是幂等的（blob 按内容寻址，tree/commit 失败时不会移动分支），
    重试和重跑都不会写脏数据。
    """
    url = path if path.startswith("http") else API + path
    data = json.dumps(payload).encode() if payload is not None else None
    last = ""

    for attempt in range(tries):
        req = urllib.request.Request(url, data=data, method=method)
        req.add_header("Authorization", f"Bearer {tok}")
        req.add_header("Accept", "application/vnd.github+json")
        req.add_header("X-GitHub-Api-Version", "2022-11-28")
        req.add_header("User-Agent", "bluecar-sync")
        try:
            with urllib.request.urlopen(req, timeout=90) as r:
                body = r.read().decode()
                return json.loads(body) if body else {}
        except urllib.error.HTTPError as e:
            detail = e.read().decode(errors="ignore")[:300]
            # 5xx / 429 是服务端临时问题，重试；4xx 是自己的错，直接退出
            if (e.code >= 500 or e.code == 429) and attempt < tries - 1:
                last = f"HTTP {e.code}"
                wait = min(2 ** attempt, 30)
                print(f"  ! {method} {path.split('?')[0]} -> HTTP {e.code}，{wait}s 后重试 {attempt+1}/{tries-1}")
                time.sleep(wait)
                continue
            raise SystemExit(f"{method} {path} -> HTTP {e.code}: {detail}")
        except (urllib.error.URLError, ssl.SSLError, OSError) as e:
            last = f"{e.__class__.__name__}: {e}"
            if attempt < tries - 1:
                wait = min(2 ** attempt, 30)
                print(f"  ! {method} {path.split('?')[0]} 连接中断（{e.__class__.__name__}），{wait}s 后重试 {attempt+1}/{tries-1}")
                time.sleep(wait)
                continue
            raise SystemExit(f"{method} {path} 重试 {tries} 次仍失败: {last}")

    raise SystemExit(f"{method} {path} 失败: {last}")


def blob_sha(data: bytes) -> str:
    h = hashlib.sha1()
    h.update(b"blob %d\0" % len(data))
    h.update(data)
    return h.hexdigest()


def scan(root: Path) -> dict:
    """返回 path -> (blob_sha, bytes)"""
    out = {}
    for p in root.rglob("*"):
        if not p.is_file():
            continue
        rel = p.relative_to(root)
        if any(part in SKIP_DIRS for part in rel.parts):
            continue
        if p.suffix in SKIP_SUFFIX:
            continue
        data = p.read_bytes()
        out[rel.as_posix()] = (blob_sha(data), data)
    return out


def remote_tree(repo: str, branch: str, tok: str) -> tuple[str, str, dict]:
    ref = api("GET", f"/repos/{repo}/git/ref/heads/{branch}", tok)
    head = ref["object"]["sha"]
    commit = api("GET", f"/repos/{repo}/git/commits/{head}", tok)
    tree_sha = commit["tree"]["sha"]
    tree = api("GET", f"/repos/{repo}/git/trees/{tree_sha}?recursive=1", tok)
    files = {n["path"]: n["sha"] for n in tree.get("tree", []) if n["type"] == "blob"}
    return head, tree_sha, files


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("repo")
    ap.add_argument("branch")
    ap.add_argument("message")
    ap.add_argument("--repo-dir", default=".")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    tok = token()
    root = Path(args.repo_dir).resolve()

    head, tree_sha, remote = remote_tree(args.repo, args.branch, tok)
    local = scan(root)

    added = sorted(set(local) - set(remote))
    modified = sorted(p for p in set(local) & set(remote) if local[p][0] != remote[p])
    deleted = sorted(set(remote) - set(local))

    print(f"远端 HEAD {head[:8]}  远端文件 {len(remote)}  本地文件 {len(local)}")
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
    if args.dry_run:
        print("（dry-run，未提交）")
        return 0

    entries = []
    for p in added + modified:
        blob = api("POST", f"/repos/{args.repo}/git/blobs", tok,
                   {"content": base64.b64encode(local[p][1]).decode(), "encoding": "base64"})
        entries.append({"path": p, "mode": "100644", "type": "blob", "sha": blob["sha"]})
        print(f"  blob {p} -> {blob['sha'][:8]}")
    for p in deleted:
        entries.append({"path": p, "mode": "100644", "type": "blob", "sha": None})

    tree = api("POST", f"/repos/{args.repo}/git/trees", tok,
               {"base_tree": tree_sha, "tree": entries})
    commit = api("POST", f"/repos/{args.repo}/git/commits", tok,
                 {"message": args.message, "tree": tree["sha"], "parents": [head]})
    api("PATCH", f"/repos/{args.repo}/git/refs/heads/{args.branch}", tok,
        {"sha": commit["sha"], "force": False})

    print(f"新 commit {commit['sha'][:8]}  ->  {args.branch} 已更新")
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
