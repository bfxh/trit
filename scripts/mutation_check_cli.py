"""mutation_check 的命令行参数解析（纯参数 → 结构化选项，不触碰仓库状态）。"""

from __future__ import annotations

import re
import sys


def parse_shard(text: str) -> tuple[int, int]:
    match = re.fullmatch(r"(\d+)/(\d+)", text.strip())
    if not match:
        print(f"--shard 形状不对: {text!r}（要 i/n，例如 1/4）⇒ 用法错误", file=sys.stderr)
        raise SystemExit(2)
    i, n = int(match.group(1)), int(match.group(2))
    if n < 1 or not 1 <= i <= n:
        print(f"--shard 越界: {text!r}（要 1 ≤ i ≤ n，n ≥ 1）⇒ 用法错误", file=sys.stderr)
        raise SystemExit(2)
    return i, n


def parse_partition(text: str) -> int:
    match = re.fullmatch(r"\d+", text.strip())
    if not match or int(match.group(0)) < 1:
        print(f"--partition 形状不对: {text!r}（要正整数，例如 4）⇒ 用法错误", file=sys.stderr)
        raise SystemExit(2)
    return int(match.group(0))


def parse_parallel(text: str) -> int:
    match = re.fullmatch(r"\d+", text.strip())
    if not match or int(match.group(0)) < 1:
        print(f"--parallel 形状不对: {text!r}（要正整数，例如 4；1 就是单跑）⇒ 用法错误", file=sys.stderr)
        raise SystemExit(2)
    return int(match.group(0))


def parse_args(argv: list[str]) -> tuple[list[str], str, tuple[int, int] | None, int, str, list[str], int, bool]:
    pkgs: list[str] = []
    only = ""
    shard: tuple[int, int] | None = None
    partition = 0
    logs = ""
    files: list[str] = []
    parallel = 0
    gate_scope = False
    rest = list(argv)
    while rest:
        arg = rest.pop(0)
        if arg == "--gate-scope":
            gate_scope = True
        elif arg == "--pkg" and rest:
            pkgs.append(rest.pop(0))
        elif arg.startswith("--pkg="):
            pkgs.append(arg.split("=", 1)[1])
        elif arg == "--only" and rest:
            only = rest.pop(0)
        elif arg.startswith("--only="):
            only = arg.split("=", 1)[1]
        elif arg == "--shard" and rest:
            shard = parse_shard(rest.pop(0))
        elif arg.startswith("--shard="):
            shard = parse_shard(arg.split("=", 1)[1])
        elif arg == "--parallel" and rest:
            parallel = parse_parallel(rest.pop(0))
        elif arg.startswith("--parallel="):
            parallel = parse_parallel(arg.split("=", 1)[1])
        elif arg == "--partition" and rest:
            partition = parse_partition(rest.pop(0))
        elif arg.startswith("--partition="):
            partition = parse_partition(arg.split("=", 1)[1])
        elif arg == "--logs" and rest:
            logs = rest.pop(0)
        elif arg.startswith("--logs="):
            logs = arg.split("=", 1)[1]
        elif arg == "--files" and rest:
            files = [part for part in rest.pop(0).split(",") if part]
        elif arg.startswith("--files="):
            files = [part for part in arg.split("=", 1)[1].split(",") if part]
        else:
            raise SystemExit(f"未知参数: {arg}")
    return pkgs, only, shard, partition, logs, files, parallel, gate_scope

