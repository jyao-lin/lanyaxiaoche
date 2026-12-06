"""消息内容校验 + 撤回规则的边界测试（第三周作业）。

课程重点：「撤回」这个看起来只是一个按钮的功能，实际牵动
数据、业务规则、接口和页面四层。这里只测业务规则层。
"""

from datetime import datetime, timedelta, timezone

import pytest

from app.models import Message, now_iso
from app.service import BizError, can_recall, validate_content


# ---------------- 消息内容 ----------------
def test_content_normal():
    assert validate_content("晚上训练吗？") == "晚上训练吗？"


@pytest.mark.parametrize("bad", ["", "   ", None])
def test_content_empty_rejected(bad):
    with pytest.raises(BizError) as e:
        validate_content(bad)
    assert e.value.code == "MSG_EMPTY"


def test_content_too_long_rejected():
    assert validate_content("字" * 500)              # 正好 500，通过
    with pytest.raises(BizError) as e:
        validate_content("字" * 501)
    assert e.value.code == "MSG_TOO_LONG"


# ---------------- 撤回规则 ----------------
def make_msg(sender="小明", seconds_ago=0, recalled=0) -> Message:
    t = datetime.now(timezone.utc) - timedelta(seconds=seconds_ago)
    return Message(id="m1", room_id="general", sender=sender,
                   content="晚上训练吗？", created_at=t.isoformat(), recalled=recalled)


def test_owner_can_recall_within_window():
    """本人 + 2 分钟内 → 允许。"""
    can_recall(make_msg(seconds_ago=10), "小明")      # 不抛异常即通过


def test_other_user_cannot_recall():
    """非本人 → NOT_OWNER。保护"别人不能删我的消息"。"""
    with pytest.raises(BizError) as e:
        can_recall(make_msg(seconds_ago=10), "小红")
    assert e.value.code == "NOT_OWNER"


def test_recall_after_window_rejected():
    """超过 120 秒 → RECALL_EXPIRED。边界：121 秒必须失败。"""
    with pytest.raises(BizError) as e:
        can_recall(make_msg(seconds_ago=121), "小明")
    assert e.value.code == "RECALL_EXPIRED"


def test_recall_twice_rejected():
    """已撤回的再撤 → ALREADY_RECALLED，且数据不再变化。"""
    with pytest.raises(BizError) as e:
        can_recall(make_msg(seconds_ago=10, recalled=1), "小明")
    assert e.value.code == "ALREADY_RECALLED"


def test_recall_missing_message():
    """消息不存在 → MSG_NOT_FOUND（而不是静默成功）。"""
    with pytest.raises(BizError) as e:
        can_recall(None, "小明")
    assert e.value.code == "MSG_NOT_FOUND"
