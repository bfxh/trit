import Init.Data.List.Perm
import Init.Data.List.Pairwise
import TritFormal.WgslSplitK
import TritFormal.WgslTernary
import Init.Omega
import Init.NotationExtra

/-!
# WGSL 并发内存模型：barrier 分相与 `atomicAdd` 交换律

本模块补上 `WgslSplitK` / `WgslTernary` 边界里明确排除的两项并发前提：

- **共享内存分相**：同一 phase 内所有 invocation 必须先写共享槽，经
  `workgroupBarrier()` 后才能进入下一 phase 读取；只要同一 phase 的写槽互不
  相同，任意写入顺序得到相同的共享内存快照（`sharedWrites_order_independent`），
  多 phase 依次屏障隔离后整体结果也相同（`runSharedPhases_perm`）。
- **`atomicAdd` 顺序**：`atomicAdd` 的整数加法满足交换律/结合律，所以不同
  workgroup / 线程的 atomic 贡献按任意顺序合并得到同一总和
  （`atomicAdd_order_independent`）；按 phase 分批的 atomic 同样与 phase 内顺序无关
  （`runAtomicPhases_perm`）。

反例（`non_atomic_lost_update_ne`）：把 `atomicAdd` 换成非原子的读-改-写，
两线程都读到旧值 0 再写回 1，最终丢失一次自增（1 ≠ 2）。因此原子性不能去掉。

结论（`barrier_atomic_safe`）：在每个 phase 共享槽单射 + 每 phase 之间屏障 +
atomic 汇总的加固条件下，任意合法重排都不改变最终共享内存与累加值。
这也把 `barriersUniform` / `atomicAdd` 从“只按数学加法建模”推进到并发调度层；
仍未建模硬件弱内存序、GPU 执行器与 Rust 编译器。

-- @proof-triple positive: atomicAdd_order_independent
-- @proof-triple negative: non_atomic_lost_update_ne
-- @proof-triple hardened: barrier_atomic_safe
-/

namespace TritFormal.WGSL.Concurrency

/-! ## 1. `atomicAdd`：整数贡献顺序无关 -/

/-- 一个原子累加序列中所有贡献之和。 -/
def sumList : List Int → Int
  | [] => 0
  | x :: xs => x + sumList xs

theorem sumList_perm {l₁ l₂ : List Int} (hp : l₁.Perm l₂) :
    sumList l₁ = sumList l₂ := by
  induction hp with
  | nil => rfl
  | cons x _ ih => simp [sumList, ih]
  | swap a b l => simp [sumList]; omega
  | trans _ _ ih1 ih2 => exact Eq.trans ih1 ih2

/-- 从 `init` 开始执行一串 `atomicAdd`，每个贡献按顺序累加。 -/
def runAtomics (init : Int) (deltas : List Int) : Int :=
  init + sumList deltas

/-- 正向：`atomicAdd` 的贡献顺序任意重排，总和不变。 -/
theorem atomicAdd_order_independent (init : Int) {deltas perm : List Int}
    (hp : deltas.Perm perm) :
    runAtomics init deltas = runAtomics init perm := by
  unfold runAtomics
  rw [sumList_perm hp]

/-- 两个 atomic 自增等于 2（与下一个非原子反例对照）。 -/
theorem atomic_two_increments : runAtomics 0 [1, 1] = 2 := by decide


/-- 把 `[0, n)` 上的函数值列成表（升序）。 -/
def rangeList : Nat → (Nat → Int) → List Int
  | 0, _ => []
  | n + 1, f => rangeList n f ++ [f n]

theorem sumList_append (xs ys : List Int) :
    sumList (xs ++ ys) = sumList xs + sumList ys := by
  induction xs with
  | nil => simp [sumList]
  | cons x rest ih => simp [sumList, ih]; omega

theorem sumRange_eq_sumList (n : Nat) (f : Nat → Int) :
    sumRange n f = sumList (rangeList n f) := by
  induction n with
  | zero => rfl
  | succ k ih =>
      simp only [sumRange, rangeList]
      rw [sumList_append, ih]
      simp [sumList]

/-- `main_splitk` 四个 slice 的 atomic 贡献表（顺序即 canonical slice 顺序）。 -/
def splitkContributions (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (row col : Nat) : List Int :=
  rangeList splitkSlices
    (fun z => sliceThreadSum aPos aNeg bPos bNeg p row col z)

/-- `splitkTotal` 正是四个 slice 贡献表的 `sumList`（供 atomic 重排使用）。 -/
theorem splitkTotal_eq_sumList_splitkContributions
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params) (row col : Nat) :
    splitkTotal aPos aNeg bPos bNeg p row col =
      sumList (splitkContributions aPos aNeg bPos bNeg p row col) := by
  unfold splitkTotal splitkContributions
  exact sumRange_eq_sumList splitkSlices _

/-- 具体到 `main_splitk`：四个 slice 的 atomic 贡献任意重排，汇总值不变。 -/
theorem splitk_atomic_order_independent
    (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params) (row col : Nat)
    {perm : List Int}
    (hp : (splitkContributions aPos aNeg bPos bNeg p row col).Perm perm) :
    runAtomics 0 (splitkContributions aPos aNeg bPos bNeg p row col) =
      runAtomics 0 perm :=
  atomicAdd_order_independent 0 hp

/-! ## 2. 反例：去掉原子性，读-改-写会丢更新 -/

structure Counter where
  value : Int

def readCounter (c : Counter) : Int := c.value

def writeCounter (_c : Counter) (v : Int) : Counter := { value := v }

/-- 两线程都先读到 0，再各自写回 `旧值 + 1`；后写覆盖先写，最终只有 1。 -/
def lostUpdateSchedule : Counter :=
  let c0 : Counter := { value := 0 }
  let t1Read := readCounter c0
  let t2Read := readCounter c0
  let c1 := writeCounter c0 (t1Read + 1)
  writeCounter c1 (t2Read + 1)

/-- 反例：非原子自增丢失一次更新，最终 1 ≠ 2。 -/
theorem non_atomic_lost_update_ne : lostUpdateSchedule.value ≠ 2 := by decide

/-! ## 3. 共享内存：同 phase 槽位单射时写入顺序无关 -/

/-- 把共享内存 `mem` 的第 `i` 槽改成 `v`（对应 WGSL 共享数组元素写入）。 -/
def setSlot {n : Nat} (mem : Fin n → Int) (i : Fin n) (v : Int) : Fin n → Int :=
  fun j => if j = i then v else mem j

theorem setSlot_comm {n : Nat} (mem : Fin n → Int) {i j : Fin n} (h : i ≠ j)
    (vi vj : Int) :
    setSlot (setSlot mem i vi) j vj = setSlot (setSlot mem j vj) i vi := by
  funext k
  by_cases hki : k = i
  · subst hki
    have hkj : k ≠ j := fun hk => h hk
    simp [setSlot, hkj]
  · by_cases hkj : k = j
    · subst hkj
      simp [setSlot, hki]
    · simp [setSlot, hki, hkj]

/-- 依序执行一串共享内存写入。 -/
def applyWrites {n : Nat} (mem : Fin n → Int) : List (Fin n × Int) → Fin n → Int
  | [] => mem
  | w :: ws => applyWrites (setSlot mem w.1 w.2) ws

/-- 一串写入的槽位两两不同（`SlotsDistinct`）。 -/
def SlotsDistinct {n : Nat} (ws : List (Fin n × Int)) : Prop :=
  (ws.map Prod.fst).Nodup

theorem slotsDistinct_tail {n : Nat} {w : Fin n × Int} {ws : List (Fin n × Int)}
    (h : SlotsDistinct (w :: ws)) : SlotsDistinct ws := by
  simp only [SlotsDistinct, List.map_cons] at h ⊢
  exact (List.nodup_cons.mp h).2

theorem slotsDistinct_cons_ne {n : Nat} {a b : Fin n × Int} {ws : List (Fin n × Int)}
    (h : SlotsDistinct (a :: b :: ws)) : a.1 ≠ b.1 := by
  simp only [SlotsDistinct, List.map_cons] at h
  have hnot := (List.nodup_cons.mp h).1
  intro heq
  apply hnot
  simp [heq]

theorem applyWrites_perm {n : Nat} (mem : Fin n → Int) {l₁ l₂ : List (Fin n × Int)}
    (hd : SlotsDistinct l₁) (hp : l₁.Perm l₂) :
    applyWrites mem l₁ = applyWrites mem l₂ := by
  induction hp generalizing mem with
  | nil => rfl
  | cons w _ ih =>
      exact ih (setSlot mem w.1 w.2) (slotsDistinct_tail hd)
  | swap a b l =>
      have hne : b.1 ≠ a.1 := by
        exact (slotsDistinct_cons_ne (a := b) (b := a) (ws := l) hd)
      simp only [applyWrites]
      rw [setSlot_comm mem hne b.2 a.2]
  | trans hp12 _ ih1 ih2 =>
      exact Eq.trans (ih1 mem hd) (ih2 mem (hd.perm (List.Perm.map Prod.fst hp12)))

/-- 共享内存同 phase 写入：槽位两两不同时，任意重排得到同一内存快照。 -/
theorem sharedWrites_order_independent {n : Nat} (mem : Fin n → Int)
    {w₁ w₂ : List (Fin n × Int)} (hd : SlotsDistinct w₁) (hp : w₁.Perm w₂) :
    applyWrites mem w₁ = applyWrites mem w₂ :=
  applyWrites_perm mem hd hp

/-- 屏障前读 vs 屏障后读：先读后写看到旧值 0，先写后读看到 42。 -/
def readBeforeWrite {n : Nat} (mem : Fin n → Int) (w : Fin n × Int) : Int :=
  mem w.1

def readAfterWrite {n : Nat} (mem : Fin n → Int) (w : Fin n × Int) : Int :=
  applyWrites mem [w] w.1

/-- 缺少 barrier 时的反例：读早于写会看到旧值，不等于写后的 42。 -/
theorem missing_barrier_reads_stale :
    readBeforeWrite (fun _ : Fin 1 => (0 : Int)) ((0 : Fin 1), 42) ≠
      readAfterWrite (fun _ : Fin 1 => (0 : Int)) ((0 : Fin 1), 42) := by decide

/-! ## 4. 多 phase 屏障：共享内存与 atomic 分批重排 -/

/-- 两个 phase 列表逐项对应且同一位置的元素按 `R` 重排。 -/
inductive PhasePerm {α : Type} (R : α → α → Prop) : List α → List α → Prop
  | nil : PhasePerm R [] []
  | cons {a b as bs} : R a b → PhasePerm R as bs →
      PhasePerm R (a :: as) (b :: bs)

/-- 按 phase 顺序执行共享内存写入，每个 phase 之间视作经过一次屏障。 -/
def runSharedPhases {n : Nat} (mem : Fin n → Int) :
    List (List (Fin n × Int)) → Fin n → Int
  | [] => mem
  | phase :: rest => runSharedPhases (applyWrites mem phase) rest

theorem runSharedPhases_perm {n : Nat} (mem : Fin n → Int)
    {phases₁ phases₂ : List (List (Fin n × Int))}
    (hd : ∀ p ∈ phases₁, SlotsDistinct p)
    (hp : PhasePerm (fun a b => a.Perm b) phases₁ phases₂) :
    runSharedPhases mem phases₁ = runSharedPhases mem phases₂ := by
  induction hp generalizing mem with
  | nil => rfl
  | cons hhead htail ih =>
      rename_i p q ps qs
      simp only [runSharedPhases]
      have hmem : applyWrites mem p = applyWrites mem q :=
        applyWrites_perm mem (hd p (by simp)) hhead
      rw [hmem]
      exact ih (applyWrites mem q) (fun r hr => hd r (by simp [hr]))

/-- 按 phase 执行 atomic 累加；phase 顺序固定，phase 内顺序任意。 -/
def runAtomicPhases (acc : Int) : List (List Int) → Int
  | [] => acc
  | phase :: rest => runAtomicPhases (acc + sumList phase) rest

theorem runAtomicPhases_perm (acc : Int) {phases₁ phases₂ : List (List Int)}
    (hp : PhasePerm (fun a b => a.Perm b) phases₁ phases₂) :
    runAtomicPhases acc phases₁ = runAtomicPhases acc phases₂ := by
  induction hp generalizing acc with
  | nil => rfl
  | cons hhead htail ih =>
      rename_i p q ps qs
      simp only [runAtomicPhases]
      rw [sumList_perm hhead]
      exact ih (acc + sumList q)

/-- 加固后的总定理：每个 phase 共享槽单射、phase 间有屏障、phase 内 atomic
    顺序任意时，共享内存快照与 atomic 总和都不随调度重排改变。 -/
theorem barrier_atomic_safe {n : Nat} (mem : Fin n → Int) (acc : Int)
    {wss₁ wss₂ : List (List (Fin n × Int))}
    {dss₁ dss₂ : List (List Int)}
    (hwd : ∀ p ∈ wss₁, SlotsDistinct p)
    (hwp : PhasePerm (fun a b => a.Perm b) wss₁ wss₂)
    (hap : PhasePerm (fun a b => a.Perm b) dss₁ dss₂) :
    (runSharedPhases mem wss₁, runAtomicPhases acc dss₁) =
      (runSharedPhases mem wss₂, runAtomicPhases acc dss₂) := by
  rw [runSharedPhases_perm mem hwd hwp, runAtomicPhases_perm acc hap]

end TritFormal.WGSL.Concurrency
