#!/usr/bin/env python3
"""结构级 gauge 规则的跨语言差分锚点。

两侧各自独立执行固定规则集，输出同一格式的 `RULE` / `CASE` 行：

- Rust：`GaugeRule::parse` → `Patch` 事务 → `Net::forward`；
- Lean：`WSPGaugeDsl.GaugeRule.apply` → `Net.forward`。

脚本只比较文本，不在 Python 里复制前向或规则逻辑。任何一侧缺行、顺序变化或
输出漂移都退出 1。

用法：`python scripts/wsp_gauge_align.py`
"""

from __future__ import annotations

import difflib
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LEAN_DIR = ROOT / "lean"
LEAN_DUMP = LEAN_DIR / "GaugeDump.lean"


def run(cmd: list[str], cwd: Path, env: dict[str, str] | None = None) -> str:
    proc = subprocess.run(
        cmd,
        cwd=cwd,
        text=True,
        encoding="utf-8",
        capture_output=True,
        env=env,
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        raise SystemExit(f"命令失败（退出码 {proc.returncode}）：{' '.join(cmd)}")
    return proc.stdout.replace("\r\n", "\n").replace("\r", "\n").rstrip() + "\n"


def rust_dump() -> str:
    return run(
        [
            "cargo",
            "run",
            "--quiet",
            "--locked",
            "-p",
            "trit-wspace",
            "--example",
            "gauge_rule_dump",
        ],
        ROOT,
    )


def lean_dump() -> str:
    if not LEAN_DUMP.exists():
        raise SystemExit(f"缺少 {LEAN_DUMP.relative_to(ROOT)}")
    env = os.environ.copy()
    elan_bin = Path.home() / ".elan" / "bin"
    if elan_bin.exists():
        env["PATH"] = str(elan_bin) + os.pathsep + env.get("PATH", "")
    lake = shutil.which("lake", path=env.get("PATH", ""))
    if lake is None:
        raise SystemExit("找不到 lake；请把 ~/.elan/bin 加入 PATH")
    return run([lake, "env", "lean", "--run", LEAN_DUMP.name], LEAN_DIR, env)


def main() -> int:
    rust = rust_dump()
    lean = lean_dump()
    if rust == lean:
        rules = sum(1 for line in rust.splitlines() if line.startswith("RULE "))
        cases = sum(1 for line in rust.splitlines() if line.startswith("CASE "))
        print(f"结构规则差分锚点一致（{rules} 条规则 / {cases} 个用例）")
        return 0

    diff = list(
        difflib.unified_diff(
            rust.splitlines(),
            lean.splitlines(),
            fromfile="Rust gauge_rule_dump",
            tofile="Lean GaugeDump",
            lineterm="",
        )
    )
    sys.stderr.write("\n".join(diff[:80]) + "\n")
    print(
        "结构规则差分锚点漂移：Rust 与 Lean 的 RULE/CASE 文本不一致。",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
