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

-- @proof-triple positive: cellL1_sum
-- @proof-triple negative: cellL2W_unknown_off
-- @proof-triple hardened: cellL2_sum
