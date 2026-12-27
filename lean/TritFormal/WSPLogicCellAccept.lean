/-
trit-formal / WSPLogicCellAccept.lean

`recurrent::run` 的**实际接受**在任意步数下的模型：

- `lastStep` / `runCellLast`：不返回中间轨迹，只保留最后一个符号后的状态；
- `runCellSymbols_getD_last_snoc`：`runCellTrace` 的最后一项 = 最后一个
  `compileCell` 输出；
- `parityCell_accept_any_shape` / `mod3Cell_accept_any` 的最终 one-hot 形状：
  任意 `n+1` 步的接受 = 最终 one-hot 状态的 `acceptsState`；
- `parityCell_accept_any` / `mod3Cell_accept_any`：任意三值输入串（包括
  `Unknown`）下，接受 = 显式 DFA 在 `w.take (n+1)` 上的 `run`。

边界：只覆盖 `parity` / `mod3`。这两个 DFA 的 `delta` 把 `False` 分支正好
写成自环，所以 `Dfa.step` 对 `Unknown` 取的 `p.1` 与 `encode3` 把 `Unknown`
读成的 End 自环是同一个转移；对 `False` 分支不是自环的一般 DFA，`Unknown`
不等价，`lastStep_symbolsOf_stateOf_of_step` 的 `hstep` 前提正是这条额外约束。
负结果 `nonSelfFalseDfa_unknown_ne` 是单步 `[Unknown]` 反例；
`nonSelfFalseDfa_unknown_run3_ne` 把它扩到 3 个 `Unknown` 的整串反例；
`nonSelfFalseDfa_unknown_run_ne` 进一步给出任意 `n > 0` 的整串族。
不是任意 DFA，也不是 Rust refinement。零依赖：只用 Lean 核心库。
-/

import Init.Data.List.Nat.TakeDrop
import TritFormal.WSPLogicCellWords
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

open TritFormal.WSP
open TritFormal.WSP.Logic

namespace TritFormal
namespace WSP
namespace Logic

def lastStep (d : Dfa) (q : Nat) : List (Fin 3) → Nat
  | [] => q
  | a :: as => lastStep d (d.step3 q a.val) as

def runCellLast (d : Dfa) (state : List Trit) : List (Fin 3) → List Trit
  | [] => state
  | a :: as =>
      runCellLast d (Net.forward (compileCell d) (state ++ symBits a.val)) as

theorem lastStep_bound (d : Dfa)
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length)
    (q : Nat) (hq : q < d.accept.length) (vals : List (Fin 3)) :
    lastStep d q vals < d.accept.length := by
  induction vals generalizing q with
  | nil => exact hq
  | cons a as ih => exact ih (d.step3 q a.val) (hcl q hq a)

theorem runCellLast_stateBits (d : Dfa)
    (hk : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      Net.forward (compileCell d) (cellInput d.accept.length q a.val) =
        stateBits d.accept.length (d.step3 q a.val))
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length)
    (q : Nat) (hq : q < d.accept.length) (vals : List (Fin 3)) :
    runCellLast d (stateBits d.accept.length q) vals =
      stateBits d.accept.length (lastStep d q vals) := by
  induction vals generalizing q with
  | nil => rfl
  | cons a as ih =>
      have hnext : d.step3 q a.val < d.accept.length := hcl q hq a
      simp only [runCellLast, lastStep]
      change runCellLast d ((compileCell d).forward (cellInput d.accept.length q a.val)) as =
        stateBits d.accept.length (lastStep d (d.step3 q a.val) as)
      rw [hk q hq a]
      exact ih (d.step3 q a.val) hnext

theorem runCellSymbols_getD_last_snoc (d : Dfa) (state : List Trit)
    (vals : List (Fin 3)) (a : Fin 3) :
    (runCellSymbols d state (vals ++ [a])).getD vals.length [] =
      Net.forward (compileCell d) (runCellLast d state vals ++ symBits a.val) := by
  induction vals generalizing state with
  | nil => rfl
  | cons b bs ih =>
      simp only [List.cons_append, runCellSymbols, List.length_cons, runCellLast]
      rw [List.getD_cons_succ]
      exact ih (Net.forward (compileCell d) (state ++ symBits b.val))

/-- **状态序列可切分**：`stepVals` 在前缀之后，从 `lastStep` 的状态继续。 -/
theorem stepVals_append (d : Dfa) (q : Nat) (vals1 vals2 : List (Fin 3)) :
    stepVals d q (vals1 ++ vals2) =
      stepVals d q vals1 ++ stepVals d (lastStep d q vals1) vals2 := by
  induction vals1 generalizing q with
  | nil => rfl
  | cons a as ih =>
      simp [stepVals, lastStep, ih]

/-- **轨迹可切分（L-D）**：`runCellSymbols` 的前缀轨迹与后缀轨迹拼接；
后缀从前缀末状态 `runCellLast` 继续，因此中间状态是可干预的切点。 -/
theorem runCellSymbols_append (d : Dfa) (state : List Trit)
    (vals1 vals2 : List (Fin 3)) :
    runCellSymbols d state (vals1 ++ vals2) =
      runCellSymbols d state vals1 ++
        runCellSymbols d (runCellLast d state vals1) vals2 := by
  induction vals1 generalizing state with
  | nil => rfl
  | cons a as ih =>
      simp [runCellSymbols, runCellLast, ih]

theorem lastStep_append (d : Dfa) (q : Nat) (vals : List (Fin 3)) (a : Fin 3) :
    lastStep d q (vals ++ [a]) = d.step3 (lastStep d q vals) a.val := by
  induction vals generalizing q with
  | nil => rfl
  | cons b bs ih =>
      simp only [List.cons_append, lastStep]
      exact ih (d.step3 q b.val)

def symbolOfOpt : Option Trit → Fin 3
  | some .True => ⟨1, by decide⟩
  | some .False => ⟨0, by decide⟩
  | _ => ⟨2, by decide⟩

theorem symbolOf_eq_opt (w : List Trit) (n : Nat) :
    symbolOf w n = symbolOfOpt (w[n]?) := rfl

theorem symbolOf_none (w : List Trit) (n : Nat) (h : w[n]? = none) :
    (symbolOf w n).val = 2 := by
  rw [symbolOf_eq_opt, h]
  rfl

theorem symbolOf_some_bool (w : List Trit) (n : Nat) (t : Trit)
    (h : w[n]? = some t) (hb : t = .False ∨ t = .True) :
    (symbolOf w n).val = (if t = .True then 1 else 0) := by
  rcases hb with rfl | rfl
  · rw [symbolOf_eq_opt, h]
    rfl
  · rw [symbolOf_eq_opt, h]
    rfl

theorem lastStep_symbolsOf_stateOf (d : Dfa) (w : List Trit)
    (hw : ∀ t ∈ w, t = .False ∨ t = .True) (n : Nat) :
    lastStep d d.start (symbolsOf w n) = d.stateOf (w.take n) := by
  induction n with
  | zero => rfl
  | succ n ih =>
      rw [symbolsOf_succ, lastStep_append, ih]
      rw [List.take_add_one]
      simp only [Dfa.stateOf, List.foldl_append]
      cases h : w[n]? with
      | none =>
          rw [symbolOf_none w n h]
          simp [Dfa.step3]
      | some t =>
          have hb : t = .False ∨ t = .True := hw t (List.mem_of_getElem? h)
          rw [symbolOf_some_bool w n t h hb]
          rcases hb with rfl | rfl <;> simp [Dfa.step3, Dfa.step]

/-- 三值输入到 `compile` 的三符号编码：`True→1`、`False→0`、`Unknown→2`。 -/
def symbolValue (t : Trit) : Nat :=
  if t = Ternary.True then 1 else if t = Ternary.False then 0 else 2

theorem symbolOf_some_value (w : List Trit) (n : Nat) (t : Trit)
    (h : w[n]? = some t) : (symbolOf w n).val = symbolValue t := by
  rw [symbolOf_eq_opt, h]
  cases t <;> rfl

/-- 若单步 `Dfa.step` 与三符号 `step3` 在 `symbolValue` 下一致，则任意输入的
最后状态桥对**任意三值串**成立，不再需要 `False/True` 限制。 -/
theorem lastStep_symbolsOf_stateOf_of_step (d : Dfa)
    (hstart : d.start < d.accept.length)
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length)
    (hstep : ∀ q, q < d.accept.length → ∀ t,
      d.step q t = d.step3 q (symbolValue t))
    (w : List Trit) (n : Nat) :
    lastStep d d.start (symbolsOf w n) = d.stateOf (w.take n) := by
  induction n with
  | zero => rfl
  | succ n ih =>
      rw [symbolsOf_succ, lastStep_append, ih]
      rw [List.take_add_one]
      simp only [Dfa.stateOf, List.foldl_append]
      cases h : w[n]? with
      | none =>
          rw [symbolOf_none w n h]
          simp [Dfa.step3]
      | some t =>
          rw [symbolOf_some_value w n t h]
          simp only [Option.toList, List.foldl_cons, List.foldl_nil]
          have hq : lastStep d d.start (symbolsOf w n) < d.accept.length :=
            lastStep_bound d hcl d.start hstart (symbolsOf w n)
          have hq' : List.foldl (fun s t => d.step s t) d.start (List.take n w) <
              d.accept.length := by
            simpa [Dfa.stateOf, ih] using hq
          exact (hstep _ hq' t).symm

/-- 一般结构条件：若每个可达状态的 `False` 分支都是自环，则三值
`Dfa.step` 与三符号 `step3 ∘ symbolValue` 对**所有三值输入**一致。 -/
theorem step_eq_step3_of_selfFalse (d : Dfa)
    (hfalse : ∀ q, q < d.accept.length → (d.delta.getD q (q, q)).1 = q)
    (q : Nat) (hq : q < d.accept.length) (t : Trit) :
    d.step q t = d.step3 q (symbolValue t) := by
  cases t with
  | True => rfl
  | False => rfl
  | Unknown =>
      simpa [Dfa.step, Dfa.step3, symbolValue, List.getD_eq_getElem?_getD] using hfalse q hq

/-- 把 `hfalse` 条件接到任意输入的接受桥：`False` 分支自环的 DFA
不再需要输入只含 `False/True`。 -/
theorem lastStep_symbolsOf_stateOf_selfFalse (d : Dfa)
    (hstart : d.start < d.accept.length)
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length)
    (hfalse : ∀ q, q < d.accept.length → (d.delta.getD q (q, q)).1 = q)
    (w : List Trit) (n : Nat) :
    lastStep d d.start (symbolsOf w n) = d.stateOf (w.take n) :=
  lastStep_symbolsOf_stateOf_of_step d hstart hcl
    (fun q hq t => step_eq_step3_of_selfFalse d hfalse q hq t) w n

/-- parity 的 `False` 分支全部自环。 -/
theorem parity_falseSelf (q : Nat) (hq : q < 2) :
    (parityDfa.delta.getD q (q, q)).1 = q := by
  have hq' : q = 0 ∨ q = 1 := by omega
  rcases hq' with rfl | rfl <;> rfl

/-- parity 的三值单步与三符号单步一致（由结构条件，而不是三值穷举）。 -/
theorem parity_step_symbol (q : Nat) (hq : q < 2) (t : Trit) :
    parityDfa.step q t = parityDfa.step3 q (symbolValue t) :=
  step_eq_step3_of_selfFalse parityDfa parity_falseSelf q hq t

/-- mod3 的 `False` 分支全部自环。 -/
theorem mod3_falseSelf (q : Nat) (hq : q < 3) :
    (mod3Dfa.delta.getD q (q, q)).1 = q := by
  have hq' : q = 0 ∨ q = 1 ∨ q = 2 := by omega
  rcases hq' with rfl | rfl | rfl <;> rfl

/-- mod3 的三值单步与三符号单步一致。 -/
theorem mod3_step_symbol (q : Nat) (hq : q < 3) (t : Trit) :
    mod3Dfa.step q t = mod3Dfa.step3 q (symbolValue t) :=
  step_eq_step3_of_selfFalse mod3Dfa mod3_falseSelf q hq t

theorem parity_step3_closed :
    ∀ q, q < 2 → ∀ a : Fin 3, parityDfa.step3 q a.val < 2 := by
  intro q hq a
  have hq2 : q ∈ List.range 2 := List.mem_range.mpr hq
  have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
  have hcl2 : ∀ q ∈ List.range 2, ∀ a ∈ List.range 3, parityDfa.step3 q a < 2 := by
    decide
  simpa using hcl2 q hq2 a.val ha

theorem mod3_step3_closed :
    ∀ q, q < 3 → ∀ a : Fin 3, mod3Dfa.step3 q a.val < 3 := by
  intro q hq a
  have hq3 : q ∈ List.range 3 := List.mem_range.mpr hq
  have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
  have hcl3 : ∀ q ∈ List.range 3, ∀ a ∈ List.range 3, mod3Dfa.step3 q a < 3 := by
    decide
  simpa using hcl3 q hq3 a.val ha

theorem parityCell_accept_any_shape (w : List Trit) (n : Nat) :
    runCellAccept parityDfa w (n + 1) =
      acceptsState parityDfa
        (stateBits 2 (lastStep parityDfa 0 (symbolsOf w (n + 1)))) := by
  rw [runCellAccept]
  rw [ite_eq_right (by omega : n + 1 ≠ 0)]
  have hlen : n + 1 - 1 = n := by omega
  rw [runCellTrace_eq_symbols]
  rw [hlen]
  rw [symbolsOf_succ]
  have hslen : (symbolsOf w n).length = n := by simp [symbolsOf]
  have h2 : parityDfa.accept.length = 2 := rfl
  have hcl2 : ∀ q ∈ List.range 2, ∀ a ∈ List.range 3,
      parityDfa.step3 q a < 2 := by decide
  have hq0 : (0 : Nat) < 2 := by decide
  have hk2 : ∀ q, q < 2 → ∀ a : Fin 3,
      Net.forward (compileCell parityDfa) (cellInput 2 q a.val) =
        stateBits 2 (parityDfa.step3 q a.val) := by
    intro q hq a
    have hq2 : q ∈ List.range 2 :=
      List.mem_range.mpr (by simpa [h2] using hq)
    have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
    simpa [h2] using parityCell_step q hq2 a.val ha
  have hclv : ∀ q, q < 2 → ∀ a : Fin 3,
      parityDfa.step3 q a.val < 2 := by
    intro q hq a
    have hq2 : q ∈ List.range 2 :=
      List.mem_range.mpr (by simpa [h2] using hq)
    have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
    simpa [h2] using hcl2 q hq2 a.val ha
  have hstate : runCellLast parityDfa (stateBits 2 0) (symbolsOf w n) =
      stateBits 2 (lastStep parityDfa 0 (symbolsOf w n)) := by
    refine runCellLast_stateBits parityDfa ?_ hclv 0 hq0 (symbolsOf w n)
    exact hk2
  have hmain : acceptsState parityDfa
      ((runCellSymbols parityDfa (stateBits parityDfa.accept.length 0)
        (symbolsOf w n ++ [symbolOf w n])).getD (symbolsOf w n).length []) =
      acceptsState parityDfa
        (stateBits 2 (lastStep parityDfa 0 (symbolsOf w n ++ [symbolOf w n]))) := by
    rw [runCellSymbols_getD_last_snoc]
    change acceptsState parityDfa
        (Net.forward (compileCell parityDfa)
          (runCellLast parityDfa (stateBits 2 0) (symbolsOf w n) ++ symBits (symbolOf w n).val)) =
      acceptsState parityDfa
        (stateBits 2 (lastStep parityDfa 0 (symbolsOf w n ++ [symbolOf w n])))
    rw [hstate]
    change acceptsState parityDfa
        (Net.forward (compileCell parityDfa)
          (cellInput 2 (lastStep parityDfa 0 (symbolsOf w n)) (symbolOf w n).val)) =
      acceptsState parityDfa
        (stateBits 2 (lastStep parityDfa 0 (symbolsOf w n ++ [symbolOf w n])))
    rw [hk2 (lastStep parityDfa 0 (symbolsOf w n))
      (lastStep_bound parityDfa hclv 0 hq0 (symbolsOf w n)) (symbolOf w n)]
    rw [lastStep_append]
  simpa [hslen] using hmain

theorem parity_accs :
    ∀ q ∈ List.range 2, acceptsState parityDfa (stateBits 2 q) =
      parityDfa.accept.getD q false := by
  decide

theorem mod3_accs :
    ∀ q ∈ List.range 3, acceptsState mod3Dfa (stateBits 3 q) =
      mod3Dfa.accept.getD q false := by
  decide

theorem parityCell_accept_any (w : List Trit) (n : Nat) :
    runCellAccept parityDfa w (n + 1) = parityDfa.run (w.take (n + 1)) := by
  rw [parityCell_accept_any_shape]
  have hlast : lastStep parityDfa 0 (symbolsOf w (n + 1)) =
      parityDfa.stateOf (w.take (n + 1)) :=
    lastStep_symbolsOf_stateOf_selfFalse parityDfa (by decide) parity_step3_closed
      parity_falseSelf w (n + 1)
  have hlt : lastStep parityDfa 0 (symbolsOf w (n + 1)) < 2 := by
    have h2 : parityDfa.accept.length = 2 := rfl
    simpa [h2] using lastStep_bound parityDfa parity_step3_closed 0 (by decide) (symbolsOf w (n + 1))
  rw [hlast]
  have hltState : parityDfa.stateOf (w.take (n + 1)) < 2 := by
    simpa [hlast] using hlt
  have hacc := parity_accs (parityDfa.stateOf (w.take (n + 1))
    ) (List.mem_range.mpr hltState)
  rw [hacc]
  rfl

theorem mod3Cell_accept_any (w : List Trit) (n : Nat) :
    runCellAccept mod3Dfa w (n + 1) = mod3Dfa.run (w.take (n + 1)) := by
  rw [runCellAccept]
  rw [ite_eq_right (by omega : n + 1 ≠ 0)]
  have hlen : n + 1 - 1 = n := by omega
  rw [runCellTrace_eq_symbols, hlen, symbolsOf_succ]
  have hstate : runCellLast mod3Dfa (stateBits 3 0) (symbolsOf w n) =
      stateBits 3 (lastStep mod3Dfa 0 (symbolsOf w n)) := by
    have hcl3 : ∀ q ∈ List.range 3, ∀ a ∈ List.range 3, mod3Dfa.step3 q a < 3 := by
      decide
    have hk3 : ∀ q, q < 3 → ∀ a : Fin 3,
        Net.forward (compileCell mod3Dfa) (cellInput 3 q a.val) =
          stateBits 3 (mod3Dfa.step3 q a.val) := by
      intro q hq a
      have hq3 : q ∈ List.range 3 := List.mem_range.mpr hq
      have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
      simpa using mod3Cell_step q hq3 a.val ha
    have hclv : ∀ q, q < 3 → ∀ a : Fin 3, mod3Dfa.step3 q a.val < 3 := by
      intro q hq a
      have hq3 : q ∈ List.range 3 := List.mem_range.mpr hq
      have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
      simpa using hcl3 q hq3 a.val ha
    exact runCellLast_stateBits mod3Dfa hk3 hclv 0 (by decide) (symbolsOf w n)
  have hmain : acceptsState mod3Dfa
      ((runCellSymbols mod3Dfa (stateBits mod3Dfa.accept.length 0)
        (symbolsOf w n ++ [symbolOf w n])).getD (symbolsOf w n).length []) =
      acceptsState mod3Dfa
        (stateBits 3 (lastStep mod3Dfa 0 (symbolsOf w n ++ [symbolOf w n]))) := by
    rw [runCellSymbols_getD_last_snoc]
    change acceptsState mod3Dfa
        (Net.forward (compileCell mod3Dfa)
          (runCellLast mod3Dfa (stateBits 3 0) (symbolsOf w n) ++ symBits (symbolOf w n).val)) =
      acceptsState mod3Dfa
        (stateBits 3 (lastStep mod3Dfa 0 (symbolsOf w n ++ [symbolOf w n])))
    rw [hstate]
    change acceptsState mod3Dfa
        (Net.forward (compileCell mod3Dfa)
          (cellInput 3 (lastStep mod3Dfa 0 (symbolsOf w n)) (symbolOf w n).val)) =
      acceptsState mod3Dfa
        (stateBits 3 (lastStep mod3Dfa 0 (symbolsOf w n ++ [symbolOf w n])))
    have hcl3 : ∀ q ∈ List.range 3, ∀ a ∈ List.range 3, mod3Dfa.step3 q a < 3 := by
      decide
    have hk3 : ∀ q, q < 3 → ∀ a : Fin 3,
        Net.forward (compileCell mod3Dfa) (cellInput 3 q a.val) =
          stateBits 3 (mod3Dfa.step3 q a.val) := by
      intro q hq a
      have hq3 : q ∈ List.range 3 := List.mem_range.mpr hq
      have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
      simpa using mod3Cell_step q hq3 a.val ha
    have hclv : ∀ q, q < 3 → ∀ a : Fin 3, mod3Dfa.step3 q a.val < 3 := by
      intro q hq a
      have hq3 : q ∈ List.range 3 := List.mem_range.mpr hq
      have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
      simpa using hcl3 q hq3 a.val ha
    rw [hk3 (lastStep mod3Dfa 0 (symbolsOf w n))
      (lastStep_bound mod3Dfa hclv 0 (by decide) (symbolsOf w n)) (symbolOf w n)]
    rw [lastStep_append]
  have hslen : (symbolsOf w n).length = n := by simp [symbolsOf]
  have hshape : acceptsState mod3Dfa
      ((runCellSymbols mod3Dfa (stateBits mod3Dfa.accept.length 0)
        (symbolsOf w n ++ [symbolOf w n])).getD n []) =
      acceptsState mod3Dfa
        (stateBits 3 (lastStep mod3Dfa 0 (symbolsOf w n ++ [symbolOf w n]))) := by
    simpa [hslen] using hmain
  rw [hshape]
  have hlast : lastStep mod3Dfa 0 (symbolsOf w (n + 1)) =
      mod3Dfa.stateOf (w.take (n + 1)) :=
    lastStep_symbolsOf_stateOf_selfFalse mod3Dfa (by decide) mod3_step3_closed
      mod3_falseSelf w (n + 1)
  have hlastApp : lastStep mod3Dfa 0 (symbolsOf w n ++ [symbolOf w n]) =
      mod3Dfa.stateOf (w.take (n + 1)) := by
    simpa [symbolsOf_succ] using hlast
  have hlt : lastStep mod3Dfa 0 (symbolsOf w (n + 1)) < 3 := by
    have h3 : mod3Dfa.accept.length = 3 := rfl
    simpa [h3] using lastStep_bound mod3Dfa mod3_step3_closed 0 (by decide) (symbolsOf w (n + 1))
  rw [hlastApp]
  have hltState : mod3Dfa.stateOf (w.take (n + 1)) < 3 := by
    simpa [hlast] using hlt
  have hacc := mod3_accs (mod3Dfa.stateOf (w.take (n + 1))) (List.mem_range.mpr hltState)
  rw [hacc]
  rfl

/-- 反例 DFA：状态 0 的 `False` 分支走到 1，不是自环；`accept = [true, false]`。 -/
def nonSelfFalseDfa : Dfa where
  start := 0
  accept := [true, false]
  delta := [(1, 0), (1, 0)]

theorem symbolsOf_replicate_unknown (n : Nat) :
    symbolsOf (List.replicate n (Ternary.Unknown)) n = List.replicate n (2 : Fin 3) := by
  have hlen : (List.range n).length = n := by simp
  have hR : List.replicate n (2 : Fin 3) =
      List.replicate (List.range n).length (2 : Fin 3) := by
    rw [hlen]
  rw [hR, symbolsOf, List.map_eq_replicate_iff]
  intro i hi
  have hi' : i < n := List.mem_range.mp hi
  simp [symbolOf, hi']

theorem stepVals_nonSelfFalse_unknown (n : Nat) :
    stepVals nonSelfFalseDfa 0 (List.replicate n (2 : Fin 3)) = List.replicate n 0 := by
  induction n with
  | zero => rfl
  | succ n ih =>
      rw [List.replicate_succ, stepVals]
      have hstep : nonSelfFalseDfa.step3 0 (2 : Fin 3).val = 0 := by decide
      rw [hstep]
      dsimp only
      rw [ih]
      rw [List.replicate_succ]

theorem nonSelfFalse_cell_step (q : Nat) (hq : q < 2) (a : Fin 3) :
    Net.forward (compileCell nonSelfFalseDfa) (cellInput 2 q a.val) =
      stateBits 2 (nonSelfFalseDfa.step3 q a.val) := by
  have hq2 : q ∈ List.range 2 := List.mem_range.mpr (by simpa using hq)
  have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
  have hall : ∀ q ∈ List.range 2, ∀ a ∈ List.range 3,
      Net.forward (compileCell nonSelfFalseDfa) (cellInput 2 q a) =
        stateBits 2 (nonSelfFalseDfa.step3 q a) := by
    decide
  simpa using hall q hq2 a.val ha

theorem nonSelfFalse_step3_closed (q : Nat) (hq : q < 2) (a : Fin 3) :
    nonSelfFalseDfa.step3 q a.val < 2 := by
  have hq2 : q ∈ List.range 2 := List.mem_range.mpr (by simpa using hq)
  have ha : a.val ∈ List.range 3 := List.mem_range.mpr a.isLt
  have hall : ∀ q ∈ List.range 2, ∀ a ∈ List.range 3,
      nonSelfFalseDfa.step3 q a < 2 := by
    decide
  simpa using hall q hq2 a.val ha

theorem nonSelfFalse_trace_unknown (n : Nat) :
    runCellTrace nonSelfFalseDfa (List.replicate n (Ternary.Unknown)) n =
      List.replicate n (stateBits nonSelfFalseDfa.accept.length 0) := by
  rw [runCellTrace_eq_symbols]
  rw [symbolsOf_replicate_unknown]
  rw [runCellSymbols_eq nonSelfFalseDfa nonSelfFalse_cell_step nonSelfFalse_step3_closed 0 (by decide)]
  rw [stepVals_nonSelfFalse_unknown]
  simp

theorem nonSelfFalse_foldl_unknown (q : Nat) (hq : q < 2) :
    ∀ n : Nat,
      List.foldl (fun s t => nonSelfFalseDfa.step s t) q
        (List.replicate n (Ternary.Unknown)) = if n = 0 then q else 1 := by
  intro n
  induction n generalizing q with
  | zero => simp
  | succ n ih =>
      rw [List.replicate_succ, List.foldl_cons]
      have hstep : nonSelfFalseDfa.step q (Ternary.Unknown) = 1 := by
        have hq' : q = 0 ∨ q = 1 := by omega
        rcases hq' with rfl | rfl <;> simp [nonSelfFalseDfa, Dfa.step]
      rw [hstep]
      rw [ih 1 (by decide)]
      simp

theorem nonSelfFalse_stateOf_unknown (n : Nat) (hn : 0 < n) :
    nonSelfFalseDfa.stateOf (List.replicate n (Ternary.Unknown)) = 1 := by
  unfold Dfa.stateOf
  rw [show nonSelfFalseDfa.start = 0 by rfl]
  rw [nonSelfFalse_foldl_unknown 0 (by decide) n]
  have hn0 : n ≠ 0 := by omega
  simp [hn0]

theorem nonSelfFalse_accept_unknown (n : Nat) (hn : 0 < n) :
    runCellAccept nonSelfFalseDfa (List.replicate n (Ternary.Unknown)) n = true := by
  rw [runCellAccept]
  rw [ite_eq_right (by omega : n ≠ 0)]
  rw [nonSelfFalse_trace_unknown]
  have hlast : (List.replicate n (stateBits nonSelfFalseDfa.accept.length 0)).getD (n - 1) [] =
      stateBits nonSelfFalseDfa.accept.length 0 := by
    cases n with
    | zero => omega
    | succ k => simp
  rw [hlast]
  decide

theorem nonSelfFalse_run_unknown (n : Nat) (hn : 0 < n) :
    nonSelfFalseDfa.run (List.replicate n (Ternary.Unknown)) = false := by
  rw [Dfa.run, nonSelfFalse_stateOf_unknown n hn]
  simp [nonSelfFalseDfa]

/-- **任意长度族**：对任意 `n > 0`，全 `Unknown` 串上 cell 接受为真，
显式 DFA 的 `run` 为假；因此两者不等价。`nonSelfFalseDfa_unknown_ne` 是 `n = 1`，
`nonSelfFalseDfa_unknown_run3_ne` 是 `n = 3` 的特例。 -/
theorem nonSelfFalseDfa_unknown_run_ne (n : Nat) (hn : 0 < n) :
    runCellAccept nonSelfFalseDfa (List.replicate n (Ternary.Unknown)) n ≠
      nonSelfFalseDfa.run (List.replicate n (Ternary.Unknown)) := by
  rw [nonSelfFalse_accept_unknown n hn, nonSelfFalse_run_unknown n hn]
  decide

/-- **负结果**：对 `False` 分支非自环的一般 DFA，`Unknown` 输入不与
`encode3` 的 End 自环等价。单步 `[Unknown]` 上 cell 接受（End 自环留在状态 0），
而显式 DFA 把 `Unknown` 读成 `p.1 = 1`，拒绝。 -/
theorem nonSelfFalseDfa_unknown_ne :
    runCellAccept nonSelfFalseDfa [.Unknown] 1 ≠
      nonSelfFalseDfa.run [.Unknown] := by
  decide

/-- **整串负结果**：把单步反例延伸到 3 个 `Unknown`。cell 侧 `Unknown → End`
自环留在状态 0，接受；显式 DFA 侧第一步走到状态 1 并停留，拒绝。
`nonSelfFalseDfa_unknown_run_ne` 已把这条推广到任意 `n > 0`。 -/
theorem nonSelfFalseDfa_unknown_run3_ne :
    runCellAccept nonSelfFalseDfa [.Unknown, .Unknown, .Unknown] 3 ≠
      nonSelfFalseDfa.run [.Unknown, .Unknown, .Unknown] := by
  decide

end Logic
end WSP
end TritFormal

-- @proof-triple positive: symbolOf_eq_opt
-- @proof-triple negative: nonSelfFalseDfa_unknown_run_ne
-- @proof-triple hardened: lastStep_bound
