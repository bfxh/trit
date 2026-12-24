/-
trit-formal / Spec/PipelineSpec.lean

**规格隔离层**：这里只放 `trit-ir::passes::Pipeline::{run, run_verified}`
编排层的纯契约，不放任何 `theorem`、`lemma`、`axiom`、`partial` 或证明脚本。
`PipelineRefines.lean` 负责证明任意满足局部 sound/non-growth 的 pass 序列。

规格口径：
- `PassModel` 抽象单个 pass：`apply` 返回 `none` 表示不变，`some y` 表示重写；
  `size` 是节点数（Rust `Ir::node_count`）；
- `run` 镜像 `Pipeline::run_inner` 的循环顺序：每个 pass 都产出一条
  `PassReport`，未改写时 `nodes_before = nodes_after`，`rewrites` 使用
  饱和减法；`run_verified` 只在中间插入独立复核，成功路径的节点表与
  `run` 相同，因此同一契约覆盖两个入口；
- `PipelineRefines` 只约束编排层：最终输出与输入同语义、报告条数与名字顺序
  和 pass 列表一致；局部 pass 的语义/大小证明由各 pass 自己的条目提供；
- `ReportsBounded` 约束每条报告的节点数不增。
-/
import TritFormal.IrSemantics

namespace TritFormal
namespace PipelineSpec

open IrCert IrSemantics

/-- 单个 IR pass 的抽象模型；`apply = none` 表示 fixpoint 未改写。 -/
structure PassModel (α : Type) where
  name : String
  apply : α → Option α
  size : α → Nat

/-- 单条 pass 报告；字段与 Rust `PassReport` 对应。 -/
structure PassReport where
  name : String
  nodes_before : Nat
  nodes_after : Nat
  rewrites : Nat

/-- 顺序执行 pass 列表并收集报告，镜像 `Pipeline::run_inner` 的主循环。 -/
def run : List (PassModel α) → α → α × List PassReport
  | [], x => (x, [])
  | p :: ps, x =>
      let before := p.size x
      match p.apply x with
      | none =>
          let rest := run ps x
          (rest.1, { name := p.name, nodes_before := before,
                     nodes_after := before, rewrites := before - before } :: rest.2)
      | some y =>
          let rest := run ps y
          (rest.1, { name := p.name, nodes_before := before,
                     nodes_after := p.size y, rewrites := before - p.size y } :: rest.2)

/-- 两个对象在任意赋值下同值。 -/
def SemEq (eval : α → List Ternary → Ternary) (x y : α) : Prop :=
  ∀ assign : List Ternary, eval x assign = eval y assign

/-- 单个 pass 的局部语义保持前提。 -/
def PassSound (eval : α → List Ternary → Ternary) (p : PassModel α) : Prop :=
  ∀ x y, p.apply x = some y → SemEq eval x y

/-- 单个 pass 的局部节点数不增前提。 -/
def PassNoGrow (p : PassModel α) : Prop :=
  ∀ x y, p.apply x = some y → p.size y ≤ p.size x

/-- 编排层契约：输出同语义、报告条数与名字顺序与 pass 列表一致。 -/
structure PipelineRefines (eval : α → List Ternary → Ternary)
    (passes : List (PassModel α)) (input output : α) (reports : List PassReport) : Prop where
  sem : SemEq eval input output
  reports_len : reports.length = passes.length
  reports_names : reports.map (fun r => r.name) = passes.map (fun p => p.name)

/-- 每条报告的节点数不增。 -/
def ReportsBounded (reports : List PassReport) : Prop :=
  ∀ r ∈ reports, r.nodes_after ≤ r.nodes_before

end PipelineSpec
end TritFormal