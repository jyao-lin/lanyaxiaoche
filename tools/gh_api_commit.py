"""通过 GitHub API 提交文件改动（当 git 的 443 通道被阻断时使用）。

用法：
    python tools/gh_api_commit.py <owner/repo> <branch> <commit-message> <file1> [file2 ...]

凭据从 `_w/cred_out.txt`（git credential fill 的输出）读取，不打印到控制台。
"""

import base64
import os
import json
import sys
import urllib.error
import urllib.request
from pathlib import Path

API = "https://api.github.com"


def load_token(cred_path: Path) -> str:
    for line in cred_path.read_text(encoding="utf-8", errors="ignore").splitlines():
        if line.startswith("password="):
            return line.split("=", 1)[1].strip()
    raise SystemExit("没找到 password 字段")


def call(method: str, url: str, token: str, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(url, data=data, method=method)
    req.add_header("Authorization", f"Bearer {token}")
    req.add_header("Accept", "application/vnd.github+json")
    req.add_header("X-GitHub-Api-Version", "2022-11-28")
    req.add_header("User-Agent", "bluecar-build")
    try:
        with urllib.request.urlopen(req, timeout=45) as r:
            body = r.read().decode()
            return json.loads(body) if body else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode()[:300]
        raise SystemExit(f"{method} {url} -> HTTP {e.code}: {detail}")


def main() -> int:
    if len(sys.argv) < 5:
        print(__doc__)
        return 2

    repo, branch, message = sys.argv[1], sys.argv[2], sys.argv[3]
    files = sys.argv[4:]

    token = load_token(Path(os.environ.get("GH_CRED_FILE", "_w/cred_out.txt")))

    ref = call("GET", f"{API}/repos/{repo}/git/ref/heads/{branch}", token)
    head_sha = ref["object"]["sha"]
    print(f"远端 HEAD: {head_sha[:8]}")

    commit = call("GET", f"{API}/repos/{repo}/git/commits/{head_sha}", token)
    base_tree = commit["tree"]["sha"]

    tree_items = []
    for f in files:
        p = Path(f)
        try:
            rel = p.resolve().relative_to(Path.cwd().resolve())
        except ValueError:
            rel = Path(p.name)
        content_b64 = base64.b64encode(p.read_bytes()).decode()
        blob = call("POST", f"{API}/repos/{repo}/git/blobs", token,
                    {"content": content_b64, "encoding": "base64"})
        print(f"  blob {f} -> {blob['sha'][:8]}")
        tree_items.append({"path": rel.as_posix(), "mode": "100644",
                           "type": "blob", "sha": blob["sha"]})

    tree = call("POST", f"{API}/repos/{repo}/git/trees", token,
                {"base_tree": base_tree, "tree": tree_items})
    print(f"新 tree: {tree['sha'][:8]}")

    new_commit = call("POST", f"{API}/repos/{repo}/git/commits", token,
                      {"message": message, "tree": tree["sha"],
                       "parents": [head_sha]})
    print(f"新 commit: {new_commit['sha'][:8]}")

    updated = call("PATCH", f"{API}/repos/{repo}/git/refs/heads/{branch}", token,
                   {"sha": new_commit["sha"], "force": False})
    print(f"分支 {branch} 已指向 {updated['object']['sha'][:8]}")
    print("OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
