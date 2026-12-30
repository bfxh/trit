import MirFullUnmodSpec
import MirAsciiChunksU
import MirAsciiChunksR

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirFull

/-- Run a parsed function self-containedly (only intrinsic `Call`s appear in `FU`/`FR`). -/
def runParsed (p : Option MFunc) (fuel : Nat) (mem : List (Nat × MVal)) (args : List MVal) : Outcome :=
  match p with
  | some fn => evalFn [fn] fuel fn.fid mem args
  | none => .ub UB_BADVAL

def outToNat (o : Outcome) : Option Nat :=
  match o with
  | .ok (.u w) => some w.toNat
  | _ => none

theorem fidU_eq : FU.fid = 1000 := by rfl
theorem fidR_eq : FR.fid = 2000 := by rfl

theorem runParsed_u_eq (fuel : Nat) (mem : List (Nat × MVal)) (args : List MVal) :
    runParsed (parseMirLinesC 1000 ALL_LINES_U) fuel mem args = evalFn [FU] fuel 1000 mem args := by
  simp [runParsed, parse_mir_lines_u_ok, fidU_eq]

theorem runParsed_r_eq (fuel : Nat) (mem : List (Nat × MVal)) (args : List MVal) :
    runParsed (parseMirLinesC 2000 ALL_LINES_R) fuel mem args = evalFn [FR] fuel 2000 mem args := by
  simp [runParsed, parse_mir_lines_r_ok, fidR_eq]

/-- Headline equivalence theorem stated directly on the outputs of the formal `.mir` parser
applied to the real inlined `.mir` texts (ASCII-code line lists). -/
theorem parsed_count_unknowns_equiv (T D : Nat) (hTD : T < D) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hsum : natPopOpt uo < 18446744073709551616)
    (fuel : Nat) (hf : 1000 * (uLenW uo + 1) + 20000 ≤ fuel) :
    runParsed (parseMirLinesC 1000 ALL_LINES_U) fuel (initMem T D uo) [.ptr ⟨T, []⟩] =
      runParsed (parseMirLinesC 2000 ALL_LINES_R) fuel (initMem T D uo) [.ptr ⟨T, []⟩] ∧
    runParsed (parseMirLinesC 1000 ALL_LINES_U) fuel (initMem T D uo) [.ptr ⟨T, []⟩] = .ok (.u (uSumW uo)) ∧
    runParsed (parseMirLinesC 2000 ALL_LINES_R) fuel (initMem T D uo) [.ptr ⟨T, []⟩] = .ok (.u (uSumW uo)) := by
  rw [runParsed_u_eq, runParsed_r_eq]
  have hu := spec_fu T D hTD uo hbound hsum fuel hf
  have hr := spec_fr T D hTD uo hbound fuel (by omega)
  rw [hu, hr]
  exact ⟨rfl, rfl, rfl⟩

/-- Exact `Nat` popcount sum (no modulo loss) when mathematical sum `< 2^64`. -/
theorem parsed_count_unknowns_nat_exact (T D : Nat) (hTD : T < D) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hsum : natPopOpt uo < 18446744073709551616)
    (fuel : Nat) (hf : 1000 * (uLenW uo + 1) + 20000 ≤ fuel) :
    outToNat (runParsed (parseMirLinesC 1000 ALL_LINES_U) fuel (initMem T D uo) [.ptr ⟨T, []⟩]) =
      some (natPopOpt uo) ∧
    outToNat (runParsed (parseMirLinesC 2000 ALL_LINES_R) fuel (initMem T D uo) [.ptr ⟨T, []⟩]) =
      some (natPopOpt uo) := by
  rw [runParsed_u_eq, runParsed_r_eq]
  have hu := spec_fu T D hTD uo hbound hsum fuel hf
  have hr := spec_fr T D hTD uo hbound fuel (by omega)
  rw [hu, hr]
  have hz : (0#64 : W).toNat = 0 := by decide
  cases uo with
  | none =>
      simp [outToNat, uSumW, natPopOpt]
  | some xs =>
      simp only [natPopOpt] at hsum
      simp [outToNat, uSumW, natPopOpt, foldPopSum_toNat_mod, Nat.mod_eq_of_lt hsum]

/-- Unconditional modular `Nat` popcount sum for the rewrite `FR` with NO `sum < 2^64` premise
(only the real MIR `assume` slice-length limit `len ≤ 2^60 - 1`). -/
theorem parsed_rewrite_nat_mod_unconditional (T D : Nat) (hTD : T < D) (xs : List W)
    (hbound : xs.length ≤ 1152921504606846975)
    (fuel : Nat) (hf : 500 * (xs.length + 1) + 3000 ≤ fuel) :
    outToNat (runParsed (parseMirLinesC 2000 ALL_LINES_R) fuel
      (initMem T D (some xs)) [.ptr ⟨T, []⟩]) =
      some (natPopList xs % 18446744073709551616) := by
  rw [runParsed_r_eq]
  have hr := spec_fr T D hTD (some xs) (by intro ys hy; simp at hy; subst hy; exact hbound) fuel (by simpa [uLenW] using hf)
  rw [hr]
  have hz : (0#64 : W).toNat = 0 := by decide
  simp only [outToNat, uSumW, hz, Nat.zero_add, foldPopSum_toNat_mod]

theorem decide_true_of_prop {P : Prop} [Decidable P] (h : P) : decide P = true := by
  cases hdec : decide P with
  | true => rfl
  | false => exact absurd (of_decide_eq_false hdec) (fun hn => hn h)

theorem decide_false_of_not {P : Prop} [Decidable P] (h : ¬ P) : decide P = false := by
  cases hdec : decide P with
  | false => rfl
  | true => exact absurd (of_decide_eq_true hdec) h

/-- On the REAL unmodified inlined `bb12` block (`AddWithOverflow` + `assert(!overflow)`),
an overflowing `usize` sum takes the `assert`-failure branch and returns `.panicked`
(panic code `PC_ASSERT_BASE + 12 = 7012`), for every budget `≥ 1`. -/
theorem unmod_bb12_overflow_panics (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (uw : UwState)
    (accW : W) (u32v : BitVec 32)
    (h0 : lookupL locs 0 = some (.u accW)) (h31 : lookupL locs 31 = some (.u32 u32v))
    (hov : 18446744073709551616 ≤ accW.toNat + u32v.toNat) :
    ∀ (fuel : Nat), 1 ≤ fuel →
      evalBlocks [FU] fuel FU mem locs 12 uw =
        .panicked (PC_ASSERT_BASE + 12) uw.cblocks uw.drops := by
  have hu32 : (BitVec.ofNat 64 u32v.toNat).toNat = u32v.toNat := by
    rw [BitVec.toNat_ofNat]
    apply Nat.mod_eq_of_lt
    have h := BitVec.isLt u32v
    have h32 : (2 : Nat) ^ 32 = 4294967296 := by decide
    rw [h32] at h
    omega
  have hovDec : (BitVec.toNat accW + BitVec.toNat (BitVec.ofNat 64 u32v.toNat) ≥ 18446744073709551616) := by
    rw [hu32]
    exact hov
  set l1 : List (Nat × MVal) := (setLocal (setLocal locs 30 (.u (BitVec.ofNat 64 u32v.toNat))) 33 (.prod [(.u (accW + BitVec.ofNat 64 u32v.toNat)), (.b (decide (BitVec.toNat accW + BitVec.toNat (BitVec.ofNat 64 u32v.toNat) ≥ 18446744073709551616)))])) with hl1_def
  have hblk12 : findMBlock 12 FU.blocks = some (MBlock.mk 12 false [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] (.assertTerm (.notB (.readP ⟨33, [(.field 1)]⟩)) 13 .uContinue)) := by rfl
  have hstm12 : evalStmts mem [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] locs uw = .sOk l1 uw := by
    rw [hl1_def]
    simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, h0, h31]
  have hdecB : decide (BitVec.toNat accW + BitVec.toNat (BitVec.ofNat 64 u32v.toNat) ≥ 18446744073709551616) = true := decide_true_of_prop hovDec
  have hr33 : readPlace mem l1 ⟨33, [(.field 1)]⟩ = some (.b (decide (BitVec.toNat accW + BitVec.toNat (BitVec.ofNat 64 u32v.toNat) ≥ 18446744073709551616))) := by
    rw [hl1_def]
    simp [readPlace, goPlace, getField, nthOpt, lookupL, setLocal]
  have heR : evalR mem l1 (.readP ⟨33, [(.field 1)]⟩) = some (.b (decide (BitVec.toNat accW + BitVec.toNat (BitVec.ofNat 64 u32v.toNat) ≥ 18446744073709551616))) := by
    rw [evalR]
    exact hr33
  have step1 : evalR mem l1 (.notB (.readP ⟨33, [(.field 1)]⟩)) =
      some (MVal.b (!(decide (BitVec.toNat accW + BitVec.toNat (BitVec.ofNat 64 u32v.toNat) ≥ 18446744073709551616)))) := by
    rw [evalR, heR]
  have step2 : (some (MVal.b (!(decide (BitVec.toNat accW + BitVec.toNat (BitVec.ofNat 64 u32v.toNat) ≥ 18446744073709551616)))) : Option MVal) = some (MVal.b false) := by
    rw [hdecB]
    rfl
  have heAssert : evalR mem l1 (.notB (.readP ⟨33, [(.field 1)]⟩)) = some (.b false) := step1.trans step2
  exact blk_assert_false_continue (prog := [FU]) (fn := FU) (mem := mem) (uw := uw)
    (locs := locs) (l1 := l1) (cur := 12) (blk := (MBlock.mk 12 false [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] (.assertTerm (.notB (.readP ⟨33, [(.field 1)]⟩)) 13 .uContinue)))
    (e := RVal.notB (.readP ⟨33, [(.field 1)]⟩)) (succ := 13)
    (hblk := hblk12) (hstm := hstm12) (hterm := rfl) (he := heAssert)

/-- On the REAL rewrite `FR` `bb9` block (plain wrapping `Add` in release `overflow-checks=off`),
an overflowing sum wraps modulo `2^64` and branches back to loop header `bb1` (never panics). -/
theorem rewrite_bb9_wrap_step (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (uw : UwState)
    (accW i4 : W) (u32v : BitVec 32)
    (h0 : lookupL locs 0 = some (.u accW)) (h9 : lookupL locs 9 = some (.u32 u32v))
    (h4 : lookupL locs 4 = some (.u i4))
    (fuelNext : Nat) (out : MVal)
    (hnext : ∀ (l1 : List (Nat × MVal)),
      lookupL l1 0 = some (.u (accW + BitVec.ofNat 64 u32v.toNat)) →
      evalBlocks [FR] fuelNext FR mem l1 1 uw = .ok out) :
    evalBlocks [FR] (fuelNext + 1) FR mem locs 9 uw = .ok out := by
  have hstm : evalStmts mem [(.assign 8 (.cast .intToInt (.readP ⟨9, []⟩))), (.assign 0 (.bin .add (.readP ⟨0, []⟩) (.readP ⟨8, []⟩))), (.assign 4 (.bin .add (.readP ⟨4, []⟩) (.constN 1)))] locs uw =
      .sOk (setLocal (setLocal (setLocal locs 8 (.u (BitVec.ofNat 64 u32v.toNat))) 0 (.u (accW + BitVec.ofNat 64 u32v.toNat))) 4 (.u (i4 + BitVec.ofNat 64 1))) uw := by
    simp [evalStmts, evalR, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath,
          getField, nthOpt, projVariant, addPath, lookupL, setLocal, pc64, h0, h9, h4]
  have hl0 : lookupL (setLocal (setLocal (setLocal locs 8 (.u (BitVec.ofNat 64 u32v.toNat))) 0 (.u (accW + BitVec.ofNat 64 u32v.toNat))) 4 (.u (i4 + BitVec.ofNat 64 1))) 0 =
      some (.u (accW + BitVec.ofNat 64 u32v.toNat)) := by
    simp [lookupL, setLocal]
  have hblk9 : findMBlock 9 FR.blocks = some (MBlock.mk 9 false [(.assign 8 (.cast .intToInt (.readP ⟨9, []⟩))), (.assign 0 (.bin .add (.readP ⟨0, []⟩) (.readP ⟨8, []⟩))), (.assign 4 (.bin .add (.readP ⟨4, []⟩) (.constN 1)))] (.goto 1)) := by rfl
  obtain ⟨l1, hs, hl⟩ : ∃ l1, evalStmts mem [(.assign 8 (.cast .intToInt (.readP ⟨9, []⟩))), (.assign 0 (.bin .add (.readP ⟨0, []⟩) (.readP ⟨8, []⟩))), (.assign 4 (.bin .add (.readP ⟨4, []⟩) (.constN 1)))] locs uw = .sOk l1 uw ∧
      lookupL l1 0 = some (.u (accW + BitVec.ofNat 64 u32v.toNat)) :=
    ⟨_, hstm, hl0⟩
  have hh := blk_goto (prog := [FR]) (fn := FR) (mem := mem) (uw := uw)
    (locs := locs) (l1 := l1) (cur := 9) (blk := (MBlock.mk 9 false [(.assign 8 (.cast .intToInt (.readP ⟨9, []⟩))), (.assign 0 (.bin .add (.readP ⟨0, []⟩) (.readP ⟨8, []⟩))), (.assign 4 (.bin .add (.readP ⟨4, []⟩) (.constN 1)))] (.goto 1))) (t := 1) (out := out)
    (fuelNext := fuelNext) (hblk := hblk9) (hstm := hs) (hterm := rfl) (hnext := hnext l1 hl)
  exact hh (fuelNext + 1) (by omega)

/-! ## Executable proofs of unwinding, cleanup/drop traces, and strict 4-way outcome separation -/

def tInnerCont : MFunc :=
  MFunc.mk 3000 [] 0 [
    MBlock.mk 0 false [] (.assertTerm (.constB false) 1 .uContinue),
    MBlock.mk 1 false [] .ret
  ]

/-- Callee panics into its own cleanup block 10, drops slot 50 and resumes. -/
def tInnerCleanup : MFunc :=
  MFunc.mk 3002 [] 0 [
    MBlock.mk 0 false [] (.assertTerm (.constB false) 1 (.uBlock 10)),
    MBlock.mk 1 false [] .ret,
    MBlock.mk 10 true [(.dropS ⟨50, []⟩)] .resume
  ]

/-- Outer calls `tInnerCleanup` with `unwind: bb20`: after callee cleanup `[10]` and drop `[50]`,
caller cleanup 20 runs, records `dropS` slot 30 and `dropT` slot 31, then `.resume` unwinds out. -/
def tOuterCleanup : MFunc :=
  MFunc.mk 3001 [] 0 [
    MBlock.mk 0 false [] (.call (.ctFunc 3002) [] 2 1 (.uBlock 20)),
    MBlock.mk 1 false [(.assign 0 (.constN 111))] .ret,
    MBlock.mk 20 true [(.assign 30 (.constN 999)), (.dropS ⟨30, []⟩)] (.dropT ⟨31, []⟩ 21 .uContinue),
    MBlock.mk 21 true [] .resume
  ]

def tOuterPropagate : MFunc :=
  MFunc.mk 3003 [] 0 [
    MBlock.mk 0 false [] (.call (.ctFunc 3000) [] 2 1 .uContinue),
    MBlock.mk 1 false [(.assign 0 (.constN 111))] .ret
  ]

def tOuterUnreachUW : MFunc :=
  MFunc.mk 3004 [] 0 [
    MBlock.mk 0 false [] (.call (.ctFunc 3000) [] 2 1 .uUnreachable),
    MBlock.mk 1 false [(.assign 0 (.constN 111))] .ret
  ]

def tAssertUnreachUW : MFunc :=
  MFunc.mk 3005 [] 0 [
    MBlock.mk 0 false [] (.assertTerm (.constB false) 1 .uUnreachable),
    MBlock.mk 1 false [] .ret
  ]

def tLoopCleanup : MFunc :=
  MFunc.mk 3006 [] 0 [
    MBlock.mk 0 false [] (.assertTerm (.constB false) 1 (.uBlock 10)),
    MBlock.mk 1 false [] .ret,
    MBlock.mk 10 true [] (.goto 10)
  ]

def tUbUnreach : MFunc :=
  MFunc.mk 3007 [] 0 [MBlock.mk 0 false [] .unreachable]

def tUbAssume : MFunc :=
  MFunc.mk 3008 [] 0 [MBlock.mk 0 false [(.assume (.constB false))] .ret]

def tPtrOffBad : MFunc :=
  MFunc.mk 3009 [] 0 [MBlock.mk 0 false [] (.call .ctPtrOffset [(.readP ⟨1, []⟩), (.readP ⟨2, []⟩)] 3 1 .uUnreachable)]

theorem test_unwind_cross_fn_cleanup_drop_trace :
    evalFn [tInnerCleanup, tOuterCleanup] 40 3001 [] [] =
      .panicked 7000 [10, 20] [50, 30, 31] := by rfl

theorem test_unwind_inner_cleanup_only :
    evalFn [tInnerCleanup] 20 3002 [] [] = .panicked 7000 [10] [50] := by rfl

theorem test_panic_uContinue_to_root (v : MVal) :
    evalFn [tInnerCont] 20 3000 [] [] = .panicked 7000 [] [] ∧
    evalFn [tOuterPropagate, tInnerCont] 20 3003 [] [] = .panicked 7000 [] [] := by
  exact ⟨by rfl, by rfl⟩

theorem test_panic_unwind_unreachable_is_ub :
    evalFn [tOuterUnreachUW, tInnerCont] 20 3004 [] [] = .ub 957000 ∧
    evalFn [tAssertUnreachUW] 20 3005 [] [] = .ub 957000 := by
  exact ⟨by rfl, by rfl⟩

theorem test_outOfBudget_distinct_everywhere :
    evalFn [tInnerCont] 0 3000 [] [] = .outOfBudget ∧
    evalFn [tLoopCleanup] 40 3006 [] [] = .outOfBudget := by
  exact ⟨by rfl, by rfl⟩

theorem test_ub_paths_distinct_from_panic :
    evalFn [tUbUnreach] 5 3007 [] [] = .ub 900001 ∧
    evalFn [tUbAssume] 5 3008 [] [] = .ub 900002 ∧
    evalBlocks [tPtrOffBad] 5 tPtrOffBad []
      [(1, .ptr ⟨100, []⟩), (2, .ptr ⟨200, []⟩)] 0 initUw = .ub 900004 := by
  exact ⟨by rfl, by rfl, by rfl⟩

/-- Closed real parsed `FR` UB test: slice length field `2^60` violates `assume(len ≤ 2^60 - 1)` -> `.ub UB_ASSUME`. -/
def memFrBadLen : List (Nat × MVal) :=
  (TRI_BASE, .prod [.u 0#64, .u 0#64, .opt (some (vecMVal DATA_BASE 1152921504606846976))]) ::
    sliceMem DATA_BASE [1#64]

theorem real_FR_assume_violation_is_ub :
    evalFn [FR] 200 2000 memFrBadLen [.ptr ⟨TRI_BASE, []⟩] = .ub 900002 := by rfl

/-- Closed real parsed UB tests: `Vec.len = 5` but only 2 u64 words allocated in `mem`.
Both real functions fault with `.ub UB_BADVAL` on reading unallocated byte address `DATA_BASE + 16`. -/
def memShortAlloc : List (Nat × MVal) :=
  (TRI_BASE, .prod [.u 0#64, .u 0#64, .opt (some (vecMVal DATA_BASE 5))]) ::
    sliceMem DATA_BASE [10#64, 20#64]

theorem real_FR_unallocated_read_is_ub :
    evalFn [FR] 5000 2000 memShortAlloc [.ptr ⟨TRI_BASE, []⟩] = .ub 900003 := by rfl

theorem real_FU_unallocated_read_is_ub :
    evalFn [FU] 5000 1000 memShortAlloc [.ptr ⟨TRI_BASE, []⟩] = .ub 900003 := by rfl

end MirFull
