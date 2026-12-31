/-
trit-formal / Spec/SkeletonSpec.lean

**规格隔离层**：`trit-ir::skeleton` 的隔离契约。
`crates/trit-ir/src/skeleton.rs` 把证书节点表压成一行 `var:a;const:2;and:0,1`。

模型口径（解析边界全部在 Rust 锚点与文档里显式声明）：
- 输入 `lines : List Line`，`Line` 是已经过 `lines().map(trim).filter(!empty)`
  且按空白切成 token 的非空行；`Word` 是 ASCII/UTF-8 字节串（token）。
  行拆分、trim、空白切词和 `usize` 词法细节由
  `crates/trit-ir/tests/skeleton_anchor.rs` 的真实 Rust 断言承接；
- 首个 `nodes <count>` 行由 `isHeaderLine` / `parseHeaderTokens` 建模：
  必须恰有两个 token（与 `strip_prefix("nodes ")?.trim().parse()` 一致），
  且第 3+ token 会让解析失败；
- 紧随其后的 `count` 行交给 `renderRow`：`var`/`const`/`not` 取第 3 个
  token，其余算子要求第 4 个 token，以 `;` 连接；任一失败返回 `none`。
- 不建模 `head + 1 + count` 的 usize 加法溢出（极端 count 由 Rust 侧
  的实际调用/锚点约束）；模型按数学 `Nat` 切片。
-/

import Init.NotationExtra
import Init.PropLemmas

namespace TritFormal
namespace SkeletonSpec

/-- token / 输出行：ASCII/UTF-8 码点列表（与 Rust 字节串一一对应的抽象）。 -/
abbrev Word := List Nat

/-- 一行已经空白切分的 token 列表。 -/
abbrev Line := List Word

def sVar : Word := [118, 97, 114]          -- "var"
def sConst : Word := [99, 111, 110, 115, 116] -- "const"
def sNot : Word := [110, 111, 116]        -- "not"
def sNodes : Word := [110, 111, 100, 101, 115] -- "nodes"

/-- 十进制 ASCII 字节串解析；空串或含非数字返回 `none`。 -/
def parseDecGo (acc : Nat) : Word → Option Nat
  | [] => some acc
  | b :: rest =>
      if 48 ≤ b ∧ b ≤ 57 then
        parseDecGo (acc * 10 + (b - 48)) rest
      else
        none

def parseNatWord (w : Word) : Option Nat :=
  match w with
  | [] => none
  | _ => parseDecGo 0 w

/-- `nodes <count>` 头行判定：trim 后 `starts_with("nodes ")` 等价于
首 token 是 `nodes` 且至少还有一个 token。 -/
def isHeaderLine : Line → Bool
  | a :: _ :: _ => a = sNodes
  | _ => false

/-- 头行解析：恰好两个 token，第一个必须是 `nodes`，第二个是十进制数。 -/
def parseHeaderTokens (line : Line) : Option Nat :=
  match line with
  | [a, b] => if a = sNodes then parseNatWord b else none
  | _ => none

/-- 找第一行 `nodes ...`，返回该行以及其后的所有行。 -/
def findHeaderLine : List Line → Option (Line × List Line)
  | [] => none
  | l :: ls =>
      if isHeaderLine l then
        some (l, ls)
      else
        findHeaderLine ls

/-- 取恰好 `n` 行；不足返回 `none`。 -/
def takeExact : Nat → List Line → Option (List Line)
  | 0, _ => some []
  | _ + 1, [] => none
  | n + 1, x :: xs =>
      match takeExact n xs with
      | some ys => some (x :: ys)
      | none => none

/-- 单行的规范化视图。 -/
def renderRow (toks : Line) : Option Word :=
  match toks with
  | _ :: kind :: a :: rest =>
      if kind = sVar then
        some (sVar ++ [58] ++ a)        -- var:<a>
      else if kind = sConst then
        some (sConst ++ [58] ++ a)      -- const:<a>
      else if kind = sNot then
        some (sNot ++ [58] ++ a)        -- not:<a>
      else
        match rest with
        | b :: _ => some (kind ++ [58] ++ a ++ [44] ++ b) -- <op>:<a>,<b>
        | [] => none
  | _ => none

/-- `renderRow` 的声明式形状谓词。 -/
def RenderRowShape (row : Line) (out : Word) : Prop :=
  match row with
  | _ :: kind :: a :: rest =>
      if kind = sVar then
        out = sVar ++ [58] ++ a
      else if kind = sConst then
        out = sConst ++ [58] ++ a
      else if kind = sNot then
        out = sNot ++ [58] ++ a
      else
        match rest with
        | b :: _ => out = kind ++ [58] ++ a ++ [44] ++ b
        | [] => False
  | _ => False

/-- 渲染所有行；顺序保持，任一失败整体失败。 -/
def renderRowsGo : List Line → Option (List Word)
  | [] => some []
  | r :: rs =>
      match renderRow r, renderRowsGo rs with
      | some out, some outs => some (out :: outs)
      | _, _ => none

/-- 用 `;` 连接各行输出。 -/
def joinSemi : List Word → Word
  | [] => []
  | [x] => x
  | x :: xs => x ++ [59] ++ joinSemi xs

/-- `skeleton` 在已规范化行列表上的模型。 -/
def skeletonLines (lines : List Line) : Option Word :=
  match findHeaderLine lines with
  | none => none
  | some (line, rest) =>
      match parseHeaderTokens line with
      | none => none
      | some count =>
          match takeExact count rest with
          | none => none
          | some rows =>
              match renderRowsGo rows with
              | none => none
              | some outs => some (joinSemi outs)

/-- 顶层分解的见证（`Type`，可携带行/列数据）。 -/
structure SkeletonWitness (lines : List Line) (out : Word) : Type where
  line : Line
  rest : List Line
  count : Nat
  rows : List Line
  outs : List Word
  header : findHeaderLine lines = some (line, rest)
  parse : parseHeaderTokens line = some count
  take : takeExact count rest = some rows
  render : renderRowsGo rows = some outs
  output : out = joinSemi outs

/-- 顶层结果的声明式分解（`Prop` 包装）。 -/
def SkeletonDecomp (lines : List Line) (out : Word) : Prop :=
  Nonempty (SkeletonWitness lines out)

/-- 行模型的可观测规律集合（refinement 契约）。 -/
structure SkeletonRefines (lines : List Line) : Prop where
  /-- 顶层结果与“头行 + 计数 + 足够行 + 全部可渲染”的声明式分解等价。 -/
  skeleton_some_iff : ∀ out, skeletonLines lines = some out ↔ SkeletonDecomp lines out
  /-- 单行渲染的精确形状。 -/
  renderRow_shape : ∀ row out, renderRow row = some out ↔ RenderRowShape row out
  /-- `takeExact` 成功时长度恰为请求数。 -/
  take_length : ∀ n xs ys, takeExact n xs = some ys → ys.length = n
  /-- 渲染成功时输出行数保持不变。 -/
  render_length : ∀ rows outs, renderRowsGo rows = some outs → outs.length = rows.length

end SkeletonSpec
end TritFormal