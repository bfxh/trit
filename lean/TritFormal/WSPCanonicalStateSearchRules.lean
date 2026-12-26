/-
trit-formal / WSPCanonicalStateSearchRules.lean

归一层规则表与行键排序续篇：`normalizeRuleListRows` 与结构规则表的整栈
`StateUniformScale` / 前缀统一、`firstNonzero` / `rowKey` 与行键全序、行键排序的
相邻判定、整行取反表 `negateRows`、按层生成的结构规则表及其允许形状。
-/

import TritFormal.WSPCanonicalStateSearchShaped

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StateSearch

open CanonicalKey
open GaugeChoice
open GaugePrefilter
open GaugeCandidate
open GaugeRuleNet
open GaugeDsl
def normalizeRuleListRows (struct : Nat → List GaugeRule) :
    List Nat → Nat → List GaugeRule
  | [], _ => []
  | [rows], k => [scaleRulesUpTo k rows]
  | rows :: rows1 :: rest, k =>
      [scaleRulesUpTo k rows] ++ struct k ++
        normalizeRuleListRows struct (rows1 :: rest) (k + 1)

/-- 把首层单独 scale 成 1 仍保持整栈形状。 -/
theorem stateShaped_unitScaleAt_head (pre restL : List Layer) (l x : Layer) :
    StateShaped (pre ++ l :: x :: restL) →
    StateShaped (pre ++ unitScaleLayer l :: x :: restL) := by
  intro h y hy
  rcases List.mem_append.mp hy with hy | hy
  · exact h y (by simp [hy])
  · simp only [List.mem_cons] at hy
    rcases hy with rfl | rfl | hy
    · exact unitScaleLayer_shaped l (h l (by simp))
    · exact h y (by simp)
    · exact h y (by simp [hy])

theorem normalizeRuleListRows_prefixUniform
    (struct : Nat → List GaugeRule)
    (hstruct : ∀ k r, r ∈ struct k →
      r = GaugeRule.swapAdjacent k ∨
      (∃ row, r = GaugeRule.swapAdjacentRow k row) ∨
      (∃ row, r = GaugeRule.negateRow k row)) :
    ∀ (rowsList : List Nat) (L : List Layer) (pre : List Layer) (k : Nat),
      rowsList = L.map (fun l => l.rows) →
      pre.length = k →
      PrefixUniform 1 (pre ++ L) k →
      StateShaped (pre ++ L) →
      PrefixUniform 1
        (applyRules (normalizeRuleListRows struct rowsList k)
          (⟨pre ++ L⟩ : Net)).layers
        (k + L.length) := by
  intro rowsList
  induction rowsList with
  | nil =>
      intro L pre k hrows hlen hpre hstate
      cases L with
      | nil =>
          simpa [normalizeRuleListRows, applyRules] using hpre
      | cons l rest =>
          simp at hrows
  | cons rows rest ih =>
      cases rest with
      | nil =>
          intro L pre k hrows hlen hpre hstate
          cases L with
          | nil => simp at hrows
          | cons l restL =>
              cases restL with
              | nil =>
                  simp only [List.map_cons, List.map_nil,
                    List.cons.injEq, and_true] at hrows
                  subst rows
                  have hlshape : l.s.length = l.rows :=
                    (hstate l (by simp)).2.2.2
                  have hscale := scaleRulesUpTo_apply_prefix pre [] l l.rows
                  rw [hlen] at hscale
                  change PrefixUniform 1
                    ((scaleRulesUpTo k l.rows).apply
                      (⟨pre ++ [l]⟩ : Net)).layers (k + 1)
                  rw [hscale]
                  have hpre' : PrefixUniform 1
                      (pre ++ [setScalesOneLayer l l.rows]) pre.length :=
                    (prefixUniform_append_cons pre [] (setScalesOneLayer l l.rows)).2
                      ((prefixUniform_append_cons pre [] l).1
                        (by simpa [← hlen] using hpre))
                  have := prefixUniform_succ_of_append pre []
                    (setScalesOneLayer l l.rows) hpre'
                    (setScalesOneLayer_uniform l hlshape)
                  simpa [hlen] using this
              | cons l1 restL => simp at hrows
      | cons rows1 rest =>
          have mainCase : ∀ (l x : Layer) (restL pre : List Layer) (k : Nat),
              rows :: rows1 :: rest = (l :: x :: restL).map (fun l => l.rows) →
              pre.length = k →
              PrefixUniform 1 (pre ++ l :: x :: restL) k →
              StateShaped (pre ++ l :: x :: restL) →
              PrefixUniform 1
                (applyRules (normalizeRuleListRows struct (rows :: rows1 :: rest) k)
                  (⟨pre ++ l :: x :: restL⟩ : Net)).layers
                (k + (l :: x :: restL).length) := by
            intro l x restL pre k hrows hlen hpre hstate
            rw [List.map_cons, List.map_cons] at hrows
            injection hrows with hrow hrowsTail
            injection hrowsTail with hrow1 hrowsRest
            let n0 : Net := ⟨pre ++ l :: x :: restL⟩
            let n2 : Net :=
              applyRules (struct k) ((scaleRulesUpTo k l.rows).apply n0)
            have hlshape : l.s.length = l.rows :=
              (hstate l (by simp)).2.2.2
            have hpre0 : PrefixUniform 1
                (pre ++ l :: x :: restL) pre.length := by
              simpa [← hlen] using hpre
            have hstructAt : ∀ r ∈ struct k,
                r = GaugeRule.swapAdjacent pre.length ∨
                (∃ row, r = GaugeRule.swapAdjacentRow pre.length row) ∨
                (∃ row, r = GaugeRule.negateRow pre.length row) := by
              intro r hr
              simpa [hlen] using hstruct k r hr
            have hblock : PrefixUniform 1 n2.layers (k + 1) := by
              have hb := scaleThenStructural_prefixUniform pre restL l x
                (struct k) hpre0 hlshape hstructAt
              simpa [n2, n0, hlen] using hb
            have hstateScale : StateShaped
                (pre ++ unitScaleLayer l :: x :: restL) :=
              stateShaped_unitScaleAt_head pre restL l x hstate
            have hscaleEq : (scaleRulesUpTo k l.rows).apply n0 =
                (⟨pre ++ unitScaleLayer l :: x :: restL⟩ : Net) := by
              have hb := scaleRulesUpTo_eq_unitScale pre (x :: restL) l hlshape
              simpa [n0, hlen] using hb
            have hstate2 : StateShaped n2.layers := by
              have hb := structuralRules_shaped pre restL
                (unitScaleLayer l) x (struct k) hstateScale hstructAt
              simpa [n2, hscaleEq] using hb
            have hlen2 : n2.layers.length =
                (pre ++ l :: x :: restL).length := by
              change (applyRules (struct k)
                ((scaleRulesUpTo k l.rows).apply n0)).layers.length =
                  (pre ++ l :: x :: restL).length
              rw [applyRules_layers_length, GaugeRule.apply_layers_length]
            let pre' : List Layer := n2.layers.take (k + 1)
            let suf : List Layer := n2.layers.drop (k + 1)
            have htake : pre' ++ suf = n2.layers := by
              simp [pre', suf]
            have hge : k + 1 ≤ n2.layers.length := by
              rw [hlen2]
              simp [hlen]
            have hpreLen : pre'.length = k + 1 := by
              simp only [pre', List.length_take]
              exact Nat.min_eq_left hge
            have hpreSuf : PrefixUniform 1 (pre' ++ suf) (k + 1) := by
              rw [htake]
              exact hblock
            have hstateSuf : StateShaped (pre' ++ suf) := by
              rw [htake]
              exact hstate2
            have hmapN2 : n2.layers.map (fun y => y.rows) =
                pre.map (fun y => y.rows) ++
                  l.rows :: x.rows :: restL.map (fun y => y.rows) := by
              change (applyRules (struct k)
                ((scaleRulesUpTo k l.rows).apply n0)).layers.map
                  (fun y => y.rows) = _
              rw [applyRules_rows, GaugeRule.apply_rows]
              simp [n0]
            have hdropMap : suf.map (fun y => y.rows) =
                (n2.layers.map (fun y => y.rows)).drop (k + 1) := by
              rw [List.map_drop]
            have hdrop : (n2.layers.map (fun y => y.rows)).drop (k + 1) =
                x.rows :: restL.map (fun y => y.rows) := by
              rw [hmapN2, List.drop_append]
              have hpreMapLen : (pre.map (fun y => y.rows)).length = k := by
                simp [hlen]
              rw [List.drop_eq_nil_of_le (by omega)]
              simp [hpreMapLen]
            have hrowsSuf : rows1 :: rest = suf.map (fun y => y.rows) := by
              rw [hdropMap, hdrop, ← hrow1, ← hrowsRest]
            have ihs := ih suf pre' (k + 1) hrowsSuf hpreLen hpreSuf hstateSuf
            have hsufLen : suf.length = (x :: restL).length := by
              simp only [suf, List.length_drop]
              rw [hlen2]
              simp [hlen]
              omega
            have harith : (k + 1) + suf.length =
                k + (l :: x :: restL).length := by
              rw [hsufLen]
              simp
              omega
            change PrefixUniform 1
              (applyRules
                ([scaleRulesUpTo k rows] ++ struct k ++
                  normalizeRuleListRows struct (rows1 :: rest) (k + 1)) n0).layers
              (k + (l :: x :: restL).length)
            have hstep : applyRules
                ([scaleRulesUpTo k rows] ++ struct k ++
                  normalizeRuleListRows struct (rows1 :: rest) (k + 1)) n0 =
                applyRules (normalizeRuleListRows struct (rows1 :: rest) (k + 1)) n2 := by
              rw [applyRules_append, applyRules_append, hrow]
              rfl
            rw [hstep]
            have hrecN2 : PrefixUniform 1
                (applyRules (normalizeRuleListRows struct (rows1 :: rest) (k + 1))
                  n2).layers ((k + 1) + suf.length) := by
              simpa [n2, n0, htake] using ihs
            simpa [harith] using hrecN2
          intro L pre k hrows hlen hpre hstate
          cases L with
          | nil => simp at hrows
          | cons l restL =>
              cases restL with
              | nil => simp at hrows
              | cons _ _ =>
                  exact mainCase l _ _ pre k hrows hlen hpre hstate

/-- 全前缀均匀就是整栈均匀。 -/
theorem prefixUniform_full {q : Rat} {L : List Layer}
    (h : StateUniformScale q L) : PrefixUniform q L L.length := by
  intro l hl
  exact h l (by simpa using hl)

/-- 整栈均匀也可写成全前缀均匀。 -/
theorem stateUniformScale_prefixUniform_full {q : Rat} {L : List Layer}
    (h : PrefixUniform q L L.length) : StateUniformScale q L := by
  intro l hl
  exact h l (by simpa using hl)

/-- 任意形状良好的层表，经任意逐层结构规则表归一后，所有 scale 都是 1。 -/
theorem normalizeRuleListRows_stateUniform
    (struct : Nat → List GaugeRule)
    (hstruct : ∀ k r, r ∈ struct k →
      r = GaugeRule.swapAdjacent k ∨
      (∃ row, r = GaugeRule.swapAdjacentRow k row) ∨
      (∃ row, r = GaugeRule.negateRow k row))
    (L : List Layer) (hstate : StateShaped L) :
    StateUniformScale 1
      (applyRules
        (normalizeRuleListRows struct (L.map (fun l => l.rows)) 0)
        (⟨L⟩ : Net)).layers := by
  apply stateUniformScale_prefixUniform_full
  have h0 : PrefixUniform 1 ([] ++ L) 0 := by simp [PrefixUniform]
  have h := normalizeRuleListRows_prefixUniform struct hstruct
    (L.map (fun l => l.rows)) L [] 0 rfl rfl h0 hstate
  rw [applyRules_layers_length]
  simpa using h

def firstNonzero (l : Layer) (row : Nat) : Option Trit :=
  ((l.w.getD row []) ++ [l.b.getD row .Unknown]).find?
    (fun t => match t with | .Unknown => false | _ => true)

/-- 一行的规范排序键：权重逐位转整数，末尾拼偏置；对应 Rust `row_key`。
    越界行按空权重与 `Unknown` 偏置处理，调用方应带 `row < l.rows`。 -/
def rowKey (l : Layer) (row : Nat) : List Int :=
  (l.w.getD row []).map Trit.toInt ++ [(l.b.getD row .Unknown).toInt]

theorem rowKey_length (l : Layer) (row : Nat) :
    (rowKey l row).length = (l.w.getD row []).length + 1 := by
  simp [rowKey]

/-- 形状良好且行号在界内时，行键长度恰为 `cols + 1`。 -/
theorem rowKey_length_eq (l : Layer) (row : Nat) (hr : row < l.rows)
    (hw : l.w.length = l.rows)
    (hrow : ∀ r ∈ l.w, r.length = l.cols) :
    (rowKey l row).length = l.cols + 1 := by
  rw [rowKey_length]
  have hlen : row < l.w.length := by omega
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hlen]
  simp [hrow (l.w[row]) (List.getElem_mem hlen)]

/-- 行键的字典序非严格序，对应 Rust `Vec<i8>` 的 `<=`（lexicographic）。

直接按列表结构定义，避免核心 `List.le_trans` / `List.le_total` 带来的
`Classical.choice`。 -/
def RowKeyLe : List Int → List Int → Prop
  | [], _ => True
  | _ :: _, [] => False
  | a :: as, b :: bs => a < b ∨ (a = b ∧ RowKeyLe as bs)

/-- 可执行的行键比较器，直接按列表结构递归，保持 choice-free。 -/
def rowKeyLeBool : List Int → List Int → Bool
  | [], _ => true
  | _ :: _, [] => false
  | a :: as, b :: bs =>
      decide (a < b) || (decide (a = b) && rowKeyLeBool as bs)

theorem rowKeyLeBool_eq_true_iff : ∀ (a b : List Int),
    rowKeyLeBool a b = true ↔ RowKeyLe a b
  | [], _ => by simp [rowKeyLeBool, RowKeyLe]
  | _ :: _, [] => by simp [rowKeyLeBool, RowKeyLe]
  | a :: as, b :: bs => by
      simp [rowKeyLeBool, RowKeyLe, rowKeyLeBool_eq_true_iff as bs]

theorem rowKeyLe_refl : ∀ a : List Int, RowKeyLe a a
  | [] => trivial
  | _ :: as => Or.inr ⟨rfl, rowKeyLe_refl as⟩

theorem rowKeyLe_trans : ∀ {a b c : List Int},
    RowKeyLe a b → RowKeyLe b c → RowKeyLe a c
  | [], _, _, _, _ => trivial
  | _ :: _, [], _, h, _ => by simp [RowKeyLe] at h
  | _ :: _, _ :: _, [], _, h => by simp [RowKeyLe] at h
  | a :: as, b :: bs, c :: cs, hab, hbc => by
      rcases hab with h | ⟨rfl, h⟩
      · rcases hbc with h' | ⟨rfl, _⟩
        · exact Or.inl (Int.lt_trans h h')
        · exact Or.inl h
      · rcases hbc with h' | ⟨rfl, h'⟩
        · exact Or.inl h'
        · exact Or.inr ⟨rfl, rowKeyLe_trans h h'⟩

theorem rowKeyLe_total : ∀ a b : List Int, RowKeyLe a b ∨ RowKeyLe b a
  | [], _ => Or.inl trivial
  | _ :: _, [] => Or.inr trivial
  | a :: as, b :: bs => by
      by_cases h : a < b
      · exact Or.inl (Or.inl h)
      · by_cases he : a = b
        · subst b
          rcases rowKeyLe_total as bs with h' | h'
          · exact Or.inl (Or.inr ⟨rfl, h'⟩)
          · exact Or.inr (Or.inr ⟨rfl, h'⟩)
        · exact Or.inr (Or.inl (by omega))

/-- 行键字典序反对称：双向非降意味着两个键相等。 -/
theorem rowKeyLe_antisymm : ∀ {a b : List Int},
    RowKeyLe a b → RowKeyLe b a → a = b
  | [], [], _, _ => rfl
  | [], _ :: _, _, hba => by simp [RowKeyLe] at hba
  | _ :: _, [], hab, _ => by simp [RowKeyLe] at hab
  | a :: as, b :: bs, hab, hba => by
      rcases hab with hlt | ⟨rfl, hle⟩
      · rcases hba with hlt' | ⟨_, _⟩ <;> omega
      · rcases hba with hlt' | ⟨_, hle'⟩
        · omega
        · exact congrArg (List.cons a) (rowKeyLe_antisymm hle hle')

/-- 隐藏层行键按非降序排列；这是 normalize 的行序规范形目标。

用 `List.range l.rows` 上的逐对序表达，强于相邻序，便于把
`mergeSort` 的 `Pairwise` 正确性直接接上。 -/
def SortedRowKeys (l : Layer) : Prop :=
  List.Pairwise (fun i j => RowKeyLe (rowKey l i) (rowKey l j))
    (List.range l.rows)

/-- `SortedRowKeys` 与“相邻行键非降”等价；后者正是 Rust oracle 测试的形状。 -/
theorem sortedRowKeys_iff_adjacent (l : Layer) :
    SortedRowKeys l ↔
      ∀ r, r + 1 < l.rows → RowKeyLe (rowKey l r) (rowKey l (r + 1)) := by
  constructor
  · intro h r hr
    rw [SortedRowKeys] at h
    have hrel := (List.pairwise_iff_getElem.mp h) r (r + 1)
      (by simpa [List.length_range] using (by omega : r < l.rows))
      (by simpa [List.length_range] using (by omega : r + 1 < l.rows))
      (by omega)
    simpa [List.getElem_range] using hrel
  · intro h
    rw [SortedRowKeys]
    apply List.pairwise_iff_getElem.mpr
    intro i j hi hj hij
    have hi' : i < l.rows := by simpa using hi
    have hj' : j < l.rows := by simpa using hj
    have hchain : ∀ d j, j = i + d → j < l.rows →
        RowKeyLe (rowKey l i) (rowKey l j) := by
      intro d
      induction d with
      | zero =>
          intro j hj _
          subst j
          simpa using rowKeyLe_refl (rowKey l i)
      | succ d ih =>
          intro j hj hjlt
          have hprev : RowKeyLe (rowKey l i) (rowKey l (i + d)) :=
            ih (i + d) rfl (by omega)
          have hadj : RowKeyLe (rowKey l (i + d)) (rowKey l (i + d + 1)) :=
            h (i + d) (by omega)
          rw [show j = i + d + 1 by omega]
          exact rowKeyLe_trans hprev hadj
    have hres := hchain (j - i) j (by omega) hj'
    simpa [List.getElem_range] using hres

/-- 需要整行取反的行号表：首个非零为 `False` 的行。 -/
def negateRows (l : Layer) : List Nat :=
  (List.range l.rows).filter (fun row =>
    match firstNonzero l row with
    | some .False => true
    | _ => false)

/-- 当前层的取反规则表。 -/
def negateRulesFor (l : Layer) (k : Nat) : List GaugeRule :=
  (negateRows l).map (fun row => GaugeRule.negateRow k row)

theorem negateRulesFor_mem (l : Layer) (k : Nat) {r : GaugeRule}
    (hr : r ∈ negateRulesFor l k) :
    ∃ row, r = GaugeRule.negateRow k row := by
  unfold negateRulesFor at hr
  rcases List.mem_map.mp hr with ⟨row, _hrow, rfl⟩
  exact ⟨row, rfl⟩

/-- Rust 结构规则表的形状：先逐行取反，再做一串相邻行换位。 -/
def structuralRulesFor (l : Layer) (k : Nat) (swaps : List Nat) : List GaugeRule :=
  negateRulesFor l k ++ swaps.map (fun row => GaugeRule.swapAdjacentRow k row)

theorem structuralRulesFor_allowed (l : Layer) (k : Nat) (swaps : List Nat) :
    ∀ r ∈ structuralRulesFor l k swaps,
      r = GaugeRule.swapAdjacent k ∨
      (∃ row, r = GaugeRule.swapAdjacentRow k row) ∨
      (∃ row, r = GaugeRule.negateRow k row) := by
  intro r hr
  unfold structuralRulesFor at hr
  rcases List.mem_append.mp hr with hr | hr
  · exact Or.inr (Or.inr (negateRulesFor_mem l k hr))
  · rcases List.mem_map.mp hr with ⟨row, _hrow, rfl⟩
    exact Or.inr (Or.inl ⟨row, rfl⟩)

/-- 按层表逐层取结构规则表；`swaps k` 是该层冒泡排序产生的相邻换位序列。 -/
def structuralRuleTable (layers : List Layer) (swaps : Nat → List Nat) :
    Nat → List GaugeRule :=
  fun k =>
    (layers[k]?).elim [] (fun l => structuralRulesFor l k (swaps k))

theorem structuralRuleTable_allowed (layers : List Layer) (swaps : Nat → List Nat) :
    ∀ k r, r ∈ structuralRuleTable layers swaps k →
      r = GaugeRule.swapAdjacent k ∨
      (∃ row, r = GaugeRule.swapAdjacentRow k row) ∨
      (∃ row, r = GaugeRule.negateRow k row) := by
  intro k r hr
  unfold structuralRuleTable at hr
  cases h : layers[k]? with
  | none => simp [h] at hr
  | some l =>
      simp [h] at hr
      exact structuralRulesFor_allowed l k _ r hr

/-- Rust 形状（取反 + 任意相邻换位序列）的结构规则表满足递归归一前提。 -/
theorem normalizeRuleListRows_stateUniform_rustShape
    (L : List Layer) (swaps : Nat → List Nat) (hstate : StateShaped L) :
    StateUniformScale 1
      (applyRules
        (normalizeRuleListRows (structuralRuleTable L swaps)
          (L.map (fun l => l.rows)) 0)
        (⟨L⟩ : Net)).layers :=
  normalizeRuleListRows_stateUniform (structuralRuleTable L swaps)
    (structuralRuleTable_allowed L swaps) L hstate


/-- 反例锚点：空层栈生成不出任何结构规则。 -/
private theorem empty_structuralRuleTable_not_mem :
    ¬ (GaugeRule.negateRow 0 0 ∈ structuralRuleTable [] (fun _ => []) 0) := by
  simp [structuralRuleTable]

-- @proof-triple positive: normalizeRuleListRows_stateUniform
-- @proof-triple negative: empty_structuralRuleTable_not_mem
-- @proof-triple hardened: rowKeyLeBool_eq_true_iff

end StateSearch
end GaugeSearch
end WSP
end TritFormal

