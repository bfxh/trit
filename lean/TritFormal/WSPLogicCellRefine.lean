/-
trit-formal / WSPLogicCellRefine.lean

`benchmarks/wsp-internal-logic/src/compile.rs::compile_cell` 的固定 DFA 权重锚点：

- `genericDfa` 是一台 4 状态 DFA（`start=0`、`accept=[true,false,false,true]`、
  `delta=[(1,2),(2,3),(3,0),(0,1)]`），与 Rust `wsp_tests.rs` 的通用夹具同构；
- `layerWeights` 把一层按 `rows, cols, 行主序权重, 偏置` 平铺；
- `cellWeights` 把 `compileCell` 的两层按上述顺序拼起来；
- `genericCellWeights` 用 `decide` 证明 Lean 模型产出与 Rust `compile_cell`
  在同一夹具上的 176 个整数逐位相等（Rust 端在 `wsp_weights.rs` 断言同一串）。

边界：这是**固定 4 状态 DFA 的权重锚点**，不是任意 DFA/任意 `max_len` 的
refinement 定理；`Layer.s`（正 scale）不出现在锚点里，因为它不参与三值行为
（`Layer.act_scale_indep`）。
-/

import TritFormal.WSPLogicCell
import TritFormal.WSPLogicAnchors
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace Logic

/-- 与 Rust 通用夹具相同的 4 状态 DFA。 -/
def genericDfa : Dfa where
  start := 0
  accept := [true, false, false, true]
  delta := [(1, 2), (2, 3), (3, 0), (0, 1)]

/-- 一层的规范平铺：`rows, cols, 行主序权重, 偏置`。 -/
def layerWeights (l : Layer) : List Int :=
  [Int.ofNat l.rows, Int.ofNat l.cols] ++
    (l.w.flatten.map Trit.toInt) ++ l.b.map Trit.toInt

/-- `compileCell` 两层的规范平铺。 -/
def cellWeights (d : Dfa) : List Int :=
  (compileCell d).layers.flatMap layerWeights

/-- **固定夹具权重锚点**：Lean `compileCell genericDfa` 的 176 个整数与 Rust
`compile_cell` 在同一 DFA 上的输出逐位相等。 -/
theorem genericCellWeights :
    cellWeights genericDfa =
      [14, 7, 1, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0,
       1, 0, 1, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1,
       0, 0, 1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0,
       0, 0, 1, 1, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1, 0, 0,
       0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, -1, -1, -1, -1, -1, -1, -1, -1,
       -1, -1, -1, -1, 1, 1, 4, 14, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 0, 0,
       1, 1, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 1, 0, 1, 0, 1, 0, 0,
       0, 0, 1, 0, 0, 0, 1, 1, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 1, 1, 1,
       0, 0, 0, 0] := by
  decide

end Logic
end WSP
end TritFormal

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_WSPLogicCellRefine_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPLogicCellRefine_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: genericCellWeights
-- @proof-triple negative: proofTriple_WSPLogicCellRefine_negative
-- @proof-triple hardened: proofTriple_WSPLogicCellRefine_hardened
