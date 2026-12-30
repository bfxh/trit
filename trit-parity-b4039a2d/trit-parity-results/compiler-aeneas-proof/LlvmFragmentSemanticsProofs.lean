import Aeneas
import StdRichFmtProofs

open Aeneas Aeneas.Std Result

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 2000000
set_option maxRecDepth 8192

namespace LlvmFrag

/-- Typed SSA / pointer values of the formalized LLVM fragment. -/
inductive LVal where
  | i64 (w : BitVec 64)
  | i32 (w : BitVec 32)
  | i1 (b : Bool)
  | ptr (addr : Nat)
  deriving Repr

abbrev LMap := List (Nat × LVal)

def insertAL (m : LMap) (k : Nat) (v : LVal) : LMap := (k, v) :: m

def lookupAL (m : LMap) (k : Nat) : LVal :=
  match m with
  | [] => .i64 0#64
  | (j, v) :: rest => if j = k then v else lookupAL rest k

theorem lookupAL_insert_self (m : LMap) (k : Nat) (v : LVal) :
    lookupAL (insertAL m k v) k = v := by
  simp [lookupAL, insertAL]

theorem lookupAL_insert_ne (m : LMap) (k j : Nat) (v : LVal) (h : k ≠ j) :
    lookupAL (insertAL m k v) j = lookupAL m j := by
  simp [lookupAL, insertAL, h]

theorem lookupAL_mem_of_not_mem {m : LMap} {k : Nat} (h : ∀ p ∈ m, p.1 ≠ k) :
    lookupAL m k = .i64 0#64 := by
  induction m with
  | nil => rfl
  | cons p rest ih =>
      have hk : p.1 ≠ k := h p (by simp)
      have hrest : ∀ q ∈ rest, q.1 ≠ k := fun q hq => h q (List.mem_cons_of_mem _ hq)
      rcases p with ⟨a, v⟩
      simp only [lookupAL, insertAL]
      rw [ite_eq_right (by simpa using hk)]
      exact ih hrest

inductive LExpr where
  | const64 (w : BitVec 64)
  | const32 (w : BitVec 32)
  | const1 (b : Bool)
  | constPtr (a : Nat)
  | reg (r : Nat)
  | ctpop64 (x : LExpr)
  | trunc64To32 (x : LExpr)
  | trunc64To1 (x : LExpr)
  | mul64 (a b : LExpr)
  | add64 (a b : LExpr)
  | shl64 (a b : LExpr)
  | xorI1True (a : LExpr)
  | icmpEq64 (a b : LExpr)
  | icmpNe64 (a b : LExpr)
  | icmpEqPtr (a b : LExpr)
  | gepI8 (base off : LExpr)
  | select1 (c t f : LExpr)
  deriving Repr

def evalExpr (rf : LMap) (e : LExpr) : LVal :=
  match e with
  | .const64 w => .i64 w
  | .const32 w => .i32 w
  | .const1 b => .i1 b
  | .constPtr a => .ptr a
  | .reg r => lookupAL rf r
  | .ctpop64 x =>
      match evalExpr rf x with
      | .i64 w => .i64 (BitVec.cpop w)
      | _ => .i64 0#64
  | .trunc64To32 x =>
      match evalExpr rf x with
      | .i64 w => .i32 (BitVec.ofNat 32 (w.toNat % 2 ^ 32))
      | _ => .i32 0#32
  | .trunc64To1 x =>
      match evalExpr rf x with
      | .i64 w => .i1 (w.getLsbD 0)
      | _ => .i1 false
  | .mul64 a b =>
      match evalExpr rf a, evalExpr rf b with
      | .i64 x, .i64 y => .i64 (x * y)
      | _, _ => .i64 0#64
  | .add64 a b =>
      match evalExpr rf a, evalExpr rf b with
      | .i64 x, .i64 y => .i64 (x + y)
      | _, _ => .i64 0#64
  | .shl64 a b =>
      match evalExpr rf a, evalExpr rf b with
      | .i64 x, .i64 y => .i64 (x <<< y)
      | _, _ => .i64 0#64
  | .xorI1True a =>
      match evalExpr rf a with
      | .i1 b => .i1 (!b)
      | _ => .i1 false
  | .icmpEq64 a b =>
      match evalExpr rf a, evalExpr rf b with
      | .i64 x, .i64 y => .i1 (x == y)
      | _, _ => .i1 false
  | .icmpNe64 a b =>
      match evalExpr rf a, evalExpr rf b with
      | .i64 x, .i64 y => .i1 (x != y)
      | _, _ => .i1 false
  | .icmpEqPtr a b =>
      match evalExpr rf a, evalExpr rf b with
      | .ptr p, .ptr q => .i1 (p == q)
      | _, _ => .i1 false
  | .gepI8 base off =>
      match evalExpr rf base, evalExpr rf off with
      | .ptr p, .i64 o => .ptr (p + o.toNat)
      | _, _ => .ptr 0
  | .select1 c t f =>
      match evalExpr rf c with
      | .i1 b => if b then evalExpr rf t else evalExpr rf f
      | _ => evalExpr rf f

inductive LInst where
  | bind (dst : Nat) (e : LExpr)
  | store (addrE valE : LExpr)
  | load (dst : Nat) (addrE : LExpr)
  | phi (dst : Nat) (incoming : List (Nat × LExpr))
  | allocaBind (dst : Nat) (slotAddr : Nat)
  | nopInst
  deriving Repr

def lookupIncoming (prev : Nat) (inc : List (Nat × LExpr)) : LExpr :=
  match inc with
  | [] => .const64 0#64
  | (lbl, e) :: rest => if lbl = prev then e else lookupIncoming prev rest

structure LState where
  regs : LMap
  mem : LMap
  curBlock : Nat
  prevBlock : Nat
  deriving Repr

def stepInst (st : LState) (i : LInst) : LState :=
  match i with
  | .bind dst e => { st with regs := insertAL st.regs dst (evalExpr st.regs e) }
  | .store addrE valE =>
      match evalExpr st.regs addrE with
      | .ptr addr => { st with mem := insertAL st.mem addr (evalExpr st.regs valE) }
      | _ => st
  | .load dst addrE =>
      match evalExpr st.regs addrE with
      | .ptr addr => { st with regs := insertAL st.regs dst (lookupAL st.mem addr) }
      | _ => st
  | .phi dst inc =>
      { st with regs := insertAL st.regs dst (evalExpr st.regs (lookupIncoming st.prevBlock inc)) }
  | .allocaBind dst slotAddr => { st with regs := insertAL st.regs dst (.ptr slotAddr) }
  | .nopInst => st

def evalInsts (insts : List LInst) (st : LState) : LState :=
  match insts with
  | [] => st
  | i :: rest => evalInsts rest (stepInst st i)

theorem evalInsts_append (a b : List LInst) (st : LState) :
    evalInsts (a ++ b) st = evalInsts b (evalInsts a st) := by
  induction a generalizing st with
  | nil => rfl
  | cons i rest ih =>
      exact ih (stepInst st i)

inductive LTerm where
  | ret (e : LExpr)
  | jmp (target : Nat)
  | br (cond : LExpr) (lt lf : Nat)
  deriving Repr

structure LBlock where
  label : Nat
  insts : List LInst
  term : LTerm
  deriving Repr

abbrev LFunc := List LBlock

def findBlock (lbl : Nat) (fn : LFunc) : Option LBlock :=
  match fn with
  | [] => none
  | b :: rest => if b.label = lbl then some b else findBlock lbl rest

/-- One basic-block transition: execute block instructions then apply terminator.
`prevBlock` is updated to the departing block on `br`/`jmp` (used by PHI nodes). -/
def stepBlock (fn : LFunc) (st : LState) : Option (LState × Option LVal) :=
  match findBlock st.curBlock fn with
  | none => none
  | some blk =>
      let st1 := evalInsts blk.insts st
      match blk.term with
      | .ret e => some (st1, some (evalExpr st1.regs e))
      | .jmp target => some ({ st1 with prevBlock := st.curBlock, curBlock := target }, none)
      | .br cond lt lf =>
          match evalExpr st1.regs cond with
          | .i1 b => some ({ st1 with prevBlock := st.curBlock, curBlock := if b then lt else lf }, none)
          | _ => none

/-- Small-step fuel-indexed interpreter over LLVM basic blocks. -/
def runCfg (fuel : Nat) (fn : LFunc) (st : LState) : Option LVal :=
  match fuel with
  | 0 => none
  | k + 1 =>
      match stepBlock fn st with
      | none => none
      | some (st1, some v) => some v
      | some (st1, none) => runCfg k fn st1

theorem runCfg_succ (k : Nat) (fn : LFunc) (st : LState) :
    runCfg (k + 1) fn st =
      match stepBlock fn st with
      | none => none
      | some (_, some v) => some v
      | some (st1, none) => runCfg k fn st1 := by
  rfl

theorem runCfg_of_ret_step (k : Nat) (fn : LFunc) (st st1 : LState) (v : LVal)
    (h : stepBlock fn st = some (st1, some v)) :
    runCfg (k + 1) fn st = some v := by
  rw [runCfg_succ, h]

theorem runCfg_of_cont_step (k : Nat) (fn : LFunc) (st st1 : LState)
    (h : stepBlock fn st = some (st1, none)) :
    runCfg (k + 1) fn st = runCfg k fn st1 := by
  rw [runCfg_succ, h]

theorem runCfg_single_ret_block (k : Nat) (blk : LBlock) (st : LState)
    (hb : findBlock st.curBlock [blk] = some blk) (e : LExpr) (ht : blk.term = .ret e) :
    runCfg (k + 1) [blk] st = some (evalExpr (evalInsts blk.insts st).regs e) := by
  have hstep : stepBlock [blk] st = some (evalInsts blk.insts st, some (evalExpr (evalInsts blk.insts st).regs e)) := by
    simp [stepBlock, hb, ht]
  exact runCfg_of_ret_step k _ _ _ _ hstep

def nthOpt {α : Type _} (l : List α) (j : Nat) : Option α :=
  match l, j with
  | [], _ => none
  | x :: _, 0 => some x
  | _ :: xs, j + 1 => nthOpt xs j

theorem nthOpt_lt {α : Type _} (l : List α) (j : Nat) (h : j < l.length) :
    nthOpt l j = some (l[j]'h) := by
  induction l generalizing j with
  | nil => simp at h
  | cons a l ih =>
      cases j with
      | zero => rfl
      | succ j =>
          have hj : j < l.length := by simp at h; omega
          exact ih j hj

/-! ## Programs corresponding 1-to-1 to extracted LLVM IR
`compiler-research-std-probes-popcnt-functions.ll` (sha256 `d8418102…30cf`, byte-identical to
`compiler-research-std-probes-default-functions.ll`). `alloca` binds an abstract stack slot address;
`lifetime.start`/`lifetime.end` and sideeffect-free-output inline asm `black_box` barrier are modeled
as `.nopInst` (identity fence preserving registers and memory). -/

abbrev cArgX : Nat := 1
abbrev cSlot : Nat := 2
abbrev cLoad0 : Nat := 3
abbrev cCtpop1 : Nat := 4
abbrev cTrunc : Nat := 5

def countOnesFn (sp : Nat) : LFunc :=
  [{ label := 0,
     insts := [.allocaBind cSlot sp, .nopInst, .store (.reg cSlot) (.reg cArgX), .nopInst,
               .load cLoad0 (.reg cSlot), .bind cCtpop1 (.ctpop64 (.reg cLoad0)),
               .bind cTrunc (.trunc64To32 (.reg cCtpop1)), .nopInst],
     term := .ret (.reg cTrunc) }]

abbrev mSlot : Nat := 11
abbrev mGep : Nat := 12
abbrev mTag : Nat := 13
abbrev mPay : Nat := 14
abbrev mD : Nat := 15
abbrev mL1 : Nat := 16
abbrev mL2 : Nat := 17
abbrev mT3 : Nat := 18
abbrev mMul : Nat := 19
abbrev mSel : Nat := 20

def optMapOrFn (sp : Nat) : LFunc :=
  [{ label := 0,
     insts := [.allocaBind mSlot sp, .store (.reg mSlot) (.reg mTag),
               .bind mGep (.gepI8 (.reg mSlot) (.const64 8#64)), .store (.reg mGep) (.reg mPay),
               .nopInst, .load mL1 (.reg mSlot), .load mL2 (.reg mGep),
               .bind mT3 (.trunc64To1 (.reg mL1)), .bind mMul (.mul64 (.reg mL2) (.const64 3#64)),
               .bind mSel (.select1 (.reg mT3) (.reg mMul) (.reg mD))],
     term := .ret (.reg mSel) }]

abbrev nSlot : Nat := 21
abbrev nGep : Nat := 22
abbrev nTagIn : Nat := 23
abbrev nPayIn : Nat := 24
abbrev nLdTag : Nat := 25
abbrev nLdPay : Nat := 26
abbrev nT1 : Nat := 27
abbrev nCmp2 : Nat := 28
abbrev nNot : Nat := 29
abbrev nSel : Nat := 30

def optIsNoneOrFn (sp : Nat) : LFunc :=
  [{ label := 0,
     insts := [.allocaBind nSlot sp, .store (.reg nSlot) (.reg nTagIn),
               .bind nGep (.gepI8 (.reg nSlot) (.const64 8#64)), .store (.reg nGep) (.reg nPayIn),
               .nopInst, .load nLdTag (.reg nSlot), .bind nT1 (.trunc64To1 (.reg nLdTag)),
               .load nLdPay (.reg nGep), .bind nCmp2 (.icmpEq64 (.reg nLdPay) (.const64 7#64)),
               .bind nNot (.xorI1True (.reg nT1)),
               .bind nSel (.select1 (.reg nNot) (.const1 true) (.reg nCmp2))],
     term := .ret (.reg nSel) }]

abbrev uSlot : Nat := 31
abbrev uGep : Nat := 32
abbrev uTagIn : Nat := 33
abbrev uPayIn : Nat := 34
abbrev uLdTag : Nat := 35
abbrev uLdPay : Nat := 36
abbrev uAdd : Nat := 37

def resUnwrapOrElseFn (sp : Nat) : LFunc :=
  [{ label := 0,
     insts := [.allocaBind uSlot sp, .store (.reg uSlot) (.reg uTagIn),
               .bind uGep (.gepI8 (.reg uSlot) (.const64 8#64)), .store (.reg uGep) (.reg uPayIn),
               .nopInst, .load uLdTag (.reg uSlot), .load uLdPay (.reg uGep),
               .bind uAdd (.add64 (.reg uLdPay) (.reg uLdTag))],
     term := .ret (.reg uAdd) }]

abbrev sArgS : Nat := 41
abbrev sArgN : Nat := 42
abbrev sSlot4 : Nat := 43
abbrev sGEP0 : Nat := 44
abbrev sLen : Nat := 45
abbrev sBase : Nat := 46
abbrev sIdxBytes : Nat := 47
abbrev sEndPtr : Nat := 48
abbrev sEmptyCond : Nat := 49
abbrev sCurPhi : Nat := 50
abbrev sLoadW : Nat := 51
abbrev sNe0 : Nat := 52
abbrev sNotNe0 : Nat := 53
abbrev sNextPtr : Nat := 54
abbrev sEqEnd : Nat := 55
abbrev sOrCond : Nat := 56
abbrev sRetVal : Nat := 57

abbrev slStart : Nat := 101
abbrev slLoop : Nat := 102
abbrev slExit : Nat := 103

def sliceStartBlk (sp : Nat) : LBlock :=
  { label := slStart,
    insts := [.allocaBind sSlot4 sp, .store (.reg sSlot4) (.reg sArgS),
              .bind sGEP0 (.gepI8 (.reg sSlot4) (.const64 8#64)), .store (.reg sGEP0) (.reg sArgN),
              .nopInst, .load sLen (.reg sGEP0), .load sBase (.reg sSlot4),
              .bind sIdxBytes (.shl64 (.reg sLen) (.const64 3#64)),
              .bind sEndPtr (.gepI8 (.reg sBase) (.reg sIdxBytes)),
              .bind sEmptyCond (.icmpEq64 (.reg sLen) (.const64 0#64))],
    term := .br (.reg sEmptyCond) slExit slLoop }

def sliceLoopBlk : LBlock :=
  { label := slLoop,
    insts := [.phi sCurPhi [(slLoop, .reg sNextPtr), (slStart, .reg sBase)],
              .load sLoadW (.reg sCurPhi),
              .bind sNe0 (.icmpNe64 (.reg sLoadW) (.const64 0#64)),
              .bind sNotNe0 (.xorI1True (.reg sNe0)),
              .bind sNextPtr (.gepI8 (.reg sCurPhi) (.const64 8#64)),
              .bind sEqEnd (.icmpEqPtr (.reg sNextPtr) (.reg sEndPtr)),
              .bind sOrCond (.select1 (.reg sNotNe0) (.const1 true) (.reg sEqEnd))],
    term := .br (.reg sOrCond) slExit slLoop }

def sliceExitBlk : LBlock :=
  { label := slExit,
    insts := [.phi sRetVal [(slStart, .const1 true), (slLoop, .reg sNe0)]],
    term := .ret (.reg sRetVal) }

def sliceAllBlocks (sp : Nat) : LFunc := [sliceStartBlk sp, sliceLoopBlk, sliceExitBlk]

/-- Byte-addressed initial slice memory mapping `s_base + 8*i` to `words[i]` (`i64` values). -/
def sliceInitMem (s_base : Nat) (words : List (BitVec 64)) : LMap :=
  match words with
  | [] => []
  | w :: ws => (s_base, LVal.i64 w) :: sliceInitMem (s_base + 8) ws

theorem sliceInitMem_lookup (words : List (BitVec 64)) (s_base j : Nat) (hj : j < words.length) :
    lookupAL (sliceInitMem s_base words) (s_base + 8 * j) = .i64 (words[j]'hj) := by
  induction words generalizing s_base j with
  | nil => simp at hj
  | cons w ws ih =>
      cases j with
      | zero =>
          simp [sliceInitMem, lookupAL]
      | succ k =>
          have hk : k < ws.length := by simp at hj; omega
          have haddr_ne : ¬ s_base = s_base + 8 * (k + 1) := by omega
          have haddr : s_base + 8 * (k + 1) = (s_base + 8) + 8 * k := by ring
          simp only [sliceInitMem, lookupAL, haddr_ne, ↓reduceIte]
          rw [haddr]
          exact ih (s_base + 8) k hk

theorem sliceInitMem_lookup_self_head (w : BitVec 64) (ws : List (BitVec 64)) (s_base : Nat) :
    lookupAL (sliceInitMem s_base (w :: ws)) s_base = .i64 w := by
  simp [sliceInitMem, lookupAL]


theorem tag_eq_zero_or_one (tag : BitVec 64) (htag : tag.toNat < 2) :
    tag = 0#64 ∨ tag = 1#64 := by
  have h : tag.toNat = 0 ∨ tag.toNat = 1 := by omega
  rcases h with h0 | h1
  · left
    apply BitVec.eq_of_toNat_eq
    rw [h0]
    rfl
  · right
    apply BitVec.eq_of_toNat_eq
    rw [h1]
    rfl

theorem runCfg_single_block_ret (k : Nat) (blk : LBlock) (st : LState) (e : LExpr)
    (hcur : st.curBlock = blk.label) (ht : blk.term = .ret e) :
    runCfg (k + 1) [blk] st = some (evalExpr (evalInsts blk.insts st).regs e) := by
  rw [runCfg_succ]
  have hs : stepBlock [blk] st =
      some (evalInsts blk.insts st, some (evalExpr (evalInsts blk.insts st).regs e)) := by
    simp [stepBlock, findBlock, hcur, ht]
  rw [hs]

/-- LLVM `count_ones_probe` fragment interpretation equals `StdRichFmtProof.popcount64`
(via `BitVec.cpop` bridge) as `i32` value, for all `u64` inputs `x` and stack slot addresses `sp`. -/
theorem llvm_count_ones_probe_eq_popcount64 (x : Aeneas.Std.U64) (sp : Nat) :
    runCfg 2 (countOnesFn sp)
      { regs := [(cArgX, LVal.i64 x.bv)], mem := [], curBlock := 0, prevBlock := 0 } =
      some (LVal.i32 (BitVec.ofNat 32 (StdRichFmtProof.popcount64 x))) := by
  have hrun := runCfg_single_block_ret 1
    { label := 0,
      insts := [.allocaBind cSlot sp, .nopInst, .store (.reg cSlot) (.reg cArgX), .nopInst,
                .load cLoad0 (.reg cSlot), .bind cCtpop1 (.ctpop64 (.reg cLoad0)),
                .bind cTrunc (.trunc64To32 (.reg cCtpop1)), .nopInst],
      term := .ret (.reg cTrunc) }
    { regs := [(cArgX, LVal.i64 x.bv)], mem := [], curBlock := 0, prevBlock := 0 }
    (.reg cTrunc) rfl rfl
  have hrun' : runCfg 2 (countOnesFn sp)
      { regs := [(cArgX, LVal.i64 x.bv)], mem := [], curBlock := 0, prevBlock := 0 } = _ := hrun
  rw [hrun']
  have hpop_le := StdRichFmtProof.popcount64_le x
  rw [StdRichFmtProof.popcount64_eq_bitvec_cpop_toNat] at hpop_le ⊢
  have hmod : x.bv.cpop.toNat % 2 ^ 32 = x.bv.cpop.toNat :=
    Nat.mod_eq_of_lt (by omega)
  simp [evalInsts, stepInst, evalExpr, lookupAL_insert_self, lookupAL_insert_ne,
        cArgX, cSlot, cLoad0, cCtpop1, cTrunc, hmod] <;> simp [lookupAL, insertAL]
  all_goals
    apply BitVec.eq_of_toNat_eq
    rw [BitVec.toNat_ofNat, BitVec.toNat_setWidth]
    have h2 : x.bv.cpop.toNat % 2^32 = x.bv.cpop.toNat := Nat.mod_eq_of_lt (by omega)
    omega

theorem llvm_opt_map_or_probe_matches_optionMapOr (tag payload d : BitVec 64) (sp : Nat)
    (htag : tag.toNat < 2) :
    ∃ (val : BitVec 64) (o : Option (BitVec 64)),
      runCfg 2 (optMapOrFn sp)
        { regs := [(mTag, LVal.i64 tag), (mPay, LVal.i64 payload), (mD, LVal.i64 d)],
          mem := [], curBlock := 0, prevBlock := 0 } = some (LVal.i64 val) ∧
        StdRichFmtProof.optionMapOr
          (StdRichFmtProof.pureFnOnce (fun x : BitVec 64 => x * 3#64)) o d () = ok val ∧
        (o = none ↔ tag.toNat = 0) := by
  have hspne : sp ≠ sp + 8 := by omega
  have hspne' : sp + 8 ≠ sp := by omega
  have hrun := runCfg_single_block_ret 1
    { label := 0,
      insts := [.allocaBind mSlot sp, .store (.reg mSlot) (.reg mTag),
                .bind mGep (.gepI8 (.reg mSlot) (.const64 8#64)), .store (.reg mGep) (.reg mPay),
                .nopInst, .load mL1 (.reg mSlot), .load mL2 (.reg mGep),
                .bind mT3 (.trunc64To1 (.reg mL1)), .bind mMul (.mul64 (.reg mL2) (.const64 3#64)),
                .bind mSel (.select1 (.reg mT3) (.reg mMul) (.reg mD))],
      term := .ret (.reg mSel) }
    { regs := [(mTag, LVal.i64 tag), (mPay, LVal.i64 payload), (mD, LVal.i64 d)],
      mem := [], curBlock := 0, prevBlock := 0 }
    (.reg mSel) rfl rfl
  have hrun' : runCfg 2 (optMapOrFn sp)
      { regs := [(mTag, LVal.i64 tag), (mPay, LVal.i64 payload), (mD, LVal.i64 d)],
        mem := [], curBlock := 0, prevBlock := 0 } = _ := hrun
  rw [hrun']
  rcases tag_eq_zero_or_one tag htag with rfl | rfl
  · refine ⟨d, none, ?_, ?_, by simp⟩
    · simp [evalInsts, stepInst, evalExpr, lookupAL_insert_self, lookupAL_insert_ne,
            mSlot, mGep, mTag, mPay, mD, mL1, mL2, mT3, mMul, mSel, BitVec.getLsbD, hspne, hspne'] <;> simp [lookupAL, insertAL, BitVec.getLsbD]
    · rw [StdRichFmtProof.optionMapOr_pureFnOnce]
  · refine ⟨payload * 3#64, some payload, ?_, ?_, by simp⟩
    · simp [evalInsts, stepInst, evalExpr, lookupAL_insert_self, lookupAL_insert_ne,
            mSlot, mGep, mTag, mPay, mD, mL1, mL2, mT3, mMul, mSel, BitVec.getLsbD, hspne, hspne'] <;> simp [lookupAL, insertAL, BitVec.getLsbD]
    · rw [StdRichFmtProof.optionMapOr_pureFnOnce]

theorem llvm_opt_is_none_or_probe_matches_optionIsNoneOr (tag payload : BitVec 64) (sp : Nat)
    (htag : tag.toNat < 2) :
    ∃ (b : Bool) (o : Option (BitVec 64)),
      runCfg 2 (optIsNoneOrFn sp)
        { regs := [(nTagIn, LVal.i64 tag), (nPayIn, LVal.i64 payload)],
          mem := [], curBlock := 0, prevBlock := 0 } = some (LVal.i1 b) ∧
        StdRichFmtProof.optionIsNoneOr
          (StdRichFmtProof.pureFnOnce (fun x : BitVec 64 => x == 7#64)) o () = ok b ∧
        (o = none ↔ tag.toNat = 0) := by
  have hspne : sp ≠ sp + 8 := by omega
  have hspne' : sp + 8 ≠ sp := by omega
  have hrun := runCfg_single_block_ret 1
    { label := 0,
      insts := [.allocaBind nSlot sp, .store (.reg nSlot) (.reg nTagIn),
                .bind nGep (.gepI8 (.reg nSlot) (.const64 8#64)), .store (.reg nGep) (.reg nPayIn),
                .nopInst, .load nLdTag (.reg nSlot), .bind nT1 (.trunc64To1 (.reg nLdTag)),
                .load nLdPay (.reg nGep), .bind nCmp2 (.icmpEq64 (.reg nLdPay) (.const64 7#64)),
                .bind nNot (.xorI1True (.reg nT1)),
                .bind nSel (.select1 (.reg nNot) (.const1 true) (.reg nCmp2))],
      term := .ret (.reg nSel) }
    { regs := [(nTagIn, LVal.i64 tag), (nPayIn, LVal.i64 payload)],
      mem := [], curBlock := 0, prevBlock := 0 }
    (.reg nSel) rfl rfl
  have hrun' : runCfg 2 (optIsNoneOrFn sp)
      { regs := [(nTagIn, LVal.i64 tag), (nPayIn, LVal.i64 payload)],
        mem := [], curBlock := 0, prevBlock := 0 } = _ := hrun
  rw [hrun']
  rcases tag_eq_zero_or_one tag htag with rfl | rfl
  · refine ⟨true, none, ?_, ?_, by simp⟩
    · simp [evalInsts, stepInst, evalExpr, lookupAL_insert_self, lookupAL_insert_ne,
            nSlot, nGep, nTagIn, nPayIn, nLdTag, nLdPay, nT1, nCmp2, nNot, nSel, BitVec.getLsbD, hspne, hspne'] <;> simp [lookupAL, insertAL, BitVec.getLsbD]
    · rw [StdRichFmtProof.optionIsNoneOr_pureFnOnce]
  · refine ⟨payload == 7#64, some payload, ?_, ?_, by simp⟩
    · simp [evalInsts, stepInst, evalExpr, lookupAL_insert_self, lookupAL_insert_ne,
            nSlot, nGep, nTagIn, nPayIn, nLdTag, nLdPay, nT1, nCmp2, nNot, nSel, BitVec.getLsbD, hspne, hspne'] <;> simp [lookupAL, insertAL, BitVec.getLsbD]
    · rw [StdRichFmtProof.optionIsNoneOr_pureFnOnce]

theorem llvm_res_unwrap_or_else_probe_matches_model (tag payload : BitVec 64) (sp : Nat)
    (htag : tag.toNat < 2) :
    ∃ (val : BitVec 64) (r : core.result.Result (BitVec 64) (BitVec 64)),
      runCfg 2 (resUnwrapOrElseFn sp)
        { regs := [(uTagIn, LVal.i64 tag), (uPayIn, LVal.i64 payload)],
          mem := [], curBlock := 0, prevBlock := 0 } = some (LVal.i64 val) ∧
        StdRichFmtProof.resultUnwrapOrElse
          (StdRichFmtProof.pureFnOnce (fun e : BitVec 64 => e + 1#64)) r () = ok val ∧
        ((∃ v, r = core.result.Result.Ok v) ↔ tag.toNat = 0) := by
  have hspne : sp ≠ sp + 8 := by omega
  have hspne' : sp + 8 ≠ sp := by omega
  have hrun := runCfg_single_block_ret 1
    { label := 0,
      insts := [.allocaBind uSlot sp, .store (.reg uSlot) (.reg uTagIn),
                .bind uGep (.gepI8 (.reg uSlot) (.const64 8#64)), .store (.reg uGep) (.reg uPayIn),
                .nopInst, .load uLdTag (.reg uSlot), .load uLdPay (.reg uGep),
                .bind uAdd (.add64 (.reg uLdPay) (.reg uLdTag))],
      term := .ret (.reg uAdd) }
    { regs := [(uTagIn, LVal.i64 tag), (uPayIn, LVal.i64 payload)],
      mem := [], curBlock := 0, prevBlock := 0 }
    (.reg uAdd) rfl rfl
  have hrun' : runCfg 2 (resUnwrapOrElseFn sp)
      { regs := [(uTagIn, LVal.i64 tag), (uPayIn, LVal.i64 payload)],
        mem := [], curBlock := 0, prevBlock := 0 } = _ := hrun
  rw [hrun']
  rcases tag_eq_zero_or_one tag htag with rfl | rfl
  · refine ⟨payload, core.result.Result.Ok payload, ?_, ?_, ?_⟩
    · simp [evalInsts, stepInst, evalExpr, lookupAL_insert_self, lookupAL_insert_ne,
            uSlot, uGep, uTagIn, uPayIn, uLdTag, uLdPay, uAdd, hspne, hspne'] <;> simp [lookupAL, insertAL, BitVec.getLsbD]
    · rfl
    · simp
  · refine ⟨payload + 1#64, core.result.Result.Err payload, ?_, ?_, ?_⟩
    · simp [evalInsts, stepInst, evalExpr, lookupAL_insert_self, lookupAL_insert_ne,
            uSlot, uGep, uTagIn, uPayIn, uLdTag, uLdPay, uAdd, hspne, hspne'] <;> simp [lookupAL, insertAL, BitVec.getLsbD]
    · rfl
    · simp

abbrev loopPhiIn : List (Nat × LExpr) := [(slLoop, .reg sNextPtr), (slStart, .reg sBase)]
abbrev exitPhiIn : List (Nat × LExpr) := [(slStart, .const1 true), (slLoop, .reg sNe0)]

theorem sliceLoop_step (sp : Nat) (st : LState) (curBase endAddr : Nat) (w : BitVec 64)
    (hcb : st.curBlock = slLoop)
    (hphi : evalExpr st.regs (lookupIncoming st.prevBlock
      [(slLoop, .reg sNextPtr), (slStart, .reg sBase)]) = .ptr curBase)
    (hend : lookupAL st.regs sEndPtr = .ptr endAddr)
    (hload : lookupAL st.mem curBase = .i64 w) :
    ∃ st1, stepBlock (sliceAllBlocks sp) st = some (st1, none) ∧
      st1.prevBlock = slLoop ∧ st1.mem = st.mem ∧
      lookupAL st1.regs sNextPtr = .ptr (curBase + 8) ∧
      lookupAL st1.regs sNe0 = .i1 (w != 0#64) ∧
      lookupAL st1.regs sEndPtr = .ptr endAddr ∧
      (w = 0#64 → st1.curBlock = slExit) ∧
      (endAddr = curBase + 8 → st1.curBlock = slExit) ∧
      (w ≠ 0#64 → endAddr ≠ curBase + 8 → st1.curBlock = slLoop) := by
  have hmemF : (evalInsts sliceLoopBlk.insts st).mem = st.mem := by
    simp [sliceLoopBlk, evalInsts, stepInst, evalExpr, lookupAL, insertAL,
          sCurPhi, sNextPtr, sLoadW, sNe0, sNotNe0, sEqEnd, sOrCond, hend, hphi, hload]
  have hnextF : lookupAL (evalInsts sliceLoopBlk.insts st).regs sNextPtr = .ptr (curBase + 8) := by
    simp [sliceLoopBlk, evalInsts, stepInst, evalExpr, lookupAL, insertAL,
          sCurPhi, sNextPtr, sLoadW, sNe0, sNotNe0, sEqEnd, sOrCond, hend, hphi, hload]
  have hne0F : lookupAL (evalInsts sliceLoopBlk.insts st).regs sNe0 = .i1 (w != 0#64) := by
    simp [sliceLoopBlk, evalInsts, stepInst, evalExpr, lookupAL, insertAL,
          sCurPhi, sNextPtr, sLoadW, sNe0, sNotNe0, sEqEnd, sOrCond, hend, hphi, hload]
  have horF : evalExpr (evalInsts sliceLoopBlk.insts st).regs (.reg sOrCond) =
      .i1 (decide (w = 0#64) || (curBase + 8 == endAddr)) := by
    simp [sliceLoopBlk, evalInsts, stepInst, evalExpr, lookupAL, insertAL,
          sCurPhi, sNextPtr, sLoadW, sNe0, sNotNe0, sEqEnd, sOrCond, hend, hphi, hload] <;>
      by_cases hw : w = 0#64 <;> simp [hw]
  have hstep : stepBlock (sliceAllBlocks sp) st =
      some ({ evalInsts sliceLoopBlk.insts st with prevBlock := st.curBlock, curBlock := if (decide (w = 0#64) || (curBase + 8 == endAddr)) then slExit else slLoop }, none) := by
    have hfb : findBlock st.curBlock (sliceAllBlocks sp) = some sliceLoopBlk := by
      rw [hcb]
      rfl
    rw [stepBlock, hfb]
    dsimp only
    rw [show sliceLoopBlk.term = LTerm.br (.reg sOrCond) slExit slLoop from rfl]
    dsimp only
    rw [horF]
  have hendF : lookupAL (evalInsts sliceLoopBlk.insts st).regs sEndPtr = .ptr endAddr := by
    simp [sliceLoopBlk, evalInsts, stepInst, evalExpr, lookupAL, insertAL,
          sCurPhi, sNextPtr, sLoadW, sNe0, sNotNe0, sEqEnd, sOrCond, hend, hphi, hload]
  refine ⟨_, hstep, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · simp [hcb]
  · simp [hmemF]
  · simpa using hnextF
  · simpa using hne0F
  · simpa using hendF
  · intro hw0
    simp [hw0]
  · intro heq
    have hnat : (curBase + 8 == endAddr) = true := by simp [heq]
    simp [heq, hnat]
  · intro hw hne
    have hbeq : (curBase + 8 == endAddr) = false := by simp [Ne.symm hne]
    simp [hw, hbeq]

theorem sliceExit_run_from_loop (sp k : Nat) (st : LState)
    (hcb : st.curBlock = slExit) (hpb : st.prevBlock = slLoop) :
    runCfg (k + 1) (sliceAllBlocks sp) st = some (lookupAL st.regs sNe0) := by
  have hstep : stepBlock (sliceAllBlocks sp) st =
      some (evalInsts sliceExitBlk.insts st, some (lookupAL st.regs sNe0)) := by
    simp [stepBlock, hcb, sliceAllBlocks, findBlock, sliceStartBlk, sliceLoopBlk, sliceExitBlk, LBlock.label, LBlock.insts, LBlock.term, evalInsts, stepInst, evalExpr,
          lookupIncoming, lookupAL, insertAL, hpb, slLoop, slStart, slExit, sRetVal, sNe0]
  exact runCfg_of_ret_step k (sliceAllBlocks sp) st _ _ hstep

theorem sliceExit_run_from_start (sp k : Nat) (st : LState)
    (hcb : st.curBlock = slExit) (hpb : st.prevBlock = slStart) :
    runCfg (k + 1) (sliceAllBlocks sp) st = some (.i1 true) := by
  have hstep : stepBlock (sliceAllBlocks sp) st =
      some (evalInsts sliceExitBlk.insts st, some (.i1 true)) := by
    simp [stepBlock, hcb, sliceAllBlocks, findBlock, sliceStartBlk, sliceLoopBlk, sliceExitBlk, LBlock.label, LBlock.insts, LBlock.term, evalInsts, stepInst, evalExpr,
          lookupIncoming, lookupAL, insertAL, hpb, slLoop, slStart, slExit, sRetVal, sNe0]
  exact runCfg_of_ret_step k (sliceAllBlocks sp) st _ _ hstep



theorem nthOpt_lt_of_some {α : Type _} (l : List α) (j : Nat) (v : α) (h : nthOpt l j = some v) :
    j < l.length := by
  induction l generalizing j with
  | nil => simp [nthOpt] at h
  | cons a l ih =>
      cases j with
      | zero => simp
      | succ k =>
          have hk : nthOpt l k = some v := h
          have := ih k hk
          simp only [List.length_cons]
          omega

theorem sliceInitMem_lookup_nthOpt (words : List (BitVec 64)) (s_base j : Nat) (v : BitVec 64)
    (hv : nthOpt words j = some v) :
    lookupAL (sliceInitMem s_base words) (s_base + 8 * j) = .i64 v := by
  induction words generalizing s_base j with
  | nil => simp [nthOpt] at hv
  | cons w ws ih =>
      cases j with
      | zero =>
          simp only [nthOpt, Option.some.injEq] at hv
          subst v
          exact sliceInitMem_lookup_self_head w ws s_base
      | succ k =>
          have hws : nthOpt ws k = some v := hv
          have haddr_ne : ¬ s_base = s_base + 8 * (k + 1) := by omega
          have haddr : s_base + 8 * (k + 1) = (s_base + 8) + 8 * k := by ring
          simp only [sliceInitMem, lookupAL, haddr_ne, ↓reduceIte]
          rw [haddr]
          exact ih (s_base + 8) k hws

theorem shl3_toNat (w : BitVec 64) (hw : w.toNat < 1152921504606846976) :
    (w <<< (3#64 : BitVec 64)).toNat = w.toNat * 8 := by
  have h1 : (w <<< (3#64 : BitVec 64)).toNat = (w.toNat * 8) % 2 ^ 64 := by
    simp [Nat.shiftLeft_eq, Nat.mul_comm]
  rw [h1]
  apply Nat.mod_eq_of_lt
  have hw' : w.toNat < 2 ^ 60 := by exact hw
  have hmul : w.toNat * 8 < 2 ^ 60 * 8 := Nat.mul_lt_mul_of_pos_right hw' (by decide)
  have hpow : 2 ^ 60 * 8 = 2 ^ 63 := by decide
  have hlt64 : (2 : Nat) ^ 63 < 2 ^ 64 := by decide
  omega

theorem sliceStart_step (sp s_base : Nat) (lenW : BitVec 64) (initMem : LMap) :
    ∃ st1, stepBlock (sliceAllBlocks sp)
        { regs := [(sArgS, .ptr s_base), (sArgN, .i64 lenW)], mem := initMem,
          curBlock := slStart, prevBlock := slStart } = some (st1, none) ∧
      st1.prevBlock = slStart ∧
      (lenW = 0#64 → st1.curBlock = slExit) ∧
      (lenW ≠ 0#64 → st1.curBlock = slLoop) ∧
      lookupAL st1.regs sBase = .ptr s_base ∧
      lookupAL st1.regs sEndPtr = .ptr (s_base + (lenW <<< (3#64 : BitVec 64)).toNat) ∧
      (∀ (addr : Nat), addr ≠ sp → addr ≠ sp + 8 →
        lookupAL st1.mem addr = lookupAL initMem addr) := by
  let initSt : LState :=
    { regs := [(sArgS, .ptr s_base), (sArgN, .i64 lenW)], mem := initMem, curBlock := slStart, prevBlock := slStart }
  let stF := evalInsts (sliceStartBlk sp).insts initSt
  have hbaseF : lookupAL stF.regs sBase = .ptr s_base := by
    simp [stF, initSt, sliceStartBlk, evalInsts, stepInst, evalExpr, lookupAL, insertAL,
          sSlot4, sArgS, sArgN, sGEP0, sLen, sBase, sIdxBytes, sEndPtr, sEmptyCond]
  have hendF : lookupAL stF.regs sEndPtr = .ptr (s_base + (lenW <<< (3#64 : BitVec 64)).toNat) := by
    simp [stF, initSt, sliceStartBlk, evalInsts, stepInst, evalExpr, lookupAL, insertAL,
          sSlot4, sArgS, sArgN, sGEP0, sLen, sBase, sIdxBytes, sEndPtr, sEmptyCond]
  have hcondF : evalExpr stF.regs (.reg sEmptyCond) = .i1 (lenW == 0#64) := by
    simp [stF, initSt, sliceStartBlk, evalInsts, stepInst, evalExpr, lookupAL, insertAL,
          sSlot4, sArgS, sArgN, sGEP0, sLen, sBase, sIdxBytes, sEndPtr, sEmptyCond]
  have hstep : stepBlock (sliceAllBlocks sp) initSt =
      some ({ stF with prevBlock := initSt.curBlock,
                       curBlock := if (lenW == 0#64) then slExit else slLoop }, none) := by
    have hfb : findBlock initSt.curBlock (sliceAllBlocks sp) = some (sliceStartBlk sp) := by
      rw [show initSt.curBlock = slStart from rfl]
      rfl
    rw [stepBlock, hfb]
    dsimp only
    rw [show (sliceStartBlk sp).term = LTerm.br (.reg sEmptyCond) slExit slLoop from rfl]
    dsimp only
    rw [hcondF]
  refine ⟨_, hstep, ?_, ?_, ?_, hbaseF, hendF, ?_⟩
  · simp [stF, initSt]
  · intro h0
    simp [h0]
  · intro hn0
    have hb : (lenW == 0#64) = false := by simp [hn0]
    simp [hb]
  · intro addr hne1 hne2
    have hne2' : sp + 8 ≠ addr := Ne.symm hne2
    have hne1' : sp ≠ addr := Ne.symm hne1
    simp [stF, initSt, sliceStartBlk, evalInsts, stepInst, evalExpr, lookupAL, insertAL,
          sSlot4, sArgS, sArgN, sGEP0, sLen, sBase, sIdxBytes, sEndPtr, sEmptyCond,
          hne1, hne2, hne1', hne2']


theorem sliceLoop_run_fuel (sp fuel : Nat) (rem : List (BitVec 64)) (curBase endAddr : Nat) (st : LState)
    (hlen : rem.length + 1 ≤ fuel)
    (hne : 0 < rem.length)
    (hcb : st.curBlock = slLoop)
    (hprev : (st.prevBlock = slStart ∧ lookupAL st.regs sBase = .ptr curBase) ∨
             (st.prevBlock = slLoop ∧ lookupAL st.regs sNextPtr = .ptr curBase))
    (hend : lookupAL st.regs sEndPtr = .ptr endAddr)
    (hend_eq : endAddr = curBase + 8 * rem.length)
    (hload : ∀ (j : Nat) (v : BitVec 64), nthOpt rem j = some v →
        lookupAL st.mem (curBase + 8 * j) = .i64 v) :
    runCfg fuel (sliceAllBlocks sp) st =
      some (.i1 (rem.all (fun w => w != 0#64))) := by
  induction fuel generalizing rem curBase st with
  | zero => omega
  | succ f ih =>
      cases rem with
      | nil => simp at hne
      | cons w ws =>
          have hw0 : nthOpt (w :: ws) 0 = some w := rfl
          have hload_hd : lookupAL st.mem curBase = .i64 w := by
            have h0 := hload 0 w hw0
            simpa using h0
          have hphi : evalExpr st.regs (lookupIncoming st.prevBlock
              [(slLoop, .reg sNextPtr), (slStart, .reg sBase)]) = .ptr curBase := by
            rcases hprev with ⟨hps, hsb⟩ | ⟨hpl, hsn⟩
            · simp [hps, lookupIncoming, evalExpr, slLoop, slStart, sBase, hsb]
            · simp [hpl, lookupIncoming, evalExpr, slLoop, slStart, sNextPtr, hsn]
          obtain ⟨st1, hstep, hpb1, hmem1, hnext1, hne01, hend1, hexit_w, hexit_end, hcont⟩ :=
            sliceLoop_step sp st curBase endAddr w hcb hphi hend hload_hd
          have hf_pos : 0 < f := by simp only [List.length_cons] at hlen; omega
          have hexit_run_f (hcb1 : st1.curBlock = slExit) :
              runCfg f (sliceAllBlocks sp) st1 = some (.i1 (w != 0#64)) := by
            obtain ⟨n, hn⟩ : ∃ n, f = n + 1 := ⟨f - 1, by omega⟩
            rw [hn]
            have hr := sliceExit_run_from_loop sp n st1 hcb1 hpb1
            rw [hne01] at hr
            exact hr
          by_cases hws : ws = []
          · subst ws
            have hne_one : endAddr = curBase + 8 := by simpa using hend_eq
            have hcb1 : st1.curBlock = slExit := hexit_end hne_one
            rw [runCfg_of_cont_step f (sliceAllBlocks sp) st st1 hstep,
                hexit_run_f hcb1]
            simp
          · by_cases hw : w = 0#64
            · have hcb1 : st1.curBlock = slExit := hexit_w hw
              rw [runCfg_of_cont_step f (sliceAllBlocks sp) st st1 hstep,
                  hexit_run_f hcb1]
              simp [List.all_cons, hw]
            · have hne_end : endAddr ≠ curBase + 8 := by
                intro heq
                have hlen0 : ws.length = 0 := by
                  have he := hend_eq
                  simp only [List.length_cons] at he
                  omega
                exact hws (by simpa using hlen0)
              have hcb1 : st1.curBlock = slLoop := hcont hw hne_end
              have hlen_ws : ws.length + 1 ≤ f := by
                simp only [List.length_cons] at hlen
                omega
              have hne_ws : 0 < ws.length := by
                cases ws with
                | nil => exact (hws rfl).elim
                | cons a b => simp
              have hend_eq_ws : endAddr = (curBase + 8) + 8 * ws.length := by
                have he := hend_eq
                simp only [List.length_cons] at he
                omega
              have hload_ws : ∀ (j : Nat) (v : BitVec 64), nthOpt ws j = some v →
                  lookupAL st1.mem ((curBase + 8) + 8 * j) = .i64 v := by
                intro j v hj
                rw [hmem1]
                have hl := hload (j + 1) v hj
                have haddr : (curBase + 8) + 8 * j = curBase + 8 * (j + 1) := by ring
                rw [haddr]
                exact hl
              rw [runCfg_of_cont_step f (sliceAllBlocks sp) st st1 hstep]
              have hIH := ih (rem := ws) (curBase := curBase + 8) (st := st1)
                (hlen := hlen_ws) (hne := hne_ws) (hcb := hcb1)
                (hprev := Or.inr ⟨hpb1, hnext1⟩) (hend := hend1)
                (hend_eq := hend_eq_ws) (hload := hload_ws)
              rw [hIH]
              simp [List.all_cons, hw]

theorem llvm_slice_all_probe_run (words : List (BitVec 64)) (sp s_base : Nat)
    (hn_range : words.length < 1152921504606846976)
    (hspdisj : sp + 16 ≤ s_base ∨ s_base + 8 * words.length ≤ sp) :
    runCfg (words.length + 4) (sliceAllBlocks sp)
      { regs := [(sArgS, .ptr s_base), (sArgN, .i64 (BitVec.ofNat 64 words.length))],
        mem := sliceInitMem s_base words, curBlock := slStart, prevBlock := slStart } =
      some (.i1 (words.all (fun w => w != 0#64))) := by
  obtain ⟨st1, hstep0, hpb0, hex0, hlp0, hbase1, hend1, hmem_keep⟩ :=
    sliceStart_step sp s_base (BitVec.ofNat 64 words.length) (sliceInitMem s_base words)
  have hlenW_nat : (BitVec.ofNat 64 words.length).toNat = words.length := by
    rw [BitVec.toNat_ofNat]
    apply Nat.mod_eq_of_lt
    have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
    omega
  have hf0 : words.length + 4 = (words.length + 3) + 1 := by omega
  rw [hf0, runCfg_of_cont_step (words.length + 3) (sliceAllBlocks sp) _ st1 hstep0]
  cases words with
  | nil =>
      have hlen0 : (BitVec.ofNat 64 ([] : List (BitVec 64)).length) = (0#64 : BitVec 64) := by decide
      have hcb1 : st1.curBlock = slExit := hex0 hlen0
      have hf1 : ([] : List (BitVec 64)).length + 3 = (2 + 1 : Nat) := by decide
      rw [hf1, sliceExit_run_from_start sp 2 st1 hcb1 hpb0]
      rfl
  | cons w ws =>
      have hlen_ne : (BitVec.ofNat 64 (w :: ws).length) ≠ (0#64 : BitVec 64) := by
        intro he
        have htn := congrArg BitVec.toNat he
        rw [hlenW_nat] at htn
        simp at htn
      have hcb1 : st1.curBlock = slLoop := hlp0 hlen_ne
      have hsh : ((BitVec.ofNat 64 (w :: ws).length) <<< (3#64 : BitVec 64)).toNat = (w :: ws).length * 8 := by
        rw [shl3_toNat _ (by omega), hlenW_nat]
      have hend_st1 : lookupAL st1.regs sEndPtr = .ptr (s_base + 8 * (w :: ws).length) := by
        rw [hend1, hsh]
        congr 2
        omega
      have hload_st1 : ∀ (j : Nat) (v : BitVec 64), nthOpt (w :: ws) j = some v →
          lookupAL st1.mem (s_base + 8 * j) = .i64 v := by
        intro j v hj
        have hjlt : j < (w :: ws).length := nthOpt_lt_of_some _ j v hj
        have hjm := Nat.mul_le_mul_right 8 (show j ≤ (w :: ws).length by omega)
        have hne_sp : s_base + 8 * j ≠ sp ∧ s_base + 8 * j ≠ sp + 8 := by
          rcases hspdisj with hd | hd
          · omega
          · omega
        rw [hmem_keep (s_base + 8 * j) hne_sp.1 hne_sp.2]
        exact sliceInitMem_lookup_nthOpt (w :: ws) s_base j v hj
      have hlen_loop : (w :: ws).length + 1 ≤ (w :: ws).length + 3 := by omega
      have hne_loop : 0 < (w :: ws).length := by simp
      have hrun := sliceLoop_run_fuel sp ((w :: ws).length + 3) (w :: ws) s_base
        (s_base + 8 * (w :: ws).length) st1 hlen_loop hne_loop hcb1
        (Or.inl ⟨hpb0, hbase1⟩) hend_st1 rfl hload_st1
      rw [hrun]

theorem llvm_slice_all_probe_matches_sliceIterAllModel (words : List (BitVec 64)) (sp s_base : Nat)
    (it : Aeneas.Std.core.slice.iter.Iter (BitVec 64))
    (hit_slice : it.slice.val = words) (hit_i : it.i = 0)
    (hn_range : words.length < 1152921504606846976)
    (hspdisj : sp + 16 ≤ s_base ∨ s_base + 8 * words.length ≤ sp) :
    runCfg (words.length + 4) (sliceAllBlocks sp)
      { regs := [(sArgS, .ptr s_base), (sArgN, .i64 (BitVec.ofNat 64 words.length))],
        mem := sliceInitMem s_base words, curBlock := slStart, prevBlock := slStart } =
      some (.i1 (words.all (fun w => w != 0#64))) ∧
    StdRichFmtProof.sliceIterAllModel
      (StdRichFmtProof.pureFnMutBool (fun w : BitVec 64 => w != 0#64)) it () =
      ok ((words.all (fun w => w != 0#64)), it) := by
  refine ⟨llvm_slice_all_probe_run words sp s_base hn_range hspdisj, ?_⟩
  rw [StdRichFmtProof.sliceIterAllModel_pureFnMut]
  rw [hit_slice, hit_i, List.drop_zero]

end LlvmFrag
