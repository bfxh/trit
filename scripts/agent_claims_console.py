"""agent_claims 的控制台降级打印（cp936 下不把闸门自己的判决打印崩掉）。"""

from __future__ import annotations

import sys


def _say(text: str) -> None:
    """中文 Windows 控制台是 cp936：判决文本里的 ⇒ 这类字符会把闸门自己崩掉
    （同一个 bug 今天犯了三次，所以这条从第一行就按降级打印写）。"""
    encoding = getattr(sys.stdout, "encoding", None) or "utf-8"
    try:
        print(text)
    except UnicodeEncodeError:
        print(text.encode(encoding, "replace").decode(encoding, "replace"))
