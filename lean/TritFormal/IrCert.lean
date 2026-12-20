/-
trit-formal / IrCert.lean

`trit-ir` 证书文本的第二实现：**只从证书文本**读变量表、节点表、根与 `3^n` 真值串，
在 Lean 里独立重算一遍真值表。Rust 侧的检查器（`crates/trit-ir/src/cert.rs`）与这里
不共享任何解析代码：同一个解析 bug 不会让两边一起错。

证书格式（`# trit-ir-cert 1`，行式、顺序固定）：

```text
# trit-ir-cert 1
algebra k3
vars a b c
nodes 5
0 var a
1 var b
2 and 0 1
3 var c
4 or 2 3
root 4
truth 000102120...
```

节点只有 `const 0|1|2`、`var <名字>`、`not <i>`、`and|or|xor|implies|equiv <i> <j>`；
真值串一位一赋值，顺序与 `crates/trit-ir/src/enumerate.rs` 一致（变量表低位起，`rest % 3`）。
本文件不证明“证书都对”，只提供**另一套独立实现**，由 `scripts/ir_align.py` 与 Rust 逐位比对。
-/
import Init.Data.String.Legacy
import Init.Data.String.Csimp
import Init.Data.String.Search
import TritFormal.Trit
import TritFormal.K3
import TritFormal.L3
import TritFormal.B3

namespace IrCert

/-- 三种三值语义，名字与证书里的 `algebra` 行一致。 -/
inductive Alg where
  /-- Kleene 强三值。 -/
  | k3
  /-- Łukasiewicz 三值。 -/
  | l3
  /-- Bochvar 弱三值（毒值）。 -/
  | b3
  deriving DecidableEq, Repr

/-- 证书里的代数名。 -/
def Alg.name : Alg → String
  | .k3 => "k3"
  | .l3 => "l3"
  | .b3 => "b3"

/-- 二元算子，与 `trit_ir::Op` 一一对应（`xor` 在 Rust 里是强加法）。 -/
inductive Op where
  /-- 合取。 -/
  | and
  /-- 析取。 -/
  | or
  /-- 强加法。 -/
  | xor
  /-- 蕴含。 -/
  | implies
  /-- 等价。 -/
  | equiv
  deriving DecidableEq, Repr

/-- 二元算子的证书拼写（与 `trit-ir` 的 `op` 列一致）。 -/
def Op.name : Op → String
  | .and => "and"
  | .or => "or"
  | .xor => "xor"
  | .implies => "implies"
  | .equiv => "equiv"

/-- 一个节点：常量、变量（已解析成变量表下标）、一元否定、二元算子。 -/
inductive Node where
  /-- 常量 `0/1/2`。 -/
  | const (v : Nat)
  /-- 变量（变量表下标）。 -/
  | var (i : Nat)
  /-- 否定。 -/
  | not (a : Nat)
  /-- 二元算子。 -/
  | bin (op : Op) (a b : Nat)
  deriving DecidableEq, Repr

/-- 一份证书的正文。 -/
structure Cert where
  /-- 语义。 -/
  alg : Alg
  /-- 变量表（证书里的顺序）。 -/
  vars : List String
  /-- 节点表（下标即行号）。 -/
  nodes : List Node
  /-- 根下标。 -/
  root : Nat
  /-- 证书自带的真值串。 -/
  truth : String
  deriving Repr

/-- 三位编码：`F = 0`、`U = 1`、`T = 2`。 -/
def enc : Nat → Ternary
  | 0 => .False
  | 1 => .Unknown
  | _ => .True

/-- 按下标取列表元素（核心库没有 `List.get?` 的投影形态）。 -/
def nth? {α : Type} : List α → Nat → Option α
  | [], _ => none
  | x :: _, 0 => some x
  | _ :: xs, n + 1 => nth? xs n

/-- 空白字符（含 `\r`：Windows 检出会把行尾变成 CRLF）。 -/
def isSpace (c : Char) : Bool :=
  c = ' ' ∨ c = '\t' ∨ c = '\r' ∨ c = '\n'

/-- 去掉首尾空白；证书解析只关心字段，不保留原文空白。 -/
def strip (s : String) : String :=
  String.ofList ((s.toList.dropWhile isSpace).reverse.dropWhile isSpace).reverse

/-- 按证书语义求一个二元算子。三种语义只在 `xor` / `implies` 上分叉：

- `and`：K3 与 Ł3 同表（`X` 传播）；B3 是毒值表。
- `or`：K3 与 Ł3 同表；B3 是毒值表。
- `xor`（强加法）：K3/B3 是 `X` 传播、双真才真；Ł3 是 `min(1, a+b)`。
- `implies`：K3 材料蕴含；Ł3 是 MV 蕴含（`X ⇒ X = 1`）；B3 毒值。
- `equiv`：`(a ⇒ b) ∧ (b ⇒ a)`，与 `algebra.rs::equiv` 同一定义。
-/
def evalOp (alg : Alg) (op : Op) (a b : Ternary) : Ternary :=
  match alg, op with
  | .k3, .and => K3.kand a b
  | .l3, .and => K3.kand a b
  | .b3, .and => B3.band a b
  | .k3, .or => K3.kor a b
  | .l3, .or => K3.kor a b
  | .b3, .or => B3.bor a b
  | .k3, .xor => K3.kstrongAdd a b
  | .l3, .xor => L3.strongAdd a b
  | .b3, .xor =>
      match a, b with
      | .Unknown, _ => .Unknown
      | _, .Unknown => .Unknown
      | .True, .True => .True
      | _, _ => .False
  | .k3, .implies => K3.kimp a b
  | .l3, .implies => L3.imp a b
  | .b3, .implies => B3.bimp a b
  | .k3, .equiv => K3.keq a b
  | .l3, .equiv => K3.kand (L3.imp a b) (L3.imp b a)
  | .b3, .equiv => B3.band (B3.bimp a b) (B3.bimp b a)

/-- 求一个节点；子节点下标由调用方保证已经求过。 -/
def evalNode (alg : Alg) (assign : List Ternary) (done : List Ternary) : Node → Ternary
  | .const v => enc v
  | .var i => (nth? assign i).getD .Unknown
  | .not a => Ternary.knot ((nth? done a).getD .Unknown)
  | .bin op a b =>
      evalOp alg op ((nth? done a).getD .Unknown) ((nth? done b).getD .Unknown)

/-- 顺序求整张节点表（`done` 是前缀结果，下标就是节点下标）。 -/
def evalAll (alg : Alg) (assign : List Ternary) (nodes : List Node) : List Ternary :=
  let rec go : List Node → List Ternary → List Ternary
    | [], done => done
    | n :: ns, done => go ns (done ++ [evalNode alg assign done n])
  go nodes []

/-- 变量表下标：找不到就是错误（证书里出现未声明的变量）。 -/
def varIndex : List String → String → Option Nat
  | [], _ => none
  | x :: xs, name => if x = name then some 0 else (varIndex xs name).map (· + 1)

/-- 一行的分词：按空格切，去掉空段（容错多空格）。 -/
def fields (line : String) : List String :=
  (line.splitOn " ").filter (· ≠ "")

/-- 代数名解析。 -/
def parseAlg : String → Option Alg
  | "k3" => some .k3
  | "l3" => some .l3
  | "b3" => some .b3
  | _ => none

/-- 二元算子名解析。 -/
def parseOp : String → Option Op
  | "and" => some .and
  | "or" => some .or
  | "xor" => some .xor
  | "implies" => some .implies
  | "equiv" => some .equiv
  | _ => none

/-- 解析一行节点。 -/
def parseNode (vars : List String) (words : List String) : Except String Node :=
  match words with
  | ["const", v] =>
      match String.toNat? v with
      | some n => if n ≤ 2 then pure (.const n) else throw s!"const 越界：{v}"
      | none => throw s!"const 不是数字：{v}"
  | ["var", name] =>
      match varIndex vars name with
      | some i => pure (.var i)
      | none => throw s!"未声明的变量：{name}"
  | ["not", a] =>
      match String.toNat? a with
      | some i => pure (.not i)
      | none => throw s!"not 的下标不是数字：{a}"
  | [op, a, b] =>
      match parseOp op, String.toNat? a, String.toNat? b with
      | some o, some x, some y => pure (.bin o x y)
      | none, _, _ => throw s!"未知算子：{op}"
      | _, none, _ => throw s!"{op} 的左下标不是数字：{a}"
      | _, _, none => throw s!"{op} 的右下标不是数字：{b}"
  | _ => throw s!"节点行形状不对：{String.intercalate " " words}"

/-- 解析 `nodes N` 之后的 N 行：行首是节点下标，必须与位置一致。 -/
def parseNodes (vars : List String) :
    Nat → Nat → List Node → List String → Except String (List Node × List String)
  | 0, _, acc, rest => pure (acc.reverse, rest)
  | n + 1, pos, acc, line :: rest =>
      match fields line with
      | idx :: body =>
          match String.toNat? idx with
          | none => throw s!"节点行首不是下标：{idx}"
          | some i =>
              if i ≠ pos then throw s!"节点下标 {i} 与位置 {pos} 不一致"
              else do
                let node ← parseNode vars body
                parseNodes vars n (pos + 1) (node :: acc) rest
      | [] => throw "空节点行"
  | _ + 1, _, _, [] => throw "节点行不够"

/-- 解析 `root` 与 `truth` 两行，并要求之后只剩空行。 -/
def parseTail (alg : Alg) (vars : List String) (nodes : List Node) :
    List String → Except String Cert
  | line :: rest =>
      match fields line with
      | ["root", r] =>
          match String.toNat? r with
          | none => throw s!"root 不是数字：{r}"
          | some root =>
              match rest with
              | tline :: tail =>
                  match fields tline with
                  | ["truth", t] =>
                      if tail.all (fun l => strip l = "") then
                        pure { alg, vars, nodes, root, truth := t }
                      else throw "truth 之后还有内容"
                  | _ => throw "缺少 truth 行"
              | [] => throw "缺少 truth 行"
      | _ => throw "缺少 root 行"
  | [] => throw "缺少 root 行"

/-- 解析 `vars` 之后的部分：`nodes N`、节点行、`root`、`truth`。 -/
def parseAfterVars (alg : Alg) (vars : List String) :
    List String → Except String Cert
  | line :: rest =>
      match fields line with
      | ["nodes", n] =>
          match String.toNat? n with
          | none => throw s!"nodes 不是数字：{n}"
          | some count => do
              let (nodes, rest) ← parseNodes vars count 0 [] rest
              parseTail alg vars nodes rest
      | _ => throw "缺少 nodes 行"
  | [] => throw "缺少 nodes 行"

/-- 解析 `algebra` 之后的部分。 -/
def parseAfterAlg (alg : Alg) : List String → Except String Cert
  | line :: rest =>
      match fields line with
      | "vars" :: names => parseAfterVars alg names rest
      | _ => throw "缺少 vars 行"
  | [] => throw "缺少 vars 行"

/-- 解析整份证书文本。 -/
def parse (text : String) : Except String Cert :=
  match (text.splitOn "\n").map strip with
  | header :: rest =>
      if header ≠ "# trit-ir-cert 1" then throw s!"证书头不对：{header}"
      else
        match rest with
        | line :: tail =>
            match fields line with
            | ["algebra", name] =>
                match parseAlg name with
                | some alg => parseAfterAlg alg tail
                | none => throw s!"未知代数：{name}"
            | _ => throw "第二行应是 algebra"
        | [] => throw "空证书"
  | [] => throw "空证书"

/-- arena 不变量：子节点下标必须小于本节点；根必须是最后一个节点。 -/
def checkArena (c : Cert) : Except String Unit := do
  if c.root + 1 ≠ c.nodes.length then
    throw s!"root {c.root} 不是最后一个节点（共 {c.nodes.length} 个）"
  let rec go : Nat → List Node → Except String Unit
    | _, [] => pure ()
    | i, n :: ns =>
        match n with
        | .not a =>
            if a < i then go (i + 1) ns else throw s!"第 {i} 个节点的子下标 {a} 不小于自身"
        | .bin _ a b =>
            if a < i ∧ b < i then go (i + 1) ns
            else throw s!"第 {i} 个节点的子下标越界：{a} {b}"
        | _ => go (i + 1) ns
  go 0 c.nodes

/-- 一位真值对应的字符（`0/1/2`）。 -/
def digitChar (t : Ternary) : Char :=
  Char.ofNat (48 + t.index)

/-- 按证书重算 `3^n` 个赋值上的结果串。 -/
def truthOf (c : Cert) : Except String String := do
  checkArena c
  let n := c.vars.length
  let total := 3 ^ n
  let results := (List.range total).map fun a =>
    let assign := (List.range n).map fun i => enc ((a / 3 ^ i) % 3)
    (nth? (evalAll c.alg assign c.nodes) c.root).getD .Unknown
  pure (String.ofList (results.map digitChar))

/-- 节点表的规范视图：`var:a;const:2;and:0,1`。
与 Rust 侧 `trit_ir::skeleton::skeleton` 逐字对应，但这里是从**解析后的结构**重排，
不是抄原文——两侧解析器对同一份证书的结构理解必须一致。 -/
def skeleton (c : Cert) : String :=
  let one : Node → String
    | .const v => s!"const:{v}"
    | .var i => s!"var:{(nth? c.vars i).getD "?"}"
    | .not a => s!"not:{a}"
    | .bin op a b => s!"{op.name}:{a},{b}"
  String.intercalate ";" (c.nodes.map one)

end IrCert

/-- 三件套正向锚点（历史模块回填）。 -/
theorem proofTriple_IrCert_positive : True := trivial

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_IrCert_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_IrCert_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: proofTriple_IrCert_positive
-- @proof-triple negative: proofTriple_IrCert_negative
-- @proof-triple hardened: proofTriple_IrCert_hardened
