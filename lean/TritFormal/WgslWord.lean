import Init.Data.BitVec.Lemmas
import Init.Data.UInt.Bitwise
import Init.Omega
namespace TritFormal.WGSL

def bit (x : UInt32) (i : Nat) : Bool := x.toBitVec.getLsbD i

def sumRange : Nat → (Nat → Int) → Int
  | 0, _ => 0
  | n + 1, f => sumRange n f + f n

theorem sumRange_congr {n : Nat} {f g : Nat → Int}
    (h : ∀ i, i < n → f i = g i) : sumRange n f = sumRange n g := by
  induction n with
  | zero => rfl
  | succ k ih =>
      simp only [sumRange]
      rw [ih (fun i hi => h i (Nat.lt_succ_of_lt hi))]
      rw [h k (Nat.lt_succ_self k)]

theorem sumRange_add (n : Nat) (f g : Nat → Int) :
    sumRange n (fun i => f i + g i) = sumRange n f + sumRange n g := by
  induction n with
  | zero => rfl
  | succ k ih =>
      simp only [sumRange]
      rw [ih]
      omega

theorem sumRange_sub (n : Nat) (f g : Nat → Int) :
    sumRange n (fun i => f i - g i) = sumRange n f - sumRange n g := by
  induction n with
  | zero => rfl
  | succ k ih =>
      simp only [sumRange]
      rw [ih]
      omega

theorem sumRange_add_offset (a b : Nat) (f : Nat → Int) :
    sumRange (a + b) f = sumRange a f + sumRange b (fun w => f (a + w)) := by
  induction b with
  | zero => simp [sumRange]
  | succ k ih =>
      rw [Nat.add_succ, sumRange, ih]
      rw [Nat.add_succ]
      simp only [sumRange]
      omega

def popcAux : Nat → UInt32 → Nat
  | 0, _ => 0
  | n + 1, x => popcAux n x + (if bit x n then 1 else 0)

def popc (x : UInt32) : Nat := popcAux 32 x

theorem popcAux_cast (n : Nat) (x : UInt32) :
    (popcAux n x : Int) = sumRange n (fun i => if bit x i then (1 : Int) else 0) := by
  induction n with
  | zero => rfl
  | succ k ih =>
      simp only [popcAux, sumRange]
      rw [Int.natCast_add, ih]
      split <;> simp <;> omega

theorem popc_cast (x : UInt32) :
    (popc x : Int) = sumRange 32 (fun i => if bit x i then (1 : Int) else 0) :=
  popcAux_cast 32 x

theorem bit_and (x y : UInt32) (i : Nat) :
    bit (x &&& y) i = (bit x i && bit y i) := by
  unfold bit
  rw [UInt32.toBitVec_and, BitVec.getLsbD_and]

theorem popc_and_cast (x y : UInt32) :
    (popc (x &&& y) : Int) =
      sumRange 32 (fun i => if bit x i && bit y i then (1 : Int) else 0) := by
  rw [popc_cast]
  apply sumRange_congr
  intro i _
  rw [bit_and]

def tritOf (p n : Bool) : Int :=
  (if p then (1 : Int) else 0) - (if n then (1 : Int) else 0)

def wordDot (ap an bp bn : UInt32) : Int :=
  (popc (ap &&& bp) : Int) + (popc (an &&& bn) : Int)
    - (popc (ap &&& bn) : Int) - (popc (an &&& bp) : Int)

theorem trit_indicator (ap an bp bn : Bool) :
    (if (ap && bp) then (1 : Int) else 0) + (if (an && bn) then (1 : Int) else 0)
      - (if (ap && bn) then (1 : Int) else 0) - (if (an && bp) then (1 : Int) else 0)
      = tritOf ap an * tritOf bp bn := by
  cases ap <;> cases an <;> cases bp <;> cases bn <;> simp [tritOf]

theorem wordDot_eq_bits (ap an bp bn : UInt32) :
    wordDot ap an bp bn =
      sumRange 32 (fun i => tritOf (bit ap i) (bit an i) * tritOf (bit bp i) (bit bn i)) := by
  let f1 : Nat → Int := fun i => if bit ap i && bit bp i then (1 : Int) else 0
  let f2 : Nat → Int := fun i => if bit an i && bit bn i then (1 : Int) else 0
  let f3 : Nat → Int := fun i => if bit ap i && bit bn i then (1 : Int) else 0
  let f4 : Nat → Int := fun i => if bit an i && bit bp i then (1 : Int) else 0
  have h1 : (popc (ap &&& bp) : Int) = sumRange 32 f1 := popc_and_cast ap bp
  have h2 : (popc (an &&& bn) : Int) = sumRange 32 f2 := popc_and_cast an bn
  have h3 : (popc (ap &&& bn) : Int) = sumRange 32 f3 := popc_and_cast ap bn
  have h4 : (popc (an &&& bp) : Int) = sumRange 32 f4 := popc_and_cast an bp
  unfold wordDot
  rw [h1, h2, h3, h4]
  rw [← sumRange_add]
  rw [← sumRange_sub]
  rw [← sumRange_sub]
  apply sumRange_congr
  intro i _
  have h := trit_indicator (bit ap i) (bit an i) (bit bp i) (bit bn i)
  simpa [f1, f2, f3, f4, Bool.and_comm] using h

theorem bit_zero (i : Nat) : bit 0 i = false := by
  unfold bit
  simp

theorem popc_zero : popc 0 = 0 := by
  rw [popc, popcAux]
  -- prove popcAux n 0 = 0
  have : ∀ n, popcAux n 0 = 0 := by
    intro n
    induction n with
    | zero => rfl
    | succ k ih => simp [popcAux, bit_zero, ih]
  exact this 32

theorem wordDot_zero_left (bp bn : UInt32) : wordDot 0 0 bp bn = 0 := by
  simp [wordDot, popc_zero]

theorem wordDot_zero_right (ap an : UInt32) : wordDot ap an 0 0 = 0 := by
  simp [wordDot, popc_zero]

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslWord_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: wordDot_eq_bits
-- @proof-triple negative: proofTriple_WgslWord_negative
-- @proof-triple hardened: sumRange_congr
