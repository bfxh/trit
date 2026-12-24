/-
trit-formal / TriStateRefines.lean

`trit-core::tristate` 的模型 refinement 证明：
- `TriState::{resolve, resolve_all}` 与字符/三值转换；
- `TriStateDriver::output`；
- `resolve_drivers` 的逐 lane 收集、冲突记录与输出列表；
- `TriStateBus::resolve` 的宽度检查、逐 lane 输出与首个冲突定位。
-/

import TritFormal.Spec.TriStateSpec

namespace TritFormal
namespace TriStateRefines

open TriStateSpec

/-! ### 转换 -/

theorem conversion_refines (s : TriState) : ConversionRefines s := by
  cases s with
  | Low =>
      refine ⟨rfl, ?_, ?_⟩
      · intro _; rfl
      · intro h; cases h
  | High =>
      refine ⟨rfl, ?_, ?_⟩
      · intro _; rfl
      · intro h; cases h
  | HighZ =>
      refine ⟨rfl, ?_, ?_⟩
      · intro h; exact absurd rfl h
      · intro _; rfl

/-! ### 两条驱动解析 -/

theorem resolve_refines (a b : TriState) :
    ResolveRefines a b (resolveModel a b) := by
  cases a <;> cases b <;>
    refine ⟨?_, ?_, ?_, ?_, ?_⟩ <;>
    simp [resolveModel]

/-! ### 多条驱动解析 -/

theorem resolveAllLoop_low_no_high :
    ∀ values, TriState.High ∉ values → resolveAllLoop .Low values = .ok .Low
  | [], _ => rfl
  | .Low :: rest, h => by
      change resolveAllLoop .Low rest = .ok .Low
      exact resolveAllLoop_low_no_high rest (by simpa using h)
  | .High :: rest, h => by
      exfalso
      exact h (by simp)
  | .HighZ :: rest, h => by
      change resolveAllLoop .Low rest = .ok .Low
      exact resolveAllLoop_low_no_high rest (by simpa using h)

theorem resolveAllLoop_low_has_high :
    ∀ values, TriState.High ∈ values → ∃ e, resolveAllLoop .Low values = .error e
  | [], h => by cases h
  | .Low :: rest, h => by
      have hrest : TriState.High ∈ rest := by simpa using h
      obtain ⟨e, he⟩ := resolveAllLoop_low_has_high rest hrest
      exact ⟨e, he⟩
  | .High :: rest, _ => ⟨{ left := .Low, right := .High }, rfl⟩
  | .HighZ :: rest, h => by
      have hrest : TriState.High ∈ rest := by simpa using h
      obtain ⟨e, he⟩ := resolveAllLoop_low_has_high rest hrest
      exact ⟨e, he⟩

theorem resolveAllLoop_high_no_low :
    ∀ values, TriState.Low ∉ values → resolveAllLoop .High values = .ok .High
  | [], _ => rfl
  | .Low :: rest, h => by
      exfalso
      exact h (by simp)
  | .High :: rest, h => by
      change resolveAllLoop .High rest = .ok .High
      exact resolveAllLoop_high_no_low rest (by simpa using h)
  | .HighZ :: rest, h => by
      change resolveAllLoop .High rest = .ok .High
      exact resolveAllLoop_high_no_low rest (by simpa using h)

theorem resolveAllLoop_high_has_low :
    ∀ values, TriState.Low ∈ values → ∃ e, resolveAllLoop .High values = .error e
  | [], h => by cases h
  | .Low :: rest, _ => ⟨{ left := .High, right := .Low }, rfl⟩
  | .High :: rest, h => by
      have hrest : TriState.Low ∈ rest := by simpa using h
      obtain ⟨e, he⟩ := resolveAllLoop_high_has_low rest hrest
      exact ⟨e, he⟩
  | .HighZ :: rest, h => by
      have hrest : TriState.Low ∈ rest := by simpa using h
      obtain ⟨e, he⟩ := resolveAllLoop_high_has_low rest hrest
      exact ⟨e, he⟩

theorem resolveAllModel_all_highz (values : List TriState)
    (hall : ∀ v ∈ values, v = .HighZ) :
    resolveAllModel values = .ok .HighZ := by
  unfold resolveAllModel
  induction values with
  | nil => rfl
  | cons v rest ih =>
      have hv : v = .HighZ := hall v (by simp)
      have hrest : ∀ x ∈ rest, x = .HighZ := by
        intro x hx
        exact hall x (by simp [hx])
      subst hv
      change resolveAllLoop .HighZ rest = .ok .HighZ
      exact ih hrest

theorem resolveAllModel_only_low (values : List TriState)
    (hLow : TriState.Low ∈ values) (hNoHigh : TriState.High ∉ values) :
    resolveAllModel values = .ok .Low := by
  unfold resolveAllModel
  induction values with
  | nil => cases hLow
  | cons v rest ih =>
      cases v with
      | Low =>
          change resolveAllLoop .Low rest = .ok .Low
          exact resolveAllLoop_low_no_high rest (by simpa using hNoHigh)
      | High => exact absurd (by simp) hNoHigh
      | HighZ =>
          have hLowRest : TriState.Low ∈ rest := by simpa using hLow
          have hNoHighRest : TriState.High ∉ rest := by simpa using hNoHigh
          change resolveAllLoop .HighZ rest = .ok .Low
          exact ih hLowRest hNoHighRest

theorem resolveAllModel_only_high (values : List TriState)
    (hHigh : TriState.High ∈ values) (hNoLow : TriState.Low ∉ values) :
    resolveAllModel values = .ok .High := by
  unfold resolveAllModel
  induction values with
  | nil => cases hHigh
  | cons v rest ih =>
      cases v with
      | Low => exact absurd (by simp) hNoLow
      | High =>
          change resolveAllLoop .High rest = .ok .High
          exact resolveAllLoop_high_no_low rest (by simpa using hNoLow)
      | HighZ =>
          have hHighRest : TriState.High ∈ rest := by simpa using hHigh
          have hNoLowRest : TriState.Low ∉ rest := by simpa using hNoLow
          change resolveAllLoop .HighZ rest = .ok .High
          exact ih hHighRest hNoLowRest

theorem resolveAllModel_mixed (values : List TriState)
    (hLow : TriState.Low ∈ values) (hHigh : TriState.High ∈ values) :
    ∃ e, resolveAllModel values = .error e := by
  unfold resolveAllModel
  induction values with
  | nil => cases hLow
  | cons v rest ih =>
      cases v with
      | Low =>
          have hHighRest : TriState.High ∈ rest := by simpa using hHigh
          exact resolveAllLoop_low_has_high rest hHighRest
      | High =>
          have hLowRest : TriState.Low ∈ rest := by simpa using hLow
          exact resolveAllLoop_high_has_low rest hLowRest
      | HighZ =>
          have hLowRest : TriState.Low ∈ rest := by simpa using hLow
          have hHighRest : TriState.High ∈ rest := by simpa using hHigh
          exact ih hLowRest hHighRest

theorem resolveAllModel_ok_member (values : List TriState) (v : TriState)
    (h : resolveAllModel values = .ok v) :
    v = .HighZ ∨ v ∈ values := by
  by_cases hLow : TriState.Low ∈ values
  · by_cases hHigh : TriState.High ∈ values
    · obtain ⟨e, he⟩ := resolveAllModel_mixed values hLow hHigh
      rw [h] at he
      cases he
    · have hv := resolveAllModel_only_low values hLow hHigh
      rw [h] at hv
      injection hv with hv'
      subst hv'
      exact Or.inr hLow
  · by_cases hHigh : TriState.High ∈ values
    · have hv := resolveAllModel_only_high values hHigh hLow
      rw [h] at hv
      injection hv with hv'
      subst hv'
      exact Or.inr hHigh
    · have hall : ∀ x ∈ values, x = .HighZ := by
        intro x hx
        cases x with
        | HighZ => rfl
        | Low => exact absurd hx hLow
        | High => exact absurd hx hHigh
      have hv := resolveAllModel_all_highz values hall
      rw [h] at hv
      injection hv with hv'
      subst hv'
      exact Or.inl rfl

theorem resolveAllModel_error_mixed (values : List TriState) (e : TriStateConflict)
    (h : resolveAllModel values = .error e) :
    TriState.Low ∈ values ∧ TriState.High ∈ values := by
  by_cases hLow : TriState.Low ∈ values
  · by_cases hHigh : TriState.High ∈ values
    · exact ⟨hLow, hHigh⟩
    · have hv := resolveAllModel_only_low values hLow hHigh
      rw [h] at hv
      cases hv
  · by_cases hHigh : TriState.High ∈ values
    · have hv := resolveAllModel_only_high values hHigh hLow
      rw [h] at hv
      cases hv
    · have hall : ∀ x ∈ values, x = .HighZ := by
        intro x hx
        cases x with
        | HighZ => rfl
        | Low => exact absurd hx hLow
        | High => exact absurd hx hHigh
      have hv := resolveAllModel_all_highz values hall
      rw [h] at hv
      cases hv

theorem resolveAll_refines (values : List TriState) :
    ResolveAllRefines values (resolveAllModel values) := by
  constructor
  · intro hall
    exact resolveAllModel_all_highz values hall
  · intro hLow hNoHigh
    exact resolveAllModel_only_low values hLow hNoHigh
  · intro hHigh hNoLow
    exact resolveAllModel_only_high values hHigh hNoLow
  · intro hLow hHigh
    exact resolveAllModel_mixed values hLow hHigh
  · intro v hv
    exact resolveAllModel_ok_member values v hv
  · intro e he
    exact resolveAllModel_error_mixed values e he

/-! ### 驱动器输出 -/

theorem driverOutput_refines (d : Driver) :
    DriverOutputRefines d (driverOutputModel d) := by
  cases d with
  | mk enable drive =>
      cases enable with
      | false =>
          refine ⟨?_, ?_⟩
          · intro h; cases h
          · intro _; rfl
      | true =>
          refine ⟨?_, ?_⟩
          · intro _; rfl
          · intro h; cases h

/-! ### 多驱动总线解析 -/

theorem laneSummary_some_inv (lane : Nat) (laneDrivers : List Driver)
    (out : TriState) (c : LaneConflict)
    (h : laneSummary lane laneDrivers = (out, some c)) :
    out = .HighZ ∧ c = { lane := lane, drivers := activeDrivers laneDrivers } ∧
      2 ≤ (activeDrivers laneDrivers).length := by
  cases ha : activeDrivers laneDrivers with
  | nil => simp [laneSummary, ha] at h
  | cons x rest =>
      cases rest with
      | nil => simp [laneSummary, ha] at h
      | cons y ys =>
          simp [laneSummary, ha] at h
          refine ⟨h.1.symm, h.2.symm, ?_⟩
          simp

theorem resolveLanes_length :
    ∀ (start : Nat) (lanes : List (List Driver)),
      (resolveLanes start lanes).1.length = lanes.length
  | _, [] => rfl
  | start, laneDrivers :: rest => by
      simp [resolveLanes, resolveLanes_length (start + 1) rest]

theorem resolveLanes_conflicts_sound :
    ∀ (start : Nat) (lanes : List (List Driver)) (c : LaneConflict),
      c ∈ (resolveLanes start lanes).2 →
      start ≤ c.lane ∧ c.lane < start + lanes.length ∧
      c.drivers = activeDrivers (lanes.getD (c.lane - start) []) ∧
      2 ≤ c.drivers.length := by
  intro start lanes
  induction lanes generalizing start with
  | nil =>
      intro c hc
      simp [resolveLanes] at hc
  | cons laneDrivers rest ih =>
      intro c hc
      cases hls : laneSummary start laneDrivers with
      | mk outLane conflictLane =>
          cases conflictLane with
          | none =>
              simp [resolveLanes, hls] at hc
              obtain ⟨hge, hlt, hdrv, htwo⟩ := ih (start + 1) c hc
              have hget : (laneDrivers :: rest).getD (c.lane - start) [] =
                  rest.getD (c.lane - (start + 1)) [] := by
                have hidx : c.lane - start = (c.lane - (start + 1)) + 1 := by omega
                rw [hidx, List.getD_cons_succ]
              refine ⟨by omega, by simp; omega, ?_, htwo⟩
              rw [hget]
              exact hdrv
          | some c0 =>
              simp [resolveLanes, hls] at hc
              rcases hc with hceq | hrest
              · subst c
                obtain ⟨_, hc0, htwo⟩ := laneSummary_some_inv start laneDrivers outLane c0 hls
                subst c0
                refine ⟨?_, ?_, ?_, htwo⟩
                · simp
                · simp
                  omega
                · simp
              · obtain ⟨hge, hlt, hdrv, htwo⟩ := ih (start + 1) c hrest
                have hget : (laneDrivers :: rest).getD (c.lane - start) [] =
                    rest.getD (c.lane - (start + 1)) [] := by
                  have hidx : c.lane - start = (c.lane - (start + 1)) + 1 := by omega
                  rw [hidx, List.getD_cons_succ]
                refine ⟨by omega, by simp; omega, ?_, htwo⟩
                rw [hget]
                exact hdrv

theorem resolveDrivers_refines (lanes : List (List Driver)) :
    ResolveDriversRefines lanes (resolveDriversModel lanes) := by
  have hsound : ∀ c, c ∈ (resolveLanes 0 lanes).2 →
      0 ≤ c.lane ∧ c.lane < 0 + lanes.length ∧
      c.drivers = activeDrivers (lanes.getD (c.lane - 0) []) ∧
      2 ≤ c.drivers.length :=
    fun c hc => resolveLanes_conflicts_sound 0 lanes c hc
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · simp only [resolveDriversModel]
    split <;> simp_all
  · intro out hout
    simp only [resolveDriversModel] at hout
    split at hout
    · simpa using hout.symm
    · cases hout
  · intro cs hcs
    simp only [resolveDriversModel] at hcs
    split at hcs
    · cases hcs
    · simpa using hcs.symm
  · intro out hout
    have hout' : out = (resolveLanes 0 lanes).1 := by
      simp only [resolveDriversModel] at hout
      split at hout
      · simpa using hout.symm
      · cases hout
    rw [hout']
    exact resolveLanes_length 0 lanes
  · intro c hc
    obtain ⟨_, hlt, _, _⟩ := hsound c hc
    simpa using hlt
  · intro c hc
    obtain ⟨_, _, hdrv, _⟩ := hsound c hc
    simpa using hdrv
  · intro c hc
    exact (hsound c hc).2.2.2

/-! ### 双总线解析 -/

theorem resolveBusAux_ok_length :
    ∀ (start : Nat) (a b : List TriState) (out : List TriState),
      resolveBusAux start a b = .ok out →
      out.length = a.length ∧ a.length = b.length := by
  intro start a
  induction a generalizing start with
  | nil =>
      intro b out h
      cases b with
      | nil =>
          simp [resolveBusAux] at h
          subst out
          simp
      | cons b bs => simp [resolveBusAux] at h
  | cons a as ih =>
      intro b out h
      cases b with
      | nil => simp [resolveBusAux] at h
      | cons b bs =>
          simp only [resolveBusAux] at h
          split at h
          · cases h
          · cases htail : resolveBusAux (start + 1) as bs with
            | ok rest =>
                simp [htail] at h
                obtain ⟨hlen1, hlen2⟩ := ih (start + 1) bs rest htail
                rw [← h]
                simp [hlen1, hlen2]
            | error err =>
                simp [htail] at h

theorem resolveBusAux_ok_pointwise :
    ∀ (start : Nat) (a b : List TriState) (out : List TriState),
      resolveBusAux start a b = .ok out →
      ∀ i, i < a.length →
        ∃ v, out.getD i .HighZ = v ∧
          resolveModel (a.getD i .HighZ) (b.getD i .HighZ) = .ok v := by
  intro start a
  induction a generalizing start with
  | nil =>
      intro b out h i hi
      simp at hi
  | cons a0 as ih =>
      intro b out h i hi
      cases b with
      | nil => simp [resolveBusAux] at h
      | cons b0 bs =>
          simp only [resolveBusAux] at h
          split at h
          · cases h
          · rename_i v0 heq
            cases htail : resolveBusAux (start + 1) as bs with
            | ok rest =>
                simp [htail] at h
                rw [← h]
                cases i with
                | zero =>
                    refine ⟨v0, ?_, ?_⟩
                    · simp
                    · simpa using heq
                | succ j =>
                    have hj : j < as.length := by
                      simp at hi
                      omega
                    obtain ⟨v, hvout, hvres⟩ := ih (start + 1) bs rest htail j hj
                    refine ⟨v, ?_, ?_⟩
                    · simpa using hvout
                    · simpa using hvres
            | error err =>
                simp [htail] at h

theorem resolveBusAux_conflict_sound :
    ∀ (start : Nat) (a b : List TriState) (lane : Nat) (l r : TriState),
      a.length = b.length →
      resolveBusAux start a b = .error (.conflict lane l r) →
      start ≤ lane ∧ lane < start + a.length ∧
      resolveModel (a.getD (lane - start) .HighZ) (b.getD (lane - start) .HighZ) =
        .error { left := l, right := r } ∧
      ∀ i, i < lane - start →
        ∃ v, resolveModel (a.getD i .HighZ) (b.getD i .HighZ) = .ok v := by
  intro start a
  induction a generalizing start with
  | nil =>
      intro b lane l r hlen h
      cases b with
      | nil => simp [resolveBusAux] at h
      | cons b bs => simp at hlen
  | cons a0 as ih =>
      intro b lane l r hlen h
      cases b with
      | nil => simp at hlen
      | cons b0 bs =>
          have hlenTail : as.length = bs.length := by
            simp at hlen
            omega
          simp only [resolveBusAux] at h
          split at h
          · rename_i c heq
            simp at h
            rcases h with ⟨hstart, hleft, hright⟩
            rcases c with ⟨cl, cr⟩
            subst lane
            subst l
            subst r
            refine ⟨by omega, ?_, ?_, ?_⟩
            · simp
              omega
            · simpa using heq
            · intro i hi
              simp at hi
          · rename_i v0 heq
            cases htail : resolveBusAux (start + 1) as bs with
            | ok rest =>
                simp [htail] at h
            | error err =>
                cases err with
                | width l' r' =>
                    simp [htail] at h
                | conflict lane' l' r' =>
                    simp [htail] at h
                    rcases h with ⟨hlane, hl, hr⟩
                    obtain ⟨hge, hlt, hres, hprev⟩ :=
                      ih (start + 1) bs lane' l' r' hlenTail htail
                    subst lane
                    subst l
                    subst r
                    refine ⟨by omega, ?_, ?_, ?_⟩
                    · simp
                      omega
                    · have hidx : lane' - start = (lane' - (start + 1)) + 1 := by omega
                      rw [hidx, List.getD_cons_succ]
                      exact hres
                    · intro i hi
                      cases i with
                      | zero =>
                          refine ⟨v0, ?_⟩
                          simpa using heq
                      | succ j =>
                          have hj : j < lane' - (start + 1) := by omega
                          obtain ⟨v, hv⟩ := hprev j hj
                          refine ⟨v, ?_⟩
                          simpa using hv

theorem resolveBusAux_ok_of_all_ok :
    ∀ (start : Nat) (a b : List TriState),
      a.length = b.length →
      (∀ i, i < a.length →
        ∃ v, resolveModel (a.getD i .HighZ) (b.getD i .HighZ) = .ok v) →
      ∃ out, resolveBusAux start a b = .ok out := by
  intro start a
  induction a generalizing start with
  | nil =>
      intro b hlen hall
      cases b with
      | nil => exact ⟨[], rfl⟩
      | cons b bs => simp at hlen
  | cons a0 as ih =>
      intro b hlen hall
      cases b with
      | nil => simp at hlen
      | cons b0 bs =>
          have hlenTail : as.length = bs.length := by
            simp at hlen
            omega
          obtain ⟨v0, hv0⟩ := hall 0 (by simp)
          have hv0' : resolveModel a0 b0 = .ok v0 := by simpa using hv0
          have hallTail : ∀ j, j < as.length →
              ∃ v, resolveModel (as.getD j .HighZ) (bs.getD j .HighZ) = .ok v := by
            intro j hj
            have h := hall (j + 1) (by simp; omega)
            simpa using h
          obtain ⟨rest, hrest⟩ := ih (start + 1) bs hlenTail hallTail
          refine ⟨v0 :: rest, ?_⟩
          simp [resolveBusAux, hv0', hrest]

theorem busResolve_refines (a b : List TriState) :
    BusResolveRefines a b (resolveBusModel a b) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hne
    simp [resolveBusModel, hne]
  · intro out h
    simp only [resolveBusModel] at h
    split at h
    · cases h
    · exact resolveBusAux_ok_length 0 a b out h
  · intro out h i hi
    simp only [resolveBusModel] at h
    split at h
    · cases h
    · exact resolveBusAux_ok_pointwise 0 a b out h i hi
  · intro lane l r h
    simp only [resolveBusModel] at h
    by_cases hlen : a.length = b.length
    · simp [hlen] at h
      obtain ⟨hge, hlt, hres, hprev⟩ :=
        resolveBusAux_conflict_sound 0 a b lane l r hlen h
      refine ⟨?_, hlen, ?_, ?_⟩
      · simpa using hlt
      · simpa using hres
      · intro i hi
        exact hprev i (by simpa using hi)
    · simp [hlen] at h
  · intro hlen
    simp only [resolveBusModel]
    split
    · rename_i hneq
      exact False.elim (hneq hlen)
    · constructor
      · rintro ⟨out, hout⟩
        intro i hi
        obtain ⟨v, _, hvres⟩ := resolveBusAux_ok_pointwise 0 a b out hout i hi
        exact ⟨v, hvres⟩
      · intro hall
        exact resolveBusAux_ok_of_all_ok 0 a b hlen hall

/-! ### 证明三件套锚点 -/

/-- 正例锚点：高阻是单位元、全低/全高折叠、未使能驱动器隔离、双总线逐 lane 成功。 -/
theorem tristate_positive :
    resolveModel .HighZ .Low = .ok .Low ∧
    resolveAllModel [.HighZ, .Low, .Low] = .ok .Low ∧
    driverOutputModel { enable := false, drive := .High } = .HighZ ∧
    resolveDriversModel
      [[{ enable := true, drive := .Low }],
       [{ enable := false, drive := .High }]] = .ok [.Low, .HighZ] ∧
    resolveBusModel [.Low, .HighZ] [.Low, .High] = .ok [.Low, .High] ∧
    TriState.fromChar 'z' = some .HighZ := by
  refine ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩

/-- 反例锚点：相反电平冲突、`resolve_all` 首冲突、同值双驱动仍冲突、总线首冲突、高阻无三值原像。 -/
theorem tristate_negative :
    (∃ c, resolveModel .Low .High = .error c ∧
      c = { left := .Low, right := .High }) ∧
    (∃ c, resolveAllModel [.Low, .High] = .error c ∧
      c = { left := .Low, right := .High }) ∧
    (∃ cs, resolveDriversModel
      [[{ enable := true, drive := .Low },
        { enable := true, drive := .Low }]] = .error cs ∧
      cs = [{ lane := 0, drivers := [(0, .Low), (1, .Low)] }]) ∧
    (∃ e, resolveBusModel [.Low, .High] [.High, .High] = .error e ∧
      e = BusError.conflict 0 .Low .High) ∧
    TriState.fromTernary .Unknown = none := by
  refine ⟨⟨{ left := .Low, right := .High }, rfl, rfl⟩,
    ⟨{ left := .Low, right := .High }, rfl, rfl⟩,
    ⟨[{ lane := 0, drivers := [(0, .Low), (1, .Low)] }], rfl, rfl⟩,
    ⟨BusError.conflict 0 .Low .High, rfl, rfl⟩, rfl⟩

/-- 三件套加固定理：六个接口的 refinement 契约合并。 -/
theorem tristate_refines :
    (∀ s, ConversionRefines s) ∧
    (∀ a b, ResolveRefines a b (resolveModel a b)) ∧
    (∀ values, ResolveAllRefines values (resolveAllModel values)) ∧
    (∀ d, DriverOutputRefines d (driverOutputModel d)) ∧
    (∀ lanes, ResolveDriversRefines lanes (resolveDriversModel lanes)) ∧
    (∀ a b, BusResolveRefines a b (resolveBusModel a b)) := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro s
    exact conversion_refines s
  · intro a b
    exact resolve_refines a b
  · intro values
    exact resolveAll_refines values
  · intro d
    exact driverOutput_refines d
  · intro lanes
    exact resolveDrivers_refines lanes
  · intro a b
    exact busResolve_refines a b

-- @proof-triple positive: tristate_positive
-- @proof-triple negative: tristate_negative
-- @proof-triple hardened: tristate_refines

end TriStateRefines
end TritFormal
