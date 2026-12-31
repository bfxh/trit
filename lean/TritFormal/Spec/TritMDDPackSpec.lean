/-
trit-formal / Spec/TritMDDPackSpec.lean

**规格隔离层**：`crates/trit-mdd/src/domain/mod.rs` 与 `domain/global.rs` 的
混合基数打包契约。

模型口径：
- `SlotRadix`：槽位基数（二值位 / 三值位），与 Rust `domain.rs` 的
  `SlotRadix` 同构——二值位没有 `Unknown`；
- `SlotRadix.digit` / `SlotRadix.valueOf`：槽位内序号 ↔ 取值，与 Rust
  `SlotRadix::digit` / `SlotRadix::value` 同一口径（`Unknown` 装不进二值位，
  二值位的序号 2 非法）；
- `levelRadix`：一层槽位的基数 = 各槽位基数之积，对应 Rust
  `level_radix_of`；
- `levelEncode` / `levelDecode`：层内序号 ↔ 各槽位取值，对应 Rust
  `Level::encode` / `Level::decode`（权重按槽位基数累乘）；
- `globalEncode` / `globalDecode`：**全局**赋值编号（层 0 最低位的混合基数），
  对应 Rust `Packing::to_index` / `Packing::from_index`。

**为什么全局编号要用混合基数而不是纯三进制**：纯三进制编号在二值位上会解出
`Unknown`——那是该位**装不进去**的取值；而域大小也不是 `3^n` 而是
`2^b · 3^(n-b)`。这两条都曾是 Rust 侧的实际缺陷（`assignment_count` 硬编码
`3^n`、`to_index` / `from_index` 绕过 `Level::encode` 的二值保护）。

零依赖：只用 Lean 核心库。
-/
import TritFormal.Trit
import Init.Omega

namespace TritFormal
namespace TritMDDPackSpec

open Ternary

/-- 槽位基数：二值位或三值位（Rust `domain.rs` 的 `SlotRadix`）。 -/
inductive SlotRadix where
  /-- 二值位（`0` / `1`，没有 `Unknown`）。 -/
  | binary
  /-- 三值位（`0` / `X` / `1`）。 -/
  | ternary

/-- 槽位取值个数（Rust `SlotRadix::radix`）。 -/
def SlotRadix.radix : SlotRadix → Nat
  | .binary => 2
  | .ternary => 3

/-- 取值 → 槽位内序号；`Unknown` 装不进二值位（Rust `SlotRadix::digit`）。

槽位内序号用 [`Ternary.index`]（`False = 0`、`Unknown = 1`、`True = 2`）。 -/
def SlotRadix.digit : SlotRadix → Ternary → Option Nat
  | .binary, .Unknown => none
  | .binary, .False => some 0
  | .binary, .True => some 1
  | .ternary, v => some v.index

/-- 槽位内序号 → 取值；二值位的序号 2 非法（Rust `SlotRadix::value`）。 -/
def SlotRadix.valueOf : SlotRadix → Nat → Option Ternary
  | .binary, d => if d = 0 then some .False else if d = 1 then some .True else none
  | .ternary, d =>
      if d = 0 then some .False
      else if d = 1 then some .Unknown
      else if d = 2 then some .True
      else none

/-- 槽位能否装下这个取值：二值位装不下 `Unknown`。 -/
def SlotRadix.legal : SlotRadix → Ternary → Bool
  | .binary, .Unknown => false
  | .binary, .False => true
  | .binary, .True => true
  | .ternary, .Unknown => true
  | .ternary, .False => true
  | .ternary, .True => true

/-- 带默认值的列表取下标（Rust `getD` 模型；本工程的 `Init.olean` 裁剪过，
`List.getD` 不可用，故自带一份）。 -/
def listGetD {α : Type} (fallback : α) : List α → Nat → α
  | [], _ => fallback
  | x :: _, 0 => x
  | _ :: xs, n + 1 => listGetD fallback xs n

/-- 一层槽位的基数 = 各槽位基数之积（Rust `level_radix_of`）。 -/
def levelRadix : List SlotRadix → Nat
  | [] => 1
  | s :: ss => s.radix * levelRadix ss

/-- 层内序号 → 各槽位取值（Rust `Level::decode`）。

权重按槽位基数累乘：第 `k` 个槽位的权重是 `∏_{j<k} radix(j)`，取值用
`digit / weight % radix`。二值位的序号 2 非法（层基数只有 2），返回 `none`。 -/
def levelDecode : List SlotRadix → Nat → Option (List Ternary)
  | [], _ => some []
  | s :: ss, d =>
      match s.valueOf (d % s.radix) with
      | none => none
      | some v =>
          match levelDecode ss (d / s.radix) with
          | none => none
          | some rest => some (v :: rest)

/-- 各槽位取值 → 层内序号（Rust `Level::encode`）。

任一槽位装不下（`Unknown` 进二值位）时返回 `none`。 -/
def levelEncode : List SlotRadix → List Ternary → Option Nat
  | [], [] => some 0
  | s :: ss, v :: vs =>
      match s.digit v with
      | none => none
      | some d =>
          match levelEncode ss vs with
          | none => none
          | some rest => some (d + s.radix * rest)
  | _, _ => none


/-- 槽位表与取值表**逐位对应，且每位的取值都装得下该槽位**。

与 [`levelDecode`] 的递归结构同构，所以「解码保持它」可以逐层归纳。 -/
def AllLegal : List SlotRadix → List Ternary → Prop
  | [], [] => True
  | s :: ss, v :: vs => s.legal v = true ∧ AllLegal ss vs
  | _, _ => False

/-- **全局**赋值编号 = 各层层内序号的混合基数组合，**层 0 最低位**
（Rust `Packing::to_index`）。

全三值时它与纯三进制编号逐位相同；有二值槽位时它才是正确的那个。 -/
def globalEncode : List (List SlotRadix) → List Ternary → Option Nat
  | [], _ => some 0
  | levels :: rest, values =>
      match levelEncode levels values with
      | none => none
      | some d =>
          match globalEncode rest (values.drop levels.length) with
          | none => none
          | some r => some (d + levelRadix levels * r)

/-- **全局**赋值编号 → 各层取值（Rust `Packing::from_index`）。 -/
def globalDecode : List (List SlotRadix) → Nat → Option (List Ternary)
  | [], _ => some []
  | levels :: rest, d =>
      match levelDecode levels (d % levelRadix levels) with
      | none => none
      | some vs =>
          match globalDecode rest (d / levelRadix levels) with
          | none => none
          | some rest => some (vs ++ rest)

end TritMDDPackSpec
end TritFormal
