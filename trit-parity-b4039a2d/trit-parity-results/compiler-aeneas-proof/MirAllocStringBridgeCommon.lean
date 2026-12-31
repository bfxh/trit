import MirAllocParser
import MirStrCore

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxRecDepth 200000
set_option maxHeartbeats 200000000

namespace MirAlloc

theorem lineCodesOfStr_eq_fn : MirAlloc.lineCodesOfStr = MirFull.lineCodesOfStr := by rfl

def parseMirAllocStringLines (fid : Nat) (ls : List String) : Option Func :=
  parseMirAllocLines fid (ls.map MirAlloc.lineCodesOfStr)

def memNatB (x : Nat) (l : List Nat) : Bool :=
  match l with
  | [] => false
  | y :: ys => (x == y) || memNatB x ys

theorem memNatB_iff (x : Nat) (l : List Nat) : memNatB x l = true ↔ x ∈ l := by
  induction l with
  | nil => simp [memNatB]
  | cons y ys ih => simp [memNatB, ih, List.mem_cons]

def allNoNlB (lss : List (List Nat)) : Bool :=
  match lss with
  | [] => true
  | l :: rest => (!memNatB 10 l) && allNoNlB rest

theorem allNoNlB_true_mem (lss : List (List Nat)) (h : allNoNlB lss = true) : ∀ l, l ∈ lss → (10 : Nat) ∉ l := by
  induction lss with
  | nil => intro l hl; simp at hl
  | cons l0 rest ih =>
      intro x hx
      simp only [allNoNlB, Bool.and_eq_true] at h
      have hl1 : (!memNatB 10 l0) = true := h.1
      have hrest : allNoNlB rest = true := h.2
      have hx' : x = l0 ∨ x ∈ rest := List.mem_cons.mp hx
      cases hx' with
      | inl heq =>
          subst x
          intro hcon
          have hm : memNatB 10 l0 = true := (memNatB_iff 10 l0).mpr hcon
          rw [hm] at hl1
          simp at hl1
      | inr hmem => exact ih hrest x hmem

theorem map_lcl_eq_map_mirfull (ls : List String) :
    ls.map MirAlloc.lineCodesOfStr = ls.map MirFull.lineCodesOfStr :=
  congrArg (fun f => List.map f ls) lineCodesOfStr_eq_fn

end MirAlloc
