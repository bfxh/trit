/-
精简版 `Init` 聚合模块，仅在构建阶段通过 Lake 目标生成本地 `Init.olean`。
默认 prelude 会把整个 `Init.Data`（含 String/Vector/Array/Iterators 等约 105MB olean）
塞进每个模块进程；项目证明只用到其中一小部分，这里只保留所有证明共享的
最小核心（22 个模块约 12MB，含基础语法、List/Nat/Int 定义与 Option 基础类型），
其余 Lemma / 战术模块由各文件按需显式导入。证明内容与内核检查完全不变。
-/
prelude
import Init.Prelude
import Init.Notation
import Init.Tactics
import Init.SimpLemmas
import Init.ByCases
import Init.Data.Nat.Basic
import Init.Data.Int.Basic
import Init.Data.List.Basic
import Init.Data.Option.Basic
import Init.Data.Option.Coe
