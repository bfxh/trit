/-
trit-formal / WSPPatchDsl.lean

`WSPPatchTx.lean` 把补丁做成事务，`WSPDiff.lean` 证了 `diff` 的充分性；本文件把
“改权重”抬成一个小的、可组合的 edit DSL，并给每条规则自己的语义定理。

DSL 只有四种规则：

- `nop`：什么都不改；
- `write i t`：把坐标 `i` 写成 `t`；
- `diffTo target`：用 `diff` 从当前状态生成到 `target` 的最小逐点补丁；
- `seq r₁ r₂`：先执行 `r₁`，再在结果上执行 `r₂`。

`Rule.apply` 是规则的直接语义，`Rule.patch` 是它对应的 `Patch`。核心桥
`apply_eq_applyAux_patch` 证明两者逐坐标一致，所以规则可以直接走 `Tx.run`
的事务（校验、应用、后置、回滚）。

每条规则的可预测性：

- `nop` / `write` 同值：状态逐坐标不变；
- `write` 异值：只有目标坐标变，其余坐标原样（frame）；
- `diffTo`：等长时恰好到达 `target`，不是“看起来像”的补丁；
- `seq`：组合语义 = 先 `r₁` 后 `r₂`。

未覆盖：`SwapRows` / `NegateRow` / `SetTile` / `SetScale` 等 Rust 行级/tile 级
编辑还没有进 DSL；当前只做逐点 `SetTrit` 语义。也没有 Rust 侧 DSL 解析器。
-/

import TritFormal.WSPDiff
import Init.RCases

namespace TritFormal
namespace WSP
namespace Tx

/-- 可组合的逐点编辑规则。 -/
inductive Rule where
  /-- 空规则。 -/
  | nop
  /-- 把坐标 `i` 写成 `t`。 -/
  | write (i : Nat) (t : Trit)
  /-- 从当前状态差分到 `target`。 -/
  | diffTo (target : State)
  /-- 先 `first`，再 `second`。 -/
  | seq (first second : Rule)

namespace Rule

/-- 规则的直接语义。 -/
def apply : Rule → State → State
  | .nop, s => s
  | .write i t, s => set s i t
  | .diffTo target, s => (applyAux s (diff s target)).1
  | .seq first second, s => second.apply (first.apply s)

/-- 规则对应的逐点补丁；`seq` 的第二段作用在第一段的结果上。 -/
def patch : Rule → State → Patch
  | .nop, _ => []
  | .write i t, _ => [(i, t)]
  | .diffTo target, s => diff s target
  | .seq first second, s => first.patch s ++ second.patch (first.apply s)

/-- 规则语义与它的补丁在事务层完全一致。 -/
theorem apply_eq_applyAux_patch (r : Rule) (s : State) :
    r.apply s = (applyAux s (r.patch s)).1 := by
  induction r generalizing s with
  | nop => rfl
  | write i t => rfl
  | diffTo target => rfl
  | seq first second ihFirst ihSecond =>
      simp only [apply, patch]
      rw [applyAux_append]
      rw [ihFirst s]
      rw [ihSecond (applyAux s (first.patch s)).1]

/-- `nop` 是恒等。 -/
theorem apply_nop (s : State) : (Rule.nop).apply s = s := rfl

/-- `write` 的直接语义就是 `set`。 -/
theorem apply_write (s : State) (i : Nat) (t : Trit) :
    (Rule.write i t).apply s = set s i t := rfl

/-- `write` 到当前值：状态逐坐标不变，是一条**语义保持**规则。 -/
theorem apply_write_same (s : State) (i : Nat) (t : Trit)
    (h : t = getD s i .Unknown) :
    (Rule.write i t).apply s = s := by
  rw [apply_write, h]
  exact set_getD_self s i .Unknown

/-- `write` 的 frame：除了目标坐标 `i`，其它坐标都保持原值。 -/
theorem apply_write_get?_ne (s : State) (i j : Nat) (t : Trit) (h : j ≠ i) :
    get ((Rule.write i t).apply s) j = get s j := by
  simp only [apply_write, set]
  exact get_set_ne s i j t h

/-- `diffTo` 在等长时恰好到达目标状态。 -/
theorem apply_diffTo (s target : State) (hlen : s.length = target.length) :
    (Rule.diffTo target).apply s = target := by
  simp only [apply]
  exact diff_spec s target hlen

/-- `seq` 的组合语义：先 `first` 后 `second`。 -/
theorem apply_seq (first second : Rule) (s : State) :
    (Rule.seq first second).apply s = second.apply (first.apply s) := rfl

/-- 规则补丁的坐标就是规则会碰的坐标；`nop` / `diffTo` 的补丁由定义给出。 -/
theorem patch_nop (s : State) : (Rule.nop).patch s = [] := rfl

/-- `write` 的补丁只有一条。 -/
theorem patch_write (s : State) (i : Nat) (t : Trit) :
    (Rule.write i t).patch s = [(i, t)] := rfl

/-- `diffTo` 的补丁就是 `diff`。 -/
theorem patch_diffTo (s target : State) :
    (Rule.diffTo target).patch s = diff s target := rfl

/-- `seq` 的补丁是两段顺序拼接。 -/
theorem patch_seq (first second : Rule) (s : State) :
    (Rule.seq first second).patch s = first.patch s ++ second.patch (first.apply s) := rfl

/-- 规则执行：直接走 `WSPPatchTx` 的事务入口。 -/
def run (r : Rule) (s : State) (post : State → Bool) : Report :=
  Tx.run s (r.patch s) post

/-- 规则在事务层成功时，最终状态就是 `Rule.apply` 的结果。 -/
theorem run_applied_final (r : Rule) (s : State) (post : State → Bool)
    (ha : (r.run s post).applied = true) (hr : (r.run s post).rolledBack = false) :
    (r.run s post).final = r.apply s := by
  unfold run
  rw [Tx.run_applied_final s (r.patch s) post ha hr]
  exact (apply_eq_applyAux_patch r s).symm

/-- 规则在事务层成功时，后置条件确实成立。 -/
theorem run_after_ok (r : Rule) (s : State) (post : State → Bool)
    (ha : (r.run s post).applied = true) (hr : (r.run s post).rolledBack = false) :
    post (r.run s post).final = true := by
  unfold run
  exact Tx.run_after_ok s (r.patch s) post ha hr

/-- 规则执行最终只可能是原状态或规则语义结果；失败/回滚不会留下半改状态。 -/
theorem run_final_cases (r : Rule) (s : State) (post : State → Bool) :
    (r.run s post).final = s ∨ (r.run s post).final = r.apply s := by
  unfold run
  have h := Tx.run_final_cases s (r.patch s) post
  rcases h with h | h
  · exact Or.inl h
  · exact Or.inr (by simpa [apply_eq_applyAux_patch r s] using h)

/-! ## 6. 实现侧锚点 -/

/-- `program_xor` 那条“把 layer0/row0/col0 改成 0”的规则版。 -/
def xorBreakRule : Rule := .write 0 .Unknown

/-- 规则编译出的补丁，逐项等于 `WSPPatchTx.breakPatch`。 -/
theorem xorBreakRule_patch :
    (Rule.write 0 .Unknown).patch xorState = breakPatch := by
  decide

/-- 规则语义与既有事务补丁的施加结果逐坐标相同。 -/
theorem xorBreakRule_apply :
    (Rule.write 0 .Unknown).apply xorState = (applyAux xorState breakPatch).1 := by
  decide

/-- 先破坏一格、再差分回原状态：规则组合语义回到原状态。 -/
theorem xorRestoreRule_apply :
    (Rule.seq (Rule.write 0 .Unknown) (Rule.diffTo xorState)).apply xorState = xorState := by
  simp only [Rule.apply_seq, Rule.apply_write]
  have hlen : (set xorState 0 .Unknown).length = xorState.length := by
    simp [set]
  rw [Rule.apply_diffTo (set xorState 0 .Unknown) xorState hlen]

end Rule
end Tx
end WSP
end TritFormal

-- @proof-triple positive: apply_eq_applyAux_patch
-- @proof-triple negative: apply_write_get
-- @proof-triple hardened: run_after_ok
