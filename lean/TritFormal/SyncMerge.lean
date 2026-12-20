/-
trit-formal / SyncMerge.lean

**同步合并的收敛性（模型层）**：对应 `crates/trit-immune/src/sync.rs` 的
`merge_with_bases` 第 1 步「按戳去重 → 按 HLC 全序出规范日志」。

模型
----
- `Stamp := Nat`：HLC 全序的抽象（只用到「全序」这一件事）；`Payload := Nat`：Delta 载荷的抽象。
- `Entry = Stamp × Payload`；`Stream = List Entry`：一个副本的日志。
- `put k v log`：按戳插入按戳升序的规范日志；**同戳已在 ⇒ 保留先来者**，对应
  Rust `uniq.entry(s.ts).or_insert_with(|| (ns, s.clone()))`（第一个提供者赢）。
- `collect rs = rs.flatten.foldl (put ·.1 ·.2) []`：按副本输入顺序、副本内日志顺序逐条 `put`，
  输出按戳升序（Rust 的 `BTreeMap<Hlc, _>` 迭代序）。
- `merge a b = b.foldl (put ·.1 ·.2) a`：两个规范日志的合并（先来者赢 ⇒ 第一个参数优先）。

已证
----
- `lookup_put_same` / `lookup_put_ne`：`put` 的读回语义（先来者赢；他键不扰）；
- `sorted_put` / `nodup_put`：`put` 维持「按戳升序 + 戳唯一」；
- `lookup_foldl_put`：折叠的读回语义 = 先看初值、再看流里的第一处；
- `lookup_collect`：**`collect` 的逐键读回 = 直接扫原始流的第一处**；
- `collect_eq_of_mem_iff` / `collect_perm`：**收敛性** —— 同一批日志项无论副本顺序如何
  （`List.Perm`），只要同戳载荷一致（`Agree`），`collect` 输出逐条相同；
- `mem_collect_iff`：不丢不重 —— `collect` 的输出恰好就是 `flatten` 的那批条目；
- `merge_comm` / `merge_idem` / `merge_assoc`：规范合并是交换（`Agree` 下）/ 幂等 / 结合；
- `index_key_preserves` / `writer_key_overwrites` / `writer_key_loses`：**命名空间分桶** ——
  桶键取副本标号时各桶互不相扰；取写者 id 时同写者 id 的副本互相覆盖（审计 F39-2 的模型版）。

边界：这是**模型层**——证的是去重/规范序这一步的结构律，不建模 DAG 重放、本地 id 改写、
隔离区；HLC 的偏序/物理时钟实现不在这里（那个由 `trit-immune` 的 Rust 测试兜）。
-/

import Init.Data.List.Perm
import Init.RCases
import Init.Omega
namespace TritFormal
namespace SyncMerge

/-- 一条带戳日志项：`(戳, 载荷)`，两栏都取 `Nat`（时间戳的全序、载荷都抽象成 `Nat`）。 -/
abbrev Entry := Nat × Nat
/-- 一个副本的日志。 -/
abbrev Stream := List Entry

/-- 按戳升序：头部小于尾部所有项。 -/
def SortedByKey : List Entry → Prop
  | [] => True
  | x :: rest => (∀ e ∈ rest, x.1 < e.1) ∧ SortedByKey rest

/-- 戳唯一。 -/
def KeysNodup : List Entry → Prop
  | [] => True
  | x :: rest => (∀ e ∈ rest, x.1 ≠ e.1) ∧ KeysNodup rest

theorem sorted_cons_iff {x : Entry} {rest : List Entry} :
    SortedByKey (x :: rest) ↔ (∀ e ∈ rest, x.1 < e.1) ∧ SortedByKey rest := Iff.rfl

theorem nodup_cons_iff {x : Entry} {rest : List Entry} :
    KeysNodup (x :: rest) ↔ (∀ e ∈ rest, x.1 ≠ e.1) ∧ KeysNodup rest := Iff.rfl

/-- 读回：键 `k` 的第一处载荷。 -/
def lookup (k : Nat) : List Entry → Option Nat
  | [] => none
  | e :: rest => if e.1 = k then some e.2 else lookup k rest

theorem lookup_cons_self (e : Entry) (rest : List Entry) :
    lookup e.1 (e :: rest) = some e.2 := by
  simp [lookup]

theorem lookup_cons_ne {k : Nat} {e : Entry} {rest : List Entry} (h : e.1 ≠ k) :
    lookup k (e :: rest) = lookup k rest := by
  simp [lookup, h]

theorem lookup_some_mem {k : Nat} {v : Nat} {l : List Entry}
    (h : lookup k l = some v) : (k, v) ∈ l := by
  induction l with
  | nil => cases h
  | cons e rest ih =>
      rcases e with ⟨a, b⟩
      by_cases he : a = k
      · subst he
        have hs : lookup a ((a, b) :: rest) = some b := by simp [lookup]
        rw [hs] at h
        injection h with hv
        subst hv
        exact List.mem_cons_self ..
      · have h' : lookup k rest = some v := by
          rw [lookup_cons_ne he] at h
          exact h
        exact List.mem_cons_of_mem _ (ih h')

theorem lookup_none_iff {k : Nat} {l : List Entry} :
    lookup k l = none ↔ ∀ e ∈ l, e.1 ≠ k := by
  induction l with
  | nil => simp [lookup]
  | cons e rest ih =>
      rcases e with ⟨a, b⟩
      by_cases he : a = k
      · subst he
        constructor
        · intro h
          have hs : lookup a ((a, b) :: rest) = some b := by simp [lookup]
          rw [hs] at h
          cases h
        · intro hall
          exact (hall (a, b) (List.mem_cons_self ..) rfl).elim
      · rw [lookup_cons_ne (e := (a, b)) he, ih]
        constructor
        · intro h e' he'
          rcases List.mem_cons.mp he' with rfl | hmem
          · exact he
          · exact h e' hmem
        · intro h e' he'
          exact h e' (List.mem_cons_of_mem _ he')

/-- 按键插入到「按戳升序」的规范日志；同戳已在 ⇒ 保留先来者。 -/
def put (k : Nat) (v : Nat) : List Entry → List Entry
  | [] => [(k, v)]
  | e :: rest =>
      if k < e.1 then (k, v) :: e :: rest
      else if k = e.1 then e :: rest
      else e :: put k v rest

/-- `put` 不引入别的东西：结果里的项要么原本就在，要么就是新来的 `(k, v)`。 -/
theorem mem_put_subset {k : Nat} {v : Nat} {l : List Entry} {z : Entry}
    (h : z ∈ put k v l) : z ∈ l ∨ z = (k, v) := by
  induction l with
  | nil =>
      simp [put] at h
      exact Or.inr h
  | cons e rest ih =>
      rw [put] at h
      split at h
      · rcases List.mem_cons.mp h with h' | h'
        · exact Or.inr h'
        · exact Or.inl h'
      · rename_i h1
        by_cases heq : k = e.1
        · simp only [heq, ite_true] at h
          exact Or.inl h
        · simp only [heq, ite_false] at h
          rcases List.mem_cons.mp h with h' | h'
          · exact Or.inl (List.mem_cons.mpr (Or.inl h'))
          · rcases ih h' with ih1 | ih2
            · exact Or.inl (List.mem_cons_of_mem _ ih1)
            · exact Or.inr ih2

/-- `put` 不丢原有项。 -/
theorem mem_put_of_mem {k : Nat} {v : Nat} {l : List Entry} {z : Entry}
    (h : z ∈ l) : z ∈ put k v l := by
  induction l with
  | nil => cases h
  | cons e rest ih =>
      rw [put]
      split
      · exact List.mem_cons.mpr (Or.inr h)
      · rename_i h1
        by_cases heq : k = e.1
        · simp only [heq, ite_true]
          exact h
        · simp only [heq, ite_false]
          rcases List.mem_cons.mp h with h' | h'
          · exact List.mem_cons.mpr (Or.inl h')
          · exact List.mem_cons.mpr (Or.inr (ih h'))

/-- 查询键 ≠ 插入键 ⇒ `put` 不扰它。 -/
theorem lookup_put_ne {k k' : Nat} {v : Nat} {l : List Entry} (h : k ≠ k') :
    lookup k (put k' v l) = lookup k l := by
  induction l with
  | nil => simp [put, lookup, Ne.symm h]
  | cons e rest ih =>
      rw [put]
      by_cases hlt : k' < e.1
      · simp only [hlt, ite_true]
        simp [lookup, Ne.symm h]
      · simp only [hlt, ite_false]
        by_cases heq : k' = e.1
        · simp only [heq, ite_true]
        · simp only [heq, ite_false]
          by_cases hk : e.1 = k
          · simp [lookup, hk]
          · simp [lookup, hk, ih]

/-- 查询键 = 插入键 ⇒ 先来者赢：已有则保留，没有则取新值。 -/
theorem lookup_put_same {k : Nat} {v : Nat} {l : List Entry} (hs : SortedByKey l) :
    lookup k (put k v l)
      = match lookup k l with
        | some v0 => some v0
        | none => some v := by
  induction l with
  | nil => simp [put, lookup]
  | cons e rest ih =>
      have hall := hs.1
      have hsrest := hs.2
      rw [put]
      by_cases hlt : k < e.1
      · simp only [hlt, ite_true]
        have hnone : lookup k (e :: rest) = none := by
          rw [lookup_none_iff]
          intro x hx hxk
          rcases List.mem_cons.mp hx with rfl | hxm
          · omega
          · have := hall x hxm; omega
        rw [hnone]
        simp [lookup]
      · simp only [hlt, ite_false]
        by_cases heq : k = e.1
        · simp only [heq, ite_true]
          simp [lookup]
        · simp only [heq, ite_false]
          have hne : e.1 ≠ k := fun h => heq h.symm
          rw [lookup_cons_ne hne]
          rw [lookup_cons_ne hne]
          exact ih hsrest

/-- 一般的一项插入的读回：初值有则初值赢；否则看新项是不是这个键。 -/
theorem lookup_put {k : Nat} {l : List Entry} (hs : SortedByKey l) (e : Entry) :
    lookup k (put e.1 e.2 l)
      = match lookup k l with
        | some v0 => some v0
        | none => if e.1 = k then some e.2 else none := by
  by_cases hk : e.1 = k
  · rw [show put e.1 e.2 l = put k e.2 l from by rw [hk]]
    rw [lookup_put_same hs]
    cases h : lookup k l with
    | none => simp [hk]
    | some v0 => simp
  · have hk' : k ≠ e.1 := fun h => hk h.symm
    rw [lookup_put_ne (k' := e.1) (v := e.2) hk']
    cases h : lookup k l with
    | none => simp [hk]
    | some v0 => simp

theorem sorted_put {k : Nat} {v : Nat} {l : List Entry} (hs : SortedByKey l) :
    SortedByKey (put k v l) := by
  induction l with
  | nil => simp [SortedByKey, put]
  | cons e rest ih =>
      have hall := hs.1
      have hsrest := hs.2
      rw [put]
      by_cases hlt : k < e.1
      · simp only [hlt, ite_true]
        refine ⟨?_, hs⟩
        intro z hz
        rcases List.mem_cons.mp hz with rfl | hz'
        · exact hlt
        · have := hall z hz'; omega
      · simp only [hlt, ite_false]
        by_cases heq : k = e.1
        · simp only [heq, ite_true]; exact hs
        · simp only [heq, ite_false]
          refine ⟨?_, ih hsrest⟩
          intro z hz
          rcases mem_put_subset hz with hmem | rfl
          · exact hall z hmem
          · show e.1 < k
            omega

theorem nodup_put {k : Nat} {v : Nat} {l : List Entry} (hs : SortedByKey l) (hn : KeysNodup l) :
    KeysNodup (put k v l) := by
  induction l with
  | nil => simp [KeysNodup, put]
  | cons e rest ih =>
      have hsall := hs.1
      have hsrest := hs.2
      have hnall := hn.1
      have hnrest := hn.2
      rw [put]
      by_cases hlt : k < e.1
      · simp only [hlt, ite_true]
        refine ⟨?_, hn⟩
        intro z hz
        rcases List.mem_cons.mp hz with hze | hz'
        · show k ≠ z.1
          rw [hze]
          omega
        · have h1 := hsall z hz'
          show k ≠ z.1
          omega
      · simp only [hlt, ite_false]
        by_cases heq : k = e.1
        · simp only [heq, ite_true]
          exact hn
        · simp only [heq, ite_false]
          refine ⟨?_, ih hsrest hnrest⟩
          intro z hz
          rcases mem_put_subset hz with hmem | rfl
          · exact hnall z hmem
          · show e.1 ≠ k
            omega

/-- 折叠读回：`es` 逐条 `put` 进 `acc`，读回 = 先看 `acc`，再看 `es` 里第一处（`acc` 已按戳升序）。 -/
theorem lookup_foldl_put {es : List Entry} {acc : List Entry} (hs : SortedByKey acc) (k : Nat) :
    lookup k (es.foldl (fun a e => put e.1 e.2 a) acc)
      = match lookup k acc with
        | some v0 => some v0
        | none => lookup k es := by
  induction es generalizing acc with
  | nil =>
      cases hacc : lookup k acc with
      | none => simp [hacc, lookup]
      | some v0 => simp [hacc]
  | cons e rest ih =>
      rw [List.foldl_cons]
      have hs' : SortedByKey (put e.1 e.2 acc) := sorted_put hs
      rw [ih hs']
      rw [lookup_put (k := k) hs e]
      cases hacc : lookup k acc with
      | some v0 => simp
      | none =>
          by_cases hk : e.1 = k
          · simp [lookup, hk]
          · simp [lookup, hk]

theorem sorted_foldl_put {es : List Entry} {acc : List Entry} (hs : SortedByKey acc) :
    SortedByKey (es.foldl (fun a e => put e.1 e.2 a) acc) := by
  induction es generalizing acc with
  | nil => exact hs
  | cons e rest ih =>
      rw [List.foldl_cons]
      exact ih (sorted_put hs)

theorem nodup_foldl_put {es : List Entry} {acc : List Entry}
    (hs : SortedByKey acc) (hn : KeysNodup acc) :
    KeysNodup (es.foldl (fun a e => put e.1 e.2 a) acc) := by
  induction es generalizing acc with
  | nil => exact hn
  | cons e rest ih =>
      rw [List.foldl_cons]
      exact ih (sorted_put hs) (nodup_put hs hn)

/-- 规范合并：把 `b` 的项逐条 `put` 进 `a`（先来者赢 ⇒ `a` 优先）。 -/
def merge (a b : List Entry) : List Entry :=
  b.foldl (fun acc e => put e.1 e.2 acc) a

/-- 副本族的规范日志：副本按输入序、副本内按日志序逐条 `put` 进空日志。 -/
def collect (rs : List Stream) : List Entry :=
  rs.flatten.foldl (fun acc e => put e.1 e.2 acc) []

theorem sorted_merge {a b : List Entry} (ha : SortedByKey a) : SortedByKey (merge a b) :=
  sorted_foldl_put (es := b) ha

theorem nodup_merge {a b : List Entry} (ha : SortedByKey a) (hna : KeysNodup a) :
    KeysNodup (merge a b) :=
  nodup_foldl_put (es := b) ha hna

theorem sorted_collect (rs : List Stream) : SortedByKey (collect rs) :=
  sorted_foldl_put (es := rs.flatten) (acc := []) trivial

theorem nodup_collect (rs : List Stream) : KeysNodup (collect rs) :=
  nodup_foldl_put (es := rs.flatten) (acc := []) trivial trivial

theorem lookup_merge {a b : List Entry} (ha : SortedByKey a) (k : Nat) :
    lookup k (merge a b)
      = match lookup k a with
        | some v0 => some v0
        | none => lookup k b :=
  lookup_foldl_put (es := b) (acc := a) ha k

theorem lookup_collect (rs : List Stream) (k : Nat) :
    lookup k (collect rs) = lookup k rs.flatten := by
  unfold collect
  rw [lookup_foldl_put (es := rs.flatten) (acc := []) trivial k]
  simp [lookup]

/-- 戳唯一 ⇒ 同一个键只有一种载荷。 -/
theorem lookup_eq_of_mem_nodup {l : List Entry} (hn : KeysNodup l) {k v : Nat}
    (hm : (k, v) ∈ l) : lookup k l = some v := by
  induction l with
  | nil => cases hm
  | cons e rest ih =>
      have hall := hn.1
      have hnrest := hn.2
      rcases List.mem_cons.mp hm with hhead | htail
      · -- 命中头部
        rw [← hhead]
        simp [lookup]
      · have hne : e.1 ≠ k := by
          intro hkk; exact hall (k, v) htail (by rw [hkk])
        rw [lookup_cons_ne hne]
        exact ih hnrest htail

/-- 规范日志（按戳升序 + 戳唯一）由逐键读回唯一确定。 -/
theorem eq_of_lookup_eq : ∀ (a b : List Entry), SortedByKey a → SortedByKey b →
    KeysNodup a → KeysNodup b → (∀ k, lookup k a = lookup k b) → a = b := by
  intro a
  induction a with
  | nil =>
      intro b _ _ _ _ h
      cases b with
      | nil => rfl
      | cons y ys =>
          have hc := h y.1
          simp [lookup] at hc
  | cons x xs ih =>
      intro b ha hb hna hnb h
      cases b with
      | nil =>
          have hc := h x.1
          simp [lookup] at hc
      | cons y ys =>
          rcases Nat.lt_trichotomy x.1 y.1 with hlt | heq | hgt
          · -- x.1 < y.1：b 里没有键 x.1，但 a 的头就是它
            have hnone : lookup x.1 (y :: ys) = none := by
              rw [lookup_none_iff]
              intro z hz hzk
              rcases List.mem_cons.mp hz with hzy | hzs
              · rw [hzy] at hzk; omega
              · have := hb.1 z hzs; omega
            have hsome : lookup x.1 (x :: xs) = some x.2 := by simp [lookup]
            have hc := h x.1
            rw [hsome, hnone] at hc
            cases hc
          · -- 同键：值相等，尾部递归
            have hx : lookup x.1 (x :: xs) = some x.2 := by simp [lookup]
            have hy : lookup y.1 (y :: ys) = some y.2 := by simp [lookup]
            have hy' : lookup x.1 (y :: ys) = some y.2 := by
              simp [lookup, heq]
            have hc := h x.1
            rw [hx, hy'] at hc
            injection hc with hv
            have hxy : x = y := Prod.ext heq hv
            have hxs : xs = ys := by
              apply ih ys ha.2 hb.2 hna.2 hnb.2
              intro k
              by_cases hk : k = x.1
              · -- 头部键：两边查不到（戳唯一），都是 none
                subst hk
                have hnx : lookup x.1 xs = none := by
                  rw [lookup_none_iff]
                  intro e he hek
                  exact hna.1 e he hek.symm
                have hny : lookup x.1 ys = none := by
                  rw [lookup_none_iff]
                  intro e he hek
                  exact hnb.1 e he (by rw [hek]; exact heq.symm)
                rw [hnx, hny]
              · have hne : x.1 ≠ k := fun h2 => hk h2.symm
                have hne2 : y.1 ≠ k := by rw [← heq]; exact hne
                rw [← lookup_cons_ne (e := x) (rest := xs) hne,
                    ← lookup_cons_ne (e := y) (rest := ys) hne2]
                exact h k
            rw [hxy, hxs]
          · -- y.1 < x.1：对称（a 里没有键 y.1，但 b 的头就是它）
            have hnone : lookup y.1 (x :: xs) = none := by
              rw [lookup_none_iff]
              intro z hz hzk
              rcases List.mem_cons.mp hz with hzx | hzs
              · rw [hzx] at hzk; omega
              · have := ha.1 z hzs; omega
            have hsome : lookup y.1 (y :: ys) = some y.2 := by simp [lookup]
            have hc := h y.1
            rw [hnone, hsome] at hc
            cases hc

/-- 同戳载荷一致：克隆共享同一戳的 Delta 身份（`uniq` 去重的前提）。 -/
def Agree (l : List Entry) : Prop :=
  ∀ a ∈ l, ∀ b ∈ l, a.1 = b.1 → a.2 = b.2

theorem lookup_some_of_mem_agree {l : List Entry} (ha : Agree l) {k v : Nat}
    (hm : (k, v) ∈ l) : lookup k l = some v := by
  cases hl : lookup k l with
  | none =>
      rw [lookup_none_iff] at hl
      exact (hl (k, v) hm rfl).elim
  | some v' =>
      have hm' : (k, v') ∈ l := lookup_some_mem hl
      have hv : v = v' := ha (k, v) hm (k, v') hm' rfl
      rw [hv]

theorem lookup_eq_of_agree {l₁ l₂ : List Entry} (_h₁ : Agree l₁) (h₂ : Agree l₂)
    (hmem : ∀ e, e ∈ l₁ ↔ e ∈ l₂) (k : Nat) : lookup k l₁ = lookup k l₂ := by
  cases h : lookup k l₁ with
  | some v =>
      have hm₁ : (k, v) ∈ l₁ := lookup_some_mem h
      have h2 : lookup k l₂ = some v := lookup_some_of_mem_agree h₂ ((hmem _).mp hm₁)
      exact h2.symm
  | none =>
      rw [lookup_none_iff] at h
      symm
      rw [lookup_none_iff]
      intro e he hek
      exact h e ((hmem e).mpr he) hek

/-- **收敛性（主定理）**：同一批日志项（`flatten` 成员相同）且同戳载荷一致 ⇒
`collect` 的输出逐条相同——与副本以什么顺序送进来无关。 -/
theorem collect_eq_of_mem_iff {rs₁ rs₂ : List Stream}
    (h₁ : Agree rs₁.flatten) (h₂ : Agree rs₂.flatten)
    (hmem : ∀ e, e ∈ rs₁.flatten ↔ e ∈ rs₂.flatten) :
    collect rs₁ = collect rs₂ := by
  apply eq_of_lookup_eq _ _ (sorted_collect _) (sorted_collect _)
    (nodup_collect _) (nodup_collect _)
  intro k
  rw [lookup_collect, lookup_collect]
  exact lookup_eq_of_agree h₁ h₂ hmem k

theorem flatten_mem_iff_of_perm {rs₁ rs₂ : List Stream} (hp : rs₁.Perm rs₂) (e : Entry) :
    e ∈ rs₁.flatten ↔ e ∈ rs₂.flatten := by
  rw [List.mem_flatten, List.mem_flatten]
  constructor
  · intro ⟨s, hs, he⟩
    exact ⟨s, (hp.mem_iff).mp hs, he⟩
  · intro ⟨s, hs, he⟩
    exact ⟨s, (hp.mem_iff).mpr hs, he⟩

/-- 收敛性（副本顺序版）：副本列表是同一批副本的任意排列 ⇒ `collect` 输出相同。 -/
theorem collect_perm {rs₁ rs₂ : List Stream} (hp : rs₁.Perm rs₂)
    (h₁ : Agree rs₁.flatten) : collect rs₁ = collect rs₂ := by
  have hmem : ∀ e, e ∈ rs₁.flatten ↔ e ∈ rs₂.flatten := flatten_mem_iff_of_perm hp
  have h₂ : Agree rs₂.flatten := by
    intro a ha b hb heq
    exact h₁ a ((hmem a).mpr ha) b ((hmem b).mpr hb) heq
  exact collect_eq_of_mem_iff h₁ h₂ hmem

/-- 不丢不重：在 `Agree` 下，`collect` 的输出恰好就是 `flatten` 的那一批条目。 -/
theorem mem_collect_iff {rs : List Stream} (ha : Agree rs.flatten) (e : Entry) :
    e ∈ collect rs ↔ e ∈ rs.flatten := by
  obtain ⟨k, v⟩ := e
  constructor
  · intro hm
    have h1 : lookup k (collect rs) = some v :=
      lookup_eq_of_mem_nodup (nodup_collect rs) hm
    rw [lookup_collect] at h1
    exact lookup_some_mem h1
  · intro hm
    have h1 : lookup k rs.flatten = some v := lookup_some_of_mem_agree ha hm
    rw [← lookup_collect] at h1
    exact lookup_some_mem h1

/-! ## 规范合并的交换 / 幂等 / 结合 -/

theorem merge_comm {a b : List Entry} (ha : SortedByKey a) (hb : SortedByKey b)
    (hna : KeysNodup a) (hnb : KeysNodup b) (h : Agree (a ++ b)) :
    merge a b = merge b a := by
  apply eq_of_lookup_eq _ _ (sorted_merge ha) (sorted_merge hb)
    (nodup_merge ha hna) (nodup_merge hb hnb)
  intro k
  rw [lookup_merge ha k, lookup_merge hb k]
  cases hka : lookup k a with
  | none =>
      cases hkb : lookup k b with
      | none => rfl
      | some vb => rfl
  | some va =>
      cases hkb : lookup k b with
      | none => rfl
      | some vb =>
          have hva : (k, va) ∈ a := lookup_some_mem hka
          have hvb : (k, vb) ∈ b := lookup_some_mem hkb
          have hab : va = vb :=
            h (k, va) (List.mem_append.mpr (Or.inl hva)) (k, vb)
              (List.mem_append.mpr (Or.inr hvb)) rfl
          simp [hab]

theorem merge_idem {a : List Entry} (ha : SortedByKey a) (hna : KeysNodup a) :
    merge a a = a := by
  symm
  apply eq_of_lookup_eq _ _ ha (sorted_merge ha) hna (nodup_merge ha hna)
  intro k
  rw [lookup_merge ha k]
  cases hka : lookup k a with
  | none => rfl
  | some va => rfl

theorem merge_assoc {a b c : List Entry} (ha : SortedByKey a) (hb : SortedByKey b)
    (hna : KeysNodup a) (_hnb : KeysNodup b) :
    merge (merge a b) c = merge a (merge b c) := by
  have hsan : SortedByKey (merge a b) := sorted_merge ha
  have hnan : KeysNodup (merge a b) := nodup_merge ha hna
  apply eq_of_lookup_eq _ _ (sorted_merge hsan) (sorted_merge ha)
    (nodup_merge hsan hnan) (nodup_merge ha hna)
  intro k
  rw [lookup_merge hsan k, lookup_merge ha k, lookup_merge ha k, lookup_merge hb k]
  cases hka : lookup k a with
  | some va => simp
  | none =>
      cases hkb : lookup k b with
      | some vb => simp
      | none =>
          cases hkc : lookup k c with
          | none => simp
          | some vc => simp

/-! ## 命名空间分桶：桶键必须是副本标号，不能是写者 id

`merge_with_bases` 第 2 步把每个副本的「自有 spawn 局部 id 列表」塞进
`own_local: HashMap<u32, Vec<u32>>`。修复前桶键是写者 id：边缘机从主库复制账本、
沿用同一个写者 id，两份流 `insert` 进同一个桶互相覆盖（审计 F39-2）；修复后桶键是
`replicas.iter().enumerate()` 的副本标号。这里模型化 `HashMap::insert` 的「同键覆盖」
与两种桶键的差别。 -/

/-- 一个副本在合并视角下关心的事：写者 id 与它的「自有 spawn 局部 id 列表」。 -/
structure Replica where
  writer : Nat
  spawns : List Nat

/-- 关联表插入：同键覆盖（`HashMap::insert` 语义）。 -/
def mapInsert (k : Nat) (v : List Nat) : List (Nat × List Nat) → List (Nat × List Nat)
  | [] => [(k, v)]
  | (k', v') :: rest =>
      if k = k' then (k, v) :: rest else (k', v') :: mapInsert k v rest

/-- 关联表查找（同键只有一条：插入即覆盖）。 -/
def mapLookup (k : Nat) : List (Nat × List Nat) → Option (List Nat)
  | [] => none
  | (k', v') :: rest => if k = k' then some v' else mapLookup k rest

/-- 按 `keyOf i replica` 给第 `i` 个副本分桶，依次 `insert`（后来的覆盖先来的）。 -/
def bucketizeFrom (keyOf : Nat → Replica → Nat) :
    Nat → List Replica → List (Nat × List Nat) → List (Nat × List Nat)
  | _, [], acc => acc
  | i, r :: rest, acc => bucketizeFrom keyOf (i + 1) rest (mapInsert (keyOf i r) r.spawns acc)

/-- `bucketize keyOf rs`：下标从 0 起。 -/
def bucketize (keyOf : Nat → Replica → Nat) (rs : List Replica) : List (Nat × List Nat) :=
  bucketizeFrom keyOf 0 rs []

/-- 修复后的桶键（副本标号）：两个副本各占各的桶，谁的 `spawns` 都不会被抹掉。 -/
theorem index_key_preserves (r1 r2 : Replica) :
    mapLookup 0 (bucketize (fun i _ => i) [r1, r2]) = some r1.spawns ∧
    mapLookup 1 (bucketize (fun i _ => i) [r1, r2]) = some r2.spawns := by
  constructor <;> simp [bucketize, bucketizeFrom, mapInsert, mapLookup]

/-- 修复前的桶键（写者 id）：两个副本同写者 id ⇒ 后插的覆盖先插的，
先来副本的 `spawns` 从表里消失（`writer_key_loses` 的反例）。 -/
theorem writer_key_overwrites (r1 r2 : Replica)
    (hw : r1.writer = r2.writer) :
    mapLookup r1.writer (bucketize (fun _ r => r.writer) [r1, r2]) = some r2.spawns := by
  simp [bucketize, bucketizeFrom, mapInsert, mapLookup, hw]

theorem writer_key_loses (r1 r2 : Replica)
    (hw : r1.writer = r2.writer) (hs : r1.spawns ≠ r2.spawns) :
    mapLookup r1.writer (bucketize (fun _ r => r.writer) [r1, r2]) ≠ some r1.spawns := by
  rw [writer_key_overwrites r1 r2 hw]
  intro h
  exact hs (Option.some.inj h).symm

-- @proof-triple positive: collect_eq_of_mem_iff
-- @proof-triple negative: lookup_none_iff
-- @proof-triple hardened: lookup_eq_of_mem_nodup
