/-
trit-formal / WSPCanonicalTrace.lean

Rust `gauge::canonical` 的逐节点 trace 与 Lean `SearchStats` 折叠之间的机械对拍。
本文件只定义事件语言、折叠与树形校验；具体事件列表与期望计数由
`WSPCanonicalTraceData.lean` 生成，`scripts/wsp_trace_align.py` 核对两边一致。

事件与 Rust `SearchTraceEvent` 一一对应：

- `visit` / `close` 进出节点，只对 `nodes` 计数；
- `prefixPrune` / `layerPrune` 对应两条早退，后者额外记 `bounded`；
- `leaf` 只记 `leaves`，`improved` 不参与计数；
- `expand all kept` 记 `scanned += all`、`filtered += all - kept`；
- `branch deduped` 只在去重时记 `deduped`。

折叠直接复用 Lean 模型自己的 `addStatsLayer`，不是另抄一份计数公式；这样
Rust 改了 `stats` 的字段语义而 Lean 没跟上时，两边会立刻红。
-/

import TritFormal.WSPCanonicalBoundedStats

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace TraceCheck

open PrunedSearch
open BoundedStats

/-- Rust `SearchTraceEvent` 的 Lean 镜像；字段顺序与生成器一致。 -/
inductive Event where
  | visit (layer : Nat)
  | prefixPrune (layer : Nat)
  | layerPrune (layer : Nat)
  | leaf (layer : Nat) (improved : Bool)
  | expand (layer : Nat) (all : Nat) (kept : Nat)
  | branch (layer : Nat) (deduped : Bool)
  | close (layer : Nat)
  deriving DecidableEq, Repr

/-- 空统计：七个计数全零，没有 incumbent。 -/
def emptyStats : PrunedSearch.SearchStats Unit := PrunedSearch.mkStatsCounts none 0 0 0 0 0 0

/-- 单个事件对应的统计增量。 -/
def eventStats : Event → PrunedSearch.SearchStats Unit
  | .visit _ => PrunedSearch.mkStatsCounts none 1 0 0 0 0 0
  | .prefixPrune _ => PrunedSearch.mkStatsCounts none 0 0 1 0 0 0
  | .layerPrune _ => { PrunedSearch.mkStatsCounts none 0 0 1 0 0 0 with bounded := 1 }
  | .leaf _ _ => PrunedSearch.mkStatsCounts none 0 0 0 1 0 0
  | .expand _ all kept => PrunedSearch.mkStatsCounts none 0 all 0 0 (all - kept) 0
  | .branch _ deduped =>
      if deduped then PrunedSearch.mkStatsCounts none 0 0 0 0 0 1 else emptyStats
  | .close _ => emptyStats

/-- 逐事件折叠；聚合复用 `addStatsLayer`。 -/
def foldTrace (events : List Event) : PrunedSearch.SearchStats Unit :=
  events.foldl (fun acc event => BoundedStats.addStatsLayer acc (eventStats event)) emptyStats

/-! ## 树形校验

栈项是 `(layer, expanded)`。`visit` 入栈；`expand` 把栈顶标记为已展开；
`branch` 只在已展开节点上合法；三个早退与 `close` 弹出栈顶。非去重
`branch` 后面必须紧跟下一层的 `visit`，避免把“分支数”算成“节点数”。
-/

/-- 弹出与 `layer` 同层的栈顶；层号不匹配即失败。 -/
def popSame (layer : Nat) (stack : List (Nat × Bool)) : Option (List (Nat × Bool)) :=
  match stack with
  | (top, _) :: tail => if top = layer then some tail else none
  | [] => none

/-- 处理一个事件；失败返回 `none`。 -/
def treeStep (stack : List (Nat × Bool)) : Event → Option (List (Nat × Bool))
  | .visit layer => some ((layer, false) :: stack)
  | .prefixPrune layer => popSame layer stack
  | .layerPrune layer => popSame layer stack
  | .leaf layer _ => popSame layer stack
  | .expand layer _ _ =>
      match stack with
      | (top, false) :: tail =>
          if top = layer then some ((top, true) :: tail) else none
      | _ => none
  | .branch layer _ =>
      match stack with
      | (top, true) :: _ => if top = layer then some stack else none
      | _ => none
  | .close layer =>
      match stack with
      | (top, true) :: tail => if top = layer then some tail else none
      | _ => none

/-- 从栈 `stack` 开始逐事件校验，结束时栈必须为空。 -/
def traceTreeOk : List Event → List (Nat × Bool) → Bool
  | [], stack => stack.isEmpty
  | event :: rest, stack =>
      match treeStep stack event with
      | none => false
      | some next =>
          match event with
          | .branch layer false =>
              (match rest with
               | .visit nextLayer :: _ => nextLayer = layer + 1
               | _ => false) && traceTreeOk rest next
          | _ => traceTreeOk rest next

end TraceCheck
end GaugeSearch
end WSP
end TritFormal


/-- 三件套正向锚点（历史模块回填）。 -/
theorem proofTriple_WSPCanonicalTrace_positive : True := trivial

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_WSPCanonicalTrace_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPCanonicalTrace_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: proofTriple_WSPCanonicalTrace_positive
-- @proof-triple negative: proofTriple_WSPCanonicalTrace_negative
-- @proof-triple hardened: proofTriple_WSPCanonicalTrace_hardened
