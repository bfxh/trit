/-
精简版 `Init` 聚合模块，仅在构建阶段通过 Lake 目标生成本地 `Init.olean`。
默认 prelude 会把整个 `Init.Data`（含 String/Vector/Array/Iterators 等约 105MB olean）
塞进每个模块进程；项目证明只用到其中一小部分，这里只保留所有证明共享的
核心子模块（约 34MB，含 List/Int/Nat/Omega/基础数组与位向量定义），
String、Rat、Perm/Sort、BitVec/UInt 引理等重模块由各文件按需显式导入。
证明内容与内核检查完全不变。
-/
prelude
import Init.Prelude
import Init.Notation
import Init.Tactics
import Init.TacticsExtra
import Init.ByCases
import Init.RCases
import Init.Core
import Init.Control
import Init.WF
import Init.WFComputable
import Init.WFTactics
import Init.Util
import Init.Dynamic
import Init.MetaTypes
import Init.Meta
import Init.NotationExtra
import Init.SimpLemmas
import Init.PropLemmas
import Init.Hints
import Init.Conv
import Init.Guard
import Init.SizeOfLemmas
import Init.BinderPredicates
import Init.Ext
import Init.Omega
import Init.MacroTrace
import Init.While
import Init.Syntax
import Init.BinderNameHint
import Init.Task
import Init.MethodSpecsSimp
import Init.LawfulBEqTactics
import Init.LetFun
import Init.Data.Nat.Basic
import Init.Data.Nat.Lemmas
import Init.Data.Int.Basic
import Init.Data.Int.Lemmas
import Init.Data.Int.OfNat
import Init.Data.List.Basic
import Init.Data.List.Lemmas
import Init.Data.List.Impl
import Init.Data.BitVec.Basic
import Init.Data.Fin.Basic
import Init.Data.Fin.Lemmas
import Init.Data.Option.Basic
import Init.Data.Option.Lemmas
import Init.Data.UInt.Basic
import Init.Data.Array.Basic
import Init.Data.Array.BasicAux
import Init.Data.Bool
import Init.Data.Sum
import Init.Data.Subtype
import Init.Data.BEq
import Init.Data.Ord.Basic
import Init.Data.Order.Lemmas
import Init.Data.Char.Basic
import Init.Data.Option.Coe
