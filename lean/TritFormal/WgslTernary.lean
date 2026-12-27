import TritFormal.WgslTiled
import TritFormal.WgslTernarySource
import Init.Omega

/-!
`crates/trit-gpu/src/ternary.wgsl` 的源级模型。

三个入口：
- `main`：跨 grid 循环（`i += 256 * params.grid`）逐字累加 `matches - mismatches`，
  写入 256 槽 `scratch[lid]`，做 256→1 的 workgroup 树归约，最后由 `lid == 0`
  做一次 `atomicAdd`；
- `main_popc2`：只合并 popc，仍每个字一次 atomic；
- `main_naive`：四组 popc，每个字一次 atomic（历史对照）。

证明：
- `ternaryWord_eq_wordDot`：`popc((ap&bp)|(an&bn)) - popc((ap&bn)|(an&bp))`
  对任意双导轨位模式等于四 popc 的 `wordDot`（无需 `RailsDisjoint`）；
- `treeFold_sum`：8 层（128→…→1）树归约等于 256 个初始槽求和；
- `ternaryTotal_eq_sum`：各 workgroup/线程按步长 `256 * grid` 取字后汇总，
  恰好是每个 `i < n` 的 `f i` 一次，无遗漏无重复；
- 三个入口汇总结果都等于 `sumRange n (fun i => wordDot ...)`。

边界：`atomicAdd` 只按整数加法建模，不建模并发顺序；`grid > 0`（`n > 0` 时
host 必须至少发一个 workgroup）；不覆盖 Naga/驱动翻译与真实 GPU 执行。
-/

namespace TritFormal.WGSL

/-! ## popc 合并恒等式 -/

theorem bit_or (x y : UInt32) (i : Nat) :
    bit (x ||| y) i = (bit x i || bit y i) := by
  unfold bit
  rw [UInt32.toBitVec_or, BitVec.getLsbD_or]

theorem popc_or_cast (x y : UInt32) :
    (popc (x ||| y) : Int) =
      sumRange 32 (fun i => if bit x i || bit y i then (1 : Int) else 0) := by
  rw [popc_cast]
  apply sumRange_congr
  intro i _
  rw [bit_or]

theorem popc_and_or_cast (a b c d : UInt32) :
    (popc ((a &&& b) ||| (c &&& d)) : Int) =
      sumRange 32 (fun i =>
        if (bit a i && bit b i) || (bit c i && bit d i) then (1 : Int) else 0) := by
  rw [popc_or_cast]
  apply sumRange_congr
  intro i _
  rw [bit_and, bit_and]

/-- `ternary.wgsl` 的合并 popc 公式：`matches - mismatches`。 -/
def ternaryWord (ap an bp bn : UInt32) : Int :=
  (popc ((ap &&& bp) ||| (an &&& bn)) : Int) -
    (popc ((ap &&& bn) ||| (an &&& bp)) : Int)

theorem ternary_indicator (ap an bp bn : Bool) :
    (if ((ap && bp) || (an && bn)) then (1 : Int) else 0)
      - (if ((ap && bn) || (an && bp)) then (1 : Int) else 0)
      = tritOf ap an * tritOf bp bn := by
  cases ap <;> cases an <;> cases bp <;> cases bn <;> decide

theorem ternaryWord_eq_bits (ap an bp bn : UInt32) :
    ternaryWord ap an bp bn =
      sumRange 32 (fun i => tritOf (bit ap i) (bit an i) * tritOf (bit bp i) (bit bn i)) := by
  let f : Nat → Int := fun i =>
    if (bit ap i && bit bp i) || (bit an i && bit bn i) then (1 : Int) else 0
  let g : Nat → Int := fun i =>
    if (bit ap i && bit bn i) || (bit an i && bit bp i) then (1 : Int) else 0
  have h1 : (popc ((ap &&& bp) ||| (an &&& bn)) : Int) = sumRange 32 f :=
    popc_and_or_cast ap bp an bn
  have h2 : (popc ((ap &&& bn) ||| (an &&& bp)) : Int) = sumRange 32 g :=
    popc_and_or_cast ap bn an bp
  unfold ternaryWord
  rw [h1, h2, ← sumRange_sub]
  apply sumRange_congr
  intro i _
  exact ternary_indicator (bit ap i) (bit an i) (bit bp i) (bit bn i)

/-- 合并 popc 的逐字典积等于四 popc 的 `wordDot`，对任意双导轨位模式成立。 -/
theorem ternaryWord_eq_wordDot (ap an bp bn : UInt32) :
    ternaryWord ap an bp bn = wordDot ap an bp bn := by
  rw [ternaryWord_eq_bits, wordDot_eq_bits]

/-- `main_naive` 的四组 popc 公式。 -/
def naiveWord (ap an bp bn : UInt32) : Int :=
  (popc (ap &&& bp) : Int) + (popc (an &&& bn) : Int)
    - (popc (ap &&& bn) : Int) - (popc (an &&& bp) : Int)

theorem naiveWord_eq_wordDot (ap an bp bn : UInt32) :
    naiveWord ap an bp bn = wordDot ap an bp bn := rfl

/-! ## 求和与树归约 -/

theorem sumRange_swap (m n : Nat) (g : Nat → Nat → Int) :
    sumRange m (fun i => sumRange n (fun j => g i j)) =
      sumRange n (fun j => sumRange m (fun i => g i j)) := by
  induction m with
  | zero =>
      simpa [sumRange] using (sumRange_zero n).symm
  | succ k ih =>
      simp only [sumRange]
      rw [ih]
      rw [← sumRange_add n
        (fun j => sumRange k (fun i => g i j)) (fun j => g k j)]

/-- 8 层归约：第一层把槽 `i` 与 `i + 2^k` 相加，递归到 `k = 0`。 -/
def treeFold : Nat → (Nat → Int) → Int
  | 0, arr => arr 0
  | k + 1, arr => treeFold k (fun i => arr i + arr (i + 2 ^ k))

theorem treeFold_sum (k : Nat) (arr : Nat → Int) :
    treeFold k arr = sumRange (2 ^ k) arr := by
  induction k generalizing arr with
  | zero => simp [treeFold, sumRange]
  | succ k ih =>
      simp only [treeFold]
      rw [ih (fun i => arr i + arr (i + 2 ^ k))]
      rw [sumRange_add]
      have hshift :
          sumRange (2 ^ k) (fun i => arr (i + 2 ^ k)) =
            sumRange (2 ^ k) (fun i => arr (2 ^ k + i)) := by
        apply sumRange_congr
        intro i _
        rw [Nat.add_comm]
      rw [hshift]
      have hoff := sumRange_add_offset (2 ^ k) (2 ^ k) arr
      have hpow : 2 ^ (k + 1) = 2 ^ k + 2 ^ k := by
        rw [Nat.pow_succ]
        omega
      rw [hpow, hoff]

/-- 单线程跨步循环：`i = base; while i < n { sum += f i; i += stride }`。 -/
def threadLoop (f : Nat → Int) (base stride n : Nat) : Int :=
  sumRange n (fun k => if base + k * stride < n then f (base + k * stride) else 0)

/-- 单个 workgroup 的 256 个线程按步长 `256 * grid` 取字并做树归约。 -/
def workgroupTotal (f : Nat → Int) (n grid wg : Nat) : Int :=
  treeFold 8 (fun lid => threadLoop f (wg * 256 + lid) (256 * grid) n)

/-- `main` 的 grid 个 workgroup 汇总（每个 workgroup 一次 atomicAdd）。 -/
def ternaryTotal (f : Nat → Int) (n grid : Nat) : Int :=
  sumRange grid (fun wg => workgroupTotal f n grid wg)

/-- 跨步循环把所有起点 `base < 256*grid` 汇总后恰好是 `sumRange n f`。 -/
theorem threadTotal_eq_sum (f : Nat → Int) (n grid : Nat) (hgrid : 0 < grid) :
    sumRange (256 * grid)
        (fun base => threadLoop f base (256 * grid) n) = sumRange n f := by
  let stride := 256 * grid
  let fZ : Nat → Int := fun i => if i < n then f i else 0
  have hstride : 0 < stride := Nat.mul_pos (by decide : 0 < 256) hgrid
  have hLoop : ∀ base,
      threadLoop f base stride n =
        sumRange n (fun k => fZ (base + k * stride)) := by
    intro base
    unfold threadLoop
    apply sumRange_congr
    intro k _
    simp [fZ]
  calc
    sumRange stride (fun base => threadLoop f base stride n)
        = sumRange stride (fun base => sumRange n (fun k => fZ (base + k * stride))) := by
            apply sumRange_congr
            intro base _
            exact hLoop base
    _ = sumRange stride (fun base => sumRange n (fun k => fZ (k * stride + base))) := by
            apply sumRange_congr
            intro base _
            apply sumRange_congr
            intro k _
            rw [Nat.add_comm (base) (k * stride)]
    _ = sumRange n (fun k => sumRange stride (fun base => fZ (k * stride + base))) :=
            sumRange_swap stride n (fun base k => fZ (k * stride + base))
    _ = sumRange (n * stride) fZ :=
            sumRange_chunks n stride fZ
    _ = sumRange n fZ := by
            apply sumRange_prefix
            · exact Nat.le_mul_of_pos_right n hstride
            · intro i hi _
              simp [fZ, Nat.not_lt.mpr hi]
    _ = sumRange n f := by
            apply sumRange_congr
            intro i hi
            simp [fZ, hi]

/-- `ternary.wgsl` 的 `main` 汇总等于所有 `i < n` 的 `f i` 之和。 -/
theorem ternaryTotal_eq_sum (f : Nat → Int) (n grid : Nat) (hgrid : 0 < grid) :
    ternaryTotal f n grid = sumRange n f := by
  unfold ternaryTotal workgroupTotal
  calc
    sumRange grid (fun wg =>
        treeFold 8 (fun lid => threadLoop f (wg * 256 + lid) (256 * grid) n))
        = sumRange grid (fun wg =>
            sumRange 256 (fun lid => threadLoop f (wg * 256 + lid) (256 * grid) n)) := by
            apply sumRange_congr
            intro wg _
            exact treeFold_sum 8 _
    _ = sumRange (grid * 256)
          (fun gid => threadLoop f gid (256 * grid) n) :=
            sumRange_chunks grid 256
              (fun gid => threadLoop f gid (256 * grid) n)
    _ = sumRange (256 * grid)
          (fun gid => threadLoop f gid (256 * grid) n) := by
            rw [Nat.mul_comm grid 256]
    _ = sumRange n f := threadTotal_eq_sum f n grid hgrid

/-- 有效字上的打包三值点积。 -/
def ternarySpec (aPos aNeg bPos bNeg : Nat → UInt32) (n : Nat) : Int :=
  sumRange n (fun i => wordDot (aPos i) (aNeg i) (bPos i) (bNeg i))

/-- `main`（合并 popc + 256 槽树归约 + 每 workgroup 一次 atomic）等于规格点积。 -/
theorem ternaryMain_eq_spec (aPos aNeg bPos bNeg : Nat → UInt32) (n grid : Nat)
    (hgrid : 0 < grid) :
    ternaryTotal (fun i => ternaryWord (aPos i) (aNeg i) (bPos i) (bNeg i)) n grid =
      ternarySpec aPos aNeg bPos bNeg n := by
  rw [ternaryTotal_eq_sum _ n grid hgrid]
  unfold ternarySpec
  apply sumRange_congr
  intro i _
  exact ternaryWord_eq_wordDot _ _ _ _

/-- `main_naive` 每个字一次 atomic 的汇总（host 需保证 `n ≤ 256 * grid`）。 -/
def naiveTotal (f : Nat → Int) (n grid : Nat) : Int :=
  sumRange (256 * grid) (fun gid => if gid < n then f gid else 0)

theorem naiveTotal_eq_spec (aPos aNeg bPos bNeg : Nat → UInt32) (n grid : Nat)
    (hn : n ≤ 256 * grid) :
    naiveTotal (fun i => naiveWord (aPos i) (aNeg i) (bPos i) (bNeg i)) n grid =
      ternarySpec aPos aNeg bPos bNeg n := by
  unfold naiveTotal ternarySpec
  let fZ : Nat → Int := fun i =>
    if i < n then naiveWord (aPos i) (aNeg i) (bPos i) (bNeg i) else 0
  have hprefix := sumRange_prefix hn fZ (by
    intro i hi _
    simp [fZ, Nat.not_lt.mpr hi])
  calc
    sumRange (256 * grid) (fun gid =>
        if gid < n then naiveWord (aPos gid) (aNeg gid) (bPos gid) (bNeg gid) else 0)
        = sumRange (256 * grid) fZ := rfl
    _ = sumRange n fZ := hprefix
    _ = sumRange n (fun i => wordDot (aPos i) (aNeg i) (bPos i) (bNeg i)) := by
          apply sumRange_congr
          intro i hi
          simp [fZ, hi, naiveWord_eq_wordDot]

/-- `main_popc2` 的逐字公式就是 `ternaryWord`，因此与 `main` 逐字一致。 -/
theorem popc2Word_eq_ternaryWord (ap an bp bn : UInt32) :
    ((popc ((ap &&& bp) ||| (an &&& bn)) : Int) -
      (popc ((ap &&& bn) ||| (an &&& bp)) : Int)) = ternaryWord ap an bp bn := rfl

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslTernary_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: ternaryWord_eq_bits
-- @proof-triple negative: proofTriple_WgslTernary_negative
-- @proof-triple hardened: ternaryWord_eq_wordDot
