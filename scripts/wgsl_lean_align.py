#!/usr/bin/env python3
"""把 `crates/trit-gpu/src/matmul.wgsl` / `matmul/mask2.wgsl` / `matmul/mask2_k16.wgsl`
的 WGSL 内核片段与 `crates/trit-gpu/src/lib.rs` 的双导轨打包器源片段冻结进 Lean，
防止模型和实现各自漂移。

用法：
- `python3 scripts/wgsl_lean_align.py`：核对 `lean/TritFormal/WgslTiledSource.lean`
  与 `lean/TritFormal/WgslTiled24Source.lean`、`lean/TritFormal/WgslO23Source.lean`、
  `lean/TritFormal/WgslSplitKSource.lean`、`lean/TritFormal/WgslTiled2VW16Source.lean`、
  `lean/TritFormal/WgslPackSource.lean`、`lean/TritFormal/WgslMask2Source.lean`
  和当前源片段逐字一致；不一致退出 1。
- `python3 scripts/wgsl_lean_align.py --write`：按当前源重新生成这些文件。

口径：这是**源片段对齐**，不是 WGSL 解析器或编译器证明。Lean 模型
（`TritFormal.WgslTiled` / `TritFormal.WgslTiled24` / `TritFormal.WgslO23` /
`TritFormal.WgslSplitK` / `TritFormal.WgslTiled2VW16` / `TritFormal.WgslPack` /
`TritFormal.WgslMask2`）
证明的是这些冻结片段对应的源级语义；Naga/SPIR-V/驱动与 Rust 运行时仍不在证明范围内。
"""

from __future__ import annotations

import argparse
import difflib
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
WGSL = ROOT / "crates" / "trit-gpu" / "src" / "matmul.wgsl"
MASK2 = ROOT / "crates" / "trit-gpu" / "src" / "matmul" / "mask2.wgsl"
MASK2_K16 = ROOT / "crates" / "trit-gpu" / "src" / "matmul" / "mask2_k16.wgsl"
TERNARY = ROOT / "crates" / "trit-gpu" / "src" / "ternary.wgsl"
DP4A = ROOT / "crates" / "trit-gpu" / "src" / "dp4a.wgsl"
MASK2_DIR = ROOT / "crates" / "trit-gpu" / "src" / "matmul" / "mask2"
GPU_SRC = ROOT / "crates" / "trit-gpu" / "src"
FLOAT = GPU_SRC / "float.wgsl"
MATMUL_F32 = GPU_SRC / "matmul_f32.wgsl"
MATMUL_F16 = GPU_SRC / "matmul_f16.wgsl"
TEXTURE_SOURCES = [
    ("textureSource", "texture.wgsl"),
    ("samplerCommonSource", "sampler_common.wgsl"),
    ("samplerEntrySource", "sampler_entry.wgsl"),
    ("rasterEntrySource", "raster_entry.wgsl"),
]
WF32_SOURCES = [
    ("matmulWf32Source", "matmul_wf32.wgsl"),
    ("matmulWf32TransposeSource", "matmul_wf32_transpose.wgsl"),
    ("matmulWf32TiledSource", "matmul_wf32_tiled.wgsl"),
    ("matmulWf32Reg4Source", "matmul_wf32_reg4.wgsl"),
]
MASK2_VARIANT_FILES = [
    ("mask2ArithSource", "arith_core.wgsl"),
    ("mask2ColmapSource", "colmap.wgsl"),
    ("mask2StripeSource", "stripe_core.wgsl"),
    ("mask2StripeWaveSource", "stripe_wave.wgsl"),
    ("mask2BurstSource", "burst_core.wgsl"),
    ("mask2BurstScalarSource", "burst_scalar.wgsl"),
    ("mask2BurstVecSource", "burst_vec.wgsl"),
    ("mask2ReuseHeadSource", "reuse_head.wgsl"),
]
PACK_LIB = ROOT / "crates" / "trit-gpu" / "src" / "lib.rs"
TARGET = ROOT / "lean" / "TritFormal" / "WgslTiledSource.lean"
TARGET24 = ROOT / "lean" / "TritFormal" / "WgslTiled24Source.lean"
TARGET23 = ROOT / "lean" / "TritFormal" / "WgslO23Source.lean"
TARGET_SPLITK = ROOT / "lean" / "TritFormal" / "WgslSplitKSource.lean"
TARGET_V16 = ROOT / "lean" / "TritFormal" / "WgslTiled2VW16Source.lean"
TARGET_PACK = ROOT / "lean" / "TritFormal" / "WgslPackSource.lean"
TARGET_MASK2 = ROOT / "lean" / "TritFormal" / "WgslMask2Source.lean"
TARGET_TERNARY = ROOT / "lean" / "TritFormal" / "WgslTernarySource.lean"
TARGET_DP4A = ROOT / "lean" / "TritFormal" / "WgslDp4aSource.lean"
TARGET_MASK2_VARIANTS = ROOT / "lean" / "TritFormal" / "WgslMask2VariantsSource.lean"
TARGET_FLOAT_SOURCE = ROOT / "lean" / "TritFormal" / "WgslFloatSource.lean"
TARGET_MATMUL_F_SOURCE = ROOT / "lean" / "TritFormal" / "WgslMatmulFSource.lean"
TARGET_TEXTURE_SOURCE = ROOT / "lean" / "TritFormal" / "WgslTextureSource.lean"
TARGET_WF32_SOURCE = ROOT / "lean" / "TritFormal" / "WgslWf32Source.lean"


def extract_end(text: str, fn: int) -> int:
    """从 `fn` 函数的首个 `{` 扫到匹配的右花括号，返回其下标。"""
    open_brace = text.find("{", fn)
    if open_brace < 0:
        raise ValueError("找不到函数体")
    depth = 0
    for i in range(open_brace, len(text)):
        ch = text[i]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return i
    raise ValueError("函数花括号不配对")


def extract_kernel(text: str) -> str:
    """从 `const TILED` 起截到 `fn main_tiled` 的匹配右花括号。"""
    start = text.find("const TILED: u32 = 16u;")
    if start < 0:
        raise ValueError("找不到 `const TILED: u32 = 16u;`")
    fn = text.find("fn main_tiled(", start)
    if fn < 0:
        raise ValueError("找不到 `fn main_tiled(`")
    return text[start:extract_end(text, fn) + 1]


def extract_tiled2(text: str) -> str:
    """截取 `@compute @workgroup_size(8, 8)` 到 `main_tiled2` 的匹配右花括号。"""
    fn = text.find("fn main_tiled2(")
    if fn < 0:
        raise ValueError("找不到 `fn main_tiled2(`")
    start = text.rfind("@compute", 0, fn)
    if start < 0:
        raise ValueError("找不到 main_tiled2 的 @compute 属性")
    return text[start:extract_end(text, fn) + 1]


def extract_tiled4(text: str) -> str:
    """截取 `const T4` 到 `main_tiled4` 的匹配右花括号。"""
    start = text.find("const T4: u32 = 32u;")
    if start < 0:
        raise ValueError("找不到 `const T4: u32 = 32u;`")
    fn = text.find("fn main_tiled4(", start)
    if fn < 0:
        raise ValueError("找不到 `fn main_tiled4(`")
    return text[start:extract_end(text, fn) + 1]


def extract_o23(text: str) -> str:
    """截取 o3 共享内存声明到 `main_tiled2o2` 的匹配右花括号（含 `dot_word_2popc`）。"""
    start = text.find("var<workgroup> o3_ap: array<u32, 144>;")
    if start < 0:
        raise ValueError("找不到 `var<workgroup> o3_ap: array<u32, 144>;`")
    fn = text.find("fn main_tiled2o2(", start)
    if fn < 0:
        raise ValueError("找不到 `fn main_tiled2o2(`")
    return text[start:extract_end(text, fn) + 1]


def extract_splitk(text: str) -> str:
    """截取 `const SLICES` 到 `main_splitk` 的匹配右花括号。"""
    start = text.find("const SLICES: u32 = 4u;")
    if start < 0:
        raise ValueError("找不到 `const SLICES: u32 = 4u;`")
    fn = text.find("fn main_splitk(", start)
    if fn < 0:
        raise ValueError("找不到 `fn main_splitk(`")
    return text[start:extract_end(text, fn) + 1]


def extract_tiled2v(text: str) -> str:
    """截取 `const V_TILE` 到 `main_tiled2v` 的匹配右花括号。"""
    start = text.find("const V_TILE: u32 = 16u;")
    if start < 0:
        raise ValueError("找不到 `const V_TILE: u32 = 16u;`")
    fn = text.find("fn main_tiled2v(", start)
    if fn < 0:
        raise ValueError("找不到 `fn main_tiled2v(`")
    return text[start:extract_end(text, fn) + 1]


def extract_tiled2w16(text: str) -> str:
    """截取 `const W16_WORDS` 到 `main_tiled2w16` 的匹配右花括号。"""
    start = text.find("const W16_WORDS: u32 = 16u;")
    if start < 0:
        raise ValueError("找不到 `const W16_WORDS: u32 = 16u;`")
    fn = text.find("fn main_tiled2w16(", start)
    if fn < 0:
        raise ValueError("找不到 `fn main_tiled2w16(`")
    return text[start:extract_end(text, fn) + 1]


def extract_trits_per_word(text: str) -> str:
    """截取 Rust 的 `TRITS_PER_WORD` 常量声明行。"""
    line = "pub const TRITS_PER_WORD: usize = 32;"
    if line not in text:
        raise ValueError("找不到 `pub const TRITS_PER_WORD: usize = 32;`")
    return line


def extract_pack_fn(text: str, name: str) -> str:
    """截取一个 `pub fn <name>(` 到匹配右花括号的 Rust 源片段。"""
    start = text.find(f"pub fn {name}(")
    if start < 0:
        raise ValueError(f"找不到 `pub fn {name}(`")
    return text[start:extract_end(text, start) + 1]


def extract_pack_dual_rail(text: str) -> str:
    return extract_pack_fn(text, "pack_dual_rail")


def extract_pack_columns(text: str) -> str:
    return extract_pack_fn(text, "pack_columns")


def extract_pack_rows(text: str) -> str:
    return extract_pack_fn(text, "pack_rows")


def esc(line: str) -> str:
    return (
        line.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\r", "")
        .replace("\t", "\\t")
    )


def render_def(name: str, source: str) -> str:
    lines = source.split("\n")
    body = []
    for idx, line in enumerate(lines):
        suffix = "\\n" if idx + 1 < len(lines) else ""
        literal = f'"{esc(line)}{suffix}"'
        if idx + 1 < len(lines):
            body.append(f"  {literal} ++")
        else:
            body.append(f"  {literal}")
    return f"def {name} : String :=\n" + "\n".join(body)


def render_source(source: str) -> str:
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的\n"
        "`const TILED` 到 `fn main_tiled` 结束片段生成/核对；不要手改。\n"
        "证明见 TritFormal.WgslTiled（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + render_def("mainTiledSource", source)
        + "\n\nend TritFormal.WGSL\n"
    )


def render_tiled24_source(tiled2: str, tiled4: str) -> str:
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的\n"
        "main_tiled2（@compute 起）与 const T4 到 main_tiled4 结束片段生成/核对；\n"
        "不要手改。\n"
        "证明见 TritFormal.WgslTiled24（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + render_def("mainTiled2Source", tiled2)
        + "\n\n"
        + render_def("mainTiled4Source", tiled4)
        + "\n\nend TritFormal.WGSL\n"
    )


def render_o23_source(source: str) -> str:
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的\n"
        "`var<workgroup> o3_ap` 到 main_tiled2o2 结束片段生成/核对；\n"
        "不要手改。证明见 TritFormal.WgslO23（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + render_def("mainTiledO23Source", source)
        + "\n\nend TritFormal.WGSL\n"
    )


def render_splitk_source(source: str) -> str:
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的\n"
        "`const SLICES` 到 main_splitk 结束片段生成/核对；\n"
        "不要手改。证明见 TritFormal.WgslSplitK（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + render_def("mainSplitkSource", source)
        + "\n\nend TritFormal.WGSL\n"
    )


def render_tiled2vw16_source(tiled2v: str, tiled2w16: str) -> str:
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的\n"
        "`const V_TILE` 到 main_tiled2v 与 `const W16_WORDS` 到 main_tiled2w16\n"
        "结束片段生成/核对；不要手改。\n"
        "证明见 TritFormal.WgslTiled2VW16（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + render_def("mainTiled2VSource", tiled2v)
        + "\n\n"
        + render_def("mainTiled2W16Source", tiled2w16)
        + "\n\nend TritFormal.WGSL\n"
    )


def render_pack_source(trits_per_word: str, dual_rail: str, columns: str,
                       rows: str) -> str:
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/lib.rs 的\n"
        "`TRITS_PER_WORD`、`pack_dual_rail`、`pack_columns`、`pack_rows` 源片段\n"
        "生成/核对；不要手改。证明见 TritFormal.WgslPack（源级模型）。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + render_def("tritsPerWordSource", trits_per_word)
        + "\n\n"
        + render_def("packDualRailSource", dual_rail)
        + "\n\n"
        + render_def("packColumnsSource", columns)
        + "\n\n"
        + render_def("packRowsSource", rows)
        + "\n\nend TritFormal.WGSL\n"
    )


def render_mask2_source(mask2: str, mask2_k16: str) -> str:
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul/mask2.wgsl 与\n"
        "crates/trit-gpu/src/matmul/mask2_k16.wgsl 全文生成/核对；不要手改。\n"
        "证明见 TritFormal.WgslMask2（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + render_def("mainMask2Source", mask2)
        + "\n\n"
        + render_def("mainMask2K16Source", mask2_k16)
        + "\n\nend TritFormal.WGSL\n"
    )


def render_ternary_source(source: str) -> str:
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/ternary.wgsl 全文生成/核对；\n"
        "不要手改。证明见 TritFormal.WgslTernary（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + render_def("ternarySource", source)
        + "\n\nend TritFormal.WGSL\n"
    )


def render_dp4a_source(source: str) -> str:
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/dp4a.wgsl 全文生成/核对；\n"
        "不要手改。证明见 TritFormal.WgslDp4a（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + render_def("dp4aSource", source)
        + "\n\nend TritFormal.WGSL\n"
    )


def render_mask2_variants_source(parts: list[tuple[str, str]]) -> str:
    body = "\n\n".join(render_def(name, source) for name, source in parts)
    return (
        "/-\n"
        "由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul/mask2/ 下的\n"
        "arith_core/colmap/stripe_core/stripe_wave/burst_core/burst_scalar/burst_vec/\n"
        "reuse_head 静态 WGSL 源全文生成/核对；不要手改。\n"
        "证明见 TritFormal.WgslMask2Variants（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + body
        + "\n\nend TritFormal.WGSL\n"
    )


def render_full_sources(origin: str, proof: str, parts: list[tuple[str, str]]) -> str:
    body = "\n\n".join(render_def(name, source) for name, source in parts)
    return (
        "/-\n"
        f"由 scripts/wgsl_lean_align.py 从 {origin} 全文生成/核对；不要手改。\n"
        f"证明见 {proof}（源级模型），Naga/驱动翻译不在证明范围内。\n"
        "-/\n\n"
        "import Init.Data.String.Legacy\n\n"
        "namespace TritFormal.WGSL\n\n"
        + body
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

    sample24 = (
        "const TILED: u32 = 16u;\n"
        "@compute @workgroup_size(8, 8)\n"
        "fn main_tiled2(a: u32) {\n"
        "  if (a > 0u) {\n"
        "    workgroupBarrier();\n"
        "  }\n"
        "}\n"
        "const T4: u32 = 32u;\n"
        "fn main_tiled4(a: u32) {\n"
        "  for (var i = 0u; i < 4u; i = i + 1u) {\n"
        "    workgroupBarrier();\n"
        "  }\n"
        "}\n"
    )
    t2 = extract_tiled2(sample24)
    t4 = extract_tiled4(sample24)
    check("tiled2 从 @compute 起并含函数体",
          t2.startswith("@compute @workgroup_size(8, 8)\nfn main_tiled2(")
          and t2.endswith("}") and "workgroupBarrier();" in t2)
    check("tiled4 从 const T4 起并含函数体",
          t4.startswith("const T4: u32 = 32u;") and t4.endswith("}")
          and "for (var i" in t4)
    rendered24 = render_tiled24_source(t2, t4)
    check("tiled24 渲染包含两个入口",
          "def mainTiled2Source : String" in rendered24
          and "def mainTiled4Source : String" in rendered24)

    sample23 = (
        "var<workgroup> o3_ap: array<u32, 144>;\n"
        "fn dot_word_2popc(a: u32) -> i32 { return 0; }\n"
        "@compute @workgroup_size(8, 8)\n"
        "fn main_tiled2o3(a: u32) {}\n"
        "@compute @workgroup_size(8, 8)\n"
        "fn main_tiled2o2(a: u32) {\n  workgroupBarrier();\n}\n"
        "tail"
    )
    o23 = extract_o23(sample23)
    check("o23 从共享声明截到 main_tiled2o2 结束",
          o23.startswith("var<workgroup> o3_ap: array<u32, 144>;")
          and o23.endswith("}") and "tail" not in o23
          and "dot_word_2popc" in o23)
    rendered23 = render_o23_source(o23)
    check("o23 渲染包含冻结源", "def mainTiledO23Source : String" in rendered23)

    sample_splitk = (
        "const SLICES: u32 = 4u;\n"
        "@compute @workgroup_size(8, 8)\n"
        "fn main_splitk(a: u32) {\n  while (a > 0u) {\n    a = a - 1u;\n  }\n}\n"
        "tail"
    )
    splitk = extract_splitk(sample_splitk)
    check("splitk 从 const SLICES 截到函数结束",
          splitk.startswith("const SLICES: u32 = 4u;") and splitk.endswith("}")
          and "tail" not in splitk and "while" in splitk)
    rendered_splitk = render_splitk_source(splitk)
    check("splitk 渲染包含冻结源", "def mainSplitkSource : String" in rendered_splitk)

    sample_v = (
        "const V_TILE: u32 = 16u;\n"
        "@compute @workgroup_size(8, 8)\n"
        "fn main_tiled2v(a: u32) {\n  workgroupBarrier();\n}\n"
        "tail"
    )
    v = extract_tiled2v(sample_v)
    check("tiled2v 从 const V_TILE 截到函数结束",
          v.startswith("const V_TILE: u32 = 16u;") and v.endswith("}")
          and "tail" not in v and "workgroupBarrier();" in v)

    sample_w16 = (
        "const W16_WORDS: u32 = 16u;\n"
        "@compute @workgroup_size(8, 8)\n"
        "fn main_tiled2w16(a: u32) {\n  for (var t = 0u; t < 4u; t = t + 1u) {}\n}\n"
        "tail"
    )
    w16 = extract_tiled2w16(sample_w16)
    check("tiled2w16 从 const W16_WORDS 截到函数结束",
          w16.startswith("const W16_WORDS: u32 = 16u;") and w16.endswith("}")
          and "tail" not in w16 and "for (var t" in w16)
    rendered_v16 = render_tiled2vw16_source(v, w16)
    check("tiled2v/w16 渲染包含两个冻结源",
          "def mainTiled2VSource : String" in rendered_v16
          and "def mainTiled2W16Source : String" in rendered_v16)

    sample_pack_lib = (
        "pub const TRITS_PER_WORD: usize = 32;\n"
        "pub fn pack_dual_rail(values: &[i32]) -> (Vec<u32>, Vec<u32>) {\n"
        "    match value { 1 => { pos[i] |= bit; } _ => {} }\n"
        "}\n"
        "pub fn pack_columns(b: &[i32], k: usize, n: usize) -> (Vec<u32>, Vec<u32>) {\n"
        "}\n"
        "pub fn pack_rows(a: &[i32], k: usize) -> (Vec<u32>, Vec<u32>) {\n"
        "}\n"
    )
    tpw = extract_trits_per_word(sample_pack_lib)
    dual = extract_pack_dual_rail(sample_pack_lib)
    cols = extract_pack_columns(sample_pack_lib)
    rows = extract_pack_rows(sample_pack_lib)
    check("Rust 常量行截取", tpw == "pub const TRITS_PER_WORD: usize = 32;")
    check("pack_dual_rail 嵌套花括号截取",
          dual.startswith("pub fn pack_dual_rail(") and dual.endswith("}")
          and "match value" in dual and "pack_columns" not in dual)
    check("pack_columns / pack_rows 分别截取",
          cols.startswith("pub fn pack_columns(") and cols.endswith("}")
          and rows.startswith("pub fn pack_rows(") and rows.endswith("}"))
    rendered_pack = render_pack_source(tpw, dual, cols, rows)
    check("pack 渲染包含四个冻结源",
          "def tritsPerWordSource : String" in rendered_pack
          and "def packDualRailSource : String" in rendered_pack
          and "def packColumnsSource : String" in rendered_pack
          and "def packRowsSource : String" in rendered_pack)

    rendered_mask2 = render_mask2_source("fn four() {}\n", "fn main_mask2_k16() {}\n")
    check("mask2 渲染包含两个冻结源",
          "def mainMask2Source : String" in rendered_mask2
          and "def mainMask2K16Source : String" in rendered_mask2)
    check("mask2 全文换行转义",
          '"fn four() {}\\n" ++' in rendered_mask2
          and '"fn main_mask2_k16() {}\\n" ++' in rendered_mask2)
    check("mask2 冻结源标注证明归属",
          "TritFormal.WgslMask2" in rendered_mask2)

    rendered_ternary = render_ternary_source("fn main() {}\n")
    check("ternary 渲染包含冻结源与证明归属",
          "def ternarySource : String" in rendered_ternary
          and "TritFormal.WgslTernary" in rendered_ternary)

    rendered_dp4a = render_dp4a_source("fn main() {}\n")
    check("dp4a 渲染包含冻结源与证明归属",
          "def dp4aSource : String" in rendered_dp4a
          and "TritFormal.WgslDp4a" in rendered_dp4a)

    rendered_variants = render_mask2_variants_source([
        ("mask2ArithSource", "fn products4() {}\n"),
        ("mask2ColmapSource", "const PANEL:u32=1u;\n"),
    ])
    check("mask2 variants 渲染包含冻结源与证明归属",
          "def mask2ArithSource : String" in rendered_variants
          and "def mask2ColmapSource : String" in rendered_variants
          and "TritFormal.WgslMask2Variants" in rendered_variants)

    rendered_misc = render_full_sources(
        "crates/trit-gpu/src/misc 下 2 个 WGSL 源",
        "TritFormal.WgslMisc",
        [("floatSource", "fn main() {}\n"), ("textureSource", "fn main() {}\n")],
    )
    check("misc 冻结源渲染包含两个定义与证明归属",
          "def floatSource : String" in rendered_misc
          and "def textureSource : String" in rendered_misc
          and "TritFormal.WgslMisc" in rendered_misc
          and '"fn main() {}\\n" ++' in rendered_misc)

    bad = [label for label, ok in checks if not ok]
    for label in bad:
        print(f"FAIL {label}")
    print(f"self-test: {len(checks) - len(bad)}/{len(checks)} passed")
    return 1 if bad else 0


def check_target(actual_path: Path, expected: str) -> bool:
    if not actual_path.exists():
        print(f"缺少 {actual_path.relative_to(ROOT)}；先运行 --write", file=sys.stderr)
        return False
    actual = actual_path.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    if same_source(actual, expected):
        return True
    diff = list(
        difflib.unified_diff(
            actual.splitlines(keepends=True),
            expected.splitlines(keepends=True),
            fromfile=f"{actual_path.relative_to(ROOT)}（当前提交）",
            tofile=f"{actual_path.relative_to(ROOT)}（当前 WGSL）",
        )
    )
    sys.stderr.writelines(diff)
    return False


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="按当前 WGSL 重新生成")
    parser.add_argument("--self-test", action="store_true", help="只跑抽取/比对器自测")
    args = parser.parse_args()
    if args.self_test:
        return self_test()
    text = WGSL.read_text(encoding="utf-8")
    expected = render_source(extract_kernel(text))
    expected24 = render_tiled24_source(extract_tiled2(text), extract_tiled4(text))
    expected23 = render_o23_source(extract_o23(text))
    expected_splitk = render_splitk_source(extract_splitk(text))
    expected_v16 = render_tiled2vw16_source(extract_tiled2v(text), extract_tiled2w16(text))
    pack_text = PACK_LIB.read_text(encoding="utf-8")
    expected_pack = render_pack_source(
        extract_trits_per_word(pack_text),
        extract_pack_dual_rail(pack_text),
        extract_pack_columns(pack_text),
        extract_pack_rows(pack_text),
    )
    mask2_text = MASK2.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    mask2_k16_text = MASK2_K16.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    expected_mask2 = render_mask2_source(mask2_text, mask2_k16_text)
    ternary_text = TERNARY.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    expected_ternary = render_ternary_source(ternary_text)
    dp4a_text = DP4A.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
    expected_dp4a = render_dp4a_source(dp4a_text)
    variant_parts = []
    for def_name, fname in MASK2_VARIANT_FILES:
        part_text = (MASK2_DIR / fname).read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")
        variant_parts.append((def_name, part_text))
    expected_mask2_variants = render_mask2_variants_source(variant_parts)
    def read_full(path: Path) -> str:
        return path.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")

    expected_float = render_full_sources(
        "crates/trit-gpu/src/float.wgsl", "TritFormal.WgslFloat",
        [("floatSource", read_full(FLOAT))])
    expected_matmul_f = render_full_sources(
        "crates/trit-gpu/src/matmul_f32.wgsl 与 matmul_f16.wgsl",
        "TritFormal.WgslMatmulF",
        [("matmulF32Source", read_full(MATMUL_F32)),
         ("matmulF16Source", read_full(MATMUL_F16))])
    expected_texture = render_full_sources(
        "crates/trit-gpu/src/texture.wgsl、sampler_common.wgsl、sampler_entry.wgsl 与 raster_entry.wgsl",
        "TritFormal.WgslTexture",
        [(n, read_full(GPU_SRC / f)) for n, f in TEXTURE_SOURCES])
    expected_wf32 = render_full_sources(
        "crates/trit-gpu/src/matmul_wf32.wgsl、matmul_wf32_transpose.wgsl、matmul_wf32_tiled.wgsl 与 matmul_wf32_reg4.wgsl",
        "TritFormal.WgslWf32",
        [(n, read_full(GPU_SRC / f)) for n, f in WF32_SOURCES])
    if args.write:
        TARGET.parent.mkdir(parents=True, exist_ok=True)
        TARGET.write_text(expected, encoding="utf-8", newline="\n")
        TARGET24.write_text(expected24, encoding="utf-8", newline="\n")
        TARGET23.write_text(expected23, encoding="utf-8", newline="\n")
        TARGET_SPLITK.write_text(expected_splitk, encoding="utf-8", newline="\n")
        TARGET_V16.write_text(expected_v16, encoding="utf-8", newline="\n")
        TARGET_PACK.write_text(expected_pack, encoding="utf-8", newline="\n")
        TARGET_MASK2.write_text(expected_mask2, encoding="utf-8", newline="\n")
        TARGET_TERNARY.write_text(expected_ternary, encoding="utf-8", newline="\n")
        TARGET_DP4A.write_text(expected_dp4a, encoding="utf-8", newline="\n")
        TARGET_MASK2_VARIANTS.write_text(expected_mask2_variants, encoding="utf-8", newline="\n")
        TARGET_FLOAT_SOURCE.write_text(expected_float, encoding="utf-8", newline="\n")
        TARGET_MATMUL_F_SOURCE.write_text(expected_matmul_f, encoding="utf-8", newline="\n")
        TARGET_TEXTURE_SOURCE.write_text(expected_texture, encoding="utf-8", newline="\n")
        TARGET_WF32_SOURCE.write_text(expected_wf32, encoding="utf-8", newline="\n")
        print(
            f"已写入 {TARGET.relative_to(ROOT)}、{TARGET24.relative_to(ROOT)}、"
            f"{TARGET23.relative_to(ROOT)}、{TARGET_SPLITK.relative_to(ROOT)}、"
            f"{TARGET_V16.relative_to(ROOT)}、{TARGET_PACK.relative_to(ROOT)}、"
            f"{TARGET_MASK2.relative_to(ROOT)}、{TARGET_TERNARY.relative_to(ROOT)}、"
            f"{TARGET_DP4A.relative_to(ROOT)}、{TARGET_MASK2_VARIANTS.relative_to(ROOT)}、"
            f"{TARGET_FLOAT_SOURCE.relative_to(ROOT)}、{TARGET_MATMUL_F_SOURCE.relative_to(ROOT)}、"
            f"{TARGET_TEXTURE_SOURCE.relative_to(ROOT)} 与 {TARGET_WF32_SOURCE.relative_to(ROOT)}"
        )
        return 0
    ok = check_target(TARGET, expected)
    ok24 = check_target(TARGET24, expected24)
    ok23 = check_target(TARGET23, expected23)
    ok_splitk = check_target(TARGET_SPLITK, expected_splitk)
    ok_v16 = check_target(TARGET_V16, expected_v16)
    ok_pack = check_target(TARGET_PACK, expected_pack)
    ok_mask2 = check_target(TARGET_MASK2, expected_mask2)
    ok_ternary = check_target(TARGET_TERNARY, expected_ternary)
    ok_dp4a = check_target(TARGET_DP4A, expected_dp4a)
    ok_mask2_variants = check_target(TARGET_MASK2_VARIANTS, expected_mask2_variants)
    ok_float = check_target(TARGET_FLOAT_SOURCE, expected_float)
    ok_matmul_f = check_target(TARGET_MATMUL_F_SOURCE, expected_matmul_f)
    ok_texture = check_target(TARGET_TEXTURE_SOURCE, expected_texture)
    ok_wf32 = check_target(TARGET_WF32_SOURCE, expected_wf32)
    if (ok and ok24 and ok23 and ok_splitk and ok_v16 and ok_pack and ok_mask2 and ok_ternary
            and ok_dp4a and ok_mask2_variants and ok_float and ok_matmul_f and ok_texture and ok_wf32):
        print(
            "WGSL main_tiled/tiled2/tiled4/o3/o2/splitk/tiled2v/tiled2w16/mask2/mask2_k16/ternary/dp4a/"
            "mask2_variants/float/matmul_f32/matmul_f16/texture/sampler/raster/wf32 与 "
            "Rust pack_dual_rail/pack_columns/pack_rows ↔ Lean 冻结源一致："
            f"{TARGET.relative_to(ROOT)}, {TARGET24.relative_to(ROOT)}, "
            f"{TARGET23.relative_to(ROOT)}, {TARGET_SPLITK.relative_to(ROOT)}, "
            f"{TARGET_V16.relative_to(ROOT)}, {TARGET_PACK.relative_to(ROOT)}, "
            f"{TARGET_MASK2.relative_to(ROOT)}, {TARGET_TERNARY.relative_to(ROOT)}, "
            f"{TARGET_DP4A.relative_to(ROOT)}, {TARGET_MASK2_VARIANTS.relative_to(ROOT)}, "
            f"{TARGET_FLOAT_SOURCE.relative_to(ROOT)}, {TARGET_MATMUL_F_SOURCE.relative_to(ROOT)}, "
            f"{TARGET_TEXTURE_SOURCE.relative_to(ROOT)}, {TARGET_WF32_SOURCE.relative_to(ROOT)}"
        )
        return 0
    print(
        "WGSL 源漂移：重建模型后运行 python3 scripts/wgsl_lean_align.py --write",
        file=sys.stderr,
    )
    return 1


if __name__ == "__main__":
    raise SystemExit(main())