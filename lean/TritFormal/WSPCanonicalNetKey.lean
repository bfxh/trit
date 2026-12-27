import TritFormal.WSPCanonicalStateSearchRules
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers
import Init.Data.Rat.Basic
import Init.Data.Rat.Lemmas

namespace TritFormal
namespace WSP
namespace CanonicalKey

open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeChoice

/-! ## 1. 行主序权重键的单射性 -/

/-- 三值行编码单射。 -/
theorem map_toInt_inj : ∀ {a b : List Trit},
    a.map Trit.toInt = b.map Trit.toInt → a = b
  | [], [], _ => rfl
  | [], _ :: _, h => by simp at h
  | _ :: _, [], h => by simp at h
  | a :: as, b :: bs, h => by
      simp only [List.map_cons, List.cons.injEq] at h
      obtain ⟨ha, htail⟩ := h
      rw [Trit.toInt_inj a b ha, map_toInt_inj htail]

/-- 各行等长时，行长之和 = 行数 × 行长。 -/
theorem sum_map_length_eq_length_mul : ∀ (w : List (List Trit)) (c : Nat),
    (∀ r ∈ w, r.length = c) → (w.map List.length).sum = w.length * c
  | [], _, _ => by simp
  | r :: rs, c, h => by
      simp only [List.map_cons, List.sum_cons, List.length_cons]
      rw [h r (by simp),
        sum_map_length_eq_length_mul rs c (fun x hx => h x (by simp [hx]))]
      rw [Nat.succ_mul]
      omega

/-- `weightKey` 在“行数相同、每行等宽”的层上单射。 -/
theorem weightKey_inj_aux : ∀ (w1 w2 : List (List Trit)) (c : Nat),
    (∀ r ∈ w1, r.length = c) →
    (∀ r ∈ w2, r.length = c) →
    w1.length = w2.length →
    weightKey w1 = weightKey w2 → w1 = w2
  | [], w2, _, _, _, hlen, _ => by
      have hw2 : w2 = [] := List.eq_nil_of_length_eq_zero (by simpa using hlen.symm)
      subst hw2
      rfl
  | r1 :: rest1, w2, c, h1, h2, hlen, h => by
      cases w2 with
      | nil => simp at hlen
      | cons r2 rest2 =>
          simp only [weightKey] at h
          have hr1 : r1.length = c := h1 r1 (by simp)
          have hr2 : r2.length = c := h2 r2 (by simp)
          have hlenmap : (r1.map Trit.toInt).length = (r2.map Trit.toInt).length := by
            simp [hr1, hr2]
          obtain ⟨hr, hrest⟩ := List.append_inj h hlenmap
          have hw : r1 = r2 := map_toInt_inj hr
          subst hw
          have hlen_rest : rest1.length = rest2.length := by simpa using hlen
          have hrest_eq : rest1 = rest2 :=
            weightKey_inj_aux rest1 rest2 c
              (fun r hr => h1 r (by simp [hr]))
              (fun r hr => h2 r (by simp [hr]))
              hlen_rest hrest
          rw [hrest_eq]

/-! ## 2. 层键骨架的单射性 -/

/-- 形状合法的两层，`layerKey` 相等时 `rows` / `cols` / `w` / `b` 全部相等。
    `layerKey` 不含 `s`，所以这一条只覆盖骨架字段。 -/
theorem layerKey_inj_of_shaped {l1 l2 : Layer}
    (h1 : LayerShaped l1) (h2 : LayerShaped l2)
    (h : layerKey l1 = layerKey l2) :
    l1.rows = l2.rows ∧ l1.cols = l2.cols ∧ l1.w = l2.w ∧ l1.b = l2.b := by
  simp only [layerKey, List.cons.injEq] at h
  obtain ⟨hrowsI, hcolsI, hrest⟩ := h
  have hrows : l1.rows = l2.rows := by omega
  have hcols : l1.cols = l2.cols := by omega
  have hwlen1 : (weightKey l1.w).length = l1.rows * l1.cols := by
    rw [weightKey_length, sum_map_length_eq_length_mul l1.w l1.cols h1.2.2.1, h1.1]
  have hwlen2 : (weightKey l2.w).length = l2.rows * l2.cols := by
    rw [weightKey_length, sum_map_length_eq_length_mul l2.w l2.cols h2.2.2.1, h2.1]
  have hwlen : (weightKey l1.w).length = (weightKey l2.w).length := by
    rw [hwlen1, hwlen2, hrows, hcols]
  obtain ⟨hwk, hbmap⟩ := List.append_inj hrest hwlen
  refine ⟨hrows, hcols, ?_, map_toInt_inj hbmap⟩
  exact weightKey_inj_aux l1.w l2.w l1.cols h1.2.2.1
    (fun r hr => by rw [h2.2.2.1 r hr, ← hcols])
    (by rw [h1.1, h2.1, hrows]) hwk

/-! ## 3. scale 尾部与完整层键 -/

/-- 有理 scale 的 `(分子, 分母)` 编码。 -/
def scaleKey (q : Rat) : List Int := [q.num, q.den]

/-- 一串 scale 的拼接编码。 -/
def scaleKeys (s : List Rat) : List Int := s.flatMap scaleKey

theorem scaleKey_inj {q1 q2 : Rat} (h : scaleKey q1 = scaleKey q2) : q1 = q2 := by
  simp only [scaleKey, List.cons.injEq] at h
  obtain ⟨hnum, hden, -⟩ := h
  exact Rat.ext hnum (Int.ofNat.inj hden)

theorem scaleKey_ne_nil (q : Rat) : scaleKey q ≠ [] := by simp [scaleKey]

theorem scaleKeys_inj : ∀ (s1 s2 : List Rat), scaleKeys s1 = scaleKeys s2 → s1 = s2
  | [], [], _ => rfl
  | [], q :: qs, h => by
      have hq : scaleKey q = [] := by
        have hh := h
        simp [scaleKeys] at hh
        exact hh.1
      exact absurd hq (scaleKey_ne_nil q)
  | q :: qs, [], h => by
      have hq : scaleKey q = [] := by
        have hh := h
        simp [scaleKeys] at hh
        exact hh.1
      exact absurd hq (scaleKey_ne_nil q)
  | q1 :: qs1, q2 :: qs2, h => by
      simp only [scaleKeys, List.flatMap_cons] at h
      have hlen : (scaleKey q1).length = (scaleKey q2).length := by simp [scaleKey]
      obtain ⟨hq, htail⟩ := List.append_inj h hlen
      rw [scaleKey_inj hq, scaleKeys_inj qs1 qs2 htail]

theorem scaleKeys_length : ∀ s : List Rat, (scaleKeys s).length = 2 * s.length
  | [] => rfl
  | q :: qs => by
      simp only [scaleKeys, List.flatMap_cons, List.length_append, List.length_cons]
      change 2 + (scaleKeys qs).length = 2 * (qs.length + 1)
      rw [scaleKeys_length qs]
      omega

/-- 与 Rust `layer_key` 同序的完整层键：骨架后接 scale 的分子/分母。 -/
def fullLayerKey (l : Layer) : List Int := layerKey l ++ scaleKeys l.s

/-- 形状合法、且 `s` 与行数等长时，完整层键长度只由 `rows` / `cols` 决定。 -/
theorem layerKey_length_closed (l : Layer) (h : LayerShaped l) :
    (layerKey l).length = 2 + l.rows * l.cols + l.rows := by
  rw [layerKey_length, sum_map_length_eq_length_mul l.w l.cols h.2.2.1, h.1, h.2.1]

theorem fullLayerKey_length_closed (l : Layer) (h : LayerShaped l)
    (hs : l.s.length = l.rows) :
    (fullLayerKey l).length = 2 + l.rows * l.cols + 3 * l.rows := by
  rw [fullLayerKey, List.length_append, layerKey_length_closed l h, scaleKeys_length, hs]
  omega

/-- 形状合法且 `s` 与行数等长时，完整层键相等即整层相等。 -/
theorem fullLayerKey_inj_of_shaped {l1 l2 : Layer}
    (h1 : LayerShaped l1) (h2 : LayerShaped l2)
    (hs1 : l1.s.length = l1.rows) (hs2 : l2.s.length = l2.rows)
    (h : fullLayerKey l1 = fullLayerKey l2) : l1 = l2 := by
  have h0 := h
  simp only [fullLayerKey, layerKey, List.cons_append, List.cons.injEq] at h
  obtain ⟨hrowsI, hcolsI, -⟩ := h
  have hrows : l1.rows = l2.rows := by omega
  have hcols : l1.cols = l2.cols := by omega
  have hlen1 := layerKey_length_closed l1 h1
  have hlen2 := layerKey_length_closed l2 h2
  have hlen : (layerKey l1).length = (layerKey l2).length := by
    rw [hlen1, hlen2, hrows, hcols]
  change layerKey l1 ++ scaleKeys l1.s = layerKey l2 ++ scaleKeys l2.s at h0
  obtain ⟨hkey, hscale⟩ := List.append_inj h0 hlen
  obtain ⟨hr, hc, hw, hb⟩ := layerKey_inj_of_shaped h1 h2 hkey
  have hss : l1.s = l2.s := scaleKeys_inj l1.s l2.s hscale
  rcases l1 with ⟨r1, c1, w1, b1, s1⟩
  rcases l2 with ⟨r2, c2, w2, b2, s2⟩
  dsimp only at hr hc hw hb hss
  simp only [hr, hc, hw, hb, hss]

/-! ## 4. 整网键与单射性 -/

/-- 整网键：逐层完整层键的拼接，对应 Rust `net_key`。 -/
def netKey (L : List Layer) : List Int := concatKeys (L.map fullLayerKey)

theorem netKey_nil : netKey [] = [] := rfl

theorem netKey_cons (l : Layer) (ls : List Layer) :
    netKey (l :: ls) = fullLayerKey l ++ netKey ls := rfl

theorem fullLayerKey_ne_nil (l : Layer) : fullLayerKey l ≠ [] := by
  simp [fullLayerKey, layerKey]

/-- **整网键单射**：在形状合法的层栈上，`netKey` 相等即层栈相等。 -/
theorem netKey_inj_of_state_shaped : ∀ (L1 L2 : List Layer),
    StateShaped L1 → StateShaped L2 → netKey L1 = netKey L2 → L1 = L2
  | [], L2, _, _, h => by
      cases L2 with
      | nil => rfl
      | cons l ls =>
          have hne : netKey (l :: ls) ≠ [] := by
            simp [netKey_cons, fullLayerKey_ne_nil]
          exact absurd h.symm (by simpa [netKey_nil] using hne)
  | l1 :: ls1, L2, h1, h2, h => by
      cases L2 with
      | nil =>
          have hne : netKey (l1 :: ls1) ≠ [] := by
            simp [netKey_cons, fullLayerKey_ne_nil]
          exact absurd h (by simpa [netKey_nil] using hne)
      | cons l2 ls2 =>
          have h0 : fullLayerKey l1 ++ netKey ls1 = fullLayerKey l2 ++ netKey ls2 := by
            simpa [netKey_cons] using h
          have hhead := h0
          simp only [fullLayerKey, layerKey, List.append_assoc, List.cons_append,
            List.cons.injEq] at hhead
          obtain ⟨hrowsI, hcolsI, -⟩ := hhead
          have hrows : l1.rows = l2.rows := by omega
          have hcols : l1.cols = l2.cols := by omega
          have hsl1 : l1.s.length = l1.rows := (h1 l1 (by simp)).2.2.2
          have hsl2 : l2.s.length = l2.rows := (h2 l2 (by simp)).2.2.2
          have hlen1 := fullLayerKey_length_closed l1 (h1 l1 (by simp)) hsl1
          have hlen2 := fullLayerKey_length_closed l2 (h2 l2 (by simp)) hsl2
          have hlen : (fullLayerKey l1).length = (fullLayerKey l2).length := by
            rw [hlen1, hlen2, hrows, hcols]
          obtain ⟨hkey, htail⟩ := List.append_inj h0 hlen
          have hl : l1 = l2 := fullLayerKey_inj_of_shaped
            (h1 l1 (by simp)) (h2 l2 (by simp)) hsl1 hsl2 hkey
          subst hl
          have hls : ls1 = ls2 :=
            netKey_inj_of_state_shaped ls1 ls2
              (fun l hl => h1 l (by simp [hl]))
              (fun l hl => h2 l (by simp [hl])) htail
          rw [hls]

/-! ## 5. 逐块同尾拼接保持字典序 -/

/-- **逐块同尾拼接保持 `KeyLt`**：两块表逐位等长时，给每块尾部拼同一个 `tail`
    不改变整串拼接键的先后。这是把含 scale 尾的 `netKey` 与骨架键的序对上的
    块分解引理；逐位等长前提对应真实搜索里“每条候选层栈同位置形状相同”。 -/
theorem concatKeys_map_append_tail_lt_iff (tail : List Int) :
    ∀ (bs1 bs2 : List (List Int)),
      bs1.length = bs2.length →
      (∀ (i : Nat) (_hi : i < bs1.length),
        (bs1.getD i []).length = (bs2.getD i []).length) →
      (KeyLt (concatKeys (bs1.map (fun b => b ++ tail)))
             (concatKeys (bs2.map (fun b => b ++ tail))) ↔
       KeyLt (concatKeys bs1) (concatKeys bs2))
  | [], [], _, _ => by simp [concatKeys]
  | [], _ :: _, hlen, _ => by cases hlen
  | _ :: _, [], hlen, _ => by cases hlen
  | b1 :: bs1, b2 :: bs2, hlen, hlens => by
      have hlen0 : b1.length = b2.length := by
        simpa using hlens 0 (by simp)
      have hlenTail : bs1.length = bs2.length := by simpa using hlen
      have hlensTail : ∀ (i : Nat), i < bs1.length →
          (bs1.getD i []).length = (bs2.getD i []).length := by
        intro i hi
        simpa using hlens (i + 1) (by simp [hi])
      have ih := concatKeys_map_append_tail_lt_iff tail bs1 bs2 hlenTail hlensTail
      simp only [List.map_cons, concatKeys]
      rcases KeyLt.trichotomy (a := b1) (b := b2) hlen0 with hlt | heq | hgt
      · constructor
        · intro _
          exact KeyLt.append_of_length_eq hlt hlen0 _ _
        · intro _
          have hb : KeyLt (b1 ++ tail) (b2 ++ tail) :=
            KeyLt.append_of_length_eq hlt hlen0 tail tail
          exact KeyLt.append_of_length_eq hb (by simp [hlen0]) _ _
      · subst b2
        rw [List.append_assoc, List.append_assoc, KeyLt.append_same_left b1,
          KeyLt.append_same_left tail, KeyLt.append_same_left b1]
        exact ih
      · constructor
        · intro h
          have h' : KeyLt ((b2 ++ tail) ++
              concatKeys (List.map (fun b => b ++ tail) bs2))
              ((b1 ++ tail) ++
              concatKeys (List.map (fun b => b ++ tail) bs1)) := by
            simpa [List.append_assoc] using
              (KeyLt.append_of_length_eq hgt hlen0.symm
                (tail ++ concatKeys (List.map (fun b => b ++ tail) bs2))
                (tail ++ concatKeys (List.map (fun b => b ++ tail) bs1)))
          exact absurd h' (KeyLt.asymm h)
        · intro h
          have h' : KeyLt (b2 ++ concatKeys bs2) (b1 ++ concatKeys bs1) :=
            KeyLt.append_of_length_eq hgt hlen0.symm _ _
          exact absurd h' (KeyLt.asymm h)

/-- **同尾时 `netKey` 的逐块展开**：所有层的 `scaleKeys` 都等于同一个 `tail`
    时，整网键就是每层层键骨架后接 `tail` 的拼接。 -/
theorem netKey_eq_concatKeys_append_tail_of_uniform {L : List Layer} {tail : List Int}
    (h : ∀ l ∈ L, scaleKeys l.s = tail) :
    netKey L = concatKeys (L.map (fun l => layerKey l ++ tail)) := by
  unfold netKey
  congr 1
  exact List.map_congr_left (fun l hl => by rw [fullLayerKey, h l hl])

/-- **同尾整网键与骨架键的序等价**：两层栈逐位等长且每层 scale 尾相同，
    则 `netKey` 的严格序等价于层键骨架拼接的严格序。逐位等长由真实搜索的
    对齐不变量提供，这里把它留成显式前提。 -/
theorem netKey_lt_iff_skeleton_lt_of_uniform {L1 L2 : List Layer} {tail : List Int}
    (h1 : ∀ l ∈ L1, scaleKeys l.s = tail)
    (h2 : ∀ l ∈ L2, scaleKeys l.s = tail)
    (hlen : L1.length = L2.length)
    (hlenk : ∀ (i : Nat) (_hi : i < (L1.map layerKey).length),
      ((L1.map layerKey).getD i []).length =
      ((L2.map layerKey).getD i []).length) :
    KeyLt (netKey L1) (netKey L2) ↔
      KeyLt (concatKeys (L1.map layerKey)) (concatKeys (L2.map layerKey)) := by
  rw [netKey_eq_concatKeys_append_tail_of_uniform h1,
      netKey_eq_concatKeys_append_tail_of_uniform h2]
  have hmap1 : List.map (fun l : Layer => layerKey l ++ tail) L1 =
      List.map (fun b : List Int => b ++ tail) (L1.map layerKey) := by
    rw [List.map_map]; rfl
  have hmap2 : List.map (fun l : Layer => layerKey l ++ tail) L2 =
      List.map (fun b : List Int => b ++ tail) (L2.map layerKey) := by
    rw [List.map_map]; rfl
  rw [hmap1, hmap2]
  exact concatKeys_map_append_tail_lt_iff tail (L1.map layerKey) (L2.map layerKey)
    (by simpa using hlen) hlenk

/-- **真实路径的逐位块长前提已消掉**：同一形状合法层栈的两条固定深度路径，
    给每块拼同一个 `tail` 不改变整串键的 `KeyLt`。块长逐位相等由
    `layerBranches_blockLengths_getD` 提供，不再作为外部前提。 -/
theorem layerBranches_path_blocks_lt_iff {n : Nat} {L : List Layer}
    (hL : StateShaped L) {p q : List (List Int)}
    (hp : p ∈ pathsFrom layerBranches layerFinish n L)
    (hq : q ∈ pathsFrom layerBranches layerFinish n L) (tail : List Int) :
    KeyLt (concatKeys (p.map (fun b => b ++ tail)))
          (concatKeys (q.map (fun b => b ++ tail))) ↔
      KeyLt (concatKeys p) (concatKeys q) := by
  have hlenmap := layerBranches_blockLengths_eq_of_dims L L hL hL
    (StateDimsEq.refl L) p hp q hq
  have hlen : p.length = q.length := by
    have := congrArg List.length hlenmap
    simpa using this
  exact concatKeys_map_append_tail_lt_iff tail p q hlen
    (layerBranches_blockLengths_getD hL hp hq)

/-- **逐块尾版本**：两块表逐位等长、对应块的尾逐位相等时，整串
    `(骨架 ++ 尾)` 的 `KeyLt` 等价于骨架拼接的 `KeyLt`。这是把真实路径
    每块自己的 `scaleKeys` 尾接回骨架序的块分解引理。 -/
theorem concatKeys_map_pair_append_lt_iff :
    ∀ (tr1 tr2 : List (List Int × List Int)),
      tr1.length = tr2.length →
      (∀ (i : Nat) (_hi : i < tr1.length),
        ((tr1.getD i ([], [])).1).length =
        ((tr2.getD i ([], [])).1).length) →
      (∀ (i : Nat) (_hi : i < tr1.length),
        (tr1.getD i ([], [])).2 = (tr2.getD i ([], [])).2) →
      (KeyLt (concatKeys (tr1.map (fun p => p.1 ++ p.2)))
             (concatKeys (tr2.map (fun p => p.1 ++ p.2))) ↔
       KeyLt (concatKeys (tr1.map (fun p => p.1)))
             (concatKeys (tr2.map (fun p => p.1))))
  | [], [], _, _, _ => by simp [concatKeys]
  | [], _ :: _, hlen, _, _ => by cases hlen
  | _ :: _, [], hlen, _, _ => by cases hlen
  | (b1, t1) :: r1, (b2, t2) :: r2, hlen, hlenk, htail => by
      have hlen0 : b1.length = b2.length := by
        simpa using hlenk 0 (by simp)
      have htail0 : t1 = t2 := by
        simpa using htail 0 (by simp)
      have hlenTail : r1.length = r2.length := by simpa using hlen
      have hlenkTail : ∀ (i : Nat), i < r1.length →
          ((r1.getD i ([], [])).1).length =
          ((r2.getD i ([], [])).1).length := by
        intro i hi
        simpa using hlenk (i + 1) (by simp [hi])
      have htailTail : ∀ (i : Nat), i < r1.length →
          (r1.getD i ([], [])).2 = (r2.getD i ([], [])).2 := by
        intro i hi
        simpa using htail (i + 1) (by simp [hi])
      have ih := concatKeys_map_pair_append_lt_iff r1 r2 hlenTail hlenkTail htailTail
      simp only [List.map_cons, concatKeys]
      rcases KeyLt.trichotomy (a := b1) (b := b2) hlen0 with hlt | heq | hgt
      · constructor
        · intro _
          exact KeyLt.append_of_length_eq hlt hlen0 _ _
        · intro _
          have hb : KeyLt (b1 ++ t1) (b2 ++ t2) :=
            KeyLt.append_of_length_eq hlt hlen0 t1 t2
          exact KeyLt.append_of_length_eq hb (by simp [hlen0, htail0]) _ _
      · subst b2
        subst t2
        simpa only [List.append_assoc, KeyLt.append_same_left] using ih
      · constructor
        · intro h
          have h' : KeyLt ((b2 ++ t2) ++
              concatKeys (r2.map (fun p => p.1 ++ p.2)))
              ((b1 ++ t1) ++
              concatKeys (r1.map (fun p => p.1 ++ p.2))) := by
            simpa [List.append_assoc] using
              (KeyLt.append_of_length_eq hgt hlen0.symm
                (t2 ++ concatKeys (r2.map (fun p => p.1 ++ p.2)))
                (t1 ++ concatKeys (r1.map (fun p => p.1 ++ p.2))))
          exact absurd h' (KeyLt.asymm h)
        · intro h
          have h' : KeyLt (b2 ++ concatKeys (r2.map (fun p => p.1)))
              (b1 ++ concatKeys (r1.map (fun p => p.1))) :=
            KeyLt.append_of_length_eq hgt hlen0.symm _ _
          exact absurd h' (KeyLt.asymm h)

theorem getD_map_fst_length (p : List (List Int × List Int)) (i : Nat) :
    (p.map (fun b => b.1.length)).getD i 0 =
      ((p.getD i ([], [])).1).length := by
  rw [List.getD_eq_getElem?_getD, List.getD_eq_getElem?_getD]
  cases h : p[i]? with
  | none => simp [List.getElem?_map, h]
  | some b => simp [List.getElem?_map, h]

theorem getD_map_snd (p : List (List Int × List Int)) (i : Nat) :
    (p.map (fun b => b.2)).getD i [] = (p.getD i ([], [])).2 := by
  rw [List.getD_eq_getElem?_getD, List.getD_eq_getElem?_getD]
  cases h : p[i]? with
  | none => simp [List.getElem?_map, h]
  | some b => simp [List.getElem?_map, h]

/-- **完整路径序 = 骨架路径序**：只要两条携带 `(骨架, 尾)` 的路径逐位块长
    相等、逐位尾相等，`(骨架 ++ 尾)` 的整串字典序就等价于骨架拼接的字典序。
    这正是 `fullPathsFrom layerFullBranches layerFinishFull` 的路径所用接口。 -/
theorem layerFullPaths_lt_iff {p q : List (List Int × List Int)}
    (hlenk : p.map (fun b => b.1.length) = q.map (fun b => b.1.length))
    (htail : p.map (fun b => b.2) = q.map (fun b => b.2)) :
    KeyLt (concatKeys (p.map (fun b => b.1 ++ b.2)))
          (concatKeys (q.map (fun b => b.1 ++ b.2))) ↔
      KeyLt (concatKeys (p.map (fun b => b.1)))
            (concatKeys (q.map (fun b => b.1))) := by
  have hlen : p.length = q.length := by
    have := congrArg List.length hlenk
    simpa using this
  refine concatKeys_map_pair_append_lt_iff p q hlen ?_ ?_
  · intro i _hi
    have := congrArg (fun xs => xs.getD i 0) hlenk
    rwa [getD_map_fst_length p i, getD_map_fst_length q i] at this
  · intro i _hi
    have := congrArg (fun xs => xs.getD i []) htail
    rwa [getD_map_snd p i, getD_map_snd q i] at this

/-- **真实完整路径的序已闭合**：形状合法、每层 scale 均匀的同一层栈，两条
    固定深度完整路径的 `(骨架 ++ 尾)` 整串序等价于骨架序。块长由
    `layerBranches_blockLengths_getD` 提供，尾相等由
    `layerFullPaths_tail_eq_of_dims_uniform` 提供，不再作为外部前提。 -/
theorem layerFullPaths_lt_iff_of_uniform {n : Nat} {L : List Layer} {q : Rat}
    (hL : StateShaped L) (hU : StateUniformScale q L)
    {p r : List (List Int × List Int)}
    (hp : p ∈ fullPathsFrom layerFullBranches layerFinishFull n L)
    (hr : r ∈ fullPathsFrom layerFullBranches layerFinishFull n L) :
    KeyLt (concatKeys (p.map (fun b => b.1 ++ b.2)))
          (concatKeys (r.map (fun b => b.1 ++ b.2))) ↔
      KeyLt (concatKeys (p.map (fun b => b.1)))
            (concatKeys (r.map (fun b => b.1))) := by
  have hblock : p.map (fun b => b.1.length) = r.map (fun b => b.1.length) := by
    have := layerBranches_blockLengths_eq_of_dims L L hL hL (StateDimsEq.refl L)
      (p.map (fun b => b.1)) (mem_pathsFrom_of_mem_fullPathsFrom hp)
      (r.map (fun b => b.1)) (mem_pathsFrom_of_mem_fullPathsFrom hr)
    change p.map (List.length ∘ fun b => b.1) =
      r.map (List.length ∘ fun b => b.1)
    simpa [List.map_map] using this
  exact layerFullPaths_lt_iff hblock
    (layerFullPaths_tail_eq_of_dims_uniform (n := n) (q := q)
      L L (StateDimsEq.refl L) hU hU p hp r hr)

/-- **`normalize_rules` 的 scale 归一后无需再假设均匀 scale**：任意形状合法的
    层栈逐层 `unitScaleLayer` 后，`layerFullPaths_lt_iff_of_uniform` 自动适用。 -/
theorem layerFullPaths_lt_iff_unitScale {n : Nat} {L : List Layer}
    (hL : StateShaped L)
    {p r : List (List Int × List Int)}
    (hp : p ∈ fullPathsFrom layerFullBranches layerFinishFull n
      (L.map unitScaleLayer))
    (hr : r ∈ fullPathsFrom layerFullBranches layerFinishFull n
      (L.map unitScaleLayer)) :
    KeyLt (concatKeys (p.map (fun b => b.1 ++ b.2)))
          (concatKeys (r.map (fun b => b.1 ++ b.2))) ↔
      KeyLt (concatKeys (p.map (fun b => b.1)))
            (concatKeys (r.map (fun b => b.1))) :=
  layerFullPaths_lt_iff_of_uniform (stateShaped_unitScale hL)
    (stateUniformScale_unitScale L) hp hr

/-- 空层栈的骨架键。 -/
theorem skeletonKey_nil : concatKeys (([].map layerKey) : List (List Int)) = [] := rfl

/-- 路径模型里的 `layerTail` 与 `scaleKeys` 完全一致。 -/
theorem layerTail_eq_scaleKeys (l : Layer) : layerTail l = scaleKeys l.s := by
  unfold layerTail scaleKeys
  induction l.s with
  | nil => rfl
  | cons q qs ih =>
      simp [scaleKey, List.flatMap_cons, ih]

/-! ## 6. 接回 `search`：`netKey` 去重与有界预算 -/

/-- **`net_key` 去重不改变过滤搜索的最小键**：在真实层栈上，把 Rust `net_key`
    当作兄弟去重的键，去重后的 `keyMin?` 与去重前相同。形状不变量由
    `layerBranches_child_shaped` 沿搜索树保持，`netKey_inj_of_state_shaped`
    提供键相等 ⇒ 状态相等。 -/
theorem layerBranches_dedup_min_eq {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    keyMin? ((dedupPathsFrom layerBranches netKey layerFinish n L).map concatKeys)
      = keyMin? ((layerPathsFrom layerBranches layerFinish n L).map concatKeys) := by
  exact keyMin?_dedupPaths_eq_layerPaths_of_injective_inv
    (Inv := StateShaped)
    (fun t ht c hc => layerBranches_child_shaped ht hc)
    (fun t ht t' ht' h => netKey_inj_of_state_shaped t t' ht ht' h)
    hshape (live_layerBranches n L hlen hshape)

/-- **有界 `walk` 返回的最小键 = 过滤搜索的最小键**：扫描/节点预算足够时，
    `keyCostTree` 上的 `walk` 返回值与 `layerBranches` 去重过滤搜索同最小键。 -/
theorem layerBranches_walk_min {nodes scans n : Nat} {L : List Layer}
    {ks : List (List Int)}
    (hwalk : BudgetPair.walk nodes scans
      [keyCostTree [] layerBranches netKey layerFinish n L] = some ks)
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    keyMin? ks = keyMin? ((layerPathsFrom layerBranches layerFinish n L).map concatKeys) := by
  rw [walk_keyCostTree_keys layerBranches netKey layerFinish hwalk,
    layerBranches_dedup_min_eq hlen hshape]

/-- **端到端有界精确性**：预算足够时，`keyCostTree` 上 `walk` 返回的最小键
    等于全候选路径（`pathsFrom`，即逐层所有 signed permutation 的全枚举）的
    最小键。这把 Rust `search` 的“过滤 + 去重 + 预算截断”与 `brute_force`
    的 oracle 接在同一个 `keyMin?` 上。 -/
theorem layerBranches_walk_min_all {nodes scans n : Nat} {L : List Layer}
    {ks : List (List Int)}
    (hwalk : BudgetPair.walk nodes scans
      [keyCostTree [] layerBranches netKey layerFinish n L] = some ks)
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    keyMin? ks = keyMin? ((pathsFrom layerBranches layerFinish n L).map concatKeys) := by
  rw [layerBranches_walk_min hwalk hlen hshape, layerBranches_min_eq hlen hshape]

end CanonicalKey
end WSP
end TritFormal





-- @proof-triple positive: sum_map_length_eq_length_mul
-- @proof-triple negative: scaleKey_ne_nil
-- @proof-triple hardened: layerBranches_walk_min_all
