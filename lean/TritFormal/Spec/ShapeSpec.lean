/-
trit-formal / Spec/ShapeSpec.lean

**规格隔离层**：这里只放 `trit-ops::shape` 的纯契约，不放任何 `theorem`、
`lemma`、`axiom`、`partial` 或证明脚本。`ShapeRefines.lean` 负责证明
`check_gemv_shape`、`check_q4_shape`、`check_bench_args`、`arg_usize`、
`arg_pair` 的模型满足下面契约。

规格口径：
- `GemvShape` 对应四个长度参数 `(weightLen, rows, cols, activationLen, outLen)`；
  `gemvShapeOk` 表示 `rows * cols` 不溢出 64 位 usize 且三处长度逐一匹配。
- `q4ShapeOk` 对应 Q4_0 路径：`cols % 32 = 0`，每行 `cols / 32 * 18` 字节，
  `rows * bpr` 不溢出 usize，权重长度等于 `rows * bpr`。
- `argUsizeModel` / `argPairModel` 按首次出现的选项名取紧随其后的值；
  `parseUsizeToken` 按 ASCII 十进制字节解析（空串/含非数字返回 `none`），
  Rust `str::parse::<usize>()` 的符号/空白等词法差异由 Rust 代码级锚点承接。
- `benchArgsOkProp` 对应 `check_bench_args` 的三条守卫：`--rows` / `--cols`
  单维不超过 `maxDim`，同时出现时乘积不超过 `maxCells`。
-/

import Init.Data.String.Legacy

namespace TritFormal
namespace ShapeSpec

/-- `bench` 单维上限：`1 << 16`。 -/
def maxDim : Nat := 65536

/-- 同一形状的夹具总单元上限：`1 << 23`。 -/
def maxCells : Nat := 8388608

/-- 64 位 `usize::MAX`。 -/
def usizeMax : Nat := 18446744073709551615

/-- `gemv_*` / Q4 形状守卫的输入。 -/
structure GemvShape where
  weightLen : Nat
  rows : Nat
  cols : Nat
  activationLen : Nat
  outLen : Nat
  deriving DecidableEq

/-- `check_gemv_shape` 的隔离契约。 -/
def gemvShapeOk (s : GemvShape) : Prop :=
  s.rows * s.cols ≤ usizeMax ∧
  s.outLen = s.rows ∧
  s.weightLen = s.rows * s.cols ∧
  s.activationLen = s.cols

/-- `check_gemv_shape` 的布尔模型：三条 assert 与 checked_mul 全部成立。 -/
def gemvShapeOkBool (s : GemvShape) : Bool :=
  decide (s.rows * s.cols ≤ usizeMax) &&
  (s.outLen == s.rows) &&
  (s.weightLen == s.rows * s.cols) &&
  (s.activationLen == s.cols)

/-- 每行 Q4_0 字节数 `cols / 32 * 18`。 -/
def q4Bpr (cols : Nat) : Nat := cols / 32 * 18

/-- `check_q4_shape` 的隔离契约（返回的 `bpr` 为 `q4Bpr cols`）。 -/
def q4ShapeOk (s : GemvShape) : Prop :=
  s.outLen = s.rows ∧
  s.activationLen = s.cols ∧
  s.cols % 32 = 0 ∧
  s.rows * q4Bpr s.cols ≤ usizeMax ∧
  s.weightLen = s.rows * q4Bpr s.cols

/-- `check_q4_shape` 的模型：合法时返回每行字节数，否则 `none`。 -/
def checkQ4Model (s : GemvShape) : Option Nat :=
  if s.outLen = s.rows ∧ s.activationLen = s.cols ∧ s.cols % 32 = 0 then
    if s.rows * q4Bpr s.cols ≤ usizeMax ∧ s.weightLen = s.rows * q4Bpr s.cols then
      some (q4Bpr s.cols)
    else
      none
  else
    none

/-- 纯十进制 ASCII 数字串解析（空串或含非数字返回 `none`）。 -/
def parseDigitsGo (acc : Nat) : List UInt8 → Option Nat
  | [] => some acc
  | b :: rest =>
      if 48 ≤ b.toNat ∧ b.toNat ≤ 57 then
        parseDigitsGo (acc * 10 + (b.toNat - 48)) rest
      else
        none

/-- `--name` 的 `usize` 值解析（词法细节由 Rust 锚点承接）。 -/
def parseUsizeToken (s : String) : Option Nat :=
  match s.toUTF8.toList with
  | [] => none
  | bytes => parseDigitsGo 0 bytes

/-- 取首次出现选项名后的 `usize` 值。 -/
def argUsizeModel : List String → String → Option Nat
  | [], _ => none
  | a :: rest, name =>
      if a = name then
        match rest with
        | v :: _ => parseUsizeToken v
        | [] => none
      else
        argUsizeModel rest name

/-- 取首次出现选项名后的两个字符串值。 -/
def argPairModel : List String → String → Option (String × String)
  | [], _ => none
  | a :: rest, name =>
      if a = name then
        match rest with
        | x :: y :: _ => some (x, y)
        | _ => none
      else
        argPairModel rest name

/-- 单个 `Option Nat` 满足单维上限。 -/
def dimOk (o : Option Nat) : Bool :=
  match o with
  | none => true
  | some v => decide (v ≤ maxDim)

/-- `check_bench_args` 的布尔模型。 -/
def benchArgsOk (args : List String) : Bool :=
  let rows := argUsizeModel args "--rows"
  let cols := argUsizeModel args "--cols"
  dimOk rows && dimOk cols &&
  (match rows, cols with
   | some r, some c => decide (r * c ≤ maxCells)
   | _, _ => true)

/-- `check_bench_args` 的命题契约。 -/
def benchArgsOkProp (args : List String) : Prop :=
  (match argUsizeModel args "--rows" with
   | none => True
   | some r => r ≤ maxDim) ∧
  (match argUsizeModel args "--cols" with
   | none => True
   | some c => c ≤ maxDim) ∧
  (match argUsizeModel args "--rows", argUsizeModel args "--cols" with
   | some r, some c => r * c ≤ maxCells
   | _, _ => True)

/-- 形状模块的整体 refinement 契约。 -/
structure ShapeRefines (g : GemvShape) (args : List String) : Prop where
  /-- 合法 gemv 形状当且仅当长度匹配且乘法不溢出。 -/
  gemv_iff : gemvShapeOkBool g = true ↔ gemvShapeOk g
  /-- Q4_0 合法时精确返回 `q4Bpr`。 -/
  q4_some_iff : checkQ4Model g = some (q4Bpr g.cols) ↔ q4ShapeOk g
  /-- Q4_0 拒绝当且仅当契约被破坏。 -/
  q4_none_iff : checkQ4Model g = none ↔ ¬ q4ShapeOk g
  /-- bench 参数通过当且仅当三条上限契约全部成立。 -/
  bench_iff : benchArgsOk args = true ↔ benchArgsOkProp args

end ShapeSpec
end TritFormal