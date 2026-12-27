/-
# 任意 DFA 的 `compile_cell` 单步、轨迹与接受桥

`WSPLogicCellAny` 的续篇：单步正确性 `cell_step_any`、任意合法符号序列 / `encode3`
串轨迹桥、三值接受桥、起点归一化与 0 步 `initial_state` 对齐；基础层留在原模块。
-/

import TritFormal.WSPLogicCellAny

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unnecessarySimpa false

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

private theorem stateBits_one_zero_ne_one : stateBits 1 0 ≠ stateBits 1 1 := by decide

end Logic
end WSP
end TritFormal


-- @proof-triple positive: cell_step_any
-- @proof-triple negative: stateBits_one_zero_ne_one
-- @proof-triple hardened: runCellAccept_any_wf
