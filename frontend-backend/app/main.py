"""FastAPI 入口：只负责"接请求、交给 service、返回结果"。

接口（与《业务说明 v1》一致）：
  GET  /health                     健康检查
  GET  /messages?room_id=&limit=   读最近 50 条历史
  POST /messages                   发一条消息（REST，便于测试与调试）
  POST /messages/{id}/recall       撤回（限本人 + 2 分钟内）
  WS   /ws/{room_id}?nickname=     实时收发

运行：uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
"""

import json
from contextlib import asynccontextmanager
from typing import Dict, List, Set

from fastapi import FastAPI, HTTPException, Query, WebSocket, WebSocketDisconnect
from fastapi.responses import HTMLResponse
from pathlib import Path

from . import repository as repo
from .models import HISTORY_LIMIT, Message
from .service import BizError, build_message, can_recall, validate_nickname


@asynccontextmanager
async def lifespan(_app: FastAPI):
    """启动时建表（幂等），关闭时无需清理。"""
    repo.init_db()
    yield


app = FastAPI(title="蓝牙小车 · 前后端课程聊天室", version="1.0.0", lifespan=lifespan)
STATIC_DIR = Path(__file__).resolve().parent.parent / "static"


# ---------------- 连接管理 ----------------
class Hub:
    """房间 → 连接集合。进程内的内存集合，重启即清空（这正好用来讲"缓存"）。"""

    def __init__(self) -> None:
        self.rooms: Dict[str, Set[WebSocket]] = {}

    async def join(self, room: str, ws: WebSocket) -> None:
        self.rooms.setdefault(room, set()).add(ws)

    def leave(self, room: str, ws: WebSocket) -> None:
        self.rooms.get(room, set()).discard(ws)

    def online(self, room: str) -> int:
        return len(self.rooms.get(room, set()))

    async def broadcast(self, room: str, payload: dict) -> None:
        dead: List[WebSocket] = []
        for ws in list(self.rooms.get(room, set())):
            try:
                await ws.send_text(json.dumps(payload, ensure_ascii=False))
            except Exception:
                dead.append(ws)
        for ws in dead:
            self.leave(room, ws)


hub = Hub()


# ---------------- 页面 ----------------
@app.get("/", response_class=HTMLResponse)
def index() -> str:
    page = STATIC_DIR / "index.html"
    if page.exists():
        return page.read_text(encoding="utf-8")
    return "<h1>缺少 static/index.html</h1>"


# ---------------- 健康检查 ----------------
@app.get("/health")
def health() -> dict:
    return {"status": "ok", "service": "chat", "version": app.version}


# ---------------- 历史消息 ----------------
@app.get("/messages")
def list_messages(
    room_id: str = Query(default="general"),
    limit: int = Query(default=HISTORY_LIMIT, ge=1, le=200),
) -> dict:
    msgs = repo.recent_messages(room_id, limit)
    return {
        "room_id": room_id,
        "count": len(msgs),
        "messages": [m.to_dict() for m in msgs],
    }


# ---------------- 发送（REST）----------------
@app.post("/messages", status_code=201)
def post_message(payload: dict) -> dict:
    try:
        sender = validate_nickname(payload.get("sender"))
        msg = build_message(repo.new_id(), payload.get("room_id") or "general",
                            sender, payload.get("content"))
    except BizError as e:
        raise HTTPException(status_code=400, detail={"code": e.code, "message": e.message})

    repo.save_message(msg)
    return msg.to_dict()


# ---------------- 撤回 ----------------
@app.post("/messages/{msg_id}/recall")
def recall_message(msg_id: str, user: str = Query(...)) -> dict:
    msg = repo.get_message(msg_id)
    try:
        can_recall(msg, user)
    except BizError as e:
        # 409 = 规则冲突（重复撤回 / 超时）；403 = 无权限；404 = 不存在
        status = {"MSG_NOT_FOUND": 404, "NOT_OWNER": 403}.get(e.code, 409)
        raise HTTPException(status_code=status, detail={"code": e.code, "message": e.message})

    repo.mark_recalled(msg_id)
    return {"id": msg_id, "recalled": True}


# ---------------- 实时（WebSocket）----------------
@app.websocket("/ws/{room_id}")
async def ws_endpoint(websocket: WebSocket, room_id: str) -> None:
    # 用 query_params 直接取，避免不同 FastAPI 版本对 WebSocket 的 Query 支持差异
    nickname = websocket.query_params.get("nickname", "")
    try:
        who = validate_nickname(nickname)
    except BizError as e:
        await websocket.close(code=4001, reason=e.message)
        return

    await websocket.accept()
    await hub.join(room_id, websocket)

    # 进来先给历史，前端就能"刷新后仍看到记录"
    history = [m.to_dict() for m in repo.recent_messages(room_id)]
    await websocket.send_text(json.dumps(
        {"type": "history", "room_id": room_id, "messages": history}, ensure_ascii=False))
    await hub.broadcast(room_id, {"type": "system",
                                 "text": f"{who} 进入房间（在线 {hub.online(room_id)} 人）"})

    try:
        while True:
            raw = await websocket.receive_text()
            try:
                data = json.loads(raw)
            except json.JSONDecodeError:
                await websocket.send_text(json.dumps(
                    {"type": "error", "message": "消息不是合法 JSON"}, ensure_ascii=False))
                continue

            kind = data.get("type", "send")

            if kind == "send":
                try:
                    msg = build_message(repo.new_id(), room_id, who, data.get("content"))
                except BizError as e:
                    await websocket.send_text(json.dumps(
                        {"type": "error", "code": e.code, "message": e.message},
                        ensure_ascii=False))
                    continue
                repo.save_message(msg)
                await hub.broadcast(room_id, {"type": "message", "message": msg.to_dict()})

            elif kind == "recall":
                msg = repo.get_message(data.get("id", ""))
                try:
                    can_recall(msg, who)
                except BizError as e:
                    await websocket.send_text(json.dumps(
                        {"type": "error", "code": e.code, "message": e.message},
                        ensure_ascii=False))
                    continue
                repo.mark_recalled(msg.id)
                await hub.broadcast(room_id, {"type": "recalled", "id": msg.id})

            else:
                await websocket.send_text(json.dumps(
                    {"type": "error", "message": f"未知事件类型 {kind}"}, ensure_ascii=False))

    except WebSocketDisconnect:
        pass
    finally:
        hub.leave(room_id, websocket)
        await hub.broadcast(room_id, {"type": "system",
                                     "text": f"{who} 离开房间（在线 {hub.online(room_id)} 人）"})
