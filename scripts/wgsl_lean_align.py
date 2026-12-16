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


def render_source(source: str) -> str:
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


def same_source(actual: str, expected: str) -> bool:
    return actual == expected


def self_test() -> int:
    checks: list[tuple[str, bool]] = []

    def check(label: str, cond: bool) -> None:
        checks.append((label, bool(cond)))

    sample = (
        "prefix\n"
        "const TILED: u32 = 16u;\n"
        "fn main_tiled(a: u32) {\n"
        "  if (a > 0u) {\n"
        "    workgroupBarrier();\n"
        "  }\n"
        "}\n"
        "tail"
    )
    extracted = extract_kernel(sample)
    check("从 const TILED 截到 main_tiled 结束",
          extracted.startswith("const TILED: u32 = 16u;") and extracted.endswith("}")
          and "tail" not in extracted)
    check("嵌套花括号配对", extracted.count("{") == extracted.count("}")
          and "workgroupBarrier();" in extracted)
    rendered = render_source(extracted)
    check("渲染把换行转义成 \\n", '"const TILED: u32 = 16u;\\n" ++' in rendered)
    check("渲染带 namespace", "namespace TritFormal.WGSL" in rendered)
    check("一致源判同", same_source("abc", "abc"))
    check("漂移源判异", not same_source("abc", "abd"))

    bad = [label for label, ok in checks if not ok]
    for label in bad:
        print(f"FAIL {label}")
    print(f"self-test: {len(checks) - len(bad)}/{len(checks)} passed")
    return 1 if bad else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="按当前 WGSL 重新生成")
    parser.add_argument("--self-test", action="store_true", help="只跑抽取/比对器自测")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    expected = render_source(extract_kernel(WGSL.read_text(encoding="utf-8")))
    if args.write:
        TARGET.parent.mkdir(parents=True, exist_ok=True)
        TARGET.write_text(expected, encoding="utf-8", newline="\n")
        print(f"已写入 {TARGET.relative_to(ROOT)}")
        return 0
    if not TARGET.exists():
        print(f"缺少 {TARGET.relative_to(ROOT)}；先运行 --write", file=sys.stderr)
        return 1
    actual = TARGET.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    if same_source(actual, expected):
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
