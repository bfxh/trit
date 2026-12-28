/-
trit-formal / GemvRefines.lean

**`trit-ops::gemv` 的隔离 refinement 证明**
（对应 `crates/trit-ops/src/gemv.rs` 的阈值常量、自动选核、内核分派、
每行存储尺寸、tryte 字节编码与拆表映射等价）。

证明口径：
- 阈值常量直接由 `decide` 闭合，`autoKernel` 的 iff 与 `TryteMatrix::gemv_with`
  的合法分派由分情况化简给出；
- 每行字数/字节数至少为 1；固定形状的字节数与表尺寸用算例钉住；
- `encodeChunk` 满足 `encodeChunk ts < 3 ^ ts.length`，因此 5-trit 块严格
  小于 243，可以安全写入 `u8`；
- `splitMap c` 的低/高字节分别是 `c % 9` 与 `c / 9`（`c < 243`），
  所以 `% 9` / `/ 9` 查表与预计算映射查表逐项相等。
-/

import TritFormal.Spec.GemvSpec

namespace TritFormal
namespace GemvRefines

open GemvSpec
open TritSpec

/-! ### 常量 -/

theorem constantsSpec_proof : GemvConstantsSpec := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;> decide

/-! ### 分派与自动选核 -/

theorem autoKernel_lut_iff (rows threads : Nat) :
    autoKernel rows threads = .lut ↔
      rows ≥ autoLutRows ∧ threads ≤ autoLutMaxThreads := by
  unfold autoKernel
  by_cases h : rows ≥ autoLutRows ∧ threads ≤ autoLutMaxThreads
  · simp [h]
  · simp [h]

theorem dispatchSpec_proof : GemvDispatchSpec := by
  refine ⟨autoKernel_lut_iff, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;> decide

/-! ### 存储与编码 -/

theorem railBpr_pos (cols : Nat) : 0 < railBpr cols := by
  unfold railBpr
  have h := Nat.le_max_right ((cols + 63) / 64) 1
  omega

theorem tryteGpr_pos (cols : Nat) : 0 < tryteGpr cols := by
  unfold tryteGpr
  have h := Nat.le_max_right ((cols + 4) / 5) 1
  omega

theorem encodeChunk_lt_pow : ∀ ts : List Tri, encodeChunk ts < 3 ^ ts.length := by
  intro ts
  induction ts with
  | nil => decide
  | cons t rest ih =>
      cases t <;> simp [encodeChunk, triDigit, Nat.pow_succ] at ih ⊢ <;> omega

theorem encodeChunk_lt_243 (ts : List Tri) (hlen : ts.length ≤ 5) :
    encodeChunk ts < 243 := by
  have hp : 3 ^ ts.length ≤ 3 ^ 5 :=
    Nat.pow_le_pow_right (by decide : 0 < 3) hlen
  have hlt := encodeChunk_lt_pow ts
  have h243 : 3 ^ 5 = 243 := by decide
  omega

theorem packingSpec_proof : GemvPackingSpec := by
  refine ⟨?_, ?_, ?_, railBpr_pos, ?_, ?_, tryteGpr_pos, ?_, ?_, ?_, ?_,
    ?_, ?_, ?_, encodeChunk_lt_pow, encodeChunk_lt_243⟩ <;> decide

/-! ### 拆表映射等价 -/

theorem splitMap_low (c : Nat) (_hc : c < 243) : splitMap c % 256 = c % 9 := by
  unfold splitMap splitLowStates
  omega

theorem splitMap_high (c : Nat) (_hc : c < 243) : splitMap c / 256 = c / 9 := by
  unfold splitMap splitLowStates
  omega

theorem splitMap_low_lt (c : Nat) (hc : c < 243) :
    splitMap c % 256 < splitLowStates := by
  rw [splitMap_low c hc]
  exact Nat.mod_lt _ (by decide)

theorem splitMap_high_lt (c : Nat) (hc : c < 243) :
    splitMap c / 256 < splitHighStates := by
  rw [splitMap_high c hc]
  unfold splitHighStates
  omega

theorem splitLookup_eq (tables : List Int) (c : Nat) (hc : c < 243) :
    splitLookup tables c = splitLookupMap tables c := by
  simp [splitLookup, splitLookupMap, splitLowStates,
    splitMap_low c hc, splitMap_high c hc]

theorem splitSpec_proof : GemvSplitSpec :=
  ⟨splitMap_low, splitMap_high, splitMap_low_lt, splitMap_high_lt, splitLookup_eq⟩

/-- 主 refinement 定理。 -/
theorem gemv_refines : GemvRefines :=
  ⟨constantsSpec_proof, dispatchSpec_proof, packingSpec_proof, splitSpec_proof⟩

/-! ### 证明三件套锚点 -/

/-- 正例锚点：阈值边界走查表、tryte 分派合法、5-trit 块编码、拆表查表相等。 -/
theorem gemv_positive :
    autoKernel 65536 8 = .lut ∧
    dispatchTryte .auto = .run .lut ∧
    encodeChunk [.neg, .pos] = 6 ∧
    splitLookup [10, 20, 30, 40, 50, 60, 70, 80, 90] 5 =
      splitLookupMap [10, 20, 30, 40, 50, 60, 70, 80, 90] 5 := by
  decide

/-- 反例锚点：线程超限不能切查表、双导轨拒绝 Lut、5 个 +1 不能编码成 243。 -/
theorem gemv_negative :
    autoKernel 65536 9 ≠ .lut ∧
    dispatchRail .lut ≠ .run .lut ∧
    encodeChunk [.pos, .pos, .pos, .pos, .pos] ≠ 243 := by
  decide

-- @proof-triple positive: gemv_positive
-- @proof-triple negative: gemv_negative
-- @proof-triple hardened: gemv_refines

end GemvRefines
end TritFormal