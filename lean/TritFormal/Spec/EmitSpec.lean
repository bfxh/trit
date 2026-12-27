/-
trit-formal / Spec/EmitSpec.lean

**规格隔离层**：`.tspec` → C / Lean 产物的方言契约。`crates/trit-ir/src/emit.rs`
按前缀全括号打印，并把正文重新解析回 IR 做全枚举比对；本规格固定两套目标方言
的算子名、常量名、正文标记必须互不混淆且各自无重复。
-/
namespace TritFormal.EmitSpec

/-- C 目标方言的算子名。 -/
def cOpNames : List String :=
  ["t_not", "t_and", "t_or", "t_xor", "t_implies", "t_equiv"]

/-- Lean 目标方言的算子名。 -/
def leanOpNames : List String :=
  ["Trit.not", "Trit.and", "Trit.or", "Trit.xor", "Trit.implies", "Trit.equiv"]

/-- C 目标方言的常量名（假/未知/真）。 -/
def cConstNames : List String := ["TRIT_NEG", "TRIT_UNK", "TRIT_POS"]

/-- Lean 目标方言的常量名（假/未知/真）。 -/
def leanConstNames : List String := ["Trit.neg", "Trit.unk", "Trit.pos"]

/-- 产物正文起止标记。 -/
def beginMarker : String := "trit-body-begin"
def endMarker : String := "trit-body-end"

def allDistinct (xs : List String) : Bool := xs.eraseDups.length == xs.length

def disjoint (xs ys : List String) : Bool := xs.all fun x => !ys.contains x

structure EmitModel : Prop where
  c_ops_count : cOpNames.length = 6
  lean_ops_count : leanOpNames.length = 6
  c_ops_distinct : allDistinct cOpNames = true
  lean_ops_distinct : allDistinct leanOpNames = true
  c_consts_distinct : allDistinct cConstNames = true
  lean_consts_distinct : allDistinct leanConstNames = true
  dialects_disjoint : disjoint cOpNames leanOpNames = true
  consts_disjoint : disjoint cConstNames leanConstNames = true
  markers_distinct : beginMarker ≠ endMarker

end TritFormal.EmitSpec
