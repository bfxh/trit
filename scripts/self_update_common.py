#!/usr/bin/env python3
"""self_update 公共底座：进程输出编码、git 命令包装与整数判定。"""

from __future__ import annotations

import pathlib
import subprocess
import sys


def say(text: str) -> None:
    encoding = getattr(sys.stdout, "encoding", None) or "utf-8"
    try:
        print(text)
    except UnicodeEncodeError:
        print(text.encode(encoding, "replace").decode(encoding, "replace"))


def git(root: pathlib.Path, *args: str) -> tuple[int, str]:
    proc = subprocess.run(
        ["git", "-C", str(root), *args],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    return proc.returncode, proc.stdout.decode("utf-8", "replace")


def _is_int(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)
