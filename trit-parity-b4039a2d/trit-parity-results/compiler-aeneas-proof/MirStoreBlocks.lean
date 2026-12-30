import MirStoreBase

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirStore

theorem toNat_ofNat_lt_m (n : Nat) (h : n < 18446744073709551616) :
    (BitVec.ofNat 64 n).toNat = n := by
  rw [BitVec.toNat_ofNat]
  exact Nat.mod_eq_of_lt h

theorem div64W_toNat_m (bitLen : Nat) (h : bitLen < 18446744073709551616) :
    (div64W bitLen).toNat = bitLen / 64 := by
  simp [div64W, h, Nat.mod_eq_of_lt h]

section
variable (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W)) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb0
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (hmemT : lookupL mem T = some (triValS bitLen Dones DU ones.length uopt)) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 17 = some (.u (BitVec.ofNat 64 (bitLen % 64))) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨3, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨17, []⟩ (.bin .rem (.readP ⟨3, []⟩) (.constN 64)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 17 = some (.u (BitVec.ofNat 64 (bitLen % 64))) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, hmemT]
  exact stRes_of_match hm

end

section
variable (T bitLen : Nat) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb3
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h17 : lookupL locs 17 = some (.u (BitVec.ofNat 64 (bitLen % 64))))
    (hne : bitLen % 64 ≠ 0) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 2 = some (.u (maskInitW bitLen)) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      m1 = mem) := by
  have hm64 : bitLen % 64 < 64 := Nat.mod_lt _ (by decide)
  have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
  have hsh : (BitVec.ofNat 64 (bitLen % 64)).toNat = bitLen % 64 := by
    apply toNat_ofNat_lt_m
    omega
  have hm : (match evalStmts mem locs [(.assignP ⟨18, []⟩ (.bin .shl (.constN 1) (.readP ⟨17, []⟩))), (.assignP ⟨2, []⟩ (.bin .sub (.readP ⟨18, []⟩) (.constN 1)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 2 = some (.u (maskInitW bitLen)) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h17, h1, maskInitW, hne, hsh]
  exact stRes_of_match hm

end

section
variable (T bitLen : Nat) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb4
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (hmod : bitLen % 64 = 0) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨2, []⟩ .constMax)] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 2 = some (.u (maskInitW bitLen)) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨2, []⟩ .constMax)] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 2 = some (.u (maskInitW bitLen)) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, maskInitW, hmod]
  exact stRes_of_match hm

end

section
variable (T Dones DU bitLen : Nat) (ones : List W) (uopt : Option (List W)) (mask0 : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb5
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (hmemT : lookupL mem T = some (triValS bitLen Dones DU ones.length uopt))
    (hlenW : (BitVec.ofNat 64 ones.length).toNat = ones.length) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 4 = some (iterVal Dones (Dones + 8 * ones.length) (0#64)) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨22, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨20, []⟩ (.cast .transmute (.readP ⟨22, []⟩))), (.assignP ⟨21, []⟩ (.readP ⟨1, [.deref, (.field 1), (.field 1)]⟩)), (.assignP ⟨19, []⟩ (.rawSlice (.readP ⟨20, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨6, []⟩ (.addrP ⟨19, [.deref]⟩)), (.assignP ⟨27, []⟩ (.addrP ⟨6, [.deref]⟩)), (.assignP ⟨24, []⟩ (.cast .transmute (.readP ⟨27, []⟩))), (.assignP ⟨29, []⟩ (.cast .transmute (.readP ⟨24, []⟩))), (.assignP ⟨28, []⟩ (.cast .ptrToPtr (.readP ⟨29, []⟩))), (.assignP ⟨23, []⟩ (.cast .transmute (.readP ⟨28, []⟩))), (.assignP ⟨26, []⟩ (.cast .transmute (.readP ⟨23, []⟩))), (.assignP ⟨25, []⟩ (.bin .offset (.readP ⟨26, []⟩) (.readP ⟨21, []⟩))), (.assignP ⟨5, []⟩ (.prod3 (.readP ⟨23, []⟩) (.readP ⟨25, []⟩) .constUnit)), (.assignP ⟨4, []⟩ (.prod2 (.readP ⟨5, []⟩) (.constN 0)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 4 = some (iterVal Dones (Dones + 8 * ones.length) (0#64)) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, hmemT, hlenW]
  exact stRes_of_match hm

end

section
variable (T curAddr endAddr : Nat) (cntW mask0 : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb1_8
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some (iterVal curAddr endAddr cntW))
    (hne : curAddr ≠ endAddr) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some (iterVal curAddr endAddr cntW) ∧
      lookupL l1 41 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 37 = some (.b false) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some (iterVal curAddr endAddr cntW) ∧
      lookupL l1 41 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 37 = some (.b false) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, hne]
  exact stRes_of_match hm

end

section
variable (T curAddr endAddr : Nat) (cntW : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb1_7
    (h4 : lookupL locs 4 = some (iterVal curAddr endAddr cntW))
    (heq : curAddr = endAddr) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 37 = some (.b true) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨35, []⟩ (.readP ⟨4, [(.field 0), (.field 0)]⟩)), (.assignP ⟨36, []⟩ (.readP ⟨4, [(.field 0), (.field 1)]⟩)), (.assignP ⟨38, []⟩ (.cast .transmute (.readP ⟨36, []⟩))), (.assignP ⟨41, []⟩ (.cast .transmute (.readP ⟨35, []⟩))), (.assignP ⟨42, []⟩ (.cast .transmute (.readP ⟨38, []⟩))), (.assignP ⟨37, []⟩ (.bin .eq (.readP ⟨41, []⟩) (.readP ⟨42, []⟩)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 37 = some (.b true) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h4, heq]
  exact stRes_of_match hm

end

section
variable (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb7 :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨0, []⟩ .constUnit)] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 0 = some (.prod []) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨0, []⟩ .constUnit)] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 0 = some (.prod []) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W]
  exact stRes_of_match hm

end

section
variable (T curAddr endAddr : Nat) (cntW mask0 ow : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb8
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some (iterVal curAddr endAddr cntW))
    (h41 : lookupL locs 41 = some (.ptr ⟨curAddr, []⟩))
    (hbm : lookupL mem curAddr = some (.u ow))
    (hov : ¬ (cntW.toNat + 1 ≥ 18446744073709551616)) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some (iterVal (curAddr + 8) endAddr cntW) ∧
      lookupL l1 32 = some (.prod [.u (cntW + BitVec.ofNat 64 1), .b false]) ∧
      lookupL l1 31 = some (.u cntW) ∧
      lookupL l1 34 = some (.ptr ⟨curAddr, []⟩) ∧
      m1 = mem ∧
      evalR m1 l1 (.notBool (.readP ⟨32, [(.field 1)]⟩)) = some (.b true)) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨43, []⟩ (.bin .offset (.readP ⟨41, []⟩) (.constN 1))), (.assignP ⟨39, []⟩ (.cast .transmute (.readP ⟨43, []⟩))), (.assignP ⟨4, [(.field 0), (.field 0)]⟩ (.readP ⟨39, []⟩)), (.assignP ⟨40, []⟩ (.addrP ⟨41, [.deref]⟩)), (.assignP ⟨30, []⟩ (.optSome (.readP ⟨40, []⟩))), (.assignP ⟨34, []⟩ (.readP ⟨30, [.variant, (.field 0)]⟩)), (.assignP ⟨31, []⟩ (.readP ⟨4, [(.field 1)]⟩)), (.assignP ⟨32, []⟩ (.bin .addWithOverflow (.readP ⟨4, [(.field 1)]⟩) (.constN 1)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some (iterVal (curAddr + 8) endAddr cntW) ∧
      lookupL l1 32 = some (.prod [.u (cntW + BitVec.ofNat 64 1), .b false]) ∧
      lookupL l1 31 = some (.u cntW) ∧
      lookupL l1 34 = some (.ptr ⟨curAddr, []⟩) ∧
      m1 = mem ∧
      evalR m1 l1 (.notBool (.readP ⟨32, [(.field 1)]⟩)) = some (.b true))
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h41, hbm, hov]
  exact stRes_of_match hm

end

section
variable (T Dones DU bitLen curAddr endAddr : Nat) (ones : List W) (cntW mask0 : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb6_none
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some (iterVal (curAddr + 8) endAddr cntW))
    (h32 : lookupL locs 32 = some (.prod [.u (cntW + BitVec.ofNat 64 1), .b false]))
    (h31 : lookupL locs 31 = some (.u cntW))
    (h34 : lookupL locs 34 = some (.ptr ⟨curAddr, []⟩))
    (hmemT : lookupL mem T = some (triValS bitLen Dones DU ones.length none)) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some (iterVal (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1)) ∧
      lookupL l1 8 = some (.u cntW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 44 = some (.u (0#64)) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some (iterVal (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1)) ∧
      lookupL l1 8 = some (.u cntW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 44 = some (.u (0#64)) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h32, h31, h34, hmemT]
  exact stRes_of_match hm

end

section
variable (T Dones DU bitLen curAddr endAddr : Nat) (ones : List W) (uxs : List W) (cntW mask0 : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb6_some
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some (iterVal (curAddr + 8) endAddr cntW))
    (h32 : lookupL locs 32 = some (.prod [.u (cntW + BitVec.ofNat 64 1), .b false]))
    (h31 : lookupL locs 31 = some (.u cntW))
    (h34 : lookupL locs 34 = some (.ptr ⟨curAddr, []⟩))
    (hmemT : lookupL mem T = some (triValS bitLen Dones DU ones.length (some uxs))) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some (iterVal (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1)) ∧
      lookupL l1 8 = some (.u cntW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 44 = some (.u (1#64)) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨4, [(.field 1)]⟩ (.readP ⟨32, [(.field 0)]⟩)), (.assignP ⟨33, []⟩ (.prod2 (.readP ⟨31, []⟩) (.readP ⟨34, []⟩))), (.assignP ⟨7, []⟩ (.optSome (.readP ⟨33, []⟩))), (.assignP ⟨8, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 0)]⟩)), (.assignP ⟨9, []⟩ (.readP ⟨7, [.variant, (.field 0), (.field 1)]⟩)), (.assignP ⟨44, []⟩ (.disc ⟨1, [.deref, (.field 2)]⟩))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some (iterVal (curAddr + 8) endAddr (cntW + BitVec.ofNat 64 1)) ∧
      lookupL l1 8 = some (.u cntW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 44 = some (.u (1#64)) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h32, h31, h34, hmemT]
  exact stRes_of_match hm

end

section
variable (T curAddr : Nat) (mask0 wIdxW : W) (mem locs : List (Nat × MVal)) (uw : UwState) (itV : MVal)

theorem step_bb9
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some itV)
    (h8 : lookupL locs 8 = some (.u wIdxW))
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩)) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨10, []⟩ (.constN 0))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 10 = some (.u (BitVec.ofNat 64 0)) ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨10, []⟩ (.constN 0))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 10 = some (.u (BitVec.ofNat 64 0)) ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h8, h9]
  exact stRes_of_match hm

end

section
variable (T Dones DU bitLen curAddr : Nat) (mask0 : W) (ones : List W) (uxs : List W) (itV : MVal) (cntW : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb10
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some itV)
    (h8 : lookupL locs 8 = some (.u cntW))
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (hmemT : lookupL mem T = some (triValS bitLen Dones DU ones.length (some uxs)))
    (hlt : cntW.toNat < uxs.length)
    (hulenMod : uxs.length % 18446744073709551616 = uxs.length) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u cntW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 48 = some (.fat DU (BitVec.ofNat 64 uxs.length)) ∧
      m1 = mem ∧
      evalR m1 l1 (.readP ⟨52, []⟩) = some (.b true)) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨45, []⟩ (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assignP ⟨11, []⟩ (.optSome (.readP ⟨45, []⟩))), (.assignP ⟨46, []⟩ (.readP ⟨11, [.variant, (.field 0)]⟩)), (.assignP ⟨51, []⟩ (.readP ⟨46, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assignP ⟨49, []⟩ (.cast .transmute (.readP ⟨51, []⟩))), (.assignP ⟨50, []⟩ (.readP ⟨46, [.deref, (.field 1)]⟩)), (.assignP ⟨48, []⟩ (.rawSlice (.readP ⟨49, []⟩) (.readP ⟨50, []⟩))), (.assignP ⟨52, []⟩ (.bin .lt (.readP ⟨8, []⟩) (.readP ⟨50, []⟩)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u cntW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 48 = some (.fat DU (BitVec.ofNat 64 uxs.length)) ∧
      m1 = mem ∧
      evalR m1 l1 (.readP ⟨52, []⟩) = some (.b true))
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h8, h9, hmemT, hlt, hulenMod]
  exact stRes_of_match hm

end

section
variable (T curAddr DU iN : Nat) (mask0 : W) (itV : MVal) (cntW xw lenW : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb12
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some itV)
    (h8 : lookupL locs 8 = some (.u cntW))
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h48 : lookupL locs 48 = some (.fat DU lenW))
    (hcnt : cntW.toNat = iN)
    (hbu : lookupL mem (DU + 8 * iN) = some (.u xw)) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 8 = some (.u cntW) ∧
      lookupL l1 10 = some (.u xw) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨47, []⟩ (.addrP ⟨48, [.deref, (.indexLocal 8)]⟩)), (.assignP ⟨10, []⟩ (.readP ⟨47, [.deref]⟩))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 8 = some (.u cntW) ∧
      lookupL l1 10 = some (.u xw) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h8, h9, h48, hcnt, hbu]
  exact stRes_of_match hm

end

section
variable (T Dones DU bitLen curAddr : Nat) (ones : List W) (uopt : Option (List W)) (itV : MVal) (mask0 ow xVal wIdxW : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb11_rem0
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some itV)
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h10 : lookupL locs 10 = some (.u xVal))
    (hbm : lookupL mem curAddr = some (.u ow))
    (h8 : lookupL locs 8 = some (.u wIdxW))
    (hmemT : lookupL mem T = some (triValS bitLen Dones DU ones.length uopt))
    (hlenW : (BitVec.ofNat 64 bitLen).toNat = bitLen)
    (hremW : (BitVec.ofNat 64 (bitLen % 64)).toNat = bitLen % 64)
    (hmod : bitLen % 64 = 0) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 12 = some (.u (BitVec.not (BitVec.or ow xVal))) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 56 = some (.u (div64W bitLen)) ∧
      lookupL l1 58 = some (.b false) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 12 = some (.u (BitVec.not (BitVec.or ow xVal))) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 56 = some (.u (div64W bitLen)) ∧
      lookupL l1 58 = some (.b false) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h9, h10, hbm, h8, hmemT, hlenW, hremW, hmod]
  exact stRes_of_match hm

end

section
variable (T Dones DU bitLen curAddr : Nat) (ones : List W) (uopt : Option (List W)) (itV : MVal) (mask0 ow xVal wIdxW : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb11_remNe
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some itV)
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h10 : lookupL locs 10 = some (.u xVal))
    (hbm : lookupL mem curAddr = some (.u ow))
    (h8 : lookupL locs 8 = some (.u wIdxW))
    (hmemT : lookupL mem T = some (triValS bitLen Dones DU ones.length uopt))
    (hlenW : (BitVec.ofNat 64 bitLen).toNat = bitLen)
    (hremW : (BitVec.ofNat 64 (bitLen % 64)).toNat = bitLen % 64)
    (hmod : bitLen % 64 ≠ 0) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 12 = some (.u (BitVec.not (BitVec.or ow xVal))) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 56 = some (.u (div64W bitLen)) ∧
      lookupL l1 58 = some (.b true) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      m1 = mem) := by
  have hpos : 0 < bitLen % 64 := Nat.pos_of_ne_zero hmod
  have hm : (match evalStmts mem locs [(.assignP ⟨14, []⟩ (.readP ⟨9, [.deref]⟩)), (.assignP ⟨13, []⟩ (.bin .bitOr (.readP ⟨14, []⟩) (.readP ⟨10, []⟩))), (.assignP ⟨12, []⟩ (.bitNot (.readP ⟨13, []⟩))), (.assignP ⟨15, []⟩ (.readP ⟨1, [.deref, (.field 0)]⟩)), (.assignP ⟨16, []⟩ (.readP ⟨2, []⟩)), (.assignP ⟨56, []⟩ (.bin .div (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨57, []⟩ (.bin .rem (.readP ⟨15, []⟩) (.constN 64))), (.assignP ⟨58, []⟩ (.bin .gt (.readP ⟨57, []⟩) (.constN 0)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 12 = some (.u (BitVec.not (BitVec.or ow xVal))) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 56 = some (.u (div64W bitLen)) ∧
      lookupL l1 58 = some (.b true) ∧
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h9, h10, hbm, h8, hmemT, hlenW, hremW, hmod, hpos]
  exact stRes_of_match hm

end

section
variable (T curAddr : Nat) (itV : MVal) (divW wIdxW notOrW mask0 : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb16
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h56 : lookupL locs 56 = some (.u divW))
    (h4 : lookupL locs 4 = some itV)
    (h8 : lookupL locs 8 = some (.u wIdxW))
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h12 : lookupL locs 12 = some (.u notOrW))
    (h16 : lookupL locs 16 = some (.u mask0)) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 53 = some (.u (divW + BitVec.ofNat 64 1)) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨53, []⟩ (.bin .add (.readP ⟨56, []⟩) (.constN 1)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 53 = some (.u (divW + BitVec.ofNat 64 1)) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h56, h4, h8, h9, h12, h16]
  exact stRes_of_match hm

end

section
variable (T curAddr : Nat) (itV : MVal) (divW wIdxW notOrW mask0 : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb17
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h56 : lookupL locs 56 = some (.u divW))
    (h4 : lookupL locs 4 = some itV)
    (h8 : lookupL locs 8 = some (.u wIdxW))
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h12 : lookupL locs 12 = some (.u notOrW))
    (h16 : lookupL locs 16 = some (.u mask0)) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨53, []⟩ (.readP ⟨56, []⟩))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 53 = some (.u divW) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨53, []⟩ (.readP ⟨56, []⟩))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 8 = some (.u wIdxW) ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 53 = some (.u divW) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h56, h4, h8, h9, h12, h16]
  exact stRes_of_match hm

end

section
variable (T curAddr : Nat) (itV : MVal) (cdW wIdxW notOrW mask0 : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb18_13
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h8 : lookupL locs 8 = some (.u wIdxW))
    (h53 : lookupL locs 53 = some (.u cdW))
    (h4 : lookupL locs 4 = some itV)
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h12 : lookupL locs 12 = some (.u notOrW))
    (h16 : lookupL locs 16 = some (.u mask0))
    (heq : cdW.toNat = (wIdxW + BitVec.ofNat 64 1).toNat) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 54 = some (.b true) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 54 = some (.b true) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h8, h53, h4, h9, h12, h16, heq]
  exact stRes_of_match hm

end

section
variable (T curAddr : Nat) (itV : MVal) (cdW wIdxW notOrW mask0 : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb18_14
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h8 : lookupL locs 8 = some (.u wIdxW))
    (h53 : lookupL locs 53 = some (.u cdW))
    (h4 : lookupL locs 4 = some itV)
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h12 : lookupL locs 12 = some (.u notOrW))
    (h16 : lookupL locs 16 = some (.u mask0))
    (hne : cdW.toNat ≠ (wIdxW + BitVec.ofNat 64 1).toNat) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 54 = some (.b false) ∧
      m1 = mem) := by
  have hne2 : cdW.toNat ≠ (wIdxW.toNat + 1) % 18446744073709551616 := by
    simpa using hne
  have hm : (match evalStmts mem locs [(.assignP ⟨55, []⟩ (.bin .add (.readP ⟨8, []⟩) (.constN 1))), (.assignP ⟨54, []⟩ (.bin .eq (.readP ⟨53, []⟩) (.readP ⟨55, []⟩)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u mask0) ∧
      lookupL l1 54 = some (.b false) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h8, h53, h4, h9, h12, h16, hne, hne2]
  exact stRes_of_match hm

end

section
variable (T curAddr : Nat) (itV : MVal) (maskUsed notOrW : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb13
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some itV)
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h12 : lookupL locs 12 = some (.u notOrW))
    (h16 : lookupL locs 16 = some (.u maskUsed)) :
    ∃ l1 m1, evalStmts mem locs [] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u maskUsed) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u maskUsed) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h9, h12, h16]
  exact stRes_of_match hm

end

section
variable (T curAddr : Nat) (mask0 : W) (itV : MVal) (notOrW : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb14
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some itV)
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h12 : lookupL locs 12 = some (.u notOrW)) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨16, []⟩ .constMax)] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u (BitVec.ofNat 64 18446744073709551615)) ∧
      m1 = mem) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨16, []⟩ .constMax)] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL l1 9 = some (.ptr ⟨curAddr, []⟩) ∧
      lookupL l1 12 = some (.u notOrW) ∧
      lookupL l1 16 = some (.u (BitVec.ofNat 64 18446744073709551615)) ∧
      m1 = mem)
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h9, h12]
  exact stRes_of_match hm

end

section
variable (T curAddr : Nat) (mask0 : W) (itV : MVal) (notOrW maskUsed ow : W) (mem locs : List (Nat × MVal)) (uw : UwState)

theorem step_bb15
    (h1 : lookupL locs 1 = some (.ptr ⟨T, []⟩))
    (h2 : lookupL locs 2 = some (.u mask0))
    (h4 : lookupL locs 4 = some itV)
    (h9 : lookupL locs 9 = some (.ptr ⟨curAddr, []⟩))
    (h12 : lookupL locs 12 = some (.u notOrW))
    (h16 : lookupL locs 16 = some (.u maskUsed))
    (hbm : lookupL mem curAddr = some (.u ow)) :
    ∃ l1 m1, evalStmts mem locs [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] uw = .sOk l1 m1 uw ∧ (
      lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL m1 curAddr = some (.u (BitVec.and notOrW maskUsed)) ∧
      m1 = setLocal mem curAddr (.u (BitVec.and notOrW maskUsed))) := by
  have hm : (match evalStmts mem locs [(.assignP ⟨9, [.deref]⟩ (.bin .bitAnd (.readP ⟨12, []⟩) (.readP ⟨16, []⟩)))] uw with
             | .sOk l1 m1 uw1 => uw1 = uw ∧ (lookupL l1 1 = some (.ptr ⟨T, []⟩) ∧
      lookupL l1 2 = some (.u mask0) ∧
      lookupL l1 4 = some itV ∧
      lookupL m1 curAddr = some (.u (BitVec.and notOrW maskUsed)) ∧
      m1 = setLocal mem curAddr (.u (BitVec.and notOrW maskUsed)))
             | .sUb _ => False) := by
    simp [evalStmts, evalR, evalBin, applyStore, resolveWriteTarget, goWTarget, wtAddStep, updateMValPath,
    setNth, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt,
    projVariant, addPath, lookupL, setLocal, triValS, vecValS, optUnkValS, iterVal, div64W, h1, h2, h4, h9, h12, h16, hbm]
  exact stRes_of_match hm

end

end MirStore
