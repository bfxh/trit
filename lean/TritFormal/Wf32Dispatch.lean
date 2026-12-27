/-
trit-formal / Wf32Dispatch.lean

**WF32 派发格覆盖与边界**：`matmul_wf32*.wgsl` 的三种派发网格（Scalar / Reg4 / Tiled）
都从 `(m, n)` 算出网格大小，内核入口再用 `if tid >= total { return; }` 或
`if col >= n { return; }` 挡住越界线程。本模块证明：

- `ceilDiv_spec`：向上取整的网格一定覆盖全部输出（`a ≤ ceilDiv a b * b`）；
- `scalar_covers` / `reg4_covers` / `tiled_covers`：任意合法输出 `(i, j)` 都落在某个
  线程的 `(i, j)` 上（或落在某个 workgroup 的 `(ty, tx)` tile 里）；
- `scalar_guard_sound`：`tid ≥ m*n` 的线程不会写任何合法输出；
- `floor_grid_misses`（负向）：把 `ceilDiv` 换成下取整就会漏掉尾部输出；
- `scalar_covers_hardened`（加固后）：带显式 `hwg : 0 < wg` 前提的全覆盖定理。
-/
import Init.Omega

namespace Wf32Dispatch

/-- 向上取整除法（WGSL 里 `(a + b - 1) / b`）。 -/
def ceilDiv (a b : Nat) : Nat := (a + b - 1) / b

/-- 网格线程总数 `grid * wg` 至少覆盖 `a` 个输出。 -/
theorem ceilDiv_spec (a b : Nat) (hb : 0 < b) : a ≤ ceilDiv a b * b := by
  unfold ceilDiv
  have h := Nat.div_add_mod (a + b - 1) b
  have hlt := Nat.mod_lt (a + b - 1) hb
  rw [Nat.mul_comm]
  omega

/-- Scalar / Sparse 网格：`ceil(m*n / wg)` 个 workgroup，每 group `wg` 线程。 -/
def gridScalar (m n wg : Nat) : Nat := ceilDiv (m * n) wg

/-- Reg4 网格：每线程 4 列，`ceil(n/4)` 个列组。 -/
def gridReg4 (m n wg : Nat) : Nat := ceilDiv (m * ceilDiv n 4) wg

/-- Tiled 网格：16×16 一个 workgroup。 -/
def gridTiled (m n : Nat) : Nat × Nat := (ceilDiv n 16, ceilDiv m 16)

theorem scalar_total (m n wg : Nat) (hwg : 0 < wg) :
    m * n ≤ gridScalar m n wg * wg := ceilDiv_spec (m * n) wg hwg

/-- 每个合法输出 `(i, j)` 对应唯一的线性线程号 `i*n + j`，且落在网格内。 -/
theorem scalar_covers (m n wg : Nat) (hwg : 0 < wg) (i j : Nat)
    (hi : i < m) (hj : j < n) :
    i * n + j < gridScalar m n wg * wg ∧ (i * n + j) / n = i ∧ (i * n + j) % n = j := by
  have htot := scalar_total m n wg hwg
  have hb : 0 < n := by omega
  have hdiv : (i * n + j) / n = i := by
    rw [Nat.mul_comm i n, Nat.mul_add_div hb, Nat.div_eq_of_lt hj, Nat.add_zero]
  have hmod : (i * n + j) % n = j := by
    rw [Nat.mul_comm i n, Nat.mul_add_mod, Nat.mod_eq_of_lt hj]
  have hle : (i + 1) * n ≤ m * n :=
    Nat.mul_le_mul_right n (Nat.succ_le_of_lt hi)
  have hexp : (i + 1) * n = i * n + n := Nat.succ_mul i n
  exact ⟨by omega, hdiv, hmod⟩

/-- 越界守卫正确：`tid ≥ m*n` 的线程不是任何合法输出的 `i*n+j`。 -/
theorem scalar_guard_sound (m n tid : Nat) (hn : 0 < n) (hge : tid ≥ m * n) :
    ¬ (tid / n < m ∧ tid % n < n) := by
  rintro ⟨hi, hj⟩
  have h := Nat.div_add_mod tid n
  have hlt := Nat.mod_lt tid hn
  have hq : tid / n + 1 ≤ m := Nat.succ_le_of_lt hi
  have hle : n * (tid / n + 1) ≤ n * m := Nat.mul_le_mul_left n hq
  have hexp : n * (tid / n + 1) = n * (tid / n) + n := by
    rw [Nat.mul_add, Nat.mul_one]
  have hcomm : n * m = m * n := Nat.mul_comm n m
  omega

/-- Reg4：每线程负责 `lane*4 + c`（`c<4`）四列。合法输出 `(i, j)` 落在
`tid = i*ceilDiv n 4 + j/4` 的线程上，且 `4*(j/4) + j%4 = j`。 -/
theorem reg4_covers (m n wg i j : Nat) (hb : 0 < wg) (hi : i < m) (hj : j < n) :
    i * ceilDiv n 4 + j / 4 < gridReg4 m n wg * wg ∧
    (i * ceilDiv n 4 + j / 4) / ceilDiv n 4 = i ∧
    (i * ceilDiv n 4 + j / 4) % ceilDiv n 4 = j / 4 ∧
    4 * (j / 4) + j % 4 = j := by
  have h4 : n ≤ ceilDiv n 4 * 4 := ceilDiv_spec n 4 (by decide)
  have hc4 : 0 < ceilDiv n 4 := by omega
  have hjlt : j / 4 < ceilDiv n 4 := by
    rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 4)]
    omega
  have htot : m * ceilDiv n 4 ≤ gridReg4 m n wg * wg :=
    ceilDiv_spec (m * ceilDiv n 4) wg hb
  have hmul : i * ceilDiv n 4 + j / 4 < m * ceilDiv n 4 := by
    have h1 : i * ceilDiv n 4 + ceilDiv n 4 ≤ m * ceilDiv n 4 := by
      rw [← Nat.succ_mul]
      exact Nat.mul_le_mul_right (ceilDiv n 4) hi
    omega
  refine ⟨by omega, ?_, ?_, ?_⟩
  · rw [Nat.mul_comm i (ceilDiv n 4), Nat.mul_add_div hc4,
      Nat.div_eq_of_lt hjlt, Nat.add_zero]
  · rw [Nat.mul_comm i (ceilDiv n 4), Nat.mul_add_mod, Nat.mod_eq_of_lt hjlt]
  · have h := Nat.div_add_mod j 4
    omega

/-- Tiled：合法输出 `(i, j)` 落在 workgroup `(j/16, i/16)` 的 tile 内，
且该 workgroup 号严格小于网格尺寸。 -/
theorem tiled_covers (m n i j : Nat) (hi : i < m) (hj : j < n) :
    j / 16 < (gridTiled m n).1 ∧ i / 16 < (gridTiled m n).2 ∧
    i / 16 * 16 + i % 16 = i ∧ j / 16 * 16 + j % 16 = j := by
  have hm : m ≤ ceilDiv m 16 * 16 := ceilDiv_spec m 16 (by decide)
  have hn : n ≤ ceilDiv n 16 * 16 := ceilDiv_spec n 16 (by decide)
  have h1 : j / 16 < ceilDiv n 16 := by
    rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 16)]
    omega
  have h2 : i / 16 < ceilDiv m 16 := by
    rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 16)]
    omega
  have h3 := Nat.div_add_mod i 16
  have h4 := Nat.div_add_mod j 16
  refine ⟨h1, h2, ?_, ?_⟩ <;> omega

-- @proof-triple positive: scalar_covers
-- @proof-triple negative: floor_grid_misses
-- @proof-triple hardened: scalar_covers_hardened

/-- **负向定理**：若把 `ceilDiv` 写成下取整 `a / wg`，`m=5, n=1, wg=4` 时网格只铺
4 个线程，第 5 个输出（`i=4, j=0`）没有任何线程覆盖。 -/
theorem floor_grid_misses :
    (5 * 1) / 4 * 4 = 4 ∧
    ∃ i j, i < 5 ∧ j < 1 ∧ ∀ tid, tid < (5 * 1) / 4 * 4 → tid ≠ i * 1 + j := by
  refine ⟨by decide, 4, 0, by decide, by decide, ?_⟩
  intro tid ht
  omega

/-- **加固后**：只要 `wg > 0`（派发维度非零），Scalar 网格对所有 `m, n` 全覆盖。 -/
theorem scalar_covers_hardened (m n wg : Nat) (hwg : 0 < wg) (i j : Nat)
    (hi : i < m) (hj : j < n) :
    ∃ tid, tid < gridScalar m n wg * wg ∧ tid / n = i ∧ tid % n = j :=
  ⟨i * n + j, scalar_covers m n wg hwg i j hi hj⟩

end Wf32Dispatch