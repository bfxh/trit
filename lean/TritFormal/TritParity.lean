/- Exact sum over the legal alphabet. A query is XOR of any local one-bit
   predicates, not one read of one rail. Cost = worst number of answers. -/
import Init.Data.Int.DivMod.Lemmas
import TritFormal.TritMod3
import Init.RCases
import Init.Omega
import Init.NotationExtra
import Init.BinderPredicates
import Init.Data.Int.Pow
import Init.Data.List.Lemmas

namespace TritFormal.TritParity

abbrev D := Fin 3
abbrev Row (n : Nat) := Fin n → D
abbrev Mask (n : Nat) := Fin n → D → Bool
variable {n : Nat}

def rest {α : Type} (x : Fin (n+1) → α) : Fin n → α := fun i => x i.succ

def total : {m : Nat} → Row m → D
  | 0, _ => 0
  | _+1, x => x 0 + total (rest x)

def dot : {m : Nat} → Mask m → Row m → Bool
  | 0, _, _ => false
  | _+1, q, x => q 0 (x 0) ^^ dot (rest q) (rest x)

theorem dot_xor (p q : Mask n) (x : Row n) :
    dot (fun i a => p i a ^^ q i a) x = (dot p x ^^ dot q x) := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp only [dot]
    unfold rest
    rw [ih]
    exact (by decide : ∀ a b c d : Bool, ((a ^^ b) ^^ (c ^^ d)) = ((a ^^ c) ^^ (b ^^ d))) _ _ _ _

def wire (i : Fin n) (f : D → Bool) : Mask n := fun j a => if j = i then f a else false

theorem silent (x : Row n) : dot (fun _ _ => false) x = false := by
  induction n with
  | zero => rfl
  | succ n ih => rw [dot, Bool.false_xor]; exact ih (rest x)

theorem read_wire (i : Fin n) (f : D → Bool) (x : Row n) : dot (wire i f) x = f (x i) := by
  induction n with
  | zero => exact Fin.elim0 i
  | succ n ih =>
    refine Fin.cases ?_ (fun j => ?_) i
    · have h : rest (wire (0 : Fin (n+1)) f) = fun _ _ => false := by
        funext j d; simp [rest, wire, Fin.succ_ne_zero]
      rw [dot, h, silent, Bool.xor_false]; simp [wire]
    · have h : rest (wire j.succ f) = wire j f := by
        funext k d; simp [rest, wire, Fin.succ_inj]
      rw [dot, h, ih]; simp [wire, Ne.symm (Fin.succ_ne_zero j), rest]

inductive Tree (m : Nat) where
  | leaf (answer : D)
  | ask (q : Mask m) (no yes : Tree m)

def Tree.run (x : Row n) : Tree n → D
  | .leaf a => a
  | .ask q l r => if dot q x then r.run x else l.run x

def Tree.depth : Tree n → Nat
  | .leaf _ => 0
  | .ask _ l r => max l.depth r.depth + 1

def bit (b : Bool) : D := if b then 1 else 0

private theorem tri_assoc : ∀ a b c : D, a + (b + c) = (a + b) + c := by decide
private theorem tri_zero : ∀ a : D, a + 0 = a ∧ 0 + a = a := by decide

/-- Hidden bit t is one local predicate, not an extra query. When t=a,
    2a-b = -(a+b); here a and b cannot both be true. -/
theorem step : ∀ (c x : D) (t : Bool),
    (c + bit t) + x = if t ^^ (x == 1) then c + bit (x != 2)
                       else (c + 2) + bit (x == 0) := by decide

def scan : (k : Nat) → (Fin k → Fin n) → D → Mask n → Tree n
  | 0, _, c, p => .ask p (.leaf c) (.leaf (c + 1))
  | k+1, ix, c, p =>
    .ask (fun i d => p i d ^^ wire (ix 0) (· == 1) i d)
      (scan k (rest ix) (c + 2) (wire (ix 0) (· == 0)))
      (scan k (rest ix) c (wire (ix 0) (· != 2)))

theorem scan_spec (x : Row n) (k : Nat) (ix : Fin k → Fin n) (c : D) (p : Mask n) :
    (scan k ix c p).run x = (c + bit (dot p x)) + total (fun i => x (ix i)) := by
  induction k generalizing c p with
  | zero =>
    simp only [scan, Tree.run, total, (tri_zero _).1]
    cases dot p x <;> simp [bit, (tri_zero _).1]
  | succ k ih =>
    simp only [scan, Tree.run, dot_xor, read_wire, total]
    rw [tri_assoc, step]
    split <;> rw [ih, read_wire] <;> rfl

theorem scan_depth (k : Nat) (ix : Fin k → Fin n) (c : D) (p : Mask n) :
    (scan k ix c p).depth = k + 1 := by
  induction k generalizing c p with
  | zero => rfl
  | succ k ih => simp [scan, Tree.depth, ih]

def optimal (m : Nat) : Tree m := scan m id 0 (fun _ _ => false)

-- @proof-triple positive: optimal_correct
theorem optimal_correct (x : Row n) : (optimal n).run x = total x := by
  rw [optimal, scan_spec, silent]
  exact (tri_zero _).2

theorem optimal_depth (m : Nat) : (optimal m).depth = m + 1 := scan_depth ..

/- Product measures over the three legal symbols. Permitting signed local
   weights makes the family closed under a parity split. -/
abbrev Weight (m : Nat) := Fin m → D → Int

def mass : {m : Nat} → Weight m → (Row m → Int) → Int
  | 0, _, f => f Fin.elim0
  | _+1, w, f =>
    w 0 0 * mass (rest w) (fun x => f (Fin.cases 0 x)) +
    w 0 1 * mass (rest w) (fun x => f (Fin.cases 1 x)) +
    w 0 2 * mass (rest w) (fun x => f (Fin.cases 2 x))

theorem mass_add (w : Weight n) (f g : Row n → Int) :
    mass w (fun x => f x + g x) = mass w f + mass w g := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [mass, ih, Int.mul_add]; omega

theorem mass_scale (w : Weight n) (k : Int) (f : Row n → Int) :
    mass w (fun x => k * f x) = k * mass w f := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [mass, ih, Int.mul_add, Int.mul_left_comm _ k]

def sign (b : Bool) : Int := if b then -1 else 1
def twist (w : Weight n) (q : Mask n) : Weight n := fun i a => sign (q i a) * w i a

theorem mass_twist (w : Weight n) (q : Mask n) (f : Row n → Int) :
    mass (twist w q) f = mass w (fun x => sign (dot q x) * f x) := by
  induction n with
  | zero => simp [mass, sign, dot]
  | succ n ih =>
    have h : ∀ a b : Bool, sign (a ^^ b) = sign a * sign b := by decide
    have rr : rest (twist w q) = twist (rest w) (rest q) := rfl
    simp only [mass, rr, ih, dot, Fin.cases_zero, h, Int.mul_assoc]
    have e (a : D) (x : Row n) : rest (Fin.cases a x) = x := by funext i; simp [rest]
    simp only [e, mass_scale, twist, Int.mul_assoc, Int.mul_left_comm (w _ _) (sign _)]

theorem split_mass (w : Weight n) (q : Mask n) (f g : Row n → Int) :
    2 * mass w (fun x => if dot q x then g x else f x) =
      mass w f + mass w g + mass (twist w q) f - mass (twist w q) g := by
  rw [mass_twist, mass_twist, Int.sub_eq_add_neg, ← Int.neg_one_mul,
      ← mass_scale, ← mass_scale, ← mass_add, ← mass_add, ← mass_add]
  apply congrArg (mass w)
  funext x
  cases dot q x <;> simp [sign] <;> omega

/-- Even local weight sums persist when a query flips any subset of signs. -/
def EvenRows (w : Weight n) := ∀ i, 2 ∣ w i 0 + w i 1 + w i 2

theorem EvenRows.twisted {w : Weight n} (h : EvenRows w) (q : Mask n) :
    EvenRows (twist w q) := by
  intro i
  have hi := h i
  unfold twist
  cases q i 0 <;> cases q i 1 <;> cases q i 2 <;> simp [sign] <;> omega

theorem mass_const (w : Weight n) (h : EvenRows w) (v : Int) :
    (2:Int)^n ∣ mass w (fun _ => v) := by
  induction n with
  | zero => simp
  | succ n ih =>
    have ht : EvenRows (rest w) := fun i => h i.succ
    rw [mass, ← Int.add_mul, ← Int.add_mul, Int.pow_succ, Int.mul_comm _ 2]
    exact Int.mul_dvd_mul (h 0) (ih _ ht)

/-- In particular a depth < n tree has even mass on every binary subcube. -/
theorem divisibility (t : Tree n) (g : D → Int) (w : Weight n) (hw : EvenRows w)
    (k : Nat) (hk : t.depth + k ≤ n) : (2:Int)^k ∣ mass w (fun x => g (t.run x)) := by
  induction t generalizing k w with
  | leaf a =>
    have h : k ≤ n := by simpa [Tree.depth] using hk
    apply Int.dvd_trans _ (mass_const w hw (g a))
    exact ⟨2^(n-k), by rw [← Int.pow_add, Nat.add_sub_of_le h]⟩
  | ask q l r il ir =>
    simp only [Tree.depth] at hk
    have hl : l.depth + (k+1) ≤ n := by omega
    have hr : r.depth + (k+1) ≤ n := by omega
    have cut := split_mass w q (fun x => g (l.run x)) (fun x => g (r.run x))
    have eq : (fun x => g ((Tree.ask q l r).run x)) =
        (fun x => if dot q x then g (r.run x) else g (l.run x)) := by
      funext x; rw [Tree.run]; split <;> rfl
    rw [eq]
    apply Int.dvd_of_mul_dvd_mul_left (by decide : (2:Int) ≠ 0)
    rw [Int.mul_comm 2 ((2:Int)^k), ← Int.pow_succ, cut]
    exact Int.dvd_sub (Int.dvd_add (Int.dvd_add (il w hw _ hl) (ir w hw _ hr))
      (il _ (hw.twisted q) _ hl)) (ir _ (hw.twisted q) _ hr)

/-- Delete one symbol per coordinate; two legal symbols remain. -/
def pair (m : Row n) : Weight n := fun i a => if a = m i then 0 else 1

theorem even_pair (m : Row n) : EvenRows (pair m) := by
  intro i
  unfold pair
  exact (by decide : ∀ d : D, (2:Int) ∣ (if (0:D) = d then 0 else 1) +
      (if (1:D) = d then 0 else 1) + (if (2:D) = d then 0 else 1)) (m i)

def varies (f : D → Int) := ¬ (f 0 % 2 = f 1 % 2 ∧ f 1 % 2 = f 2 % 2)

def mix (d : D) (f : D → Int) (c : D) :=
  (if (0:D) = d then 0 else 1) * f (c+0) +
  (if (1:D) = d then 0 else 1) * f (c+1) +
  (if (2:D) = d then 0 else 1) * f (c+2)

private theorem cases3 (d : D) : d = 0 ∨ d = 1 ∨ d = 2 := by
  exact (by decide : ∀ a : D, a = 0 ∨ a = 1 ∨ a = 2) d

theorem mix_varies (d : D) (f : D → Int) (h : varies f) : varies (mix d f) := by
  unfold varies at *
  rcases cases3 d with rfl | rfl | rfl <;>
    simp [mix, show (1:D)+1 = 2 from rfl, show (2:D)+2 = 1 from rfl,
      show (1:D)+2 = 0 from rfl, show (2:D)+1 = 0 from rfl,
      (tri_zero _).1, (tri_zero _).2] <;> omega

def hist (m : Row n) (c : D) : Int :=
  mass (pair m) (fun x => if c + total x = 0 then 1 else 0)

/-- No binary slice loses the top derivative of the *whole* residue. -/
theorem hist_varies (m : Row n) : varies (hist m) := by
  induction n with
  | zero =>
    change ¬ ((1:Int) % 2 = 0 % 2 ∧ (0:Int) % 2 = 0 % 2)
    decide
  | succ n ih =>
    have h : hist m = mix (m 0) (hist (rest m)) := by
      funext c
      have e (a : D) (x : Row n) : rest (Fin.cases a x) = x := by funext j; simp [rest]
      simp only [hist, mix, mass, total, Fin.cases_zero, e, tri_assoc]
      rfl
    rw [h]
    exact mix_varies _ _ (ih _)

def Inside (m x : Row n) := ∀ i, x i ≠ m i

theorem on_pair (m : Row n) (f g : Row n → Int) (h : ∀ x, Inside m x → f x = g x) :
    mass (pair m) f = mass (pair m) g := by
  induction n with
  | zero => exact h _ (fun i => Fin.elim0 i)
  | succ n ih =>
    have eq (a : D) : pair m 0 a * mass (rest (pair m)) (fun x => f (Fin.cases a x)) =
        pair m 0 a * mass (rest (pair m)) (fun x => g (Fin.cases a x)) := by
      by_cases ha : a = m 0
      · simp [pair, ha]
      apply congrArg (pair m 0 a * ·)
      apply ih (rest m)
      intro x hx
      apply h
      intro i
      refine Fin.cases ?_ (fun j => ?_) i
      · simpa using ha
      · simpa [rest] using hx j
    rw [mass, mass, eq, eq, eq]

theorem slice_lower (t : Tree n) (m : Row n) (h : ∀ x, Inside m x → t.run x = total x) :
    n ≤ t.depth := by
  apply Classical.byContradiction
  intro hn
  have even (c : D) : 2 ∣ hist m c := by
    let g : D → Int := fun a => if c + a = 0 then 1 else 0
    have eq := on_pair m (fun x => g (t.run x)) (fun x => g (total x))
      (fun x hx => congrArg g (h x hx))
    have hd := divisibility t g _ (even_pair m) 1 (by omega)
    rw [eq, Int.pow_one] at hd
    exact hd
  have hv := hist_varies m
  unfold varies at hv
  have h0 := even 0
  have h1 := even 1
  have h2 := even 2
  omega

theorem blind (q : Mask n) : ∃ (m : Row n) (b : Bool), ∀ x, Inside m x → dot q x = b := by
  induction n with
  | zero => exact ⟨Fin.elim0, false, fun _ _ => rfl⟩
  | succ n ih =>
    obtain ⟨m,b,h⟩ := ih (rest q)
    have mono : ∀ f : D → Bool, ∃ a : D, ∃ v : Bool, ∀ d : D, d ≠ a → f d = v := by
      intro f
      by_cases p : f 0 = f 1
      · refine ⟨2, f 0, fun d hd => ?_⟩
        rcases cases3 d with rfl | rfl | rfl
        · rfl
        · simp [p]
        · exact absurd rfl hd
      by_cases u : f 0 = f 2
      · refine ⟨1, f 0, fun d hd => ?_⟩
        rcases cases3 d with rfl | rfl | rfl
        · rfl
        · exact absurd rfl hd
        · simp [u]
      refine ⟨0, f 1, fun d hd => ?_⟩
      rcases cases3 d with rfl | rfl | rfl
      · exact absurd rfl hd
      · rfl
      · revert p u; cases f 0 <;> cases f 1 <;> cases f 2 <;> decide
    obtain ⟨a,v,hv⟩ := mono (q 0)
    refine ⟨Fin.cases a m, v ^^ b, fun x hx => ?_⟩
    have hx0 : x 0 ≠ a := by simpa using hx 0
    have hxt : Inside m (rest x) := fun j => by simpa [rest] using hx j.succ
    rw [dot, hv _ hx0, h _ hxt]

-- @proof-triple hardened: adaptive_lower
theorem adaptive_lower (hn : 0 < n) (t : Tree n) (ok : ∀ x, t.run x = total x) :
    n + 1 ≤ t.depth := by
  cases t with
  | leaf a =>
    have h := slice_lower (.leaf a) (fun _ : Fin n => 0) (fun x _ => ok x)
    simp [Tree.depth] at h
    omega
  | ask q l r =>
    obtain ⟨m,b,hb⟩ := blind q
    simp only [Tree.depth]
    cases b with
    | false =>
      have h := slice_lower l m (fun x hx => by simpa [Tree.run, hb x hx] using ok x)
      omega
    | true =>
      have h := slice_lower r m (fun x hx => by simpa [Tree.run, hb x hx] using ok x)
      omega

-- @proof-triple negative: impossible_at_n
theorem impossible_at_n (hn : 0 < n) :
    ¬ ∃ t : Tree n, t.depth ≤ n ∧ ∀ x, t.run x = total x := by
  rintro ⟨t,ht,h⟩
  have := adaptive_lower hn t h
  omega


/- Distributional bound: no use of a particular invalid-code extension,
   and no linearity requirement on the decoder. Integer counts throughout. -/
def Signed (w : Weight n) := ∀ i d, w i d = 1 ∨ w i d = -1

theorem Signed.flip {w : Weight n} (h : Signed w) (q : Mask n) : Signed (twist w q) := by
  intro i d
  unfold twist
  rcases h i d with a | a <;> cases q i d <;> simp [sign, a]

def centered (a s : D) : Int := if s = a then 2 else -1

def corr (w : Weight n) (a c : D) := mass w (fun x => centered a (c + total x))

theorem corr_zero (w : Weight n) (a c : D) :
    corr w a (c+0) + corr w a (c+1) + corr w a (c+2) = 0 := by
  unfold corr
  rw [← mass_add, ← mass_add]
  have z : ∀ a c s : D, centered a (c + 0 + s) + centered a (c + 1 + s) +
      centered a (c + 2 + s) = (0:Int) * 1 := by decide
  simp only [z]
  rw [mass_scale, Int.zero_mul]

theorem corr_step (w : Weight (n+1)) (a c : D) :
    corr w a c = w 0 0 * corr (rest w) a (c+0) + w 0 1 * corr (rest w) a (c+1) +
      w 0 2 * corr (rest w) a (c+2) := by
  have e (b : D) (x : Row n) : rest (Fin.cases b x) = x := by funext j; simp [rest]
  simp only [corr, mass, total, Fin.cases_zero, e, tri_assoc]

/-- The three shifted correlations sum to zero. Flipping local signs thus
    costs at most a factor two, not three. -/
theorem corr_limit (w : Weight n) (h : Signed w) (a c : D) :
    -(2^(n+1):Int) ≤ corr w a c ∧ corr w a c ≤ (2:Int)^(n+1) := by
  induction n generalizing c with
  | zero => simp [corr, mass, centered]; split <;> decide
  | succ n ih =>
    have hs : Signed (rest w) := fun i => h i.succ
    have h0 := ih _ hs (c+0)
    have h1 := ih _ hs (c+1)
    have h2 := ih _ hs (c+2)
    have hz := corr_zero (rest w) a c
    rw [corr_step, Int.pow_succ _ (n+1)]
    rcases h 0 0 with a0 | a0 <;> rcases h 0 1 with a1 | a1 <;> rcases h 0 2 with a2 | a2 <;>
      simp only [a0, a1, a2, Int.neg_mul, Int.one_mul] <;> omega

def Tree.leaves : Tree n → Nat
  | .leaf _ => 1
  | .ask _ l r => l.leaves + r.leaves

def score (t : Tree n) (w : Weight n) := mass w (fun x => centered (t.run x) (total x))

theorem score_split (q : Mask n) (l r : Tree n) (w : Weight n) :
    2 * score (.ask q l r) w = score l w + score r w +
      score l (twist w q) - score r (twist w q) := by
  unfold score
  rw [← split_mass]
  congr 2
  funext x; rw [Tree.run]; split <;> rfl

theorem leaf_bound (t : Tree n) (w : Weight n) (hw : Signed w) :
    -(t.leaves * (2:Int)^(n+1)) ≤ score t w ∧ score t w ≤ t.leaves * (2:Int)^(n+1) := by
  induction t generalizing w with
  | leaf a => simpa [Tree.leaves, score, Tree.run, corr, (tri_zero _).2] using corr_limit w hw a 0
  | ask q l r il ir =>
    have h := score_split q l r w
    have l1 := il w hw
    have r1 := ir w hw
    have l2 := il _ (hw.flip q)
    have r2 := ir _ (hw.flip q)
    simp only [Tree.leaves, Int.natCast_add, Int.add_mul]
    omega

def unitW (m : Nat) : Weight m := fun _ _ => 1

theorem population : mass (unitW n) (fun _ => 1) = (3:Int)^n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    have e : rest (unitW (n+1)) = unitW n := rfl
    rw [mass, e, ih, Int.pow_succ]
    simp only [unitW, Int.one_mul]; omega

def hits (t : Tree n) := mass (unitW n) (fun x => if t.run x = total x then 1 else 0)

theorem centered_hits (t : Tree n) : score t (unitW n) = 3 * hits t - 3^n := by
  unfold score hits
  rw [← population, Int.sub_eq_add_neg, ← Int.neg_one_mul, ← mass_scale, ← mass_scale, ← mass_add]
  apply congrArg (mass _)
  funext x; simp [centered, eq_comm]; split <;> decide

/-- Uniform success count. The empty Fourier coefficient vanishes for n>0;
    subtract one leaf. This estimate is useful even for trees with errors. -/
theorem advantage (hn : 0 < n) (t : Tree n) :
    3 * hits t - 3^n ≤ (↑t.leaves - 1) * (2:Int)^(n+1) := by
  rw [← centered_hits]
  have hs : Signed (unitW n) := fun _ _ => Or.inl rfl
  induction t with
  | leaf a =>
    cases n with
    | zero => omega
    | succ n =>
      have e : score (.leaf a) (unitW (n+1)) = corr (unitW (n+1)) a 0 := by
        simp [score, Tree.run, corr, (tri_zero _).2]
      rw [e, corr_step]
      simpa [unitW, Tree.leaves, rest, show rest (unitW (n+1)) = unitW n from rfl] using
        (Int.le_of_eq (corr_zero (unitW n) a 0))
  | ask q l r il ir =>
    have h := score_split q l r (unitW n)
    have l2 := leaf_bound l _ (hs.flip q)
    have r2 := leaf_bound r _ (hs.flip q)
    simp only [Tree.leaves, Int.natCast_add, Int.sub_mul, Int.add_mul, Int.one_mul] at *
    omega

theorem depth_cap (t : Tree n) : t.leaves ≤ 2^t.depth := by
  induction t with
  | leaf a => exact Nat.le_refl _
  | ask q l r il ir =>
    have hl := Nat.pow_le_pow_right (by decide : 0 < 2) (Nat.le_max_left l.depth r.depth)
    have hr := Nat.pow_le_pow_right (by decide : 0 < 2) (Nat.le_max_right l.depth r.depth)
    rw [Tree.leaves, Tree.depth, Nat.pow_succ]; omega

/-- A finite distribution, with multiplicities (uniform random seed). -/
def successes : List (Tree n) → Int
  | [] => 0
  | t :: ts => hits t + successes ts

theorem random_bound (hn : 0 < n) (d : Nat) (ts : List (Tree n))
    (hd : ∀ t ∈ ts, t.depth ≤ d) :
    3 * successes ts - ts.length * (3:Int)^n ≤
      ts.length * (((2:Int)^d - 1) * (2:Int)^(n+1)) := by
  induction ts with
  | nil => simp [successes]
  | cons t ts ih =>
    have ihs := ih (fun u hu => hd u (by simp [hu]))
    have cap := Nat.le_trans (depth_cap t) (Nat.pow_le_pow_right (by decide : 0 < 2)
      (hd t (by simp)))
    have hcap : (t.leaves:Int) ≤ (2:Int)^d := by
      simpa using (Int.ofNat_le.mpr cap)
    have pos : (0:Int) ≤ 2^(n+1) := Int.pow_nonneg (by decide)
    have h := Int.le_trans (advantage hn t) (Int.mul_le_mul_of_nonneg_right
      (Int.sub_le_sub_right hcap 1) pos)
    simp only [successes, List.length_cons, Int.natCast_add, Int.natCast_one, Int.add_mul,
      Int.one_mul, Int.mul_add]
    omega


/-- Explicit connection to the existing two-rail function on 00,10,01. -/
def rail (d : D) (x : Row n) : TritMod3.BV n := fun i => x i == d

theorem dual_rail (x : Row n) : (total x).val = TritMod3.val3 (rail 1 x) (rail 2 x) := by
  induction n with
  | zero => rfl
  | succ n ih =>
    have ha (d : D) : rail d x = TritMod3.cons (x 0 == d) (rail d (rest x)) := by
      funext i; refine Fin.cases ?_ (fun k => ?_) i <;> simp [rail, rest, TritMod3.cons]
    rw [total, Fin.val_add, ih, ha 1, ha 2]
    rcases cases3 (x 0) with e | e | e <;> rw [e] <;>
      simp [TritMod3.val3] <;> omega

/-- One linear probe with coefficients in F₃. -/
def ternary (q x : Row n) := total (fun i => q i * x i)

theorem one_probe (x : Row n) : ternary (fun _ => 1) x = total x := by
  have e : ∀ d : D, 1*d = d := by decide
  simp [ternary, e]

theorem not_constant (hn : 0 < n) (a : D) : ¬ ∀ x : Row n, total x = a := by
  intro h
  exact impossible_at_n hn ⟨.leaf a, Nat.zero_le _, fun x => (h x).symm⟩

/-- Same output bit on both sides: [c + total = 0]. Even a classifier cannot
    in general save more than one answer by discarding two residue labels. -/
def testBit (c a : D) : D := if c+a = 0 then 1 else 0

def Tree.relabel (f : D → D) : Tree n → Tree n
  | .leaf a => .leaf (f a)
  | .ask q l r => .ask q (l.relabel f) (r.relabel f)

theorem bit_upper (c : D) : ∃ t : Tree n, t.depth = n+1 ∧
    ∀ x, t.run x = testBit c (total x) := by
  have map_ok (s : Tree n) : (s.relabel (testBit c)).depth = s.depth ∧
      ∀ x, (s.relabel (testBit c)).run x = testBit c (s.run x) := by
    induction s with
    | leaf => exact ⟨rfl, fun _ => rfl⟩
    | ask q l r il ir =>
      constructor
      · simp [Tree.relabel, Tree.depth, il.1, ir.1]
      · intro x; simp only [Tree.relabel, Tree.run, il.2, ir.2]; split <;> rfl
  obtain ⟨he,hr⟩ := map_ok (optimal n)
  exact ⟨_, he.trans (optimal_depth n), fun x => by rw [hr, optimal_correct]⟩

private theorem odd_slice (c : D) (hn : 0 < n) : ∃ m : Row n, ¬ 2 ∣ hist m c := by
  cases n with
  | zero => omega
  | succ n =>
    let m : Row n := fun _ => 0
    have hv := hist_varies m
    have eq (d : D) : hist (Fin.cases d m) c = mix d (hist m) c := by
      have e (a : D) (x : Row n) : rest (Fin.cases a x) = x := by funext j; simp [rest]
      simp only [hist, mix, mass, total, Fin.cases_zero, e, tri_assoc]
      have er : rest (pair (Fin.cases d m)) = pair m := by funext i a; simp [rest, pair]; rfl
      rw [er]; simp only [pair, Fin.cases_zero]; rfl
    apply Classical.byContradiction
    intro bad
    have ev (d : D) : 2 ∣ mix d (hist m) c := by
      rw [← eq]; exact Classical.byContradiction (fun h => bad ⟨_,h⟩)
    have z := ev 0
    have o := ev 1
    have t := ev 2
    unfold varies at hv
    rcases cases3 c with rfl | rfl | rfl <;>
      simp [mix, show (1:D)+1 = 2 from rfl, show (2:D)+2 = 1 from rfl,
        show (1:D)+2 = 0 from rfl, show (2:D)+1 = 0 from rfl,
        (tri_zero _).1, (tri_zero _).2] at z o t <;> omega

theorem bit_lower (hn : 0 < n) (c : D) (t : Tree n)
    (ok : ∀ x, t.run x = testBit c (total x)) : n ≤ t.depth := by
  apply Classical.byContradiction
  intro h
  obtain ⟨m,hm⟩ := odd_slice c hn
  have he := divisibility t (fun d => if d = 1 then 1 else 0) _ (even_pair m) 1 (by omega)
  simp only [ok, testBit, Int.pow_one] at he
  apply hm
  simpa [hist] using he

/-- A legal-domain counterexample to transferring the 2n full-cube lower
    bound unchanged. At n=1, testing residue 1 needs only the first rail. -/
theorem single_rail : ∃ t : Tree 1, t.depth < 2 ∧ ∀ x, t.run x = testBit 2 (total x) := by
  refine ⟨.ask (wire 0 (· == 1)) (.leaf 0) (.leaf 1), by decide, fun x => ?_⟩
  rw [Tree.run, read_wire, total, total]
  rcases cases3 (x 0) with e | e | e <;> rw [e] <;> rfl

/- Compiling the transcript into a carry chain. Each natural below is an
   LSB-first binary word; the parity phase alternates starting at bit zero. -/
namespace Carry

def query (t : Bool) (x : D) := t ^^ (x == 1)
def next (t : Bool) (x : D) := if query t x then x != 2 else x == 0
def gen (p : Bool) (x : D) := (!(x == 1)) && ((x == 2) ^^ p)
def lhs (p : Bool) (x : D) := (x == 1) || gen p x

theorem full_adder : ∀ (p t : Bool) (x : D),
    (lhs p x).toNat + (gen p x).toNat + (t ^^ p).toNat =
    (query t x ^^ p).toNat + 2 * (next t x ^^ !p).toNat := by decide

def transcript : {m : Nat} → Row m → Bool → TritMod3.BV m
  | 0, _, _ => Fin.elim0
  | _+1, x, t => Fin.cases (query t (x 0)) (transcript (rest x) (next t (x 0)))

def last : {m : Nat} → Row m → Bool → Bool
  | 0, _, t => t
  | _+1, x, t => last (rest x) (next t (x 0))

def phase : Nat → Bool → Bool
  | 0, p => p
  | m+1, p => phase m (!p)

def encode (f : Bool → D → Bool) : {m : Nat} → Row m → Bool → Nat
  | 0, _, _ => 0
  | _+1, x, p => (f p (x 0)).toNat + 2 * encode f (rest x) (!p)

def striped : {m : Nat} → TritMod3.BV m → Bool → Nat
  | 0, _, _ => 0
  | _+1, y, p => (y 0 ^^ p).toNat + 2 * striped (rest y) (!p)

theorem striped_lt (y : TritMod3.BV n) (p : Bool) : striped y p < 2^n := by
  induction n generalizing p with
  | zero => exact Nat.zero_lt_one
  | succ n ih =>
    have h := ih (rest y) (!p)
    rw [striped, Nat.pow_succ]
    cases y 0 ^^ p <;> simp [Bool.toNat] <;> omega

theorem ripple (x : Row n) (p t : Bool) :
    encode lhs x p + encode gen x p + (t ^^ p).toNat =
    striped (transcript x t) p + 2^n * (last x t ^^ phase n p).toNat := by
  induction n generalizing p t with
  | zero => simp [encode, striped, last, phase]
  | succ n ih =>
    have e (a : Bool) (y : TritMod3.BV n) : rest (Fin.cases a y) = y := by
      funext i; simp [rest]
    have lo := full_adder p t (x 0)
    have hi := ih (rest x) (!p) (next t (x 0))
    rw [encode, encode, transcript, striped, Fin.cases_zero, e, last, phase, Nat.pow_succ,
      Nat.mul_right_comm (2^n) 2]
    omega

theorem recovered (x : Row n) (t : Bool) :
    (t.toNat + (total x).val + n) % 3 =
    (TritMod3.card (transcript x t) + (last x t).toNat) % 3 := by
  induction n generalizing t with
  | zero => simp [total, last, TritMod3.card]
  | succ n ih =>
    have lo : ∀ (b : Bool) (a : D), (b.toNat + a.val + 1) % 3 =
        ((query b a).toNat + (next b a).toNat) % 3 := by decide
    have hc (b : Bool) (y : TritMod3.BV n) :
        TritMod3.card (Fin.cases b y) = b.toNat + TritMod3.card y := by
      change TritMod3.card (TritMod3.cons b y) = _
      cases b <;> simp [Bool.toNat, Nat.add_comm]
    have h := lo t (x 0)
    have hi := ih (rest x) (next t (x 0))
    rw [total, Fin.val_add, transcript, hc, last]
    omega

/-- Rust carry_word: a single overflowing sum produces 64 striped responses
    and the last bit. XOR off the stripes, count ones, then correct by +2. -/
theorem word64 (x : Row 64) :
    let q := transcript x false
    let c := (last x false).toNat
    encode lhs x false + encode gen x false = striped q false + 2^64 * c ∧
    striped q false < 2^64 ∧ (TritMod3.card q + c + 2) % 3 = (total x).val := by
  refine ⟨?_, striped_lt _ _, ?_⟩
  · simpa only [show phase 64 false = false from rfl, Bool.xor_false,
      show false.toNat = 0 from rfl, Nat.add_zero] using ripple x false false
  · have h := recovered x false
    simp only [show false.toNat = 0 from rfl, Nat.zero_add] at h
    omega

end Carry

/-- Actual cost on a legal input. A tree could contain arbitrarily deep
    unreachable subtrees, so syntactic depth alone does not settle this. -/
def Tree.cost (x : Row n) : Tree n → Nat
  | .leaf _ => 0
  | .ask q l r => (if dot q x then r.cost x else l.cost x) + 1

def Tree.cut : Nat → Tree n → Tree n
  | 0, .ask _ _ _ => .leaf 0
  | _, .leaf a => .leaf a
  | k+1, .ask q l r => .ask q (l.cut k) (r.cut k)

theorem cut_depth (t : Tree n) (k : Nat) : (t.cut k).depth ≤ k := by
  induction t generalizing k with
  | leaf a => cases k <;> simp [Tree.cut, Tree.depth]
  | ask q l r il ir =>
    cases k with
    | zero => exact Nat.le_refl 0
    | succ k =>
      have hl := il k
      have hr := ir k
      rw [Tree.cut, Tree.depth]; omega

theorem cut_correct (t : Tree n) (x : Row n) (k : Nat) (h : t.cost x ≤ k) :
    (t.cut k).run x = t.run x := by
  induction t generalizing k with
  | leaf a => cases k <;> rfl
  | ask q l r il ir =>
    cases k with
    | zero => simp [Tree.cost] at h
    | succ k =>
      cases e : dot q x <;> simp [Tree.cost, Tree.cut, Tree.run, e] at h ⊢
      · exact il k h
      · exact ir k h

theorem hard_input (hn : 0 < n) (t : Tree n) (ok : ∀ x, t.run x = total x) :
    ∃ x : Row n, n+1 ≤ t.cost x := by
  apply Classical.byContradiction
  intro h
  apply impossible_at_n hn
  refine ⟨t.cut n, cut_depth t n, fun x => ?_⟩
  have hx : ¬ n+1 ≤ t.cost x := fun p => h ⟨x,p⟩
  exact (cut_correct t x n (by omega)).trans (ok x)

theorem cost_le (t : Tree n) (x : Row n) : t.cost x ≤ t.depth := by
  induction t with
  | leaf a => exact Nat.le_refl 0
  | ask q l r il ir => rw [Tree.cost, Tree.depth]; split <;> omega

/-- Any local Boolean preprocessing is affine on 00, 10, 01. -/
theorem affine_local (f : D → Bool) (d : D) :
    f d = (f 0 ^^ ((d == 1) && (f 0 ^^ f 1)) ^^ ((d == 2) && (f 0 ^^ f 2))) := by
  rcases cases3 d with rfl | rfl | rfl <;> simp <;>
    cases f 0 <;> cases f 1 <;> cases f 2 <;> rfl

theorem two_thirds (hn : 0 < n) (d : Nat) (ts : List (Tree n)) (hne : ts ≠ [])
    (hd : ∀ t ∈ ts, t.depth ≤ d)
    (hs : 2 * (ts.length * (3:Int)^n) ≤ 3 * successes ts) :
    (3:Int)^n ≤ (2^d - 1) * 2^(n+1) := by
  have h := random_bound hn d ts hd
  have le : (ts.length : Int) * 3^n ≤ ts.length * (((2:Int)^d - 1) * 2^(n+1)) := by omega
  have hp : 0 < (ts.length : Int) := by
    cases ts with
    | nil => exact (hne rfl).elim
    | cons => simp
  exact Int.le_of_mul_le_mul_left le hp

theorem random64 (d : Nat) (ts : List (Tree 64)) (hne : ts ≠ [])
    (hd : ∀ t ∈ ts, t.depth ≤ d)
    (hs : 2 * (ts.length * (3:Int)^64) ≤ 3 * successes ts) : 37 ≤ d := by
  have h := two_thirds (by decide) d ts hne hd hs
  by_cases h37 : 37 ≤ d
  · exact h37
  have hd36 : d ≤ 36 := by omega
  have h2 : (2:Int)^d ≤ 2^36 := by
    simpa using (Int.ofNat_le.mpr (Nat.pow_le_pow_right (by decide : 0 < 2) hd36))
  have hh := Int.mul_le_mul_of_nonneg_right (Int.sub_le_sub_right h2 1)
    (by decide : (0:Int) ≤ 2^(64+1))
  have wrong := Int.le_trans h hh
  exact (by decide : ¬ (3:Int)^64 ≤ (2^36 - 1) * 2^(64+1)) wrong |>.elim

end TritFormal.TritParity
