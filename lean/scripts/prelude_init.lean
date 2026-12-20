/-
精简版 `Init` 聚合模块，仅在构建阶段通过 Lake 目标生成本地 `Init.olean`。
默认 prelude 会把整个 `Init.Data`（含 String/Vector/Array/Iterators 等约 105MB olean）
塞进每个模块进程；项目证明只用到其中一小部分，这里显式挑出所需子模块，
其余导入由各文件按需声明。证明内容与内核检查完全不变。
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
import Init.Simproc
import Init.CbvSimproc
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
import Init.Data.List.Basic
import Init.Data.List.Lemmas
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
import Init.Data.String.Legacy
import Init.Data.List.Perm
import Init.Data.List.Pairwise
import Init.Data.List.Nat.Pairwise
import Init.Data.List.FinRange
import Init.Grind.Homo.Extra
import Init.Data.Int.OfNat
import Init.Data.String.Csimp
import Init.Data.Option.Coe
import Init.Data.List.Sort.Lemmas
import Init.Grind.Ordered.Rat
import Init.Data.List.Sort.Impl
import Init.System.IO
