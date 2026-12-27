import TritFormal.WSPLogicCompileAnyOut
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

/-!
# 从 `compile` 的权重读回 DFA

`TritFormal.WSPLogicCompileAny` 已证 `compile` 把任意良构 DFA 编译成三值网络
（L-C/L-D）。本模块补反方向的可验证读回：只读 `compileInit` / `compileOr` /
`compileOut` 三层权重，恢复起点、接受集和转移表。

- `readStart` 从 init 层偏置的前 `k` 行找唯一 `.True`；
- `readAccept` 读 out 层第 0 行前 `k` 列；
- `readTarget` 在 OR 层前 `k` 行中找第 `s` 列为 `.True` 的行号；
- `readDfa` 把三者拼成 `Dfa`；
- `readDfa_compile` 证明读回结果等于 `d` 的**归一化版本**：起点、接受集逐项相等，
  `delta` 用 `step3 q 0/1` 补齐（`Dfa.WF` 不要求 `delta.length = accept.length`，
  缺失项在原 `Dfa.step` 中本来就是自环）；
- `readDfa_wf` / `readDfa_run_eq` 证明读回结果良构，并在任意二值输入串上与源
  `Dfa.run` 一致；`extractDfa` 是只给 `d` 和 `maxLen` 的入口。
- 若源 `d` 的 `delta` 已显式给满 `accept.length` 行，`extractDfa_compile_exact`
  直接给出 `extractDfa d maxLen = d`，不再只是归一化版本。

边界：`k` 由 `d.accept.length` 给出，不由层表形状反推；`maxLen = 0` 时
`compile` 只有 init/out 两层、没有 OR 层，`readDfa` 仍可在**分解出的**
`compileOr` 子层上构造，但 `extractDfa d 0` 读的是这个分解函数，不是实际
`Net` 权重，不能当作 `maxLen = 0` 的净读回；实际权重里没有可读的非自环转移。
Rust `Layer::new` 也拒绝零列，所以实现层本来就不接受 `max_len = 0`。这是层表
API 的读回，不是从任意 `Net` 自动识别 `k` / `maxLen` 的整网 `extract`。
-/

open TritFormal.WSP
open TritFormal.WSP.Logic

namespace TritFormal.WSP.Logic

def readStart (init : Layer) (k : Nat) : Nat :=
  ((List.range k).find? fun i => init.b.getD i .Unknown == .True).getD 0

theorem find?_range_eq_single {p : Nat → Bool} {start k : Nat} (h : start < k)
    (hp : ∀ i, i < k → (p i = true ↔ i = start)) :
    (List.range k).find? p = some start := by
  induction k with
  | zero => omega
  | succ k ih =>
      rw [List.range_succ, List.find?_append]
      by_cases hsk : start = k
      · subst start
        have hleft : (List.range k).find? p = none := by
          rw [List.find?_eq_none]
          intro i hi hpi
          have hik : i < k := by simpa using hi
          have hne : i ≠ k := by omega
          exact hne ((hp i (by omega)).mp hpi)
        have hkpos : p k = true := (hp k (by omega)).mpr rfl
        simp [hleft, hkpos]
      · have hlt : start < k := by omega
        have hfind : (List.range k).find? p = some start :=
          ih hlt (fun i hi => hp i (by omega))
        have hkfalse : p k = false := by
          have hne : k ≠ start := by omega
          have hiff := hp k (by omega)
          cases hpk : p k with
          | false => rfl
          | true => exact absurd (hiff.mp hpk) hne
        simp [hfind, hkfalse]

theorem compileInit_b_getD (d : Dfa) (maxLen i : Nat) (hi : i < d.accept.length) :
    (compileInit d maxLen).b.getD i .Unknown =
      (if i = d.start then .True else .False) := by
  simp only [compileInit, mkLayer]
  rw [List.getD_eq_getElem?_getD, List.getElem?_map]
  have hlt : i < (List.range (orWOf d maxLen)).length := by
    simp [orWOf]
    omega
  rw [List.getElem?_eq_getElem hlt, List.getElem_range]
  simp [hi]

theorem readStart_compileInit (d : Dfa) (maxLen : Nat) (hwf : d.WF) :
    readStart (compileInit d maxLen) d.accept.length = d.start := by
  unfold readStart
  have hk : d.start < d.accept.length := hwf.1
  have hfind : (List.range d.accept.length).find?
      (fun i => (compileInit d maxLen).b.getD i .Unknown == .True) = some d.start := by
    apply find?_range_eq_single hk
    intro i hi
    rw [compileInit_b_getD d maxLen i hi]
    by_cases h : i = d.start <;> simp [h]
  rw [hfind]
  rfl

def readAccept (out : Layer) (k : Nat) : List Bool :=
  (List.range k).map fun j =>
    ((out.w.getD 0 []).getD j .Unknown == .True)

theorem mem_acceptingOf (d : Dfa) (j : Nat) (hj : j < d.accept.length) :
    j ∈ acceptingOf d ↔ d.accept.getD j false = true := by
  rw [acceptingOf, List.mem_filter, List.mem_range,
    List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hj]
  cases h : d.accept[j] <;> simp [hj]

def readTarget (or0 : Layer) (k s : Nat) : Nat :=
  ((List.range k).find? fun j =>
    ((or0.w.getD j []).getD s .Unknown == .True)).getD 0

theorem mem_sourcesFor (d : Dfa) (q a j : Nat) (hq : q < d.accept.length) (ha : a < 3) :
    q * 3 + a ∈ sourcesFor d j ↔ d.step3 q a = j := by
  rw [sourcesFor, List.mem_flatMap]
  constructor
  · intro h
    rcases h with ⟨q', hq', hmem⟩
    rw [List.mem_map] at hmem
    rcases hmem with ⟨a', ha', heq⟩
    rw [List.mem_filter] at ha'
    rcases ha' with ⟨ha3, hstep⟩
    rw [List.mem_range] at hq' ha3
    have hqeq : q' = q := by
      have hdiv := congrArg (fun n => n / 3) heq
      have hq'div : (q' * 3 + a') / 3 = q' := by
        rw [Nat.mul_comm q' 3, Nat.mul_add_div (by omega : 0 < 3) q' a',
          Nat.div_eq_of_lt ha3]
        omega
      have hqdiv : (q * 3 + a) / 3 = q := by
        rw [Nat.mul_comm q 3, Nat.mul_add_div (by omega : 0 < 3) q a,
          Nat.div_eq_of_lt ha]
        omega
      rw [hq'div, hqdiv] at hdiv
      exact hdiv
    have haeq : a' = a := by omega
    subst q'
    subst a'
    exact of_decide_eq_true hstep
  · intro hstep
    refine ⟨q, by simpa using hq, ?_⟩
    rw [List.mem_map]
    refine ⟨a, ?_, rfl⟩
    rw [List.mem_filter]
    exact ⟨by simpa using ha, by simp [hstep]⟩


theorem compileOrW_eq (d : Dfa) (maxLen target scol : Nat)
    (ht : target < d.accept.length) (hs : scol < 3 * d.accept.length) :
    compileOrW d maxLen target scol =
      (if scol ∈ sourcesFor d target then .True else .Unknown) := by
  by_cases hmem : scol ∈ sourcesFor d target
  · rw [compileOrW_true_mem d maxLen target scol ht hmem]
    simp [hmem]
  · have hcond : ¬(3 * d.accept.length + maxLen * 3 ≤ scol ∧
        scol < 3 * d.accept.length + maxLen * 3 +
          ((sourcesFor d target).length - 1)) := by
      omega
    rw [compileOrW_unknown_off d maxLen target scol ht hmem hcond]
    simp [hmem]

theorem compileOr_w_getD (d : Dfa) (maxLen target scol : Nat)
    (ht : target < d.accept.length) (hs : scol < 3 * d.accept.length) :
    ((compileOr d maxLen).w.getD target []).getD scol .Unknown =
      (if scol ∈ sourcesFor d target then .True else .Unknown) := by
  rw [compileOr_eq]
  have hrow : (mkLayer (orWOf d maxLen) (andWOf d maxLen)
      (compileOrW d maxLen) (compileOrB d maxLen)).w.getD target [] =
      (List.range (andWOf d maxLen)).map (compileOrW d maxLen target) := by
    unfold mkLayer
    change (List.map (fun i =>
        List.map (compileOrW d maxLen i) (List.range (andWOf d maxLen)))
        (List.range (orWOf d maxLen))).getD target [] =
      (List.range (andWOf d maxLen)).map (compileOrW d maxLen target)
    rw [List.getD_eq_getElem?_getD, List.getElem?_map]
    have hlt : target < (List.range (orWOf d maxLen)).length := by
      simp [orWOf]
      omega
    rw [List.getElem?_eq_getElem hlt, List.getElem_range]
    rfl
  rw [hrow]
  rw [List.getD_eq_getElem?_getD, List.getElem?_map]
  have hlt : scol < (List.range (andWOf d maxLen)).length := by
    simp [andWOf]
    omega
  rw [List.getElem?_eq_getElem hlt, List.getElem_range]
  change compileOrW d maxLen target scol =
    (if scol ∈ sourcesFor d target then .True else .Unknown)
  rw [compileOrW_eq d maxLen target scol ht hs]

theorem readTarget_compileOr (d : Dfa) (maxLen q a : Nat) (hwf : d.WF)
    (hq : q < d.accept.length) (ha : a < 3) :
    readTarget (compileOr d maxLen) d.accept.length (q * 3 + a) = d.step3 q a := by
  unfold readTarget
  have hk : d.step3 q a < d.accept.length :=
    d.step3_lt_of_wf hwf q hq ⟨a, ha⟩
  have hfind : (List.range d.accept.length).find?
      (fun j => ((compileOr d maxLen).w.getD j []).getD (q * 3 + a) .Unknown == .True) =
      some (d.step3 q a) := by
    apply find?_range_eq_single hk
    intro j hj
    rw [compileOr_w_getD d maxLen j (q * 3 + a) hj (by omega)]
    have hmemiff := mem_sourcesFor d q a j hq ha
    by_cases h : d.step3 q a = j
    · have hmem : q * 3 + a ∈ sourcesFor d j := hmemiff.mpr h
      simp [hmem, h]
    · have hnot : q * 3 + a ∉ sourcesFor d j := by
        intro hmem
        exact h (hmemiff.mp hmem)
      simp [hnot]
      exact fun hjeq => h hjeq.symm
  rw [hfind]
  rfl

theorem compileOutW_eq (d : Dfa) (maxLen j : Nat) (hj : j < d.accept.length) :
    compileOutW d maxLen j =
      (if d.accept.getD j false then .True else .Unknown) := by
  by_cases hacc : d.accept.getD j false
  · have hmem : j ∈ acceptingOf d := (mem_acceptingOf d j hj).mpr hacc
    have hget : d.accept[j]?.getD false = true := by
      simpa [List.getD_eq_getElem?_getD] using hacc
    rw [compileOutW_true_mem d maxLen j hmem]
    simp [hget]
  · have hnotmem : j ∉ acceptingOf d := by
      intro hmem
      exact hacc ((mem_acceptingOf d j hj).mp hmem)
    have haccfalse : d.accept.getD j false = false := by
      cases h : d.accept.getD j false with
      | false => rfl
      | true => exact absurd h hacc
    have hget : d.accept[j]?.getD false = false := by
      simpa [List.getD_eq_getElem?_getD] using haccfalse
    by_cases hempty : (acceptingOf d).isEmpty
    · simp [compileOutW, hempty, hget]
    · have hfalse : (acceptingOf d).isEmpty = false := by
        cases h : (acceptingOf d).isEmpty with
        | false => rfl
        | true => exact absurd h hempty
      have hcond : ¬(d.accept.length + maxLen * 3 ≤ j ∧
          j < d.accept.length + maxLen * 3 + ((acceptingOf d).length - 1)) := by
        omega
      rw [compileOutW_unknown_off d maxLen j hfalse hnotmem hcond]
      simp [hget]

theorem compileOut_w_getD (d : Dfa) (maxLen j : Nat) (hj : j < d.accept.length) :
    ((compileOut d maxLen).w.getD 0 []).getD j .Unknown =
      (if d.accept.getD j false then .True else .Unknown) := by
  have hrow : (compileOut d maxLen).w.getD 0 [] =
      (List.range (orWOf d maxLen)).map (compileOutW d maxLen) := by
    change (List.range (orWOf d maxLen)).map (compileOutW d maxLen) =
      (List.range (orWOf d maxLen)).map (compileOutW d maxLen)
    rfl
  rw [hrow]
  rw [List.getD_eq_getElem?_getD, List.getElem?_map]
  have hlt : j < (List.range (orWOf d maxLen)).length := by
    simp [orWOf]
    omega
  rw [List.getElem?_eq_getElem hlt, List.getElem_range]
  change compileOutW d maxLen j =
    (if d.accept.getD j false then .True else .Unknown)
  rw [compileOutW_eq d maxLen j hj]

theorem readAccept_compileOut (d : Dfa) (maxLen : Nat) :
    readAccept (compileOut d maxLen) d.accept.length = d.accept := by
  unfold readAccept
  apply List.ext_getElem
  · simp
  · intro j hj1 hj2
    rw [List.getElem_map, List.getElem_range]
    rw [compileOut_w_getD d maxLen j hj2]
    rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hj2]
    by_cases h : d.accept[j] <;> simp [h]

/-- 读回时把缺失的 `delta` 补成自环，得到的归一化转移表。 -/
def normalizedDelta (d : Dfa) : List (Nat × Nat) :=
  (List.range d.accept.length).map fun q => (d.step3 q 0, d.step3 q 1)

/-- 从 `compile` 的 init / OR / out 三层读回一个 DFA。 -/
def readDfa (init or0 out : Layer) (k : Nat) : Dfa where
  start := readStart init k
  accept := readAccept out k
  delta := (List.range k).map fun q =>
    (readTarget or0 k (q * 3), readTarget or0 k (q * 3 + 1))

/-- `compile d maxLen` 的读回入口：层形状、`k`、`maxLen` 都由 `d` / `maxLen`
直接给出，调用方不需要再拆 init / OR / out。 -/
def extractDfa (d : Dfa) (maxLen : Nat) : Dfa :=
  readDfa (compileInit d maxLen) (compileOr d maxLen) (compileOut d maxLen)
    d.accept.length

/-- 读回 `compile d maxLen` 得到 `d` 的归一化版本：起点、接受集完全一致，
缺失的 `delta` 项补成显式 `step3` 转移。 -/
theorem readDfa_compile (d : Dfa) (maxLen : Nat) (hwf : d.WF) :
    readDfa (compileInit d maxLen) (compileOr d maxLen) (compileOut d maxLen)
      d.accept.length = { d with delta := normalizedDelta d } := by
  cases d with
  | mk start accept delta =>
    change ({ start := readStart (compileInit ⟨start, accept, delta⟩ maxLen) accept.length
              accept := readAccept (compileOut ⟨start, accept, delta⟩ maxLen) accept.length
              delta := (List.range accept.length).map fun q =>
                (readTarget (compileOr ⟨start, accept, delta⟩ maxLen) accept.length (q * 3),
                 readTarget (compileOr ⟨start, accept, delta⟩ maxLen) accept.length (q * 3 + 1)) } : Dfa) =
      { start := start, accept := accept, delta := normalizedDelta ⟨start, accept, delta⟩ }
    have hstart : readStart (compileInit ⟨start, accept, delta⟩ maxLen) accept.length = start :=
      readStart_compileInit ⟨start, accept, delta⟩ maxLen hwf
    have hacc : readAccept (compileOut ⟨start, accept, delta⟩ maxLen) accept.length = accept :=
      readAccept_compileOut ⟨start, accept, delta⟩ maxLen
    have hdelta : (List.range accept.length).map (fun q =>
        (readTarget (compileOr ⟨start, accept, delta⟩ maxLen) accept.length (q * 3),
         readTarget (compileOr ⟨start, accept, delta⟩ maxLen) accept.length (q * 3 + 1))) =
        normalizedDelta ⟨start, accept, delta⟩ := by
      apply List.map_congr_left
      intro q hq
      rw [List.mem_range] at hq
      apply Prod.ext
      · change readTarget (compileOr ⟨start, accept, delta⟩ maxLen) accept.length (q * 3) =
          (⟨start, accept, delta⟩ : Dfa).step3 q 0
        simpa [Nat.add_zero] using
          readTarget_compileOr (d := ⟨start, accept, delta⟩) maxLen q 0 hwf hq (by omega)
      · change readTarget (compileOr ⟨start, accept, delta⟩ maxLen) accept.length (q * 3 + 1) =
          (⟨start, accept, delta⟩ : Dfa).step3 q 1
        rw [readTarget_compileOr (d := ⟨start, accept, delta⟩) maxLen q 1 hwf hq (by omega)]
    rw [hstart, hacc, hdelta]

/-- `extractDfa` 的读回等式，`readDfa_compile` 的入口版。 -/
theorem extractDfa_compile (d : Dfa) (maxLen : Nat) (hwf : d.WF) :
    extractDfa d maxLen = { d with delta := normalizedDelta d } := by
  simpa [extractDfa] using readDfa_compile d maxLen hwf

/-- 把 `d` 的 `delta` 换成读回得到的归一化转移表。 -/
def normalize (d : Dfa) : Dfa := { d with delta := normalizedDelta d }

theorem normalizedDelta_getD (d : Dfa) (q : Nat) (hq : q < d.accept.length) :
    (normalizedDelta d).getD q (q, q) = d.delta.getD q (q, q) := by
  rw [normalizedDelta]
  rw [getD_map_getElem (f := fun q => (d.step3 q 0, d.step3 q 1))
    (l := List.range d.accept.length) (i := q) (d := (q, q))
    (by simpa using hq)]
  rw [List.getElem_range]
  cases hp : d.delta.getD q (q, q) with
  | mk a b =>
    simp only [Dfa.step3, hp]
    simp

/-- 若源 DFA 的 `delta` 已经显式给满 `k` 行，则归一化版本与原表逐项相等。 -/
theorem normalizedDelta_eq_delta (d : Dfa) (hd : d.delta.length = d.accept.length) :
    normalizedDelta d = d.delta := by
  apply List.ext_getElem
  · simp [normalizedDelta, hd]
  · intro i hi1 hi2
    have hk : i < d.accept.length := by simpa [hd] using hi2
    have hleft : (normalizedDelta d)[i] = (normalizedDelta d).getD i (i, i) :=
      List.getElem_eq_getD (l := normalizedDelta d) (i := i) (h := hi1) (i, i)
    have hright : d.delta[i] = d.delta.getD i (i, i) :=
      List.getElem_eq_getD (l := d.delta) (i := i) (h := hi2) (i, i)
    rw [hleft, hright]
    exact normalizedDelta_getD d i hk

theorem normalize_step (d : Dfa) (q : Nat) (t : Trit) (hq : q < d.accept.length) :
    (normalize d).step q t = d.step q t := by
  simp only [Dfa.step, normalize]
  rw [normalizedDelta_getD d q hq]

theorem Dfa.step_lt_of_wf (d : Dfa) (hwf : d.WF) (q : Nat) (hq : q < d.accept.length)
    (t : Trit) (ht : t = .False ∨ t = .True) : d.step q t < d.accept.length := by
  rcases hwf with ⟨_, hb⟩
  have h := hb q hq
  rcases ht with hfalse | htrue
  · simp [Dfa.step, hfalse]
    exact h.1
  · simp [Dfa.step, htrue]
    exact h.2

theorem normalize_stateOfFrom_eq (d : Dfa) (w : List Trit) (q : Nat) (hwf : d.WF)
    (hq : q < d.accept.length)
    (hbin : ∀ t ∈ w, t = .False ∨ t = .True) :
    (normalize d).stateOfFrom q w = d.stateOfFrom q w := by
  induction w generalizing q with
  | nil => rfl
  | cons t ts ih =>
    simp only [Dfa.stateOfFrom, List.foldl_cons]
    have hbint : ∀ u ∈ ts, u = .False ∨ u = .True := by
      intro u hu
      exact hbin u (List.mem_cons_of_mem t hu)
    have hnext : d.step q t < d.accept.length :=
      Dfa.step_lt_of_wf d hwf q hq t (hbin t (by simp))
    rw [normalize_step d q t hq]
    exact ih (d.step q t) hnext hbint

theorem normalize_stateOf_eq (d : Dfa) (w : List Trit) (hwf : d.WF)
    (hbin : ∀ t ∈ w, t = .False ∨ t = .True) :
    (normalize d).stateOf w = d.stateOf w := by
  unfold Dfa.stateOf
  exact normalize_stateOfFrom_eq d w d.start hwf hwf.1 hbin

theorem readDfa_wf (d : Dfa) (maxLen : Nat) (hwf : d.WF) :
    (readDfa (compileInit d maxLen) (compileOr d maxLen) (compileOut d maxLen)
      d.accept.length).WF := by
  rw [readDfa_compile d maxLen hwf]
  unfold Dfa.WF
  constructor
  · exact hwf.1
  · intro q hq
    rw [normalizedDelta_getD d q hq]
    exact hwf.2 q hq

theorem readDfa_run_eq (d : Dfa) (maxLen : Nat) (w : List Trit) (hwf : d.WF)
    (hbin : ∀ t ∈ w, t = .False ∨ t = .True) :
    (readDfa (compileInit d maxLen) (compileOr d maxLen) (compileOut d maxLen)
      d.accept.length).run w = d.run w := by
  rw [readDfa_compile d maxLen hwf]
  change (normalize d).run w = d.run w
  unfold Dfa.run
  rw [normalize_stateOf_eq d w hwf hbin]
  rfl

/-- `extractDfa` 的良构性。 -/
theorem extractDfa_wf (d : Dfa) (maxLen : Nat) (hwf : d.WF) :
    (extractDfa d maxLen).WF := by
  simpa [extractDfa] using readDfa_wf d maxLen hwf

/-- `extractDfa` 在任意二值输入串上与源 `Dfa.run` 一致。 -/
theorem extractDfa_run_eq (d : Dfa) (maxLen : Nat) (w : List Trit) (hwf : d.WF)
    (hbin : ∀ t ∈ w, t = .False ∨ t = .True) :
    (extractDfa d maxLen).run w = d.run w := by
  simpa [extractDfa] using readDfa_run_eq d maxLen w hwf hbin

/-- 若源 `d` 的 `delta` 已显式给满 `accept.length` 行，读回就是原 `d`，不是只到
归一化版本。 -/
theorem extractDfa_compile_exact (d : Dfa) (maxLen : Nat) (hwf : d.WF)
    (hd : d.delta.length = d.accept.length) :
    extractDfa d maxLen = d := by
  rw [extractDfa_compile d maxLen hwf, normalizedDelta_eq_delta d hd]

end TritFormal.WSP.Logic

-- @proof-triple positive: compileOrW_eq
-- @proof-triple negative: readDfa_run_eq
-- @proof-triple hardened: readDfa_wf
