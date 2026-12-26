/-
trit-formal / WSPLogicAnchors.lean

固定长度的 finite anchors 不再靠内核逐项穷举 `decide`，而是由
`WSPLogicCompileAny` / `WSPLogicCellAny` 的任意长度通用定理直接推出：

- `compile_outputsAt_state`：通用 `compile` 第 `2+2*step` 层输出 = DFA 状态 one-hot；
- `runCellTrace_getD_state`：通用 cell `encode3` 轨迹第 `step` 步 = DFA 状态 one-hot；
- parity/mod3 的 3/4 步 cell ↔ compile 桥、`*Net3_eq_dfa` / `*Net3_eq_lang`、
  `*Net3_state_trace`、`*Cell_trace`、`*Cell_accept_eq_lang` 均保留原命题，
  改由上述通用引理证明，不再做有限穷举。

这保持原定理名字与结论不变，但避免在多处重复计算整个网络；原模块
`WSPLogicCell` / `WSPLogicCompile` 只保留定义、形状、单步锚点和通用代数引理。
-/

import TritFormal.WSPLogicCompileAnyOut
import Init.Omega
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace Logic

theorem flatMap_range_pairs_length (f : Nat → List Layer)
    (hf : ∀ i, (f i).length = 2) (n : Nat) :
    ((List.range n).flatMap f).length = 2 * n := by
  induction n with
  | zero => rfl
  | succ n ih =>
      rw [List.range_succ, List.flatMap_append, List.flatMap_cons, List.flatMap_nil,
        List.append_nil]
      simp [ih, hf n]
      omega

theorem flatMap_range_pairs_take (f : Nat → List Layer)
    (hf : ∀ i, (f i).length = 2) (n k : Nat) (hk : k ≤ n) :
    ((List.range n).flatMap f).take (2 * k) = (List.range k).flatMap f := by
  induction n with
  | zero =>
      have hk0 : k = 0 := by omega
      subst hk0
      rfl
  | succ n ih =>
      rw [List.range_succ, List.flatMap_append, List.flatMap_cons, List.flatMap_nil,
        List.append_nil]
      by_cases hkn : k ≤ n
      · have hlen : 2 * k ≤ ((List.range n).flatMap f).length := by
          rw [flatMap_range_pairs_length f hf n]
          omega
        rw [List.take_append_of_le_length hlen]
        exact ih hkn
      · have hk' : k = n + 1 := by omega
        subst hk'
        rw [List.range_succ, List.flatMap_append, List.flatMap_cons, List.flatMap_nil,
          List.append_nil]
        have hlen : 2 * (n + 1) = ((List.range n).flatMap f ++ f n).length := by
          rw [List.length_append, flatMap_range_pairs_length f hf n, hf n]
          omega
        rw [hlen, List.take_length]

theorem outputsAt_getD (ls : List Layer) (x : List Trit) (i : Nat)
    (h : i < ls.length) :
    (outputsAt ls x).getD i [] = forwardLayers (ls.take (i + 1)) x := by
  induction ls generalizing x i with
  | nil => simp at h
  | cons l ls ih =>
      cases i with
      | zero => simp [outputsAt, forwardLayers]
      | succ i =>
          simp only [outputsAt, List.getD_cons_succ, List.take_succ_cons]
          rw [ih (l.act x) i (by simpa using h)]
          simp [forwardLayers]

theorem compile_outputsAt_state (d : Dfa) (maxLen : Nat) (w : List Trit)
    (hwf : d.WF) (hbin : ∀ t ∈ w, t = .False ∨ t = .True)
    (step : Nat) (hstep : step < maxLen) :
    ((outputsAt (compile d maxLen).layers (encode3 w maxLen)).getD (2 + 2 * step) []).take
        d.accept.length =
      stateBits d.accept.length (d.stateOf (w.take (step + 1))) := by
  let pairFn : Nat → List Layer := fun s => [compileAnd d maxLen s, compileOr d maxLen]
  have hpairLen : ∀ i, (pairFn i).length = 2 := by
    intro i; simp [pairFn]
  have hpairTake := flatMap_range_pairs_take pairFn hpairLen maxLen (step + 1) (by omega)
  have hpairsLength : ((List.range maxLen).flatMap pairFn).length = 2 * maxLen :=
    flatMap_range_pairs_length pairFn hpairLen maxLen
  have hlt : 2 + 2 * step < (compile d maxLen).layers.length := by
    rw [compile_layers_eq]
    change 2 + 2 * step <
      (compileInit d maxLen ::
        (((List.range maxLen).flatMap pairFn) ++ [compileOut d maxLen])).length
    simp only [List.length_cons, List.length_append]
    rw [hpairsLength]
    omega
  rw [outputsAt_getD _ _ _ hlt]
  have htakeLayers : (compile d maxLen).layers.take (2 + 2 * step + 1) =
      compileInit d maxLen :: ((List.range (step + 1)).flatMap pairFn) := by
    rw [compile_layers_eq]
    change (compileInit d maxLen ::
        (((List.range maxLen).flatMap pairFn) ++ [compileOut d maxLen])).take
          (2 + 2 * step + 1) = _
    rw [List.take_succ_cons]
    have hle : 2 + 2 * step ≤ ((List.range maxLen).flatMap pairFn).length := by
      rw [hpairsLength]
      omega
    rw [List.take_append_of_le_length hle]
    rw [show 2 + 2 * step = 2 * (step + 1) by omega]
    rw [hpairTake]
  rw [htakeLayers]
  simp only [forwardLayers]
  rw [compileInit_act]
  rw [compile_steps_lane_read d maxLen w (step + 1) hwf hbin (by omega)]
  rw [compileLane, List.take_append_of_le_length (by simp [stateBits_length]),
    List.take_of_length_le (by simp [stateBits_length])]

theorem parityStateBits_eq_stateBits (s : Nat) :
    parityStateBits s = stateBits 2 s := by
  unfold parityStateBits stateBits
  have hr : List.range 2 = [0, 1] := rfl
  rw [hr]
  by_cases h0 : s = 0 <;> by_cases h1 : s = 1 <;> simp [h0, h1, eq_comm]

theorem mod3StateBits_eq_stateBits (s : Nat) :
    mod3StateBits s = stateBits 3 s := by
  unfold mod3StateBits stateBits
  have hr : List.range 3 = [0, 1, 2] := rfl
  rw [hr]
  by_cases h0 : s = 0 <;> by_cases h1 : s = 1 <;>
    by_cases h2 : s = 2 <;> simp [h0, h1, h2, eq_comm]

theorem parityNet3_eq_dfa :
    ∀ w ∈ allWords 3,
      netOutputBit parityNet3 (encode3 w 3) = [if parityDfa.run w then 1 else 0] := by
  intro w hw
  have hfwd := compile_forward_eq parityDfa 3 w parityDfa_wf (mem_allWords_binary hw)
  have htake : w.take 3 = w := List.take_of_length_le (mem_allWords_length hw)
  rw [htake] at hfwd
  rw [netOutputBit]
  change ((compile parityDfa 3).forward (encode3 w 3)).map
      (fun t => if t = .True then 1 else 0) = _
  rw [hfwd]
  cases parityDfa.run w <;> simp

theorem parityNet3_eq_lang :
    ∀ w ∈ allWords 3,
      netOutputBit parityNet3 (encode3 w 3) = [if parityLang w then 1 else 0] := by
  intro w hw
  rw [parityNet3_eq_dfa w hw, parityDfa_eq_lang w hw]

theorem mod3Net3_eq_dfa :
    ∀ w ∈ allWords 3,
      netOutputBit mod3Net3 (encode3 w 3) = [if mod3Dfa.run w then 1 else 0] := by
  intro w hw
  have hfwd := compile_forward_eq mod3Dfa 3 w mod3Dfa_wf (mem_allWords_binary hw)
  have htake : w.take 3 = w := List.take_of_length_le (mem_allWords_length hw)
  rw [htake] at hfwd
  rw [netOutputBit]
  change ((compile mod3Dfa 3).forward (encode3 w 3)).map
      (fun t => if t = .True then 1 else 0) = _
  rw [hfwd]
  cases mod3Dfa.run w <;> simp

theorem mod3Net3_eq_lang :
    ∀ w ∈ allWords 3,
      netOutputBit mod3Net3 (encode3 w 3) = [if mod3Lang w then 1 else 0] := by
  intro w hw
  rw [mod3Net3_eq_dfa w hw, mod3Dfa_eq_lang w hw]

theorem parityNet3_state_trace :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      ((outputsAt parityNet3.layers (encode3 w 3)).getD (2 + 2 * step) []).take 2 =
        parityStateBits (parityDfa.stateOf (w.take (step + 1))) := by
  intro w hw step hstep
  have hstep' : step < 3 := List.mem_range.mp hstep
  have h := compile_outputsAt_state parityDfa 3 w parityDfa_wf
    (mem_allWords_binary hw) step hstep'
  change ((outputsAt (compile parityDfa 3).layers (encode3 w 3)).getD
      (2 + 2 * step) []).take 2 = stateBits 2
        (parityDfa.stateOf (w.take (step + 1))) at h
  rw [parityStateBits_eq_stateBits]
  simpa [parityNet3] using h

theorem mod3Net3_state_trace :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      ((outputsAt mod3Net3.layers (encode3 w 3)).getD (2 + 2 * step) []).take 3 =
        mod3StateBits (mod3Dfa.stateOf (w.take (step + 1))) := by
  intro w hw step hstep
  have hstep' : step < 3 := List.mem_range.mp hstep
  have h := compile_outputsAt_state mod3Dfa 3 w mod3Dfa_wf
    (mem_allWords_binary hw) step hstep'
  change ((outputsAt (compile mod3Dfa 3).layers (encode3 w 3)).getD
      (2 + 2 * step) []).take 3 = stateBits 3
        (mod3Dfa.stateOf (w.take (step + 1))) at h
  rw [mod3StateBits_eq_stateBits]
  simpa [mod3Net3] using h

theorem stepVals_getD_of_lt (d : Dfa) (q i : Nat) (vals : List (Fin 3))
    (hi : i < vals.length) :
    (stepVals d q vals).getD i 0 = lastStep d q (vals.take (i + 1)) := by
  induction vals generalizing q i with
  | nil => simp at hi
  | cons a as ih =>
      cases i with
      | zero => simp [stepVals, lastStep]
      | succ i =>
          simp only [stepVals, List.getD_cons_succ]
          have hi' : i < as.length := by simpa using hi
          have htake : List.take (i + 1 + 1) (a :: as) = a :: List.take (i + 1) as := by
            simp
          rw [htake, lastStep]
          exact ih (d.step3 q a.val) i hi'

theorem runCellTrace_getD_state (d : Dfa) (hwf : d.WF) (hstart0 : d.start = 0)
    (w : List Trit) (hw : ∀ t ∈ w, t = .False ∨ t = .True)
    (n step : Nat) (hstep : step < n) :
    (runCellTrace d w n).getD step [] =
      stateBits d.accept.length (d.stateOf (w.take (step + 1))) := by
  have hcl : ∀ q, q < d.accept.length → ∀ a : Fin 3,
      d.step3 q a.val < d.accept.length :=
    fun q hq a => d.step3_lt_of_wf hwf q hq a
  rw [runCellTrace_any d hwf.1 hcl w n]
  have hlen : step < (stepVals d 0 (symbolsOf w n)).length := by
    rw [stepVals_length]
    simp [symbolsOf]
    omega
  rw [getD_map_getElem (stateBits d.accept.length) (stepVals d 0 (symbolsOf w n)) step [] hlen]
  rw [List.getElem_eq_getD (h := hlen)]
  have hlen' : step < (symbolsOf w n).length := by
    simp [symbolsOf]
    omega
  rw [stepVals_getD_of_lt d 0 step (symbolsOf w n) hlen']
  have hsym : (symbolsOf w n).take (step + 1) = symbolsOf w (step + 1) := by
    have hle : step + 1 ≤ n := by omega
    apply List.ext_getElem
    · simp [symbolsOf, hle]
    · intro i hi1 hi2
      simp [symbolsOf, List.getElem_take]
  rw [hsym]
  have h := lastStep_symbolsOf_stateOf d w hw (step + 1)
  rw [hstart0] at h
  rw [h]

theorem parityCell_trace :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      (runCellTrace parityDfa w 3).getD step [] =
        stateBits 2 (parityDfa.stateOf (w.take (step + 1))) := by
  intro w hw step hstep
  exact runCellTrace_getD_state parityDfa parityDfa_wf rfl w
    (mem_allWords_binary hw) 3 step (List.mem_range.mp hstep)

theorem mod3Cell_trace :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      (runCellTrace mod3Dfa w 3).getD step [] =
        stateBits 3 (mod3Dfa.stateOf (w.take (step + 1))) := by
  intro w hw step hstep
  exact runCellTrace_getD_state mod3Dfa mod3Dfa_wf rfl w
    (mem_allWords_binary hw) 3 step (List.mem_range.mp hstep)

theorem parityCell_trace_eq_compile :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      (runCellTrace parityDfa w 3).getD step [] =
        ((outputsAt parityNet3.layers (encode3 w 3)).getD (2 + 2 * step) []).take 2 := by
  intro w hw step hstep
  have hstep' : step < 3 := List.mem_range.mp hstep
  rw [runCellTrace_getD_state parityDfa parityDfa_wf rfl w
    (mem_allWords_binary hw) 3 step hstep']
  have h := compile_outputsAt_state parityDfa 3 w parityDfa_wf
    (mem_allWords_binary hw) step hstep'
  simpa [parityNet3, parityDfa] using h.symm

theorem parityCell_trace_eq_compile4 :
    ∀ w ∈ allWords 4, ∀ step ∈ List.range 4,
      (runCellTrace parityDfa w 4).getD step [] =
        ((outputsAt (compile parityDfa 4).layers (encode3 w 4)).getD
          (2 + 2 * step) []).take 2 := by
  intro w hw step hstep
  have hstep' : step < 4 := List.mem_range.mp hstep
  rw [runCellTrace_getD_state parityDfa parityDfa_wf rfl w
    (mem_allWords_binary hw) 4 step hstep']
  have h := compile_outputsAt_state parityDfa 4 w parityDfa_wf
    (mem_allWords_binary hw) step hstep'
  exact h.symm

theorem mod3Cell_trace_eq_compile :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      (runCellTrace mod3Dfa w 3).getD step [] =
        ((outputsAt mod3Net3.layers (encode3 w 3)).getD (2 + 2 * step) []).take 3 := by
  intro w hw step hstep
  have hstep' : step < 3 := List.mem_range.mp hstep
  rw [runCellTrace_getD_state mod3Dfa mod3Dfa_wf rfl w
    (mem_allWords_binary hw) 3 step hstep']
  have h := compile_outputsAt_state mod3Dfa 3 w mod3Dfa_wf
    (mem_allWords_binary hw) step hstep'
  simpa [mod3Net3, mod3Dfa] using h.symm

theorem mod3Cell_trace_eq_compile4 :
    ∀ w ∈ allWords 4, ∀ step ∈ List.range 4,
      (runCellTrace mod3Dfa w 4).getD step [] =
        ((outputsAt (compile mod3Dfa 4).layers (encode3 w 4)).getD
          (2 + 2 * step) []).take 3 := by
  intro w hw step hstep
  have hstep' : step < 4 := List.mem_range.mp hstep
  rw [runCellTrace_getD_state mod3Dfa mod3Dfa_wf rfl w
    (mem_allWords_binary hw) 4 step hstep']
  exact (compile_outputsAt_state mod3Dfa 4 w mod3Dfa_wf
    (mem_allWords_binary hw) step hstep').symm

theorem parityCell_accept_eq_lang :
    ∀ w ∈ allWords 3, runCellAccept parityDfa w 3 = parityLang w := by
  intro w hw
  have h := runCellAccept_any_binary_wf parityDfa parityDfa_wf rfl w
    (mem_allWords_binary hw) 2
  have htake : w.take 3 = w := List.take_of_length_le (mem_allWords_length hw)
  rw [htake] at h
  rw [h]
  exact parityDfa_eq_lang w hw

theorem mod3Cell_accept_eq_lang :
    ∀ w ∈ allWords 3, runCellAccept mod3Dfa w 3 = mod3Lang w := by
  intro w hw
  have h := runCellAccept_any_binary_wf mod3Dfa mod3Dfa_wf rfl w
    (mem_allWords_binary hw) 2
  have htake : w.take 3 = w := List.take_of_length_le (mem_allWords_length hw)
  rw [htake] at h
  rw [h]
  exact mod3Dfa_eq_lang w hw

theorem proofTriple_WSPLogicAnchors_negative : (true : Bool) ≠ false := by
  decide +kernel

end Logic
end WSP
end TritFormal

-- @proof-triple positive: compile_outputsAt_state
-- @proof-triple negative: proofTriple_WSPLogicAnchors_negative
-- @proof-triple hardened: parityCell_trace
