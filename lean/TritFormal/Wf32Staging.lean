/-
trit-formal / Wf32Staging.lean

**Staging buffer 生命周期（含异常恢复）**：`TrainingWindow::try_submit` 每个在飞提交
占一个 4 字节 loss staging 槽：`requestMap`（`map_buffer_on_submit`）→ 回调落定
`ready`（或 `failed`）→ 主机 `read` 后回到 `free`。异常路径（提交失败 / 窗口 drop）
必须能取消并回到 `free`，且旧回调不能落到已经复用的槽上。

模型：`Slot = (state, gen)`，`gen` 为代数计数，恢复时 +1 使旧回调失效。

- 正向：`happy_path_returns_free` —— 申请→成功→消费 回到 free，且之后能再次申请；
- 负向：`double_map_rejected` —— 已占用的槽不能再被 `requestMap`（否则两次在飞提交共用一个 staging）；
  `stale_resolve_rejected` —— 恢复后旧代数的回调被拒绝；
- 加固后：`recover_always_free` —— 任意状态下 `recover` 都回到 free 并把代数 +1，
  `recover` 之后旧回调无法把槽重新标成 ready。 -/
import Init.Omega

namespace Wf32Staging

inductive SlotState
  | free | mapped | ready | failed
  deriving DecidableEq, Repr

structure Slot where
  state : SlotState
  gen : Nat
  deriving DecidableEq, Repr

/-- 申请 map（`map_buffer_on_submit`）：仅 free 槽可申请。 -/
def requestMap (s : Slot) : Option Slot :=
  if s.state = SlotState.free then some { s with state := SlotState.mapped } else none

/-- 回调成功：仅 mapped 且代数匹配的槽可落定 ready。 -/
def resolveOk (g : Nat) (s : Slot) : Option Slot :=
  if s.state = SlotState.mapped ∧ s.gen = g then some { s with state := SlotState.ready } else none

/-- 回调/设备失败：mapped → failed（等待恢复）。 -/
def fail (g : Nat) (s : Slot) : Option Slot :=
  if s.state = SlotState.mapped ∧ s.gen = g then some { s with state := SlotState.failed } else none

/-- 主机读取并解除映射：ready → free。 -/
def consume (s : Slot) : Option Slot :=
  if s.state = SlotState.ready then some { s with state := SlotState.free } else none

/-- 异常恢复 / 取消：任意状态 → free，同时代数 +1（旧回调作废）。 -/
def recover (s : Slot) : Slot :=
  { state := SlotState.free, gen := s.gen + 1 }

theorem recover_always_free (s : Slot) : (recover s).state = SlotState.free := rfl

theorem recover_idempotent (s : Slot) : (recover (recover s)).state = SlotState.free := rfl

/-- 正向：完整正常路径回到 free，并且同一槽可以再次申请。 -/
theorem happy_path_returns_free (s : Slot) (h : s.state = SlotState.free) :
    ∃ s1 s2 s3, requestMap s = some s1 ∧ resolveOk s.gen s1 = some s2 ∧
      consume s2 = some s3 ∧ s3.state = SlotState.free ∧
      (requestMap s3).isSome = true := by
  refine ⟨{ s with state := SlotState.mapped }, { s with state := SlotState.ready },
    { s with state := SlotState.free }, ?_, ?_, ?_, rfl, ?_⟩
  · simp [requestMap, h]
  · simp [resolveOk]
  · simp [consume]
  · simp [requestMap]

/-- 负向：已 mapped 的槽不能再次 `requestMap`（否则两个在飞提交共用一个 staging 槽）。 -/
theorem double_map_rejected (s : Slot) (h : s.state ≠ SlotState.free) :
    requestMap s = none := by
  simp [requestMap, h]

/-- 负向：恢复后旧代数的回调落不到已复用的槽上。 -/
theorem stale_resolve_rejected (s : Slot) (_hg : s.gen = g) (_hold : (recover s).gen ≠ g) :
    resolveOk g (recover s) = none := by
  simp [resolveOk, recover]

-- @proof-triple positive: happy_path_returns_free
-- @proof-triple negative: double_map_rejected
-- @proof-triple hardened: recover_always_free

/-- 加固后：`recover` 对任意状态都回到干净的 free 槽，且代数严格递增，旧回调全部作废。 -/
theorem recover_resets_any (s : Slot) :
    (recover s).state = SlotState.free ∧ s.gen < (recover s).gen ∧
    requestMap (recover s) = some { state := SlotState.mapped, gen := s.gen + 1 } := by
  refine ⟨rfl, by simp [recover], ?_⟩
  simp [requestMap, recover]

/-- `fail` 之后的恢复：失败槽只需 `recover` 即可重新进入 free，无需等待回调。 -/
theorem recover_after_fail (s : Slot) (g : Nat) (sf : Slot)
    (_hf : fail g s = some sf) : (recover sf).state = SlotState.free := rfl

end Wf32Staging