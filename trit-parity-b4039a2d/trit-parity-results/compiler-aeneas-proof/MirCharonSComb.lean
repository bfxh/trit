import MirCharonJsonCore

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def SMMono {α : Type} (f : List Nat → Option (α × List Nat)) : Prop :=
  ∀ (cs r extra : List Nat) (a : α), r ≠ [] →
    f (cs ++ r) = some (a, r) →
    f (cs ++ (r ++ extra)) = some (a, r ++ extra)

def SSuffix {α : Type} (f : List Nat → Option (α × List Nat)) : Prop :=
  ∀ (input : List Nat) (a : α) (r : List Nat), f input = some (a, r) →
    ∃ consumed : List Nat, input = consumed ++ r

theorem length_eq_nil_of_append_self (cs r : List Nat) (h : cs ++ r = r) : cs = [] := by
  have hl := congrArg List.length h
  simp only [List.length_append] at hl
  cases cs with
  | nil => rfl
  | cons x xs =>
      simp only [List.length_cons] at hl
      omega

def sPureCJ {α : Type} (a : α) : List Nat → Option (α × List Nat) :=
  fun buf => some (a, buf)

def sBindCJ {α β : Type} (f : List Nat → Option (α × List Nat))
    (g : α → List Nat → Option (β × List Nat)) : List Nat → Option (β × List Nat) :=
  fun buf =>
    match f buf with
    | none => none
    | some (a, r1) => g a r1

def sBoolCJ {α : Type} (b : Bool) (f g : List Nat → Option (α × List Nat)) : List Nat → Option (α × List Nat) :=
  fun buf => match b with | true => f buf | false => g buf

def sFailCJ {α : Type} : List Nat → Option (α × List Nat) :=
  fun _ => none

theorem sPure_SM {α : Type} (a : α) : SMMono (sPureCJ a) := by
  intro cs r extra a' hr_ne h
  simp only [sPureCJ, Option.some.injEq] at h
  obtain ⟨ha, hp⟩ := Prod.mk.inj h
  have hcs : cs = [] := length_eq_nil_of_append_self cs r hp
  rw [ha, hcs, List.nil_append]
  rfl

theorem sPure_S {α : Type} (a : α) : SSuffix (sPureCJ a) := by
  intro input a' r h
  simp only [sPureCJ, Option.some.injEq] at h
  have hp : input = r := (Prod.mk.inj h).2
  exact ⟨[], by simp [hp]⟩

theorem sFail_SM {α : Type} : SMMono (@sFailCJ α) := by
  intro cs r extra a hr_ne h
  simp [sFailCJ] at h

theorem sFail_S {α : Type} : SSuffix (@sFailCJ α) := by
  intro input a r h
  simp [sFailCJ] at h

theorem sBind_SM {α β : Type} (f : List Nat → Option (α × List Nat))
    (g : α → List Nat → Option (β × List Nat))
    (hfM : SMMono f) (hgM : ∀ a, SMMono (g a))
    (hfS : SSuffix f) (hgS : ∀ a, SSuffix (g a)) : SMMono (sBindCJ f g) := by
  intro cs r extra b hr_ne h
  unfold sBindCJ at h ⊢
  cases hfx : f (cs ++ r) with
  | none =>
      rw [hfx] at h
      simp at h
  | some ap =>
      obtain ⟨a, r1⟩ := ap
      simp only [hfx] at h
      obtain ⟨c2, hr1_eq⟩ := hgS a r1 b r h
      have hr1_ne : r1 ≠ [] := by
        intro hr0
        have h1 := congrArg List.length hr1_eq
        rw [hr0] at h1
        simp only [List.length_nil, List.length_append] at h1
        have h2 : r.length = 0 := by omega
        have hr0' : r = [] := by
          cases r with
          | nil => rfl
          | cons x xs => simp at h2
        exact hr_ne hr0'
      have hcr1 : r1 = c2 ++ r := hr1_eq
      obtain ⟨c1, hinput_eq⟩ := hfS (cs ++ r) a r1 hfx
      rw [hcr1] at hinput_eq
      have hcs_eq : cs = c1 ++ c2 := by
        have e1 : cs ++ r = (c1 ++ c2) ++ r := by
          rw [List.append_assoc]
          exact hinput_eq
        exact List.append_cancel_right e1
      have hbuf1 : cs ++ r = c1 ++ r1 := by
        rw [hr1_eq]
        exact hinput_eq
      have hfx2 : f (c1 ++ r1) = some (a, r1) := by
        rw [← hbuf1]
        exact hfx
      have hf_res := hfM c1 r1 extra a hr1_ne hfx2
      have hbuf_eq : cs ++ (r ++ extra) = c1 ++ (r1 ++ extra) := by
        rw [hcs_eq, hr1_eq]
        simp only [List.append_assoc]
      have hg_res := hgM a c2 r extra b hr_ne (by rw [← hr1_eq]; exact h)
      have hbuf2_eq : c2 ++ (r ++ extra) = r1 ++ extra := by
        rw [hr1_eq]
        simp only [List.append_assoc]
      rw [hbuf2_eq] at hg_res
      rw [hbuf_eq, hf_res]
      exact hg_res

theorem sBind_S {α β : Type} (f : List Nat → Option (α × List Nat))
    (g : α → List Nat → Option (β × List Nat))
    (hfS : SSuffix f) (hgS : ∀ a, SSuffix (g a)) : SSuffix (sBindCJ f g) := by
  intro input b r h
  unfold sBindCJ at h
  cases hfx : f input with
  | none =>
      rw [hfx] at h
      simp at h
  | some ap =>
      obtain ⟨a, r1⟩ := ap
      simp only [hfx] at h
      obtain ⟨c1, h1⟩ := hfS input a r1 hfx
      obtain ⟨c2, h2⟩ := hgS a r1 b r h
      refine ⟨c1 ++ c2, ?_⟩
      rw [h1, h2]
      simp only [List.append_assoc]

theorem sBool_SM {α : Type} (b : Bool) (f g : List Nat → Option (α × List Nat))
    (hf : SMMono f) (hg : SMMono g) : SMMono (sBoolCJ b f g) := by
  cases b with
  | true => exact hf
  | false => exact hg

theorem sBool_S {α : Type} (b : Bool) (f g : List Nat → Option (α × List Nat))
    (hf : SSuffix f) (hg : SSuffix g) : SSuffix (sBoolCJ b f g) := by
  cases b with
  | true => exact hf
  | false => exact hg

def sReadM : List Nat → Option (Nat × List Nat) :=
  fun buf =>
    match buf with
    | [] => none
    | b :: rest => some (b, rest)

theorem sRead_SM : SMMono sReadM := by
  intro cs r extra a hr_ne h
  unfold sReadM at h ⊢
  cases cs with
  | nil =>
      simp only [List.nil_append] at h ⊢
      cases r with
      | nil => simp at h
      | cons b rest =>
          simp only [Option.some.injEq] at h
          have hp : rest = b :: rest := (Prod.mk.inj h).2
          have hl := congrArg List.length hp
          simp only [List.length_cons] at hl
          omega
  | cons c cs' =>
      simp only [List.cons_append, Option.some.injEq] at h
      obtain ⟨ha, hp⟩ := Prod.mk.inj h
      have hcs' : cs' = [] := length_eq_nil_of_append_self cs' r hp
      subst hcs'
      subst a
      rfl

theorem sRead_S : SSuffix sReadM := by
  intro input a r h
  unfold sReadM at h
  cases input with
  | nil => simp at h
  | cons b rest =>
      simp only [Option.some.injEq] at h
      obtain ⟨ha, hr⟩ := Prod.mk.inj h
      subst a
      subst r
      exact ⟨[b], by simp⟩

def sPeekM : List Nat → Option (Nat × List Nat) :=
  fun buf =>
    match buf with
    | [] => none
    | b :: _ => some (b, buf)

theorem sPeek_SM : SMMono sPeekM := by
  intro cs r extra a hr_ne h
  unfold sPeekM at h ⊢
  cases cs with
  | nil =>
      simp only [List.nil_append] at h ⊢
      cases hr : r with
      | nil => exact absurd hr hr_ne
      | cons b rest =>
          rw [hr] at h
          simp only [Option.some.injEq] at h
          have ha : b = a := (Prod.mk.inj h).1
          rw [← ha]
          rfl
  | cons c cs' =>
      exfalso
      simp only [List.cons_append, Option.some.injEq] at h
      have hp : c :: (cs' ++ r) = r := (Prod.mk.inj h).2
      have hl := congrArg List.length hp
      simp only [List.length_cons, List.length_append] at hl
      omega

theorem sPeek_S : SSuffix sPeekM := by
  intro input a r h
  unfold sPeekM at h
  cases input with
  | nil => simp at h
  | cons b rest =>
      simp only [Option.some.injEq] at h
      have hp : b :: rest = r := (Prod.mk.inj h).2
      subst r
      exact ⟨[], by simp⟩

def sSkipWsM (fuel : Nat) : List Nat → Option (Unit × List Nat) :=
  fun buf =>
    match fuel with
    | 0 => none
    | n + 1 =>
        match buf with
        | [] => some ((), [])
        | b :: rest =>
            match isWsCJ b with
            | true => sSkipWsM n rest
            | false => some ((), buf)

theorem sSkipWs_S (fuel : Nat) : SSuffix (sSkipWsM fuel) := by
  induction fuel with
  | zero =>
      intro input a r h
      simp [sSkipWsM] at h
  | succ n ih =>
      intro input a r h
      cases input with
      | nil =>
          simp [sSkipWsM] at h
          subst r
          exact ⟨[], by simp⟩
      | cons b rest =>
          cases hws : isWsCJ b with
          | false =>
              simp [sSkipWsM, hws] at h
              subst r
              exact ⟨[], by simp⟩
          | true =>
              simp only [sSkipWsM, hws] at h
              obtain ⟨c, hc⟩ := ih rest a r h
              refine ⟨b :: c, ?_⟩
              simp only [List.cons_append]
              rw [hc]

theorem sSkipWs_SM (fuel : Nat) : SMMono (sSkipWsM fuel) := by
  induction fuel with
  | zero =>
      intro cs r extra a hr_ne h
      simp [sSkipWsM] at h
  | succ n ih =>
      intro cs r extra a hr_ne h
      cases cs with
      | nil =>
          simp only [List.nil_append] at h ⊢
          cases hr : r with
          | nil => exact absurd hr hr_ne
          | cons b rest =>
              rw [hr] at h
              simp only [List.cons_append, sSkipWsM] at h ⊢
              cases hws : isWsCJ b with
              | false =>
                  simp only [hws]
              | true =>
                  exfalso
                  simp only [hws] at h
                  obtain ⟨c0, hc0⟩ := sSkipWs_S n rest a (b :: rest) h
                  have hl := congrArg List.length hc0
                  simp only [List.length_append, List.length_cons] at hl
                  omega
      | cons c cs' =>
          have e1 : (c :: cs') ++ r = c :: (cs' ++ r) := by simp only [List.cons_append]
          have e2 : (c :: cs') ++ (r ++ extra) = c :: (cs' ++ (r ++ extra)) := by simp only [List.cons_append]
          rw [e1] at h
          rw [e2]
          simp only [sSkipWsM] at h ⊢
          cases hws : isWsCJ c with
          | false =>
              exfalso
              simp only [hws, Option.some.injEq] at h
              have hp : (c :: (cs' ++ r) : List Nat) = r := (Prod.mk.inj h).2
              have hl := congrArg List.length hp
              simp only [List.length_cons, List.length_append] at hl
              omega
          | true =>
              simp only [hws] at h ⊢
              exact ih cs' r extra a hr_ne h

def sLitLoop (lit : List Nat) (buf : List Nat) : Option (List Nat) :=
  match lit with
  | [] => some buf
  | b :: bs =>
      match buf with
      | [] => none
      | c :: rest =>
          match Nat.beq b c with
          | true => sLitLoop bs rest
          | false => none

theorem sLitLoop_S (lit : List Nat) :
    ∀ (input r : List Nat), sLitLoop lit input = some r → ∃ c, input = c ++ r := by
  induction lit with
  | nil =>
      intro input r h
      simp only [sLitLoop, Option.some.injEq] at h
      subst r
      exact ⟨[], by simp⟩
  | cons b bs ih =>
      intro input r h
      cases input with
      | nil => simp [sLitLoop] at h
      | cons c rest =>
          cases hbc : Nat.beq b c with
          | false =>
              simp [sLitLoop, hbc] at h
          | true =>
              simp only [sLitLoop, hbc] at h
              obtain ⟨c0, hc0⟩ := ih rest r h
              refine ⟨c :: c0, ?_⟩
              simp only [List.cons_append]
              rw [hc0]

theorem sLitLoop_len (lit : List Nat) :
    ∀ (input r : List Nat), sLitLoop lit input = some r → input.length = lit.length + r.length := by
  induction lit with
  | nil =>
      intro input r h
      simp only [sLitLoop, Option.some.injEq] at h
      subst r
      simp
  | cons b bs ih =>
      intro input r h
      cases input with
      | nil => simp [sLitLoop] at h
      | cons c rest =>
          cases hbc : Nat.beq b c with
          | false => simp [sLitLoop, hbc] at h
          | true =>
              simp only [sLitLoop, hbc] at h
              have hl := ih rest r h
              simp only [List.length_cons, List.length_nil] at hl ⊢
              omega

theorem sLitLoop_M (lit : List Nat) :
    ∀ (cs r extra : List Nat), sLitLoop lit (cs ++ r) = some r →
      sLitLoop lit (cs ++ (r ++ extra)) = some (r ++ extra) := by
  induction lit with
  | nil =>
      intro cs r extra h
      simp only [sLitLoop, Option.some.injEq] at h ⊢
      have hcs : cs = [] := length_eq_nil_of_append_self cs r h
      subst hcs
      simp only [List.nil_append]
  | cons b bs ih =>
      intro cs r extra h
      cases cs with
      | nil =>
          exfalso
          simp only [List.nil_append] at h
          have hl := sLitLoop_len (b :: bs) r r h
          simp only [List.length_cons, List.length_nil] at hl
          omega
      | cons c cs' =>
          simp only [List.cons_append] at h ⊢
          cases hbc : Nat.beq b c with
          | false =>
              simp [sLitLoop, hbc] at h
          | true =>
              simp only [sLitLoop, hbc] at h
              have ihres := ih cs' r extra h
              simp only [sLitLoop, hbc]
              simpa only [List.append_assoc] using ihres

def sExpectLitOnlyM (lit : List Nat) : List Nat → Option (Unit × List Nat) :=
  fun buf =>
    match sLitLoop lit buf with
    | none => none
    | some r1 => some ((), r1)

theorem sExpectLitOnly_SM (lit : List Nat) : SMMono (sExpectLitOnlyM lit) := by
  intro cs r extra a hr_ne h
  unfold sExpectLitOnlyM at h ⊢
  cases hs : sLitLoop lit (cs ++ r) with
  | none =>
      rw [hs] at h
      simp at h
  | some p1 =>
      simp only [hs, Option.some.injEq] at h
      have hp : p1 = r := (Prod.mk.inj h).2
      subst hp
      have hs2 := sLitLoop_M lit cs p1 extra hs
      rw [hs2]

theorem sExpectLitOnly_S (lit : List Nat) : SSuffix (sExpectLitOnlyM lit) := by
  intro input a r h
  unfold sExpectLitOnlyM at h
  cases hs : sLitLoop lit input with
  | none =>
      rw [hs] at h
      simp at h
  | some p1 =>
      simp only [hs, Option.some.injEq] at h
      have hp : p1 = r := (Prod.mk.inj h).2
      subst r
      obtain ⟨c, hc⟩ := sLitLoop_S lit input p1 hs
      exact ⟨c, hc⟩

def sExpectLitM (lit : List Nat) (fuel : Nat) : List Nat → Option (Unit × List Nat) :=
  sBindCJ (sSkipWsM fuel) (fun _ => sExpectLitOnlyM lit)

theorem sExpectLit_SM (lit : List Nat) (fuel : Nat) : SMMono (sExpectLitM lit fuel) :=
  sBind_SM (sSkipWsM fuel) (fun _ => sExpectLitOnlyM lit)
    (sSkipWs_SM fuel) (fun _ => sExpectLitOnly_SM lit)
    (sSkipWs_S fuel) (fun _ => sExpectLitOnly_S lit)

theorem sExpectLit_S (lit : List Nat) (fuel : Nat) : SSuffix (sExpectLitM lit fuel) :=
  sBind_S (sSkipWsM fuel) (fun _ => sExpectLitOnlyM lit)
    (sSkipWs_S fuel) (fun _ => sExpectLitOnly_S lit)

theorem sPure_Mp {α : Type} (a : α) : SMMono (sPureCJ a) := sPure_SM a
theorem sPure_Sp {α : Type} (a : α) : SSuffix (sPureCJ a) := sPure_S a
theorem sBind_Mp {α β : Type} {f : List Nat → Option (α × List Nat)}
    {g : α → List Nat → Option (β × List Nat)}
    (hfM : SMMono f) (hgM : ∀ a, SMMono (g a))
    (hfS : SSuffix f) (hgS : ∀ a, SSuffix (g a)) : SMMono (sBindCJ f g) :=
  sBind_SM f g hfM hgM hfS hgS
theorem sBind_Sp {α β : Type} {f : List Nat → Option (α × List Nat)}
    {g : α → List Nat → Option (β × List Nat)}
    (hfS : SSuffix f) (hgS : ∀ a, SSuffix (g a)) : SSuffix (sBindCJ f g) :=
  sBind_S f g hfS hgS
theorem sBool_Mp {α : Type} {b : Bool} {f g : List Nat → Option (α × List Nat)}
    (hf : SMMono f) (hg : SMMono g) : SMMono (sBoolCJ b f g) :=
  sBool_SM b f g hf hg
theorem sBool_Sp {α : Type} {b : Bool} {f g : List Nat → Option (α × List Nat)}
    (hf : SSuffix f) (hg : SSuffix g) : SSuffix (sBoolCJ b f g) :=
  sBool_S b f g hf hg
theorem sSkipWs_Mp (fuel : Nat) : SMMono (sSkipWsM fuel) := sSkipWs_SM fuel
theorem sSkipWs_Sp (fuel : Nat) : SSuffix (sSkipWsM fuel) := sSkipWs_S fuel
theorem sLit_Mp (lit : List Nat) (fuel : Nat) : SMMono (sExpectLitM lit fuel) := sExpectLit_SM lit fuel
theorem sLit_Sp (lit : List Nat) (fuel : Nat) : SSuffix (sExpectLitM lit fuel) := sExpectLit_S lit fuel

theorem sPure_run {α : Type} {a : α} {buf : List Nat} : sPureCJ a buf = some (a, buf) := rfl

theorem sBind_run {α β : Type} {f : List Nat → Option (α × List Nat)}
    {g : α → List Nat → Option (β × List Nat)} {buf : List Nat} {a : α} {r1 : List Nat}
    {b : β} {r2 : List Nat}
    (hf : f buf = some (a, r1)) (hg : g a r1 = some (b, r2)) : sBindCJ f g buf = some (b, r2) := by
  unfold sBindCJ
  rw [hf]
  exact hg

theorem sBool_true_run {α : Type} {b : Bool} {f g : List Nat → Option (α × List Nat)}
    {buf : List Nat} {r : α × List Nat}
    (hb : b = true) (hf : f buf = some r) : sBoolCJ b f g buf = some r := by
  unfold sBoolCJ
  rw [hb]
  exact hf

theorem sBool_false_run {α : Type} {b : Bool} {f g : List Nat → Option (α × List Nat)}
    {buf : List Nat} {r : α × List Nat}
    (hb : b = false) (hf : g buf = some r) : sBoolCJ b f g buf = some r := by
  unfold sBoolCJ
  rw [hb]
  exact hf

theorem SMMono_lift_cons {α : Type} {p : List Nat → Option (α × List Nat)}
    (hm : SMMono p) (cs : List Nat) (look : Nat) (a : α)
    (h0 : p (cs ++ [look]) = some (a, [look])) :
    ∀ extra : List Nat, p (cs ++ look :: extra) = some (a, look :: extra) := by
  intro extra
  have h := hm cs [look] extra a (by simp) h0
  simpa only [List.singleton_append] using h

end MirAlloc
