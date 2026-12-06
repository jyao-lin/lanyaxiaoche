"""数据访问层：SQLite 一张表 + 索引。

设计说明（答辩会被问）：
- 用 SQLite 是因为"服务器重启后消息还在"，文件型数据库零部署；
- room_id + created_at 建组合索引，是因为最常用的查询是"某房间最近 50 条"；
- 撤回不删记录，只把 recalled 置 1 —— 保留审计痕迹，也避免"删了别人还在看"。
"""

import sqlite3
import uuid
from pathlib import Path
from typing import List, Optional

from .models import HISTORY_LIMIT, Message, now_iso

DB_PATH = Path(__file__).resolve().parent.parent / "chat.db"

SCHEMA = """
CREATE TABLE IF NOT EXISTS messages (
    id         TEXT PRIMARY KEY,
    room_id    TEXT NOT NULL,
    sender     TEXT NOT NULL,
    content    TEXT NOT NULL,
    created_at TEXT NOT NULL,
    recalled   INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_room_time ON messages (room_id, created_at DESC);
"""


def _conn(db_path: Optional[Path] = None) -> sqlite3.Connection:
    path = db_path or DB_PATH
    conn = sqlite3.connect(path)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA journal_mode=WAL;")
    return conn


def init_db(db_path: Optional[Path] = None) -> None:
    with _conn(db_path) as conn:
        conn.executescript(SCHEMA)


def new_id() -> str:
    """唯一消息编号（时间有序，便于排序排查）。"""
    return uuid.uuid4().hex[:12]


def save_message(msg: Message, db_path: Optional[Path] = None) -> None:
    with _conn(db_path) as conn:
        conn.execute(
            "INSERT INTO messages (id, room_id, sender, content, created_at, recalled)"
            " VALUES (?, ?, ?, ?, ?, ?)",
            (msg.id, msg.room_id, msg.sender, msg.content, msg.created_at, msg.recalled),
        )


def get_message(msg_id: str, db_path: Optional[Path] = None) -> Optional[Message]:
    with _conn(db_path) as conn:
        row = conn.execute("SELECT * FROM messages WHERE id = ?", (msg_id,)).fetchone()
    return _row_to_message(row) if row else None


def recent_messages(room_id: str, limit: int = HISTORY_LIMIT,
                    db_path: Optional[Path] = None) -> List[Message]:
    """最近 N 条，按时间正序返回（前端直接 append 即可）。"""
    with _conn(db_path) as conn:
        rows = conn.execute(
            "SELECT * FROM messages WHERE room_id = ? ORDER BY created_at DESC, rowid DESC LIMIT ?",
            (room_id, limit),
        ).fetchall()
    return [_row_to_message(r) for r in reversed(rows)]


def mark_recalled(msg_id: str, db_path: Optional[Path] = None) -> None:
    """只改标记，不删内容。"""
    with _conn(db_path) as conn:
        conn.execute(
            "UPDATE messages SET recalled = 1 WHERE id = ?", (msg_id,)
        )


def _row_to_message(row: sqlite3.Row) -> Message:
    return Message(
        id=row["id"],
        room_id=row["room_id"],
        sender=row["sender"],
        content=row["content"],
        created_at=row["created_at"],
        recalled=row["recalled"],
    )
