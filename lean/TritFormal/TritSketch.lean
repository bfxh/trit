/- Nonadaptive XOR sketches on legal trits. Any collision on the virtual
   four-symbol space can be transported to a separating legal pair. -/
import Init.Data.List.Perm
import Init.Data.List.Nat.Pairwise
import Init.Data.List.Pairwise
import Init.Data.List.FinRange
import TritFormal.TritParity
import Init.RCases
import Init.Omega
import Init.NotationExtra

namespace TritFormal.TritParity
namespace Sketch

variable {n k : Nat}
abbrev Query (m k : Nat) := Fin k → Mask m
abbrev Bits (k : Nat) := Fin k → Bool
def answers (qs : Query n k) (x : Row n) : Bits k := fun i => dot (qs i) x

def readAll (n : Nat) : Query n (n+n) := fun i =>
  if h : i.val < n then wire ⟨i.val, h⟩ (· == 1)
  else wire ⟨i.val - n, by omega⟩ (· == 2)

def decode (z : Bits (n+n)) : D := total (m := n) (fun i =>
  if z ⟨i.val, by omega⟩ then 1 else if z ⟨n + i.val, by omega⟩ then 2 else 0)

-- @proof-triple positive: read_all_correct
theorem read_all_correct (x : Row n) : decode (answers (readAll n) x) = total x := by
  apply congrArg total
  funext i
  simp only [answers, readAll, dite_eq_left i.isLt, dite_eq_right (Nat.not_lt.mpr (Nat.le_add_right n i.val)),
    read_wire, Nat.add_sub_cancel_left]
  exact (by decide : ∀ a : D, (if a == 1 then 1 else if a == 2 then 2 else 0) = a) (x i)

abbrev V (m : Nat) := Fin m → Fin 4

/-- Extend each local table affinely. This assigns no target to illegal words. -/
def ext (f : D → Bool) (a : Fin 4) : Bool :=
  if a = 0 then f 0 else if a = 1 then f 1 else if a = 2 then f 2 else f 0 ^^ f 1 ^^ f 2

def virtual : {m : Nat} → Mask m → V m → Bool
  | 0, _, _ => false
  | _+1, q, x => ext (q 0) (x 0) ^^ virtual (rest q) (rest x)

private def table (x y z : Bool) (d : D) := if d = 0 then x else if d = 1 then y else z

private theorem local_pair (u v : Fin 4) : ∃ a b : D, (a = b → u = v) ∧
    ∀ f : D → Bool, (f a ^^ f b) = (ext f u ^^ ext f v) := by
  have h : ∀ i j : Fin 4, ∃ a b : D, (a = b → i = j) ∧ ∀ x y z : Bool,
      let f := table x y z; (f a ^^ f b) = (ext f i ^^ ext f j) := by decide
  obtain ⟨a,b,e,hp⟩ := h u v
  refine ⟨a,b,e,fun f => ?_⟩
  have eq : table (f 0) (f 1) (f 2) = f := by
    funext d
    have hd : d = 0 ∨ d = 1 ∨ d = 2 := (by decide : ∀ i : D, i = 0 ∨ i = 1 ∨ i = 2) d
    rcases hd with rfl | rfl | rfl <;> rfl
  have t := hp (f 0) (f 1) (f 2)
  dsimp only at t
  rwa [eq] at t

private theorem prepend {u v : V (n+1)} {x y : Row n} {a b : D}
    (hh : ∀ f : D → Bool, (f a ^^ f b) = (ext f (u 0) ^^ ext f (v 0)))
    (ht : ∀ q, (dot q x ^^ dot q y) = (virtual q (rest u) ^^ virtual q (rest v)))
    (q : Mask (n+1)) : (dot q (Fin.cases a x) ^^ dot q (Fin.cases b y)) =
      (virtual q u ^^ virtual q v) := by
  have e (c : D) (z : Row n) : rest (Fin.cases c z) = z := by funext i; simp [rest]
  have sw : ∀ A B C D : Bool, ((A ^^ B) ^^ (C ^^ D)) = ((A ^^ C) ^^ (B ^^ D)) := by decide
  simp only [dot, virtual, Fin.cases_zero, e]
  rw [sw, hh, ht, sw]

/-- Simultaneous for *all* masks. The orientation chosen at one position
    prevents cancellation of a nonzero change in the desired residue. -/
theorem transport (u v : V n) : ∃ x y : Row n, (total x = total y → u = v) ∧
    ∀ q, (dot q x ^^ dot q y) = (virtual q u ^^ virtual q v) := by
  induction n with
  | zero => exact ⟨Fin.elim0, Fin.elim0, fun _ => by funext i; exact Fin.elim0 i, fun _ => rfl⟩
  | succ n ih =>
    obtain ⟨x,y,he,ht⟩ := ih (rest u) (rest v)
    obtain ⟨a,b,hb,hh⟩ := local_pair (u 0) (v 0)
    have e (c : D) (z : Row n) : total (Fin.cases c z) = c + total z := by
      have r : rest (Fin.cases c z) = z := by funext i; simp [rest]
      rw [total, Fin.cases_zero, r]
    by_cases h : b + total x = a + total y
    · refine ⟨Fin.cases a x, Fin.cases b y, ?_, prepend hh ht⟩
      intro heq
      rw [e, e] at heq
      have both : ∀ a b s t : D, a+s = b+t → b+s = a+t → a = b ∧ s = t := by decide
      obtain ⟨h1,h2⟩ := both _ _ _ _ heq h
      funext i
      refine Fin.cases (hb h1) (fun j => ?_) i
      exact congrFun (he h2) j
    · refine ⟨Fin.cases b x, Fin.cases a y, ?_, prepend ?_ ht⟩
      · intro heq; rw [e, e] at heq; exact (h heq).elim
      · intro f; rw [Bool.xor_comm, hh]

def vAnswers (qs : Query n k) (u : V n) : Bits k := fun i => virtual (qs i) u

theorem forced_injection (qs : Query n k) (g : Bits k → D)
    (ok : ∀ x, g (answers qs x) = total x) (u v : V n) (hv : vAnswers qs u = vAnswers qs v) :
    u = v := by
  obtain ⟨x,y,h,eq⟩ := transport u v
  apply h
  rw [← ok, ← ok]
  apply congrArg g
  funext i
  have hi := eq (qs i)
  have he : virtual (qs i) u = virtual (qs i) v := congrFun hv i
  rw [he, Bool.xor_self] at hi
  exact (by decide : ∀ a b : Bool, (a ^^ b) = false → a = b) _ _ hi

private def quads : (m : Nat) → Nat → V m
  | 0, _ => Fin.elim0
  | m+1, z => Fin.cases ⟨z%4, by omega⟩ (quads m (z/4))

private theorem quads_inj (m a b : Nat) (ha : a < 4^m) (hb : b < 4^m)
    (eq : quads m a = quads m b) : a = b := by
  induction m generalizing a b with
  | zero => simp at ha hb; omega
  | succ m ih =>
    rw [Nat.pow_succ] at ha hb
    have hl := congrArg Fin.val (congrFun eq 0)
    simp only [quads, Fin.cases_zero] at hl
    have ht : quads m (a/4) = quads m (b/4) := by
      funext i; simpa [quads] using congrFun eq i.succ
    have e := ih (a/4) (b/4) (by omega) (by omega) ht
    omega

private def pack : {m : Nat} → Bits m → Nat
  | 0, _ => 0
  | _+1, x => (if x 0 then 1 else 0) + 2 * pack (rest x)

private theorem pack_lt (x : Bits k) : pack x < 2^k := by
  induction k with
  | zero => exact Nat.zero_lt_one
  | succ k ih =>
    rw [pack, Nat.pow_succ]
    have h := ih (rest x)
    split <;> omega

private theorem pack_inj (x y : Bits k) (h : pack x = pack y) : x = y := by
  induction k with
  | zero => funext i; exact Fin.elim0 i
  | succ k ih =>
    rw [pack, pack] at h
    have parts : x 0 = y 0 ∧ pack (rest x) = pack (rest y) := by
      cases hx : x 0 <;> cases hy : y 0 <;> simp [hx, hy] at h ⊢ <;> omega
    funext i
    refine Fin.cases parts.1 (fun j => ?_) i
    exact congrFun (ih _ _ parts.2) j

private theorem count {a b : Nat} (f : Fin a → Fin b) (h : ∀ i j, f i = f j → i = j) : a ≤ b := by
  have nodup (xs : List (Fin a)) (hx : xs.Nodup) : (xs.map f).Nodup := by
    induction xs with
    | nil => simp
    | cons i xs ih =>
      rw [List.nodup_cons] at hx
      rw [List.map_cons, List.nodup_cons]
      refine ⟨?_, ih hx.2⟩
      intro hm
      obtain ⟨j,hj,e⟩ := List.mem_map.mp hm
      exact hx.1 (h j i e ▸ hj)
  have sub : (List.finRange a).map f ⊆ List.finRange b := fun i _ => List.mem_finRange i
  simpa using (nodup _ (List.nodup_finRange a)).length_le_of_subset sub

-- @proof-triple hardened: fixed_lower
theorem fixed_lower (qs : Query n k) (g : Bits k → D) (ok : ∀ x, g (answers qs x) = total x) :
    n+n ≤ k := by
  let code (i : Fin (4^n)) : Fin (2^k) :=
    ⟨pack (vAnswers qs (quads n i.val)), pack_lt _⟩
  have le : 4^n ≤ 2^k := by
    apply count code
    intro i j h
    exact Fin.ext (quads_inj n _ _ i.isLt j.isLt (forced_injection qs g ok _ _
      (pack_inj _ _ (congrArg Fin.val h))))
  rw [show (4:Nat) = 2*2 from rfl, Nat.mul_pow, ← Nat.pow_add] at le
  exact (Nat.pow_le_pow_iff_right (by decide : 1 < 2)).mp le

-- @proof-triple negative: fixed_fails
theorem fixed_fails (h : k < n+n) (qs : Query n k) (g : Bits k → D) :
    ∃ x, g (answers qs x) ≠ total x := by
  apply Classical.byContradiction
  intro bad
  have ok : ∀ x, g (answers qs x) = total x := by
    intro x; exact Classical.byContradiction (fun ne => bad ⟨x, ne⟩)
  have := fixed_lower qs g ok
  omega

/-- The three optima use the same task. No fourth symbol is queried on real inputs. -/
theorem separation (hn : 0 < n) :
    (∀ x : Row n, ternary (fun _ => 1) x = total x) ∧
    (∀ a : D, ¬ ∀ x : Row n, total x = a) ∧
    ((optimal n).depth = n+1 ∧ ∀ x, (optimal n).run x = total x) ∧
    (∀ t : Tree n, (∀ x, t.run x = total x) → n+1 ≤ t.depth) ∧
    (∀ x : Row n, decode (answers (readAll n) x) = total x) ∧
    (∀ m (q : Query n m) (g : Bits m → D), (∀ x, g (answers q x) = total x) → n+n ≤ m) := by
  exact ⟨one_probe, not_constant hn, ⟨optimal_depth n, optimal_correct⟩, adaptive_lower hn,
    read_all_correct, fun _ => fixed_lower⟩

end Sketch
end TritFormal.TritParity
