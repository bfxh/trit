import TritFormal.WSPCanonicalStatePath

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace BestSearch

open TritFormal.WSP
open TritFormal.WSP.CanonicalKey
open TritFormal.WSP.GaugeChoice
open TritFormal.WSP.GaugeSearch.StatePath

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

end BestSearch
end GaugeSearch
end WSP
end TritFormal
