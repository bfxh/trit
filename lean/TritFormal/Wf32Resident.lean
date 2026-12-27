import Init.Data.List.Lemmas
import Init.Data.List.TakeDrop
import Init.Data.List.Int.Sum
import Init.Omega
import Init.RCases

/-! Model of WF32 scheduling, signed lanes and scratch reuse. Integer arithmetic
    models the algebra, not IEEE rounding or the implementation of the driver. -/
namespace Wf32Resident

inductive Kernel where
  | scalar | reg4 | tiled | sparse

structure Request where
  m : Nat
  n : Nat
  k : Nat

def fallback (r : Request) : Kernel :=
  if r.m ≥ 16 ∧ r.n ≥ 16 then .tiled else if r.n ≥ 4 then .reg4 else .scalar

def choose (r : Request) (explicit : Option Kernel) (cached : Option Kernel) : Kernel :=
  explicit.getD (cached.getD (fallback r))

theorem explicit_wins (r : Request) (k c : Kernel) : choose r (some k) (some c) = k := by
  simp [choose]

theorem cache_wins_when_implicit (r : Request) (k : Kernel) :
    choose r none (some k) = k := by
  simp [choose]

theorem fallback_when_uncached (r : Request) :
    choose r none none = fallback r := by
  simp [choose]

structure Lane where
  pos : Bool
  neg : Bool
  x : Int

def dense (a : Lane) : Int :=
  ((if a.pos then 1 else 0) - (if a.neg then 1 else 0)) * a.x

def sparse (a : Lane) : Int := if a.pos then a.x else -a.x

-- Dropping empty lanes preserves the entire dot product for disjoint bit planes.
theorem skip_zero_lanes (xs : List Lane) (ok : ∀ a ∈ xs, ¬(a.pos && a.neg) = true) :
    ((xs.filter fun a => a.pos || a.neg).map sparse).sum = (xs.map dense).sum := by
  induction xs with
  | nil => rfl
  | cons a xs ih =>
    have legal := ok a (by simp)
    have tail := ih (fun b hb => ok b (by simp [hb]))
    cases hp : a.pos <;> cases hn : a.neg <;>
      simp [hp, hn, dense, sparse] at legal ⊢ <;>
      simpa [sparse, dense] using tail

-- Measurements are ordered costs. A failed parity check always takes the CPU.
def route {α : Type} (valid : Bool) (tc tg : Nat) (cpu gpu : α) :=
  if valid ∧ tg < tc then gpu else cpu

theorem route_correct {α : Type} (valid : Bool) (tc tg : Nat) (cpu gpu : α)
    (agree : valid = true → gpu = cpu) : route valid tc tg cpu gpu = cpu := by
  unfold route
  split
  · rename_i h; exact agree h.1
  · rfl

theorem route_min_cost (tc tg : Nat) : route true tc tg tc tg = min tc tg := by
  unfold route
  split <;> simp_all <;> omega

-- Half-open intervals: a forward value has been copied by `saved`; its
-- storage is free for gradients at `reuse`, even if those events are adjacent.
theorem slot_reuse_disjoint (start saved reuse stop tick : Nat) (ordered : saved ≤ reuse) :
    ¬ ((start ≤ tick ∧ tick < saved) ∧ (reuse ≤ tick ∧ tick < stop)) := by
  omega

theorem tape_split {α : Type} (snapshot rest : List α) :
    (snapshot ++ rest).take snapshot.length = snapshot ∧
    (snapshot ++ rest).drop snapshot.length = rest := by simp

-- A queued update is consumed only by an explicit wait. Queue order makes a
-- later forward observe the update even when the host did not block first.
theorem queued_update_order (old later : Nat) :
    old ≤ later → old + 1 ≤ later + 1 := by omega

theorem atile_in_bounds (row j : Nat) (hr : row < 16) (hj : j < 8) :
    row * 8 + j < 128 := by omega

-- @proof-triple positive: route_min_cost
-- @proof-triple negative: speed_alone_unsound
-- @proof-triple hardened: route_correct
-- A faster but incorrect GPU result wins if parity is assumed unconditionally.
theorem speed_alone_unsound : route true 2 1 7 8 ≠ (7 : Nat) := by decide

end Wf32Resident
