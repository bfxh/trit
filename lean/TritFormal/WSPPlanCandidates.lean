/-
trit-formal / WSPPlanCandidates.lean

`plan::candidates` 的模型：前向激活收集、失配样本上的候选目标模式生成、
去重、候选评分与排序截断。对应 `crates/trit-wspace/src/plan/candidates.rs`：

- `layerOutputs` / `collectIns` / `collectOuts`：逐层激活收集（`Activations.inputs` /
  `outputs`）；长度与层数一致。
- `flipOptions` / `setSample` / `allFlipPattern` / `candidatePatterns`：单失配翻转向
  与全失配翻转两种变体，过滤掉与当前激活相同的模式；长度保持、结果不等于当前。
- `dedupList`：保持首次出现顺序的语义去重；证明成员不变与结果无重复（Rust 用
  `HashSet<(layer,row,targets)>`，这里建模语义去重，不模拟 `DefaultHasher`）。
- `scoreCandidate`：把候选 `targets` 写进该层输出激活后逐层前向，按样本统计
  输出与 oracle 的一致位置数；`countEqual_self` 核对满匹配计数。
- `hiddenCandidates`：按隐藏层倒序、行升序生成候选，排除 `usedRows`，按
  `(score 降序, layer 降序, row 升序)` 稳定排序（插入排序模型）并截断到
  `maxBranch`；证明截断长度界。

边界：本模型不建模 `Net::layer` 的越界错误 / `oracle.outputs().get(sample)`
的形状错误（这些路径由 Rust 侧错误处理测试覆盖），也不逐位复刻哈希去重；
候选列表的逐例一致由 `lean_vectors/candidates.rs` 真跑 `hidden_candidates` 对拍。
-/

import Init.Data.List.Pairwise
import TritFormal.WSPPlanVerify
import Init.RCases
import Init.Omega

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace PlanCandidates

open Trit
open PlanVerify

/-! ## 1. 激活收集 -/

/-- 单层对单个输入的三值前向，对应 Rust `layer_outputs`。 -/
def layerOutputs (L : PlanLayer) (x : List Trit) : List Trit := L.act x

/-- 单层输出等于 `PlanLayer.act`。 -/
theorem layerOutputs_eq_act (L : PlanLayer) (x : List Trit) :
    layerOutputs L x = L.act x := rfl

/-- 进入每层的样本激活表，对应 `Activations.inputs`（外层按层、内层按样本）。 -/
def collectIns : List PlanLayer → List (List Trit) → List (List (List Trit))
  | [], _ => []
  | L :: rest, xs => xs :: collectIns rest (xs.map L.act)

/-- 每层输出的样本激活表，对应 `Activations.outputs`。 -/
def collectOuts : List PlanLayer → List (List Trit) → List (List (List Trit))
  | [], _ => []
  | L :: rest, xs =>
      let ys := xs.map L.act
      ys :: collectOuts rest ys

/-- `collectIns` 的层数与网络层数一致。 -/
theorem collectIns_length (ls : List PlanLayer) (xs : List (List Trit)) :
    (collectIns ls xs).length = ls.length := by
  induction ls generalizing xs with
  | nil => simp [collectIns]
  | cons L rest ih => simp [collectIns, ih]

/-- `collectOuts` 的层数与网络层数一致。 -/
theorem collectOuts_length (ls : List PlanLayer) (xs : List (List Trit)) :
    (collectOuts ls xs).length = ls.length := by
  induction ls generalizing xs with
  | nil => simp [collectOuts]
  | cons L rest ih => simp [collectOuts, ih]

/-- 每层输出表是输入表逐层应用 `PlanLayer.act`。 -/
theorem collectOuts_head (L : PlanLayer) (rest : List PlanLayer) (xs : List (List Trit)) :
    collectOuts (L :: rest) xs = (xs.map L.act) :: collectOuts rest (xs.map L.act) := rfl

/-! ## 2. 候选目标模式 -/

/-- 单个样本的翻转选项，逐行对应 Rust `flip_options`。 -/
def flipOptions : Trit → List Trit
  | .True => [.False]
  | .False => [.True]
  | .Unknown => [.True, .False]

/-- 翻转选项不会是当前值。 -/
theorem flipOptions_ne {value option : Trit} (h : option ∈ flipOptions value) :
    option ≠ value := by
  cases value <;> cases option <;> simp [flipOptions] at *

/-- 翻转选项非空。 -/
theorem flipOptions_nonempty (value : Trit) : (flipOptions value).length > 0 := by
  cases value <;> simp [flipOptions]

/-- 把列表第 `idx` 个位置写成 `v`（越界时原样返回，保持长度）。 -/
def setSample : List Trit → Nat → Trit → List Trit
  | [], _, _ => []
  | _ :: rest, 0, v => v :: rest
  | a :: rest, n + 1, v => a :: setSample rest n v

/-- `setSample` 保持列表长度。 -/
theorem setSample_length (xs : List Trit) (idx : Nat) (v : Trit) :
    (setSample xs idx v).length = xs.length := by
  induction xs generalizing idx with
  | nil => simp [setSample]
  | cons a rest ih =>
      cases idx with
      | zero => simp [setSample]
      | succ n => simp [setSample, ih]

/-- 单失配样本的翻转模式表，对应 Rust 遍历 `mismatches` × `flip_options`。 -/
def flipPatterns (current : List Trit) (mismatches : List Nat) : List (List Trit) :=
  mismatches.flatMap fun sample =>
    (flipOptions (current.getD sample .Unknown)).map fun option =>
      setSample current sample option

/-- 全部失配样本一起翻的模式；零激活统一取 `zeroChoice`。 -/
def allFlipPattern (current : List Trit) (mismatches : List Nat)
    (zeroChoice : Trit) : List Trit :=
  mismatches.foldl (fun targets sample =>
    setSample targets sample
      (match current.getD sample .Unknown with
       | .True => .False
       | .False => .True
       | .Unknown => zeroChoice)) current

/-- `foldl` 逐项 `setSample` 后长度不变。 -/
theorem foldl_setSample_length (steps : List Nat) (acc : List Trit) (value : Nat → Trit) :
    (steps.foldl (fun targets sample => setSample targets sample (value sample)) acc).length =
      acc.length := by
  induction steps generalizing acc with
  | nil => simp
  | cons sample rest ih =>
      simp only [List.foldl, setSample_length, ih]

/-- 全体翻转模式保持当前模式长度。 -/
theorem allFlipPattern_length (current : List Trit) (mismatches : List Nat)
    (zeroChoice : Trit) :
    (allFlipPattern current mismatches zeroChoice).length = current.length := by
  unfold allFlipPattern
  exact foldl_setSample_length mismatches current (fun sample =>
    match current.getD sample .Unknown with
    | .True => .False
    | .False => .True
    | .Unknown => zeroChoice)

/-- 单样本翻转模式保持当前模式长度。 -/
theorem mem_flipPatterns_length {current : List Trit} {mismatches : List Nat}
    {pattern : List Trit} (h : pattern ∈ flipPatterns current mismatches) :
    pattern.length = current.length := by
  unfold flipPatterns at h
  rcases List.mem_flatMap.mp h with ⟨sample, _, hsample⟩
  rcases List.mem_map.mp hsample with ⟨option, _, rfl⟩
  exact setSample_length current sample option

/-- 候选模式表：所有单样本翻转 + 两个全体翻转变体，去掉等于当前激活的模式。 -/
def candidatePatterns (current : List Trit) (mismatches : List Nat) : List (List Trit) :=
  (flipPatterns current mismatches ++
    [allFlipPattern current mismatches .True,
     allFlipPattern current mismatches .False]).filter
    (fun targets => decide (targets ≠ current))

/-- 候选模式保持当前激活的长度。 -/
theorem mem_candidatePatterns_length {current : List Trit} {mismatches : List Nat}
    {pattern : List Trit} (h : pattern ∈ candidatePatterns current mismatches) :
    pattern.length = current.length := by
  unfold candidatePatterns at h
  rcases List.mem_filter.mp h with ⟨hpattern, _⟩
  rcases List.mem_append.mp hpattern with hflip | hall
  · exact mem_flipPatterns_length hflip
  · simp only [List.mem_cons, List.not_mem_nil, or_false] at hall
    rcases hall with rfl | rfl
    · exact allFlipPattern_length current mismatches .True
    · exact allFlipPattern_length current mismatches .False

/-- 候选模式不等于当前激活（Rust `targets != current` 的过滤结果）。 -/
theorem mem_candidatePatterns_ne {current : List Trit} {mismatches : List Nat}
    {pattern : List Trit} (h : pattern ∈ candidatePatterns current mismatches) :
    pattern ≠ current := by
  unfold candidatePatterns at h
  rcases List.mem_filter.mp h with ⟨_, hne⟩
  exact of_decide_eq_true hne

/-- 保持首次出现顺序的语义去重；`seen` 为已见集合。 -/
def dedupGo {α : Type} [DecidableEq α] (seen : List α) : List α → List α
  | [] => []
  | x :: rest =>
      if x ∈ seen then dedupGo seen rest
      else x :: dedupGo (x :: seen) rest

/-- 去重后的成员恰为原列表中没有在 `seen` 出现过的元素。 -/
theorem mem_dedupGo {α : Type} [DecidableEq α] (xs seen : List α) (x : α) :
    x ∈ dedupGo seen xs ↔ x ∈ xs ∧ x ∉ seen := by
  induction xs generalizing seen with
  | nil => simp [dedupGo]
  | cons y ys ih =>
      rw [dedupGo]
      by_cases hy : y ∈ seen
      · have hstep : (if y ∈ seen then dedupGo seen ys else y :: dedupGo (y :: seen) ys) =
            dedupGo seen ys := by simp [hy]
        rw [hstep, ih seen]
        simp only [List.mem_cons]
        constructor
        · rintro ⟨hys, hns⟩
          exact ⟨Or.inr hys, hns⟩
        · rintro ⟨hyx | hys, hns⟩
          · subst hyx; exact absurd hy hns
          · exact ⟨hys, hns⟩
      · have hstep : (if y ∈ seen then dedupGo seen ys else y :: dedupGo (y :: seen) ys) =
            y :: dedupGo (y :: seen) ys := by simp [hy]
        rw [hstep, List.mem_cons, ih (y :: seen)]
        simp only [List.mem_cons, not_or]
        constructor
        · rintro (hxy | ⟨hys, hxy_ne, hns⟩)
          · subst hxy; exact ⟨Or.inl rfl, hy⟩
          · exact ⟨Or.inr hys, hns⟩
        · rintro ⟨hxy | hys, hns⟩
          · exact Or.inl hxy
          · by_cases hxy_eq : x = y
            · exact Or.inl hxy_eq
            · refine Or.inr ⟨hys, hxy_eq, ?_⟩
              exact hns

/-- 去重保持成员。 -/
theorem mem_dedupList {α : Type} [DecidableEq α] (xs : List α) (x : α) :
    x ∈ dedupGo [] xs ↔ x ∈ xs := by
  rw [mem_dedupGo]
  simp

/-- 去重结果无重复元素。 -/
theorem nodup_dedupGo {α : Type} [DecidableEq α] (xs seen : List α)
    (hseen : seen.Nodup) : (dedupGo seen xs).Nodup := by
  induction xs generalizing seen with
  | nil => simp [dedupGo]
  | cons y ys ih =>
      rw [dedupGo]
      by_cases hy : y ∈ seen
      · simp [hy, ih seen hseen]
      · simp only [hy, ite_false]
        refine List.nodup_cons.mpr ⟨?_, ih (y :: seen) (List.nodup_cons.mpr ⟨hy, hseen⟩)⟩
        intro hmem
        rcases (mem_dedupGo ys (y :: seen) y).mp hmem with ⟨_, hnot⟩
        exact hnot (List.mem_cons_self)

/-- 列表去重：按首次出现顺序去掉重复项。 -/
def dedupList {α : Type} [DecidableEq α] (xs : List α) : List α :=
  dedupGo [] xs

/-- `dedupList` 保持成员。 -/
theorem mem_dedupList_iff {α : Type} [DecidableEq α] (xs : List α) (x : α) :
    x ∈ dedupList xs ↔ x ∈ xs := mem_dedupList xs x

/-- `dedupList` 的结果无重复。 -/
theorem nodup_dedupList {α : Type} [DecidableEq α] (xs : List α) :
    (dedupList xs).Nodup := nodup_dedupGo xs [] List.nodup_nil

/-! ## 3. 评分 -/

/-- 两个三值向量的逐位一致数（`zip` 长度取较短者，对应 Rust `zip` + `count`）。 -/
def countEqual (a b : List Trit) : Nat :=
  (a.zip b).countP fun pair => decide (pair.1 = pair.2)

/-- 自己与自己逐位一致时计数等于长度。 -/
theorem countEqual_self (a : List Trit) : countEqual a a = a.length := by
  induction a with
  | nil => simp [countEqual]
  | cons x xs ih =>
      simp only [countEqual] at ih
      simp [countEqual, List.zip_cons_cons, ih]

/-- 空样本默认值。 -/
def emptySample : Sample := { input := [], output := [] }

/-- 候选层输出逐样本取第 `row` 行当前激活。 -/
def currentRowOutputs (N : PlanNet) (samples : List Sample) (layerIndex row : Nat) :
    List Trit :=
  let outs := (collectOuts N.layers (samples.map (·.input))).getD layerIndex []
  outs.map fun vec => vec.getD row .Unknown

/-- 上层前向：把第 `layerIndex` 层的输出向量第 `row` 位替换为 `targets[sample]`，
再应用 `layerIndex + 1 ..` 层；对应 Rust `forward_with_hidden_patch`。 -/
def patchedOutputFor (N : PlanNet) (layerIndex row sampleIndex : Nat)
    (targets : List Trit) (x : List Trit) : List Trit :=
  let cur := PlanVerify.forwardLayers (N.layers.take (layerIndex + 1)) x
  let patched := setSample cur row (targets.getD sampleIndex .Unknown)
  PlanVerify.forwardLayers (N.layers.drop (layerIndex + 1)) patched

/-- 候选评分：对每个样本统计补丁后输出与 oracle 期望输出的一致位置数之和。 -/
def scoreCandidate (N : PlanNet) (samples : List Sample) (layerIndex row : Nat)
    (targets : List Trit) : Nat :=
  (List.range targets.length).foldl (fun acc sampleIndex =>
    let sample := samples.getD sampleIndex emptySample
    acc + countEqual
      (patchedOutputFor N layerIndex row sampleIndex targets sample.input)
      sample.output) 0

/-! ## 4. 候选列表、排序与截断 -/

/-- 隐藏候选：层、行、逐样本目标激活与评分。 -/
structure HiddenCandidate where
  /-- 层号。 -/
  layer : Nat
  /-- 行号。 -/
  row : Nat
  /-- 逐样本目标激活。 -/
  targets : List Trit
  /-- 上层前向匹配分数。 -/
  score : Nat
  deriving DecidableEq

/-- 单层单行的候选生成；行号越界或在 `usedRows` 中时为空。 -/
def rowCandidates (N : PlanNet) (samples : List Sample) (mismatches : List Nat)
    (layerIndex row : Nat) (usedRows : List (Nat × Nat)) : List HiddenCandidate :=
  match N.layers[layerIndex]? with
  | none => []
  | some L =>
      if row < L.rows ∧ (layerIndex, row) ∉ usedRows then
        let current := currentRowOutputs N samples layerIndex row
        let patterns := dedupList (candidatePatterns current mismatches)
        patterns.map fun targets =>
          { layer := layerIndex, row := row, targets := targets,
            score := scoreCandidate N samples layerIndex row targets }
      else []

/-- 未排序的候选全集：隐藏层倒序、行升序。 -/
def rawCandidates (N : PlanNet) (samples : List Sample) (mismatches : List Nat)
    (usedRows : List (Nat × Nat)) : List HiddenCandidate :=
  ((List.range (N.layers.length - 1)).reverse).flatMap fun layerIndex =>
    match N.layers[layerIndex]? with
    | none => []
    | some L =>
        (List.range L.rows).flatMap fun row =>
          rowCandidates N samples mismatches layerIndex row usedRows

/-- 候选顺序：分数降序、层号降序、行号升序（相等视为不早于）。 -/
def candidateLe (a b : HiddenCandidate) : Bool :=
  decide (a.score > b.score) ||
    (decide (a.score = b.score) &&
      (decide (a.layer > b.layer) ||
        (decide (a.layer = b.layer) && decide (a.row ≤ b.row))))

/-- 按 `candidateLe` 把一个候选插入已排序列表（相等时保持原有先后）。 -/
def insertCandidate (c : HiddenCandidate) : List HiddenCandidate → List HiddenCandidate
  | [] => [c]
  | d :: rest =>
      if candidateLe c d then c :: d :: rest
      else d :: insertCandidate c rest

/-- 稳定插入排序模型。 -/
def sortCandidates : List HiddenCandidate → List HiddenCandidate
  | [] => []
  | c :: rest => insertCandidate c (sortCandidates rest)

/-- 取前 `n` 项，`n` 超过长度时原样返回。 -/
def takeCandidates (n : Nat) : List HiddenCandidate → List HiddenCandidate
  | [] => []
  | c :: rest => if n = 0 then [] else c :: takeCandidates (n - 1) rest

/-- `takeCandidates` 的结果长度不超过 `n`。 -/
theorem takeCandidates_length_le (n : Nat) (xs : List HiddenCandidate) :
    (takeCandidates n xs).length ≤ n := by
  induction xs generalizing n with
  | nil => simp [takeCandidates]
  | cons c rest ih =>
      by_cases hn : n = 0
      · subst hn; simp [takeCandidates]
      · have hnpos : 0 < n := Nat.pos_of_ne_zero hn
        simp only [takeCandidates, hn, ite_false, List.length_cons]
        have hle := ih (n - 1)
        omega

/-- `hidden_candidates` 模型：生成、稳定排序并截断到 `maxBranch`。 -/
def hiddenCandidates (N : PlanNet) (samples : List Sample) (mismatches : List Nat)
    (usedRows : List (Nat × Nat)) (maxBranch : Nat) : List HiddenCandidate :=
  takeCandidates maxBranch (sortCandidates (rawCandidates N samples mismatches usedRows))

/-- `hiddenCandidates` 的长度不超过 `maxBranch`。 -/
theorem hiddenCandidates_length_le (N : PlanNet) (samples : List Sample)
    (mismatches : List Nat) (usedRows : List (Nat × Nat)) (maxBranch : Nat) :
    (hiddenCandidates N samples mismatches usedRows maxBranch).length ≤ maxBranch :=
  takeCandidates_length_le maxBranch _

/-- 失配样本下标：前向输出与 oracle 期望不等；对应 `Oracle::mismatches`。 -/
def mismatchIndices (N : PlanNet) (samples : List Sample) : List Nat :=
  (List.range samples.length).filter fun index =>
    match samples[index]? with
    | some sample => decide (N.forward sample.input ≠ sample.output)
    | none => false

end PlanCandidates
end WSP
end TritFormal

-- @proof-triple positive: mem_candidatePatterns_length
-- @proof-triple negative: flipOptions_ne
-- @proof-triple hardened: mem_dedupList_iff
