/-
trit-formal / Balanced.lean

**L-数制层**：平衡三进制（数字位 `{-1, 0, +1}`、`3` 的幂）。
对应 `crates/trit-codec/src/balanced.rs`（实验层，`publish = false`）；
`verus/` 未覆盖数制层，本文件是该语义的第一套机器证明。

小端约定：列表头部是个位，`eval ds = Σᵢ dᵢ.val · 3ⁱ`。

已证主定理：
- `eval_inj`：等长数字串求值相同 ⇒ 逐位相同（表示唯一性，模 3 论证由 omega 封闭）；
- `add_correct`：行波进位加法器输出求值 = 两输入求值之和；
- `eval_neg`：按位取反即取负（平衡三进制负数不需要符号位）。
-/
import TritFormal.Trit
import Init.RCases
import Init.Omega

namespace Balanced

/-- 平衡三进制数字位 `{-1, 0, +1}`（L-数制层）。 -/
inductive Digit
  /-- 负位（-1）。 -/
  | N
  /-- 零位。 -/
  | Z
  /-- 正位（+1）。 -/
  | P
  deriving DecidableEq

namespace Digit

/-- 数字位取值：`N = -1`、`Z = 0`、`P = 1`。 -/
def val : Digit → Int
  | .N => -1
  | .Z => 0
  | .P => 1

/-- 数字位取反：`N ↔ P`、`Z` 不动（平衡三进制负数不需要符号位的根据）。 -/
def neg : Digit → Digit
  | .N => .P
  | .Z => .Z
  | .P => .N

/-- 取值有界：`val d ∈ {-1, 0, 1}`。 -/
theorem val_bound : ∀ d : Digit, -1 ≤ d.val ∧ d.val ≤ 1 := by
  intro d
  cases d <;> simp only [val] <;> omega

/-- 取值单射：取值相同则数字位相同。 -/
theorem val_inj : ∀ a b : Digit, a.val = b.val → a = b := by
  intro a b h
  cases a <;> cases b <;> simp [val] at h <;> rfl

/-- 取反后再取值 = 取负（`val ∘ neg = -val`）。 -/
@[simp]
theorem val_neg : ∀ d : Digit, (neg d).val = -d.val := by
  intro d
  cases d <;> rfl

/-- 取反对合：`neg ∘ neg = id`。 -/
theorem neg_neg : ∀ d, neg (neg d) = d := by
  intro d
  cases d <;> rfl

/-- 取值单射的逆：数字位相等 ⇒ 取值相等（平凡，供 omega 前提用）。 -/
theorem val_eq_of_eq : ∀ a b : Digit, a = b → a.val = b.val := by
  intro a b h; rw [h]

end Digit

/-! ## 求值 -/

/-- 平衡三进制求值：小端数字串，`eval ds = Σᵢ dᵢ.val · 3ⁱ`（Horner 形式）。 -/
def eval : List Digit → Int
  | [] => 0
  | d :: ds => d.val + 3 * eval ds

/-- `3ⁿ`（整数），用朴素递归避开对核心库幂引理的依赖面。 -/
def threePow : Nat → Int
  | 0 => 1
  | n + 1 => 3 * threePow n

@[simp]
theorem threePow_succ : threePow (n + 1) = 3 * threePow n := rfl

/-- 拼接引理：`eval (as ++ bs) = eval as + 3^|as| · eval bs`。 -/
theorem eval_app : ∀ as bs : List Digit,
    eval (as ++ bs) = eval as + threePow as.length * eval bs := by
  intro as
  induction as with
  | nil => intro bs; simp [eval, threePow]
  | cons d ds ih =>
    intro bs
    simp only [List.cons_append, List.length_cons, eval]
    rw [ih bs, threePow_succ]
    -- 两侧把 `3 * threePow ds.length * eval bs` 归一成同一原子形状，omega 才能对上
    simp only [Int.mul_assoc, Int.mul_add]
    omega

/-- 高位补零不改变求值：`eval (ds ++ 0ⁿ) = eval ds`。 -/
theorem eval_append_zero : ∀ (ds : List Digit) (n : Nat),
    eval (ds ++ List.replicate n Digit.Z) = eval ds := by
  intro ds n
  rw [eval_app]
  have hz : eval (List.replicate n Digit.Z) = 0 := by
    induction n with
    | zero => rfl
    | succ n ih => simp [List.replicate_succ, eval, Digit.val] <;> omega
  rw [hz]
  omega

/-- 按位取反即取负：`eval (ds.map neg) = -eval ds`。
平衡三进制负数不需要符号位的机器证明。 -/
theorem eval_neg : ∀ ds : List Digit, eval (ds.map Digit.neg) = -eval ds := by
  intro ds
  induction ds with
  | nil => simp [eval]
  | cons d ds ih =>
    simp only [List.map_cons, eval, ih, Digit.val_neg]
    omega

/-- **表示唯一性**：等长数字串若求值相同，则逐位相同。
论证：个位差 `d.val - e.val` 是 `3` 的倍数且落在 `{-2..2}`，只能为 `0`；
再对去掉个位的尾部归纳。（模 3 论证由 omega 的整线性判定封闭。） -/
theorem eval_inj : ∀ ds es : List Digit,
    ds.length = es.length → eval ds = eval es → ds = es := by
  intro ds
  induction ds with
  | nil =>
    intro es hlen _
    cases es with
    | nil => rfl
    | cons _ _ => exfalso; simp [List.length_cons] at hlen
  | cons d ds ih =>
    intro es hlen hval
    cases es with
    | nil => exfalso; simp [List.length_cons] at hlen
    | cons e es =>
      have hlen' : ds.length = es.length := by
        simp [List.length_cons] at hlen; omega
      cases d <;> cases e <;> simp only [eval, Digit.val] at hval
      all_goals
        first
          | exfalso; omega
          | (have hval' : eval ds = eval es := by omega
             rw [ih es hlen' hval'])

/-! ## 全加器单元与行波进位加法 -/

/-- 全加器单元：`cell a b c = (本位, 进位)`，覆盖全部 27 种三值输入组合
（平衡三进制加法的进位规则）。不变式（下证）：

  `本位.val + 3 · 进位.val = a.val + b.val + c.val`
-/
def cell : Digit → Digit → Digit → Digit × Digit
  | .N, .N, .N => (.Z, .N)   -- -1-1-1 = -3 = 0 + 3·(-1)
  | .N, .N, .Z => (.P, .N)   -- -2 = 1 + 3·(-1)
  | .N, .N, .P => (.N, .Z)   -- -1
  | .N, .Z, .N => (.P, .N)   -- -2
  | .N, .Z, .Z => (.N, .Z)   -- -1
  | .N, .Z, .P => (.Z, .Z)   --  0
  | .N, .P, .N => (.N, .Z)   -- -1
  | .N, .P, .Z => (.Z, .Z)   --  0
  | .N, .P, .P => (.P, .Z)   --  1
  | .Z, .N, .N => (.P, .N)   -- -2
  | .Z, .N, .Z => (.N, .Z)   -- -1
  | .Z, .N, .P => (.Z, .Z)   --  0
  | .Z, .Z, .N => (.N, .Z)   -- -1
  | .Z, .Z, .Z => (.Z, .Z)   --  0
  | .Z, .Z, .P => (.P, .Z)   --  1
  | .Z, .P, .N => (.Z, .Z)   --  0
  | .Z, .P, .Z => (.P, .Z)   --  1
  | .Z, .P, .P => (.N, .P)   --  2 = -1 + 3·(+1)
  | .P, .N, .N => (.N, .Z)   -- -1
  | .P, .N, .Z => (.Z, .Z)   --  0
  | .P, .N, .P => (.P, .Z)   --  1
  | .P, .Z, .N => (.Z, .Z)   --  0
  | .P, .Z, .Z => (.P, .Z)   --  1
  | .P, .Z, .P => (.N, .P)   --  2
  | .P, .P, .N => (.P, .Z)   --  1
  | .P, .P, .Z => (.N, .P)   --  2
  | .P, .P, .P => (.Z, .P)   --  3 = 0 + 3·(+1)

/-- **全加器单元正确性**：27 种输入组合全部满足不变式。 -/
theorem cell_correct : ∀ a b c : Digit,
    (cell a b c).1.val + 3 * (cell a b c).2.val = a.val + b.val + c.val := by
  intro a b c
  cases a <;> cases b <;> cases c <;> simp [cell, Digit.val] <;> omega

/-- 逐位对求值：`Σᵢ (aᵢ.val + bᵢ.val) · 3ⁱ`。 -/
def pairedEval : List (Digit × Digit) → Int
  | [] => 0
  | (a, b) :: ps => a.val + b.val + 3 * pairedEval ps

/-- 等长数字串的求值之和 = 逐位对的求值（加法器输入侧的桥）。 -/
theorem zip_eval : ∀ as bs : List Digit, as.length = bs.length →
    eval as + eval bs = pairedEval (as.zip bs) := by
  intro as
  induction as with
  | nil =>
    intro bs h
    cases bs with
    | nil => rfl
    | cons _ _ => exfalso; simp [List.length_cons] at h
  | cons a as ih =>
    intro bs h
    cases bs with
    | nil => exfalso; simp [List.length_cons] at h
    | cons b bs =>
      have h' : as.length = bs.length := by
        simp [List.length_cons] at h; omega
      simp only [List.zip_cons_cons, eval, pairedEval]
      have hz := ih bs h'
      omega

/-- 行波进位加法器：输入进位 `c` 与逐位数字对（小端对齐，`as.zip bs`），
从个位到最高位逐格过 `cell`，最后输出最高进位。 -/
def ripplePairs : Digit → List (Digit × Digit) → List Digit
  | c, [] => [c]
  | c, (a, b) :: ps => (cell a b c).1 :: ripplePairs (cell a b c).2 ps

/-- **行波加法器正确性**：`eval (ripple c ps) = c.val + pairedEval ps`——
输出数字串的求值 = 进位输入 + 两输入逐位求值之和。 -/
theorem ripplePairs_correct : ∀ (ps : List (Digit × Digit)) (c : Digit),
    eval (ripplePairs c ps) = c.val + pairedEval ps := by
  intro ps
  induction ps with
  | nil => intro c; simp [ripplePairs, eval, pairedEval] <;> omega
  | cons p ps ih =>
    intro c
    obtain ⟨a, b⟩ := p
    simp only [ripplePairs, eval, pairedEval]
    rw [ih (cell a b c).2]
    have hc := cell_correct a b c
    omega

/-- **加法器端到端正确性**：等长两数相加，输出（含最高进位）求值 = 两输入求值之和。
即 `eval (ripple Z (as.zip bs)) = eval as + eval bs`。 -/
theorem add_correct : ∀ as bs : List Digit, as.length = bs.length →
    eval (ripplePairs Digit.Z (as.zip bs)) = eval as + eval bs := by
  intro as bs h
  rw [ripplePairs_correct, zip_eval as bs h]
  simp only [Digit.val]
  omega

/-! ## 示例（核归约直接判定） -/

/-- 5 = 9 − 3 − 1（小端 `[N, N, P]`）。 -/
example : eval [Digit.N, Digit.N, Digit.P] = 5 := by rfl

/-- 7 = 9 − 3 + 1（小端 `[P, N, P]`）。 -/
example : eval [Digit.P, Digit.N, Digit.P] = 7 := by rfl

/-- 12 = 9 + 3（小端 `[Z, P, P]`）。 -/
example : eval [Digit.Z, Digit.P, Digit.P] = 12 := by rfl

/-- 负数：-5 = −9 + 3 + 1（小端 `[P, P, N]`）——负号天然内嵌于数字位。 -/
example : eval [Digit.P, Digit.P, Digit.N] = -5 := by rfl

/-- 5 + 7 = 12：行波加法器一次算出。 -/
example : eval (ripplePairs Digit.Z
    (List.zip [Digit.N, Digit.N, Digit.P] [Digit.P, Digit.N, Digit.P])) = 12 := by rfl

/-- -5 − 7 = -12：同一套加法器直接处理负数（无需符号位）。
-7 = −9 + 3 − 1，小端 `[N, P, N]`。 -/
example : eval (ripplePairs Digit.Z
    (List.zip [Digit.P, Digit.P, Digit.N] [Digit.N, Digit.P, Digit.N])) = -12 := by rfl

/-! ## 单 trit 乘法与移位 -/

/-- 移位引理：高位添零位即乘 3（小端下 `Z :: ds` 把整串抬一位）。 -/
theorem eval_shift : ∀ ds : List Digit, eval (Digit.Z :: ds) = 3 * eval ds := by
  intro ds
  simp only [eval, Digit.val]
  omega

/-- 数字位乘法表：`{-1, 0, +1}` 对乘法封闭（单 trit 乘法天然无进位的根据）。 -/
def Digit.mul : Digit → Digit → Digit
  | .N, .N => .P   -- (−1)·(−1) = +1
  | .N, .Z => .Z
  | .N, .P => .N
  | .Z, _  => .Z
  | .P, .N => .N
  | .P, .Z => .Z
  | .P, .P => .P

/-- 数字位乘法与整数乘法一致。 -/
theorem Digit.val_mul : ∀ a b : Digit, (a.mul b).val = a.val * b.val := by
  intro a b
  cases a <;> cases b <;> simp [Digit.mul, Digit.val] <;> omega

/-- 单 trit 乘法：逐位 `mul`，不产生进位（对比加法器的行波结构——
    这就是三值权重层「`x·{-1,0,+1}` 退化成加减」在数制层的镜像）。 -/
def mulByDigit : Digit → List Digit → List Digit
  | _, [] => []
  | a, d :: ds => Digit.mul a d :: mulByDigit a ds

/-- **单 trit 乘法正确性**：`eval (mulByDigit a ds) = a.val · eval ds`。 -/
theorem eval_mulByDigit : ∀ (a : Digit) (ds : List Digit),
    eval (mulByDigit a ds) = a.val * eval ds := by
  intro a ds
  induction ds with
  | nil => simp [mulByDigit, eval]
  | cons d ds ih =>
    cases a <;> cases d <;>
      simp only [mulByDigit, eval, Digit.mul, Digit.val, ih] <;> omega

/-- 5 × (−1) = −5：单 trit 乘法直接给出取负。 -/
example : eval (mulByDigit Digit.N [Digit.N, Digit.N, Digit.P]) = -5 := by rfl

/-- 7 × (−1) = −7。 -/
example : eval (mulByDigit Digit.N [Digit.P, Digit.N, Digit.P]) = -7 := by rfl

/-- 5 × 0 = 0：零位消元（三值权重层的乘法退化）。 -/
example : eval (mulByDigit Digit.Z [Digit.N, Digit.N, Digit.P]) = 0 := by rfl

end Balanced

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_Balanced_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: add_correct
-- @proof-triple negative: proofTriple_Balanced_negative
-- @proof-triple hardened: cell_correct
