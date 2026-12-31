/-
trit-formal / Spec/PoolInternalsSpec.lean

**规格隔离层**：`crates/trit-ops/src/pool/**` 子模块的纯语义模型与行为契约。

覆盖范围：
- `shard.rs`：`ceil(len / n)` 分片、`usize` 饱和乘加、区间首尾相接且覆盖 `0..len`；
- `backoff.rs`：4096 次自旋上限、超限让出时间片、`pending == 0` 立即返回；
- `nested.rs`：同池嵌套检测、跨池放行、`Guard` 保存并恢复线程标记；
- `deadlock.rs` / `deadlock/graph.rs`：节点 `(pool, thread)` 归并规则、计数 + locked
  粘滞位边、路径自环按 locked 处理、`assert_acyclic` 仅在 `path(child,parent)` 含
  locked 边时触发；
- `workers.rs`：启动 `n - 1` 个 worker、首次失败回收已启动句柄、`stop` 置位 / bump
  epoch / join；
- `shared.rs`：`worker_loop` 的 stopped 退出、同 epoch 退避、epoch 变化重置、仅持有
  job 时递减 `pending`、panic 置位；
- `rows.rs`：`n == 1 || len < 32` 串行、否则按 `shard::of` 分片、裸指针包装往返；
- `global.rs` / `lock.rs` / `thread_key.rs` / `job.rs` / `run_lock.rs`：默认 8 线程、
  `set_threads` 规范化、`OnceLock` 单次初始化、锁中毒恢复、线程 key 首次分配 / 复用、
  job 转发、`run_lock` 空闲直取 / 被占才查环。

模型口径：
- `usize` 以 `Nat` 加上 `usizeMax = 2^64 - 1` 的 `satMul` / `satAdd` 饱和运算建模，
  所有分片契约都带 `len ≤ usizeMax` 前提；
- 等待图用函数 `DNode → DNode → Edge` 表示，`Edge.count` 是活跃注册数，
  `Edge.locked` 是 Rust 里的粘滞 OR 位（`remove` 只在计数归零时清除）；
- `Path` 是归纳关系，`from == to` 视为 locked 自环，对应 `Graph::path` 的首个分支；
- 线程调度、原子内存序、loom 交错、真实 spawn 失败的内核原因、裸指针解引用由 loom
  测试与调用方安全契约承接，不在本规格内。
-/

import Init.Omega
import Init.Data.Nat.Div.Lemmas

namespace TritFormal
namespace PoolInternalsSpec

/-! ### `shard` -/

/-- Rust `usize::MAX`（64 位平台）。 -/
def usizeMax : Nat := 18446744073709551615

/-- 饱和乘法：`k.saturating_mul(chunk)`。 -/
def satMul (a b : Nat) : Nat := min (a * b) usizeMax

/-- 饱和加法：`start.saturating_add(chunk)`。 -/
def satAdd (a b : Nat) : Nat := min (a + b) usizeMax

/-- `usize::div_ceil` 的数学定义（`(a + b - 1) / b`，`b > 0`）。 -/
def divCeil (a b : Nat) : Nat := (a + b - 1) / b

def shardChunk (len n : Nat) : Nat := divCeil len n

def shardStart (len n k : Nat) : Nat := min (satMul k (shardChunk len n)) len

def shardEnd (len n k : Nat) : Nat :=
  min (satAdd (shardStart len n k) (shardChunk len n)) len

/-- `shard::of(len, n, k)` 的区间端点。 -/
def shardOf (len n k : Nat) : Nat × Nat := (shardStart len n k, shardEnd len n k)

structure ShardRefines : Prop where
  chunk_eq : ∀ len n, shardChunk len n = divCeil len n
  start_eq : ∀ len n k, shardStart len n k = min (satMul k (shardChunk len n)) len
  end_eq : ∀ len n k,
    shardEnd len n k = min (satAdd (shardStart len n k) (shardChunk len n)) len
  bounds : ∀ len n k, len ≤ usizeMax →
    shardStart len n k ≤ shardEnd len n k ∧ shardEnd len n k ≤ len
  adjacent : ∀ len n k1 k2, len ≤ usizeMax → k1 < k2 →
    shardEnd len n k1 ≤ shardStart len n k2
  first_zero : ∀ len n, shardStart len n 0 = 0
  last_reaches_len : ∀ len n, len ≤ usizeMax → 0 < n →
    shardEnd len n (n - 1) = len
  chunk_cover : ∀ len n, 0 < n → len ≤ n * shardChunk len n
  sat_mul_caps : ∀ a b, usizeMax < a * b → satMul a b = usizeMax

/-! ### `backoff` -/

def backoffLimit : Nat := 4096

/-- `backoff::step`：返回 `(新 spins, 是否 yield)`。 -/
def backoffStep (spins : Nat) : Nat × Bool :=
  if spins < backoffLimit then (spins + 1, false) else (spins, true)

/-- `wait_pending` 一轮的可观测步：`pending == 0` 直接结束，否则执行一步 `step`。 -/
def waitStep (pending spins : Nat) : Bool × Nat :=
  if pending = 0 then (true, spins) else (false, (backoffStep spins).1)

structure BackoffRefines : Prop where
  limit_eq : backoffLimit = 4096
  step_under : ∀ spins, spins < backoffLimit →
    backoffStep spins = (spins + 1, false)
  step_at : ∀ spins, backoffLimit ≤ spins →
    backoffStep spins = (spins, true)
  step_non_decreasing : ∀ spins, spins ≤ (backoffStep spins).1
  step_capped : ∀ spins, (backoffStep spins).1 ≤ max spins backoffLimit
  wait_zero : ∀ spins, waitStep 0 spins = (true, spins)
  wait_busy : ∀ pending spins, pending ≠ 0 →
    waitStep pending spins = (false, (backoffStep spins).1)

/-! ### `nested` -/

structure NestedState where
  inside : Option Nat
  locked : Bool
  deriving DecidableEq

def nestedIsInside (st : NestedState) (pool : Nat) : Bool :=
  match st.inside with
  | some p => p == pool
  | none => false

/-- `assert_not_nested` 的判定结果：`true` 表示会 panic。 -/
def nestedAssertNotNested (st : NestedState) (pool : Nat) : Bool :=
  nestedIsInside st pool

structure NestedGuard where
  current : NestedState
  saved : NestedState
  deriving DecidableEq

def nestedEnter (st : NestedState) (pool : Nat) (holdsLock : Bool) : NestedGuard :=
  { current := { inside := some pool, locked := holdsLock }, saved := st }

def nestedDrop (g : NestedGuard) : NestedState := g.saved

structure NestedRefines : Prop where
  same_pool_panics : ∀ p,
    nestedAssertNotNested { inside := some p, locked := false } p = true
  other_pool_allowed : ∀ p q, p ≠ q →
    nestedAssertNotNested { inside := some p, locked := false } q = false
  outside_allowed : ∀ pool,
    nestedAssertNotNested { inside := none, locked := false } pool = false
  enter_sets_pool : ∀ st pool holdsLock,
    (nestedEnter st pool holdsLock).current.inside = some pool
  enter_sets_lock : ∀ st pool holdsLock,
    (nestedEnter st pool holdsLock).current.locked = holdsLock
  enter_saves : ∀ st pool holdsLock, (nestedEnter st pool holdsLock).saved = st
  drop_restores : ∀ st pool holdsLock,
    nestedDrop (nestedEnter st pool holdsLock) = st

/-! ### `deadlock` / `deadlock/graph` -/

structure DNode where
  pool : Nat
  thread : Nat
  deriving DecidableEq

/-- `deadlock::node(pool, locked)`：locked 池把线程折叠到 `thread = 0`。 -/
def deadlockNode (pool : Nat) (locked : Bool) (threadKey : Nat) : DNode :=
  { pool := pool, thread := if locked then 0 else threadKey }

structure DEdge where
  count : Nat
  locked : Bool
  deriving DecidableEq

def emptyEdge : DEdge := { count := 0, locked := false }

structure DeadlockGraph where
  edge : DNode → DNode → DEdge

def DeadlockGraph.empty : DeadlockGraph := { edge := fun _ _ => emptyEdge }

def DeadlockGraph.add (g : DeadlockGraph) (src dst : DNode) (locked : Bool) :
    DeadlockGraph :=
  { edge := fun a b =>
      if a = src ∧ b = dst then
        let e := g.edge a b
        { count := e.count + 1, locked := e.locked || locked }
      else g.edge a b }

def DeadlockGraph.remove (g : DeadlockGraph) (src dst : DNode) : DeadlockGraph :=
  { edge := fun a b =>
      if a = src ∧ b = dst then
        let e := g.edge a b
        let c := e.count - 1
        if c = 0 then emptyEdge else { count := c, locked := e.locked }
      else g.edge a b }

/-- 等待图可达关系；`src == dst` 由 `self` 构造子按 locked 自环处理。 -/
inductive Path (g : DeadlockGraph) : DNode → DNode → Bool → Prop where
  | self (a : DNode) : Path g a a true
  | edge {a b : DNode} : 0 < (g.edge a b).count →
      Path g a b (g.edge a b).locked
  | trans {a b c : DNode} {l1 l2 : Bool} :
      Path g a b l1 → Path g b c l2 → Path g a c (l1 || l2)

/-- `assert_acyclic` 的 panic 条件：存在 parent 且 `child → parent` 路径含 locked 边。 -/
def assertAcyclicPanics (g : DeadlockGraph) (parent : Option DNode) (child : DNode) :
    Prop :=
  match parent with
  | none => False
  | some p => Path g child p true

structure DeadlockGraphRefines : Prop where
  add_same_count : ∀ g src dst l,
    ((DeadlockGraph.add g src dst l).edge src dst).count = (g.edge src dst).count + 1
  add_same_locked : ∀ g src dst l,
    ((DeadlockGraph.add g src dst l).edge src dst).locked =
      ((g.edge src dst).locked || l)
  add_other : ∀ g src dst l a b, ¬(a = src ∧ b = dst) →
    (DeadlockGraph.add g src dst l).edge a b = g.edge a b
  remove_after_add_count : ∀ g src dst l, 0 < (g.edge src dst).count →
    ((DeadlockGraph.remove (DeadlockGraph.add g src dst l) src dst).edge src dst).count =
      (g.edge src dst).count
  remove_after_add_locked : ∀ g src dst l, 0 < (g.edge src dst).count →
    ((DeadlockGraph.remove (DeadlockGraph.add g src dst l) src dst).edge src dst).locked =
      ((g.edge src dst).locked || l)
  remove_drops_zero : ∀ g src dst l, (g.edge src dst).count = 0 →
    (DeadlockGraph.remove (DeadlockGraph.add g src dst l) src dst).edge src dst = emptyEdge
  remove_other : ∀ g src dst a b, ¬(a = src ∧ b = dst) →
    (DeadlockGraph.remove g src dst).edge a b = g.edge a b
  path_self : ∀ g a, Path g a a true
  path_added : ∀ g src dst l,
    Path (DeadlockGraph.add g src dst l) src dst ((g.edge src dst).locked || l)
  path_empty_distinct : ∀ a b l, a ≠ b → ¬ Path DeadlockGraph.empty a b l

structure DeadlockRefines : Prop where
  node_locked : ∀ pool key, (deadlockNode pool true key).thread = 0
  node_unlocked : ∀ pool key, (deadlockNode pool false key).thread = key
  node_pool : ∀ pool locked key, (deadlockNode pool locked key).pool = pool
  locked_collapses_thread : ∀ pool k1 k2,
    deadlockNode pool true k1 = deadlockNode pool true k2
  unlocked_distinguishes : ∀ pool k1 k2, k1 ≠ k2 →
    deadlockNode pool false k1 ≠ deadlockNode pool false k2
  panic_no_parent : ∀ g child, ¬ assertAcyclicPanics g none child
  panic_on_cycle : ∀ g p child, Path g child p true →
    assertAcyclicPanics g (some p) child
  no_panic_without_cycle : ∀ g p child, ¬ Path g child p true →
    ¬ assertAcyclicPanics g (some p) child

/-! ### `workers` -/

def workersCount (n : Nat) : Nat := n - 1

/-- 从 `k` 开始检查 `fuel` 个 spawn 结果，返回第一个失败的 `k`。 -/
def firstFailureFrom (ok : Nat → Bool) : Nat → Nat → Option Nat
  | 0, _ => none
  | fuel + 1, k =>
      if ok k then firstFailureFrom ok fuel (k + 1) else some k

def firstFailure (n : Nat) (ok : Nat → Bool) : Option Nat :=
  firstFailureFrom ok n 1

/-- `(启动成功的 handle 数, 是否 panic, 是否调用 stop)`。 -/
def startResult (n : Nat) (ok : Nat → Bool) : Nat × Bool × Bool :=
  match firstFailure n ok with
  | none => (n - 1, false, false)
  | some k => (k - 1, true, true)

structure WorkerControl where
  stopped : Bool
  epoch : Nat
  liveHandles : Nat
  deriving DecidableEq

/-- `stop`：置 stopped、epoch+1、join 传入的全部 handle。 -/
def stopControl (c : WorkerControl) (_handles : Nat) : WorkerControl :=
  { stopped := true, epoch := c.epoch + 1, liveHandles := 0 }

structure WorkersRefines : Prop where
  count_eq : ∀ n, workersCount n = n - 1
  success_no_failure : ∀ n ok, firstFailure n ok = none →
    startResult n ok = (n - 1, false, false)
  failure_recycles : ∀ n ok k, firstFailure n ok = some k →
    startResult n ok = (k - 1, true, true)
  failure_at_first : ∀ n ok, 2 ≤ n → ok 1 = false →
    firstFailure n ok = some 1
  stop_sets_stopped : ∀ c handles, (stopControl c handles).stopped = true
  stop_bumps_epoch : ∀ c handles, (stopControl c handles).epoch = c.epoch + 1
  stop_joins_all : ∀ c handles, (stopControl c handles).liveHandles = 0

/-! ### `shared::worker_loop` -/

structure WorkerState where
  stopped : Bool
  epoch : Nat
  seen : Nat
  spins : Nat
  jobPresent : Bool
  panicked : Bool
  pending : Nat
  deriving DecidableEq

inductive WorkerAction where
  | exit
  | backoff (spins : Nat)
  | noteEpoch (seen : Nat)
  | dispatch (seen : Nat) (panicked : Bool) (pending : Nat)
  deriving DecidableEq

/-- `worker_loop` 一轮迭代的状态转移；`jobOk` 是本次 job 是否正常返回。 -/
def workerStep (st : WorkerState) (jobOk : Bool) : WorkerAction × WorkerState :=
  if st.stopped then
    (WorkerAction.exit, st)
  else if st.epoch = st.seen then
    let s := (backoffStep st.spins).1
    (WorkerAction.backoff s, { st with spins := s })
  else if st.jobPresent then
    let pan := !jobOk
    let pending := st.pending - 1
    let panicked := st.panicked || pan
    (WorkerAction.dispatch st.epoch panicked pending,
     { st with seen := st.epoch, spins := 0, panicked := panicked,
                pending := pending })
  else
    (WorkerAction.noteEpoch st.epoch, { st with seen := st.epoch, spins := 0 })

structure SharedRefines : Prop where
  stopped_exits : ∀ st jobOk, st.stopped = true →
    workerStep st jobOk = (WorkerAction.exit, st)
  same_epoch_backoff : ∀ st jobOk, st.stopped = false → st.epoch = st.seen →
    (workerStep st jobOk).1 = WorkerAction.backoff (backoffStep st.spins).1 ∧
    (workerStep st jobOk).2 = { st with spins := (backoffStep st.spins).1 }
  epoch_change_resets : ∀ st jobOk, st.stopped = false → st.epoch ≠ st.seen →
    (workerStep st jobOk).2.seen = st.epoch ∧ (workerStep st jobOk).2.spins = 0
  job_decrements_pending : ∀ st jobOk, st.stopped = false → st.epoch ≠ st.seen →
    st.jobPresent = true → (workerStep st jobOk).2.pending = st.pending - 1
  job_panic_flag : ∀ st jobOk, st.stopped = false → st.epoch ≠ st.seen →
    st.jobPresent = true →
    (workerStep st jobOk).2.panicked = (st.panicked || !jobOk)
  no_job_preserves_pending : ∀ st jobOk, st.stopped = false → st.epoch ≠ st.seen →
    st.jobPresent = false → (workerStep st jobOk).2.pending = st.pending
  no_job_preserves_panicked : ∀ st jobOk, st.stopped = false → st.epoch ≠ st.seen →
    st.jobPresent = false → (workerStep st jobOk).2.panicked = st.panicked

/-! ### `rows` -/

inductive RowMode where
  | serial
  | parallel
  deriving DecidableEq

def rowMode (len n : Nat) : RowMode :=
  if n = 1 ∨ len < 32 then RowMode.serial else RowMode.parallel

def rowRange (len n k : Nat) : Nat × Nat := shardOf len n k

def ptrNew (p : Nat) : Nat := p

def ptrGet (p : Nat) : Nat := p

structure RowsRefines : Prop where
  serial_single : ∀ len, rowMode len 1 = RowMode.serial
  serial_short : ∀ len n, len < 32 → rowMode len n = RowMode.serial
  parallel_wide : ∀ len n, n ≠ 1 → 32 ≤ len → rowMode len n = RowMode.parallel
  shard_routing : ∀ len n k, rowRange len n k = shardOf len n k
  ptr_roundtrip : ∀ p, ptrGet (ptrNew p) = p

/-! ### `global` / `lock` / `thread_key` / `job` / `run_lock` -/

def globalDefaultThreads : Nat := 8

def setThreadsModel (n : Nat) : Nat := max n 1

def onceInit (current : Option Nat) (candidate : Nat) : Option Nat :=
  match current with
  | some t => some t
  | none => some candidate

def lockModel (_poisoned : Bool) (v : Nat) : Nat := v

def threadKeyModel (cached next : Nat) : Nat × Nat :=
  if cached = 0 then (next, next + 1) else (cached, next)

def jobCallModel (f : Nat → Nat) (k : Nat) : Nat := f k

def jobNewCallModel (f : Nat → Nat) (k : Nat) : Nat := jobCallModel f k

inductive RunLockOutcome where
  | acquiredFree
  | acquiredWaiting
  | cyclePanic
  deriving DecidableEq

def runLockAcquireModel (held cycle : Bool) : RunLockOutcome :=
  if held = false then RunLockOutcome.acquiredFree
  else if cycle = true then RunLockOutcome.cyclePanic
  else RunLockOutcome.acquiredWaiting

structure AuxRefines : Prop where
  default_threads : globalDefaultThreads = 8
  set_threads_norm : ∀ n, setThreadsModel n = max n 1
  set_threads_pos : ∀ n, 1 ≤ setThreadsModel n
  once_keeps : ∀ t candidate, onceInit (some t) candidate = some t
  once_sets : ∀ candidate, onceInit none candidate = some candidate
  lock_recovers : ∀ poisoned v, lockModel poisoned v = v
  key_first : ∀ next, 1 ≤ next → (threadKeyModel 0 next).1 = next
  key_alloc_next : ∀ next, (threadKeyModel 0 next).2 = next + 1
  key_reuses : ∀ cached next, cached ≠ 0 → threadKeyModel cached next = (cached, next)
  job_call : ∀ f k, jobNewCallModel f k = f k
  run_lock_free : ∀ cycle, runLockAcquireModel false cycle = RunLockOutcome.acquiredFree
  run_lock_cycle : runLockAcquireModel true true = RunLockOutcome.cyclePanic
  run_lock_wait : runLockAcquireModel true false = RunLockOutcome.acquiredWaiting

/-- `pool/**` 子模块 refinement 的顶层组合。 -/
structure PoolInternalsRefines : Prop where
  shard : ShardRefines
  backoff : BackoffRefines
  nested : NestedRefines
  deadlock_graph : DeadlockGraphRefines
  deadlock : DeadlockRefines
  workers : WorkersRefines
  shared : SharedRefines
  rows : RowsRefines
  aux : AuxRefines

end PoolInternalsSpec
end TritFormal