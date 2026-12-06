"""通用下载器（支持断点续传与重试）

用法：
    python tools/dl.py <url> <输出文件> [--expect-min-mb N] [--retries N]
"""

import os
import sys
import time
import urllib.request


def human(n: float) -> str:
    return f"{n/1048576:.1f} MB"


def fetch_once(url: str, out: str) -> tuple[bool, str]:
    existing = os.path.getsize(out) if os.path.exists(out) else 0
    headers = {"User-Agent": "Mozilla/5.0 (build-helper)"}
    if existing:
        headers["Range"] = f"bytes={existing}-"

    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=60) as r:
        total = int(r.headers.get("Content-Length") or 0) + existing
        mode = "ab" if r.status == 206 and existing else "wb"
        if mode == "wb":
            existing = 0
        got = existing
        last = 0.0
        with open(out, mode) as f:
            while True:
                chunk = r.read(1 << 20)
                if not chunk:
                    break
                f.write(chunk)
                got += len(chunk)
                now = time.time()
                if now - last > 3:
                    last = now
                    pct = got / total * 100 if total else 0
                    print(f"  {human(got)} / {human(total)}  {pct:5.1f}%", flush=True)

    size = os.path.getsize(out)
    if total and size < total:
        return False, f"不完整 {human(size)}/{human(total)}"
    return True, human(size)


def main() -> int:
    if len(sys.argv) < 3:
        print("usage: dl.py <url> <out> [--expect-min-mb N] [--retries N]")
        return 2

    url, out = sys.argv[1], sys.argv[2]
    min_mb = 0.0
    retries = 5
    if "--expect-min-mb" in sys.argv:
        min_mb = float(sys.argv[sys.argv.index("--expect-min-mb") + 1])
    if "--retries" in sys.argv:
        retries = int(sys.argv[sys.argv.index("--retries") + 1])

    os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)

    for attempt in range(1, retries + 1):
        try:
            ok, info = fetch_once(url, out)
            if ok:
                size_mb = os.path.getsize(out) / 1048576
                print(f"OK {out}  {info}")
                if min_mb and size_mb < min_mb:
                    print(f"WARN 小于预期 {min_mb} MB")
                    return 3
                return 0
            print(f"  第 {attempt} 次不完整：{info}，继续续传…")
        except Exception as e:
            print(f"  第 {attempt} 次失败：{type(e).__name__}: {str(e)[:90]}")
        time.sleep(2)

    print("FAIL 多次尝试仍未完成")
    return 1


if __name__ == "__main__":
    sys.exit(main())
