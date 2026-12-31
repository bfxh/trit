import MirAllocStdHookA

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def SRel (ss : StdChain.SState) (ms : MState) : Prop :=
  ss.live = ms.live ∧ ss.nextPtr = ms.nextPtr ∧ ss.allocLog = ms.allocLog ∧ ss.freeLog = ms.freeLog

def MBookEq (m1 m2 : MState) : Prop :=
  m1.live = m2.live ∧ m1.nextPtr = m2.nextPtr ∧ m1.allocLog = m2.allocLog ∧ m1.freeLog = m2.freeLog

theorem srel_of_mBookEq {ss : StdChain.SState} {m1 m2 : MState} (hrel : SRel ss m1) (hmb : MBookEq m1 m2) : SRel ss m2 :=
  ⟨hrel.1.trans hmb.1, hrel.2.1.trans hmb.2.1, hrel.2.2.1.trans hmb.2.2.1, hrel.2.2.2.trans hmb.2.2.2⟩

theorem applyStore_mBookEq (s : MState) (locs : List (Nat × MVal)) (p : PPlace) (nv : MVal)
    (l : List (Nat × MVal)) (s' : MState) (h : applyStore s locs p nv = some (l, s')) : MBookEq s s' := by
  cases s' with
  | mk ms' ls' nps' als' fls' =>
      unfold applyStore storeAtRef at h
      repeat' first | split at h
      all_goals simp_all [MBookEq]

theorem storeAtRef_mBookEq (s : MState) (locs : List (Nat × MVal)) (r : PRef) (nv : MVal)
    (l : List (Nat × MVal)) (s' : MState) (h : storeAtRef s locs r nv = some (l, s')) : MBookEq s s' := by
  cases s' with
  | mk ms' ls' nps' als' fls' =>
      unfold storeAtRef at h
      repeat' first | split at h
      all_goals simp_all [MBookEq]

structure SAcc where
  ss : StdChain.SState
  tr : List (Nat × List StdChain.SVal)

def accInv (acc : SAcc) (ms : MState) (c0 : List (Nat × List StdChain.SVal)) : Prop :=
  SRel acc.ss ms ∧ acc.ss.calls = c0 ++ acc.tr

def allocAcc (acc : SAcc) (sz al : Nat) : SAcc :=
  { ss := stdSProgAlloc acc.ss sz al, tr := acc.tr ++ [(7, []), (10, [StdChain.SVal.u sz, StdChain.SVal.u al])] }

def deallocAcc (acc : SAcc) (p sz al : Nat) : SAcc :=
  { ss := stdSProgDealloc acc.ss p sz al, tr := acc.tr ++ [(20, [StdChain.SVal.ptr p, StdChain.SVal.u sz, StdChain.SVal.u al])] }

theorem allocAcc_inv {acc : SAcc} {ms : MState} {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc ms c0) (sz al : Nat) :
    accInv (allocAcc acc sz al) (mallocBlock ms sz al).2 c0 := by
  obtain ⟨hrel, hcalls⟩ := hinv
  obtain ⟨hl, hn, ha, hfl, hc⟩ := stdSProgAlloc_book acc.ss sz al
  obtain ⟨rhl, rhn, rha, rhf⟩ := hrel
  constructor
  · show SRel (stdSProgAlloc acc.ss sz al) (mallocBlock ms sz al).2
    unfold SRel
    refine ⟨?_, ?_, ?_, ?_⟩
    · rw [hl, rhl, rhn]; rfl
    · rw [hn, rhn]; rfl
    · rw [ha, rha, rhn]; rfl
    · rw [hfl, rhf]; rfl
  · show (stdSProgAlloc acc.ss sz al).calls = c0 ++ (acc.tr ++ [(7, []), (10, [StdChain.SVal.u sz, StdChain.SVal.u al])])
    rw [hc, hcalls, List.append_assoc]

theorem deallocAcc_inv_zero {acc : SAcc} {ms : MState} {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc ms c0)
    (base al : Nat) :
    accInv (deallocAcc acc base 0 al) ms c0 := by
  obtain ⟨hrel, hcalls⟩ := hinv
  obtain ⟨hn, ha, hc, hz, -⟩ := stdSProgDealloc_book acc.ss base 0 al
  obtain ⟨hl0, hf0⟩ := hz rfl
  obtain ⟨rhl, rhn, rha, rhf⟩ := hrel
  constructor
  · show SRel (stdSProgDealloc acc.ss base 0 al) ms
    unfold SRel
    exact ⟨hl0.trans rhl, hn.trans rhn, ha.trans rha, hf0.trans rhf⟩
  · show (stdSProgDealloc acc.ss base 0 al).calls = c0 ++ (acc.tr ++ [(20, [StdChain.SVal.ptr base, StdChain.SVal.u 0, StdChain.SVal.u al])])
    rw [hc, hcalls, List.append_assoc]

theorem mBookEq_refl (m : MState) : MBookEq m m := ⟨rfl, rfl, rfl, rfl⟩

theorem deallocAcc_inv_free {acc : SAcc} {ms s' : MState} {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc ms c0)
    (base byteSize : Nat) (hsz : byteSize ≠ 0) (hfb : freeBlock ms base byteSize = some s') :
    accInv (deallocAcc acc base byteSize 8) s' c0 := by
  obtain ⟨hrel, hcalls⟩ := hinv
  obtain ⟨hn, ha, hc, -, hne⟩ := stdSProgDealloc_book acc.ss base byteSize 8
  obtain ⟨hl1, hf1⟩ := hne hsz
  by_cases hpl : (!pairInLive ms.live base byteSize) = true
  · simp [freeBlock, hsz, hpl] at hfb
  · simp [freeBlock, hsz, hpl] at hfb
    subst s'
    obtain ⟨rhl, rhn, rha, rhf⟩ := hrel
    constructor
    · show SRel (stdSProgDealloc acc.ss base byteSize 8) _
      unfold SRel
      exact ⟨by rw [hl1, rhl], by rw [hn, rhn], by rw [ha, rha], by rw [hf1, rhf]⟩
    · show (stdSProgDealloc acc.ss base byteSize 8).calls = c0 ++ (acc.tr ++ [(20, [StdChain.SVal.ptr base, StdChain.SVal.u byteSize, StdChain.SVal.u 8])])
      rw [hc, hcalls, List.append_assoc]

def dropResState (r : DropRes) : MState :=
  match r with
  | .dOk _ s => s
  | .dUb _ s => s

def stResState (r : StRes) : MState :=
  match r with
  | .sOk _ s _ => s
  | .sUb _ s => s

def freeOneAcc (s : MState) (tv : MVal) (acc : SAcc) : SAcc :=
  match vecPtrCap tv with
  | some (base, cap) =>
      if cap = 0 then acc
      else
        match freeBlock s base (cap * 8) with
        | none => acc
        | some _ => deallocAcc acc base (cap * 8) 8
  | none => acc

theorem freeOneAcc_inv {s : MState} {tv : MVal} {acc : SAcc} {c0 : List (Nat × List StdChain.SVal)}
    (hinv : accInv acc s c0) :
    accInv (freeOneAcc s tv acc) (match freeVecVal s tv with | some s1 => s1 | none => s) c0 := by
  simp only [freeOneAcc, freeVecVal]
  cases hvc : vecPtrCap tv with
  | none => simpa using hinv
  | some bc =>
      cases bc with
      | mk base cap =>
          by_cases hcap : cap = 0
          · simp only [hcap, ↓reduceIte]
            exact hinv
          · simp only [hcap, ↓reduceIte]
            cases hfb : freeBlock s base (cap * 8) with
            | none => simpa using hinv
            | some s' =>
                have hsz : cap * 8 ≠ 0 := by omega
                exact deallocAcc_inv_free hinv base (cap * 8) hsz hfb

def dropAccStep (s : MState) (dk : DropKind) (v : MVal) (acc : SAcc) : SAcc :=
  match dk with
  | .dkOptVec =>
      match v with
      | .opt none => acc
      | .opt (some tv) => freeOneAcc s tv acc
      | _ => acc
  | .dkVec => freeOneAcc s v acc

def dualDoDrop (s : MState) (locs : List (Nat × MVal)) (dk : DropKind) (p : PPlace) (acc : SAcc) : DropRes × SAcc :=
  (doDrop s locs dk p,
    match readPlace s locs p with
    | none => acc
    | some v => dropAccStep s dk v acc)

theorem dropResState_free_vec (s : MState) (locs : List (Nat × MVal)) (p : PPlace) (tv : MVal) :
    MBookEq (match freeVecVal s tv with | some s1 => s1 | none => s)
      (dropResState (match vecPtrCap tv with
        | none => DropRes.dUb UB_DROP_BADVAL s
        | some _ =>
          match freeVecVal s tv with
          | none => .dUb UB_FREE_INVALID s
          | some s1 =>
            match applyStore s1 locs p .undef with
            | some (l', s') => .dOk l' s'
            | none => .dUb UB_DROP_BADVAL s1)) := by
  cases hvc : vecPtrCap tv with
  | none =>
      have hfv : freeVecVal s tv = none := by simp [freeVecVal, hvc]
      try simp only [hvc, hfv, dropResState]
      try dsimp only
      exact mBookEq_refl s
  | some bc =>
      cases hfv : freeVecVal s tv with
      | none =>
          try simp only [hvc, hfv, dropResState]
          try dsimp only
          exact mBookEq_refl s
      | some s1 =>
          cases has : applyStore s1 locs p .undef with
          | none =>
              try simp only [hvc, hfv, has, dropResState]
              try dsimp only
              exact mBookEq_refl s1
          | some pair =>
              cases pair with
              | mk l' s' =>
                  try simp only [hvc, hfv, has, dropResState]
                  try dsimp only
                  exact applyStore_mBookEq s1 locs p .undef l' s' has

theorem dualDoDrop_inv {s : MState} {locs : List (Nat × MVal)} {dk : DropKind} {p : PPlace} {acc : SAcc}
    {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc s c0) :
    accInv (dualDoDrop s locs dk p acc).2 (dropResState (dualDoDrop s locs dk p acc).1) c0 := by
  have hdr : (dualDoDrop s locs dk p acc).1 = doDrop s locs dk p := rfl
  rw [hdr]
  have hacc : (dualDoDrop s locs dk p acc).2 = (match readPlace s locs p with | none => acc | some v => dropAccStep s dk v acc) := rfl
  rw [hacc]
  simp only [doDrop]
  cases hrp : readPlace s locs p with
  | none =>
      try simp only [hrp, dropResState]
      try dsimp only
      exact hinv
  | some v =>
      try simp only [hrp]
      try dsimp only [dropResState]
      cases dk with
      | dkOptVec =>
          cases v with
          | opt o =>
              cases o with
              | none =>
                  try simp only [dropAccStep]
                  try dsimp only [dropResState]
                  cases has : applyStore s locs p .undef with
                  | none =>
                      try simp only [has, dropResState]
                      try dsimp only
                      exact hinv
                  | some pair =>
                      cases pair with
                      | mk l' s' =>
                          try simp only [has, dropResState]
                          try dsimp only
                          have hmb := applyStore_mBookEq s locs p .undef l' s' has
                          exact ⟨srel_of_mBookEq hinv.1 hmb, hinv.2⟩
              | some tv =>
                  try simp only [dropAccStep]
                  try dsimp only [dropResState]
                  have hfo := freeOneAcc_inv (s := s) (tv := tv) (acc := acc) (c0 := c0) hinv
                  have hmb := dropResState_free_vec s locs p tv
                  obtain ⟨b1, b2, b3, b4⟩ := hmb
                  obtain ⟨srel, hcs⟩ := hfo
                  exact ⟨⟨srel.1.trans b1, srel.2.1.trans b2, srel.2.2.1.trans b3, srel.2.2.2.trans b4⟩, hcs⟩
          | _ =>
              try simp only [dropAccStep]
              exact hinv
      | dkVec =>
          try simp only [dropAccStep]
          try dsimp only [dropResState]
          have hfo := freeOneAcc_inv (s := s) (tv := v) (acc := acc) (c0 := c0) hinv
          have hmb := dropResState_free_vec s locs p v
          obtain ⟨b1, b2, b3, b4⟩ := hmb
          obtain ⟨srel, hcs⟩ := hfo
          exact ⟨⟨srel.1.trans b1, srel.2.1.trans b2, srel.2.2.1.trans b3, srel.2.2.2.trans b4⟩, hcs⟩

end MirAlloc
