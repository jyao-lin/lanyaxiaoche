"""第一周课后作业：为"昵称检查函数"补三个测试。

课程要求：正常昵称 / 空昵称 / 过长昵称，并说清每个测试保护什么规则。
每个测试的 docstring 就是"它保护什么"的答案，答辩直接念。
"""

import pytest

from app.service import BizError, validate_nickname


def test_normal_nickname_is_accepted():
    """保护规则：合法昵称必须被原样接受（不能误伤正常用户）。

    这是"正向用例"——很多人只写失败用例，结果把规则写得太严，
    真实用户一进来就被拒绝。
    """
    assert validate_nickname("小明") == "小明"
    assert validate_nickname("A") == "A"                 # 下边界：1 个字符
    assert validate_nickname("一二三四五六") == "一二三四五六"


def test_nickname_is_trimmed():
    """保护规则：首尾空格自动去掉，用户不该因为多打一个空格被拒。

    注意：这条只去掉"首尾"，中间有空格仍然是非法（见下一条）。
    """
    assert validate_nickname("  小明  ") == "小明"


@pytest.mark.parametrize("bad", ["", "   ", None])
def test_empty_nickname_is_rejected(bad):
    """保护规则：昵称不能为空。

    为什么重要：空昵称会破坏前端展示（谁发的？）、也会让"按昵称区分人"失效，
    后端的撤回权限判断依赖昵称，空昵称会让两个人看起来是同一个人。
    """
    with pytest.raises(BizError) as e:
        validate_nickname(bad)
    assert e.value.code == "NICK_EMPTY"


def test_too_long_nickname_is_rejected():
    """保护规则：昵称长度上限 12（下边界 12 通过，13 被拒）。

    为什么重要：长度不受限会撑破界面布局，也能被用来搞"昵称轰炸"。
    这里同时测了边界两侧，避免"写成 >= 还是 >"这类经典错误。
    """
    assert validate_nickname("a" * 12) == "a" * 12        # 上边界：通过
    with pytest.raises(BizError) as e:
        validate_nickname("a" * 13)
    assert e.value.code == "NICK_TOO_LONG"


def test_nickname_with_space_or_separator_is_rejected():
    """保护规则：昵称不能含空格、换行、逗号、分号。

    为什么重要：这几种字符会破坏"消息格式"和日志的可读性，
    也会让后续按逗号切分的代码产生歧义。
    """
    for bad in ["小 明", "小\n明", "小,明", "小;明"]:
        with pytest.raises(BizError) as e:
            validate_nickname(bad)
        assert e.value.code == "NICK_BAD_CHAR"
