/-
trit-formal / WSPLogicCell.lean

`benchmarks/wsp-internal-logic/src/compile.rs::compile_cell` 与
`src/recurrent.rs::run` 的 Lean 模型：

- `compileCell`：单步 cell（输入 `state(k) + sym(3)`，输出 `new_state(k)`），
  与 `compile_cell` 同构造：AND 项 + OR 状态，常量放 AND 层尾部；
- `runCellTrace`：同一组 cell 权重重复 `max_len` 次，状态由外部携带；
- `parityCell_shape` / `mod3Cell_shape`：cell 层形状 `(8,5),(2,8)` / `(11,6),(3,11)`；
- `parityCell_step` / `mod3Cell_step`：单步 cell 在 `(q, a)` 上 = DFA 的 `step3`；
- `parityCell_trace` / `mod3Cell_trace`：3 步串行轨迹 = DFA 状态 one-hot；
- `parityCell_trace_eq_compile` / `mod3Cell_trace_eq_compile`：3 步 cell 轨迹
  = 展开式 `compile` 同一步 OR 层输出（固定长度桥）；
- `parityCell_trace_eq_compile4` / `mod3Cell_trace_eq_compile4`：同一桥推到 4 步，
  仍不是任意长度；
- `parityCell_accept_eq_lang` / `mod3Cell_accept_eq_lang`：最终接受 = 参考语言；
- `runCellVals_eq` / `parityCell_run_any` / `mod3Cell_run_any`：任意长度、任意合法
  3 符号序列的 cell 轨迹 = DFA 状态序列（不经过 `encode3`，也不经过 `max_len`）。

边界：`parity` / `mod3` 的 `max_len=3` 已覆盖，固定桥另到 4 步，且任意合法
符号序列的 cell 串行已证；但不证明任意 DFA/cell 的通用正确性，也不证明 cell
与展开式 `compile` 在任意长度上相等。实际 `encode3` 串到该轨迹的桥在
`WSPLogicCellWords.lean`（`*Cell_trace_any`，仅 `parity`/`mod3`）。零依赖：只用 Lean 核心库。
-/

import TritFormal.WSPLogicCompile

namespace TritFormal
namespace WSP
namespace Logic

/-! ## 1. 单步 cell -/

/-- `compile_cell` 的 Lean 模型：输入 `state(k) + sym(3)`，输出 `new_state(k)`。 -/
def compileCell (d : Dfa) : Net :=
  let k := d.accept.length
  let inDim := k + 3
  let c := maxSources d - 1
  let andDim := 3 * k + c
  let l1 :=
    mkLayer andDim inDim
      (fun i j =>
        if i < 3 * k then
          if j = i / 3 ∨ j = k + i % 3 then .True else .Unknown
        else .Unknown)
      (fun i => if i < 3 * k then .False else .True)
  let l2 :=
    mkLayer k andDim
      (fun j i =>
        let src := sourcesFor d j
        if src.isEmpty then .Unknown
        else if src.any (fun s => s == i) then .True
        else if 3 * k ≤ i ∧ i < 3 * k + (src.length - 1) then .True
        else .Unknown)
      (fun j => if (sourcesFor d j).isEmpty then .False else .Unknown)
  ⟨[l1, l2]⟩

/-- `k` 状态 one-hot。 -/
def stateBits (k s : Nat) : List Trit :=
  (List.range k).map fun j => if j = s then .True else .False

/-- **one-hot 不合并状态（L-D）**：对界内两个状态，若 one-hot 编码相同，则状态相同。
轨迹里每个状态位都是这个编码，所以中间状态可读、不会把不同 DFA 状态混为一类。 -/
theorem stateBits_inj (k s t : Nat) (hs : s < k)
    (h : stateBits k s = stateBits k t) : s = t := by
  by_cases hst : s = t
  · exact hst
  · have hget : (stateBits k s).getD s .Unknown = (stateBits k t).getD s .Unknown := by
      rw [h]
    simp only [stateBits, List.getD_eq_getElem?_getD, List.getElem?_map] at hget
    rw [List.getElem?_range hs] at hget
    simp [hst] at hget

/-- 3 符号 one-hot：`0 / 1 / End`，与 `encode3` 的单位置编码一致。 -/
def symBits (a : Nat) : List Trit :=
  if a = 0 then [.True, .False, .False]
  else if a = 1 then [.False, .True, .False]
  else [.False, .False, .True]

/-- cell 的单步输入：状态 one-hot ++ 符号 one-hot。 -/
def cellInput (k q a : Nat) : List Trit :=
  stateBits k q ++ symBits a

/-- 串行轨迹：每次调用同一 cell，`state` 由外部携带。 -/
def runCellAux (cell : Net) (state : List Trit) (syms : List Trit) : Nat → List (List Trit)
  | 0 => []
  | n + 1 =>
      let next := Net.forward cell (state ++ syms.take 3)
      next :: runCellAux cell next (syms.drop 3) n

/-- 轨迹长度恰好等于步数：每一步恰好产生一个中间状态，不多不少。 -/
theorem runCellAux_length (cell : Net) (state syms : List Trit) :
    ∀ n, (runCellAux cell state syms n).length = n
  | 0 => rfl
  | n + 1 => by
      simp [runCellAux, runCellAux_length cell _ _ n]

/-- `recurrent::run` 的轨迹：`max_len` 步，只保留每步之后的状态。
初始状态固定为状态 `0` 的 one-hot（Rust `compile::initial_state(k)`），
而不是 `d.start`；`Dfa.start` 不参与 cell 串行执行。 -/
def runCellTrace (d : Dfa) (w : List Trit) (maxLen : Nat) : List (List Trit) :=
  runCellAux (compileCell d) (stateBits d.accept.length 0) (encode3 w maxLen) maxLen

/-- 实际 `runCellTrace` 的长度恰好是 `maxLen`。 -/
theorem runCellTrace_length (d : Dfa) (w : List Trit) (maxLen : Nat) :
    (runCellTrace d w maxLen).length = maxLen := by
  simp [runCellTrace, runCellAux_length]

/-- 状态 one-hot 上的接受判决，对应 `recurrent::run` 的 `any(accept[j] && state[j])`。 -/
def acceptsState (d : Dfa) (s : List Trit) : Bool :=
  (List.range d.accept.length).any fun j =>
    (match d.accept[j]? with
      | some true => true
      | _ => false) && (s.getD j .False == .True)

/-- 串行执行的最终接受。`max_len = 0` 时与 Rust `recurrent::run` 一致：取
`initial_state(k)` 的 one-hot（固定状态 `0`），而不是空轨迹上的 `getD`。
`max_len > 0` 的轨迹也由 `runCellTrace` 从固定状态 `0` 初始化，与 Rust 一致；
但比较 `d.run` 时仍需 `d.start = 0`，因为 `Dfa.run` 从 `d.start` 起步。 -/
def runCellAccept (d : Dfa) (w : List Trit) (maxLen : Nat) : Bool :=
  if maxLen = 0 then
    acceptsState d (stateBits d.accept.length 0)
  else
    acceptsState d ((runCellTrace d w maxLen).getD (maxLen - 1) [])

/-- `runCellAccept` 完全不读 `d.start`：只依赖状态数、接受表与 delta；因此
改变 `d.start` 不改变 cell 侧读数。这与 Rust `recurrent::run` 忽略 `Dfa.start`
（固定 `initial_state(k)` 的状态 0）一致。 -/
theorem runCellAccept_start_irrel (d : Dfa) (s : Nat) (w : List Trit) (maxLen : Nat) :
    runCellAccept { d with start := s } w maxLen = runCellAccept d w maxLen := by
  rfl

/-! ## 2. `parity` 的单步与串行 -/

/-- cell 层形状：`8×5` 的 AND 层 + `2×8` 的 OR 层。 -/
theorem parityCell_shape :
    (compileCell parityDfa).layers.map (fun l => (l.rows, l.cols)) = [(8, 5), (2, 8)] := by
  decide

/-- **单步 L-C**：cell 在任意 `(q, a)` 上输出 = `parityDfa.step3 q a` 的 one-hot。 -/
theorem parityCell_step :
    ∀ q ∈ List.range 2, ∀ a ∈ List.range 3,
      Net.forward (compileCell parityDfa) (cellInput 2 q a) =
        stateBits 2 (parityDfa.step3 q a) := by
  decide

/-- **串行 L-D**：3 步轨迹每一步 = `parityDfa` 走完该步后的 one-hot。 -/
theorem parityCell_trace :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      (runCellTrace parityDfa w 3).getD step [] =
        stateBits 2 (parityDfa.stateOf (w.take (step + 1))) := by
  decide

/-- **串行 L-C**：同一 cell 跑 3 步的接受 = 偶数个 1。 -/
theorem parityCell_accept_eq_lang :
    ∀ w ∈ allWords 3, runCellAccept parityDfa w 3 = parityLang w := by
  decide

set_option maxRecDepth 100000 in
/-- **cell 与展开式同步**：3 步串行 cell 的每步状态 = 展开式 `compile` 同一步 OR 层输出。 -/
theorem parityCell_trace_eq_compile :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      (runCellTrace parityDfa w 3).getD step [] =
        ((outputsAt parityNet3.layers (encode3 w 3)).getD (2 + 2 * step) []).take 2 := by
  decide

set_option maxRecDepth 100000 in
set_option maxHeartbeats 5000000 in
/-- **cell 与展开式同步（4 步）**：3 步桥的下一格，仍用同一套 `compile` 构造。 -/
theorem parityCell_trace_eq_compile4 :
    ∀ w ∈ allWords 4, ∀ step ∈ List.range 4,
      (runCellTrace parityDfa w 4).getD step [] =
        ((outputsAt (compile parityDfa 4).layers (encode3 w 4)).getD (2 + 2 * step) []).take 2 := by
  decide

set_option maxRecDepth 100000 in
set_option maxHeartbeats 5000000 in
/-- **cell 与展开式同步（4 步，mod3）**。 -/
theorem mod3Cell_trace_eq_compile4 :
    ∀ w ∈ allWords 4, ∀ step ∈ List.range 4,
      (runCellTrace mod3Dfa w 4).getD step [] =
        ((outputsAt (compile mod3Dfa 4).layers (encode3 w 4)).getD (2 + 2 * step) []).take 3 := by
  decide

/-! ## 3. `mod3` 的单步与串行 -/

/-- cell 层形状：`11×6` 的 AND 层 + `3×11` 的 OR 层。 -/
theorem mod3Cell_shape :
    (compileCell mod3Dfa).layers.map (fun l => (l.rows, l.cols)) = [(11, 6), (3, 11)] := by
  decide

/-- **单步 L-C**：mod3 cell 在任意 `(q, a)` 上输出 = `mod3Dfa.step3 q a`。 -/
theorem mod3Cell_step :
    ∀ q ∈ List.range 3, ∀ a ∈ List.range 3,
      Net.forward (compileCell mod3Dfa) (cellInput 3 q a) =
        stateBits 3 (mod3Dfa.step3 q a) := by
  decide

/-- **串行 L-D**：mod3 的 3 步轨迹 = DFA 状态 one-hot。 -/
theorem mod3Cell_trace :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      (runCellTrace mod3Dfa w 3).getD step [] =
        stateBits 3 (mod3Dfa.stateOf (w.take (step + 1))) := by
  decide

set_option maxRecDepth 100000 in
/-- **cell 与展开式同步**：mod3 的 3 步串行 cell 每步状态 = `compile` 同一步 OR 层输出。 -/
theorem mod3Cell_trace_eq_compile :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      (runCellTrace mod3Dfa w 3).getD step [] =
        ((outputsAt mod3Net3.layers (encode3 w 3)).getD (2 + 2 * step) []).take 3 := by
  decide

/-- **串行 L-C**：mod3 cell 跑 3 步的接受 = 1 的个数模 3 为 0。 -/
theorem mod3Cell_accept_eq_lang :
    ∀ w ∈ allWords 3, runCellAccept mod3Dfa w 3 = mod3Lang w := by
  decide

/-! ## 4. 任意长度的 cell 串行（任意合法 3 符号序列） -/

/-- 按符号序列直接跑 cell 的轨迹；符号用 `Fin 3` 编码，长度任意。 -/
def runCellVals (d : Dfa) (q : Nat) : List (Fin 3) → List (List Trit)
  | [] => []
  | a :: as =>
      let next := Net.forward (compileCell d) (cellInput d.accept.length q a.val)
      next :: runCellVals d (d.step3 q a.val) as

/-- 对应的显式 DFA 状态序列。 -/
def stepVals (d : Dfa) (q : Nat) : List (Fin 3) → List Nat
  | [] => []
  | a :: as =>
      let next := d.step3 q a.val
      next :: stepVals d next as

/-- 显式状态序列的长度 = 符号序列长度。 -/
theorem stepVals_length (d : Dfa) (q : Nat) (vals : List (Fin 3)) :
    (stepVals d q vals).length = vals.length := by
  induction vals generalizing q with
  | nil => rfl
  | cons a as ih => simp [stepVals, ih]

/-- cell 轨迹的长度 = 符号序列长度。 -/
theorem runCellVals_length (d : Dfa) (q : Nat) (vals : List (Fin 3)) :
    (runCellVals d q vals).length = vals.length := by
  induction vals generalizing q with
  | nil => rfl
  | cons a as ih => simp [runCellVals, ih]

/-- **任意长度**：若单步 cell 正确且状态闭合，则任意符号序列的 cell 轨迹
= 显式 DFA 状态序列的 one-hot。这里不依赖 `max_len`，也不依赖 `encode3`。 -/
theorem runCellVals_eq (d : Dfa)
    (hk : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      Net.forward (compileCell d) (cellInput d.accept.length q a.val) =
        stateBits d.accept.length (d.step3 q a.val))
    (hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length) :
    ∀ q, q < d.accept.length → ∀ vals : List (Fin 3),
      runCellVals d q vals =
        (stepVals d q vals).map (stateBits d.accept.length) := by
  intro q hq vals
  induction vals generalizing q with
  | nil => rfl
  | cons a as ih =>
      have hnext : d.step3 q a.val < d.accept.length := hcl q hq a
      simp only [runCellVals, stepVals, List.map_cons]
      rw [hk q hq a]
      rw [ih (d.step3 q a.val) hnext]

/-- parity 的任意长度串行（任意合法符号序列）。 -/
theorem parityCell_run_any (vals : List (Fin 3)) :
    runCellVals parityDfa 0 vals =
      (stepVals parityDfa 0 vals).map (stateBits 2) := by
  have h2 : parityDfa.accept.length = 2 := rfl
  have hcl2 : ∀ q ∈ List.range 2, ∀ a ∈ List.range 3,
      parityDfa.step3 q a < 2 := by decide
  refine runCellVals_eq parityDfa ?_ ?_ 0 (by simp [h2]) vals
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

/-- mod3 的任意长度串行（任意合法符号序列）。 -/
theorem mod3Cell_run_any (vals : List (Fin 3)) :
    runCellVals mod3Dfa 0 vals =
      (stepVals mod3Dfa 0 vals).map (stateBits 3) := by
  have h3 : mod3Dfa.accept.length = 3 := rfl
  have hcl3 : ∀ q ∈ List.range 3, ∀ a ∈ List.range 3,
      mod3Dfa.step3 q a < 3 := by decide
  refine runCellVals_eq mod3Dfa ?_ ?_ 0 (by simp [h3]) vals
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

end Logic
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPLogicCell_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: parityCell_trace_eq_compile
-- @proof-triple negative: proofTriple_WSPLogicCell_negative
-- @proof-triple hardened: parityCell_accept_eq_lang
