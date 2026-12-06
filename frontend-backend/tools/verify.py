"""真实运行验证脚本：HTTP + WebSocket 全链路。

运行前需先启动服务：
    python -m uvicorn app.main:app --host 127.0.0.1 --port 8123
然后：
    python ../_run/verify.py
"""

import asyncio
import json
import sys

import httpx
import websockets

BASE = "http://127.0.0.1:8123"
WS_BASE = "ws://127.0.0.1:8123/ws/general?nickname="

ok_count = 0
fail_count = 0


def check(name, cond, extra=""):
    global ok_count, fail_count
    if cond:
        ok_count += 1
        print(f"[PASS] {name} {extra}")
    else:
        fail_count += 1
        print(f"[FAIL] {name} {extra}")


async def rest_part():
    async with httpx.AsyncClient(base_url=BASE, timeout=10) as c:
        r = await c.get("/health")
        check("GET /health 返回 200", r.status_code == 200, str(r.json()))

        r = await c.post("/messages", json={"sender": "小明", "content": "晚上训练吗？"})
        check("POST /messages 返回 201", r.status_code == 201)
        mid = r.json()["id"]
        check("中文正确入库", r.json()["sender"] == "小明" and r.json()["content"] == "晚上训练吗？",
              f"sender={r.json()['sender']}")

        r = await c.post("/messages", json={"sender": "小明", "content": "   "})
        check("空消息被拒 400", r.status_code == 400 and r.json()["detail"]["code"] == "MSG_EMPTY")

        r = await c.get("/messages", params={"room_id": "general", "limit": 50})
        check("历史可读", r.status_code == 200 and r.json()["count"] >= 1,
              f"count={r.json()['count']}")

        r = await c.post(f"/messages/{mid}/recall", params={"user": "小红"})
        check("他人撤回被拒 403", r.status_code == 403 and r.json()["detail"]["code"] == "NOT_OWNER")

        r = await c.post(f"/messages/{mid}/recall", params={"user": "小明"})
        check("本人撤回成功 200", r.status_code == 200 and r.json()["recalled"] is True)

        r = await c.post(f"/messages/{mid}/recall", params={"user": "小明"})
        check("重复撤回 409", r.status_code == 409 and r.json()["detail"]["code"] == "ALREADY_RECALLED")

        r = await c.get("/messages", params={"room_id": "general"})
        m = r.json()["messages"][0]
        check("撤回后前端内容被替换", m["recalled"] is True and "撤回" in m["content"], m["content"])

        r = await c.get("/")
        check("首页可访问", r.status_code == 200 and "聊天室" in r.text)


async def recv_until(ws, wanted: str, timeout=5):
    """跳过 history/system 等事件，直到拿到指定 type。"""
    while True:
        raw = await asyncio.wait_for(ws.recv(), timeout)
        data = json.loads(raw)
        if data.get("type") == wanted:
            return data


async def ws_part():
    async with websockets.connect(WS_BASE + "小明") as a, websockets.connect(WS_BASE + "小红") as b:
        # 连上后各自先收到 history + system
        h = await recv_until(a, "history")
        check("WS 连上先收到历史", "messages" in h, f"{len(h['messages'])} 条")

        await a.send(json.dumps({"type": "send", "content": "WS 实时测试"}))
        got = await recv_until(b, "message")
        check("B 实时收到 A 的消息", got["message"]["content"] == "WS 实时测试")

        # A 也应该收到自己发的消息（广播包含发送者）
        own = await recv_until(a, "message")
        check("发送者也收到广播", own["message"]["content"] == "WS 实时测试")

        mid = got["message"]["id"]
        await a.send(json.dumps({"type": "recall", "id": mid}))
        r = await recv_until(b, "recalled")
        check("撤回事件广播到 B", r["id"] == mid)

        # 非法昵称：服务器应直接关连接
        try:
            async with websockets.connect(WS_BASE + "") as bad:
                await recv_until(bad, "history", timeout=3)
            check("空昵称应被拒绝", False)
        except Exception as e:
            check("空昵称连接被拒", True, type(e).__name__)


async def main():
    await rest_part()
    await ws_part()
    print(f"\n结果：通过 {ok_count} 项，失败 {fail_count} 项")
    return 1 if fail_count else 0


if __name__ == "__main__":
    sys.exit(asyncio.run(main()))
