#!/usr/bin/env python3
"""把 `crates/trit-gpu/src/matmul.wgsl` 的 `main_tiled` 源片段冻结进 Lean，
防止 Lean 模型和 WGSL 实现各自漂移。

用法：
- `python3 scripts/wgsl_lean_align.py`：核对 `lean/TritFormal/WgslTiledSource.lean`
  与当前 WGSL 片段逐字一致；不一致退出 1。
- `python3 scripts/wgsl_lean_align.py --write`：按当前 WGSL 重新生成该文件。

口径：这是**源片段对齐**，不是 WGSL 解析器或编译器证明。Lean 模型
（`TritFormal.WgslTiled`）证明的是该冻结片段对应的源级语义；Naga/SPIR-V/驱动
仍不在证明范围内。
"""

from __future__ import annotations

import argparse
import difflib
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WGSL = ROOT / "crates" / "trit-gpu" / "src" / "matmul.wgsl"
TARGET = ROOT / "lean" / "TritFormal" / "WgslTiledSource.lean"


def extract_kernel(text: str) -> str:
    """从 `const TILED` 起截到 `fn main_tiled` 的匹配右花括号。"""
    start = text.find("const TILED: u32 = 16u;")
    if start < 0:
        raise ValueError("找不到 `const TILED: u32 = 16u;`")
    fn = text.find("fn main_tiled(", start)
    if fn < 0:
        raise ValueError("找不到 `fn main_tiled(`")
    open_brace = text.find("{", fn)
    if open_brace < 0:
        raise ValueError("找不到 main_tiled 函数体")
    depth = 0
    for i in range(open_brace, len(text)):
        ch = text[i]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
    raise ValueError("main_tiled 花括号不配对")


def esc(line: str) -> str:
    return (
        line.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\r", "")
        .replace("\t", "\\t")
    )


def render() -> str:
    source = extract_kernel(WGSL.read_text(encoding="utf-8"))
    lines = source.split("\n")
    body = []
    for idx, line in enumerate(lines):
        suffix = "\\n" if idx + 1 < len(lines) else ""
        literal = f'"{esc(line)}{suffix}"'
        if idx + 1 < len(lines):
            body.append(f"  {literal} ++")
        else:
            body.append(f"  {literal}")
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的\n"
        "`const TILED` 到 `fn main_tiled` 结束片段生成/核对；不要手改。\n"
        "证明见 TritFormal.WgslTiled（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "namespace TritFormal.WGSL\n\n"
        "def mainTiledSource : String :=\n"
        + "\n".join(body)
        + "\n\nend TritFormal.WGSL\n"
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="按当前 WGSL 重新生成")
    args = parser.parse_args()
    expected = render()
    if args.write:
        TARGET.parent.mkdir(parents=True, exist_ok=True)
        TARGET.write_text(expected, encoding="utf-8", newline="\n")
        print(f"已写入 {TARGET.relative_to(ROOT)}")
        return 0
    if not TARGET.exists():
        print(f"缺少 {TARGET.relative_to(ROOT)}；先运行 --write", file=sys.stderr)
        return 1
    actual = TARGET.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    if actual == expected:
        print(f"WGSL main_tiled ↔ Lean 冻结源一致：{TARGET.relative_to(ROOT)}")
        return 0
    diff = list(
        difflib.unified_diff(
            actual.splitlines(keepends=True),
            expected.splitlines(keepends=True),
            fromfile=f"{TARGET.relative_to(ROOT)}（当前提交）",
            tofile=f"{TARGET.relative_to(ROOT)}（当前 WGSL）",
        )
    )
    sys.stderr.writelines(diff)
    print(
        "WGSL 源漂移：重建模型后运行 python3 scripts/wgsl_lean_align.py --write",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())
