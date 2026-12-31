/-
trit-formal / Spec/GemvSpec.lean

**规格隔离层**：`crates/trit-ops/src/gemv.rs` 的隔离契约。

模型口径：
- 常量与阈值：`AUTO_LUT_ROWS = 65536`、`AUTO_LUT_MAX_THREADS = 8`、
  `SPLIT_LOW_STATES = 9`、`SPLIT_HIGH_STATES = 27`、`SPLIT_STATES = 36`、
  `LUT_SPLIT_ROWS = 2048`、`TRYTE_STATES = 243`、`TRITS_PER_BYTE = 5`、
  `TRITS_PER_WORD = 64`。
- `autoKernel` 建模 `bench::run_all` 使用的自动选核条件
  `rows ≥ AUTO_LUT_ROWS ∧ threads ≤ AUTO_LUT_MAX_THREADS`；
  `dispatchRail` / `dispatchTryte` 建模 `TernaryMatrix::gemv` 与
  `TryteMatrix::gemv_with` 的合法内核分派（`Lut` 对双导轨 panic、
  `Scalar`/`Mask` 对 tryte panic，模型返回 `reject`）。
- `railBpr` / `tryteGpr` 建模每行 64-bit 字数（至少 1）与每行 5-trit
  字节数（至少 1）；`railBytes` / `tryteBytes` 建模存储字节数；
  `wholeTableLen` / `splitTableLen` 建模整表 `gpr * 243` 与拆表 `gpr * 36`。
- `encodeChunk` 按 `TryteMatrix::from_rows` 的三进制小端权重
  `code = Σ (trit + 1) * 3^i` 建模单个 5-trit 块的字节码；`triDigit`
  只取 `0/1/2`。Rust 的 `chunks(5)` 尾部不足 5 个 trit 按原长度编码。
- `splitMap` / `splitLookup` / `splitLookupMap` 建模拆表查表的
  `% 9`/`/ 9` 路径与 `SPLIT_MAP` 预计算路径；两者对 `code < 243`
  必须逐项相等（对应 Rust 的逐位一致性断言）。
- `tryteAutoSplit` 建模 `gemv_auto` 的 `rows < LUT_SPLIT_ROWS` 阈值。
-/

import Init.Data.UInt.Bitwise
import TritFormal.Spec.TritSpec

namespace TritFormal
namespace GemvSpec

open TritSpec

/-! ## 常量 -/

def autoLutRows : Nat := 65536
def autoLutMaxThreads : Nat := 8
def splitLowStates : Nat := 9
def splitHighStates : Nat := 27
def splitStates : Nat := 36
def lutSplitRows : Nat := 2048
def tryteStates : Nat := 243
def tritsPerByte : Nat := 5
def tritsPerWord : Nat := 64

/-! ## 内核分派与自动选核 -/

/-- 内核枚举模型。 -/
inductive KernelModel where
  | scalar
  | mask
  | lut
  | auto
  deriving DecidableEq, Repr

/-- 自动选核：行数够大且线程数不超过上限才走查表。 -/
def autoKernel (rows threads : Nat) : KernelModel :=
  if rows ≥ autoLutRows ∧ threads ≤ autoLutMaxThreads then .lut else .mask

/-- 矩阵种类模型。 -/
inductive MatrixKind where
  | rail
  | tryte
  deriving DecidableEq, Repr

/-- 分派结果：运行某个内核，或拒绝（对应 Rust panic）。 -/
inductive Dispatch where
  | run (k : KernelModel)
  | reject
  deriving DecidableEq, Repr

/-- `TernaryMatrix::gemv` 的内核分派。 -/
def dispatchRail : KernelModel → Dispatch
  | .scalar => .run .scalar
  | .mask => .run .mask
  | .auto => .run .mask
  | .lut => .reject

/-- `TryteMatrix::gemv_with` 的内核分派。 -/
def dispatchTryte : KernelModel → Dispatch
  | .scalar => .reject
  | .mask => .reject
  | .lut => .run .lut
  | .auto => .run .lut

/-! ## 行存储与表尺寸 -/

/-- 每行 64-bit 字数：`cols.div_ceil(64).max(1)`。 -/
def railBpr (cols : Nat) : Nat := max ((cols + 63) / 64) 1

/-- 每行 5-trit 字节数：`cols.div_ceil(5).max(1)`。 -/
def tryteGpr (cols : Nat) : Nat := max ((cols + 4) / 5) 1

/-- 双导轨矩阵字节数：`(pos + neg) * 8`。 -/
def railBytes (rows cols : Nat) : Nat := 2 * (rows * railBpr cols) * 8

/-- tryte 矩阵字节数：每行 `gpr` 字节。 -/
def tryteBytes (rows cols : Nat) : Nat := rows * tryteGpr cols

/-- 整字节表的项数（单组）。 -/
def wholeTableLen (gpr : Nat) : Nat := gpr * tryteStates

/-- 拆表的项数（单组：低 2 位 + 高 3 位）。 -/
def splitTableLen (gpr : Nat) : Nat := gpr * splitStates

/-! ## tryte 字节编码 -/

/-- trit 的 0/1/2 编码（对应 `trit + 1`）。 -/
def triDigit : Tri → Nat
  | .neg => 0
  | .zero => 1
  | .pos => 2

/-- 5-trit 块的三进制小端编码（尾部不足 5 个按实际长度）。 -/
def encodeChunk : List Tri → Nat
  | [] => 0
  | t :: rest => triDigit t + 3 * encodeChunk rest

/-! ## 拆表映射与查表等价 -/

/-- `SPLIT_MAP[c]`：低字节 `c % 9`，高字节 `c / 9`。 -/
def splitMap (c : Nat) : Nat := c % splitLowStates + (c / splitLowStates) * 256

/-- 按索引取表项，越界取 0（模型只关心 `code < 243` 的合法输入）。 -/
def tableAt (xs : List Int) (i : Nat) : Int := xs.getD i 0

/-- `gemv_with_split_tables`：两次查表用 `% 9` 与 `/ 9`。 -/
def splitLookup (tables : List Int) (code : Nat) : Int :=
  tableAt tables (code % splitLowStates) +
    tableAt tables (splitLowStates + code / splitLowStates)

/-- `gemv_with_split_tables_map`：两次查表用预计算偏移。 -/
def splitLookupMap (tables : List Int) (code : Nat) : Int :=
  let off := splitMap code
  tableAt tables (off % 256) + tableAt tables (splitLowStates + off / 256)

/-- `gemv_auto` 是否走拆表（行数低于阈值）。 -/
def tryteAutoSplit (rows : Nat) : Bool := decide (rows < lutSplitRows)

/-! ## 契约结构 -/

/-- 常量阈值契约。 -/
structure GemvConstantsSpec : Prop where
  auto_rows : autoLutRows = 65536
  auto_threads : autoLutMaxThreads = 8
  split_low : splitLowStates = 9
  split_high : splitHighStates = 27
  split_total : splitStates = splitLowStates + splitHighStates
  split_rows : lutSplitRows = 2048
  tryte_states : tryteStates = 243
  tryte_pow : 3 ^ tritsPerByte = tryteStates
  word_trits : tritsPerWord = 64

/-- 内核分派与阈值契约。 -/
structure GemvDispatchSpec : Prop where
  auto_lut_iff : ∀ rows threads,
    autoKernel rows threads = .lut ↔
      rows ≥ autoLutRows ∧ threads ≤ autoLutMaxThreads
  auto_below_rows : autoKernel 65535 4 = .mask
  auto_boundary_threads : autoKernel 65536 8 = .lut
  auto_over_threads : autoKernel 65536 9 = .mask
  rail_auto_mask : dispatchRail .auto = .run .mask
  rail_lut_rejected : dispatchRail .lut = .reject
  tryte_auto_lut : dispatchTryte .auto = .run .lut
  tryte_scalar_rejected : dispatchTryte .scalar = .reject
  tryte_mask_rejected : dispatchTryte .mask = .reject
  auto_split_below : tryteAutoSplit 2047 = true
  auto_split_at_threshold : tryteAutoSplit 2048 = false

/-- 行存储、表尺寸与块编码契约。 -/
structure GemvPackingSpec : Prop where
  rail_bpr_zero : railBpr 0 = 1
  rail_bpr_64 : railBpr 64 = 1
  rail_bpr_65 : railBpr 65 = 2
  rail_bpr_pos : ∀ cols, 0 < railBpr cols
  tryte_gpr_5 : tryteGpr 5 = 1
  tryte_gpr_6 : tryteGpr 6 = 2
  tryte_gpr_pos : ∀ cols, 0 < tryteGpr cols
  rail_bytes_example : railBytes 2 64 = 32
  tryte_bytes_example : tryteBytes 2 5 = 2
  whole_table_example : wholeTableLen 3 = 729
  split_table_example : splitTableLen 3 = 108
  encode_nil : encodeChunk [] = 0
  encode_single : encodeChunk [.neg] = 0 ∧ encodeChunk [.zero] = 1 ∧
    encodeChunk [.pos] = 2
  encode_two : encodeChunk [.neg, .pos] = 6
  encode_lt_pow : ∀ ts, encodeChunk ts < 3 ^ ts.length
  encode_lt_243 : ∀ ts, ts.length ≤ 5 → encodeChunk ts < 243

/-- 拆表映射等价契约。 -/
structure GemvSplitSpec : Prop where
  map_low_byte : ∀ c, c < 243 → splitMap c % 256 = c % 9
  map_high_byte : ∀ c, c < 243 → splitMap c / 256 = c / 9
  map_low_lt : ∀ c, c < 243 → splitMap c % 256 < splitLowStates
  map_high_lt : ∀ c, c < 243 → splitMap c / 256 < splitHighStates
  lookup_eq : ∀ tables c, c < 243 →
    splitLookup tables c = splitLookupMap tables c

/-- `gemv.rs` 的整体 refinement 契约。 -/
structure GemvRefines : Prop where
  constants : GemvConstantsSpec
  dispatch : GemvDispatchSpec
  packing : GemvPackingSpec
  split : GemvSplitSpec

end GemvSpec
end TritFormal