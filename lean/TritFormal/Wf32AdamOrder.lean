/-
trit-formal / Wf32AdamOrder.lean

**Adam 更新与权重回写的次序**：`block/training.wgsl` 的 `adam_projection`（以及
`adam.wgsl` / `train_block/small.rs` 的 `AdamDev::encode`）必须在同一次提交里
「先用新梯度更新 m、v，再用新的 m'、v' 更新 w，最后才把 w 回写」，否则会读回旧的
权重或旧的动量。本模块把这个次序形式化：

- `step upd s g`：正确次序 —— `m' = m+g`，`v' = v+g²`，`w' = upd w m' v'`；
- `staleStep upd s g`：错误次序 —— 先用旧 `m`、`v` 更新 `w`，再更新 `m`、`v`；
- `writeback s`：回写动作（读取状态里的 `w`）。

正向：`writeback (step upd s g)` 读到新权重；`moments_independent_of_upd` 说明动量
更新的次序与 `upd` 的实现无关；`two_steps` 展开两步折叠。
负向：`stale_step_differs` 给出具体反例（`upd w m v = w+m+v`，初态全 0，`g=1` 时
正确得到 `w=2`，错误次序得到 `w=0`）。
加固后：`early_writeback_misses_update` 证明只要更新真的改变权重，回写在更新之前
就一定写不到新值。 -/
import Init.Omega

namespace Wf32AdamOrder

structure AdamState where
  w : Int
  m : Int
  v : Int
  deriving DecidableEq, Repr

/-- 权重更新函数：`(w, m', v') → w'`（对应 WGSL 里 bias-correct + `w -= lr·m'/√v'` 的合体）。 -/
abbrev Upd := Int → Int → Int → Int

/-- 正确次序：先更新一阶/二阶动量，再用新动量算新权重。 -/
def step (upd : Upd) (s : AdamState) (g : Int) : AdamState :=
  let m' := s.m + g
  let v' := s.v + g * g
  { w := upd s.w m' v', m := m', v := v' }

/-- 错误次序（WAR 冒险的抽象）：先用旧动量改权重，再更新动量。 -/
def staleStep (upd : Upd) (s : AdamState) (g : Int) : AdamState :=
  { w := upd s.w s.m s.v, m := s.m + g, v := s.v + g * g }

/-- 权重回写：读状态里的 `w` 写回设备缓冲。 -/
def writeback (s : AdamState) : Int := s.w

/-- 正向：正确次序下回写读到的是用新动量算出的权重。 -/
theorem writeback_reads_new_w (upd : Upd) (s : AdamState) (g : Int) :
    writeback (step upd s g) = upd s.w (s.m + g) (s.v + g * g) := rfl

/-- 动量更新不依赖 `upd` 的写法：只要次序对，m/v 永远先被更新。 -/
theorem moments_independent_of_upd (upd upd' : Upd) (s : AdamState) (g : Int) :
    (step upd s g).m = (step upd' s g).m ∧ (step upd s g).v = (step upd' s g).v := by
  simp [step]

/-- 两步折叠展开（对应 `Trainer` 的 `project(...).adam` 连续两次运行）。 -/
theorem two_steps (upd : Upd) (s : AdamState) (g1 g2 : Int) :
    step upd (step upd s g1) g2 =
      { w := upd (upd s.w (s.m + g1) (s.v + g1 * g1))
                  (s.m + g1 + g2) (s.v + g1 * g1 + g2 * g2),
        m := s.m + g1 + g2, v := s.v + g1 * g1 + g2 * g2 } := rfl

-- @proof-triple positive: writeback_reads_new_w
-- @proof-triple negative: stale_step_differs
-- @proof-triple hardened: early_writeback_misses_update

/-- **负向定理**：错误次序真的会算出不同的权重（`upd w m v = w+m+v`，`s=0`，`g=1`：
正确 `w=2`，错误 `w=0`）。 -/
theorem stale_step_differs :
    ∃ (upd : Upd) (s : AdamState) (g : Int), staleStep upd s g ≠ step upd s g := by
  refine ⟨fun w m v => w + m + v, ⟨0, 0, 0⟩, 1, ?_⟩
  decide

/-- **加固后**：只要本次更新真的改变权重，回写在更新之前（读到旧 `w`）就一定写不到新值。 -/
theorem early_writeback_misses_update (upd : Upd) (s : AdamState) (g : Int)
    (h : upd s.w (s.m + g) (s.v + g * g) ≠ s.w) :
    writeback s ≠ writeback (step upd s g) := by
  show s.w ≠ upd s.w (s.m + g) (s.v + g * g)
  exact fun he => h he.symm

/-- 推论：权重回写之后再做 checkpoint，读到的就是更新后的权重（`Small::sync` 的语义）。 -/
theorem checkpoint_after_update (upd : Upd) (s : AdamState) (g : Int) :
    writeback (step upd s g) = (step upd s g).w := rfl

end Wf32AdamOrder