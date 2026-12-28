/-
trit-formal / PoolInternalsRefines.lean

**`trit-ops::pool/**` 子模块的隔离 refinement 证明**

证明口径：
- `shard_refines`：`usize::div_ceil` 分片在 `len ≤ usizeMax` 下的有界性、相邻段首尾
  相接、首段从 0 起、末段恰好到 `len`；`satMul` 在乘积越过 `usizeMax` 时截到
  `usizeMax`，对应 Rust 的 `saturating_mul` / `saturating_add` 不回绕；
- `backoff_refines`：4096 次纯自旋内 `spins` 递增且不 yield，达到上限后保持并 yield；
  `wait_pending` 在 `pending == 0` 时不调用 `step`；
- `nested_refines`：`assert_not_nested` 只对同一 pool 标记触发，`enter` 写入当前 pool /
  lock 标记并保存旧值，`Guard` 落地恢复旧值；
- `deadlock_graph_refines` / `deadlock_refines`：计数加一、locked 粘滞 OR、计数归零
  删除边、删边不影响其他边；`Node` 的 locked 折叠到线程 0、unlocked 保留线程 key；
  `assert_acyclic` 只在存在 parent 且 `child → parent` 路径含 locked 边时 panic；
- `workers_refines`：`n - 1` 个 worker；首次 spawn 失败时回收已起 handle（`k - 1`）
  并 panic；`stop` 置 stopped、bump epoch、join 全部 handle；
- `shared_refines`：`worker_loop` 的 stopped 退出、同 epoch 退避、epoch 变化重置
  `seen/spins`、持有 job 才递减 `pending`（无 job 不递减，避免 usize 回绕）、panic 置位；
- `rows_refines`：`n == 1 || len < 32` 串行，否则按 `shard::of` 分片；`Ptr` 往返；
- `aux_refines`：默认 8 线程、`set_threads` 规范化为 `max n 1`、`OnceLock` 只初始化
  一次、锁中毒恢复内部值、线程 key 首次分配 / 复用、job 转发、`run_lock` 空闲直取
  且只在被占时查环。
- 边界：线程真实调度、原子内存序、loom 交错、spawn 失败的系统原因、裸指针解引用
  由 loom 测试和调用方 `unsafe` 契约承接。
-/

import TritFormal.Spec.PoolInternalsSpec

namespace TritFormal
namespace PoolInternalsRefines

open PoolInternalsSpec

/-! ### `shard` -/

theorem min_mono_left (a b c : Nat) (h : a ≤ b) : min a c ≤ min b c := by
  by_cases hb : b ≤ c
  · rw [Nat.min_eq_left hb]
    exact Nat.le_trans (Nat.min_le_left _ _) h
  · rw [Nat.min_eq_right (Nat.le_of_lt (Nat.lt_of_not_ge hb))]
    exact Nat.min_le_right _ _

theorem satMul_mono_left (a b c : Nat) (h : a ≤ b) : satMul a c ≤ satMul b c := by
  unfold satMul
  exact min_mono_left _ _ _ (Nat.mul_le_mul_right c h)

theorem satAdd_satMul (k c : Nat) : satAdd (satMul k c) c = satMul (k + 1) c := by
  unfold satAdd satMul
  rw [Nat.add_mul, Nat.one_mul]
  by_cases h : k * c ≤ usizeMax
  · rw [Nat.min_eq_left h]
  · rw [Nat.min_eq_right (Nat.le_of_lt (Nat.lt_of_not_ge h))]
    rw [Nat.min_eq_right (Nat.le_add_right usizeMax c)]
    have h2 : usizeMax ≤ k * c + c := by omega
    rw [Nat.min_eq_right h2]

theorem chunk_lower (len n : Nat) (hn : 0 < n) : len ≤ n * shardChunk len n := by
  unfold shardChunk divCeil
  rw [Nat.mul_comm]
  exact (Nat.le_mul_iff_le_left hn).2 (Nat.le_refl _)

theorem sat_mul_lower (len n c : Nat) (hlen : len ≤ usizeMax)
    (h : len ≤ n * c) : len ≤ satMul n c := by
  unfold satMul
  by_cases hU : n * c ≤ usizeMax
  · rw [Nat.min_eq_left hU]
    exact h
  · rw [Nat.min_eq_right (Nat.le_of_lt (Nat.lt_of_not_ge hU))]
    exact hlen

theorem satAdd_self_le (len c : Nat) (hlen : len ≤ usizeMax) : len ≤ satAdd len c := by
  unfold satAdd
  exact Nat.le_min.mpr ⟨Nat.le_add_right _ _, hlen⟩

theorem shardEnd_eq (len n k : Nat) (hlen : len ≤ usizeMax) :
    shardEnd len n k = min (satMul (k + 1) (shardChunk len n)) len := by
  unfold shardEnd shardStart
  by_cases h : satMul k (shardChunk len n) ≤ len
  · rw [Nat.min_eq_left h, satAdd_satMul]
  · have hmin : min (satMul k (shardChunk len n)) len = len :=
      Nat.min_eq_right (Nat.le_of_lt (Nat.lt_of_not_ge h))
    rw [hmin]
    rw [Nat.min_eq_right (satAdd_self_le len (shardChunk len n) hlen)]
    have hstep : satMul k (shardChunk len n) ≤ satMul (k + 1) (shardChunk len n) :=
      satMul_mono_left k (k + 1) _ (Nat.le_succ k)
    have hlt : len < satMul (k + 1) (shardChunk len n) :=
      Nat.lt_of_lt_of_le (Nat.lt_of_not_ge h) hstep
    rw [Nat.min_eq_right (Nat.le_of_lt hlt)]

theorem shard_order (len n k1 k2 : Nat) (hlen : len ≤ usizeMax) (h : k1 < k2) :
    shardEnd len n k1 ≤ shardStart len n k2 := by
  rw [shardEnd_eq len n k1 hlen]
  unfold shardStart
  apply min_mono_left
  exact satMul_mono_left (k1 + 1) k2 _ h

theorem shard_start_le_end (len n k : Nat) (hlen : len ≤ usizeMax) :
    shardStart len n k ≤ shardEnd len n k := by
  unfold shardStart shardEnd
  have hsle : shardStart len n k ≤ len := Nat.min_le_right _ _
  have hsat : shardStart len n k ≤ satAdd (shardStart len n k) (shardChunk len n) := by
    unfold satAdd
    exact Nat.le_min.mpr ⟨Nat.le_add_right _ _, Nat.le_trans hsle hlen⟩
  exact Nat.le_min.mpr ⟨hsat, hsle⟩

theorem shard_end_le_len (len n k : Nat) : shardEnd len n k ≤ len :=
  Nat.min_le_right _ _

theorem shard_start_zero (len n : Nat) : shardStart len n 0 = 0 := by
  simp [shardStart, satMul]

theorem shard_last (len n : Nat) (hlen : len ≤ usizeMax) (hn : 0 < n) :
    shardEnd len n (n - 1) = len := by
  rw [shardEnd_eq len n (n - 1) hlen]
  have hidx : n - 1 + 1 = n := Nat.sub_add_cancel hn
  rw [hidx]
  have hcover : len ≤ satMul n (shardChunk len n) :=
    sat_mul_lower len n _ hlen (chunk_lower len n hn)
  exact Nat.min_eq_right hcover

theorem shard_sat_mul_caps (a b : Nat) (h : usizeMax < a * b) :
    satMul a b = usizeMax := by
  unfold satMul
  exact Nat.min_eq_right (Nat.le_of_lt h)

theorem shard_refines : ShardRefines := by
  refine ⟨fun _ _ => rfl, fun _ _ _ => rfl, fun _ _ _ => rfl, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro len n k hlen
    exact ⟨shard_start_le_end len n k hlen, shard_end_le_len len n k⟩
  · intro len n k1 k2 hlen h
    exact shard_order len n k1 k2 hlen h
  · intro len n
    exact shard_start_zero len n
  · intro len n hlen hn
    exact shard_last len n hlen hn
  · intro len n hn
    exact chunk_lower len n hn
  · intro a b h
    exact shard_sat_mul_caps a b h

/-! ### `backoff` -/

theorem backoff_refines : BackoffRefines := by
  refine ⟨rfl, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro spins h
    unfold backoffStep
    rw [ite_eq_left h]
  · intro spins h
    unfold backoffStep
    rw [ite_eq_right (Nat.not_lt.mpr h)]
  · intro spins
    unfold backoffStep
    split <;> omega
  · intro spins
    unfold backoffStep
    split <;> omega
  · intro spins
    simp [waitStep]
  · intro pending spins h
    unfold waitStep
    rw [ite_eq_right h]

/-! ### `nested` -/

theorem nested_refines : NestedRefines := by
  refine ⟨?_, ?_, ?_, fun _ _ _ => rfl, fun _ _ _ => rfl, fun _ _ _ => rfl, fun _ _ _ => rfl⟩
  · intro p
    simp [nestedAssertNotNested, nestedIsInside]
  · intro p q hne
    simp [nestedAssertNotNested, nestedIsInside, hne]
  · intro pool
    simp [nestedAssertNotNested, nestedIsInside]

/-! ### `deadlock` / `deadlock/graph` -/

theorem graph_add_same (g : DeadlockGraph) (src dst : DNode) (l : Bool) :
    (DeadlockGraph.add g src dst l).edge src dst =
      { count := (g.edge src dst).count + 1,
        locked := ((g.edge src dst).locked || l) } := by
  simp [DeadlockGraph.add]

theorem graph_add_other (g : DeadlockGraph) (src dst a b : DNode) (l : Bool)
    (h : ¬(a = src ∧ b = dst)) :
    (DeadlockGraph.add g src dst l).edge a b = g.edge a b := by
  simp [DeadlockGraph.add, h]

theorem graph_remove_other (g : DeadlockGraph) (src dst a b : DNode)
    (h : ¬(a = src ∧ b = dst)) :
    (DeadlockGraph.remove g src dst).edge a b = g.edge a b := by
  simp [DeadlockGraph.remove, h]

theorem graph_remove_after_add (g : DeadlockGraph) (src dst : DNode) (l : Bool)
    (hpos : 0 < (g.edge src dst).count) :
    (DeadlockGraph.remove (DeadlockGraph.add g src dst l) src dst).edge src dst =
      { count := (g.edge src dst).count,
        locked := ((g.edge src dst).locked || l) } := by
  simp [DeadlockGraph.remove, DeadlockGraph.add, Nat.ne_of_gt hpos]

theorem graph_remove_drops_zero (g : DeadlockGraph) (src dst : DNode) (l : Bool)
    (hzero : (g.edge src dst).count = 0) :
    (DeadlockGraph.remove (DeadlockGraph.add g src dst l) src dst).edge src dst =
      emptyEdge := by
  simp [DeadlockGraph.remove, DeadlockGraph.add, hzero]

theorem path_empty_eq (a b : DNode) (l : Bool) (hp : Path DeadlockGraph.empty a b l) :
    a = b := by
  induction hp with
  | self a => rfl
  | edge h =>
      simp [DeadlockGraph.empty, emptyEdge] at h
  | trans _ _ iha ihb => exact iha.trans ihb

theorem deadlock_graph_refines : DeadlockGraphRefines := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro g src dst l
    rw [graph_add_same]
  · intro g src dst l
    rw [graph_add_same]
  · intro g src dst l a b h
    exact graph_add_other g src dst a b l h
  · intro g src dst l hpos
    rw [graph_remove_after_add g src dst l hpos]
  · intro g src dst l hpos
    rw [graph_remove_after_add g src dst l hpos]
  · intro g src dst l hzero
    exact graph_remove_drops_zero g src dst l hzero
  · intro g src dst a b h
    exact graph_remove_other g src dst a b h
  · intro g a
    exact Path.self a
  · intro g src dst l
    have hflag : ((DeadlockGraph.add g src dst l).edge src dst).locked =
        ((g.edge src dst).locked || l) := by
      rw [graph_add_same]
    have hcount : 0 < ((DeadlockGraph.add g src dst l).edge src dst).count := by
      rw [graph_add_same]
      exact Nat.succ_pos _
    rw [← hflag]
    exact Path.edge hcount
  · intro a b l hne hp
    exact hne (path_empty_eq a b l hp)

theorem deadlock_refines : DeadlockRefines := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro pool key
    simp [deadlockNode]
  · intro pool key
    simp [deadlockNode]
  · intro pool locked key
    rfl
  · intro pool k1 k2
    simp [deadlockNode]
  · intro pool k1 k2 hne heq
    have hthread := congrArg DNode.thread heq
    simp [deadlockNode] at hthread
    exact hne hthread
  · intro g child
    simp [assertAcyclicPanics]
  · intro g p child h
    simpa [assertAcyclicPanics] using h
  · intro g p child h
    simp [assertAcyclicPanics, h]

/-! ### `workers` -/

theorem first_failure_at_first (n : Nat) (ok : Nat → Bool) (hn : 2 ≤ n)
    (h : ok 1 = false) : firstFailure n ok = some 1 := by
  cases n with
  | zero => omega
  | succ m => simp [firstFailure, firstFailureFrom, h]

theorem workers_refines : WorkersRefines := by
  refine ⟨fun _ => rfl, ?_, ?_, ?_, fun _ _ => rfl, fun _ _ => rfl, fun _ _ => rfl⟩
  · intro n ok h
    unfold startResult
    rw [h]
  · intro n ok k h
    unfold startResult
    rw [h]
  · intro n ok hn h
    exact first_failure_at_first n ok hn h

/-! ### `shared` -/

theorem shared_refines : SharedRefines := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro st jobOk h
    simp [workerStep, h]
  · intro st jobOk hstop heq
    simp [workerStep, hstop, heq]
  · intro st jobOk hstop hne
    by_cases hjob : st.jobPresent <;> simp [workerStep, hstop, hne, hjob]
  · intro st jobOk hstop hne hjob
    simp [workerStep, hstop, hne, hjob]
  · intro st jobOk hstop hne hjob
    simp [workerStep, hstop, hne, hjob]
  · intro st jobOk hstop hne hjob
    simp [workerStep, hstop, hne, hjob]
  · intro st jobOk hstop hne hjob
    simp [workerStep, hstop, hne, hjob]

/-! ### `rows` -/

theorem rows_refines : RowsRefines := by
  refine ⟨?_, ?_, ?_, fun _ _ _ => rfl, fun _ => rfl⟩
  · intro len
    simp [rowMode]
  · intro len n hlen
    rw [rowMode, ite_eq_left (Or.inr hlen)]
  · intro len n hn hlen
    have hcond : ¬ (n = 1 ∨ len < 32) := by
      intro h
      rcases h with h1 | h2
      · exact hn h1
      · omega
    rw [rowMode, ite_eq_right hcond]

/-! ### `global` / `lock` / `thread_key` / `job` / `run_lock` -/

theorem aux_refines : AuxRefines := by
  refine ⟨rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, rfl, rfl⟩
  · intro n
    rfl
  · intro n
    unfold setThreadsModel
    omega
  · intro t candidate
    rfl
  · intro candidate
    rfl
  · intro poisoned v
    rfl
  · intro next h
    simp [threadKeyModel]
  · intro next
    simp [threadKeyModel]
  · intro cached next h
    simp [threadKeyModel, h]
  · intro f k
    rfl
  · intro cycle
    simp [runLockAcquireModel]

/-! ### 顶层组合与证明三件套锚点 -/

/-- `pool/**` 全部子模块的 refinement 组合定理。 -/
theorem pool_internals_refines : PoolInternalsRefines :=
  ⟨shard_refines, backoff_refines, nested_refines, deadlock_graph_refines,
   deadlock_refines, workers_refines, shared_refines, rows_refines, aux_refines⟩

/-- 正例锚点：分片首尾相接、退避阈值、嵌套判定、worker 跑 job 递减 pending。 -/
theorem pool_internals_positive :
    shardOf 10 3 0 = (0, 4) ∧
    shardOf 10 3 1 = (4, 8) ∧
    shardOf 10 3 2 = (8, 10) ∧
    backoffStep 0 = (1, false) ∧
    backoffStep 4096 = (4096, true) ∧
    nestedAssertNotNested { inside := some 7, locked := false } 7 = true ∧
    nestedAssertNotNested { inside := some 7, locked := false } 8 = false ∧
    nestedDrop (nestedEnter { inside := none, locked := false } 5 true) =
      { inside := none, locked := false } ∧
    workerStep
        { stopped := false, epoch := 2, seen := 1, spins := 5,
          jobPresent := true, panicked := false, pending := 1 }
        false =
      (WorkerAction.dispatch 2 true 0,
       { stopped := false, epoch := 2, seen := 2, spins := 0,
         jobPresent := true, panicked := true, pending := 0 }) ∧
    rowMode 64 4 = RowMode.parallel ∧
    rowMode 31 4 = RowMode.serial ∧
    rowMode 64 1 = RowMode.serial ∧
    threadKeyModel 0 9 = (9, 10) ∧
    runLockAcquireModel false true = RunLockOutcome.acquiredFree := by
  decide

/-- 反例锚点：无 job 不递减 pending、满自旋不再增长、锁被占才查环。 -/
theorem pool_internals_negative :
    (backoffStep 4096).1 ≠ 4097 ∧
    workerStep
        { stopped := false, epoch := 2, seen := 1, spins := 5,
          jobPresent := false, panicked := false, pending := 0 }
        false =
      (WorkerAction.noteEpoch 2,
       { stopped := false, epoch := 2, seen := 2, spins := 0,
         jobPresent := false, panicked := false, pending := 0 }) ∧
    rowMode 64 4 ≠ RowMode.serial ∧
    runLockAcquireModel true true = RunLockOutcome.cyclePanic ∧
    runLockAcquireModel true false = RunLockOutcome.acquiredWaiting ∧
    workerStep
        { stopped := true, epoch := 2, seen := 1, spins := 5,
          jobPresent := true, panicked := false, pending := 3 }
        false =
      (WorkerAction.exit,
       { stopped := true, epoch := 2, seen := 1, spins := 5,
         jobPresent := true, panicked := false, pending := 3 }) := by
  decide

-- @proof-triple positive: pool_internals_positive
-- @proof-triple negative: pool_internals_negative
-- @proof-triple hardened: pool_internals_refines

end PoolInternalsRefines
end TritFormal