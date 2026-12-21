import Init.Data.List.Zip
import TritFormal.WSPLogicCellWords
import TritFormal.WSPLogicCellAccept
import TritFormal.WSPLogicCompileReadout
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

/-!
# 任意 DFA 的 `compile_cell` 单步、轨迹与接受

模型对应 `benchmarks/wsp-internal-logic/src/compile.rs::compile_cell`（Lean 侧
`cellL1` / `cellL2` 按同一 l1/l2 构造展开）。本文件把 `compileCell` 的单步正确性从
`parity` / `mod3` 两个固定夹具推广到 **任意 DFA**：`cell_step_any` 证明对任意 `d`、`q < d.accept.length`、`a < 3`，

```text
Net.forward (compileCell d) (cellInput d.accept.length q a)
  = stateBits d.accept.length (d.step3 q a)
```

证明链先把 cell 的 AND 层 (`cellL1_sum`) 与 OR 层 (`cellL2_sum`) 的逐行点积和
算成显式符号计数，再用 `sourcesFor` 的支撑集把 OR 行化为
`if d.step3 q a = j then 1 else -1`。为去掉 `Classical.choice`，这里没有使用
`List.nodup_range`、`beq_iff_eq`、`List.contains_iff` 或 `by_cases` 于
`∈` 命题上，而是自备 `range_nodup`、`hasTarget`、`beq_false_decide`、
`hasTarget_true_of_mem` / `not_mem_of_hasTarget_false` 等 choice-free 工具。

在单步之上，`runCellSymbols_any` / `runCellTrace_any` 在状态数非空 + 状态闭合
前提下给出任意合法符号序列 / 实际 `encode3` 串的轨迹（初始状态固定 0）；`runCellAccept_any` 再把
`runCellAccept d w (n+1)` 接到显式 DFA 的 `d.run (w.take (n+1))`，前提是
`step` 与 `step3` 经 `symbolValue` 一致。`runCellAccept_any_binary` 在 `w` 只含
`True`/`False` 时完全去掉 `hstep`：任意 DFA 的二值输入都满足
`runCellAccept d w (n+1) = d.run (w.take (n+1))`。`runCellAccept_any_selfFalse`
把 `hstep` 换成结构条件 `delta[q][0] = q`，覆盖 `parity` / `mod3` 以及所有
`False` 分支自环的 DFA（含任意 `Unknown` 输入）。

状态闭合已从假设抬成 `Dfa.WF`（定义在 `WSPLogic.lean`）：`start` 界内 + 每个
状态两个 `delta` 目标界内。`Dfa.step3_lt_of_wf` 把它转成任意 `Fin 3` 的
`step3` 界内；`parityDfa_wf` / `mod3Dfa_wf` 是两个实例。本文件尾部的
`runCellAccept_any_binary_wf` / `runCellAccept_any_selfFalse_wf` /
`runCellAccept_any_wf` 已把 `hstart`/`hcl` 消掉；二值输入不需要 `hstep`，
三值自环 DFA 用 `hfalse`，一般三值仍需显式 `hstep`。三者都覆盖 `n+1` 步
（至少 1 步）；0 步由文件尾部的 `runCellAccept_zero` / `runCellAccept_zero_eq_run`
（`d.start = 0`）桥到 `d.run (w.take 0)`。`runCellTrace` 现在固定从状态 0 初始化，
与 Rust `initial_state(k)` 一致；接受桥额外要求 `d.start = 0`，因为显式 `Dfa.run`
仍从 `d.start` 起步。若不想假设 `d.start = 0`，用 §10.5 的
`runCellAccept_any_*_normalized` 把目标换成 `{ d with start := 0 }.run`。
它们仍不是 Rust `compile_cell` 的源码级 refinement。

边界：单步无条件（`cell_step_any`）；轨迹需要状态数非空 + 状态闭合，接受另需
`d.start = 0`（或换成 §10.5 的归一化目标），不是无条件 L-C，也不是 Lean 模型 =
Rust `compile_cell` 的 refinement；Rust 侧仍靠
形状/轨迹对拍。`runCellTrace` 固定从状态 0 起步，与 Rust `initial_state(k)` 一致；
接受桥仍要求 `d.start = 0`，因为显式 `Dfa.run` 从 `d.start` 起步。二值接受的
`runCellAccept_any_binary` 不需要 `hstep`；三值输入若
`False` 分支非自环，`hstep` 不自动成立，`Unknown` 会落到 `delta[q][0]` 而不是
`step3` 的自环。
-/
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unnecessarySimpa false
namespace TritFormal
namespace WSP
namespace Logic
def emptyLayer : Layer := { rows := 0, cols := 0, w := [], b := [], s := [] }
def cellL1W (d : Dfa) (i j : Nat) : Trit :=
  if i < 3 * d.accept.length then
    (if j = i / 3 ∨ j = d.accept.length + i % 3 then Ternary.True else Ternary.Unknown)
  else Ternary.Unknown
def cellL1B (d : Dfa) (i : Nat) : Trit :=
  if i < 3 * d.accept.length then Ternary.False else Ternary.True
def cellL1 (d : Dfa) : Layer :=
  mkLayer (3 * d.accept.length + (maxSources d - 1)) (d.accept.length + 3) (cellL1W d) (cellL1B d)
theorem stateBits_length (k q : Nat) : (stateBits k q).length = k := by simp [stateBits]
theorem stateBits_getD_lt (k q j : Nat) (hj : j < k) :
    (stateBits k q).getD j .Unknown = (if j = q then .True else .False) := by
  have h := getD_map_getElem (f := fun j => if j = q then Ternary.True else Ternary.False)
    (l := List.range k) (i := j) (d := Ternary.Unknown) (by simpa [stateBits] using hj)
  simpa [stateBits, List.getElem_range] using h
theorem cellInput_state_getD (k q a j : Nat) (hj : j < k) :
    (cellInput k q a).getD j .Unknown = (if j = q then .True else .False) := by
  rw [cellInput, List.getD_eq_getElem?_getD]
  have hjlen : j < (stateBits k q).length := by rw [stateBits_length]; exact hj
  rw [List.getElem?_append_left hjlen]
  have h := stateBits_getD_lt k q j hj
  simpa [List.getD_eq_getElem?_getD] using h
theorem symBits_getD_lt (a i : Nat) (ha : a < 3) (hi : i < 3) :
    (symBits a).getD i .Unknown = (if i = a then .True else .False) := by
  have ha' : a ∈ List.range 3 := List.mem_range.mpr ha
  have hi' : i ∈ List.range 3 := List.mem_range.mpr hi
  have h : ∀ a ∈ List.range 3, ∀ i ∈ List.range 3,
      (symBits a).getD i .Unknown = (if i = a then .True else .False) := by decide
  exact h a ha' i hi'
theorem cellInput_sym_getD' (k q a j : Nat) (ha : a < 3)
    (hk : k ≤ j) (hj : j < k + 3) :
    (cellInput k q a).getD j .Unknown = (if j - k = a then .True else .False) := by
  rw [cellInput, List.getD_eq_getElem?_getD, List.getElem?_append]
  have hnot : ¬ j < (stateBits k q).length := by rw [stateBits_length]; omega
  rw [ite_eq_right hnot]
  have hsub : j - (stateBits k q).length = j - k := by rw [stateBits_length]
  rw [hsub]
  have hlt : j - k < 3 := by omega
  exact symBits_getD_lt a (j - k) ha hlt
theorem cellL1W_true_state (d : Dfa) (i : Nat) (hi : i < 3 * d.accept.length) :
    cellL1W d i (i / 3) = Ternary.True := by simp [cellL1W, hi]
theorem cellL1W_true_sym (d : Dfa) (i : Nat) (hi : i < 3 * d.accept.length) :
    cellL1W d i (d.accept.length + i % 3) = Ternary.True := by simp [cellL1W, hi]
theorem cellL1W_unknown_off (d : Dfa) (i j : Nat) (hi : i < 3 * d.accept.length)
    (h1 : j ≠ i / 3) (h2 : j ≠ d.accept.length + i % 3) :
    cellL1W d i j = Ternary.Unknown := by simp [cellL1W, hi, h1, h2]
theorem cellL1_sum (d : Dfa) (q a i : Nat) (hq : q < d.accept.length) (ha : a < 3)
    (hi : i < 3 * d.accept.length) :
    ((List.range (d.accept.length + 3)).map (fun j =>
      (cellL1W d i j).toInt *
      ((cellInput d.accept.length q a).getD j Ternary.Unknown).toInt)).sum =
      (if i / 3 = q then (1 : Int) else -1) +
      (if i % 3 = a then (1 : Int) else -1) := by
  have hdiv : i / 3 < d.accept.length := by
    rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 3)]
    simpa [Nat.mul_comm] using hi
  have hmod : i % 3 < 3 := Nat.mod_lt _ (by decide)
  let f : Nat → Int := fun j =>
    (cellL1W d i j).toInt *
    ((cellInput d.accept.length q a).getD j Ternary.Unknown).toInt
  let S : List Nat := [i / 3, d.accept.length + i % 3]
  have hnd : S.Nodup := by
    simp only [S, List.nodup_cons, List.mem_cons, List.mem_singleton, List.not_mem_nil,
      not_false_eq_true, and_true]
    constructor
    · have hgt : i / 3 < d.accept.length + i % 3 := Nat.lt_of_lt_of_le hdiv (Nat.le_add_right _ _)
      simpa using Nat.ne_of_lt hgt
    · simp
  have hlt : ∀ s ∈ S, s < d.accept.length + 3 := by
    intro s hs
    simp only [S, List.mem_cons, List.mem_singleton] at hs
    have hs' : s = i / 3 ∨ s = d.accept.length + i % 3 := by simpa using hs
    rcases hs' with rfl | rfl
    · exact Nat.lt_add_right 3 hdiv
    · exact Nat.add_lt_add_left hmod d.accept.length
  have hzero : ∀ j, j < d.accept.length + 3 → j ∉ S → f j = 0 := by
    intro j hj hjs
    have h1 : j ≠ i / 3 := by
      intro h; exact hjs (by simp [S, h])
    have h2 : j ≠ d.accept.length + i % 3 := by
      intro h; exact hjs (by simp [S, h])
    simp [f, Trit.toInt, Int.zero_mul, cellL1W_unknown_off d i j hi h1 h2]
  rw [sum_range_support (n := d.accept.length + 3) (f := f) (S := S) hnd hlt hzero]
  simp only [S, List.map_cons, List.map_nil, List.sum_cons, List.sum_nil, f]
  have hstate : (cellInput d.accept.length q a).getD (i / 3) Ternary.Unknown =
      (if i / 3 = q then Ternary.True else Ternary.False) :=
    cellInput_state_getD d.accept.length q a (i / 3) hdiv
  have hsym : (cellInput d.accept.length q a).getD (d.accept.length + i % 3) Ternary.Unknown =
      (if i % 3 = a then Ternary.True else Ternary.False) := by
    have h := cellInput_sym_getD' d.accept.length q a (d.accept.length + i % 3) ha (Nat.le_add_right d.accept.length (i % 3)) (Nat.add_lt_add_left hmod d.accept.length)
    simpa [Nat.add_sub_cancel_left] using h
  rw [hstate, hsym]
  simp [cellL1W_true_state d i hi, cellL1W_true_sym d i hi, Trit.toInt]
  by_cases h1 : i / 3 = q
  · by_cases h2 : i % 3 = a <;> simp [h1, h2]
  · by_cases h2 : i % 3 = a <;> simp [h1, h2]
end Logic
end WSP
end TritFormal


namespace TritFormal
namespace WSP
namespace Logic

theorem l1_row_sign2 (k q a i : Nat) (hq : q < k) (ha : a < 3) (hi : i < 3 * k) :
    signOf ((if i / 3 = q then (1 : Int) else -1) +
      (if i % 3 = a then (1 : Int) else -1) - 1) =
      if i = 3 * q + a then .True else .False := by
  by_cases h : i = 3 * q + a
  · have h1 : i / 3 = q := by omega
    have h2 : i % 3 = a := by omega
    rw [ite_eq_left h, ite_eq_left h1, ite_eq_left h2]
    decide
  · rw [ite_eq_right h]
    by_cases h1 : i / 3 = q
    · by_cases h2 : i % 3 = a
      · omega
      · rw [ite_eq_left h1, ite_eq_right h2]
        decide
    · by_cases h2 : i % 3 = a
      · rw [ite_eq_right h1, ite_eq_left h2]
        decide
      · rw [ite_eq_right h1, ite_eq_right h2]
        decide
theorem cellL1_rows (d : Dfa) : (cellL1 d).rows = 3 * d.accept.length + (maxSources d - 1) := by
  simp [cellL1, mkLayer]
theorem cellL1_w_len (d : Dfa) : (cellL1 d).w.length = (cellL1 d).rows := by simp [cellL1, mkLayer]
theorem cellL1_b_len (d : Dfa) : (cellL1 d).b.length = (cellL1 d).rows := by simp [cellL1, mkLayer]
theorem cellInput_len (d : Dfa) (q a : Nat) :
    (cellInput d.accept.length q a).length = (cellL1 d).cols := by
  simp [cellInput, stateBits_length, symBits_length, cellL1, mkLayer, List.length_append]
theorem cellL1_act_getD (d : Dfa) (q a i : Nat) (hq : q < d.accept.length) (ha : a < 3)
    (hrows : i < (cellL1 d).rows) :
    (Layer.act (cellL1 d) (cellInput d.accept.length q a)).getD i Ternary.Unknown =
      if i < 3 * d.accept.length then
        (if i = 3 * q + a then Ternary.True else Ternary.False)
      else Ternary.True := by
  rw [Layer.act_getD (cellL1 d) (cellInput d.accept.length q a) i hrows
    (by simpa using cellL1_w_len d) (by simpa using cellL1_b_len d)]
  simp only [cellL1]
  rw [preAct_mkLayer (rows := 3 * d.accept.length + (maxSources d - 1))
    (cols := d.accept.length + 3) (wf := cellL1W d) (bf := cellL1B d)
    (x := cellInput d.accept.length q a) (cellInput_len d q a) i hrows]
  by_cases hi : i < 3 * d.accept.length
  · rw [ite_eq_left hi]
    rw [cellL1_sum d q a i hq ha hi]
    simp [cellL1B, hi, Trit.toInt]
    rw [show (-1 : Int) +
        ((if i / 3 = q then (1 : Int) else -1) +
         (if i % 3 = a then (1 : Int) else -1)) =
        ((if i / 3 = q then (1 : Int) else -1) +
         (if i % 3 = a then (1 : Int) else -1)) - 1 by omega]
    rw [l1_row_sign2 d.accept.length q a i hq ha hi]
  · rw [ite_eq_right hi]
    have hzero : ((List.range (d.accept.length + 3)).map (fun j =>
        (cellL1W d i j).toInt *
        ((cellInput d.accept.length q a).getD j Ternary.Unknown).toInt)).sum = 0 := by
      apply sum_eq_zero_of_forall
      intro x hx
      simp only [List.mem_map, List.mem_range] at hx
      rcases hx with ⟨j, hj, rfl⟩
      simp [cellL1W, hi, Trit.toInt]
    rw [hzero]
    simp [cellL1B, hi, Trit.toInt, signOf]

end Logic
end WSP
end TritFormal

namespace TritFormal
namespace WSP
namespace Logic

def cellL2W (d : Dfa) (j i : Nat) : Trit :=
  let src := sourcesFor d j
  if src.isEmpty then Ternary.Unknown
  else if src.any (fun s => s == i) then Ternary.True
  else if 3 * d.accept.length ≤ i ∧ i < 3 * d.accept.length + (src.length - 1) then
    Ternary.True
  else Ternary.Unknown
def cellL2B (d : Dfa) (j : Nat) : Trit :=
  if (sourcesFor d j).isEmpty then Ternary.False else Ternary.Unknown
def cellL2 (d : Dfa) : Layer :=
  mkLayer d.accept.length (3 * d.accept.length + (maxSources d - 1)) (cellL2W d) (cellL2B d)
theorem cellL1_eq2 (d : Dfa) :
    ((compileCell d).layers).getD 0 emptyLayer = cellL1 d := by
  simp [cellL1, compileCell, mkLayer, cellL1W, cellL1B]
theorem cellL2_eq (d : Dfa) :
    ((compileCell d).layers).getD 1 emptyLayer = cellL2 d := by
  simp [cellL2, compileCell, mkLayer, cellL2W, cellL2B, List.getD_cons_succ, List.getD_cons_zero]
theorem cellL2_w_len (d : Dfa) : (cellL2 d).w.length = (cellL2 d).rows := by simp [cellL2, mkLayer]
theorem cellL2_b_len (d : Dfa) : (cellL2 d).b.length = (cellL2 d).rows := by simp [cellL2, mkLayer]
theorem cellL2_cols (d : Dfa) : (cellL2 d).cols = 3 * d.accept.length + (maxSources d - 1) := by simp [cellL2, mkLayer]
theorem cells_eq_compile (d : Dfa) :
    (compileCell d).layers = [cellL1 d, cellL2 d] := by
  rw [← cellL1_eq2 d, ← cellL2_eq d]
  simp [compileCell, List.getD_cons_zero, List.getD_cons_succ]

end Logic
end WSP
end TritFormal


namespace TritFormal
namespace WSP
namespace Logic

theorem mem_sourcesFor_iff2 (d : Dfa) (j x : Nat) :
    x ∈ sourcesFor d j ↔
      ∃ q, q < d.accept.length ∧ ∃ a, a < 3 ∧ x = q * 3 + a ∧ d.step3 q a = j := by
  simp only [sourcesFor, List.mem_flatMap, List.mem_map, List.mem_filter, List.mem_range]
  constructor
  · intro hx'
    rcases hx' with ⟨q, hq, a, ⟨ha, hstep⟩, hxa⟩
    exact ⟨q, hq, a, ha, hxa.symm, by simpa using hstep⟩
  · intro h
    rcases h with ⟨q, hq, a, ha, hxa, hstep⟩
    exact ⟨q, hq, a, ⟨ha, by simpa using hstep⟩, hxa.symm⟩
theorem sourcesFor_lt (d : Dfa) (j i : Nat) (hi : i ∈ sourcesFor d j) :
    i < 3 * d.accept.length := by
  rcases (mem_sourcesFor_iff2 d j i).mp hi with ⟨q, hq, a, ha, rfl, hstep⟩
  omega
theorem sourcesFor_nonempty (d : Dfa) (j : Nat) (hj : j < d.accept.length) :
    (sourcesFor d j).isEmpty = false := by
  have hmem : j * 3 + 2 ∈ sourcesFor d j := by
    apply (mem_sourcesFor_iff2 d j (j * 3 + 2)).mpr
    exact ⟨j, hj, 2, by decide, rfl, by simp [Dfa.step3]⟩
  rw [List.isEmpty_eq_false_iff]
  intro hempty
  rw [hempty] at hmem
  simp at hmem
end Logic
end WSP
end TritFormal

namespace TritFormal
namespace WSP
namespace Logic

theorem mem_sourcesFor_cell (d : Dfa) (j q a : Nat)
    (hq : q < d.accept.length) (ha : a < 3) :
    (3 * q + a ∈ sourcesFor d j) ↔ d.step3 q a = j := by
  rw [mem_sourcesFor_iff2]
  constructor
  · rintro ⟨q', hq', a', ha', hx, hstep⟩
    have hqeq : q' = q := by omega
    have haeq : a' = a := by omega
    simpa [hqeq, haeq] using hstep
  · intro hstep
    exact ⟨q, hq, a, ha, by omega, hstep⟩
end Logic
end WSP
end TritFormal


namespace TritFormal
namespace WSP
namespace Logic

theorem eq_of_beq_true (a b : Nat) (h : (a == b) = true) : a = b := by
  change decide (a = b) = true at h
  exact of_decide_eq_true h
theorem beq_self_decide (a : Nat) : (a == a) = true := by
  change decide (a = a) = true
  rw [decide_eq_true_eq]
theorem beq_false_decide (a b : Nat) (h : a ≠ b) : (a == b) = false := by
  change decide (a = b) = false
  rw [decide_eq_false_iff_not]
  exact h
theorem any_beq_true_of_mem (l : List Nat) (i : Nat) (h : i ∈ l) :
    l.any (fun s => s == i) = true := by
  induction l with
  | nil => exact absurd h (by simp)
  | cons a as ih =>
      by_cases heq : a = i
      · subst a
        rw [List.any_cons, beq_self_decide, Bool.true_or]
      · have htail : i ∈ as := by
          rcases List.mem_cons.mp h with hh | ht
          · exact absurd hh.symm heq
          · exact ht
        have hb : (a == i) = false := beq_false_decide a i heq
        rw [List.any_cons, hb, ih htail, Bool.false_or]

theorem cellL2_any_false (d : Dfa) (j i : Nat) (hnot : i ∉ sourcesFor d j) :
    (sourcesFor d j).any (fun s => s == i) = false := by
  apply List.any_eq_false.mpr
  intro s hs hbeq
  have hsi : s = i := eq_of_beq_true s i hbeq
  subst s
  exact hnot hs
theorem cellL2W_true_mem (d : Dfa) (j i : Nat) (hj : j < d.accept.length)
    (hmem : i ∈ sourcesFor d j) :
    cellL2W d j i = Ternary.True := by
  have hnonempty : (sourcesFor d j).isEmpty = false := sourcesFor_nonempty d j hj
  have hany : (sourcesFor d j).any (fun s => s == i) = true :=
    any_beq_true_of_mem (sourcesFor d j) i hmem
  simp [cellL2W, hnonempty, hany]
theorem cellL2W_true_const (d : Dfa) (j i t : Nat) (hj : j < d.accept.length)
    (hi : i = 3 * d.accept.length + t) (ht : t < (sourcesFor d j).length - 1) :
    cellL2W d j i = Ternary.True := by
  have hnonempty : (sourcesFor d j).isEmpty = false := sourcesFor_nonempty d j hj
  have hnot : i ∉ sourcesFor d j := by
    intro hmem
    have hlt := sourcesFor_lt d j i hmem
    have hge : 3 * d.accept.length ≤ i := by
      simpa [hi] using Nat.le_add_right (3 * d.accept.length) t
    exact Nat.not_lt_of_le hge hlt
  have hany := cellL2_any_false d j i hnot
  have hcond : 3 * d.accept.length ≤ i ∧ i < 3 * d.accept.length + ((sourcesFor d j).length - 1) := by
    constructor
    · simpa [hi] using Nat.le_add_right (3 * d.accept.length) t
    · simpa [hi] using Nat.add_lt_add_left ht (3 * d.accept.length)
  simp only [cellL2W, hnonempty, hany, Bool.false_eq_true, ite_false]
  rw [ite_eq_left hcond]
theorem cellL2W_unknown_off (d : Dfa) (j i : Nat) (hj : j < d.accept.length)
    (hnot : i ∉ sourcesFor d j)
    (hcond : ¬(3 * d.accept.length ≤ i ∧ i < 3 * d.accept.length + ((sourcesFor d j).length - 1))) :
    cellL2W d j i = Ternary.Unknown := by
  have hnonempty : (sourcesFor d j).isEmpty = false := sourcesFor_nonempty d j hj
  have hany := cellL2_any_false d j i hnot
  simp [cellL2W, hnonempty, hany, hcond]
end Logic
end WSP
end TritFormal


namespace TritFormal
namespace WSP
namespace Logic

theorem range_nodup (n : Nat) : List.Pairwise (fun x y => x ≠ y) (List.range n) := by
  have h : (List.range n).Nodup := by
    induction n with
    | zero => simp
    | succ n ih =>
        rw [List.range_succ, List.nodup_append]
        exact ⟨ih, by simp, by
          intro a ha b hb
          simp only [List.mem_range] at ha
          simp only [List.mem_singleton] at hb
          subst b
          omega⟩
  simpa only [List.nodup_iff_pairwise_ne] using h

theorem sourcesFor_nodup2 (d : Dfa) (j : Nat) : (sourcesFor d j).Nodup := by
  rw [sourcesFor, List.nodup_iff_pairwise_ne, List.pairwise_flatMap]
  constructor
  · intro q hq
    exact List.Pairwise.map (fun a => q * 3 + a)
      (by intro a b hab; omega)
      (List.Pairwise.sublist List.filter_sublist (range_nodup 3))
  · exact List.Pairwise.imp (by
      intro q1 q2 hne x hx y hy
      simp only [List.mem_map, List.mem_filter, List.mem_range] at hx hy
      rcases hx with ⟨a, ha, rfl⟩
      rcases hy with ⟨b, hb, rfl⟩
      intro heq
      apply hne
      omega) (range_nodup d.accept.length)
theorem foldl_max_le2 (l : List Nat) (f : Nat → Nat) (init : Nat) :
    init ≤ l.foldl (fun m x => Nat.max m (f x)) init := by
  induction l generalizing init with
  | nil => simp
  | cons a as ih =>
      simp only [List.foldl_cons]
      exact Nat.le_trans (Nat.le_max_left _ _) (ih (init := Nat.max init (f a)))
theorem foldl_max_ge_mem2 (l : List Nat) (f : Nat → Nat) (init j : Nat) (hj : j ∈ l) :
    f j ≤ l.foldl (fun m x => Nat.max m (f x)) init := by
  induction l generalizing init with
  | nil => simp at hj
  | cons a as ih =>
      simp only [List.foldl_cons]
      rcases List.mem_cons.mp hj with h | hja
      · subst j
        exact Nat.le_trans (Nat.le_max_right _ _)
          (foldl_max_le2 as f (Nat.max init (f a)))
      · exact ih (init := Nat.max init (f a)) hja
theorem sourcesFor_length_le_maxSources2 (d : Dfa) (j : Nat) (hj : j < d.accept.length) :
    (sourcesFor d j).length ≤ maxSources d := by
  exact foldl_max_ge_mem2 (List.range d.accept.length) (fun x => (sourcesFor d x).length) 0 j
    (List.mem_range.mpr hj)
def hasTarget : List Nat → Nat → Bool
  | [], _ => false
  | a :: as, t => if a = t then true else hasTarget as t

theorem hasTarget_self (as : List Nat) (t : Nat) : hasTarget (t :: as) t = true := by
  simp [hasTarget]
theorem hasTarget_ne (a : Nat) (as : List Nat) (t : Nat) (h : a ≠ t) :
    hasTarget (a :: as) t = hasTarget as t := by
  simp [hasTarget, h]
theorem hasTarget_false_of_not_mem (as : List Nat) (t : Nat) (h : t ∉ as) :
    hasTarget as t = false := by
  induction as with
  | nil => rfl
  | cons a as ih =>
      have hhead : a ≠ t := by
        intro heq
        have hmem : t ∈ a :: as := by
          rw [← heq]
          exact List.mem_cons_self
        exact h hmem
      have htail : t ∉ as := by
        intro hm
        exact h (List.mem_cons_of_mem a hm)
      simp [hasTarget, hhead, ih htail]
theorem hasTarget_true_of_mem (as : List Nat) (t : Nat) (h : t ∈ as) : hasTarget as t = true := by
  induction as with
  | nil => exact absurd h (by simp)
  | cons a as ih =>
      by_cases heq : a = t
      · simp [hasTarget, heq]
      · have htail : t ∈ as := by
          rcases List.mem_cons.mp h with hh | ht
          · exact absurd hh.symm heq
          · exact ht
        simp [hasTarget, heq, ih htail]

theorem sum_map_has (l : List Nat) (hnd : l.Nodup) (target : Nat) :
    (l.map (fun i => if i = target then (1 : Int) else -1)).sum =
      if hasTarget l target then (2 - (l.length : Int)) else -(l.length : Int) := by
  induction l with
  | nil => simp [hasTarget]
  | cons a as ih =>
      have hnd' := List.nodup_cons.mp hnd
      have hnot : a ∉ as := hnd'.1
      have hndas : as.Nodup := hnd'.2
      by_cases h : a = target
      · subst a
        have hfalse : hasTarget as target = false := hasTarget_false_of_not_mem as target hnot
        have htrue : hasTarget (target :: as) target = true := hasTarget_self as target
        rw [List.map_cons, List.sum_cons, ih hndas]
        rw [ite_eq_right (Bool.eq_false_iff.mp hfalse), ite_eq_left htrue]
        simp [List.length_cons, Int.sub_eq_add_neg]
        rw [Int.neg_add]
        omega
      · have hcons : hasTarget (a :: as) target = hasTarget as target := hasTarget_ne a as target h
        rw [List.map_cons, List.sum_cons, ih hndas, hcons]
        by_cases hc : hasTarget as target = true
        · rw [ite_eq_left hc, ite_eq_left hc]
          simp [h, List.length_cons, Int.sub_eq_add_neg]
          rw [Int.neg_add]
          omega
        · rw [ite_eq_right hc, ite_eq_right hc]
          simp [h, List.length_cons]
          rw [Int.neg_add]
          omega
theorem sum_replicate2 (n : Nat) (v : Int) : (List.replicate n v).sum = (n : Int) * v := by
  induction n with
  | zero => simp
  | succ n ih =>
      rw [List.replicate_succ, List.sum_cons, ih]
      rw [Int.natCast_add n 1, Int.ofNat_one, Int.add_mul]
      simp
      omega
theorem sum_range_const2 (n : Nat) (v : Int) :
    ((List.range n).map (fun _ => v)).sum = (n : Int) * v := by
  change ((List.range n).map (Function.const Nat v)).sum = (n : Int) * v
  rw [List.map_const, List.length_range]
  exact sum_replicate2 n v
end Logic
end WSP
end TritFormal

namespace TritFormal
namespace WSP
namespace Logic

theorem cellL2_f_value (d : Dfa) (j i target q a : Nat)
    (hcell : cellL2W d j i = Ternary.True)
    (hact : (Layer.act (cellL1 d) (cellInput d.accept.length q a)).getD i Ternary.Unknown =
      if i = target then Ternary.True else Ternary.False) :
    (cellL2W d j i).toInt *
      ((Layer.act (cellL1 d) (cellInput d.accept.length q a)).getD i Ternary.Unknown).toInt =
      if i = target then (1 : Int) else -1 := by
  rw [hcell, hact]
  by_cases h : i = target <;> simp [Trit.toInt, h]
theorem mem_of_hasTarget_true (l : List Nat) (t : Nat) (h : hasTarget l t = true) : t ∈ l := by
  induction l with
  | nil => simp [hasTarget] at h
  | cons a as ih =>
      by_cases heq : a = t
      · subst a
        exact List.mem_cons_self
      · have h' : hasTarget as t = true := by
          simpa [hasTarget, heq] using h
        exact List.mem_cons_of_mem a (ih h')
theorem not_mem_of_hasTarget_false (l : List Nat) (t : Nat) (h : hasTarget l t = false) : t ∉ l := by
  intro hm
  have ht : hasTarget l t = true := hasTarget_true_of_mem l t hm
  rw [h] at ht
  exact Bool.noConfusion ht
theorem cellL2_sum (d : Dfa) (j q a : Nat) (hj : j < d.accept.length)
    (hq : q < d.accept.length) (ha : a < 3) :
    ((List.range (3 * d.accept.length + (maxSources d - 1))).map (fun i =>
      (cellL2W d j i).toInt *
      ((Layer.act (cellL1 d) (cellInput d.accept.length q a)).getD i Ternary.Unknown).toInt)).sum =
      if d.step3 q a = j then (1 : Int) else -1 := by
  let k := d.accept.length
  let src := sourcesFor d j
  let L := src.length
  let target : Nat := 3 * q + a
  let consts : List Nat := (List.range (L - 1)).map (fun t => 3 * k + t)
  let S : List Nat := src ++ consts
  let f : Nat → Int := fun i =>
    (cellL2W d j i).toInt *
    ((Layer.act (cellL1 d) (cellInput k q a)).getD i Ternary.Unknown).toInt
  have hLpos : 0 < L := by
    have hne : src ≠ [] := by
      rw [← List.isEmpty_eq_false_iff]
      exact sourcesFor_nonempty d j hj
    have hlen : 0 < src.length := by
      cases h : src with
      | nil => exact absurd h hne
      | cons x xs => simp
    simpa [L] using hlen
  have hLmax : L ≤ maxSources d := sourcesFor_length_le_maxSources2 d j hj
  have hsrcNodup : src.Nodup := sourcesFor_nodup2 d j
  have hconstNodup : consts.Nodup := by
    change List.Pairwise (fun x y => x ≠ y) ((List.range (L - 1)).map (fun t => 3 * k + t))
    exact List.Pairwise.map (fun t => 3 * k + t)
      (by intro x y hxy; omega) (range_nodup (L - 1))
  have hdisj : ∀ x ∈ src, ∀ y ∈ consts, x ≠ y := by
    intro x hx y hy
    have hxlt : x < 3 * k := sourcesFor_lt d j x hx
    simp only [consts, List.mem_map, List.mem_range] at hy
    rcases hy with ⟨t, ht, rfl⟩
    omega
  have hSnd : S.Nodup := by
    rw [List.nodup_append]
    exact ⟨hsrcNodup, hconstNodup, hdisj⟩
  have hSlt : ∀ s ∈ S, s < 3 * k + (maxSources d - 1) := by
    intro s hs
    simp only [S, List.mem_append] at hs
    rcases hs with hsrc | hconst
    · have := sourcesFor_lt d j s hsrc
      omega
    · simp only [consts, List.mem_map, List.mem_range] at hconst
      rcases hconst with ⟨t, ht, rfl⟩
      have htlt : t < maxSources d - 1 :=
        Nat.lt_of_lt_of_le ht (Nat.sub_le_sub_right hLmax 1)
      omega
  have hzero : ∀ i, i < 3 * k + (maxSources d - 1) → i ∉ S → f i = 0 := by
    intro i hi his
    have hnotSrc : i ∉ src := by
      intro hmem
      exact his (by simp [S, hmem])
    have hcond : ¬(3 * k ≤ i ∧ i < 3 * k + (L - 1)) := by
      intro hc
      have hmem : i ∈ consts := by
        simp only [consts, List.mem_map, List.mem_range]
        exact ⟨i - 3 * k, by omega, by omega⟩
      exact his (by simp [S, hmem])
    simp [f, Trit.toInt, Int.zero_mul, cellL2W_unknown_off d j i hj hnotSrc hcond]
  rw [sum_range_support (n := 3 * k + (maxSources d - 1)) (f := f) (S := S) hSnd hSlt hzero]
  rw [List.map_append, List.sum_append]
  have hsrcMap : src.map f = src.map (fun i => if i = target then (1 : Int) else -1) := by
    apply List.map_congr_left
    intro i hmem
    have hilt : i < 3 * k := sourcesFor_lt d j i hmem
    have hact : (Layer.act (cellL1 d) (cellInput k q a)).getD i Ternary.Unknown =
        if i = target then Ternary.True else Ternary.False := by
      have hrows : i < (cellL1 d).rows := by rw [cellL1_rows]; omega
      have h := cellL1_act_getD d q a i hq ha hrows
      simpa [hilt, k, target] using h
    have hact' : ((Layer.act (cellL1 d) (cellInput k q a))[i]?.getD Ternary.Unknown) =
        if i = target then Ternary.True else Ternary.False := by
      rw [← List.getD_eq_getElem?_getD]
      exact hact
    have hprod := cellL2_f_value d j i target q a
      (cellL2W_true_mem d j i hj hmem) (by simpa [k] using hact)
    simpa [f, k] using hprod
  rw [hsrcMap, sum_map_has src hsrcNodup target]
  have hconstMap : consts.map f = (List.range (L - 1)).map (fun _ => (1 : Int)) := by
    change ((List.range (L - 1)).map (fun t => 3 * k + t)).map f = _
    rw [List.map_map]
    apply List.map_congr_left
    intro t ht
    have hge : 3 * k ≤ 3 * k + t := by omega
    have hlt : ¬(3 * k + t < 3 * k) := by omega
    have ht' : t < (sourcesFor d j).length - 1 := by simpa [L] using List.mem_range.mp ht
    have htmax : t < maxSources d - 1 :=
      Nat.lt_of_lt_of_le ht' (Nat.sub_le_sub_right hLmax 1)
    have hact : (Layer.act (cellL1 d) (cellInput k q a)).getD (3 * k + t) Ternary.Unknown = Ternary.True := by
      have hrows : 3 * k + t < (cellL1 d).rows := by rw [cellL1_rows]; omega
      have h := cellL1_act_getD d q a (3 * k + t) hq ha hrows
      simpa [hlt, k] using h
    have hact' : ((Layer.act (cellL1 d) (cellInput k q a))[3 * k + t]?.getD Ternary.Unknown) = Ternary.True := by
      rw [← List.getD_eq_getElem?_getD]
      exact hact
    simp only [f, Function.comp_apply]
    rw [cellL2W_true_const d j (3 * k + t) t hj rfl ht']
    simp [Trit.toInt, hact']
  rw [hconstMap, sum_range_const2 (L - 1) 1]
  simp only [Int.mul_one]
  have hcast : (L : Int) = ((L - 1 : Nat) : Int) + 1 := by
    have h : L - 1 + 1 = L := Nat.sub_add_cancel hLpos
    rw [← h]
    exact Int.natCast_add (L - 1) 1
  simp only [target, src]
  by_cases hhit : hasTarget (sourcesFor d j) (3 * q + a) = true
  · have hmem : 3 * q + a ∈ sourcesFor d j :=
      mem_of_hasTarget_true (sourcesFor d j) (3 * q + a) hhit
    have hstep : d.step3 q a = j := (mem_sourcesFor_cell d j q a hq ha).mp hmem
    rw [ite_eq_left hhit, ite_eq_left hstep, hcast]
    omega
  · have hfalse : hasTarget (sourcesFor d j) (3 * q + a) = false := by
      cases hv : hasTarget (sourcesFor d j) (3 * q + a) with
      | false => rfl
      | true => exact absurd hv hhit
    have hnotmem : 3 * q + a ∉ sourcesFor d j :=
      not_mem_of_hasTarget_false (sourcesFor d j) (3 * q + a) hfalse
    have hstep : d.step3 q a ≠ j := by
      intro h
      exact hnotmem ((mem_sourcesFor_cell d j q a hq ha).mpr h)
    rw [ite_eq_right (Bool.eq_false_iff.mp hfalse), ite_eq_right hstep, hcast]
    omega
end Logic
end WSP
end TritFormal




































namespace TritFormal
namespace WSP
namespace Logic
theorem cellL2_rows (d : Dfa) : (cellL2 d).rows = d.accept.length := by simp [cellL2, mkLayer]
theorem Layer_act_length (l : Layer) (x : List Trit)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) :
    (l.act x).length = l.rows := by
  simp [Layer.act, List.length_zipWith, hw, hb]
theorem cellL2_input_length (d : Dfa) (q a : Nat) :
    (Layer.act (cellL1 d) (cellInput d.accept.length q a)).length = (cellL2 d).cols := by
  rw [Layer_act_length (cellL1 d) (cellInput d.accept.length q a) (cellL1_w_len d) (cellL1_b_len d),
    cellL1_rows, cellL2_cols]
theorem cellL2_act_getD (d : Dfa) (j q a : Nat) (hj : j < d.accept.length)
    (hq : q < d.accept.length) (ha : a < 3) :
    (Layer.act (cellL2 d) (Layer.act (cellL1 d) (cellInput d.accept.length q a))).getD j Ternary.Unknown =
      if d.step3 q a = j then Ternary.True else Ternary.False := by
  rw [Layer.act_getD (cellL2 d) (Layer.act (cellL1 d) (cellInput d.accept.length q a)) j
    (by simpa [cellL2, mkLayer] using hj)
    (by simpa using cellL2_w_len d) (by simpa using cellL2_b_len d)]
  simp only [cellL2]
  rw [preAct_mkLayer (rows := d.accept.length) (cols := 3 * d.accept.length + (maxSources d - 1))
    (wf := cellL2W d) (bf := cellL2B d)
    (x := Layer.act (cellL1 d) (cellInput d.accept.length q a))
    (cellL2_input_length d q a) j (by simpa [mkLayer] using hj)]
  have hnonempty : (sourcesFor d j).isEmpty = false := sourcesFor_nonempty d j hj
  have hb : cellL2B d j = Ternary.Unknown := by simp [cellL2B, hnonempty]
  rw [cellL2_sum d j q a hj hq ha]
  simp [hb, Trit.toInt, signOf]
  by_cases h : d.step3 q a = j <;> simp [h, signOf]


theorem cell_step_any (d : Dfa) (q a : Nat) (hq : q < d.accept.length) (ha : a < 3) :
    Net.forward (compileCell d) (cellInput d.accept.length q a) =
      stateBits d.accept.length (d.step3 q a) := by
  have hlen : (Layer.act (cellL2 d) (Layer.act (cellL1 d) (cellInput d.accept.length q a))).length =
      (stateBits d.accept.length (d.step3 q a)).length := by
    rw [Layer_act_length (cellL2 d) _ (cellL2_w_len d) (cellL2_b_len d), cellL2_rows, stateBits_length]
  apply List.ext_getElem hlen
  intro i hi1 hi2
  have hk : i < d.accept.length := by
    have h := hi1
    rw [Layer_act_length (cellL2 d) _ (cellL2_w_len d) (cellL2_b_len d), cellL2_rows] at h
    exact h
  have h1 : (Layer.act (cellL2 d) (Layer.act (cellL1 d) (cellInput d.accept.length q a)))[i] =
      (Layer.act (cellL2 d) (Layer.act (cellL1 d) (cellInput d.accept.length q a))).getD i Ternary.Unknown := by
    rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi1]
    rfl
  have h2 : (stateBits d.accept.length (d.step3 q a))[i] =
      (stateBits d.accept.length (d.step3 q a)).getD i Ternary.Unknown := by
    rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem (by simpa [stateBits_length] using hk)]
    rfl
  rw [h1, h2, cellL2_act_getD d i q a hk hq ha, stateBits_getD_lt d.accept.length (d.step3 q a) i hk]
  simp [eq_comm]
/-- **任意 DFA + 状态闭合**：若 `start` 在界内、每步 `step3` 仍落在状态数内，则任意
合法符号序列的 `runCellSymbols` 轨迹 = 显式 DFA 状态序列的 one-hot。单步前提由
`cell_step_any` 直接提供，因此这里不再限定 `parity` / `mod3`。 -/
theorem runCellSymbols_any (d : Dfa)
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length) :
    ∀ q, q < d.accept.length → ∀ vals : List (Fin 3),
      runCellSymbols d (stateBits d.accept.length q) vals =
        (stepVals d q vals).map (stateBits d.accept.length) :=
  fun q hq vals =>
    runCellSymbols_eq d
      (fun q hq a => cell_step_any d q a.val hq a.isLt)
      hcl q hq vals

/-- **中间状态干预（L-D）**：在任意步数把 cell 状态重置为状态 `q` 的 one-hot，
前缀轨迹不变，后缀轨迹 = 从 `q` 出发的显式 DFA 状态序列。
这把 `runCellSymbols_append` 与 `runCellSymbols_any` 拼成可干预切点。 -/
theorem runCellSymbols_intervene (d : Dfa)
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length)
    (q : Nat) (hq : q < d.accept.length)
    (vals1 vals2 : List (Fin 3)) :
    runCellSymbols d (stateBits d.accept.length q) (vals1 ++ vals2) =
      runCellSymbols d (stateBits d.accept.length q) vals1 ++
        (stepVals d (lastStep d q vals1) vals2).map (stateBits d.accept.length) := by
  rw [runCellSymbols_append]
  have hlast : runCellLast d (stateBits d.accept.length q) vals1 =
      stateBits d.accept.length (lastStep d q vals1) :=
    runCellLast_stateBits d (fun q hq a => cell_step_any d q a.val hq a.isLt) hcl q hq vals1
  rw [hlast]
  rw [runCellSymbols_any d hcl (lastStep d q vals1)
    (lastStep_bound d hcl q hq vals1) vals2]

/-- **任意 DFA 的实际 `encode3` 串轨迹**：在 `start` 界内、状态闭合的前提下，
`runCellTrace`（内部就是 `encode3 w n`）任意 `w`、任意 `n` 的轨迹 =
`stepVals` 的 DFA 状态 one-hot。初始状态固定为 0（Rust `initial_state(k)`），
不再随 `d.start` 变化；`hstart` 只用来保证状态数非空。 -/
theorem runCellTrace_any (d : Dfa)
    (hstart : d.start < d.accept.length)
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length)
    (w : List Trit) (n : Nat) :
    runCellTrace d w n =
      (stepVals d 0 (symbolsOf w n)).map (stateBits d.accept.length) := by
  rw [runCellTrace_eq_symbols]
  have h0 : 0 < d.accept.length := by omega
  exact runCellSymbols_any d hcl 0 h0 (symbolsOf w n)

/-- `stateBits` 的 `.False` 默认读数：在有效下标 `j < k` 处，第 `q` 个 one-hot 位是
`.True` 当且仅当 `j = q`。这是把 `acceptsState` 的 `getD ... .False` 与 one-hot
状态对齐所需的引理（`stateBits_getD_lt` 用的是 `.Unknown` 默认值，不能直接套）。 -/
theorem stateBits_getD_lt_false (k q j : Nat) (hj : j < k) :
    (stateBits k q).getD j .False = (if j = q then .True else .False) := by
  have h := getD_map_getElem (f := fun j => if j = q then Ternary.True else Ternary.False)
    (l := List.range k) (i := j) (d := Ternary.False) (by simpa [stateBits] using hj)
  simpa [stateBits, List.getElem_range] using h

/-- **任意 DFA 的接受读数**：`acceptsState` 对任意状态 `q < accept.length` 的
one-hot 编码 `stateBits`，恰好等于 `accept[q]` 的布尔值。证明分支只在 `accept[q]?`
为 `none` / `some false` / `some true` 三种形状上展开，不依赖 `parity` / `mod3`。 -/
theorem acceptsState_stateBits (d : Dfa) (q : Nat) (hq : q < d.accept.length) :
    acceptsState d (stateBits d.accept.length q) = d.accept.getD q false := by
  rw [acceptsState]
  by_cases hacc : d.accept.getD q false = true
  · rw [hacc, List.any_eq_true]
    refine ⟨q, List.mem_range.mpr hq, ?_⟩
    have hsome : d.accept[q]? = some true := by
      rw [List.getElem?_eq_getElem hq]
      rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hq] at hacc
      exact congrArg some hacc
    have hstate : (stateBits d.accept.length q).getD q .False = .True := by
      simpa using stateBits_getD_lt_false d.accept.length q q hq
    have hstate' : (stateBits d.accept.length q)[q]?.getD Ternary.False = Ternary.True := by
      rw [← List.getD_eq_getElem?_getD]
      exact hstate
    simp [hsome, hstate']
  · have hfalse : d.accept.getD q false = false := by
      cases h : d.accept.getD q false with
      | false => rfl
      | true => exact absurd h hacc
    rw [hfalse, List.any_eq_false]
    intro j hj
    have hjk : j < d.accept.length := List.mem_range.mp hj
    by_cases hjq : j = q
    · subst j
      have hnot : d.accept[q]? ≠ some true := by
        intro h
        rw [List.getD_eq_getElem?_getD, h] at hacc
        simp at hacc
      have hstate : (stateBits d.accept.length q).getD q .False = .True := by
        simpa using stateBits_getD_lt_false d.accept.length q q hq
      have hstate' : (stateBits d.accept.length q)[q]?.getD Ternary.False = Ternary.True := by
        rw [← List.getD_eq_getElem?_getD]
        exact hstate
      cases h : d.accept[q]? with
      | none => simp [hstate']
      | some b =>
          cases b with
          | false => simp [hstate']
          | true => exfalso; exact absurd h hnot
    · have hstate : (stateBits d.accept.length q).getD j .False = .False := by
        simpa [hjq] using stateBits_getD_lt_false d.accept.length q j hjk
      have hstate' : (stateBits d.accept.length q)[j]?.getD Ternary.False = Ternary.False := by
        rw [← List.getD_eq_getElem?_getD]
        exact hstate
      simp [hstate']

/-- **任意 DFA 的实际接受桥（至少 1 步）**：在 `start` 界内、`d.start = 0`、状态闭合、
且 `step` 与 `step3` 经 `symbolValue` 一致的前提下，`compileCell` 串行 cell 对任意
`w`、任意 `n` 的 `runCellAccept d w (n+1)` 等于显式 DFA 在 `w.take (n+1)` 上的
`run`。这把 `runCellTrace_any` 的轨迹桥接到 `d.run`；仍带闭合与 `hstep` 前提，
不是无条件 L-C。 -/
theorem runCellAccept_any (d : Dfa)
    (hstart : d.start < d.accept.length)
    (hstart0 : d.start = 0)
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length)
    (hstep : ∀ q, q < d.accept.length → ∀ t,
      d.step q t = d.step3 q (symbolValue t))
    (w : List Trit) (n : Nat) :
    runCellAccept d w (n + 1) = d.run (w.take (n + 1)) := by
  rw [runCellAccept]
  rw [ite_eq_right (by omega : n + 1 ≠ 0)]
  have hlen : n + 1 - 1 = n := by omega
  rw [hlen]
  rw [runCellTrace_eq_symbols]
  rw [symbolsOf_succ]
  have hslen : (symbolsOf w n).length = n := by simp [symbolsOf]
  have h0 : 0 < d.accept.length := by omega
  have htrace := runCellSymbols_getD_last_snoc d (stateBits d.accept.length 0)
    (symbolsOf w n) (symbolOf w n)
  have htrace' : (runCellSymbols d (stateBits d.accept.length 0)
      (symbolsOf w n ++ [symbolOf w n])).getD n [] =
      Net.forward (compileCell d)
        (runCellLast d (stateBits d.accept.length 0) (symbolsOf w n) ++ symBits (symbolOf w n).val) := by
    simpa [hslen] using htrace
  rw [htrace']
  have hk : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      Net.forward (compileCell d) (cellInput d.accept.length q a.val) =
        stateBits d.accept.length (d.step3 q a.val) :=
    fun q hq a => cell_step_any d q a.val hq a.isLt
  have hlast : lastStep d 0 (symbolsOf w n) < d.accept.length :=
    lastStep_bound d hcl 0 h0 (symbolsOf w n)
  have hstate : runCellLast d (stateBits d.accept.length 0) (symbolsOf w n) =
      stateBits d.accept.length (lastStep d 0 (symbolsOf w n)) :=
    runCellLast_stateBits d hk hcl 0 h0 (symbolsOf w n)
  rw [hstate]
  change acceptsState d
      (Net.forward (compileCell d)
        (cellInput d.accept.length (lastStep d 0 (symbolsOf w n)) (symbolOf w n).val)) =
    d.run (w.take (n + 1))
  rw [cell_step_any d (lastStep d 0 (symbolsOf w n)) (symbolOf w n).val hlast (symbolOf w n).isLt]
  rw [← lastStep_append]
  rw [← symbolsOf_succ]
  have hstateOf := lastStep_symbolsOf_stateOf_of_step d hstart hcl hstep w (n + 1)
  rw [hstart0] at hstateOf
  rw [hstateOf]
  have hbound : lastStep d 0 (symbolsOf w (n + 1)) < d.accept.length :=
    lastStep_bound d hcl 0 h0 (symbolsOf w (n + 1))
  have hq : d.stateOf (w.take (n + 1)) < d.accept.length := by
    simpa [hstateOf] using hbound
  rw [acceptsState_stateBits d (d.stateOf (w.take (n + 1))) hq]
  rfl

/-- **`False` 分支自环的任意 DFA 接受桥**：把 `hstep` 换成结构条件
`delta[q][0] = q`（所有 `q < accept.length`）。需要 `d.start = 0`，因为显式
`Dfa.run` 从 `d.start` 起步；cell 轨迹本身固定从 0 起步。`parity` / `mod3` 都满足。 -/
 theorem runCellAccept_any_selfFalse (d : Dfa)
    (hstart : d.start < d.accept.length)
    (hstart0 : d.start = 0)
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length)
    (hfalse : ∀ q, q < d.accept.length → (d.delta.getD q (q, q)).1 = q)
    (w : List Trit) (n : Nat) :
    runCellAccept d w (n + 1) = d.run (w.take (n + 1)) :=
  runCellAccept_any d hstart hstart0 hcl
    (fun q hq t => step_eq_step3_of_selfFalse d hfalse q hq t) w n

/-- **任意 DFA 的二值输入接受桥**：若 `w` 只含 `True`/`False`，则不需要 `hstep`
（`lastStep_symbolsOf_stateOf` 已直接给出二值串的最后状态 = `d.stateOf`）。因此
在 `d.start = 0`、`start` 界内且每步 `step3` 状态闭合时，
`runCellAccept d w (n+1)` 等于 `d.run (w.take (n+1))`。`w` 含 `Unknown` 时仍需
`hstep` 或 `_selfFalse` 版。 -/
theorem runCellAccept_any_binary (d : Dfa)
    (hstart : d.start < d.accept.length)
    (hstart0 : d.start = 0)
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length)
    (w : List Trit) (hw : ∀ t ∈ w, t = .False ∨ t = .True) (n : Nat) :
    runCellAccept d w (n + 1) = d.run (w.take (n + 1)) := by
  rw [runCellAccept]
  rw [ite_eq_right (by omega : n + 1 ≠ 0)]
  have hlen : n + 1 - 1 = n := by omega
  rw [hlen]
  rw [runCellTrace_eq_symbols]
  rw [symbolsOf_succ]
  have hslen : (symbolsOf w n).length = n := by simp [symbolsOf]
  have h0 : 0 < d.accept.length := by omega
  have htrace := runCellSymbols_getD_last_snoc d (stateBits d.accept.length 0)
    (symbolsOf w n) (symbolOf w n)
  have htrace' : (runCellSymbols d (stateBits d.accept.length 0)
      (symbolsOf w n ++ [symbolOf w n])).getD n [] =
      Net.forward (compileCell d)
        (runCellLast d (stateBits d.accept.length 0) (symbolsOf w n) ++ symBits (symbolOf w n).val) := by
    simpa [hslen] using htrace
  rw [htrace']
  have hk : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      Net.forward (compileCell d) (cellInput d.accept.length q a.val) =
        stateBits d.accept.length (d.step3 q a.val) :=
    fun q hq a => cell_step_any d q a.val hq a.isLt
  have hlast : lastStep d 0 (symbolsOf w n) < d.accept.length :=
    lastStep_bound d hcl 0 h0 (symbolsOf w n)
  have hstate : runCellLast d (stateBits d.accept.length 0) (symbolsOf w n) =
      stateBits d.accept.length (lastStep d 0 (symbolsOf w n)) :=
    runCellLast_stateBits d hk hcl 0 h0 (symbolsOf w n)
  rw [hstate]
  change acceptsState d
      (Net.forward (compileCell d)
        (cellInput d.accept.length (lastStep d 0 (symbolsOf w n)) (symbolOf w n).val)) =
    d.run (w.take (n + 1))
  rw [cell_step_any d (lastStep d 0 (symbolsOf w n)) (symbolOf w n).val hlast (symbolOf w n).isLt]
  rw [← lastStep_append]
  rw [← symbolsOf_succ]
  have hstateOf := lastStep_symbolsOf_stateOf d w hw (n + 1)
  rw [hstart0] at hstateOf
  rw [hstateOf]
  have hbound : lastStep d 0 (symbolsOf w (n + 1)) < d.accept.length :=
    lastStep_bound d hcl 0 h0 (symbolsOf w (n + 1))
  have hq : d.stateOf (w.take (n + 1)) < d.accept.length := by
    simpa [hstateOf] using hbound
  rw [acceptsState_stateBits d (d.stateOf (w.take (n + 1))) hq]
  rfl

/-- **良构 DFA + 二值输入的 L-C 桥**：`Dfa.WF` 直接给出 `start` 界内与 `step3`
状态闭合，因此不再需要手填 `hstart` / `hcl`；但仍需 `d.start = 0`（显式 `Dfa.run`
从 `d.start` 起步）。这是任意良构 DFA 的二值输入接受等式：
`runCellAccept d w (n+1) = d.run (w.take (n+1))`。 -/
theorem runCellAccept_any_binary_wf (d : Dfa) (hwf : d.WF)
    (hstart0 : d.start = 0)
    (w : List Trit) (hw : ∀ t ∈ w, t = .False ∨ t = .True) (n : Nat) :
    runCellAccept d w (n + 1) = d.run (w.take (n + 1)) :=
  runCellAccept_any_binary d hwf.1 hstart0
    (fun q hq a => d.step3_lt_of_wf hwf q hq a) w hw n

/-- **良构 DFA + `False` 自环 + 任意三值输入**：`Dfa.WF` 消掉 `hstart` / `hcl`，
`hfalse` 保留为结构条件；`d.start = 0` 保留为显式 `Dfa.run` 的起点条件。 -/
theorem runCellAccept_any_selfFalse_wf (d : Dfa) (hwf : d.WF)
    (hstart0 : d.start = 0)
    (hfalse : ∀ q, q < d.accept.length → (d.delta.getD q (q, q)).1 = q)
    (w : List Trit) (n : Nat) :
    runCellAccept d w (n + 1) = d.run (w.take (n + 1)) :=
  runCellAccept_any_selfFalse d hwf.1 hstart0
    (fun q hq a => d.step3_lt_of_wf hwf q hq a) hfalse w n

/-- **良构 DFA + `hstep` + 任意三值输入**：`Dfa.WF` 消掉 `hstart` / `hcl`，保留
`d.start = 0` 与 `step`/`step3` 的 `symbolValue` 一致性前提。 -/
theorem runCellAccept_any_wf (d : Dfa) (hwf : d.WF)
    (hstart0 : d.start = 0)
    (hstep : ∀ q, q < d.accept.length → ∀ t,
      d.step q t = d.step3 q (symbolValue t))
    (w : List Trit) (n : Nat) :
    runCellAccept d w (n + 1) = d.run (w.take (n + 1)) :=
  runCellAccept_any d hwf.1 hstart0
    (fun q hq a => d.step3_lt_of_wf hwf q hq a) hstep w n

/-! ## 10.5 起点归一化：任意 `start` 的 DFA 都能接到一个显式 DFA

Rust `recurrent::run` 忽略 `Dfa.start`，固定从 `initial_state(k)` 的状态 0 起步。
因此 cell 侧接受对任意 `d` 都只对应**起点归一化**后的显式 DFA
`{ d with start := 0 }`。下面把三条良构版接受桥都改成这个归一化表述，
不再要求原 `d` 的 `start` 是 0。 -/

/-- 把 `Dfa.start` 改成 0 不破坏 `Dfa.WF`。 -/
theorem Dfa.wf_setStart0 (d : Dfa) (hwf : d.WF) :
    ({ d with start := 0 } : Dfa).WF := by
  constructor
  · have hlen : 0 < d.accept.length := by
      have hs := hwf.1
      omega
    simpa using hlen
  · exact hwf.2

/-- **二值输入的起点归一化桥**：任意良构 `d` 的 cell 接受 =
起点 0 的 `{ d with start := 0 }` 在 `w.take (n+1)` 上的显式 `run`。 -/
theorem runCellAccept_any_binary_wf_normalized (d : Dfa) (hwf : d.WF)
    (w : List Trit) (hw : ∀ t ∈ w, t = .False ∨ t = .True) (n : Nat) :
    runCellAccept d w (n + 1) = ({ d with start := 0 } : Dfa).run (w.take (n + 1)) := by
  have hwf0 := Dfa.wf_setStart0 d hwf
  have h := runCellAccept_start_irrel d 0 w (n + 1)
  rw [← h]
  exact runCellAccept_any_binary_wf ({ d with start := 0 } : Dfa) hwf0 rfl w hw n

/-- **一般三值输入的起点归一化桥**：保留显式 `hstep`。 -/
theorem runCellAccept_any_wf_normalized (d : Dfa) (hwf : d.WF)
    (hstep : ∀ q, q < d.accept.length → ∀ t,
      d.step q t = d.step3 q (symbolValue t))
    (w : List Trit) (n : Nat) :
    runCellAccept d w (n + 1) = ({ d with start := 0 } : Dfa).run (w.take (n + 1)) := by
  have hwf0 := Dfa.wf_setStart0 d hwf
  have h := runCellAccept_start_irrel d 0 w (n + 1)
  rw [← h]
  exact runCellAccept_any_wf ({ d with start := 0 } : Dfa) hwf0 rfl hstep w n

/-- **`False` 自环的起点归一化桥**：保留 `delta[q][0] = q` 结构条件。 -/
theorem runCellAccept_any_selfFalse_wf_normalized (d : Dfa) (hwf : d.WF)
    (hfalse : ∀ q, q < d.accept.length → (d.delta.getD q (q, q)).1 = q)
    (w : List Trit) (n : Nat) :
    runCellAccept d w (n + 1) = ({ d with start := 0 } : Dfa).run (w.take (n + 1)) := by
  have hwf0 := Dfa.wf_setStart0 d hwf
  have h := runCellAccept_start_irrel d 0 w (n + 1)
  rw [← h]
  exact runCellAccept_any_selfFalse_wf ({ d with start := 0 } : Dfa) hwf0 rfl hfalse w n

/-! ## 11. 0 步：对齐 Rust `initial_state`

Rust `recurrent::run` 在 `max_len = 0` 时不进入循环，它的 `state` 仍是
`compile::initial_state(k)`（固定状态 `0` 的 one-hot），接受判决直接读这个初始状态。
因此 Lean 的 `runCellAccept` 在 `max_len = 0` 也必须读 `stateBits k 0`，而不是
空轨迹上的 `getD`。`runCellTrace` 的所有步数路径都已固定从状态 0 起步；这里单独
把 0 步的读法钉住。 -/

/-- `runCellAccept d w 0` 读初始状态 `stateBits d.accept.length 0` 的接受判决。 -/
theorem runCellAccept_zero (d : Dfa) (w : List Trit) :
    runCellAccept d w 0 = acceptsState d (stateBits d.accept.length 0) := by
  simp [runCellAccept]

/-- **0 步接受桥**：当 `d.start = 0` 时，`runCellAccept d w 0` 等于
`d.run (w.take 0)`；这正是 Rust `initial_state(k)` 固定状态 0 的对应。
（`runCellAccept` 本身不读 `d.start`；`d.start ≠ 0` 时 cell 读数仍与 Rust 一致，
只是不等同于显式 `Dfa.run`。） -/
theorem runCellAccept_zero_eq_run (d : Dfa) (hwf : d.WF)
    (hstart : d.start = 0) (w : List Trit) :
    runCellAccept d w 0 = d.run (w.take 0) := by
  rw [runCellAccept_zero]
  have hk : 0 < d.accept.length := by simpa [hstart] using hwf.1
  rw [acceptsState_stateBits d 0 hk]
  simp [Dfa.run, Dfa.stateOf, hstart]

/-- **0 步起点归一化桥**：任意状态数非空的 `d`，`runCellAccept d w 0` 等于
`{ d with start := 0 }.run (w.take 0)`；不需要原 `d.start = 0`。 -/
theorem runCellAccept_zero_normalized (d : Dfa) (h : 0 < d.accept.length)
    (w : List Trit) :
    runCellAccept d w 0 = ({ d with start := 0 } : Dfa).run (w.take 0) := by
  rw [runCellAccept_zero]
  rw [acceptsState_stateBits d 0 h]
  simp [Dfa.run, Dfa.stateOf]

/-- 起始状态接受的最小 DFA，用作 0 步桥的具体实例。 -/
def acceptingStartDfa : Dfa :=
  { start := 0, accept := [true], delta := [] }

/-- 具体 0 步锚点：`acceptingStartDfa` 与 `runCellAccept ... 0` 都接受空串。 -/
theorem acceptingStartDfa_zero :
    runCellAccept acceptingStartDfa [] 0 = acceptingStartDfa.run [] := by
  decide

/-- **L-C（cell 侧显式程序）**：对任意良构 DFA、任意 `max_len`（含 `0`）和任意
二值输入，存在同一个良构显式 DFA 程序 `P = { d with start := 0 }`，使 cell 接受
读数与 `P.run (w.take m)` 逐串相等。这把 `runCellAccept_any*` 与 0 步归一化拼成
论文判据所需的“存在显式程序”形式；覆盖全部 `m`，不再区分 `0` 与 `n+1`。 -/
theorem cell_LC_program_exists (d : Dfa) (hwf : d.WF) :
    ∃ P : Dfa, P.WF ∧ ∀ (m : Nat) (w : List Trit),
      (∀ t ∈ w, t = .False ∨ t = .True) →
      runCellAccept d w m = P.run (w.take m) := by
  refine ⟨{ d with start := 0 }, Dfa.wf_setStart0 d hwf, ?_⟩
  intro m w hw
  cases m with
  | zero =>
      have hk : 0 < d.accept.length := by
        have hs := hwf.1
        omega
      exact runCellAccept_zero_normalized d hk w
  | succ n =>
      exact runCellAccept_any_binary_wf_normalized d hwf w hw n

/-- **L-C（`False` 自环 DFA 的三值版）**：在 `delta[q][0] = q` 的结构条件下，上面的
存在命题对**任意三值输入**（含 `Unknown`）也成立，不再限制为二值 `w`。 -/
theorem cell_LC_program_exists_selfFalse (d : Dfa) (hwf : d.WF)
    (hfalse : ∀ q, q < d.accept.length → (d.delta.getD q (q, q)).1 = q) :
    ∃ P : Dfa, P.WF ∧ ∀ (m : Nat) (w : List Trit),
      runCellAccept d w m = P.run (w.take m) := by
  refine ⟨{ d with start := 0 }, Dfa.wf_setStart0 d hwf, ?_⟩
  intro m w
  cases m with
  | zero =>
      have hk : 0 < d.accept.length := by
        have hs := hwf.1
        omega
      exact runCellAccept_zero_normalized d hk w
  | succ n =>
      exact runCellAccept_any_selfFalse_wf_normalized d hwf hfalse w n

/-- **L-C（显式 `hstep` 的三值版）**：若 `d.step` 与 `d.step3 ∘ symbolValue` 在界内
逐点相等，则上面的存在命题对任意三值输入也成立。`selfFalse` 版是这条结构条件的一个
可判定充分条件，而这里保留最一般的 `hstep` 口径。 -/
theorem cell_LC_program_exists_hstep (d : Dfa) (hwf : d.WF)
    (hstep : ∀ q, q < d.accept.length → ∀ t,
      d.step q t = d.step3 q (symbolValue t)) :
    ∃ P : Dfa, P.WF ∧ ∀ (m : Nat) (w : List Trit),
      runCellAccept d w m = P.run (w.take m) := by
  refine ⟨{ d with start := 0 }, Dfa.wf_setStart0 d hwf, ?_⟩
  intro m w
  cases m with
  | zero =>
      have hk : 0 < d.accept.length := by
        have hs := hwf.1
        omega
      exact runCellAccept_zero_normalized d hk w
  | succ n =>
      exact runCellAccept_any_wf_normalized d hwf hstep w n

end Logic
end WSP
end TritFormal


-- @proof-triple positive: any_beq_true_of_mem
-- @proof-triple negative: hasTarget_ne
-- @proof-triple hardened: runCellAccept_any_wf
