/-
trit-formal / WSPCanonicalComposeRules.lean

Rust `compose_rules` 的通用模型，以及它与 `foldSeqRules` 在任意规则表上的等价。

Rust 侧（`crates/trit-wspace/src/gauge/canonical.rs`）是：

    fn compose_rules(mut rules: Vec<GaugeRule>) -> GaugeRule {
        if rules.is_empty() { return GaugeRule::Nop; }
        let first = rules.remove(0);
        rules.into_iter().fold(first, |first, second| GaugeRule::Seq {
            first: Box::new(first),
            second: Box::new(second),
        })
    }

即“空表 → `Nop`；否则首元素作种子，余下左折叠 `Seq`”。本文件把这个带空表检查的
过程写成 `composeFrom`（`Option` 累加器正是 `is_empty` 分支的类型化），再证它与
`WSPCanonicalStateSearch.foldSeqRules` 的“首元素即种子”写法在任意规则表上结构相等，
于是 `WSPCanonicalTraceData.fixture_composed_rule_matches_fold` 从具体小网降级为特例。

顺带给出渲染器（`lean_trace_rules.rs`）依赖的两条结构事实：

* `composeRules_concat`：表尾追加一个原子，等于在外层再套一个 `seq`，所以树是左嵌套；
* `composeRules_atomCount`：树的原子叶子数等于各元素原子数之和；对
  `RuleTrace.decodeRules` 出来的原子表，叶子数恰为原子个数。

边界：`composeFrom` 只建模 Rust 的折叠结构与空表分支，不涉及 `SetScale` 的 f32 有限性、
`bias` / `resid` 的逐位检查；那些仍属 `#10` 的未证明面。
-/

import TritFormal.WSPCanonicalRuleTrace
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace ComposeRules

open GaugeDsl
open StateSearch
open RuleTrace

/-- `compose_rules` 的累加器状态：`none` 对应 Rust 的 `rules.is_empty()` 分支
（还没见过任何规则），`some acc` 表示前面的规则已折成 `acc`。 -/
def composeFrom : Option GaugeRule → List GaugeRule → GaugeRule
  | none, [] => .nop
  | some acc, [] => acc
  | none, r :: rs => composeFrom (some r) rs
  | some acc, r :: rs => composeFrom (some (GaugeRule.seq acc r)) rs

/-- Rust `compose_rules` 的 Lean 模型。 -/
def composeRules (rules : List GaugeRule) : GaugeRule := composeFrom none rules

theorem composeRules_nil : composeRules [] = .nop := rfl

theorem composeRules_singleton (r : GaugeRule) : composeRules [r] = r := rfl

/-- 一旦有种子，`composeFrom` 就是左折叠。 -/
theorem composeFrom_some (acc : GaugeRule) (rs : List GaugeRule) :
    composeFrom (some acc) rs = rs.foldl (fun a b => GaugeRule.seq a b) acc := by
  induction rs generalizing acc with
  | nil => rfl
  | cons r rs ih =>
      simp only [composeFrom, List.foldl_cons]
      exact ih (GaugeRule.seq acc r)

/-- 非空表的 `composeRules` 就是“首元素作种子 + 左折叠”，即渲染器所说的左嵌套。 -/
theorem composeRules_cons_eq_foldl (r : GaugeRule) (rs : List GaugeRule) :
    composeRules (r :: rs) = rs.foldl (fun a b => GaugeRule.seq a b) r := by
  simp only [composeRules, composeFrom, composeFrom_some]

/-- **通用等价**：Rust `compose_rules` 与 `foldSeqRules` 在任意规则表上结构相同。 -/
theorem composeRules_eq_foldSeqRules (rules : List GaugeRule) :
    composeRules rules = foldSeqRules rules := by
  cases rules with
  | nil => rfl
  | cons r rs =>
      rw [composeRules_cons_eq_foldl]
      rfl

/-- 语义：`compose_rules` 折出的单条规则与逐条执行完全一致。 -/
theorem composeRules_apply (rules : List GaugeRule) (n : Net) :
    (composeRules rules).apply n = applyRules rules n := by
  rw [composeRules_eq_foldSeqRules, foldSeqRules_apply]

/-- 表尾追加一个原子 = 在外层再套一个 `seq`：Rust 渲染出的 `Seq` 树是左嵌套。 -/
theorem composeRules_concat (r : GaugeRule) (rs : List GaugeRule) (last : GaugeRule) :
    composeRules (r :: (rs ++ [last])) = GaugeRule.seq (composeRules (r :: rs)) last := by
  simp only [composeRules_cons_eq_foldl, List.foldl_append, List.foldl_cons, List.foldl_nil]

/-- 非空表的追加形式，省去显式的首元素。 -/
theorem composeRules_concat_of_ne_nil {rules : List GaugeRule} (h : rules ≠ [])
    (last : GaugeRule) :
    composeRules (rules ++ [last]) = GaugeRule.seq (composeRules rules) last := by
  obtain ⟨r, rs, rfl⟩ := List.exists_cons_of_ne_nil h
  exact composeRules_concat r rs last

/-- 整段 `RulesSafeL` ⇒ `composeRules` 折出的单条规则 `Safe`。这是
`rulesSafeL_foldSeqRules_safe` 在 Rust `compose_rules` 命名下的重述。 -/
theorem rulesSafeL_composeRules_safe (rules : List GaugeRule) (L : List Layer)
    (x : List Trit) (h : GaugeRuleSafe.RulesSafeL rules L x) :
    (composeRules rules).Safe (⟨L⟩ : Net) x := by
  rw [composeRules_eq_foldSeqRules]
  exact rulesSafeL_foldSeqRules_safe rules L x h

/-- 规则树的原子叶子数：`nop` 计 0，`seq` 相加，其余构造子计 1。 -/
def atomCount : GaugeRule → Nat
  | .nop => 0
  | .seq a b => atomCount a + atomCount b
  | _ => 1

/-- 左折叠的叶子数 = 种子叶子数 + 各元素叶子数之和。 -/
theorem atomCount_foldl_seq (rs : List GaugeRule) (acc : GaugeRule) :
    atomCount (rs.foldl (fun a b => GaugeRule.seq a b) acc) =
      atomCount acc + (rs.map atomCount).sum := by
  induction rs generalizing acc with
  | nil => simp
  | cons r rs ih =>
      rw [List.foldl_cons, ih (GaugeRule.seq acc r)]
      simp only [atomCount, List.map_cons, List.sum_cons]
      omega

/-- `compose_rules` 折出的树的叶子数等于各元素原子数之和。 -/
theorem composeRules_atomCount (rules : List GaugeRule) :
    atomCount (composeRules rules) = (rules.map atomCount).sum := by
  cases rules with
  | nil => rfl
  | cons r rs =>
      rw [composeRules_cons_eq_foldl, atomCount_foldl_seq]
      rfl

/-- 全是单原子时，叶子数就是表长。 -/
theorem sum_map_atomCount_eq_length (rules : List GaugeRule)
    (h : ∀ r ∈ rules, atomCount r = 1) :
    (rules.map atomCount).sum = rules.length := by
  induction rules with
  | nil => rfl
  | cons r rs ih =>
      simp only [List.map_cons, List.sum_cons, List.length_cons]
      rw [h r (by simp), ih (fun s hs => h s (by simp [hs]))]
      omega

/-- 原子表的 `compose_rules` 树恰有 `rules.length` 个叶子。 -/
theorem composeRules_atomCount_of_atoms (rules : List GaugeRule)
    (h : ∀ r ∈ rules, atomCount r = 1) :
    atomCount (composeRules rules) = rules.length := by
  rw [composeRules_atomCount, sum_map_atomCount_eq_length rules h]

/-- 原子编码的叶子数恒为 1。 -/
theorem toGaugeRule_atomCount (a : RuleAtom) : atomCount a.toGaugeRule = 1 := by
  cases a <;> rfl

/-- 原子表的 `compose_rules` 树恰有 `atoms.length` 个叶子：Rust 渲染器一个原子套一层
`Seq`，叶子数必须与原子数相等。 -/
theorem decodeRules_atomCount (atoms : List RuleAtom) :
    atomCount (composeRules (decodeRules atoms)) = atoms.length := by
  rw [composeRules_atomCount_of_atoms]
  · simp [decodeRules]
  · intro r hr
    obtain ⟨a, _, rfl⟩ := List.mem_map.mp hr
    exact toGaugeRule_atomCount a

/-- 任意原子表：`composeRules` 与 `foldSeqRules` 在解码后的规则表上一致，
`fixture_composed_rule_matches_fold` 是它的特例。 -/
theorem composeRules_decodeRules (atoms : List RuleAtom) :
    composeRules (decodeRules atoms) = foldSeqRules (decodeRules atoms) :=
  composeRules_eq_foldSeqRules _

end ComposeRules
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: sum_map_atomCount_eq_length
-- @proof-triple negative: composeRules_concat_of_ne_nil
-- @proof-triple hardened: rulesSafeL_composeRules_safe
