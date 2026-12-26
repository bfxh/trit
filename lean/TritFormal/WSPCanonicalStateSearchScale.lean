/-
trit-formal / WSPCanonicalStateSearchScale.lean

具体层表状态的 scale/归一与结构规则续篇：`layerBranches`、`layerTail`、整层
scale 统一的 `LayerUniformScale` / `StateUniformScale`、逐行 `setOnes` 与
`scaleRulesUpTo`、相邻换位与取反保统一性、`PrefixUniform`，以及结构规则在
`pre`/`post` 上下文上保持前缀统一。通用层迁移、骨架路径与形状不变量在后续续篇。
-/

import TritFormal.WSPCanonicalStateSearchDedup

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
/-! ## 具体层表状态：`candidateKeys` + `candidateNextLayer` -/

/-- 真实层表状态的分支：当前层 `l` 的每个候选给出层键与子状态；子状态把
    下一层换成 `candidateNextLayer`，并丢掉已完成的当前层。这样递归一步就
    对应 Rust `search` 的 `layer + 1`，已完成层不会被再次变换。 -/
def layerBranches : List Layer → List (List Int × List Layer)
  | l :: L1 :: post =>
      (List.range (candidateCount l)).map (fun i =>
        (layerKey (candidateLayer l i),
         candidateNextLayer L1 l i :: post))
  | _ => []

/-- 层的 scale 尾编码（与 `WSPCanonicalNetKey.scaleKeys` 同序）。 -/
def layerTail (l : Layer) : List Int :=
  l.s.flatMap (fun q => [(q.num : Int), q.den])

/-- 每层 scale 全部相同：`s` 是 `rows` 个同一个有理数。 -/
def LayerUniformScale (q : Rat) (l : Layer) : Prop :=
  l.s = List.replicate l.rows q

def StateUniformScale (q : Rat) (L : List Layer) : Prop :=
  ∀ l ∈ L, LayerUniformScale q l

/-- `normalize_rules` 的 scale 部分：把一层所有行的 scale 统一改成 1。 -/
def unitScaleLayer (l : Layer) : Layer :=
  { l with s := List.replicate l.rows 1 }

/-- 逐行把前 `k` 个 scale 改成 1 的迭代（对应 Rust 的 `for row in 0..rows`）。 -/
def setOnes (s : List Rat) : Nat → List Rat
  | 0 => s
  | k + 1 => (setOnes s k).set k 1

/-- 前 `k` 个位置逐行改 1 后，`s` 是 `k` 个 1 加原列表的剩余段。 -/
theorem setOnes_eq_replicate (s : List Rat) :
    ∀ k, k ≤ s.length →
      setOnes s k = List.replicate k 1 ++ s.drop k := by
  intro k
  induction k with
  | zero =>
      intro _hk
      simp [setOnes]
  | succ k ih =>
      intro hk
      have hk' : k ≤ s.length := by omega
      have hklt : k < s.length := by omega
      change (setOnes s k).set k 1 =
        List.replicate (k + 1) 1 ++ s.drop (k + 1)
      rw [ih hk']
      rw [List.set_append_right k 1 (by simp)]
      simp only [List.length_replicate, Nat.sub_self]
      have hdrop : s.drop k = s[k] :: s.drop (k + 1) :=
        (List.getElem_cons_drop (as := s) hklt).symm
      rw [hdrop, List.set_cons_zero]
      simp [List.replicate_succ', List.append_assoc]

/-- 把一层的前 `k` 个 scale 改成 1，其余字段不动。 -/
def setScalesOneLayer (l : Layer) (k : Nat) : Layer :=
  { l with s := setOnes l.s k }

theorem setScalesOneLayer_s (l : Layer) (k : Nat) :
    (setScalesOneLayer l k).s = setOnes l.s k := rfl

theorem setScalesOneLayer_rows (l : Layer) (k : Nat) :
    (setScalesOneLayer l k).rows = l.rows := rfl

/-- 逐行改 1 到 `rows` 后，与 `unitScaleLayer` 的记录完全相同。 -/
theorem setScalesOneLayer_eq_unitScale (l : Layer) (h : l.s.length = l.rows) :
    setScalesOneLayer l l.rows = unitScaleLayer l := by
  have hs : (setScalesOneLayer l l.rows).s = (unitScaleLayer l).s := by
    change setOnes l.s l.rows = List.replicate l.rows 1
    rw [setOnes_eq_replicate l.s l.rows (by omega)]
    rw [List.drop_eq_nil_of_le (by omega)]
    simp
  cases l
  simpa [setScalesOneLayer, unitScaleLayer] using hs

/-- 逐行改 `scale` 的规则序列：从第 0 行到第 `k-1` 行依次 `setScale ... 1`。 -/
def scaleRulesUpTo (layer : Nat) : Nat → GaugeRule
  | 0 => .nop
  | k + 1 => .seq (scaleRulesUpTo layer k) (.setScale layer k 1)

/-- `setScaleAt` 在任意前后缀中只改目标层。 -/
theorem setScaleAt_prefix (pre post : List Layer) (l : Layer) (k : Nat) (v : Rat) :
    setScaleAt (pre ++ l :: post) pre.length k v =
      pre ++ { l with s := l.s.set k v } :: post := by
  induction pre with
  | nil => rfl
  | cons x xs ih =>
      simp only [List.length_cons, List.cons_append, setScaleAt]
      rw [ih]

/-- 规则序列 `scaleRulesUpTo` 恰好把目标层的前 `k` 个 scale 改成 1。 -/
theorem scaleRulesUpTo_apply_prefix (pre post : List Layer) (l : Layer) (k : Nat) :
    (scaleRulesUpTo pre.length k).apply { layers := pre ++ l :: post } =
      { layers := pre ++ setScalesOneLayer l k :: post } := by
  induction k with
  | zero => rfl
  | succ k ih =>
      simp only [scaleRulesUpTo, GaugeRule.apply, ih, setScaleAt_prefix]
      rfl

/-- 对任意层位置与任意前后缀，逐行规则序列执行后该层正好是 `unitScaleLayer`。 -/
theorem scaleRulesUpTo_eq_unitScale (pre post : List Layer) (l : Layer)
    (h : l.s.length = l.rows) :
    (scaleRulesUpTo pre.length l.rows).apply
        { layers := pre ++ l :: post } =
      { layers := pre ++ unitScaleLayer l :: post } := by
  rw [scaleRulesUpTo_apply_prefix, setScalesOneLayer_eq_unitScale l h]

/-- 行数等于 `s` 长度时，逐行改 1 后整层 scale 均匀为 1。 -/
theorem setScalesOneLayer_uniform (l : Layer) (h : l.s.length = l.rows) :
    LayerUniformScale 1 (setScalesOneLayer l l.rows) := by
  unfold LayerUniformScale
  change setOnes l.s l.rows = List.replicate l.rows 1
  rw [setOnes_eq_replicate l.s l.rows (by omega)]
  rw [List.drop_eq_nil_of_le (by omega)]
  simp


theorem unitScaleLayer_uniform (l : Layer) : LayerUniformScale 1 (unitScaleLayer l) := rfl

/-- 任意层表逐层做 scale 归一后，整栈均匀为 1。 -/
theorem stateUniformScale_unitScale (L : List Layer) :
    StateUniformScale 1 (L.map unitScaleLayer) := by
  intro l hl
  obtain ⟨l0, _hl0, rfl⟩ := List.mem_map.mp hl
  exact unitScaleLayer_uniform l0

/-- 全相同的列表做一次相邻交换仍是原列表。 -/
theorem swapTwo_replicate {α : Type} (n : Nat) (a : α) :
    swapTwo (List.replicate n a) = List.replicate n a := by
  cases n with
  | zero => rfl
  | succ n =>
      cases n with
      | zero => rfl
      | succ n => rfl

/-- 全相同的列表在第 `i` 位做相邻交换仍是原列表。 -/
theorem swapTwoAt_replicate {α : Type} (i n : Nat) (a : α) :
    swapTwoAt i (List.replicate n a) = List.replicate n a := by
  unfold swapTwoAt
  rw [List.take_replicate, List.drop_replicate, swapTwo_replicate]
  by_cases hi : i ≤ n
  · rw [Nat.min_eq_left hi, List.replicate_append_replicate]
    congr 1
    omega
  · have hge : n ≤ i := by omega
    rw [Nat.min_eq_right hge, Nat.sub_eq_zero_of_le hge]
    simp

/-- 第 `i` 位的相邻换位是列表排列。 -/
theorem swapTwoAt_perm {α : Type} (i : Nat) (l : List α) :
    List.Perm (swapTwoAt i l) l := by
  unfold swapTwoAt
  exact (List.Perm.append_left (List.take i l) (swapTwo_perm (List.drop i l))).trans
    (by rw [List.take_append_drop])

theorem Layer.swapRowsAdj_uniform {q : Rat} {l : Layer}
    (h : LayerUniformScale q l) :
    LayerUniformScale q l.swapRowsAdj := by
  unfold LayerUniformScale Layer.swapRowsAdj at *
  rw [h, swapTwo_replicate]

theorem Layer.swapColsAdj_uniform {q : Rat} {l : Layer}
    (h : LayerUniformScale q l) :
    LayerUniformScale q l.swapColsAdj := by
  simpa [LayerUniformScale, Layer.swapColsAdj] using h

theorem Layer.swapRowsAtAdj_uniform {q : Rat} {l : Layer} (i : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q (l.swapRowsAtAdj i) := by
  unfold LayerUniformScale Layer.swapRowsAtAdj at *
  rw [h, swapTwoAt_replicate]

theorem Layer.swapColsAtAdj_uniform {q : Rat} {l : Layer} (i : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q (l.swapColsAtAdj i) := by
  simpa [LayerUniformScale, Layer.swapColsAtAdj] using h

theorem Layer.negateRowAt_uniform {q : Rat} {l : Layer} (i : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q (l.negateRowAt i) := by
  simpa [LayerUniformScale, Layer.negateRowAt] using h

theorem Layer.negateColAt_uniform {q : Rat} {l : Layer} (i : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q (l.negateColAt i) := by
  simpa [LayerUniformScale, Layer.negateColAt] using h

theorem swapAdjacentAt_uniform (k : Nat) {q : Rat} {L : List Layer}
    (h : StateUniformScale q L) :
    StateUniformScale q (swapAdjacentAt k L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [swapAdjacentAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [swapAdjacentAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [swapAdjacentAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.swapRowsAdj_uniform (h l (by simp))
              · exact Layer.swapColsAdj_uniform (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [swapAdjacentAt] using h
      | cons _ rest =>
          intro z hz
          rw [swapAdjacentAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

theorem swapAdjacentRowAt_uniform (k row : Nat) {q : Rat} {L : List Layer}
    (h : StateUniformScale q L) :
    StateUniformScale q (swapAdjacentRowAt k row L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [swapAdjacentRowAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [swapAdjacentRowAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [swapAdjacentRowAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.swapRowsAtAdj_uniform row (h l (by simp))
              · exact Layer.swapColsAtAdj_uniform row (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [swapAdjacentRowAt] using h
      | cons _ rest =>
          intro z hz
          rw [swapAdjacentRowAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

theorem negateRowAt_uniform (k row : Nat) {q : Rat} {L : List Layer}
    (h : StateUniformScale q L) :
    StateUniformScale q (negateRowAt k row L) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => simpa [negateRowAt] using h
      | cons l rest =>
          cases rest with
          | nil => simpa [negateRowAt] using h
          | cons l1 rest =>
              intro x hx
              simp only [negateRowAt, List.mem_cons] at hx ⊢
              rcases hx with rfl | rfl | hx
              · exact Layer.negateRowAt_uniform row (h l (by simp))
              · exact Layer.negateColAt_uniform row (h l1 (by simp))
              · exact h x (by simp [hx])
  | succ k ih =>
      cases L with
      | nil => simpa [negateRowAt] using h
      | cons _ rest =>
          intro z hz
          rw [negateRowAt_succ_cons] at hz
          rcases List.mem_cons.mp hz with rfl | hz'
          · exact h z (by simp)
          · exact ih (fun w hw => h w (by simp [hw])) z hz'

/-- 全相同列表上用同一个值覆盖任一位置仍是原列表。 -/
theorem list_set_replicate_self {α : Type} (n i : Nat) (a : α) :
    (List.replicate n a).set i a = List.replicate n a := by
  simp

theorem Layer.setScale_uniform {q : Rat} {l : Layer} (row : Nat)
    (h : LayerUniformScale q l) :
    LayerUniformScale q { l with s := l.s.set row q } := by
  unfold LayerUniformScale at *
  rw [h]
  exact list_set_replicate_self l.rows row q

theorem setScaleAt_uniform (ls : List Layer) (layer row : Nat) {q : Rat}
    (h : StateUniformScale q ls) :
    StateUniformScale q (setScaleAt ls layer row q) := by
  induction ls generalizing layer with
  | nil => simpa [setScaleAt] using h
  | cons _ ls ih =>
      cases layer with
      | zero =>
          intro x hx
          simp only [setScaleAt, List.mem_cons] at hx ⊢
          rcases hx with rfl | hx
          · exact Layer.setScale_uniform row (h _ (by simp))
          · exact h x (by simp [hx])
      | succ layer =>
          intro x hx
          simp only [setScaleAt] at hx ⊢
          rcases List.mem_cons.mp hx with rfl | hx
          · exact h _ (by simp)
          · exact ih layer (fun y hy => h y (by simp [hy])) x hx

/-- 层表级换位不改层数。 -/
theorem swapAdjacentAt_length (k : Nat) (L : List Layer) :
    (swapAdjacentAt k L).length = L.length := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [swapAdjacentAt_succ_cons, ih]

/-- 层表级指定行换位不改层数。 -/
theorem swapAdjacentRowAt_length (k row : Nat) (L : List Layer) :
    (swapAdjacentRowAt k row L).length = L.length := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [swapAdjacentRowAt_succ_cons, ih]

/-- 层表级整行取反不改层数。 -/
theorem negateRowAt_length (k row : Nat) (L : List Layer) :
    (negateRowAt k row L).length = L.length := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [negateRowAt_succ_cons, ih]

/-- 改 scale 不改层数。 -/
theorem setScaleAt_length (L : List Layer) (layer row : Nat) (value : Rat) :
    (setScaleAt L layer row value).length = L.length := by
  induction L generalizing layer with
  | nil => rfl
  | cons l ls ih =>
      cases layer with
      | zero => rfl
      | succ layer => simp [setScaleAt, ih]

/-- 一条规则保持“所有层 scale 都等于 `q`”的静态条件。 -/
def RulePreservesUniform (q : Rat) : GaugeRule → Prop
  | .nop => True
  | .swapAdjacent _ => True
  | .swapAdjacentRow _ _ => True
  | .negateRow _ _ => True
  | .setScale _ _ value => value = q
  | .seq first second =>
      RulePreservesUniform q first ∧ RulePreservesUniform q second

/-- 结构规则与 `setScale ... q` 都保持均匀 scale。 -/
theorem gaugeRule_apply_uniform {q : Rat} (r : GaugeRule) {n : Net}
    (hr : RulePreservesUniform q r) (h : StateUniformScale q n.layers) :
    StateUniformScale q (r.apply n).layers := by
  induction r generalizing n with
  | nop => simpa [GaugeRule.apply] using h
  | swapAdjacent k =>
      simpa [GaugeRule.apply] using swapAdjacentAt_uniform k h
  | swapAdjacentRow k row =>
      simpa [GaugeRule.apply] using swapAdjacentRowAt_uniform k row h
  | negateRow k row =>
      simpa [GaugeRule.apply] using negateRowAt_uniform k row h
  | setScale k row value =>
      simp only [RulePreservesUniform] at hr
      subst value
      simpa [GaugeRule.apply] using setScaleAt_uniform n.layers k row h
  | seq first second ihFirst ihSecond =>
      exact ihSecond hr.2 (ihFirst hr.1 h)

/-- 顺序执行规则表。 -/
def applyRules (rules : List GaugeRule) (n : Net) : Net :=
  rules.foldl (fun n r => r.apply n) n

theorem applyRules_append (first second : List GaugeRule) (n : Net) :
    applyRules (first ++ second) n = applyRules second (applyRules first n) := by
  induction first generalizing n with
  | nil => rfl
  | cons r rs ih =>
      simp only [List.cons_append, applyRules, List.foldl_cons]
      exact ih (r.apply n)

/-- 左嵌套 `seq` 折叠的 `apply` 等于按表顺序执行。对应 Rust `normalize_rule`
用 `Seq { first, second }` 逐个包住已生成规则的结构。 -/
theorem foldl_seq_apply (rs : List GaugeRule) (r : GaugeRule) (n : Net) :
    (rs.foldl (fun acc next => GaugeRule.seq acc next) r).apply n =
      applyRules rs (r.apply n) := by
  induction rs generalizing r n with
  | nil => rfl
  | cons s ss ih =>
      simp only [List.foldl_cons, applyRules]
      rw [ih (GaugeRule.seq r s) n]
      rfl

/-- 把规则表折成一条规则；空表为 `nop`，非空表按 Rust `normalize_rule` 的
左嵌套 `seq` 结构。 -/
def foldSeqRules : List GaugeRule → GaugeRule
  | [] => .nop
  | r :: rs => rs.foldl (fun acc next => GaugeRule.seq acc next) r

theorem foldSeqRules_apply (rules : List GaugeRule) (n : Net) :
    (foldSeqRules rules).apply n = applyRules rules n := by
  cases rules with
  | nil => rfl
  | cons r rs =>
      exact foldl_seq_apply rs r n

/-- 任意 `GaugeRule` 不改层数。 -/
theorem GaugeRule.apply_layers_length (r : GaugeRule) (n : Net) :
    (r.apply n).layers.length = n.layers.length := by
  induction r generalizing n with
  | nop => rfl
  | swapAdjacent k =>
      simp [GaugeRule.apply, swapAdjacentAt_length]
  | swapAdjacentRow k row =>
      simp [GaugeRule.apply, swapAdjacentRowAt_length]
  | negateRow k row =>
      simp [GaugeRule.apply, negateRowAt_length]
  | setScale k row value =>
      simp [GaugeRule.apply, setScaleAt_length]
  | seq first second ihFirst ihSecond =>
      simp [GaugeRule.apply, ihFirst, ihSecond]

/-- 任意规则表不改层数。 -/
theorem applyRules_layers_length (rules : List GaugeRule) (n : Net) :
    (applyRules rules n).layers.length = n.layers.length := by
  induction rules generalizing n with
  | nil => rfl
  | cons r rs ih =>
      change (applyRules rs (r.apply n)).layers.length = n.layers.length
      rw [ih, GaugeRule.apply_layers_length]

/-- 层表级换位不改各层的 `rows` 投影。 -/
theorem swapAdjacentAt_rows (k : Nat) (L : List Layer) :
    (swapAdjacentAt k L).map (fun l => l.rows) = L.map (fun l => l.rows) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [swapAdjacentAt_succ_cons, ih]

/-- 层表级指定行换位不改 `rows` 投影。 -/
theorem swapAdjacentRowAt_rows (k row : Nat) (L : List Layer) :
    (swapAdjacentRowAt k row L).map (fun l => l.rows) = L.map (fun l => l.rows) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [swapAdjacentRowAt_succ_cons, ih]

/-- 层表级整行取反不改 `rows` 投影。 -/
theorem negateRowAt_rows (k row : Nat) (L : List Layer) :
    (negateRowAt k row L).map (fun l => l.rows) = L.map (fun l => l.rows) := by
  induction k generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons l1 rest => rfl
  | succ k ih =>
      cases L with
      | nil => rfl
      | cons l rest => simp [negateRowAt_succ_cons, ih]

/-- 改 scale 不改 `rows` 投影。 -/
theorem setScaleAt_rows (L : List Layer) (layer row : Nat) (value : Rat) :
    (setScaleAt L layer row value).map (fun l => l.rows) = L.map (fun l => l.rows) := by
  induction L generalizing layer with
  | nil => rfl
  | cons l ls ih =>
      cases layer with
      | zero => rfl
      | succ layer => simp [setScaleAt, ih]

/-- 任意 gauge 规则都不改各层的 `rows` 投影。 -/
theorem GaugeRule.apply_rows (r : GaugeRule) (n : Net) :
    (r.apply n).layers.map (fun l => l.rows) = n.layers.map (fun l => l.rows) := by
  induction r generalizing n with
  | nop => rfl
  | swapAdjacent k => simp [GaugeRule.apply, swapAdjacentAt_rows]
  | swapAdjacentRow k row => simp [GaugeRule.apply, swapAdjacentRowAt_rows]
  | negateRow k row => simp [GaugeRule.apply, negateRowAt_rows]
  | setScale k row value => simp [GaugeRule.apply, setScaleAt_rows]
  | seq first second ihFirst ihSecond =>
      simp [GaugeRule.apply, ihFirst, ihSecond]

/-- 任意规则表都不改各层的 `rows` 投影。 -/
theorem applyRules_rows (rules : List GaugeRule) (n : Net) :
    (applyRules rules n).layers.map (fun l => l.rows) =
      n.layers.map (fun l => l.rows) := by
  induction rules generalizing n with
  | nil => rfl
  | cons r rs ih =>
      change (applyRules rs (r.apply n)).layers.map (fun l => l.rows) =
        n.layers.map (fun l => l.rows)
      rw [ih, GaugeRule.apply_rows]

theorem applyRules_uniform {q : Rat} :
    ∀ (rules : List GaugeRule) {n : Net},
      (∀ r ∈ rules, RulePreservesUniform q r) →
      StateUniformScale q n.layers →
      StateUniformScale q (applyRules rules n).layers
  | [], _, _, h => h
  | r :: rs, n, hr, h => by
      simp only [applyRules, List.foldl_cons]
      exact applyRules_uniform rs
        (fun x hx => hr x (by simp [hx]))
        (gaugeRule_apply_uniform r (hr r (by simp)) h)

/-- 逐行 scale 规则表保持“均匀为 1”的条件。 -/
theorem scaleRulesUpTo_preserves (layer : Nat) :
    ∀ k, RulePreservesUniform 1 (scaleRulesUpTo layer k)
  | 0 => trivial
  | k + 1 => ⟨scaleRulesUpTo_preserves layer k, rfl⟩

/-- 前 `n` 层 scale 均匀。`normalize_rules` 逐层推进时只需这个前缀不变量。 -/
def PrefixUniform (q : Rat) (L : List Layer) (n : Nat) : Prop :=
  ∀ l ∈ L.take n, LayerUniformScale q l

theorem prefixUniform_append_cons (pre post : List Layer) (l : Layer) {q : Rat} :
    PrefixUniform q (pre ++ l :: post) pre.length ↔
      ∀ x ∈ pre, LayerUniformScale q x := by
  unfold PrefixUniform
  rw [List.take_left]

theorem prefixUniform_succ_of_append (pre post : List Layer) (l : Layer) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: post) pre.length)
    (hl : LayerUniformScale q l) :
    PrefixUniform q (pre ++ l :: post) (pre.length + 1) := by
  unfold PrefixUniform at *
  intro x hx
  have htake : (pre ++ l :: post).take (pre.length + 1) = pre ++ [l] := by
    rw [List.take_append, List.take_of_length_le (by omega)]
    simp
  rw [htake] at hx
  rcases List.mem_append.mp hx with hx | hx
  · exact hpre x (by simpa [List.take_left] using hx)
  · simp only [List.mem_singleton] at hx
    subst x
    exact hl

/-- 一条 `swapAdjacent` 只改当前层与下一层列，前缀 `pre ++ [l]` 仍均匀。 -/
theorem prefixUniform_swapAdjacentAt (pre post : List Layer) (l L1 : Layer) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: L1 :: post) pre.length)
    (hl : LayerUniformScale q l) :
    PrefixUniform q (swapAdjacentAt pre.length (pre ++ l :: L1 :: post))
      (pre.length + 1) := by
  rw [swapAdjacentAt_prefix]
  have htake : (pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post).take
      (pre.length + 1) = pre ++ [l.swapRowsAdj] := by
    rw [List.take_append, List.take_of_length_le (by omega)]
    simp
  unfold PrefixUniform at *
  intro x hx
  rw [htake] at hx
  rcases List.mem_append.mp hx with hx | hx
  · exact hpre x (by simpa [List.take_left] using hx)
  · simp only [List.mem_singleton] at hx
    subst x
    exact Layer.swapRowsAdj_uniform hl

/-- 一条 `swapAdjacentRow` 只改当前层与下一层列，前缀 `pre ++ [l]` 仍均匀。 -/
theorem prefixUniform_swapAdjacentRowAt (pre post : List Layer) (l L1 : Layer)
    (row : Nat) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: L1 :: post) pre.length)
    (hl : LayerUniformScale q l) :
    PrefixUniform q (swapAdjacentRowAt pre.length row (pre ++ l :: L1 :: post))
      (pre.length + 1) := by
  rw [swapAdjacentRowAt_prefix]
  have htake : (pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post).take
      (pre.length + 1) = pre ++ [l.swapRowsAtAdj row] := by
    rw [List.take_append, List.take_of_length_le (by omega)]
    simp
  unfold PrefixUniform at *
  intro x hx
  rw [htake] at hx
  rcases List.mem_append.mp hx with hx | hx
  · exact hpre x (by simpa [List.take_left] using hx)
  · simp only [List.mem_singleton] at hx
    subst x
    exact Layer.swapRowsAtAdj_uniform row hl

/-- 一条 `negateRow` 只改当前层与下一层列，前缀 `pre ++ [l]` 仍均匀。 -/
theorem prefixUniform_negateRowAt (pre post : List Layer) (l L1 : Layer)
    (row : Nat) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: L1 :: post) pre.length)
    (hl : LayerUniformScale q l) :
    PrefixUniform q (negateRowAt pre.length row (pre ++ l :: L1 :: post))
      (pre.length + 1) := by
  rw [negateRowAt_prefix]
  have htake : (pre ++ l.negateRowAt row :: L1.negateColAt row :: post).take
      (pre.length + 1) = pre ++ [l.negateRowAt row] := by
    rw [List.take_append, List.take_of_length_le (by omega)]
    simp
  unfold PrefixUniform at *
  intro x hx
  rw [htake] at hx
  rcases List.mem_append.mp hx with hx | hx
  · exact hpre x (by simpa [List.take_left] using hx)
  · simp only [List.mem_singleton] at hx
    subst x
    exact Layer.negateRowAt_uniform row hl

/-- 同层结构规则表保持 `pre ++ [l]` 前缀均匀。 -/
theorem structuralRules_prefixUniform (pre post : List Layer) (l L1 : Layer)
    (rules : List GaugeRule) {q : Rat}
    (hpre : PrefixUniform q (pre ++ l :: L1 :: post) pre.length)
    (hl : LayerUniformScale q l)
    (hrules : ∀ r ∈ rules,
      r = GaugeRule.swapAdjacent pre.length ∨
      (∃ row, r = GaugeRule.swapAdjacentRow pre.length row) ∨
      (∃ row, r = GaugeRule.negateRow pre.length row)) :
    PrefixUniform q
      (applyRules rules (⟨pre ++ l :: L1 :: post⟩ : Net)).layers
      (pre.length + 1) := by
  induction rules generalizing l L1 post with
  | nil =>
      simpa [applyRules] using
        prefixUniform_succ_of_append pre (L1 :: post) l hpre hl
  | cons r rs ih =>
      have hr := hrules r (by simp)
      have hrest : ∀ x ∈ rs,
          x = GaugeRule.swapAdjacent pre.length ∨
          (∃ row, x = GaugeRule.swapAdjacentRow pre.length row) ∨
          (∃ row, x = GaugeRule.negateRow pre.length row) := by
        intro x hx
        exact hrules x (by simp [hx])
      rcases hr with rfl | ⟨row, rfl⟩ | ⟨row, rfl⟩
      · have hnet :
            GaugeRule.apply (GaugeRule.swapAdjacent pre.length)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post⟩ : Net) := by
          simp [GaugeRule.apply, swapAdjacentAt_prefix]
        simp only [applyRules, List.foldl_cons, hnet]
        have hpre' :
            PrefixUniform q (pre ++ l.swapRowsAdj :: L1.swapColsAdj :: post)
              pre.length :=
          (prefixUniform_append_cons pre (L1.swapColsAdj :: post)
            l.swapRowsAdj).2
            ((prefixUniform_append_cons pre (L1 :: post) l).1 hpre)
        refine ih (l := l.swapRowsAdj) (L1 := L1.swapColsAdj)
          (post := post) hpre' (Layer.swapRowsAdj_uniform hl) hrest
      · have hnet :
            GaugeRule.apply (GaugeRule.swapAdjacentRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post⟩ : Net) := by
          simp [GaugeRule.apply, swapAdjacentRowAt_prefix]
        simp only [applyRules, List.foldl_cons, hnet]
        have hpre' :
            PrefixUniform q
              (pre ++ l.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post)
              pre.length :=
          (prefixUniform_append_cons pre (L1.swapColsAtAdj row :: post)
            (l.swapRowsAtAdj row)).2
            ((prefixUniform_append_cons pre (L1 :: post) l).1 hpre)
        refine ih (l := l.swapRowsAtAdj row) (L1 := L1.swapColsAtAdj row)
          (post := post) hpre' (Layer.swapRowsAtAdj_uniform row hl) hrest
      · have hnet :
            GaugeRule.apply (GaugeRule.negateRow pre.length row)
              (⟨pre ++ l :: L1 :: post⟩ : Net) =
              (⟨pre ++ l.negateRowAt row :: L1.negateColAt row :: post⟩ : Net) := by
          simp [GaugeRule.apply, negateRowAt_prefix]
        simp only [applyRules, List.foldl_cons, hnet]
        have hpre' :
            PrefixUniform q
              (pre ++ l.negateRowAt row :: L1.negateColAt row :: post)
              pre.length :=
          (prefixUniform_append_cons pre (L1.negateColAt row :: post)
            (l.negateRowAt row)).2
            ((prefixUniform_append_cons pre (L1 :: post) l).1 hpre)
        refine ih (l := l.negateRowAt row) (L1 := L1.negateColAt row)
          (post := post) hpre' (Layer.negateRowAt_uniform row hl) hrest

/-- 当前层逐行 scale 归一后，再接同层结构规则，前缀 `pre ++ [l]` 均匀为 1。 -/
theorem scaleThenStructural_prefixUniform (pre post : List Layer) (l L1 : Layer)
    (rules : List GaugeRule)
    (hpre : PrefixUniform 1 (pre ++ l :: L1 :: post) pre.length)
    (hshape : l.s.length = l.rows)
    (hrules : ∀ r ∈ rules,
      r = GaugeRule.swapAdjacent pre.length ∨
      (∃ row, r = GaugeRule.swapAdjacentRow pre.length row) ∨
      (∃ row, r = GaugeRule.negateRow pre.length row)) :
    PrefixUniform 1
      (applyRules rules
        ((scaleRulesUpTo pre.length l.rows).apply
          (⟨pre ++ l :: L1 :: post⟩ : Net))).layers
      (pre.length + 1) := by
  have hscale : (scaleRulesUpTo pre.length l.rows).apply
      (⟨pre ++ l :: L1 :: post⟩ : Net) =
      (⟨pre ++ unitScaleLayer l :: L1 :: post⟩ : Net) := by
    simpa using scaleRulesUpTo_eq_unitScale pre (L1 :: post) l hshape
  rw [hscale]
  have hpre' : PrefixUniform 1 (pre ++ unitScaleLayer l :: L1 :: post) pre.length :=
    (prefixUniform_append_cons pre (L1 :: post) (unitScaleLayer l)).2
      ((prefixUniform_append_cons pre (L1 :: post) l).1 hpre)
  exact structuralRules_prefixUniform pre post (unitScaleLayer l) L1 rules
    hpre' (unitScaleLayer_uniform l) hrules

/-- scale 归一不改变任意输入上的前向。 -/
theorem forwardLayers_unitScale : ∀ (L : List Layer) (x : List Trit),
    forwardLayers (L.map unitScaleLayer) x = forwardLayers L x
  | [], _ => rfl
  | l :: ls, x => by
      simp only [List.map_cons, forwardLayers]
      rw [show (unitScaleLayer l).act x = l.act x from
        Layer.act_scale_indep l (List.replicate l.rows 1) x]
      exact forwardLayers_unitScale ls (l.act x)

theorem Net.forward_unitScale (n : Net) (x : List Trit) :
    ({ layers := n.layers.map unitScaleLayer } : Net).forward x = n.forward x :=
  forwardLayers_unitScale n.layers x


/-- 反例锚点：`setOnes` 不改长度，非空 scale 表在 0 步后仍不是空表。 -/
private theorem setOnes_zero_ne_nil :
    setOnes ([(0 : Rat)] : List Rat) 0 ≠ [] := by
  simp [setOnes]

-- @proof-triple positive: applyRules_uniform
-- @proof-triple negative: setOnes_zero_ne_nil
-- @proof-triple hardened: prefixUniform_swapAdjacentAt

end StateSearch
end GaugeSearch
end WSP
end TritFormal

