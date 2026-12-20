/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/lib.rs 的
`TRITS_PER_WORD`、`pack_dual_rail`、`pack_columns`、`pack_rows` 源片段
生成/核对；不要手改。证明见 TritFormal.WgslPack（源级模型）。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def tritsPerWordSource : String :=
  "pub const TRITS_PER_WORD: usize = 32;"

def packDualRailSource : String :=
  "pub fn pack_dual_rail(values: &[i32]) -> (Vec<u32>, Vec<u32>) {\n" ++
  "    let words = values.len().div_ceil(TRITS_PER_WORD);\n" ++
  "    let mut pos = vec![0u32; words];\n" ++
  "    let mut neg = vec![0u32; words];\n" ++
  "    for (index, value) in values.iter().enumerate() {\n" ++
  "        let bit = 1u32 << (index % TRITS_PER_WORD);\n" ++
  "        match value {\n" ++
  "            1 => pos[index / TRITS_PER_WORD] |= bit,\n" ++
  "            -1 => neg[index / TRITS_PER_WORD] |= bit,\n" ++
  "            _ => {}\n" ++
  "        }\n" ++
  "    }\n" ++
  "    (pos, neg)\n" ++
  "}"

def packColumnsSource : String :=
  "pub fn pack_columns(b: &[i32], k: usize, n: usize) -> (Vec<u32>, Vec<u32>) {\n" ++
  "    let words = k.div_ceil(TRITS_PER_WORD);\n" ++
  "    let mut pos = vec![0u32; n * words];\n" ++
  "    let mut neg = vec![0u32; n * words];\n" ++
  "    for col in 0..n {\n" ++
  "        for row in 0..k {\n" ++
  "            let value = b[row * n + col];\n" ++
  "            let bit = 1u32 << (row % TRITS_PER_WORD);\n" ++
  "            match value {\n" ++
  "                1 => pos[col * words + row / TRITS_PER_WORD] |= bit,\n" ++
  "                -1 => neg[col * words + row / TRITS_PER_WORD] |= bit,\n" ++
  "                _ => {}\n" ++
  "            }\n" ++
  "        }\n" ++
  "    }\n" ++
  "    (pos, neg)\n" ++
  "}"

def packRowsSource : String :=
  "pub fn pack_rows(a: &[i32], k: usize) -> (Vec<u32>, Vec<u32>) {\n" ++
  "    let mut pos = Vec::new();\n" ++
  "    let mut neg = Vec::new();\n" ++
  "    for row in a.chunks(k) {\n" ++
  "        let (row_pos, row_neg) = pack_dual_rail(row);\n" ++
  "        pos.extend_from_slice(&row_pos);\n" ++
  "        neg.extend_from_slice(&row_neg);\n" ++
  "    }\n" ++
  "    (pos, neg)\n" ++
  "}"

end TritFormal.WGSL
