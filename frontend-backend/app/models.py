"""数据模型与业务常量。

刻意不用 ORM：一张表、五条 SQL，学生能逐行讲清楚。
"""

from dataclasses import dataclass, asdict
from datetime import datetime, timezone
from typing import Optional

# ---------- 业务常量（改这里就能改规则，不用翻代码）----------
ROOM_ID_DEFAULT = "general"
NICKNAME_MIN = 1
NICKNAME_MAX = 12
CONTENT_MAX = 500
HISTORY_LIMIT = 50
RECALL_WINDOW_SECONDS = 120


@dataclass
class Message:
    """一条消息。

    字段与《备课方案》约定的消息格式一一对应：
    id / room_id / sender / content / created_at （+ recalled 用于撤回）
    """
    id: str
    room_id: str
    sender: str
    content: str
    created_at: str
    recalled: int = 0            # 0 正常 / 1 已撤回（保留原记录，不物理删除）

    def to_dict(self) -> dict:
        d = asdict(self)
        d["recalled"] = bool(self.recalled)
        # 撤回后前端不应再显示原文
        if d["recalled"]:
            d["content"] = "（该消息已撤回）"
        return d


def now_iso() -> str:
    """服务器统一时间（UTC，ISO8601，秒级）。"""
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def parse_iso(s: str) -> datetime:
    return datetime.fromisoformat(s)
