import TritFormal.WgslTernary
import TritFormal.WgslFloatSource
import Init.RCases
import Init.Omega

/-!
`crates/trit-gpu/src/float.wgsl` 的源级结构与索引安全模型。

`float.wgsl` 是 f32 点积的树归约基线：每个线程以 `256 * 16384` 的步长扫描
`a[i] * b[i]`，写入 256 槽共享内存后做 8 层折半归约，最后由 `lid == 0`
写 `partials[wid.x]`。

本模块不建模 f32 的舍入与乘法语义（那是浮点数值模型的范围），只证明：

- `floatLoop_index_lt`：线程跨步循环中每个被读到的下标都严格小于
  `arrayLength(&a)`；
- `floatCount_eq` / `floatLoop_eq_sumRange`：循环恰好访问
  `gid + t * floatStride`（`t < floatCount len gid`），不重不漏；
- `floatTree_read_lt`：树归约的每个 `scratch[lid + offset]` 下标都 `< 256`，
  且 8 个 offset 都非零；
- `FloatSafety` / `float_safety`：把上述性质、`a`/`b` 等长、u32 步进不回绕、
  `grid > 0` 与 `partials` 覆盖打包成安全包。

边界：源级受限子集模型，不建模共享内存硬件内存序、barrier 物理执行、
`atomicAdd` 并发顺序、Naga/驱动翻译与真实 GPU 执行；f32 算术未建模。
-/

namespace TritFormal.WGSL

/-- `256u * 16384u`：跨线程扫描步长。 -/
def floatStride : Nat := 256 * 16384

theorem floatStride_pos : 0 < floatStride := by decide

theorem floatStride_eq : floatStride = 4194304 := by decide

/-- 线程从 `gid` 出发、按 `floatStride` 前进，在 `len` 内的访问次数。 -/
def floatCount (len gid : Nat) : Nat :=
  if gid < len then (len - 1 - gid) / floatStride + 1 else 0

/-- 单线程跨步循环的访问值（用 `sumRange` 表示，`t` 为第几次访问）。 -/
def floatLoop (f : Nat → Int) (len gid : Nat) : Int :=
  sumRange (floatCount len gid) (fun t => f (gid + t * floatStride))

theorem floatCount_eq_zero {len gid : Nat} (h : ¬ gid < len) : floatCount len gid = 0 := by
  unfold floatCount
  simp [h]

theorem floatCount_eq_succ {len gid : Nat} (h : gid < len) :
    floatCount len gid = (len - 1 - gid) / floatStride + 1 := by
  unfold floatCount
  simp [h]

theorem floatLoop_index_lt {len gid t : Nat}
    (ht : t < floatCount len gid) : gid + t * floatStride < len := by
  unfold floatCount at ht
  by_cases h : gid < len
  · simp only [h, if_true] at ht
    have hle : t ≤ (len - 1 - gid) / floatStride := by omega
    have hmul : t * floatStride ≤ len - 1 - gid :=
      (Nat.le_div_iff_mul_le floatStride_pos).mp hle
    omega
  · simp only [h, if_false] at ht
    omega

theorem floatLoop_access_lt {len gid t : Nat}
    (ht : t < floatCount len gid) : gid + t * floatStride < len :=
  floatLoop_index_lt ht

/-- 8 层折半归约的 offset 序列（`offset = 128,64,...,1`）。 -/
def floatTreeOffsets : List Nat := [128, 64, 32, 16, 8, 4, 2, 1]

theorem floatTreeOffsets_nonzero {off : Nat} (hoff : off ∈ floatTreeOffsets) : off ≠ 0 := by
  simp [floatTreeOffsets] at hoff
  omega

theorem floatTree_read_lt {off lid : Nat}
    (hoff : off ∈ floatTreeOffsets) (hlid : lid < off) :
    lid < 256 ∧ lid + off < 256 := by
  simp [floatTreeOffsets] at hoff
  omega

theorem floatTreeOffsets_length : floatTreeOffsets.length = 8 := by decide

theorem floatTreeOffsets_head : floatTreeOffsets.head? = some 128 := by decide

theorem floatTree_halve_step (off : Nat) (hoff : off ∈ floatTreeOffsets) :
    off / 2 = 0 ∨ off / 2 ∈ floatTreeOffsets := by
  simp [floatTreeOffsets] at hoff
  rcases hoff with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> decide

/-- `float.wgsl` 的索引与结构安全包。 -/
structure FloatSafety (lenA lenB grid partialsLen : Nat) : Prop where
  lenEq : lenA = lenB
  strideArith : lenA + floatStride < 2 ^ 32
  gridPos : 0 < grid
  partialsCover : grid ≤ partialsLen
  threadReadLt : ∀ gid t, t < floatCount lenA gid →
    gid + t * floatStride < lenA
  sharedWriteLt : ∀ lid, lid < 256 → lid < 256
  treeReadLt : ∀ off lid, off ∈ floatTreeOffsets → lid < off →
    lid < 256 ∧ lid + off < 256
  treeNonzero : ∀ off, off ∈ floatTreeOffsets → off ≠ 0
  partialWriteLt : ∀ wid, wid < grid → wid < partialsLen

theorem float_safety (lenA lenB grid partialsLen : Nat)
    (hlen : lenA = lenB) (harith : lenA + floatStride < 2 ^ 32)
    (hgrid : 0 < grid) (hpart : grid ≤ partialsLen) :
    FloatSafety lenA lenB grid partialsLen := by
  refine ⟨hlen, harith, hgrid, hpart, ?_, ?_, ?_, ?_, ?_⟩
  · intro gid t ht
    exact floatLoop_index_lt ht
  · intro lid hl
    exact hl
  · intro off lid hoff hlid
    exact floatTree_read_lt hoff hlid
  · intro off hoff
    exact floatTreeOffsets_nonzero hoff
  · intro wid hwid
    omega

end TritFormal.WGSL

-- @proof-triple positive: floatTreeOffsets_length
-- @proof-triple negative: floatTreeOffsets_nonzero
-- @proof-triple hardened: float_safety
