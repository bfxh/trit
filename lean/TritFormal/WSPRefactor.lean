/-
trit-formal / WSPRefactor.lean

重构路径的两条保真约束：

- `Merge`：`merge_vote` 逐层要求 `resid` 一致；成功时结果保留该位，不一致直接拒绝。
  三值投票 `signOf (a + b)` 的幂等/交换也在这里。
- `Shard`：`artifact_shard` 按行切块；`resid` 随每片走，合片时不一致拒绝。
  主定理 `splitLayer_join`：`k > 0` 且非空层时，合片拿回原层（逐字段，不丢行）。

模型取舍（登记在 lean/README §8）：`merge_vote` 的 f32 `scale` / `bias_f32` 平均不在
模型里——本文件只证三值/偏置/形状/`resid` 的保真；`Shard` 用行抽象 `Row`（没有
`bias_f32`），不重建 WSP1 文本。
`artifact_shard` manifest 的 `start` 已由 `joinFrom` 逐片检查，末行总数由
`joinShardsTotal` 在合片成功后对照 `expected`（对应 Rust `next == manifest.rows`）；
WSP1 文本、f32 `scale` / `bias_f32` 仍不在模型里。

零依赖：只用 Lean 核心库。
-/

import Init.Data.List.Nat.TakeDrop
import TritFormal.WSP
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace Refactor

/-! ## 1. 三值投票 -/

/-- 与 `merge/vote.rs` 的逐点投票同式：两个三值相加后再 `signOf`。 -/
def mergeTrit (a b : Trit) : Trit :=
  signOf (a.toInt + b.toInt)

/-- 投票是幂等的：自己投自己还是自己。 -/
theorem mergeTrit_idem (a : Trit) : mergeTrit a a = a := by
  cases a <;> rfl

/-- 投票可交换（加法交换）。 -/
theorem mergeTrit_comm (a b : Trit) : mergeTrit a b = mergeTrit b a := by
  cases a <;> cases b <;> rfl

/-- `Unknown` 是投票的单位元。 -/
theorem mergeTrit_zero_left (a : Trit) : mergeTrit .Unknown a = a := by
  cases a <;> rfl

/-! ## 2. merge_vote 的 resid 保真 -/

/-- 带残差位的层，对应 `Layer { resid }`。`base` 是三值权重与偏置。 -/
structure RLayer where
  base : Layer
  resid : Bool

/-- 网络，对应 `Net { layers }`。 -/
structure RNet where
  layers : List RLayer

/-- 逐层投票；形状或 `resid` 不一致就拒绝，对应 `merge_vote` 的两道检查。
`scale` 原样保留：Rust 的 f32 平均不在模型内（见文件头）。 -/
def mergeLayer (a b : RLayer) : Option RLayer :=
  if a.base.rows = b.base.rows ∧ a.base.cols = b.base.cols ∧ a.resid = b.resid then
    some
      { base :=
          { rows := a.base.rows
            cols := a.base.cols
            w := List.zipWith (fun x y => List.zipWith mergeTrit x y) a.base.w b.base.w
            b := List.zipWith mergeTrit a.base.b b.base.b
            s := a.base.s },
        resid := a.resid }
  else none

/-- **核心保真**：只要 `mergeLayer` 成功，结果的 `resid` 就等于两边。 -/
theorem mergeLayer_resid {a b c : RLayer} (h : mergeLayer a b = some c) :
    c.resid = a.resid ∧ c.resid = b.resid := by
  unfold mergeLayer at h
  by_cases hc : a.base.rows = b.base.rows ∧ a.base.cols = b.base.cols ∧ a.resid = b.resid
  · rw [ite_eq_left hc] at h
    simp only [Option.some.injEq] at h
    cases c
    simp only [RLayer.mk.injEq] at h
    obtain ⟨_, hres⟩ := h
    rcases hc with ⟨_, _, hcond⟩
    exact ⟨hres.symm, hres.symm.trans hcond⟩
  · rw [ite_eq_right hc] at h
    simp at h

/-- **负结果**：两层 `resid` 不一致，`mergeLayer` 必须拒绝。 -/
theorem mergeLayer_reject_resid {a b : RLayer} (h : a.resid ≠ b.resid) :
    mergeLayer a b = none := by
  simp [mergeLayer, h]

/-- **负结果**：行数或列数不一致也拒绝（对应 `ArchMismatch`）。 -/
theorem mergeLayer_reject_shape {a b : RLayer}
    (h : a.base.rows ≠ b.base.rows ∨ a.base.cols ≠ b.base.cols) :
    mergeLayer a b = none := by
  rcases h with h | h
  · simp [mergeLayer, h]
  · simp [mergeLayer, h]

/-- 逐层合并；任一层失败则整体失败。 -/
def mergeLayers : List RLayer → List RLayer → Option (List RLayer)
  | [], [] => some []
  | [], _ => none
  | _, [] => none
  | a :: as, b :: bs =>
      match mergeLayer a b with
      | none => none
      | some c =>
          match mergeLayers as bs with
          | none => none
          | some cs => some (c :: cs)

/-- 网络级 `merge_vote`。层数不同先拒绝，再逐层合并。 -/
def mergeNet (a b : RNet) : Option RNet :=
  if a.layers.length ≠ b.layers.length then none
  else (mergeLayers a.layers b.layers).map fun ls => ⟨ls⟩

/-- 成功合并的逐层 `resid` 关系（用于网络级归纳）。 -/
def ResidChain : List RLayer → List RLayer → List RLayer → Prop
  | [], [], [] => True
  | a :: as, b :: bs, c :: cs =>
      c.resid = a.resid ∧ c.resid = b.resid ∧ ResidChain as bs cs
  | _, _, _ => False

/-- **网络级保真**：`mergeNet` 成功时，每一层的 `resid` 都等于两边对应层。 -/
theorem mergeLayers_resid : ∀ (as bs cs : List RLayer),
    mergeLayers as bs = some cs → ResidChain as bs cs
  | [], [], cs => by
      intro h
      simp [mergeLayers] at h
      subst cs
      trivial
  | [], _ :: _, _ => by simp [mergeLayers]
  | _ :: _, [], _ => by simp [mergeLayers]
  | a :: as, b :: bs, cs => by
      intro h
      simp only [mergeLayers] at h
      cases hm : mergeLayer a b with
      | none => simp [hm] at h
      | some c =>
          cases ht : mergeLayers as bs with
          | none => simp [hm, ht] at h
          | some cs' =>
              simp only [hm, ht] at h
              injection h with hcs
              subst cs
              have hc := mergeLayer_resid hm
              exact ⟨hc.1, hc.2, mergeLayers_resid as bs cs' ht⟩

/-- **网络级负结果**：层数不同，`mergeNet` 直接拒绝。 -/
theorem mergeNet_reject_depth {a b : RNet} (h : a.layers.length ≠ b.layers.length) :
    mergeNet a b = none := by
  simp [mergeNet, h]

/-- **网络级保真（入口定理）**：`mergeNet` 成功时逐层 `resid` 一致。 -/
theorem mergeNet_resid {a b c : RNet} (h : mergeNet a b = some c) :
    ResidChain a.layers b.layers c.layers := by
  by_cases hlen : a.layers.length ≠ b.layers.length
  · simp [mergeNet, hlen] at h
  · cases hm : mergeLayers a.layers b.layers with
    | none => simp [mergeNet, hlen, hm] at h
    | some ls =>
        simp [mergeNet, hlen, hm] at h
        cases h
        exact mergeLayers_resid a.layers b.layers ls hm

/-! ## 3. artifact_shard 的行切块/合片 -/

/-- 分片里的一行：权重、偏置、scale。 -/
structure Row where
  w : List Trit
  b : Trit
  s : Rat
deriving DecidableEq

/-- 一层分片的行抽象；`resid` 逐片携带，`start` 对应 manifest 的起始行。 -/
structure ShardLayer where
  rows : List Row
  cols : Nat
  resid : Bool
  start : Nat
deriving DecidableEq

universe u

/-- 按 `k` 行切块；`n` 是燃料，避免在一般 `List` 上做非结构递归。 -/
def chunksAux {α : Type u} : Nat → Nat → List α → List (List α)
  | 0, _, _ => []
  | _ + 1, _, [] => []
  | n + 1, k, xs => xs.take k :: chunksAux n k (xs.drop k)

/-- 用列表长度作燃料的切块。 -/
def chunks {α : Type u} (k : Nat) (xs : List α) : List (List α) :=
  chunksAux xs.length k xs

/-- **切块摊平**：`k > 0` 时，所有块拼回去就是原列表。 -/
theorem chunksAux_flatten {α : Type u} (n k : Nat) (xs : List α)
    (h : xs.length ≤ n) (hk : 0 < k) :
    (chunksAux n k xs).flatten = xs := by
  induction n generalizing xs with
  | zero =>
      cases xs with
      | nil => simp [chunksAux]
      | cons x xs =>
          simp only [List.length_cons] at h
          have hzero : xs.length + 1 = 0 := Nat.eq_zero_of_le_zero h
          exfalso
          exact absurd hzero (Nat.succ_ne_zero xs.length)
  | succ n ih =>
      cases xs with
      | nil => simp [chunksAux]
      | cons x xs =>
          simp only [chunksAux, List.flatten_cons]
          cases k with
          | zero =>
              exfalso
              exact (Nat.lt_irrefl 0) hk
          | succ j =>
              have hdropEq : (x :: xs).drop (j + 1) = xs.drop j := rfl
              rw [hdropEq]
              have hxs : xs.length ≤ n := by
                simp only [List.length_cons] at h
                exact Nat.le_of_succ_le_succ h
              have hdrop : (xs.drop j).length ≤ n := by
                rw [List.length_drop]
                exact Nat.le_trans (Nat.sub_le xs.length j) hxs
              rw [ih (xs.drop j) hdrop]
              rw [← hdropEq]
              exact List.take_append_drop (j + 1) (x :: xs)

/-- 层转分片模型；长度不一致返回 `none`（Rust 构造期已保证）。 -/
def ofLayer (l : Layer) (resid : Bool) : Option ShardLayer :=
  if _h : l.w.length = l.b.length ∧ l.w.length = l.s.length then
    some
      { rows :=
          List.zipWith (fun (p : List Trit × Trit) (s : Rat) => ⟨p.1, p.2, s⟩)
            (List.zip l.w l.b) l.s
        cols := l.cols
        resid := resid
        start := 0 }
  else none

/-- 分片模型转回整层（`rows` 由行数决定）。 -/
def toLayer (s : ShardLayer) : Layer :=
  { rows := s.rows.length
    cols := s.cols
    w := s.rows.map Row.w
    b := s.rows.map Row.b
    s := s.rows.map Row.s }

/-- `zipWith` 把逐行字段重新拼回 `Row`，结果就是原行列表。 -/
theorem zipWith_rows_eta (rs : List Row) :
    List.zipWith (fun (p : List Trit × Trit) (s : Rat) => ⟨p.1, p.2, s⟩)
      (List.zip (rs.map Row.w) (rs.map Row.b)) (rs.map Row.s) = rs := by
  induction rs with
  | nil => rfl
  | cons r rs ih =>
      cases r with
      | mk w b s =>
          simp [List.zip]

/-- **桥（分片 → 层 → 分片）**：`start = 0` 的分片经 `toLayer`/`ofLayer`
往返后原样拿回。 -/
theorem ofLayer_toLayer (s : ShardLayer) (hs : s.start = 0) :
    ofLayer (toLayer s) s.resid = some s := by
  simp [ofLayer, toLayer, zipWith_rows_eta]
  cases s
  dsimp only at *
  simp [hs]

/-- `zipWith` 只看左边时，等于左边的 `map`（截断由长度前提保证）。 -/
theorem zipWith_const_left {α β γ : Type} (f : α → γ) :
    ∀ (l₁ : List α) (l₂ : List β), l₁.length ≤ l₂.length →
      List.zipWith (fun a _ => f a) l₁ l₂ = l₁.map f := by
  intro l₁
  induction l₁ with
  | nil => intro l₂ _; rfl
  | cons a t ih =>
      intro l₂ h
      cases l₂ with
      | nil => simp at h
      | cons b t₂ =>
          simp [List.zipWith, ih t₂ (Nat.le_of_succ_le_succ h)]

/-- `zipWith` 只看右边时，等于右边的 `map`（截断由长度前提保证）。 -/
theorem zipWith_const_right {α β γ : Type} (f : β → γ) :
    ∀ (l₁ : List α) (l₂ : List β), l₂.length ≤ l₁.length →
      List.zipWith (fun _ b => f b) l₁ l₂ = l₂.map f := by
  intro l₁
  induction l₁ with
  | nil =>
      intro l₂ h
      cases l₂ with
      | nil => rfl
      | cons => simp at h
  | cons a t ih =>
      intro l₂ h
      cases l₂ with
      | nil => rfl
      | cons b t₂ =>
          simp [List.zipWith, ih t₂ (Nat.le_of_succ_le_succ h)]

/-- **桥（层 → 分片 → 层）**：行数等于 `w.length` 且三列等长时，
`ofLayer` 后 `toLayer` 拿回原层（`start` 固定为 0）。 -/
theorem toLayer_ofLayer (l : Layer) (r : Bool)
    (hlen : l.w.length = l.b.length ∧ l.w.length = l.s.length)
    (hrows : l.rows = l.w.length) :
    (ofLayer l r).map toLayer = some l := by
  have hb_eq : l.b.length = l.s.length := hlen.1.symm.trans hlen.2
  have hmin : min l.b.length l.s.length = l.w.length := by
    rw [← hlen.1, ← hlen.2]
    exact Nat.min_self _
  have hw : List.zipWith (fun x y => x.1) (List.zip l.w l.b) l.s = l.w := by
    rw [zipWith_const_left (l₁ := List.zip l.w l.b) (l₂ := l.s)]
    · rw [List.map_fst_zip (by rw [hlen.1]; exact Nat.le_refl _)]
    · rw [List.length_zip]
      omega
  have hb : List.zipWith (fun x y => x.2) (List.zip l.w l.b) l.s = l.b := by
    rw [zipWith_const_left (l₁ := List.zip l.w l.b) (l₂ := l.s)]
    · rw [List.map_snd_zip (by rw [← hlen.1]; exact Nat.le_refl _)]
    · rw [List.length_zip]
      omega
  have hs : List.zipWith (fun x y => y) (List.zip l.w l.b) l.s = l.s := by
    rw [zipWith_const_right (l₁ := List.zip l.w l.b) (l₂ := l.s)]
    · simp
    · rw [List.length_zip]
      omega
  simp [ofLayer, toLayer, hlen, hmin, hw, hb, hs]
  constructor
  · exact hb_eq
  · have hbr : l.b.length = l.rows := hlen.1.symm.trans hrows.symm
    cases l
    dsimp only at hbr ⊢
    rw [hbr]

/-- 按 `k` 行切一层，并累计每片的起始行；`n` 是燃料。
`start` 逐片写成 `上一片 start + 上一片 rows.length`，与 Rust manifest 一致。 -/
def splitAux (k : Nat) (s : ShardLayer) : Nat → Nat → List Row → List ShardLayer
  | 0, _, _ => []
  | _ + 1, _, [] => []
  | n + 1, start, rows =>
      let chunk := rows.take k
      ⟨chunk, s.cols, s.resid, start⟩ ::
        splitAux k s n (start + chunk.length) (rows.drop k)

/-- 按 `k` 行切一层；每个分片保留 `cols`、`resid` 与累计的 `start`。 -/
def splitLayer (k : Nat) (s : ShardLayer) : List ShardLayer :=
  splitAux k s s.rows.length 0 s.rows

/-- 从 `next` 行开始合片：每片 `start` 必须等于当前累计行数；
`cols` / `resid` 也必须一致。与 Rust `join` 的 `shard.start == next` 同式。 -/
def joinFrom (next : Nat) : List ShardLayer → Option ShardLayer
  | [] => none
  | s :: t =>
      if s.start = next then
        match t with
        | [] => some s
        | _ :: _ =>
            match joinFrom (next + s.rows.length) t with
            | none => none
            | some u =>
                if s.cols = u.cols ∧ s.resid = u.resid then
                  some ⟨s.rows ++ u.rows, s.cols, s.resid, s.start⟩
                else none
      else none

/-- 合片入口：清单从第 0 行开始。 -/
def joinShards (ls : List ShardLayer) : Option ShardLayer :=
  joinFrom 0 ls

/-- 合片 + 末行总数检查：先按 `joinFrom` 查逐片 `start` / `cols` / `resid`，
成功后再要求 `start + rows.length = expected`。对应 Rust `join` 循环结束后的
`if next != manifest.rows { ... }`。 -/
def joinFromTotal (expected : Nat) (start : Nat) (ls : List ShardLayer) :
    Option ShardLayer :=
  match joinFrom start ls with
  | none => none
  | some s => if s.start + s.rows.length = expected then some s else none

/-- 清单入口 + 末行总数检查。 -/
def joinShardsTotal (expected : Nat) (ls : List ShardLayer) : Option ShardLayer :=
  joinFromTotal expected 0 ls

/-- 总行数不符时，即使逐片合片成功也必须拒绝。 -/
theorem joinFromTotal_reject (expected start : Nat) (ls : List ShardLayer)
    (s : ShardLayer) (h : joinFrom start ls = some s)
    (hrows : s.start + s.rows.length ≠ expected) :
    joinFromTotal expected start ls = none := by
  unfold joinFromTotal
  rw [h]
  simp [hrows]

/-- 总行数相符时，`joinFromTotal` 与 `joinFrom` 结果一致。 -/
theorem joinFromTotal_accept (expected start : Nat) (ls : List ShardLayer)
    (s : ShardLayer) (h : joinFrom start ls = some s)
    (hrows : s.start + s.rows.length = expected) :
    joinFromTotal expected start ls = some s := by
  unfold joinFromTotal
  rw [h]
  simp [hrows]

/-- 空行列表切出空分片列表（与燃料无关）。 -/
theorem splitAux_nil (k : Nat) (s : ShardLayer) (n start : Nat) :
    splitAux k s n start [] = [] := by
  cases n <;> rfl

/-- 非空行列表在正燃料下切出的分片列表非空。 -/
theorem splitAux_ne_nil (k : Nat) (s : ShardLayer) (n start : Nat)
    (rows : List Row) (hn : 0 < n) (h : rows ≠ []) :
    splitAux k s n start rows ≠ [] := by
  intro hnil
  cases n with
  | zero => exact absurd hn (Nat.lt_irrefl 0)
  | succ n =>
      cases rows with
      | nil => contradiction
      | cons x xs =>
          simp only [splitAux] at hnil
          exact List.cons_ne_nil _ _ hnil

/-- **切块合片（一般形式）**：从 `start` 开始切 `rows`，`joinFrom` 按累计
`start + rows.length` 验证下一片，最终拿回原行与 `start`。 -/
theorem splitAux_join (k : Nat) (s : ShardLayer) :
    ∀ (n start : Nat) (rows : List Row), 0 < k → rows.length ≤ n → rows ≠ [] →
      joinFrom start (splitAux k s n start rows) =
        some ⟨rows, s.cols, s.resid, start⟩ := by
  intro n
  induction n with
  | zero =>
      intro start rows hk hlen hne
      cases rows with
      | nil => contradiction
      | cons x xs =>
          simp only [List.length_cons] at hlen
          exact absurd hlen (Nat.not_succ_le_zero xs.length)
  | succ n ih =>
      intro start rows hk hlen hne
      cases rows with
      | nil => contradiction
      | cons x xs =>
          have hxs : xs.length ≤ n := by
            simp only [List.length_cons] at hlen
            exact Nat.le_of_succ_le_succ hlen
          by_cases hdrop : (x :: xs).drop k = []
          · have hchunk : (x :: xs).take k = x :: xs := by
              have h := List.take_append_drop k (x :: xs)
              simpa [hdrop] using h
            simp only [splitAux]
            rw [hdrop]
            rw [splitAux_nil]
            simp [joinFrom, hchunk]
          · have hlenTail : ((x :: xs).drop k).length ≤ n := by
              rw [List.length_drop]
              omega
            have htailPos : 0 < ((x :: xs).drop k).length :=
              List.length_pos_iff.mpr hdrop
            have hn : 0 < n := Nat.lt_of_lt_of_le htailPos hlenTail
            have htail := ih (start + ((x :: xs).take k).length) ((x :: xs).drop k)
              hk hlenTail hdrop
            simp only [splitAux, List.length_take] at htail ⊢
            unfold joinFrom
            dsimp only
            simp only [List.length_take]
            rw [htail]
            simp [List.take_append_drop]
            cases hsplit : splitAux k s n (start + min k (xs.length + 1))
                (List.drop k (x :: xs)) with
            | nil =>
                exact absurd hsplit
                  (splitAux_ne_nil k s n (start + min k (xs.length + 1))
                    (List.drop k (x :: xs)) hn hdrop)
            | cons u t => rfl

/-- **切块合片 + 总行数**：`expected = start + rows.length` 时，`joinFromTotal`
接受整段切块；这对应 Rust 在合片末尾核对 `manifest.rows`。 -/
theorem splitAux_join_total (k : Nat) (s : ShardLayer) (expected : Nat) :
    ∀ (n start : Nat) (rows : List Row), expected = start + rows.length →
      0 < k → rows.length ≤ n → rows ≠ [] →
      joinFromTotal expected start (splitAux k s n start rows) =
        some ⟨rows, s.cols, s.resid, start⟩ := by
  intro n start rows hexp hk hlen hne
  rw [joinFromTotal]
  rw [splitAux_join k s n start rows hk hlen hne]
  simp [hexp]

/-- **分片主定理**：`k > 0` 且行非空时，`join (split k l)` 拿回原行，并把
`start` 归一到 0（Rust 清单从第 0 行开始）。`rows ≠ []` 对应
`Layer::with_scales` 拒绝空层；`k > 0` 对应 `split` 拒绝 `shard_rows == 0`。 -/
theorem splitLayer_join (k : Nat) (s : ShardLayer) (hk : 0 < k)
    (hne : s.rows ≠ []) :
    joinShards (splitLayer k s) = some { s with start := 0 } := by
  unfold splitLayer joinShards
  exact splitAux_join k s s.rows.length 0 s.rows hk (by simp) hne

/-- 源 `start` 已经是 0 时，`split → join` 严格拿回 `s`。 -/
theorem splitLayer_join_zero (k : Nat) (s : ShardLayer) (hk : 0 < k)
    (hne : s.rows ≠ []) (hs : s.start = 0) :
    joinShards (splitLayer k s) = some s := by
  rw [splitLayer_join k s hk hne]
  cases s
  dsimp only at *
  simp [hs]

/-- 分片 + 末行总数：`manifest.rows = s.rows.length` 时，合片并核对总行数后
拿回原层（`start` 归一到 0）。 -/
theorem splitLayer_join_total (k : Nat) (s : ShardLayer) (hk : 0 < k)
    (hne : s.rows ≠ []) :
    joinShardsTotal s.rows.length (splitLayer k s) = some { s with start := 0 } := by
  unfold joinShardsTotal
  exact joinFromTotal_accept s.rows.length 0 (splitLayer k s) { s with start := 0 }
    (splitLayer_join k s hk hne) (by simp)

/-- 源 `start = 0` 时，分片 + 末行总数严格拿回 `s`。 -/
theorem splitLayer_join_total_zero (k : Nat) (s : ShardLayer) (hk : 0 < k)
    (hne : s.rows ≠ []) (hs : s.start = 0) :
    joinShardsTotal s.rows.length (splitLayer k s) = some s := by
  rw [splitLayer_join_total k s hk hne]
  cases s
  dsimp only at *
  simp [hs]

/-- **负结果（末行总数）**：清单声明的总行数与实际合片行数不符时必须拒绝，
对应 Rust `join` 末尾的 `next == manifest.rows` 检查。 -/
theorem splitLayer_join_total_reject (k : Nat) (s : ShardLayer)
    (expected : Nat) (hk : 0 < k) (hne : s.rows ≠ [])
    (h : expected ≠ s.rows.length) :
    joinShardsTotal expected (splitLayer k s) = none := by
  unfold joinShardsTotal
  refine joinFromTotal_reject expected 0 (splitLayer k s) { s with start := 0 } ?_ ?_
  · exact splitLayer_join k s hk hne
  · simpa using (Ne.symm h)

/-- 切块里的每一片都保留源层的 `resid`。 -/
theorem splitAux_resid (k : Nat) (s : ShardLayer) :
    ∀ (n start : Nat) (rows : List Row) (t : ShardLayer),
      t ∈ splitAux k s n start rows → t.resid = s.resid := by
  intro n
  induction n with
  | zero =>
      intro start rows t h
      simp [splitAux] at h
  | succ n ih =>
      intro start rows t h
      cases rows with
      | nil => simp [splitAux] at h
      | cons x xs =>
          simp only [splitAux, List.mem_cons] at h
          rcases h with h | h
          · cases h
            rfl
          · exact ih (start + ((x :: xs).take k).length) ((x :: xs).drop k) t h

/-- 切出来的每一片都带源层的 `resid`。 -/
theorem splitLayer_resid (k : Nat) (s : ShardLayer) (t : ShardLayer)
    (h : t ∈ splitLayer k s) : t.resid = s.resid := by
  unfold splitLayer at h
  exact splitAux_resid k s s.rows.length 0 s.rows t h

/-- 两片的 `resid`/`cols` 检查：`joinFrom` 在 `next` 上看到两片时，
只要有一项不一致就拒绝。 -/
theorem joinFrom_two_reject_resid (next : Nat) (a b : ShardLayer)
    (h : a.resid ≠ b.resid) : joinFrom next [a, b] = none := by
  unfold joinFrom
  by_cases ha : a.start = next
  · by_cases hb : b.start = next + a.rows.length
    · simp [joinFrom, ha, hb, h]
    · simp [joinFrom, ha, hb]
  · simp [ha]

/-- **负结果**：相邻分片 `resid` 不一致，合片拒绝。 -/
theorem joinShards_reject_resid (a b : ShardLayer) (h : a.resid ≠ b.resid) :
    joinShards [a, b] = none := by
  simpa [joinShards] using joinFrom_two_reject_resid 0 a b h

/-- **负结果**：相邻分片列数不一致，合片拒绝。 -/
theorem joinShards_reject_cols (a b : ShardLayer) (h : a.cols ≠ b.cols) :
    joinShards [a, b] = none := by
  unfold joinShards joinFrom
  by_cases ha : a.start = 0
  · by_cases hb : b.start = a.start + a.rows.length
    · simp [joinFrom, ha, hb, h]
    · have hb' : b.start ≠ a.rows.length := by simpa [ha] using hb
      simp [joinFrom, hb']
  · simp [ha]

/-- **负结果（start 连续性）**：第二片不是从 `a.start + a.rows.length` 开始，
合片拒绝。 -/
theorem joinShards_reject_start (a b : ShardLayer)
    (h : b.start ≠ a.start + a.rows.length) : joinShards [a, b] = none := by
  unfold joinShards joinFrom
  by_cases ha : a.start = 0
  · by_cases hb : b.start = a.start + a.rows.length
    · exact absurd hb h
    · have hb' : b.start ≠ a.rows.length := by simpa [ha] using hb
      simp [joinFrom, hb']
  · simp [ha]

/-- **重排反例**：若两片本来按 `start = 0`、`next = a.rows.length` 排列，
重排后第一片 `b` 的 `start ≠ 0`，合片必须拒绝。 -/
theorem joinShards_reject_reordered (a b : ShardLayer)
    (_ha0 : a.start = 0) (hb : b.start = a.rows.length) (hne : a.rows ≠ []) :
    joinShards [b, a] = none := by
  have hlen : a.rows.length ≠ 0 := by
    intro hzero
    apply hne
    exact List.eq_nil_of_length_eq_zero hzero
  simp [joinShards, joinFrom, hb, hlen]

/-! ## 4. 具体锚点（小实例，`by decide` 直接算） -/

/-- 2 行、2 列、带残差位的分片模型：与 `tests/common/mod.rs::net(true)` 同一层。 -/
def demoShard : ShardLayer :=
  { rows :=
      [ { w := [.True, .True], b := .False, s := 1 }
      , { w := [.Unknown, .False], b := .True, s := 1 } ]
    cols := 2
    resid := true
    start := 0 }

/-- 1 行一片：合片拿回原层（具体读数，不是空定理）。 -/
theorem demo_split_join_one : joinShards (splitLayer 1 demoShard) = some demoShard := by
  decide

/-- 2 行一片（等于整层一片）：同样拿回原层。 -/
theorem demo_split_join_two : joinShards (splitLayer 2 demoShard) = some demoShard := by
  decide

/-- 分片模型与真实层的往返锚点：同一 2×2 夹具经 `toLayer` / `ofLayer` 原样拿回。 -/
theorem demo_shard_bridge : ofLayer (toLayer demoShard) true = some demoShard :=
  ofLayer_toLayer demoShard rfl

/-- 末行总数正确（`manifest.rows = 2`）：分片合片拿回原层。 -/
theorem demo_total_join :
    joinShardsTotal 2 (splitLayer 1 demoShard) = some demoShard := by
  decide

/-- 末行总数错误（清单写 3，实际 2 行）：合片必须拒绝。 -/
theorem demo_total_reject :
    joinShardsTotal 3 (splitLayer 1 demoShard) = none := by
  decide

/-- 与 `demoShard` 同一层的合并模型。 -/
def demoMergeLayer : RLayer :=
  { base :=
      { rows := 2, cols := 2
        w := [[.True, .True], [.Unknown, .False]]
        b := [.False, .True]
        s := [1, 1] }
    resid := true }

/-- 同一层自合并：三值投票幂等，结果逐字段等于原层（具体读数）。 -/
theorem demo_merge_self : mergeLayer demoMergeLayer demoMergeLayer = some demoMergeLayer := by
  rfl

end Refactor
end WSP
end TritFormal

-- @proof-triple positive: mergeTrit_comm
-- @proof-triple negative: mergeNet_reject_depth
-- @proof-triple hardened: mergeTrit_idem
