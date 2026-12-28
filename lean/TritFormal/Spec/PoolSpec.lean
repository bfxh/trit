/-
trit-formal / Spec/PoolSpec.lean

**规格隔离层**：`crates/trit-ops/src/pool.rs` 的 `Pool::new`、`Pool::threads` 与
`Pool::run` 顶层控制流契约。

模型口径：
- `PoolState` 只观察 `job` 槽、`pending`、`epoch`、`panicked` 标志和调用线程
  的 `inside` 嵌套标记；原子顺序、内存模型、`run_lock` 互斥等待、`deadlock`
  等待图和 `backoff` 自旋由 `pool/**` 子模块与 loom 测试承接，不在本规格内；
- `threadsOf n = max n 1`，`workersOf n = max n 1 - 1`；
- `runModel` 按 `pool.rs` 的分支顺序建模：
  1. `inside = true` 先触发 nested panic，且不改任何状态；
  2. `threadsOf n = 1` 直接调用 `f(0)`，不改 `job/pending/epoch/panicked`；
  3. `threadsOf n > 1` 先把 `panicked` 清零，若 `jobPresent = true` 则取走旧 job
     后触发 leftover panic（旧 job 已移除，`pending/epoch` 不变）；
  4. 否则安装新 job、`pending := n-1`、`epoch := epoch+1`，主线程跑 index 0，
     worker 跑 1..n-1；等待完成后清 job、`pending := 0`，`panicked` 记 worker
     是否 panic；错误优先级为 `mainPanic > workerPanic > ok`；
- `dispatchModel` 返回实际会执行的闭包 index 集合：被 nested / leftover 拦截时
  为空，正常单线程为 `[0]`，正常多线程为 `0..n-1`（`dispatchRange`）。
-/

import TritFormal.Spec.SkeletonSpec
import Init.Omega

namespace TritFormal
namespace PoolSpec

/-- 规范化的线程数（含调用方主线程）。 -/
def threadsOf (n : Nat) : Nat := max n 1

/-- 启动的 worker 数（不含调用方主线程）。 -/
def workersOf (n : Nat) : Nat := max n 1 - 1

/-- 池状态的可观测投影。 -/
structure PoolState where
  jobPresent : Bool
  pending : Nat
  epoch : Nat
  panicked : Bool
  inside : Bool
  deriving DecidableEq

/-- `Pool::run` 的可观测结果分类。 -/
inductive RunOutcome where
  | nestedPanic
  | leftoverPanic
  | mainPanic
  | workerPanic
  | ok
  deriving DecidableEq

/-- worker 结果列表中是否至少有一个 panic（`false` 表示 panic）。 -/
def hasWorkerPanic : List Bool → Bool
  | [] => false
  | b :: bs => (!b) || hasWorkerPanic bs

/-- 范围 `0..n-1`，用递归定义以保持零依赖。 -/
def rangeNatGo (k : Nat) : Nat → List Nat
  | 0 => []
  | m + 1 => k :: rangeNatGo (k + 1) m

def rangeNat (n : Nat) : List Nat := rangeNatGo 0 n

/-- `Pool::run` 的顶层状态机模型。 -/
def runModel (n : Nat) (st : PoolState) (mainOk : Bool)
    (workersOk : List Bool) : RunOutcome × PoolState :=
  if st.inside then
    (RunOutcome.nestedPanic, st)
  else if threadsOf n = 1 then
    ((if mainOk then RunOutcome.ok else RunOutcome.mainPanic), st)
  else
    let cleared := { st with panicked := false }
    if st.jobPresent then
      (RunOutcome.leftoverPanic, { cleared with jobPresent := false })
    else
      let wpanic := hasWorkerPanic workersOk
      let dispatched :=
        { cleared with jobPresent := true, pending := threadsOf n - 1,
                       epoch := st.epoch + 1 }
      let finished :=
        { dispatched with jobPresent := false, pending := 0, panicked := wpanic }
      let outcome :=
        if !mainOk then RunOutcome.mainPanic
        else if wpanic then RunOutcome.workerPanic
        else RunOutcome.ok
      (outcome, finished)

/-- 会被执行的闭包 index 集合。 -/
def dispatchModel (n : Nat) (st : PoolState) : List Nat :=
  if st.inside then []
  else if threadsOf n = 1 then [0]
  else if st.jobPresent then []
  else rangeNat (threadsOf n)

/-- `Pool::new` / `threads` 的静态契约。 -/
structure PoolInitRefines (n : Nat) : Prop where
  threads_eq : threadsOf n = max n 1
  workers_eq : workersOf n = max n 1 - 1
  workers_add_one : workersOf n + 1 = threadsOf n

/-- `Pool::run` 的行为契约。 -/
structure PoolRunRefines (n : Nat) (st : PoolState) (mainOk : Bool)
    (workersOk : List Bool) : Prop where
  /-- 嵌套调用优先级最高，且状态完全不变。 -/
  nested_priority : st.inside = true →
    runModel n st mainOk workersOk = (RunOutcome.nestedPanic, st)
  /-- 单线程直接内联 `f(0)`，不改任何池状态。 -/
  single_thread : st.inside = false → threadsOf n = 1 →
    runModel n st mainOk workersOk =
      ((if mainOk then RunOutcome.ok else RunOutcome.mainPanic), st)
  /-- 旧作业残留检查先清 `panicked`，再移除旧 job 并报 leftover。 -/
  leftover_priority : st.inside = false → threadsOf n > 1 → st.jobPresent = true →
    runModel n st mainOk workersOk =
      (RunOutcome.leftoverPanic, { st with panicked := false, jobPresent := false })
  /-- 正常多线程路径：清 job、pending 归零、epoch 加一、记录 worker panic。 -/
  multi_thread : st.inside = false → threadsOf n > 1 → st.jobPresent = false →
    runModel n st mainOk workersOk =
      ((if mainOk then
          (if hasWorkerPanic workersOk then RunOutcome.workerPanic else RunOutcome.ok)
        else RunOutcome.mainPanic),
       { st with jobPresent := false, pending := 0, epoch := st.epoch + 1,
                  panicked := hasWorkerPanic workersOk })
  /-- 正常路径的派发 index 覆盖 `0..n-1`。 -/
  dispatch_normal : st.inside = false → threadsOf n > 1 → st.jobPresent = false →
    dispatchModel n st = rangeNat (threadsOf n)
  /-- 被 nested 拦截时不做任何派发。 -/
  dispatch_nested : st.inside = true → dispatchModel n st = []
  /-- 被 leftover 拦截时不做任何派发。 -/
  dispatch_leftover : st.inside = false → threadsOf n > 1 → st.jobPresent = true →
    dispatchModel n st = []
  /-- 派发列表长度等于实际执行闭包的数量。 -/
  dispatch_length : (dispatchModel n st).length =
    (if st.inside then 0
     else if threadsOf n = 1 then 1
     else if st.jobPresent then 0
     else threadsOf n)

end PoolSpec
end TritFormal