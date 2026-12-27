import TritFormal.WgslMask2
import TritFormal.WgslTernary
import TritFormal.WgslDp4a
import TritFormal.WgslMask2VariantsSource
import Init.RCases
import Init.Omega
import Init.NotationExtra

/-!
`crates/trit-gpu/src/matmul/mask2/` 下实验变体的源级模型。

静态 WGSL 部件由 `WgslMask2VariantsSource` 冻结；本模块覆盖各变体共用的
核心算术、列映射、clamp 读取、LDS 转置寻址、burst 打包索引与 split 区间：

- 四条算术路径（`Raw4` / `Union2` / `Hot2` / `Staged2`）在任意双导轨位模式下
  都等于 `wordDot`（`products4` / `unions2` / `four` 的 lane 语义）；
- `colmap`：`colMap P x + j*P`（P∈{1,2,4,8}, x<8, j<4）在 0..31 上两两不同；
- `partial4` 的 `min(origin + offs, limit - 1)` 在 `limit > 0` 时把行/列压进界内，
  `put1` 只在 guard 成立时写 `r*n+c < m*n`；
- `stripe_lds8` 的 1024 槽共享地址 `plane*64 + (tid ^ (plane%8))` 在
  `plane<16, tid<64` 时界内且单射；
- `reuse` 的 floor/ceil split 区间两两不交并覆盖 `[0, words)`（factor=2/4）；
- `burst` 的 scalar 尾块零填充与 vec4 索引在 `words` 4 对齐时逐 word 一致。

边界：Rust 侧字符串拼接/模板渲染（`arith.rs` 宏、`colmap.rs` 宏、
`reuse/render.rs` 模板）由 Rust 测试覆盖，不在 Lean 模型内；subgroup 归约
（`stripe_wave.wgsl` / `stripe_shuffle8`）的物理 lane/shuffle 语义、共享内存
硬件内存序与真实 GPU 执行也不在证明范围内。
-/

namespace TritFormal.WGSL

/-! ## 四条算术路径 -/

/-- `products4` 的一个 lane：四组 popc 原始展开。 -/
def products4Lane (ap an bp bn : UInt32) : Int :=
  (popc (ap &&& bp) : Int) + (popc (an &&& bn) : Int)
    - (popc (ap &&& bn) : Int) - (popc (an &&& bp) : Int)

theorem products4Lane_eq_wordDot (ap an bp bn : UInt32) :
    products4Lane ap an bp bn = wordDot ap an bp bn := rfl

/-- `unions2` 的一个 lane：同号/异号各合并成一次 popc。 -/
def unions2Lane (ap an bp bn : UInt32) : Int :=
  ternaryWord ap an bp bn

theorem unions2Lane_eq_wordDot (ap an bp bn : UInt32) :
    unions2Lane ap an bp bn = wordDot ap an bp bn :=
  ternaryWord_eq_wordDot ap an bp bn

/-- `four(mask, sign, bmask, bsign)` 的一个 lane：2-popc 公式。 -/
def fourLane (am asgn bm bsgn : UInt32) : Int :=
  let v := am &&& bm
  (popc v : Int) - 2 * (popc (v &&& (asgn ^^^ bsgn)) : Int)

theorem u32_xor_cancel (x y : UInt32) : (x ^^^ y) ^^^ y = x := by
  apply UInt32.toBitVec_inj.mp
  apply BitVec.eq_of_getLsbD_eq
  intro i _
  simp [UInt32.toBitVec_xor, BitVec.getLsbD_xor]

theorem fourLane_eq_wordDot (am asgn bm bsgn : UInt32) :
    fourLane am asgn bm bsgn =
      wordDot (am ^^^ asgn) asgn (bm ^^^ bsgn) bsgn := by
  have h := mask2WordDot_eq_wordDot (am ^^^ asgn) asgn (bm ^^^ bsgn) bsgn
  unfold mask2WordDot at h
  rw [u32_xor_cancel am asgn, u32_xor_cancel bm bsgn] at h
  unfold fourLane
  exact h

/-- `Raw4` 路径的逐 lane 点积。 -/
def raw4Dot (ap an bp bn : UInt32) : Int := products4Lane ap an bp bn

/-- `Union2` 路径的逐 lane 点积。 -/
def union2Dot (ap an bp bn : UInt32) : Int := unions2Lane ap an bp bn

/-- `Hot2`：装载 `mask = pos`，点积时再异或 `neg` 折叠成 `mask2` 形式。 -/
def hot2Dot (ap an bp bn : UInt32) : Int :=
  fourLane (ap ^^^ an) an (bp ^^^ bn) bn

/-- `Staged2`：装载时即存 `mask = pos ^ neg`，点积直接读 `four`。 -/
def staged2Dot (ap an bp bn : UInt32) : Int :=
  fourLane (ap ^^^ an) an (bp ^^^ bn) bn

theorem raw4Dot_eq_wordDot (ap an bp bn : UInt32) :
    raw4Dot ap an bp bn = wordDot ap an bp bn :=
  products4Lane_eq_wordDot ap an bp bn

theorem union2Dot_eq_wordDot (ap an bp bn : UInt32) :
    union2Dot ap an bp bn = wordDot ap an bp bn :=
  unions2Lane_eq_wordDot ap an bp bn

theorem hot2Dot_eq_wordDot (ap an bp bn : UInt32) :
    hot2Dot ap an bp bn = wordDot ap an bp bn := by
  unfold hot2Dot
  rw [fourLane_eq_wordDot, u32_xor_cancel ap an, u32_xor_cancel bp bn]

theorem staged2Dot_eq_wordDot (ap an bp bn : UInt32) :
    staged2Dot ap an bp bn = wordDot ap an bp bn := by
  unfold staged2Dot
  rw [fourLane_eq_wordDot, u32_xor_cancel ap an, u32_xor_cancel bp bn]

/-! ## colmap：列映射的两两不同 -/

/-- WGSL `(x & ~(P-1)) * 4 + (x & (P-1))` 对 P∈{1,2,4,8} 的算术形式。 -/
def colMap (P x : Nat) : Nat := (x / P) * (4 * P) + x % P

theorem colMap_lt32 {P x : Nat}
    (hP : P = 1 ∨ P = 2 ∨ P = 4 ∨ P = 8) (hx : x < 8) :
    colMap P x < 32 := by
  have hPpos : 0 < P := by omega
  rcases hP with hP | hP | hP | hP <;> rw [hP]
  all_goals
    unfold colMap
    have hdm := Nat.div_add_mod x P
    have hmod := Nat.mod_lt x hPpos
    omega

theorem colMap_add_lt32 {P x j : Nat}
    (hP : P = 1 ∨ P = 2 ∨ P = 4 ∨ P = 8) (hx : x < 8) (hj : j < 4) :
    colMap P x + j * P < 32 := by
  have hPpos : 0 < P := by omega
  rcases hP with hP | hP | hP | hP <;> rw [hP]
  all_goals
    unfold colMap
    have hdm := Nat.div_add_mod x P
    have hmod := Nat.mod_lt x hPpos
    omega

/-- 同一 `colmap` 布局里 `(x, j)` 到局部列号的映射在 32 个点上单射。 -/
theorem colMap_add_injective {P x j x' j' : Nat}
    (hP : P = 1 ∨ P = 2 ∨ P = 4 ∨ P = 8)
    (hx : x < 8) (hx' : x' < 8) (hj : j < 4) (hj' : j' < 4)
    (h : colMap P x + j * P = colMap P x' + j' * P) :
    x = x' ∧ j = j' := by
  have hPpos : 0 < P := by omega
  rcases hP with hP | hP | hP | hP <;> rw [hP] at h
  all_goals
    refine ⟨?_, ?_⟩
    · have h1 := h
      unfold colMap at h1
      have hdx := Nat.div_add_mod x P
      have hdx' := Nat.div_add_mod x' P
      have hmod := Nat.mod_lt x hPpos
      have hmod' := Nat.mod_lt x' hPpos
      omega
    · have h1 := h
      unfold colMap at h1
      have hdx := Nat.div_add_mod x P
      have hdx' := Nat.div_add_mod x' P
      have hmod := Nat.mod_lt x hPpos
      have hmod' := Nat.mod_lt x' hPpos
      omega

/-- `partial4` 的 clamp：`min (r + off) (m - 1)` 在 `m > 0` 时落在 `[0, m)`。 -/
def clampRow (r m : Nat) : Nat := min r (m - 1)

theorem clampRow_lt {r m : Nat} (hm : 0 < m) : clampRow r m < m := by
  unfold clampRow
  omega

/-- 经 clamp 后的行号加 word 偏移仍落在 `m * kw` 内。 -/
theorem clamped_index_lt {m kw row off w : Nat}
    (hm : 0 < m) (hw : w < kw) :
    clampRow (row + off) m * kw + w < m * kw :=
  global_kw_index_lt (clampRow_lt hm) hw

theorem putIndex_lt {m n r c : Nat} (hr : r < m) (hc : c < n) :
    r * n + c < m * n :=
  global_kw_index_lt hr hc

/-! ## stripe_lds8：1024 槽共享转置地址 -/

/-- `stage_row` / `ps[addr(plane,tid)]` 的地址：`plane * 64 + (tid ^ (plane % 8))`。 -/
def stripeAddr (plane tid : Nat) : Nat :=
  plane * 64 + (tid ^^^ (plane % 8))

theorem stripeAddr_lt {plane tid : Nat} (hp : plane < 16) (ht : tid < 64) :
    stripeAddr plane tid < 1024 := by
  unfold stripeAddr
  have hp8 : plane % 8 < 64 := by
    have h := Nat.mod_lt plane (by decide : 0 < 8)
    omega
  have hx : tid ^^^ (plane % 8) < 64 := by
    have h64 : (2 : Nat) ^ 6 = 64 := by decide
    have htid64 : tid < 2 ^ 6 := by omega
    have hp864 : plane % 8 < 2 ^ 6 := by omega
    have h := Nat.xor_lt_two_pow (n := 6) htid64 hp864
    rw [h64] at h
    exact h
  omega

theorem div64_add_eq {a x : Nat} (hx : x < 64) : (a * 64 + x) / 64 = a := by
  have heq : a * 64 + x = x + 64 * a := by omega
  rw [heq, Nat.add_mul_div_left x a (by decide : 0 < 64)]
  rw [Nat.div_eq_of_lt hx, Nat.zero_add]

/-- 同一 plane 的 64 个槽两两不同，不同 plane 占用互不相交的 64 槽段。 -/
theorem stripeAddr_injective {plane tid plane' tid' : Nat}
    (_hp : plane < 16) (ht : tid < 64)
    (hp' : plane' < 16) (ht' : tid' < 64)
    (h : stripeAddr plane tid = stripeAddr plane' tid') :
    plane = plane' ∧ tid = tid' := by
  unfold stripeAddr at h
  have hx : tid ^^^ (plane % 8) < 64 := by
    have h64 : (2 : Nat) ^ 6 = 64 := by decide
    have hmod := Nat.mod_lt plane (by decide : 0 < 8)
    have htid64 : tid < 2 ^ 6 := by omega
    have hp864 : plane % 8 < 2 ^ 6 := by omega
    have h' := Nat.xor_lt_two_pow (n := 6) htid64 hp864
    rw [h64] at h'
    exact h'
  have hx' : tid' ^^^ (plane' % 8) < 64 := by
    have h64 : (2 : Nat) ^ 6 = 64 := by decide
    have hmod := Nat.mod_lt plane' (by decide : 0 < 8)
    have htid64 : tid' < 2 ^ 6 := by omega
    have hp864 : plane' % 8 < 2 ^ 6 := by omega
    have h' := Nat.xor_lt_two_pow (n := 6) htid64 hp864
    rw [h64] at h'
    exact h'
  have hplane : plane = plane' := by
    have hdiv : (plane * 64 + (tid ^^^ (plane % 8))) / 64 =
        (plane' * 64 + (tid' ^^^ (plane' % 8))) / 64 := congrArg (fun x => x / 64) h
    rw [div64_add_eq hx, div64_add_eq hx'] at hdiv
    exact hdiv
  subst hplane
  have hxeq : tid ^^^ (plane % 8) = tid' ^^^ (plane % 8) := by omega
  exact ⟨rfl, xor_cancel_right hxeq⟩

/-! ## reuse：factor = 2 / 4 的连续 split 区间 -/

def reuseFactorValid (factor : Nat) : Prop := factor = 2 ∨ factor = 4

def reuseSpan (words factor : Nat) : Nat := (words + factor - 1) / factor

def reuseBegin (words factor z : Nat) : Nat := z * reuseSpan words factor

def reuseEnd (words factor z : Nat) : Nat :=
  min (reuseBegin words factor z + reuseSpan words factor) words

theorem reuse_words_le_factor_mul_span (words factor : Nat) (hf : 0 < factor) :
    words ≤ factor * reuseSpan words factor := by
  unfold reuseSpan
  have hdm := Nat.div_add_mod (words + factor - 1) factor
  have hmod := Nat.mod_lt (words + factor - 1) hf
  omega

theorem reuse_disjoint (words factor : Nat) (_hf : 0 < factor) (z1 z2 i : Nat)
    (hi1 : reuseBegin words factor z1 ≤ i) (hi2 : i < reuseEnd words factor z1)
    (hj1 : reuseBegin words factor z2 ≤ i) (hj2 : i < reuseEnd words factor z2) :
    z1 = z2 := by
  have hlt1 : i < reuseBegin words factor z1 + reuseSpan words factor :=
    Nat.lt_of_lt_of_le hi2 (Nat.min_le_left _ _)
  have hspan : 0 < reuseSpan words factor := by
    unfold reuseBegin at hi1 hlt1
    omega
  have hz2_le : z2 ≤ z1 := by
    have hz2w_le : z2 * reuseSpan words factor ≤ i := by
      unfold reuseBegin at hj1; exact hj1
    have hi_lt : i < (z1 + 1) * reuseSpan words factor := by
      have h := Nat.lt_of_lt_of_le hi2 (Nat.min_le_left _ _)
      unfold reuseBegin at h
      rw [Nat.add_mul, Nat.one_mul]
      exact h
    have hlt : z2 * reuseSpan words factor < (z1 + 1) * reuseSpan words factor := by
      omega
    have := (Nat.mul_lt_mul_right hspan).mp hlt
    omega
  have hz1_le : z1 ≤ z2 := by
    have hz1w_le : z1 * reuseSpan words factor ≤ i := by
      unfold reuseBegin at hi1; exact hi1
    have hi_lt : i < (z2 + 1) * reuseSpan words factor := by
      have h := Nat.lt_of_lt_of_le hj2 (Nat.min_le_left _ _)
      unfold reuseBegin at h
      rw [Nat.add_mul, Nat.one_mul]
      exact h
    have hlt : z1 * reuseSpan words factor < (z2 + 1) * reuseSpan words factor := by
      omega
    have := (Nat.mul_lt_mul_right hspan).mp hlt
    omega
  omega

theorem reuse_cover (words factor : Nat) (hf : 0 < factor) (i : Nat) (hi : i < words) :
    ∃ z, z < factor ∧ reuseBegin words factor z ≤ i ∧ i < reuseEnd words factor z := by
  let w := reuseSpan words factor
  have hwpos : 0 < w := by
    by_cases hw : w = 0
    · have hle := reuse_words_le_factor_mul_span words factor hf
      change words ≤ factor * w at hle
      rw [hw, Nat.mul_zero] at hle
      omega
    · omega
  refine ⟨i / w, ?_, ?_, ?_⟩
  · rw [Nat.div_lt_iff_lt_mul hwpos]
    have hle := reuse_words_le_factor_mul_span words factor hf
    have hle' : words ≤ factor * w := hle
    have hmul : factor * w = w * factor := Nat.mul_comm factor w
    omega
  · unfold reuseBegin
    change (i / w) * w ≤ i
    exact Nat.div_mul_le_self i w
  · unfold reuseEnd reuseBegin
    change i < min ((i / w) * w + w) words
    exact Nat.lt_min.mpr ⟨Nat.lt_div_mul_add hwpos, hi⟩

theorem reuseBegin_add_lt_2p32 (words factor z : Nat)
    (hfactor : reuseFactorValid factor)
    (hw : words + 3 < 2 ^ 32) (hz : z < factor) :
    reuseBegin words factor z + reuseSpan words factor < 2 ^ 32 := by
  have hfpos : 0 < factor := by
    rcases hfactor with rfl | rfl <;> decide
  have hf4 : factor ≤ 4 := by
    rcases hfactor with rfl | rfl <;> decide
  have hspan_le : reuseSpan words factor * factor ≤ words + factor - 1 := by
    unfold reuseSpan
    have hdm := Nat.div_add_mod (words + factor - 1) factor
    have hmod := Nat.mod_lt (words + factor - 1) hfpos
    rw [Nat.mul_comm ((words + factor - 1) / factor) factor]
    omega
  have hz1 : z + 1 ≤ factor := Nat.succ_le_of_lt hz
  have hmul : (z + 1) * reuseSpan words factor ≤
      factor * reuseSpan words factor :=
    Nat.mul_le_mul_right _ hz1
  have hcomm : factor * reuseSpan words factor =
      reuseSpan words factor * factor :=
    Nat.mul_comm factor _
  have hEq : reuseBegin words factor z + reuseSpan words factor =
      (z + 1) * reuseSpan words factor := by
    unfold reuseBegin
    rw [Nat.succ_mul]
  rw [hEq]
  omega

/-! ## burst：scalar 尾块零填充与 vec4 索引 -/

/-- `burst_scalar.wgsl` 的 `qa/qb` 单 lane：越界字填 0。 -/
def burstScalarLane (buf : Nat → UInt32) (words line q j : Nat) : UInt32 :=
  if q * 4 + j < words then buf (line * words + (q * 4 + j)) else 0

theorem burstScalarLane_index_lt {m words line q j : Nat}
    (hline : line < m) (hidx : q * 4 + j < words) :
    line * words + (q * 4 + j) < m * words :=
  global_kw_index_lt hline hidx

/-- `burst_vec.wgsl` 的 u32 数组下标（vec4 元素 `idx` 展开成 4 个 word）。 -/
def burstVecWordIndex (words line q j : Nat) : Nat :=
  4 * (line * (words / 4) + q) + j

theorem burstVecWordIndex_eq {words line q j : Nat} (h4 : words = 4 * (words / 4)) :
    burstVecWordIndex words line q j = line * words + q * 4 + j := by
  unfold burstVecWordIndex
  rw [Nat.mul_add]
  have hlin : 4 * (line * (words / 4)) = line * words := by
    calc
      4 * (line * (words / 4)) = (4 * line) * (words / 4) := by
        rw [Nat.mul_assoc]
      _ = (line * 4) * (words / 4) := by rw [Nat.mul_comm 4 line]
      _ = line * (4 * (words / 4)) := by rw [Nat.mul_assoc]
      _ = line * words := by rw [← h4]
  rw [hlin, Nat.mul_comm 4 q]

theorem burstVecLane_index_lt {m words line q j : Nat}
    (h4 : words = 4 * (words / 4)) (hline : line < m)
    (hq : q < words / 4) (hj : j < 4) :
    4 * (line * (words / 4) + q) + j < m * words := by
  have heq := burstVecWordIndex_eq (words := words) (line := line) (q := q) (j := j) h4
  change burstVecWordIndex words line q j < m * words
  rw [heq]
  have hidx : q * 4 + j < words := by
    have hq1 : q + 1 ≤ words / 4 := Nat.succ_le_of_lt hq
    have hmul : 4 * (q + 1) ≤ words := by
      rw [h4]
      exact Nat.mul_le_mul_left 4 hq1
    omega
  simpa [Nat.add_assoc] using global_kw_index_lt hline hidx

/-! ## 变体安全包 -/

/-- `colmap` / `stripe` 共用的安全面：clamp 后的全局读界、输出 guard 与
    `colmap` 列单射。 -/
structure ColmapSafety (p : Params) (baseRow baseCol : Nat) : Prop where
  fits : FitBounds p
  mPos : 0 < p.m
  nPos : 0 < p.n
  baseRowArith : baseRow + 31 < 2 ^ 32
  baseColArith : baseCol + 31 < 2 ^ 32
  colMapLt : ∀ P x j, P = 1 ∨ P = 2 ∨ P = 4 ∨ P = 8 → x < 8 → j < 4 →
    colMap P x + j * P < 32
  colMapInjective : ∀ P x j x' j', P = 1 ∨ P = 2 ∨ P = 4 ∨ P = 8 →
    x < 8 → x' < 8 → j < 4 → j' < 4 →
    colMap P x + j * P = colMap P x' + j' * P → x = x' ∧ j = j'
  clampReadA : ∀ row off w, w < p.words →
    clampRow (row + off) p.m * p.words + w < p.m * p.words
  clampReadB : ∀ col off w, w < p.words →
    clampRow (col + off) p.n * p.words + w < p.n * p.words
  output : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n
  barriersUniform : True

theorem colmap_safety (p : Params) (baseRow baseCol : Nat) (hfit : FitBounds p)
    (hm : 0 < p.m) (hn : 0 < p.n)
    (hrow : baseRow + 31 < 2 ^ 32) (hcol : baseCol + 31 < 2 ^ 32) :
    ColmapSafety p baseRow baseCol := by
  refine ⟨hfit, hm, hn, hrow, hcol, ?_, ?_, ?_, ?_, ?_, trivial⟩
  · intro P x j hP hx hj
    exact colMap_add_lt32 hP hx hj
  · intro P x j x' j' hP hx hx' hj hj' h
    exact colMap_add_injective hP hx hx' hj hj' h
  · intro row off w hw
    exact clamped_index_lt hm hw
  · intro col off w hw
    exact clamped_index_lt hn hw
  · intro row col hr hc
    exact putIndex_lt hr hc

/-- `stripe_lds8` 的共享安全包：1024 槽地址界内、单射、clamp 读与输出 guard。 -/
structure StripeLdsSafety (p : Params) (baseRow baseCol : Nat) : Prop where
  fits : FitBounds p
  mPos : 0 < p.m
  nPos : 0 < p.n
  baseRowArith : baseRow + 31 < 2 ^ 32
  baseColArith : baseCol + 31 < 2 ^ 32
  addrLt : ∀ plane tid, plane < 16 → tid < 64 → stripeAddr plane tid < 1024
  addrInjective : ∀ plane tid plane' tid',
    plane < 16 → tid < 64 → plane' < 16 → tid' < 64 →
    stripeAddr plane tid = stripeAddr plane' tid' → plane = plane' ∧ tid = tid'
  clampReadA : ∀ row off w, w < p.words →
    clampRow (row + off) p.m * p.words + w < p.m * p.words
  clampReadB : ∀ col off w, w < p.words →
    clampRow (col + off) p.n * p.words + w < p.n * p.words
  output : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n
  barriersUniform : True

theorem stripe_lds_safety (p : Params) (baseRow baseCol : Nat) (hfit : FitBounds p)
    (hm : 0 < p.m) (hn : 0 < p.n)
    (hrow : baseRow + 31 < 2 ^ 32) (hcol : baseCol + 31 < 2 ^ 32) :
    StripeLdsSafety p baseRow baseCol := by
  refine ⟨hfit, hm, hn, hrow, hcol, ?_, ?_, ?_, ?_, ?_, trivial⟩
  · intro plane tid hp ht
    exact stripeAddr_lt hp ht
  · intro plane tid plane' tid' hp ht hp' ht' h
    exact stripeAddr_injective hp ht hp' ht' h
  · intro row off w hw
    exact clamped_index_lt hm hw
  · intro col off w hw
    exact clamped_index_lt hn hw
  · intro row col hr hc
    exact putIndex_lt hr hc

/-- `reuse` split 的安全包：factor=2/4 的覆盖、不交与区间终点不回绕。 -/
structure ReuseSplitSafety (words factor : Nat) : Prop where
  factorValid : reuseFactorValid factor
  spanCover : words ≤ factor * reuseSpan words factor
  cover : ∀ i, i < words →
    ∃ z, z < factor ∧ reuseBegin words factor z ≤ i ∧ i < reuseEnd words factor z
  disjoint : ∀ z1 z2 i,
    reuseBegin words factor z1 ≤ i → i < reuseEnd words factor z1 →
    reuseBegin words factor z2 ≤ i → i < reuseEnd words factor z2 → z1 = z2
  endArith : ∀ z, z < factor →
    reuseBegin words factor z + reuseSpan words factor < 2 ^ 32

theorem reuse_split_safety (words factor : Nat) (hfactor : reuseFactorValid factor)
    (hw : words + 3 < 2 ^ 32) :
    ReuseSplitSafety words factor := by
  have hfpos : 0 < factor := by
    rcases hfactor with rfl | rfl <;> decide
  refine ⟨hfactor, reuse_words_le_factor_mul_span words factor hfpos, ?_, ?_, ?_⟩
  · intro i hi
    exact reuse_cover words factor hfpos i hi
  · intro z1 z2 i h1 h2 h3 h4
    exact reuse_disjoint words factor hfpos z1 z2 i h1 h2 h3 h4
  · intro z hz
    exact reuseBegin_add_lt_2p32 words factor z hfactor hw hz

end TritFormal.WGSL

-- @proof-triple positive: div64_add_eq
-- @proof-triple negative: reuse_cover
-- @proof-triple hardened: colmap_safety
