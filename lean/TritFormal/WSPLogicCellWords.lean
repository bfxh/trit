/-
trit-formal / WSPLogicCellWords.lean

`encode3` 与 `compile_cell` 串行执行的任意长度桥：

- `symbolsOf` 把任意输入串 `w` 的每个位置读成 `Fin 3`（0/1/End）；
- `encode3_eq_symbolsOf` 证 `encode3 w n = symbolsOf w n |>.flatMap symBits`；
- `runCellTrace_eq_symbols` 把 `runCellTrace` 的 `encode3` 输入换成 `symbolsOf`；
- `runCellSymbols_eq` 在单步正确 + 状态闭合下证任意长度轨迹 = DFA 状态序列；
- `parityCell_trace_any` / `mod3Cell_trace_any` 是两个实际 benchmark 编码串的
  任意长度实例。

边界：仍是 `parity` / `mod3` 两个 DFA，不是任意 DFA/cell；也不是 Rust refinement。
-/

import TritFormal.WSPLogicCell
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace Logic

/-! ## 1. `encode3` 与符号序列 -/

/-- `encode3` 的单位置编码函数。 -/
def encOf (w : List Trit) (i : Nat) : List Trit :=
  match w[i]? with
  | some .True => [.False, .True, .False]
  | some .False => [.True, .False, .False]
  | _ => [.False, .False, .True]

theorem encode3_eq_flatMap (w : List Trit) (n : Nat) :
    encode3 w n = List.flatMap (encOf w) (List.range n) := rfl

theorem flatMap_range_succ {α : Type} (f : Nat → List α) (n : Nat) :
    List.flatMap f (List.range (n + 1)) =
      List.flatMap f (List.range n) ++ f n := by
  rw [List.range_succ, List.flatMap_append, List.flatMap_cons, List.flatMap_nil]
  simp

theorem encode3_succ (w : List Trit) (n : Nat) :
    encode3 w (n + 1) =
      encode3 w n ++
        (match w[n]? with
          | some .True => [.False, .True, .False]
          | some .False => [.True, .False, .False]
          | _ => [.False, .False, .True]) := by
  rw [encode3_eq_flatMap, flatMap_range_succ, encode3_eq_flatMap]
  rfl

/-- 位置 `i` 的符号值：`0 / 1 / End = 2`。 -/
def symbolOf (w : List Trit) (i : Nat) : Fin 3 :=
  match w[i]? with
  | some .True => ⟨1, by decide⟩
  | some .False => ⟨0, by decide⟩
  | _ => ⟨2, by decide⟩

/-- 前 `n` 个位置的符号序列。 -/
def symbolsOf (w : List Trit) (n : Nat) : List (Fin 3) :=
  (List.range n).map (symbolOf w)

theorem symbolsOf_succ (w : List Trit) (n : Nat) :
    symbolsOf w (n + 1) = symbolsOf w n ++ [symbolOf w n] := by
  simp [symbolsOf, List.range_succ, List.map_append]

theorem encOf_eq_symBits (w : List Trit) (i : Nat) :
    encOf w i = symBits (symbolOf w i).val := by
  unfold encOf symbolOf symBits
  cases h : w[i]? with
  | none => simp
  | some t => cases t <;> simp

/-- **实际 `encode3` 的符号分解**：逐位置展开成 `symBits`。 -/
theorem encode3_eq_symbolsOf (w : List Trit) (n : Nat) :
    encode3 w n =
      (symbolsOf w n).flatMap fun a => symBits a.val := by
  induction n with
  | zero => rfl
  | succ n ih =>
      rw [encode3_succ, symbolsOf_succ, List.flatMap_append, ih]
      change List.flatMap (fun a => symBits a.val) (symbolsOf w n) ++ encOf w n =
        List.flatMap (fun a => symBits a.val) (symbolsOf w n) ++
          List.flatMap (fun a => symBits a.val) [symbolOf w n]
      rw [encOf_eq_symBits]
      simp

theorem symBits_length (a : Nat) : (symBits a).length = 3 := by
  unfold symBits
  split
  · rfl
  · split <;> rfl

/-- 按符号序列直接跑 cell；状态由前一步输出携带，长度任意。 -/
def runCellSymbols (d : Dfa) (state : List Trit) : List (Fin 3) → List (List Trit)
  | [] => []
  | a :: as =>
      let next := Net.forward (compileCell d) (state ++ symBits a.val)
      next :: runCellSymbols d next as

/-- `runCellAux` 的 `encode3` 输入拆成 `symbolsOf` 后与 `runCellSymbols` 同步。 -/
theorem runCellAux_symbols (d : Dfa) (state : List Trit) (vals : List (Fin 3)) :
    runCellAux (compileCell d) state
        (vals.flatMap fun a => symBits a.val) vals.length =
      runCellSymbols d state vals := by
  induction vals generalizing state with
  | nil => rfl
  | cons a as ih =>
      have htake : List.take 3 (symBits a.val ++
          (as.flatMap fun b => symBits b.val)) = symBits a.val := by
        rw [List.take_append, symBits_length]
        rw [List.take_of_length_le (by rw [symBits_length]; decide)]
        simp
      have hdrop : List.drop 3 (symBits a.val ++
          (as.flatMap fun b => symBits b.val)) =
          (as.flatMap fun b => symBits b.val) := by
        rw [List.drop_append, symBits_length]
        rw [List.drop_eq_nil_of_le (by rw [symBits_length]; decide)]
        simp
      simp only [List.flatMap_cons, List.length_cons, runCellAux, runCellSymbols,
        htake, hdrop, ih]

/-- **实际 `runCellTrace` 的任意长度桥**：`encode3` 输入 = `symbolsOf` 输入。 -/
theorem runCellTrace_eq_symbols (d : Dfa) (w : List Trit) (n : Nat) :
    runCellTrace d w n =
      runCellSymbols d (stateBits d.accept.length 0) (symbolsOf w n) := by
  rw [runCellTrace, encode3_eq_symbolsOf]
  have hlen : (symbolsOf w n).length = n := by simp [symbolsOf]
  simpa [hlen] using runCellAux_symbols d (stateBits d.accept.length 0) (symbolsOf w n)

/-- cell 符号轨迹的长度 = 符号序列长度：每个输入恰好对应一个中间状态。 -/
theorem runCellSymbols_length (d : Dfa) (state : List Trit) (vals : List (Fin 3)) :
    (runCellSymbols d state vals).length = vals.length := by
  induction vals generalizing state with
  | nil => rfl
  | cons a as ih => simp [runCellSymbols, ih]

/-- 若单步 cell 正确且状态闭合，则任意长度 `runCellSymbols` 轨迹 = DFA 状态序列。 -/
theorem runCellSymbols_eq (d : Dfa)
    (hk : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      Net.forward (compileCell d) (cellInput d.accept.length q a.val) =
        stateBits d.accept.length (d.step3 q a.val))
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length) :
    ∀ q, q < d.accept.length → ∀ vals : List (Fin 3),
      runCellSymbols d (stateBits d.accept.length q) vals =
        (stepVals d q vals).map (stateBits d.accept.length) := by
  intro q hq vals
  induction vals generalizing q with
  | nil => rfl
  | cons a as ih =>
      have hnext : d.step3 q a.val < d.accept.length := hcl q hq a
      simp only [runCellSymbols, stepVals, List.map_cons]
      change (compileCell d).forward (cellInput d.accept.length q a.val) ::
          runCellSymbols d ((compileCell d).forward (cellInput d.accept.length q a.val)) as =
        stateBits d.accept.length (d.step3 q a.val) ::
          List.map (stateBits d.accept.length) (stepVals d (d.step3 q a.val) as)
      rw [hk q hq a]
      rw [ih (d.step3 q a.val) hnext]

/-- parity 的任意合法符号序列。 -/
theorem parityCell_symbols_any (vals : List (Fin 3)) :
    runCellSymbols parityDfa (stateBits 2 0) vals =
      (stepVals parityDfa 0 vals).map (stateBits 2) := by
  have h2 : parityDfa.accept.length = 2 := rfl
  have hcl2 : ∀ q ∈ List.range 2, ∀ a ∈ List.range 3,
      parityDfa.step3 q a < 2 := by decide
  refine runCellSymbols_eq parityDfa ?_ ?_ 0 (by simp [h2]) vals
  · intro q hq a
    have hq2 : q ∈ List.range 2 :=
      List.mem_range.mpr (by simpa [h2] using hq)
    have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
    simpa [h2] using parityCell_step q hq2 a.val ha
  · intro q hq a
    have hq2 : q ∈ List.range 2 :=
      List.mem_range.mpr (by simpa [h2] using hq)
    have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
    simpa [h2] using hcl2 q hq2 a.val ha

/-- **parity 实际 `encode3` 串的任意长度轨迹**（`w` 与 `n` 都任意）。 -/
theorem parityCell_trace_any (w : List Trit) (n : Nat) :
    runCellTrace parityDfa w n =
      (stepVals parityDfa 0 (symbolsOf w n)).map (stateBits 2) := by
  rw [runCellTrace_eq_symbols]
  exact parityCell_symbols_any (symbolsOf w n)

/-- mod3 的任意合法符号序列。 -/
theorem mod3Cell_symbols_any (vals : List (Fin 3)) :
    runCellSymbols mod3Dfa (stateBits 3 0) vals =
      (stepVals mod3Dfa 0 vals).map (stateBits 3) := by
  have h3 : mod3Dfa.accept.length = 3 := rfl
  have hcl3 : ∀ q ∈ List.range 3, ∀ a ∈ List.range 3,
      mod3Dfa.step3 q a < 3 := by decide
  refine runCellSymbols_eq mod3Dfa ?_ ?_ 0 (by simp [h3]) vals
  · intro q hq a
    have hq3 : q ∈ List.range 3 :=
      List.mem_range.mpr (by simpa [h3] using hq)
    have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
    simpa [h3] using mod3Cell_step q hq3 a.val ha
  · intro q hq a
    have hq3 : q ∈ List.range 3 :=
      List.mem_range.mpr (by simpa [h3] using hq)
    have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
    simpa [h3] using hcl3 q hq3 a.val ha

/-- **mod3 实际 `encode3` 串的任意长度轨迹**（`w` 与 `n` 都任意）。 -/
theorem mod3Cell_trace_any (w : List Trit) (n : Nat) :
    runCellTrace mod3Dfa w n =
      (stepVals mod3Dfa 0 (symbolsOf w n)).map (stateBits 3) := by
  rw [runCellTrace_eq_symbols]
  exact mod3Cell_symbols_any (symbolsOf w n)

end Logic
end WSP
end TritFormal

-- @proof-triple positive: encode3_eq_flatMap
-- @proof-triple negative: encode3_succ
-- @proof-triple hardened: encOf_eq_symBits
