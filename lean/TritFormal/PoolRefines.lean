/-
trit-formal / PoolRefines.lean

**`trit-ops::pool`（`pool.rs` 顶层控制流）的隔离 refinement 证明**
（对应 `crates/trit-ops/src/pool.rs` 的 `Pool::new`、`Pool::threads`、
`Pool::run`）。

证明口径：
- `PoolInitRefines`：`Pool::new` 的 `n.max(1)` 规范化与 worker 数 `n-1`
  对齐；`threadsOf n = max n 1`、`workersOf n + 1 = threadsOf n`；
- `PoolRunRefines`：逐分支证明 nested 优先且零副作用、单线程直接调用
  index 0 且不动 `job/pending/epoch/panicked`、leftover 检查在安装新 job
  之前先清 `panicked` 并移除旧 job、正常多线程路径清 job / `pending=0` /
  `epoch+1` / 记录 worker panic、错误优先级 `mainPanic > workerPanic > ok`；
- `dispatchModel` 与 `rangeNat`：正常多线程派发恰为 `0..threads-1`，
  nested / leftover 拦截时为空，单线程为 `[0]`；
- 边界：内存序、`run_lock` 等待、`deadlock` 等待图、`backoff` 自旋、
  `workers::start` 的部分启动回收与 `Drop` 停表不在本规格内（见 `pool/**`
  与 loom 测试）；`workersOk` 由调用方按 worker 数给出，worker 的执行
  集合 `1..threads-1` 由 `dispatchModel` 与 `rangeNat` 对齐。
-/

import TritFormal.Spec.PoolSpec

namespace TritFormal
namespace PoolRefines

open PoolSpec

theorem rangeNatGo_length (k : Nat) (n : Nat) :
    (rangeNatGo k n).length = n := by
  induction n generalizing k with
  | zero => simp [rangeNatGo]
  | succ m ih => simp [rangeNatGo, ih]

theorem rangeNat_length (n : Nat) : (rangeNat n).length = n := by
  simp [rangeNat, rangeNatGo_length]

theorem threadsOf_pos (n : Nat) : 1 ≤ threadsOf n := by
  cases n <;> simp [threadsOf]

theorem threadsOf_ne_one_lt (n : Nat) (h : threadsOf n ≠ 1) : 1 < threadsOf n := by
  have hp := threadsOf_pos n
  omega

theorem pool_new_refines (n : Nat) : PoolInitRefines n := by
  refine ⟨rfl, rfl, ?_⟩
  unfold threadsOf workersOf
  omega

theorem pool_run_refines (n : Nat) (st : PoolState) (mainOk : Bool)
    (workersOk : List Bool) : PoolRunRefines n st mainOk workersOk := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro hinside
    simp [runModel, hinside]
  · intro hinside h1
    simp [runModel, hinside, h1]
  · intro hinside hgt hjob
    have hne : threadsOf n ≠ 1 := by omega
    simp [runModel, hinside, hne, hjob]
  · intro hinside hgt hjob
    have hne : threadsOf n ≠ 1 := by omega
    cases mainOk <;> simp [runModel, hinside, hne, hjob]
  · intro hinside hgt hjob
    have hne : threadsOf n ≠ 1 := by omega
    simp [dispatchModel, hinside, hne, hjob]
  · intro hinside
    simp [dispatchModel, hinside]
  · intro hinside hgt hjob
    have hne : threadsOf n ≠ 1 := by omega
    simp [dispatchModel, hinside, hne, hjob]
  · cases hi : st.inside with
    | true => simp [dispatchModel, hi]
    | false =>
        by_cases h1 : threadsOf n = 1
        · simp [dispatchModel, hi, h1]
        · by_cases hj : st.jobPresent
          · simp [dispatchModel, hi, h1, hj]
          · simp [dispatchModel, hi, h1, hj, rangeNat_length]

/-! ### 证明三件套锚点 -/

/-- 正例锚点：4 线程正常派发 `[0,1,2,3]`；单线程忽略 job 槽、状态不变。 -/
theorem pool_positive :
    runModel 4
        { jobPresent := false, pending := 0, epoch := 7, panicked := true,
          inside := false }
        true [true, true, true] =
      (RunOutcome.ok,
       { jobPresent := false, pending := 0, epoch := 8, panicked := false,
         inside := false }) ∧
    dispatchModel 4
        { jobPresent := false, pending := 0, epoch := 7, panicked := true,
          inside := false } = [0, 1, 2, 3] ∧
    runModel 1
        { jobPresent := true, pending := 9, epoch := 5, panicked := true,
          inside := false }
        true [false] =
      (RunOutcome.ok,
       { jobPresent := true, pending := 9, epoch := 5, panicked := true,
         inside := false }) ∧
    dispatchModel 1
        { jobPresent := true, pending := 9, epoch := 5, panicked := true,
          inside := false } = [0] := by
  decide

/-- 反例锚点：nested 优先于 leftover；leftover 清旧 job/panicked；
主线程 panic 优先于 worker panic；worker panic 传播且状态可复用。 -/
theorem pool_negative :
    RunOutcome.nestedPanic ≠ RunOutcome.ok ∧
    runModel 4
        { jobPresent := true, pending := 2, epoch := 1, panicked := true,
          inside := true }
        false [false] =
      (RunOutcome.nestedPanic,
       { jobPresent := true, pending := 2, epoch := 1, panicked := true,
         inside := true }) ∧
    runModel 4
        { jobPresent := true, pending := 2, epoch := 1, panicked := true,
          inside := false }
        true [true] =
      (RunOutcome.leftoverPanic,
       { jobPresent := false, pending := 2, epoch := 1, panicked := false,
         inside := false }) ∧
    runModel 4
        { jobPresent := false, pending := 0, epoch := 1, panicked := false,
          inside := false }
        false [false] =
      (RunOutcome.mainPanic,
       { jobPresent := false, pending := 0, epoch := 2, panicked := true,
         inside := false }) ∧
    runModel 2
        { jobPresent := false, pending := 0, epoch := 7, panicked := false,
          inside := false }
        true [false] =
      (RunOutcome.workerPanic,
       { jobPresent := false, pending := 0, epoch := 8, panicked := true,
         inside := false }) := by
  decide

-- @proof-triple positive: pool_positive
-- @proof-triple negative: pool_negative
-- @proof-triple hardened: pool_run_refines

end PoolRefines
end TritFormal