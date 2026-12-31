import MirAllocStdSRelA

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def callResState (r : CallRes) : MState :=
  match r with
  | .cOk _ _ s => s
  | .cPan _ _ _ s => s
  | .cUb _ s => s
  | .cTerm _ s => s

def growInfoOf (rv : MVal) : Option (PRef × Nat) :=
  match rv with
  | .prod [inner, _marker] =>
      match inner with
      | .prod [ptrV, capV, _al] =>
          match ptrV, capV with
          | .ptr pr, .u capW => some (pr, capW.toNat)
          | _, _ => none
      | _ => none
  | _ => none

def growOneCallG (locs : List (Nat × MVal)) (s : MState) (r : PRef) : CallRes :=
  match readAtRef s locs r with
  | none => .cUb UB_BADVAL s
  | some rv =>
      match growInfoOf rv with
      | none => .cUb UB_BADVAL s
      | some (pr, cap) =>
          let oldBase := pr.baseAddr
          let newCap := growOneCap cap
          if newCap > MAX_CAP_U64 then .cPan PC_CAP_OVERFLOW [] [] s
          else
            let newSize := newCap * 8
            let (newBase, sa) := mallocBlock s newSize 8
            match copyWordsMem s.mem newBase oldBase cap with
            | none => .cUb UB_BADVAL s
            | some cp =>
                let sb : MState := { sa with mem := cp ++ sa.mem }
                let scOpt : Option MState := if cap > 0 then freeBlock sb oldBase (cap * 8) else some sb
                match scOpt with
                | none => .cUb UB_FREE_INVALID sb
                | some sc =>
                    match updateMValPath rv [.field 0, .field 0] (.ptr ⟨newBase, [], false⟩) with
                    | none => .cUb UB_BADVAL sc
                    | some nv1 =>
                        match updateMValPath nv1 [.field 0, .field 1] (.u (BitVec.ofNat 64 newCap)) with
                        | none => .cUb UB_BADVAL sc
                        | some nv2 =>
                            match storeAtRef sc locs r nv2 with
                            | none => .cUb UB_BADVAL sc
                            | some (locs2, s2) => .cOk (.prod []) locs2 s2

theorem growOneCall_eq_g (locs : List (Nat × MVal)) (s : MState) (r : PRef) :
    growOneCall locs s r = growOneCallG locs s r := by
  unfold growOneCall growOneCallG
  cases hra : readAtRef s locs r with
  | none => rfl
  | some rv =>
      simp only [hra]
      cases hg : growInfoOf rv with
      | none =>
          try simp only [hg]
          unfold growInfoOf at hg
          repeat' first | split at hg
          all_goals simp_all [growOneCall]
      | some pc =>
          cases pc with
          | mk pr cap =>
              try simp only [hg]
              unfold growInfoOf at hg
              repeat' first | split at hg
              all_goals (try simp_all [growOneCall]) <;> exact Eq.refl _

theorem deallocAcc_inv_of_free {acc : SAcc} {ms s' : MState} {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc ms c0)
    (base byteSize : Nat) (hfb : freeBlock ms base byteSize = some s') :
    accInv (deallocAcc acc base byteSize 8) s' c0 := by
  by_cases hsz : byteSize = 0
  · subst byteSize
    have hms : s' = ms := by simp [freeBlock] at hfb; exact hfb.symm
    subst s'
    exact deallocAcc_inv_zero hinv base 8
  · exact deallocAcc_inv_free hinv base byteSize hsz hfb

def afterAllocAcc (cap oldBase : Nat) (sb : MState) (acc1 : SAcc) : SAcc :=
  match freeBlock sb oldBase (cap * 8) with
  | none => acc1
  | some _ => deallocAcc acc1 oldBase (cap * 8) 8

theorem scOpt_eq_freeBlock (sb : MState) (oldBase cap : Nat) :
    (if cap > 0 then freeBlock sb oldBase (cap * 8) else some sb) = freeBlock sb oldBase (cap * 8) := by
  by_cases hcap : cap = 0
  · subst cap
    simp [freeBlock]
  · have hgt : cap > 0 := by omega
    simp [hgt]

theorem afterAllocAcc_inv {acc1 : SAcc} {sb : MState} {c0 : List (Nat × List StdChain.SVal)} (h1 : accInv acc1 sb c0)
    (cap oldBase : Nat) :
    accInv (afterAllocAcc cap oldBase sb acc1)
      (match (if cap > 0 then freeBlock sb oldBase (cap * 8) else some sb) with | some sc => sc | none => sb) c0 := by
  try simp only [afterAllocAcc, scOpt_eq_freeBlock]
  cases hfb : freeBlock sb oldBase (cap * 8) with
  | none =>
      try simp only [hfb]
      try dsimp only
      exact h1
  | some sc =>
      try simp only [hfb]
      try dsimp only
      exact deallocAcc_inv_of_free h1 oldBase (cap * 8) hfb

def growOneAccG (locs : List (Nat × MVal)) (s : MState) (r : PRef) (acc : SAcc) : SAcc :=
  match readAtRef s locs r with
  | none => acc
  | some rv =>
      match growInfoOf rv with
      | none => acc
      | some (pr, cap) =>
          let newCap := growOneCap cap
          if newCap > MAX_CAP_U64 then acc
          else
            let newSize := newCap * 8
            let (newBase, sa) := mallocBlock s newSize 8
            match copyWordsMem s.mem newBase pr.baseAddr cap with
            | none => acc
            | some cp =>
                let sb : MState := { sa with mem := cp ++ sa.mem }
                afterAllocAcc cap pr.baseAddr sb (allocAcc acc newSize 8)

theorem afterAlloc_to_callState_mbEq (rv : MVal) (locs : List (Nat × MVal)) (r : PRef) (newBase newCap : Nat) (sb : MState) (scOpt : Option MState) :
    MBookEq (match scOpt with | some sc => sc | none => sb)
      (callResState (match scOpt with
        | none => CallRes.cUb UB_FREE_INVALID sb
        | some sc =>
          match updateMValPath rv [.field 0, .field 0] (.ptr ⟨newBase, [], false⟩) with
          | none => .cUb UB_BADVAL sc
          | some nv1 =>
              match updateMValPath nv1 [.field 0, .field 1] (.u (BitVec.ofNat 64 newCap)) with
              | none => .cUb UB_BADVAL sc
              | some nv2 =>
                  match storeAtRef sc locs r nv2 with
                  | none => .cUb UB_BADVAL sc
                  | some (locs2, s2) => .cOk (.prod []) locs2 s2)) := by
  cases hsc : scOpt with
  | none =>
      try simp only [hsc]
      try dsimp only [callResState]
      exact mBookEq_refl sb
  | some sc =>
      try simp only [hsc]
      try dsimp only
      cases hu1 : updateMValPath rv [.field 0, .field 0] (.ptr ⟨newBase, [], false⟩) with
      | none =>
          try simp only [hu1]
          try dsimp only [callResState]
          exact mBookEq_refl sc
      | some nv1 =>
          try simp only [hu1]
          try dsimp only
          cases hu2 : updateMValPath nv1 [.field 0, .field 1] (.u (BitVec.ofNat 64 newCap)) with
          | none =>
              try simp only [hu2]
              try dsimp only [callResState]
              exact mBookEq_refl sc
          | some nv2 =>
              try simp only [hu2]
              try dsimp only
              cases hst : storeAtRef sc locs r nv2 with
              | none =>
                  try simp only [hst]
                  try dsimp only [callResState]
                  exact mBookEq_refl sc
              | some pair =>
                  cases pair with
                  | mk locs2 s2 =>
                      try simp only [hst]
                      try dsimp only [callResState]
                      exact storeAtRef_mBookEq sc locs r nv2 locs2 s2 hst

theorem growOneAccG_inv {locs : List (Nat × MVal)} {s : MState} {r : PRef} {acc : SAcc}
    {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc s c0) :
    accInv (growOneAccG locs s r acc) (callResState (growOneCallG locs s r)) c0 := by
  unfold growOneAccG growOneCallG
  cases hra : readAtRef s locs r with
  | none =>
      try simp only [hra]
      exact hinv
  | some rv =>
      try simp only [hra]
      cases hg : growInfoOf rv with
      | none =>
          try simp only [hg]
          exact hinv
      | some prcap =>
          cases prcap with
          | mk pr cap =>
              try simp only [hg]
              by_cases hmax : growOneCap cap > MAX_CAP_U64
              · try simp only [hmax, ↓reduceIte, callResState]
                exact hinv
              · try simp only [hmax, ↓reduceIte]
                cases hmb : mallocBlock s (growOneCap cap * 8) 8 with
                | mk newBase sa =>
                    try simp only [hmb]
                    cases hcw : copyWordsMem s.mem newBase pr.baseAddr cap with
                    | none =>
                        try simp only [hcw, callResState]
                        exact hinv
                    | some cp =>
                        try simp only [hcw]
                        have ha1 : accInv (allocAcc acc (growOneCap cap * 8) 8) (mallocBlock s (growOneCap cap * 8) 8).2 c0 := allocAcc_inv hinv _ 8
                        have hsa : sa = (mallocBlock s (growOneCap cap * 8) 8).2 := (congrArg Prod.snd hmb).symm
                        rw [← hsa] at ha1
                        have h1sb : accInv (allocAcc acc (growOneCap cap * 8) 8) { sa with mem := cp ++ sa.mem } c0 :=
                          ⟨srel_of_mBookEq ha1.1 ⟨rfl, rfl, rfl, rfl⟩, ha1.2⟩
                        have haa := afterAllocAcc_inv h1sb cap pr.baseAddr
                        have hmbq := afterAlloc_to_callState_mbEq rv locs r newBase (growOneCap cap)
                          { sa with mem := cp ++ sa.mem } (if cap > 0 then freeBlock { sa with mem := cp ++ sa.mem } pr.baseAddr (cap * 8) else some { sa with mem := cp ++ sa.mem })
                        have hgoal_s : SRel (afterAllocAcc cap pr.baseAddr { sa with mem := cp ++ sa.mem } (allocAcc acc (growOneCap cap * 8) 8)).ss
                            (callResState (match (if cap > 0 then freeBlock { sa with mem := cp ++ sa.mem } pr.baseAddr (cap * 8) else some { sa with mem := cp ++ sa.mem }) with
                              | none => CallRes.cUb UB_FREE_INVALID { sa with mem := cp ++ sa.mem }
                              | some sc =>
                                match updateMValPath rv [.field 0, .field 0] (.ptr ⟨newBase, [], false⟩) with
                                | none => CallRes.cUb UB_BADVAL sc
                                | some nv1 =>
                                  match updateMValPath nv1 [.field 0, .field 1] (.u (BitVec.ofNat 64 (growOneCap cap))) with
                                  | none => CallRes.cUb UB_BADVAL sc
                                  | some nv2 =>
                                    match storeAtRef sc locs r nv2 with
                                    | none => CallRes.cUb UB_BADVAL sc
                                    | some (locs2, s2) => CallRes.cOk (.prod []) locs2 s2)) :=
                          srel_of_mBookEq haa.1 hmbq
                        have hfinal : accInv (afterAllocAcc cap pr.baseAddr { sa with mem := cp ++ sa.mem } (allocAcc acc (growOneCap cap * 8) 8))
                            (callResState (match (if cap > 0 then freeBlock { sa with mem := cp ++ sa.mem } pr.baseAddr (cap * 8) else some { sa with mem := cp ++ sa.mem }) with
                              | none => CallRes.cUb UB_FREE_INVALID { sa with mem := cp ++ sa.mem }
                              | some sc =>
                                match updateMValPath rv [.field 0, .field 0] (.ptr ⟨newBase, [], false⟩) with
                                | none => CallRes.cUb UB_BADVAL sc
                                | some nv1 =>
                                  match updateMValPath nv1 [.field 0, .field 1] (.u (BitVec.ofNat 64 (growOneCap cap))) with
                                  | none => CallRes.cUb UB_BADVAL sc
                                  | some nv2 =>
                                    match storeAtRef sc locs r nv2 with
                                    | none => CallRes.cUb UB_BADVAL sc
                                    | some (locs2, s2) => CallRes.cOk (.prod []) locs2 s2)) c0 := ⟨hgoal_s, haa.2⟩
                        try simp only [hcw] at hfinal ⊢
                        try simp only [hmax, ↓reduceIte] at hfinal ⊢
                        try simp only [callResState] at hfinal ⊢
                        exact hfinal

def rustAllocInfo (vals : List MVal) : Option (W × W) :=
  match vals with
  | [.u szW, .u alW] => some (szW, alW)
  | _ => none

def rustAllocCallG (locs : List (Nat × MVal)) (s : MState) (vals : List MVal) : CallRes :=
  match rustAllocInfo vals with
  | some (szW, alW) =>
      let sz := szW.toNat
      let al := alW.toNat
      if sz = 0 || al = 0 || sz % al != 0 || (al &&& (al - 1)) != 0 || sz > MAX_LAYOUT_SZ then .cUb UB_ALLOC_LAYOUT s
      else
        let b := alignUp s.nextPtr al
        if b + sz ≥ 18446744073709551616 then .cUb UB_ALLOC_LAYOUT s
        else
          let (_b2, s2) := mallocBlock s sz al
          .cOk (.ptr ⟨b, [], false⟩) locs s2
  | none => .cUb UB_ALLOC_LAYOUT s

def rustAllocAccG (s : MState) (vals : List MVal) (acc : SAcc) : SAcc :=
  match rustAllocInfo vals with
  | some (szW, alW) =>
      let sz := szW.toNat
      let al := alW.toNat
      if sz = 0 || al = 0 || sz % al != 0 || (al &&& (al - 1)) != 0 || sz > MAX_LAYOUT_SZ then acc
      else
        let b := alignUp s.nextPtr al
        if b + sz ≥ 18446744073709551616 then acc else allocAcc acc sz al
  | none => acc

def growPtrInfo (vals : List MVal) : Option PRef :=
  match vals with
  | [.ptr r] => some r
  | _ => none

def evalNonFnCallG (ck : CallKindA) (vals : List MVal) (locs : List (Nat × MVal)) (s : MState) : CallRes :=
  match ck with
  | .ctRustAlloc => rustAllocCallG locs s vals
  | .ctGrowOne =>
      match growPtrInfo vals with
      | some r => growOneCallG locs s r
      | none => .cUb UB_BADVAL s
  | _ => evalNonFnCall ck vals locs s

theorem evalNonFnCall_ctRustAlloc_eq_g (locs s vals) :
    evalNonFnCall CallKindA.ctRustAlloc vals locs s = rustAllocCallG locs s vals := by
  unfold evalNonFnCall rustAllocCallG
  cases hr : rustAllocInfo vals with
  | none =>
      try simp only [hr]
      unfold rustAllocInfo at hr
      repeat' first | split at hr
      all_goals (try simp_all [evalNonFnCall, growOneCall_eq_g]) <;> exact Eq.refl _
  | some wp =>
      cases wp with
      | mk szW alW =>
          try simp only [hr]
          unfold rustAllocInfo at hr
          repeat' first | split at hr
          all_goals (try simp_all [evalNonFnCall, growOneCall_eq_g]) <;> exact Eq.refl _

theorem evalNonFnCall_ctGrowOne_eq_g (locs s vals) :
    evalNonFnCall CallKindA.ctGrowOne vals locs s =
      (match growPtrInfo vals with | some r => growOneCallG locs s r | none => .cUb UB_BADVAL s) := by
  simp only [evalNonFnCall]
  cases hgp : growPtrInfo vals with
  | none =>
      try simp only [hgp]
      unfold growPtrInfo at hgp
      repeat' first | split at hgp
      all_goals (try simp_all [evalNonFnCall, growOneCall_eq_g]) <;> exact Eq.refl _
  | some r =>
      try simp only [hgp]
      unfold growPtrInfo at hgp
      repeat' first | split at hgp
      all_goals (try simp_all [evalNonFnCall, growOneCall_eq_g]) <;> exact Eq.refl _

theorem evalNonFnCall_eq_g (ck : CallKindA) (vals : List MVal) (locs : List (Nat × MVal)) (s : MState) :
    evalNonFnCall ck vals locs s = evalNonFnCallG ck vals locs s := by
  cases ck with
  | ctRustAlloc => exact evalNonFnCall_ctRustAlloc_eq_g locs s vals
  | ctGrowOne => exact evalNonFnCall_ctGrowOne_eq_g locs s vals
  | ctNoAllocShim => rfl
  | ctHandleError => rfl
  | ctColdPath => rfl
  | ctFuncA fid => rfl

def nonFnCallAccG (ck : CallKindA) (vals : List MVal) (locs : List (Nat × MVal)) (s : MState) (acc : SAcc) : SAcc :=
  match ck with
  | .ctRustAlloc => rustAllocAccG s vals acc
  | .ctGrowOne =>
      match growPtrInfo vals with
      | some r => growOneAccG locs s r acc
      | none => acc
  | _ => acc

theorem rustAllocAccG_inv {s : MState} {vals : List MVal} {acc : SAcc} {c0 : List (Nat × List StdChain.SVal)}
    (hinv : accInv acc s c0) (locs : List (Nat × MVal)) :
    accInv (rustAllocAccG s vals acc) (callResState (rustAllocCallG locs s vals)) c0 := by
  simp only [rustAllocAccG, rustAllocCallG]
  cases hg : rustAllocInfo vals with
  | none =>
      simpa [hg, callResState] using hinv
  | some wp =>
      cases wp with
      | mk szW alW =>
          by_cases hcond : (BitVec.toNat szW = 0 || BitVec.toNat alW = 0 || BitVec.toNat szW % BitVec.toNat alW != 0 || (BitVec.toNat alW &&& (BitVec.toNat alW - 1)) != 0 || BitVec.toNat szW > MAX_LAYOUT_SZ) = true
          · simpa [hg, hcond, callResState] using hinv
          · by_cases hb : alignUp s.nextPtr alW.toNat + szW.toNat ≥ 18446744073709551616
            · simpa [hg, hcond, hb, callResState] using hinv
            · have ha := allocAcc_inv hinv szW.toNat alW.toNat
              simpa [hg, hcond, hb, callResState] using ha

theorem other_evalNonFnCall_mBookEq {ck : CallKindA} (hk1 : ck ≠ .ctRustAlloc) (hk2 : ck ≠ .ctGrowOne)
    (vals : List MVal) (locs : List (Nat × MVal)) (s : MState) :
    MBookEq s (callResState (evalNonFnCall ck vals locs s)) := by
  cases ck with
  | ctRustAlloc => exact absurd rfl hk1
  | ctGrowOne => exact absurd rfl hk2
  | ctNoAllocShim => exact mBookEq_refl s
  | ctColdPath => exact mBookEq_refl s
  | ctFuncA fid => exact mBookEq_refl s
  | ctHandleError =>
      have hst : callResState (evalNonFnCall CallKindA.ctHandleError vals locs s) = s := by
        simp only [evalNonFnCall]
        repeat' first | split
        all_goals (try simp [callResState]) <;> exact Eq.refl _
      rw [hst]
      exact mBookEq_refl s

theorem nonFnCallAccG_inv {ck : CallKindA} {vals : List MVal} {locs : List (Nat × MVal)} {s : MState} {acc : SAcc}
    {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc s c0) :
    accInv (nonFnCallAccG ck vals locs s acc) (callResState (evalNonFnCall ck vals locs s)) c0 := by
  cases ck with
  | ctRustAlloc =>
      rw [evalNonFnCall_ctRustAlloc_eq_g]
      exact rustAllocAccG_inv hinv locs
  | ctGrowOne =>
      by_cases hptr : ∃ r, vals = [.ptr r]
      · obtain ⟨r, hvr⟩ := hptr
        subst vals
        have he : evalNonFnCall CallKindA.ctGrowOne [.ptr r] locs s = growOneCall locs s r := rfl
        rw [he, growOneCall_eq_g]
        exact growOneAccG_inv hinv
      · have h1 : nonFnCallAccG .ctGrowOne vals locs s acc = acc := by
          simp only [nonFnCallAccG, growPtrInfo]
          split <;> simp_all
        have h2 : evalNonFnCall CallKindA.ctGrowOne vals locs s = .cUb UB_BADVAL s := by
          simp only [evalNonFnCall]
          split <;> simp_all
          all_goals first | (exfalso; apply hptr; exact ⟨_, Eq.refl _⟩) | exact Eq.refl _
        rw [h1, h2]
        exact ⟨hinv.1, hinv.2⟩
  | ctNoAllocShim =>
      have hm := other_evalNonFnCall_mBookEq (ck := .ctNoAllocShim) (by simp) (by simp) vals locs s
      exact ⟨srel_of_mBookEq hinv.1 hm, hinv.2⟩
  | ctHandleError =>
      have hm := other_evalNonFnCall_mBookEq (ck := .ctHandleError) (by simp) (by simp) vals locs s
      exact ⟨srel_of_mBookEq hinv.1 hm, hinv.2⟩
  | ctColdPath =>
      have hm := other_evalNonFnCall_mBookEq (ck := .ctColdPath) (by simp) (by simp) vals locs s
      exact ⟨srel_of_mBookEq hinv.1 hm, hinv.2⟩
  | ctFuncA fid =>
      have hm := other_evalNonFnCall_mBookEq (ck := .ctFuncA fid) (by simp) (by simp) vals locs s
      exact ⟨srel_of_mBookEq hinv.1 hm, hinv.2⟩

def dualEvalNonFnCall (ck : CallKindA) (vals : List MVal) (locs : List (Nat × MVal)) (s : MState) (acc : SAcc) : CallRes × SAcc :=
  (evalNonFnCall ck vals locs s, nonFnCallAccG ck vals locs s acc)

theorem dualEvalNonFnCall_sr (ck : CallKindA) (vals : List MVal) (locs : List (Nat × MVal)) (s : MState) (acc : SAcc) :
    (dualEvalNonFnCall ck vals locs s acc).1 = evalNonFnCall ck vals locs s := rfl

theorem dualEvalNonFnCall_inv {ck : CallKindA} {vals : List MVal} {locs : List (Nat × MVal)} {s : MState} {acc : SAcc}
    {c0 : List (Nat × List StdChain.SVal)} (hinv : accInv acc s c0) :
    accInv (dualEvalNonFnCall ck vals locs s acc).2 (callResState (dualEvalNonFnCall ck vals locs s acc).1) c0 := by
  exact nonFnCallAccG_inv hinv

end MirAlloc
