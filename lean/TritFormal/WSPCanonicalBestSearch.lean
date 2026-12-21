import TritFormal.WSPCanonicalStatePath
import TritFormal.WSPCanonicalSearch
import TritFormal.WSPCanonicalNormalizeSearch
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace BestSearch

open TritFormal.WSP
open TritFormal.WSP.CanonicalKey
open TritFormal.WSP.GaugeChoice
open TritFormal.WSP.GaugeRuleSafe
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeSearch.SearchTree
open TritFormal.WSP.GaugeSearch.NetZipper
open TritFormal.WSP.GaugeSearch.NormalizeSearch
open TritFormal.WSP.GaugeSearch.StateSearch

/-- incumbent 合并：`a` 是较早访问的分支，`b` 是较晚的候选；只有 `b` 的键严格
更小时才替换 `a`，相等保留 `a`。这对应 Rust `if key < best_key`。 -/
def mergeBest {σ : Type} (a b : Option (List Int × σ)) : Option (List Int × σ) :=
  match b with
  | none => a
  | some (bk, bv) =>
      match a with
      | none => some (bk, bv)
      | some (ak, av) => if keyLtBool bk ak then some (bk, bv) else some (ak, av)

/-- 对一组已经算好键的分支做 incumbent 折叠；`foldr` 让较早分支在并列时胜出。 -/
def foldBest {σ : Type} (bs : List (List Int × σ)) : Option (List Int × σ) :=
  bs.foldr (fun b acc => mergeBest (some b) acc) none

theorem foldBest_cons {σ : Type} (b : List Int × σ) (bs : List (List Int × σ)) :
    foldBest (b :: bs) = mergeBest (some b) (foldBest bs) := rfl

/-- `mergeBest` 的结合律：左偏的严格更小替换在任意括号下一致。 -/
theorem mergeBest_assoc {σ : Type} (a b c : Option (List Int × σ)) :
    mergeBest (mergeBest a b) c = mergeBest a (mergeBest b c) := by
  cases a with
  | none => cases b <;> cases c <;> simp [mergeBest] <;> (split <;> rfl)
  | some qa =>
      cases b with
      | none => cases c <;> simp [mergeBest]
      | some qb =>
          cases c with
          | none =>
              by_cases h : keyLtBool qb.1 qa.1 = true <;>
                simp [mergeBest, h]
          | some qc =>
              simp only [mergeBest]
              by_cases hab : keyLtBool qb.1 qa.1 = true
              · by_cases hbc : keyLtBool qc.1 qb.1 = true
                · by_cases hac : keyLtBool qc.1 qa.1 = true
                  · simp [hab, hbc, hac]
                  · exfalso
                    have hba : KeyLt qb.1 qa.1 :=
                      (keyLtBool_eq_true_iff _ _).mp hab
                    have hcb : KeyLt qc.1 qb.1 :=
                      (keyLtBool_eq_true_iff _ _).mp hbc
                    exact hac ((keyLtBool_eq_true_iff _ _).mpr (KeyLt.trans hcb hba))
                · simp [hab, hbc]
              · by_cases hbcT : keyLtBool qc.1 qb.1 = true
                · by_cases hac : keyLtBool qc.1 qa.1 = true
                  · simp [hab, hbcT, hac]
                  · simp [hab, hbcT, hac]
                · by_cases hac : keyLtBool qc.1 qa.1 = true
                  · exfalso
                    have hca : KeyLt qc.1 qa.1 :=
                      (keyLtBool_eq_true_iff _ _).mp hac
                    have hbna : ¬ KeyLt qb.1 qa.1 := by
                      intro h
                      exact hab ((keyLtBool_eq_true_iff _ _).mpr h)
                    have hcnb : ¬ KeyLt qc.1 qb.1 := by
                      intro h
                      exact hbcT ((keyLtBool_eq_true_iff _ _).mpr h)
                    rcases KeyLt.trichotomy_total qc.1 qb.1 with hlt | heq | hgt
                    · exact hcnb hlt
                    · rw [heq] at hca
                      exact hbna hca
                    · exact hbna (KeyLt.trans hgt hca)
                  · simp [hab, hbcT, hac]

theorem foldr_mergeBest {σ : Type}
    (bs : List (List Int × σ)) (acc : Option (List Int × σ)) :
    bs.foldr (fun b a => mergeBest (some b) a) acc =
      mergeBest (bs.foldr (fun b a => mergeBest (some b) a) none) acc := by
  induction bs with
  | nil =>
      cases acc with
      | none => rfl
      | some b => simp [mergeBest]
  | cons b bs ih =>
      rw [List.foldr_cons, List.foldr_cons, ih]
      exact (mergeBest_assoc (some b)
        (bs.foldr (fun b a => mergeBest (some b) a) none) acc).symm

theorem foldBest_append {σ : Type} (xs ys : List (List Int × σ)) :
    foldBest (xs ++ ys) = mergeBest (foldBest xs) (foldBest ys) := by
  simp only [foldBest, List.foldr_append]
  exact foldr_mergeBest xs (ys.foldr (fun b a => mergeBest (some b) a) none)

/-- `chooseFirstMinState?` 在单键路径表上退化为一次 incumbent 合并。 -/
theorem chooseFirstMinState?_singleton_cons {σ : Type} (b : List Int × σ)
    (ps : List (List (List Int) × σ)) :
    (chooseFirstMinState? (([b.1], b.2) :: ps)).map
        (fun q => (concatKeys q.1, q.2)) =
      mergeBest (some b)
        ((chooseFirstMinState? ps).map (fun q => (concatKeys q.1, q.2))) := by
  cases h : chooseFirstMinState? ps with
  | none =>
      simp [chooseFirstMinState?, h, mergeBest, concatKeys]
  | some best =>
      by_cases hp : keyLtBool (concatKeys best.1) b.1 = true
      · simp [chooseFirstMinState?, h, mergeBest, concatKeys, hp]
      · simp [chooseFirstMinState?, h, mergeBest, concatKeys, hp]

/-- **incumbent 折叠 = first-min 选择**：对已经带键的分支表，`foldBest` 选出的
正是 `chooseFirstMinState?` 在单键路径表上选出的键与状态。 -/
theorem foldBest_eq_chooseFirstMin {σ : Type} (bs : List (List Int × σ)) :
    foldBest bs =
      (chooseFirstMinState? (bs.map (fun b => ([b.1], b.2)))).map
        (fun q => (concatKeys q.1, q.2)) := by
  induction bs with
  | nil => rfl
  | cons b bs ih =>
      change mergeBest (some b) (foldBest bs) =
        (chooseFirstMinState? (([b.1], b.2) ::
          bs.map (fun b => ([b.1], b.2)))).map
          (fun q => (concatKeys q.1, q.2))
      rw [ih]
      exact (chooseFirstMinState?_singleton_cons b _).symm

/-- incumbent 折叠返回的键就是分支键表的 `keyMin?`。 -/
theorem foldBest_key_eq_keyMin {σ : Type} (bs : List (List Int × σ)) :
    (foldBest bs).map (fun q => q.1) = keyMin? (bs.map (fun b => b.1)) := by
  rw [foldBest_eq_chooseFirstMin]
  simp only [Option.map_map, Function.comp_def]
  rw [chooseFirstMinState?_key]
  congr 1
  simp [concatKeys]

/-- 同一前缀拼到两个键左侧，严格序不变。 -/
theorem keyLtBool_append_same_left (pre a b : List Int) :
    keyLtBool (pre ++ a) (pre ++ b) = keyLtBool a b := by
  by_cases h : keyLtBool a b = true
  · have hk : KeyLt a b := (keyLtBool_eq_true_iff _ _).mp h
    have hk' : KeyLt (pre ++ a) (pre ++ b) := (KeyLt.append_same_left pre).mpr hk
    simp [h, (keyLtBool_eq_true_iff _ _).mpr hk']
  · have hk : ¬ KeyLt a b := fun hh => h ((keyLtBool_eq_true_iff _ _).mpr hh)
    have hk' : ¬ KeyLt (pre ++ a) (pre ++ b) :=
      fun hh => hk ((KeyLt.append_same_left pre).mp hh)
    have hb : keyLtBool (pre ++ a) (pre ++ b) = false := by
      cases hh : keyLtBool (pre ++ a) (pre ++ b)
      · rfl
      · exact absurd ((keyLtBool_eq_true_iff _ _).mp hh) hk'
    simp [h, hb]

/-- incumbent 折叠与“给每个分支键加同一前缀”交换。 -/
theorem foldBest_map_prefix {σ : Type} (pre : List Int)
    (bs : List (List Int × σ)) :
    (foldBest bs).map (fun b => (pre ++ b.1, b.2)) =
      foldBest (bs.map (fun b => (pre ++ b.1, b.2))) := by
  induction bs with
  | nil => rfl
  | cons b bs ih =>
      simp only [List.map_cons, foldBest_cons]
      rw [← ih]
      cases h : foldBest bs with
      | none => simp [mergeBest]
      | some c =>
          by_cases hlt : keyLtBool c.1 b.1 = true
          · simp [mergeBest, hlt, keyLtBool_append_same_left]
          · simp [mergeBest, hlt, keyLtBool_append_same_left]

/-- 先对每个分支做 incumbent 折叠，再整体折叠，等于把所有子分支摊平后整体折叠。 -/
theorem foldBest_filterMap_foldBest_map {σ α : Type} (xs : List α)
    (f : α → List (List Int × σ)) (pre : α → List Int) :
    foldBest (xs.filterMap (fun x =>
        (foldBest (f x)).map (fun b => (pre x ++ b.1, b.2)))) =
      foldBest (xs.flatMap (fun x =>
        (f x).map (fun b => (pre x ++ b.1, b.2)))) := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
      simp only [List.filterMap_cons, List.flatMap_cons]
      cases h : foldBest (f x) with
      | none =>
          have hmap : foldBest ((f x).map (fun b => (pre x ++ b.1, b.2))) = none := by
            rw [← foldBest_map_prefix, h]
            rfl
          simp [hmap, foldBest_append, ih, mergeBest]
          split <;> assumption
      | some b =>
          have hmap : foldBest ((f x).map (fun b => (pre x ++ b.1, b.2)))
              = some (pre x ++ b.1, b.2) := by
            rw [← foldBest_map_prefix, h]
            rfl
          simp [hmap, foldBest_cons, foldBest_append, ih]


/-- `foldBest` 只有在分支表为空时返回 `none`。 -/
theorem foldBest_eq_none_iff {σ : Type} (bs : List (List Int × σ)) :
    foldBest bs = none ↔ bs = [] := by
  induction bs with
  | nil => simp [foldBest]
  | cons b bs ih =>
      change mergeBest (some b) (foldBest bs) = none ↔ (b :: bs) = []
      cases hrec : foldBest bs with
      | none =>
          simp [mergeBest]
      | some r =>
          constructor
          · intro h
            by_cases hc : keyLtBool r.1 b.1 = true
            · simp [mergeBest, hc] at h
            · simp [mergeBest, hc] at h
          · intro h
            simp at h

/-- incumbent 折叠返回的分支一定来自原表。 -/
theorem foldBest_mem {σ : Type} {bs : List (List Int × σ)} {q : List Int × σ}
    (h : foldBest bs = some q) : q ∈ bs := by
  induction bs with
  | nil => simp [foldBest] at h
  | cons b bs ih =>
      change mergeBest (some b) (foldBest bs) = some q at h
      cases hrec : foldBest bs with
      | none =>
          simp [mergeBest, hrec] at h
          subst q
          exact List.mem_cons_self
      | some r =>
          by_cases hlt : keyLtBool r.1 b.1 = true
          · simp [mergeBest, hrec, hlt] at h
            subst q
            exact List.mem_cons_of_mem b (ih hrec)
          · simp [mergeBest, hrec, hlt] at h
            subst q
            exact List.mem_cons_self

/-- incumbent 折叠返回的键是分支键表的下界。 -/
theorem foldBest_key_lowerBound {σ : Type} {bs : List (List Int × σ)}
    {k : List Int} {v : σ} (h : foldBest bs = some (k, v)) :
    ∀ b ∈ bs, ¬ KeyLt b.1 k := by
  induction bs generalizing k v with
  | nil => simp [foldBest] at h
  | cons b bs ih =>
      rcases b with ⟨bk, bv⟩
      change mergeBest (some (bk, bv)) (foldBest bs) = some (k, v) at h
      cases hrec : foldBest bs with
      | none =>
          have hbs : bs = [] := (foldBest_eq_none_iff bs).mp hrec
          subst bs
          simp [mergeBest, hrec] at h
          rcases h with ⟨hk, hv⟩
          subst k
          subst v
          intro x hx
          rcases List.mem_cons.mp hx with rfl | hx
          · exact fun h => KeyLt.asymm h h
          · simp at hx
      | some r =>
          rcases r with ⟨rk, rv⟩
          by_cases hlt : keyLtBool rk bk = true
          · simp [mergeBest, hrec, hlt] at h
            rcases h with ⟨hk, hv⟩
            subst k
            subst v
            have hrb : KeyLt rk bk := (keyLtBool_eq_true_iff _ _).mp hlt
            intro x hx
            rcases List.mem_cons.mp hx with rfl | hx
            · exact fun h => KeyLt.asymm h hrb
            · exact ih hrec x hx
          · simp [mergeBest, hrec, hlt] at h
            rcases h with ⟨hk, hv⟩
            subst k
            subst v
            have hrb : ¬ KeyLt rk bk := by
              intro hk
              exact hlt ((keyLtBool_eq_true_iff _ _).mpr hk)
            intro x hx
            rcases List.mem_cons.mp hx with rfl | hx
            · exact fun h => KeyLt.asymm h h
            · have hxr := ih hrec x hx
              intro hxb
              rcases KeyLt.trichotomy_total bk rk with hbr | hbeq | hbr
              · exact hxr (KeyLt.trans hxb hbr)
              · rw [hbeq] at hxb
                exact hxr hxb
              · exact hrb hbr

/-- `chooseFirstMinState?` 选中的整键是原路径表的下界。 -/
theorem chooseFirstMinState?_key_isLowerBound {σ : Type}
    {ps : List (List (List Int) × σ)} {q : List (List Int) × σ}
    (h : chooseFirstMinState? ps = some q) :
    ∀ r ∈ ps, ¬ KeyLt (concatKeys r.1) (concatKeys q.1) := by
  have hkey := chooseFirstMinState?_key ps
  rw [h] at hkey
  have hm : keyMin? (ps.map (fun r => concatKeys r.1)) = some (concatKeys q.1) := by
    simpa using hkey.symm
  intro r hr
  exact keyMin?_isLowerBound hm (concatKeys r.1)
    (List.mem_map_of_mem (f := fun r => concatKeys r.1) hr)

/-- 同一个前缀拼到键表每一项左侧，`keyMin?` 与拼接可交换。 -/
theorem keyMin?_map_append_same_left (pre : List Int) (xs : List (List Int)) :
    keyMin? (xs.map (fun x => pre ++ x)) =
      (keyMin? xs).map (fun m => pre ++ m) := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
      simp only [List.map_cons, keyMin?]
      rw [ih]
      cases hmin : keyMin? xs with
      | none => rfl
      | some m =>
          by_cases hlt : keyLtBool x m = true
          · have hlt' : keyLtBool (pre ++ x) (pre ++ m) = true := by
              rw [keyLtBool_eq_true_iff] at hlt ⊢
              exact (KeyLt.append_same_left pre).mpr hlt
            simp [hlt, hlt']
          · have hlt' : keyLtBool (pre ++ x) (pre ++ m) = false := by
              by_cases h : keyLtBool (pre ++ x) (pre ++ m) = true
              · have hk : KeyLt (pre ++ x) (pre ++ m) :=
                  (keyLtBool_eq_true_iff _ _).mp h
                have hx : KeyLt x m := (KeyLt.append_same_left pre).mp hk
                exact absurd ((keyLtBool_eq_true_iff _ _).mpr hx) hlt
              · simpa using h
            simp [hlt, hlt']

/-- 若每个分支的键表都为空，则各分支 `keyMin?` 的 `filterMap` 为空。 -/
theorem filterMap_keyMin_eq_nil_of_all_nil {α : Type} (xs : List α)
    (f : α → List (List Int)) (hf : ∀ x ∈ xs, f x = []) :
    xs.filterMap (fun x => keyMin? (f x)) = [] := by
  apply List.filterMap_eq_nil_iff.mpr
  intro x hx
  rw [hf x hx]
  rfl

/-- **`keyMin?` 越过 `flatMap`**：整张扁平键表的最小值，等于各分支键表最小值
再取最小；`filterMap` 只保留非空分支。 -/
theorem keyMin?_flatMap_eq_filterMap {α : Type} (xs : List α)
    (f : α → List (List Int)) :
    keyMin? (xs.flatMap f) =
      keyMin? (xs.filterMap (fun x => keyMin? (f x))) := by
  by_cases hnil : xs.flatMap f = []
  · have hf : ∀ x ∈ xs, f x = [] := by
      intro x hx
      by_cases hfx : f x = []
      · exact hfx
      · exfalso
        obtain ⟨k, hk⟩ := List.exists_mem_of_ne_nil (f x) hfx
        have hkflat : k ∈ xs.flatMap f := List.mem_flatMap.mpr ⟨x, hx, hk⟩
        simp [hnil] at hkflat
    have hmins : xs.filterMap (fun x => keyMin? (f x)) = [] :=
      filterMap_keyMin_eq_nil_of_all_nil xs f hf
    have h1 : keyMin? (xs.flatMap f) = none :=
      (keyMin?_eq_none_iff (xs.flatMap f)).mpr hnil
    have h2 : keyMin? (xs.filterMap (fun x => keyMin? (f x))) = none :=
      (keyMin?_eq_none_iff _).mpr hmins
    rw [h1, h2]
  · obtain ⟨m, hm⟩ := keyMin?_some_of_ne_nil hnil
    have hm_mem : m ∈ xs.flatMap f := keyMin?_mem hm
    have hm_lb : ∀ k ∈ xs.flatMap f, ¬ KeyLt k m := keyMin?_isLowerBound hm
    have hm_mins : m ∈ xs.filterMap (fun x => keyMin? (f x)) := by
      rcases List.mem_flatMap.mp hm_mem with ⟨x, hx, hk⟩
      have hfne : f x ≠ [] := by
        intro h
        simp [h] at hk
      obtain ⟨c, hc⟩ := keyMin?_some_of_ne_nil hfne
      have hc_mem : c ∈ f x := keyMin?_mem hc
      have hc_flat : c ∈ xs.flatMap f := List.mem_flatMap.mpr ⟨x, hx, hc_mem⟩
      have hmc : ¬ KeyLt c m := hm_lb c hc_flat
      have hcm : ¬ KeyLt m c := keyMin?_isLowerBound hc m hk
      have h_eq : c = m := by
        rcases KeyLt.trichotomy_total c m with hlt | heq | hgt
        · exact absurd hlt hmc
        · exact heq
        · exact absurd hgt hcm
      rw [← h_eq]
      exact List.mem_filterMap.mpr ⟨x, hx, hc⟩
    have hm_lb_mins : ∀ c ∈ xs.filterMap (fun x => keyMin? (f x)), ¬ KeyLt c m := by
      intro c hc
      rcases List.mem_filterMap.mp hc with ⟨x, hx, hcdef⟩
      exact hm_lb c (List.mem_flatMap.mpr ⟨x, hx, keyMin?_mem hcdef⟩)
    have hmin_mins : keyMin? (xs.filterMap (fun x => keyMin? (f x))) = some m :=
      keyMin?_eq_some_of_mem_isLowerBound hm_mins hm_lb_mins
    rw [hm, hmin_mins]

/-- 状态路径键表前拼一个层键后，`keyMin?` 可提到 `Option.map` 外。 -/
theorem keyMin?_map_prepend_concat {σ : Type} (pre : List Int)
    (ps : List (List (List Int) × σ)) :
    keyMin? (ps.map (fun q => pre ++ concatKeys q.1)) =
      Option.map (fun m => pre ++ m) (keyMin? (ps.map (fun q => concatKeys q.1))) := by
  change keyMin? (List.map ((fun m => pre ++ m) ∘ (fun q => concatKeys q.1)) ps) = _
  rw [← List.map_map]
  exact keyMin?_map_append_same_left pre _

/-- **可执行 `searchBest`**：逐层 incumbent 深度优先搜索。叶子返回 `finish s`；
内部节点对每个候选先递归，再把本层分支键 `c.1` 拼到子搜索最小键前，用
`foldBest` 只保留严格更小的 incumbent。这正是 Rust `search` 的
`best` / `best_key` 更新骨架（尚未含两条早退、`seen` 去重与 `stats`）。 -/
def searchBest {σ : Type} (step : σ → List (List Int × σ)) (finish : σ → List Int) :
    Nat → σ → Option (List Int × σ)
  | 0, s => some (finish s, s)
  | n + 1, s =>
      foldBest ((step s).filterMap (fun c =>
        (searchBest step finish n c.2).map (fun b => (c.1 ++ b.1, b.2))))

/-- 与 `statePathsFrom` 同一条遍历，但路径键直接拼成扁平 `List Int`，与
`searchBest` 返回的键表示一致。 -/
def flatStatePathsFrom {σ : Type} (step : σ → List (List Int × σ))
    (finish : σ → List Int) : Nat → σ → List (List Int × σ)
  | 0, s => [(finish s, s)]
  | n + 1, s =>
      (step s).flatMap (fun c =>
        (flatStatePathsFrom step finish n c.2).map (fun q => (c.1 ++ q.1, q.2)))

/-- **`searchBest` 是扁平状态路径表上的 incumbent 折叠**：逐层递归、分支内先取
最小、再在本层合并，正好等于把所有叶子路径摊平后做一次 `foldBest`。这把
`searchBest` 返回的“具体状态”固定为整张扁平路径表上的 first-min 状态。 -/
theorem searchBest_eq_foldBest_flat {σ : Type} (step : σ → List (List Int × σ))
    (finish : σ → List Int) (n : Nat) (s : σ) :
    searchBest step finish n s = foldBest (flatStatePathsFrom step finish n s) := by
  induction n generalizing s with
  | zero => simp [searchBest, flatStatePathsFrom, foldBest, mergeBest]
  | succ n ih =>
      simp only [searchBest, flatStatePathsFrom, ih]
      rw [foldBest_filterMap_foldBest_map]

/-- **`searchBest` 的键正确性**：逐层 incumbent 搜索返回的键，就是全部状态路径
整键表的最小值。证明对深度归纳；`keyMin?_flatMap_eq_filterMap` 把整棵子树的
最小键拆成各分支最小键，`keyMin?_map_append_same_left` 把层键前缀提到 `keyMin?`
外。 -/
theorem searchBest_key_eq_keyMin {σ : Type} (step : σ → List (List Int × σ))
    (finish : σ → List Int) (n : Nat) (s : σ) :
    (searchBest step finish n s).map (fun q => q.1) =
      keyMin? ((statePathsFrom step finish n s).map (fun q => concatKeys q.1)) := by
  induction n generalizing s with
  | zero =>
      simp [searchBest, statePathsFrom, keyMin?, concatKeys]
  | succ n ih =>
      simp only [searchBest, foldBest_key_eq_keyMin, List.map_filterMap,
        Option.map_map, Function.comp_def, statePathsFrom,
        List.map_flatMap, List.map_map, concatKeys,
        keyMin?_flatMap_eq_filterMap, keyMin?_map_prepend_concat,
        ← ih]

/-- 扁平路径表就是分层路径表逐项 `concatKeys`：路径表示不同，最终键与状态相同。 -/
theorem flatStatePathsFrom_eq_map_concat {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int) (n : Nat) (s : σ) :
    flatStatePathsFrom step finish n s =
      (statePathsFrom step finish n s).map (fun q => (concatKeys q.1, q.2)) := by
  induction n generalizing s with
  | zero => simp [flatStatePathsFrom, statePathsFrom, concatKeys]
  | succ n ih =>
      simp only [flatStatePathsFrom, statePathsFrom, List.map_flatMap, List.map_map,
        Function.comp_def, ih, concatKeys]

/-- **`searchBest` 返回的状态 = 全状态路径表上的 first-min 状态**：在扁平键表示下，
逐层 incumbent 搜索与一次性 `foldBest` 完全一致。 -/
theorem searchBest_eq_foldBest_statePaths {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int) (n : Nat) (s : σ) :
    searchBest step finish n s =
      foldBest ((statePathsFrom step finish n s).map
        (fun q => (concatKeys q.1, q.2))) := by
  rw [searchBest_eq_foldBest_flat, flatStatePathsFrom_eq_map_concat]

/-- `searchBest` 返回的具体状态一定来自一条完整状态路径。 -/
theorem searchBest_mem_statePaths {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int) (n : Nat) (s : σ)
    {q : List Int × σ} (h : searchBest step finish n s = some q) :
    ∃ p ∈ statePathsFrom step finish n s, q = (concatKeys p.1, p.2) := by
  rw [searchBest_eq_foldBest_statePaths] at h
  have hm := foldBest_mem h
  rcases List.mem_map.mp hm with ⟨p, hp, hpq⟩
  exact ⟨p, hp, hpq.symm⟩

/-- `foldBest` 在扁平路径表上选中的状态，等于 `chooseFirstMinState?` 在分层路径表
上选中的状态：两者比较的都是 `concatKeys`，遍历顺序也相同。 -/
theorem foldBest_state_eq_chooseFirstMin_statePaths {σ : Type}
    (ps : List (List (List Int) × σ)) :
    (foldBest (ps.map (fun q => (concatKeys q.1, q.2)))).map (fun q => q.2) =
      (chooseFirstMinState? ps).map (fun q => q.2) := by
  induction ps with
  | nil => rfl
  | cons q qs ih =>
      simp only [List.map_cons, foldBest_cons, chooseFirstMinState?]
      cases qs with
      | nil => simp [foldBest, chooseFirstMinState?, mergeBest]
      | cons r rs =>
          have hne : (r :: rs) ≠ [] := by simp
          have hcqs : (chooseFirstMinState? (r :: rs)).isSome :=
            chooseFirstMinState?_isSome hne
          cases hcf : foldBest (List.map (fun q => (concatKeys q.1, q.2)) (r :: rs)) with
          | none =>
              exfalso
              have hnil : (r :: rs).map (fun q => (concatKeys q.1, q.2)) = [] :=
                (foldBest_eq_none_iff _).mp hcf
              simp at hnil
          | some cf =>
              cases hcq : chooseFirstMinState? (r :: rs) with
              | none => simp [hcq] at hcqs
              | some cq =>
                  have hstate : cf.2 = cq.2 := by
                    have h := ih
                    rw [hcf, hcq] at h
                    simpa using h
                  have hkey : cf.1 = concatKeys cq.1 := by
                    have hkcf := foldBest_key_eq_keyMin
                      ((r :: rs).map (fun q => (concatKeys q.1, q.2)))
                    have hkcq := chooseFirstMinState?_key (r :: rs)
                    rw [hcf] at hkcf
                    rw [hcq] at hkcq
                    simp only [Option.map] at hkcf hkcq
                    have hsome : some cf.1 = some (concatKeys cq.1) := by
                      rw [hkcf, hkcq]
                      congr 1
                      simp
                    simpa using hsome
                  by_cases hlt : keyLtBool (concatKeys cq.1) (concatKeys q.1) = true <;>
                    simp [mergeBest, hkey, hstate, hlt]

/-- **`searchBest` 返回的状态 = 全状态路径表上的 first-min 状态**。这把此前只
覆盖“键”的结论提升到具体状态；路径键仍用扁平 `List Int` 表示。 -/
theorem searchBest_state_eq_chooseFirstMin_statePaths {σ : Type}
    (step : σ → List (List Int × σ)) (finish : σ → List Int) (n : Nat) (s : σ)
    {q : List Int × σ} (h : searchBest step finish n s = some q) :
    (chooseFirstMinState? (statePathsFrom step finish n s)).map (fun p => p.2) =
      some q.2 := by
  rw [searchBest_eq_foldBest_statePaths] at h
  have hstate := foldBest_state_eq_chooseFirstMin_statePaths
    (statePathsFrom step finish n s)
  rw [h] at hstate
  simpa using hstate.symm

/-- **单层 incumbent 搜索 = 带层下界剪枝的 `visit`**：把同一层候选键表铺成
`ofKeys` 右倾树，层下界 `lb` 保证 `visit` 的早退不会错过更小键；从空 incumbent
出发，`visit` 返回的正是 `keyMin?`。 -/
theorem visit_ofKeys_eq_keyMin {lb k : List Int} {ks : List (List Int)}
    (h : IsLayerLowerBound (k :: ks) lb) :
    visit (ofKeys lb k ks) none = keyMin? (k :: ks) := by
  have hs : Sound (ofKeys lb k ks) := sound_ofKeys h
  have hb := visit_sound (ofKeys lb k ks) none [] (by simp [BestSound]) hs
  have hleaves : leaves (ofKeys lb k ks) = k :: ks := leaves_ofKeys lb k ks
  cases hvis : visit (ofKeys lb k ks) none with
  | none =>
      simp [BestSound, hleaves, hvis] at hb
  | some b =>
      have hsound : BestSound (some b) (k :: ks) := by
        simpa [BestSound, hleaves, hvis] using hb
      rcases hsound with ⟨hmem, hlb⟩
      have hmin := keyMin?_eq_some_of_mem_isLowerBound hmem hlb
      simp [hmin]

/-- 单层 incumbent 折叠选出的键，等于带层下界剪枝的 `visit` 的返回值。 -/
theorem foldBest_key_eq_visit_ofKeys {σ : Type} (b : List Int × σ)
    (rest : List (List Int × σ)) (lb : List Int)
    (h : IsLayerLowerBound (b.1 :: rest.map (fun q => q.1)) lb) :
    (foldBest (b :: rest)).map (fun q => q.1) =
      visit (ofKeys lb b.1 (rest.map (fun q => q.1))) none := by
  rw [foldBest_key_eq_keyMin]
  exact (visit_ofKeys_eq_keyMin h).symm

/-- **`searchBest` 落到真实 `normalizeNet` 输出的键**：在栈形输入上，逐层 incumbent
搜索的键等于 `normalizeNet` 后 first-min 选中网的 `netKey`。这把可执行搜索键与
规范化、zipper first-min 选网接在同一条结论上；具体状态由
`searchBest_normalizeNet_state_eq_selected` 补上。 -/
theorem searchBest_normalizeNet_key_eq_selected (L : List Layer)
    (hL : 1 ≤ L.length) (hstack : StackShaped L) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      (searchBest layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)).map
          (fun r => r.1) = some (netKey (q.2.1 ++ q.2.2)) := by
  obtain ⟨q, hsel, hkey, _hskel, _hlen⟩ :=
    normalizeNet_zipper_chooseFirstMin_full_and_skeleton_min L hL hstack
  refine ⟨q, hsel, ?_⟩
  rw [searchBest_key_eq_keyMin]
  exact hkey.symm

/-- **搜索状态落到逐层 kept 的 zipper first-min**：在形状合法、至少一层时，
`searchBest` 返回的 `(pre, cur)` 状态，与 `choices_at_min_layer_key` 过滤后
first-min 选中的状态相同。这把此前只覆盖键的 zipper 选择提升到具体状态。 -/
theorem searchBest_zipper_state_eq_stateLayerPaths (L : List Layer)
    (hL : 1 ≤ L.length) (hshape : StateShaped L)
    {q : List Int × (List Layer × List Layer)}
    (h : searchBest layerZipperStep layerZipperFinish (L.length - 1) ([], L) = some q) :
    ∃ qf : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)) = some qf ∧ q.2 = qf.2 := by
  have hfull := searchBest_state_eq_chooseFirstMin_statePaths
    layerZipperStep layerZipperFinish (L.length - 1) ([], L) h
  have heq := zipper_chooseFirstMin_stateLayerPaths_state_eq (L := L) hL hshape
  rw [← heq] at hfull
  cases hqf : chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
      (L.length - 1) ([], L)) with
  | none => simp [hqf] at hfull
  | some qf => exact ⟨qf, rfl, by simpa [hqf] using hfull.symm⟩

/-- **`searchBest` 落到真实 `normalizeNet` 输出的具体状态**：在栈形输入上，
`searchBest` 返回的键与 `(pre, cur)` 状态，正好是 `normalizeNet` 后逐层 kept
first-min 选中网的 `netKey` 与状态。这把 `searchBest_normalizeNet_key_eq_selected`
从“键”提升到“键 + 状态”。 -/
theorem searchBest_normalizeNet_state_eq_selected (L : List Layer)
    (hL : 1 ≤ L.length) (hstack : StackShaped L) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers)) = some q ∧
      searchBest layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers) =
          some (netKey (q.2.1 ++ q.2.2), q.2) := by
  obtain ⟨q0, hsel0, hkey0⟩ :=
    searchBest_normalizeNet_key_eq_selected L hL hstack
  have hlen : 1 ≤ (normalizeNet L).layers.length := by
    rw [normalizeNet_layers L hstack, normalizeLayers_length]
    exact hL
  have hshape : StateShaped (normalizeNet L).layers :=
    stackShaped_stateShaped _ (normalizeNet_layers_stackShaped L hstack)
  cases hsearch : searchBest layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers) with
  | none => simp [hsearch] at hkey0
  | some r =>
      have hr1 : r.1 = netKey (q0.2.1 ++ q0.2.2) := by
        simpa [hsearch] using hkey0
      obtain ⟨qf, hself, hstate⟩ :=
        searchBest_zipper_state_eq_stateLayerPaths (L := (normalizeNet L).layers)
          hlen hshape hsearch
      have hq : qf = q0 := by
        rw [hsel0] at hself
        exact (Option.some.inj hself).symm
      subst hq
      refine ⟨qf, hself, ?_⟩
      have hr : r = (netKey (qf.2.1 ++ qf.2.2), qf.2) := by
        rcases r with ⟨rk, rv⟩
        simp only at hr1 hstate ⊢
        rw [hr1, hstate]
      rw [hr]

/-- **有界 `walk` 的最小键 = `searchBest` 的键**：当节点/扫描预算覆盖过滤
    搜索树时，`walk` 返回键表的最小键就是 `searchBest` 选中的键。这把
    `keyCostTree` 的预算成功契约与 `searchBest` 的具体选中结果接在同一个
    `keyMin?` 上。 -/
theorem layerBranches_walk_searchBest_key {nodes scans n : Nat} {L : List Layer}
    {ks : List (List Int)}
    (hwalk : TritFormal.WSP.BudgetPair.walk nodes scans
      [keyCostTree [] layerBranches netKey layerFinish n L] = some ks)
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    keyMin? ks = (searchBest layerBranches layerFinish n L).map (fun q => q.1) := by
  rw [layerBranches_walk_min_all hwalk hlen hshape]
  have hpaths : (statePathsFrom layerBranches layerFinish n L).map
      (fun q => concatKeys q.1)
        = (pathsFrom layerBranches layerFinish n L).map concatKeys := by
    rw [← statePathsFrom_keys]
    simp only [List.map_map, Function.comp_def]
  rw [← hpaths]
  exact (searchBest_key_eq_keyMin layerBranches layerFinish n L).symm

end BestSearch
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: foldBest_eq_none_iff
-- @proof-triple negative: searchBest_normalizeNet_state_eq_selected
-- @proof-triple hardened: filterMap_keyMin_eq_nil_of_all_nil
