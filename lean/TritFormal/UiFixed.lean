/- Q16.16 的无符号大小模型。units = base ^ places。
   Rust 先对绝对值舍入，再还原符号并检查 i32 范围。 -/
import Init.Data.Nat.Div.Lemmas
import Init.Data.List.Basic
import Init.Omega
import Init.RCases

namespace UiFixed

def scale := 65536

-- 整数商和余数决定舍入，中点向上。
def nearest (n d : Nat) :=
  n / d + if d ≤ 2 * (n % d) then 1 else 0

-- @proof-triple positive: error_bound
theorem error_bound (n d : Nat) (hd : 0 < d) :
    2 * n < 2 * (d * nearest n d) + d ∧ 2 * (d * nearest n d) ≤ 2 * n + d := by
  have h := Nat.div_add_mod n d
  have r := Nat.mod_lt n hd
  rw [nearest, Nat.mul_add]
  split <;> simp only [Nat.mul_one, Nat.mul_zero] <;> omega

theorem unique_nearest (n d q : Nat) (hd : 0 < d)
    (lo : 2 * n < 2 * (d * q) + d) (hi : 2 * (d * q) ≤ 2 * n + d) :
    nearest n d = q := by
  have h := error_bound n d hd
  by_cases lt : nearest n d < q
  · have step := Nat.mul_le_mul_left d (Nat.succ_le_of_lt lt)
    rw [Nat.mul_succ] at step
    omega
  by_cases gt : q < nearest n d
  · have step := Nat.mul_le_mul_left d (Nat.succ_le_of_lt gt)
    rw [Nat.mul_succ] at step
    omega
  omega

-- 小数从右到左乘 k，最终只需要小数值乘 k 的整数部分。
def numerator (b : Nat) : List Nat → Nat
  | [] => 0
  | digit :: rest => digit * b ^ rest.length + numerator b rest

def carry (b k : Nat) : List Nat → Nat
  | [] => 0
  | digit :: rest => (digit * k + carry b k rest) / b

theorem carry_exact (b k : Nat) (ds : List Nat) (hb : 0 < b) :
    carry b k ds = numerator b ds * k / b ^ ds.length := by
  induction ds with
  | nil => simp [carry, numerator]
  | cons x xs ih =>
    have pos : 0 < b ^ xs.length := Nat.pow_pos hb
    rw [carry, ih, numerator, List.length_cons, Nat.pow_succ,
        ← Nat.div_div_eq_div_mul, Nat.add_mul, Nat.add_comm (x * b ^ xs.length * k)]
    rw [Nat.mul_comm x (b ^ xs.length), Nat.mul_assoc,
        Nat.add_mul_div_left _ _ pos, Nat.add_comm (x * k)]

-- 取双倍值的整数部分，再除二向上取整，正好实现同一舍入规则。
theorem double_floor (n d : Nat) (hd : 0 < d) :
    (2 * n / d + 1) / 2 = nearest n d := by
  have h := Nat.div_add_mod n d
  have r := Nat.mod_lt n hd
  have split_n : 2 * n = 2 * (n % d) + d * (2 * (n / d)) := by
    rw [Nat.mul_left_comm d 2]
    omega
  rw [split_n, Nat.add_mul_div_left _ _ hd, nearest]
  split
  · have rem : 2 * (n % d) / d = 1 :=
      Nat.div_eq_of_lt_le (by omega) (by omega)
    omega
  · rw [Nat.div_eq_of_lt (by omega : 2 * (n % d) < d)]
    omega

theorem parse_fraction (b : Nat) (ds : List Nat) (hb : 0 < b) :
    (carry b (2 * scale) ds + 1) / 2 =
      nearest (numerator b ds * scale) (b ^ ds.length) := by
  rw [carry_exact b _ _ hb, Nat.mul_left_comm (numerator b ds) 2]
  exact double_floor _ _ (Nat.pow_pos hb)

def format (raw units : Nat) := nearest (raw * units) scale
def parse (digits units : Nat) := nearest (digits * scale) units

-- @proof-triple negative: insufficient_places
theorem insufficient_places : parse (format 1 (2^14)) (2^14) ≠ 1 := by
  decide

-- @proof-triple hardened: fixed_roundtrip
theorem fixed_roundtrip (raw units : Nat) (hu : scale ≤ units) :
    parse (format raw units) units = raw := by
  have hs : 0 < scale := by decide
  by_cases exactScale : units = scale
  · subst units
    simp [parse, format, nearest, Nat.mul_div_cancel _ hs, Nat.not_le_of_gt hs]
  have err := error_bound (raw * units) scale hs
  rw [parse, format, Nat.mul_comm _ scale]
  apply unique_nearest _ _ _ (by omega)
  · rw [Nat.mul_comm units raw]
    omega
  · rw [Nat.mul_comm units raw]
    omega

end UiFixed
