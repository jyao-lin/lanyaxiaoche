"""业务规则：所有"什么算合法"都集中在这里。

为什么单独一层：界面、网络、存储都可能换，但"昵称不能为空""两分钟内才能撤回"
这类规则不该散落在各处。测试也只测这一层最省事。
"""

from datetime import datetime, timezone
from .models import (
    CONTENT_MAX, NICKNAME_MAX, NICKNAME_MIN,
    RECALL_WINDOW_SECONDS, Message, now_iso, parse_iso,
)


class BizError(Exception):
    """业务规则不通过。code 用于接口返回，message 给人看。"""

    def __init__(self, code: str, message: str):
        super().__init__(message)
        self.code = code
        self.message = message


# ---------------- 昵称 ----------------
def validate_nickname(name: str | None) -> str:
    """校验并规范化昵称。

    规则（对应课程「三个测试」）：
      1. 不能为空 / 不能只有空格
      2. 长度 1..12
      3. 不能含空白、换行、逗号、分号（避免破坏协议与展示）
    返回去掉首尾空格后的昵称。
    """
    if name is None:
        raise BizError("NICK_EMPTY", "昵称不能为空")

    cleaned = name.strip()
    if cleaned == "":
        raise BizError("NICK_EMPTY", "昵称不能为空")
    if len(cleaned) > NICKNAME_MAX:
        raise BizError("NICK_TOO_LONG", f"昵称不能超过 {NICKNAME_MAX} 个字符")
    if len(cleaned) < NICKNAME_MIN:
        raise BizError("NICK_EMPTY", "昵称不能为空")

    for ch in cleaned:
        if ch.isspace() or ch in ",;":
            raise BizError("NICK_BAD_CHAR", "昵称不能包含空格、换行、逗号或分号")
    return cleaned


# ---------------- 消息内容 ----------------
def validate_content(text: str | None) -> str:
    if text is None:
        raise BizError("MSG_EMPTY", "消息不能为空")
    cleaned = text.strip()
    if cleaned == "":
        raise BizError("MSG_EMPTY", "消息不能为空")
    if len(cleaned) > CONTENT_MAX:
        raise BizError("MSG_TOO_LONG", f"消息不能超过 {CONTENT_MAX} 个字符")
    return cleaned


# ---------------- 撤回 ----------------
def can_recall(msg: Message | None, requester: str, now: datetime | None = None) -> None:
    """不满足条件就抛 BizError。

    规则（课程第三课的原题）：
      - 只有发送者本人可以撤回
      - 两分钟内
      - 已经撤回过的不能再撤（数据不再变化）
    """
    if msg is None:
        raise BizError("MSG_NOT_FOUND", "消息不存在")
    if msg.sender != requester:
        raise BizError("NOT_OWNER", "只能撤回自己发送的消息")
    if msg.recalled:
        raise BizError("ALREADY_RECALLED", "该消息已经撤回过了")

    now = now or datetime.now(timezone.utc)
    sent = parse_iso(msg.created_at)
    if sent.tzinfo is None:
        sent = sent.replace(tzinfo=timezone.utc)
    if (now - sent).total_seconds() > RECALL_WINDOW_SECONDS:
        raise BizError("RECALL_EXPIRED", f"超过 {RECALL_WINDOW_SECONDS} 秒，不能撤回")


# ---------------- 组装 ----------------
def build_message(msg_id: str, room_id: str, sender: str, content: str) -> Message:
    """校验 + 组装一条待入库的消息。"""
    return Message(
        id=msg_id,
        room_id=room_id,
        sender=validate_nickname(sender),
        content=validate_content(content),
        created_at=now_iso(),
        recalled=0,
    )
