"""接口测试：向真实接口发请求，检查返回与数据变化（课程"测试只讲三类"之一）。

用 FastAPI 的 TestClient，不需要真的起服务器。
运行：pytest tests/test_api.py -v
"""

import pytest
from fastapi.testclient import TestClient

from app.main import app


@pytest.fixture()
def client(tmp_path, monkeypatch):
    """每个测试用独立的临时数据库，避免互相污染。"""
    import app.repository as repo
    monkeypatch.setattr(repo, "DB_PATH", tmp_path / "test.db")
    repo.init_db()
    with TestClient(app) as c:
        yield c


def test_health(client):
    r = client.get("/health")
    assert r.status_code == 200
    assert r.json()["status"] == "ok"


def test_post_message_success(client):
    r = client.post("/messages", json={"sender": "小明", "content": "晚上训练吗？"})
    assert r.status_code == 201
    body = r.json()
    assert body["sender"] == "小明"
    assert body["content"] == "晚上训练吗？"
    assert body["id"]


def test_post_message_failure(client):
    """失败用例：空内容必须被拒绝，且返回可读的错误码。"""
    r = client.post("/messages", json={"sender": "小明", "content": "   "})
    assert r.status_code == 400
    assert r.json()["detail"]["code"] == "MSG_EMPTY"


def test_history_returns_saved_messages(client):
    client.post("/messages", json={"sender": "小明", "content": "第一条"})
    client.post("/messages", json={"sender": "小红", "content": "第二条"})
    r = client.get("/messages", params={"room_id": "general"})
    assert r.status_code == 200
    data = r.json()
    assert data["count"] == 2
    # 按时间正序返回
    assert [m["content"] for m in data["messages"]] == ["第一条", "第二条"]


def test_history_limit(client):
    for i in range(5):
        client.post("/messages", json={"sender": "小明", "content": f"m{i}"})
    r = client.get("/messages", params={"room_id": "general", "limit": 3})
    assert r.json()["count"] == 3


def test_recall_by_owner(client):
    mid = client.post("/messages",
                      json={"sender": "小明", "content": "要撤回"}).json()["id"]
    r = client.post(f"/messages/{mid}/recall", params={"user": "小明"})
    assert r.status_code == 200
    assert r.json()["recalled"] is True

    # 再查历史：内容应被替换为提示语
    hist = client.get("/messages").json()["messages"]
    assert hist[0]["recalled"] is True
    assert "撤回" in hist[0]["content"]


def test_recall_by_other_user_forbidden(client):
    mid = client.post("/messages",
                      json={"sender": "小明", "content": "不许撤"}).json()["id"]
    r = client.post(f"/messages/{mid}/recall", params={"user": "小红"})
    assert r.status_code == 403
    assert r.json()["detail"]["code"] == "NOT_OWNER"


def test_recall_twice_conflict(client):
    mid = client.post("/messages",
                      json={"sender": "小明", "content": "撤两次"}).json()["id"]
    assert client.post(f"/messages/{mid}/recall", params={"user": "小明"}).status_code == 200
    r = client.post(f"/messages/{mid}/recall", params={"user": "小明"})
    assert r.status_code == 409
    assert r.json()["detail"]["code"] == "ALREADY_RECALLED"


def test_recall_missing_returns_404(client):
    r = client.post("/messages/nope/recall", params={"user": "小明"})
    assert r.status_code == 404
    assert r.json()["detail"]["code"] == "MSG_NOT_FOUND"
