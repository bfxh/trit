# 02 Frontend spec: lexer, rule skeleton, condition parsing

> This file specifies what to write under `crates/trit-re/src/yaraparse/y2/`. Write it accordingly, then let `tests/yara_expr_vectors.rs` tell you whether it's right.
> Official basis: libyara v4.5.4's `lexer.l` and `grammar.y`. Semantics in `01-SEMANTICS.md`.
> General principle: **if official can't compile it, this side must reject it** (rule `Unsupported`, with a reason); if official can compile it and this side can't, also reject (registered as a gap). When unsure, reject; never let through a rule that computes wrong.

---

## 1. Lexer (`y2/lex.rs`)

### 1.1 Tokens

```rust
pub(super) enum Tok {
    Ident(String),                 // 标识符（不是关键字）
    Kw(&'static str),              // 关键字，见 1.3
    Int(i64),
    Float(f64),
    Str(Vec<u8>),                  // 字符串字面量，转义已还原，是字节串
    Regex { src: String, nocase: bool, dotall: bool },
    StrId(String),                 // $a   → "a"；单独的 $ → ""
    StrWild(String),               // $a*  → "a"；$* → ""
    StrCount(String),              // #a
    StrOffset(String),             // @a
    StrLength(String),             // !a
    IntFn { signed: bool, bytes: u8, big_endian: bool },   // int8 … uint32be
    Hex(String),                   // { … } hex 串整块：花括号里的原文，注释已去掉
    Sym(&'static str),             // 标点与算子，见 1.4
    Bad(String),                   // 词法错误，内容是原因
}

pub(super) fn lex(text: &str) -> Vec<Tok>      // 永不失败；错误用 Tok::Bad 表达
```

### 1.2 Scanning rules

Scan `text.as_bytes()` byte by byte; at position `i`, take the first matching rule from the table **top to bottom**.

| # | On seeing | Action |
|---|---|---|
| 1 | Space, `\t`, `\r`, `\n` | Skip. **Only these four are whitespace**; `\x0b` etc. are not |
| 2 | `//` | Skip to end of line |
| 3 | `/*` | Skip to `*/`; if unclosed by end of file → `Bad("注释未闭合")` and stop |
| 4 | `/` (otherwise) | Regex literal, see 1.5 |
| 5 | `"` | String literal, see 1.6 |
| 6 | `{` | Try as a hex string block, see 1.7; if not, `Sym("{")` |
| 7 | `0x` followed by a hex digit | Hex integer: read all hex digits. Exceeding `i64::MAX` → `Bad("整数溢出")` |
| 8 | `0o` followed by 0–7 | Octal integer: read all 0–7 digits |
| 9 | Digit | Read all decimal digits. Then if `.` plus a digit → read more digits, get `Float`. Otherwise a decimal integer; if immediately followed by `KB` or `MB` (uppercase) consume it and multiply by 1024 or 1048576. Overflow at any step → `Bad("整数溢出")` |
| 10 | `$` | Read `[A-Za-z0-9_]*`; if immediately followed by `*` consume it and get `StrWild`, else `StrId` |
| 11 | `!=` | `Sym("!=")` |
| 12 | `#`, `@`, `!` | Read `[A-Za-z0-9_]*`, get `StrCount` / `StrOffset` / `StrLength` |
| 13 | Letter or `_` | Read `[A-Za-z0-9_]*`. If the whole word is `u?int(8\|16\|32)(be)?` → `IntFn`; if a keyword → `Kw`; if longer than 128 → `Bad("标识符过长")`; else `Ident` |
| 14 | `..` `<=` `>=` `==` `<<` `>>` | Corresponding two-character `Sym` |
| 15 | Single characters in 1.4 | Corresponding `Sym` |
| 16 | Any other byte | `Bad("非法字符")` |

Rules 7 and 8 only apply when `0x` / `0o` is **really followed by a valid digit**. Otherwise fall to rule 9: `0X10` is integer 0 plus identifier `X10`, `0o8` is 0 plus `o8`, and the parser reports the error later. Likewise `1e3`, `1_000`, `1Kb`, `1.5KB` lexically split into "number + identifier" and fail in the parser, exactly official behavior.

### 1.3 Keywords (all lowercase, case-sensitive)

```
all and any ascii at base64 base64wide condition contains defined endswith entrypoint
false filesize for fullword global icontains iendswith iequals import in include
istartswith matches meta nocase none not of or private rule startswith strings them
true wide xor
```

### 1.4 Symbols

Single character: `{ } ( ) [ ] : = , . < > + - * \ % & | ^ ~`
Two character: `.. <= >= == != << >>`

### 1.5 Regex literals

Read from after `/` to the next **unescaped** `/`:

- `\/` → put one `/` into the regex body.
- `\` plus any other character → put both characters into the regex body as-is.
- Newline or end of file → `Bad("正则未闭合")`.
- Empty regex body → `Bad("空正则")`.

After the closing `/`: if immediately followed by `i` set `nocase = true` and consume it; then if immediately followed by `s` set `dotall = true` and consume it. The order is fixed `i` then `s`; `/a/si` lexes as "regex (with s) + identifier i" and fails in the parser.

### 1.6 String literals

| On seeing | Action |
|---|---|
| `"` | End |
| `\t` `\r` `\n` `\"` `\\` | Corresponding single byte |
| `\x` plus two hex digits | That byte |
| `\` plus other | `Bad("非法转义")`, then keep scanning to the end of this string |
| Newline | `Bad("字符串未闭合")` |
| End of file | `Bad("字符串未闭合")` |
| Other bytes | Put in as-is |

### 1.7 Hex string blocks

Official treats `{ 4D 5A ?? }` as a whole single token. Approach: look ahead after `{`, allowing only the following until `}`:

- Hex digits, spaces, `\t`, `\r`, `\n`
- `-` `|` `~` `?` `[` `]` `(` `)`
- Comments `/* … */` and `// …` to end of line

On hitting `}` with at least one character in between → `Tok::Hex(去掉注释后的原文)`, position moves after `}`. On any other character, or empty between `{}` → not a hex string, produce only `Sym("{")`, position moves after `{`.

A rule body's `{ meta: … }` contains non-hex letters like `m`, `t`, so it won't be misclassified.

### 1.8 Lexer unit tests (write into `#[cfg(test)]` in `lex.rs`)

| Input | Expected token sequence |
|---|---|
| `filesize>60and filesize<62` | `Kw(filesize) Sym(>) Int(60) Kw(and) Kw(filesize) Sym(<) Int(62)` |
| `0x10 0X10 0o17 0o8 010` | `Int(16) Int(0) Ident(X10) Int(15) Int(0) Ident(o8) Int(10)` |
| `1KB 1MB 1Kb 1.5 1. .5` | `Int(1024) Int(1048576) Int(1) Ident(Kb) Float(1.5) Int(1) Sym(.) Sym(.) Int(5)` |
| `9223372036854775808` | `Bad` |
| `9007199254740992KB` | `Bad` |
| `$a $a* $ $* #a @a !a !a!=3 !=` | `StrId(a) StrWild(a) StrId("") StrWild("") StrCount(a) StrOffset(a) StrLength(a) StrLength(a) Sym(!=) Int(3) Sym(!=)` |
| `uint8 int16be uint8x UINT8` | `IntFn IntFn Ident(uint8x) Ident(UINT8)` |
| `"\x41\t\"\\" "\q" "a` | `Str([0x41,9,0x22,0x5c]) Bad Bad` |
| `/a\/b/is /x/si //c` | `Regex{src:"a/b",nocase,dotall} Regex{src:"x",dotall} Ident(i)` (`//c` is a comment) |
| `{ 4D 5A ?? [2-4] } { meta: }` | `Hex(" 4D 5A ?? [2-4] ") Sym({) Kw(meta) Sym(:) Sym(})` |
| `(0..2) 1<<2 a.b` | `Sym(() Int(0) Sym(..) Int(2) Sym()) Int(1) Sym(<<) Int(2) Ident(a) Sym(.) Ident(b)` |
| `a\x0bb` (middle is 0x0B) | `Ident(a) Bad Ident(b)` |

---

## 2. Rule skeleton (`y2/file.rs`)

Entry point (already a placeholder in the seam patch):

```rust
pub fn parse_rules_v2(text: &str) -> Result<ParsedFile, String>
```

The return value reuses the existing `ParsedFile { rules: Vec<RuleOutcome>, notes: Vec<String> }`.

### 2.1 Top level

Process token by token:

| On seeing | Action |
|---|---|
| `Kw(import)` + `Str` | Module name must be in the known table: `tests pe elf math time console string dotnet hash cuckoo magic macho dex`. Not in it → whole file `Err`. In it → record in imports set (only later rules can see it) |
| `Kw(include)` | Whole file `Err("include 不展开")` |
| Any number of `Kw(global)` / `Kw(private)`, then `Kw(rule)` | Parse one rule, see 2.2 |
| `Tok::Bad` | Whole file `Err` (with reason) |
| Other | Whole file `Err` |

### 2.2 One rule

```
rule <名字> [: 标签 标签 …] { [meta: …] [strings: …] condition: … }
```

Step one, **cut out the rule body first**: after `rule` must be `Ident` (not → file `Err`), then optional `:` plus tags, then must be `Sym("{")` (not → file `Err`). From this `{` count brace depth (`Sym("{")` +1, `Sym("}")` -1, `Tok::Hex` not counted), to find the matching `}`. Not found → file `Err("规则未闭合")`. This way no matter how wrong the inside of one rule is, it won't affect later rules.

Step two, parse inside the cut-out token slice. If any of the following fails, this rule is `RuleOutcome::Unsupported { name, reason }`, then continue with the next rule:

1. The slice must contain no `Tok::Bad` (reason takes its content).
2. The rule name must not duplicate an earlier rule in this file.
3. If `:` was written, at least one tag is required; tags are all `Ident`.
4. Section order is fixed: `meta`, `strings`, `condition`. The first two optional, `condition` required.
5. `meta:` at least one item, each item is `Ident = 值`, value one of `Str`, `Int`, `- Int`, `true`, `false`. Shape-check only, don't store.
6. `strings:` at least one declaration, see section 3.
7. After `condition:` up to the end of the slice are condition tokens, handed to section 4. Empty condition is an error.
8. After parsing the condition, check **unreferenced strings**: strings whose name doesn't start with `_` (anonymous strings count too) must have been referenced in the condition.

Step three, whether this rule succeeds or is `Unsupported`, **record the rule name in the "known rule names" table**. Later rules referencing it parse into `RuleRef`, and evaluate to `Unknown`.

On success:

```rust
let rule = Rule::from_parts(name, patterns, condition, private_string_ids).with_flags(is_global, is_private);
// condition：如果整个条件就是一个裸的 `$a`（Expr::Found(StrRef::Id(i))），
// 用 Condition::Ref(i)；否则用 Condition::Expr(Box::new(expr))。
```

Keeping the `Condition::Ref(i)` special case is because one assertion in `tests/yara.rs` depends on it.

---

## 3. strings section (`y2/strings.rs`)

This part moves the old `yaraparse/valuemod.rs` onto the new tokens; modifier semantics **must not change** — read the old file first before touching it.

Each declaration: `StrId(名字) Sym("=") 值 修饰符*`.

| Check | On failure |
|---|---|
| Nonempty name must not duplicate an earlier string (anonymous `$` may appear multiple times) | Rule Unsupported |
| The same modifier must not appear twice | Rule Unsupported |
| `xor` and `nocase` must not appear together | Rule Unsupported |

Three value forms:

| Value | Approach |
|---|---|
| `Str(bytes)` | Empty string → rule Unsupported. Otherwise use `Pattern::text_bytes` (see below); with `base64` / `base64wide` go through the old `Pattern::base64_plan` (it needs `&str`: if bytes aren't valid UTF-8, record this string as `Pattern::Unscannable`) |
| `Hex(spec)` | `Pattern::hex(&spec)`. If it errors (syntax outside the subset, like nibble wildcard `4?`, `( A \| B )`, `~`) → rule Unsupported. Hex strings only allow the `private` modifier, others → rule Unsupported |
| `Regex{src, nocase, dotall}` | When `dotall` is true first rewrite the regex body with `crate::sigscan::expr::dot_matches_newline(&src)`. Then `Pattern::regex(&body, nocase \|\| 有 nocase 修饰符, wide, xor, fullword)` |

Modifiers: `nocase` `wide` `ascii` `fullword` `private` `xor` `xor(k)` `xor(a-b)` `base64` `base64wide`. `base64(...)` with a custom alphabet → rule Unsupported. Other words → rule Unsupported.

`Pattern::text_bytes(needle: &[u8], nocase, wide, ascii_too, xor, fullword)` is already in the seam patch (`sigscan/pattern_bytes.rs`): the needle is a byte string; `wide` follows official practice of putting a 0x00 after each byte.

---

## 4. Condition parsing

### 4.1 Nodes and state

```rust
/// 解析期的静态类型。Opaque = 未实现模块的值，类型无从检查。
enum TyX { Int, Float, Str, Bool, Regex, Opaque }

struct Node {
    e: Expr,
    ty: TyX,
    konst: Option<i64>,   // 编译期已知的整数值（官方的 value.integer）；不知道就是 None
    prim: bool,           // 是不是「主表达式」：只有主表达式能当算术和比较的操作数
}

struct LoopVar { name: String, slot: u8, kind: VarKind }
enum VarKind { Int, Str, Obj(String /* schema 路径前缀，如 "sections[]" */) }

struct Cx<'a> {
    toks: &'a [Tok],
    pos: usize,
    strings: &'a [String],        // 本规则的串名，顺序与串表一致
    referenced: Vec<bool>,        // 每条串是否被引用过
    imports: &'a [String],        // 此刻已 import 的模块
    rules: &'a [String],          // 已知规则名（含当前规则自己）
    loops: Vec<Vec<LoopVar>>,     // 循环栈，每层一组变量
    in_for_of: bool,              // 是否在 for … of 的体内
}
```

All parse functions return `Result<Node, String>`. On error return `Err(原因)`, whole rule Unsupported.

**`prim` is the key to the whole grammar.** Official grammar has two layers: `primary_expression` (numbers, strings, arithmetic, function calls, parenthesized primary expressions) and `expression` (comparisons, `and`, `or`, `not`, string references, `for`, `of`). Operands of arithmetic and comparisons can only be the former. So `(1 + 2) * 3` is legal, while `(1 < 2) == 1` and `true + 1` are syntax errors.

### 4.2 Function ladder

```
parse_condition():
    n = parse_or()
    若还有剩余 token → Err("条件尾部有多余的 token")
    返回 to_bool(n).e

to_bool(n):                       # 进入布尔上下文
    若 n.ty == Str → Node{ e: StrToBool(n.e), ty: Bool, konst: None, prim: false }
    否则 → n（把 prim 置为 false）

parse_or():
    left = parse_and()
    当下一个是 Kw(or)：吃掉；right = parse_and()
        left = Node{ e: Or(to_bool(left).e, to_bool(right).e), ty: Bool, konst: None, prim: false }
    返回 left

parse_and():                      # 同上，Kw(and)，下一层是 parse_not()，结点是 And

parse_not():
    Kw(not)     → 吃掉；inner = parse_not()；返回 Node{ Not(to_bool(inner).e), Bool, prim: false }
    Kw(defined) → 吃掉；inner = parse_not()；返回 Node{ Defined(to_bool(inner).e), Bool, prim: false }
    否则        → parse_rel()
```

This way `not a == b` is `not (a == b)`, `not a and b` is `(not a) and b`, `defined a == b` is `defined (a == b)`, all matching official.

```
parse_rel():
    按下一个 token：
    Kw(true) / Kw(false)        → Node{ Bool(..), Bool, prim: false }
    Kw(for)                      → parse_for()                         # 第 6 节
    Kw(all) / Kw(any) / Kw(none) → 吃掉；下一个必须是 Kw(of)；parse_of(对应的量词)   # 第 5 节
    StrId(name)                  → parse_string_ref(name)              # 4.6
    其它：
        p = parse_arith(1)
        若 !p.prim → 返回 p                    # 括号里的布尔组，后面不能再接东西
        按下一个 token：
          Kw(of)                         → parse_of(量词 N(p))          # p 要过量词检查，见 5.1
          Sym(%) 且再下一个是 Kw(of)     → 吃掉两个；parse_of(百分比量词(p))
          == != < <= > >=                → 吃掉；r = parse_arith(1)；r 必须 prim；返回 make_cmp(op, p, r)
          contains 等 7 个关键字          → 吃掉；r = parse_arith(1)；r 必须 prim；返回 make_strop(op, p, r)
          Kw(matches)                    → 吃掉；下一个必须是 Tok::Regex；返回 make_matches(p, 正则)
          其它                           → 返回 p（prim 保持为 true）
```

After a comparison we never return here, so the second `==` in `1 == 1 == 1` stays in the token stream and is finally judged "extra tokens" by `parse_condition`.

### 4.3 Arithmetic: precedence climbing

Precedence (larger binds tighter), all left-associative:

| Level | Operators |
|---|---|
| 1 | `\|` |
| 2 | `^` |
| 3 | `&` |
| 4 | `<<` `>>` |
| 5 | `+` `-` |
| 6 | `*` `\` `%` |

```
parse_arith(min):
    left = parse_unary()
    循环：
        op = 下一个 token 若是上表里级别 ≥ min 的算子，否则跳出
        若 op 是 % 且再下一个 token 是 Kw(of) → 跳出      # 留给 parse_rel 处理百分比量词
        若 !left.prim → Err("布尔表达式不能参与算术")
        吃掉 op
        right = parse_arith(op 的级别 + 1)
        若 !right.prim → Err(同上)
        left = make_bin(op, left, right)                    # 4.5
    返回 left

parse_unary():
    Sym(-) → 吃掉；e = parse_unary()；e 必须 prim；类型必须是 Int / Float / Opaque
             返回 Node{ Neg{ float: e.ty == Float, e }, ty: e.ty, konst: e.konst 取回绕负, prim: true }
    Sym(~) → 吃掉；e = parse_unary()；e 必须 prim；类型必须是 Int / Opaque
             返回 Node{ BitNot(e), Int, konst: e.konst 按位取反, prim: true }
    否则   → parse_atom()
```

### 4.4 Atoms

```
parse_atom():
    Int(v)            → Node{ Int(v), Int, konst: Some(v), prim }
    Float(f)          → Node{ Float(f.to_bits()), Float, prim }
    Str(s)            → Node{ Str(s), Str, prim }
    Regex{..}         → Node{ Regex(RegexLit::new(src, nocase, dotall)), Regex, prim }
    Kw(filesize)      → Node{ Filesize, Int, prim }
    Kw(entrypoint)    → Node{ Entrypoint, Int, prim }
    IntFn{..}         → 必须跟 Sym(()；arg = parse_arith(1)，必须 prim 且类型 Int / Opaque；必须跟 Sym())
                        Node{ ReadInt{..}, Int, prim }
    StrCount(name)    → s = 串引用(name)；若下一个是 Kw(in) → 吃掉；(lo, hi) = parse_range()
                        → Node{ CountIn(s, lo, hi), Int, prim }；否则 Node{ Count(s), Int, prim }
    StrOffset(name)   → s = 串引用(name)；若下一个是 Sym([) → 吃掉；i = parse_arith(1)，必须 prim（**不查类型**）；必须跟 Sym(])
                        否则 i = Int(1)。Node{ Offset(s, i), Int, prim }
    StrLength(name)   → 同上，结点是 Length
    Ident(name)       → parse_identifier(name)                         # 第 7 节
    Sym(()            → 吃掉；inner = parse_or()；必须跟 Sym())
                        若 inner.prim → 返回 inner（仍是主表达式，类型和 konst 都保留）
                        否则          → 返回 inner（prim: false）
    其它              → Err("无法识别的表达式起点")
```

`串引用(name)`: name empty → must be `in_for_of`, else Err (official: wrong use of anonymous string), return `StrRef::Current`. name nonempty → find in `strings`, not found Err (undefined string); found sets `referenced[i] = true`, returns `StrRef::Id(i)`.

`parse_range()`: must be `Sym(()`; lo = parse_arith(1); must be `Sym(..)`; hi = parse_arith(1); must be `Sym())`. Both ends must be prim and type Int / Opaque. **Only when both ends' konst are known** do the constant check: lo > hi → Err; else lo < 0 → Err. With only one end known no check (`(-1..filesize)` is legal).

### 4.5 Type checking and constant folding

`make_bin(op, l, r)`: if either `l` or `r`'s type is `Opaque`, skip type checking, result type `Opaque`, `konst: None`.

**`+ - * \`**

| Operand types | Result |
|---|---|
| Both Int | Int, `float: false` |
| Int and Float, or both Float | Float, `float: true`, konst always None, skip the constant checks below |
| Both Str | Err (strings don't support) |
| Other | Err (type mismatch) |

Constant rules when both are Int (`a`, `b` are the two konst values):

| Operator | Error condition when both konst known (copy official formula) | Result konst |
|---|---|---|
| `+` | `(b > 0 && a > i64::MAX - b) \|\| (b < 0 && a < i64::MIN - b)` | `a.wrapping_add(b)` when both known |
| `-` | `(b < 0 && a > i64::MAX + b) \|\| (b > 0 && a < i64::MIN + b)` | `a.wrapping_sub(b)` when both known |
| `*` | `b != 0 && a.wrapping_abs() > i64::MAX / b.wrapping_abs()` | `a.wrapping_mul(b)` when both known |
| `\` | See below | See below |

`*`'s formula must use `wrapping_abs`: official taking abs of `INT64_MIN` yields `INT64_MIN` itself, so `INT64_MIN * 2` doesn't error while `1 * INT64_MIN` does. Both have vectors.

`\` (both Int):

1. `b == Some(0)` → Err (division by zero). Note only the divisor is checked: `filesize \ 0` also errors.
2. Both known and `a == i64::MIN && b == -1` → Err (official compiler crashes here).
3. Both known → konst = `a / b`; else None.

**`%`**: both must be Int. Constant rules exactly the same as `\` (konst is `a % b`).

**`& | ^`**: both must be Int. Compute when both konst known, else None.

**`<<` and `>>`**: both must be Int. Let `b` be the right konst:

1. `b` known and < 0 → Err.
2. `b` known and ≥ 64 → konst = `Some(0)`. **Same even if the left side isn't constant**, so `1 \ (filesize << 64)` is a compile error.
3. Else both known → konst = `a.wrapping_shl(b as u32)`. **`>>` also uses left shift**: this is an official typo and must be copied. So `1 \ (1 >> 1)` compiles (official thinks divisor is 2), while `1 \ (INT64_MIN >> 1)` is a compile error (official thinks divisor is 0).
4. Else None.

konst is only for compile-time error checks, **doesn't change the AST**: `Expr` still holds the original operation, runtime computes as usual.

**Module constants are not compile-time constants**: identifiers like `pe.MACHINE_UNKNOWN` are `Expr::Int(值)` in the AST, but their `konst` must be `None`. So `1 \ pe.MACHINE_UNKNOWN` compiles and yields undefined at runtime.

`make_cmp(op, l, r)`:

| Operand types | `kind` |
|---|---|
| Both Int | `CmpKind::Int` |
| Int and Float, or both Float | `CmpKind::Float` |
| Both Str | `CmpKind::Str` |
| One side Opaque | Other side Str → Str, Float → Float, else Int |
| Other (incl. Bool, Regex) | Err (type mismatch) |

Result `Node{ Cmp{..}, Bool, konst: None, prim: false }`.

`make_strop(op, l, r)`: both sides must be Str (or Opaque), else Err. Result type Bool, `prim: false`.

`make_matches(l, regex)`: left side must be Str (or Opaque). Result type Bool, `prim: false`.

### 4.6 String references (expression level)

```
parse_string_ref(name):               # 当前 token 是 StrId(name)
    吃掉；s = 串引用(name)
    Kw(at) → 吃掉；x = parse_arith(1)，必须 prim 且类型 Int / Opaque → Node{ FoundAt(s, x), Bool, prim: false }
    Kw(in) → 吃掉；(lo, hi) = parse_range() → Node{ FoundIn(s, lo, hi), Bool, prim: false }
    否则   → Node{ Found(s), Bool, prim: false }
```

`StrWild` may only appear in string sets; appearing elsewhere is an error.

---

## 5. `of`

### 5.1 Quantifiers

| Syntax | Node | Checks |
|---|---|---|
| `all` / `any` / `none` | `Quant::All` / `Any` / `None` | |
| primary expression p | `Quant::N(p.e)` | p's type is Float, Str, or Regex → Err; `p.konst` known and < 0 → Err |
| primary expression p followed by `%` | `Quant::Percent(p.e)` | p's type must be Int (or Opaque); `p.konst` known and not in 1..=100 → Err |

A Bool-typed primary expression (rule reference) is allowed as a quantifier; official doesn't block it.

### 5.2 Sets and tails

```
parse_of(quant):                      # Kw(of) 已吃掉
    若下一个是 Kw(them)，或 Sym(() 后面跟 StrId / StrWild：
        ids = parse_string_set()
        若量词是百分比：不允许尾巴
        否则若下一个是 Kw(in) → 吃掉；parse_range() → OfTail::In
        否则若下一个是 Kw(at) → 吃掉；x = parse_arith(1)，prim 且 Int → OfTail::At
        否则 OfTail::Plain
        返回 Node{ Of{ quant, OfSet::Strings(ids), tail }, Bool, prim: false }
    若是 Sym(() 后面跟 Ident：
        names = parse_rule_set()
        返回 Node{ Of{ quant, OfSet::Rules(names), OfTail::Plain }, Bool, prim: false }
    否则 Err

parse_string_set():
    Kw(them) → 规则没有任何串 → Err；否则全部下标，全部标记为已引用
    Sym(()   → 一项或多项，逗号分隔，然后 Sym())：
        StrId(name)   → name 必须非空且存在；加入它的下标
        StrWild(pre)  → 名字以 pre 开头的所有串（pre 为空就是全部）；一条都没有 → Err
        每一项涉及的串都标记为已引用
    结果是**列表**，重复的照留（`($a, $a)` 算两项）

parse_rule_set():
    Sym(()，一项或多项，逗号分隔，Sym())：
        Ident(name)              → 必须在已知规则名里；加入
        Ident(pre) 后跟 Sym(*)   → 已知规则名里以 pre 开头的全部；一条都没有 → Err
```

---

## 6. `for`

```
parse_for():                          # 当前 token 是 Kw(for)
    吃掉
    若 loops.len() == 4 → Err("循环嵌套超过 4 层")
    quant = 量词（5.1；这里不允许百分比）
    若下一个是 Kw(of)：                # for … of 串集合
        若 in_for_of → Err("for-of 不能嵌套")
        吃掉；ids = parse_string_set()
        必须跟 Sym(:) 和 Sym(()
        loops.push(空的一层)；in_for_of = true
        body = parse_or()
        in_for_of = false；loops.pop()
        必须跟 Sym())
        返回 Node{ For{ quant, Iter::Strings(ids), slot: 2 * 层号, body: to_bool(body).e }, Bool, prim: false }
    否则：                             # for … 变量 in 迭代源
        names = Ident（, Ident 最多再一个）
            每个名字都不能与任何外层循环变量重名 → 否则 Err
        必须跟 Kw(in)
        (iter, kinds) = parse_iterator(names.len())
        必须跟 Sym(:) 和 Sym(()
        loops.push(这一层的变量：第 k 个变量的 slot = 2 * 层号 + k)
        body = parse_or()
        loops.pop()
        必须跟 Sym())
        返回 Node{ For{ quant, iter, slot: 2 * 层号, body: to_bool(body).e }, Bool, prim: false }
```

"层号" is the value of `loops.len()` before entering this `for` (0 to 3).

Note `in_for_of`: when entering a `for … in` body it keeps its old value, so `$` is still legal in `for any of them : (for any i in (0..1) : ($ at i))`.

```
parse_iterator(nvars):
    若下一个是 Ident：
        按第 7 节解析对象路径，但要求最后停在数组或字典上
        数组 → 必须 nvars == 1；Iter::Array(path)；变量类别 Obj(该数组的 schema 路径 + "[]")
        字典 → 必须 nvars == 2；Iter::Dict(path)；第一个变量 Str，第二个变量 Str（pe 里唯一的字典值是字符串）
        其它 → Err（not iterable）
    若下一个是 Sym(()：
        必须 nvars == 1
        吃掉；first = parse_arith(1)，必须 prim
        若下一个是 Sym(..)：吃掉；last = parse_arith(1)；必须跟 Sym())
            两端类型必须是 Int；常量检查同 parse_range
            → Iter::Range(first, last)，变量类别 Int
        否则：枚举。继续读「, 主表达式」直到 Sym())
            第一项的类型必须是 Int 或 Str；后面每一项必须与第一项同类型
            → Iter::Ints(...) 变量类别 Int，或 Iter::Strs(...) 变量类别 Str
    否则 Err
```

---

## 7. Identifiers (`y2/cx_ident.rs`)

```
parse_identifier(name):               # 当前 token 是 Ident(name)
    吃掉
    1. 在 loops 里从内层往外层找同名变量：
         VarKind::Int → Node{ Var(slot), Int, prim }
         VarKind::Str → Node{ Var(slot), Str, prim }
             这两种后面若跟 Sym(.) / Sym([) / Sym(() → Err
         VarKind::Obj(prefix) → walk_object(Root::Var(slot), prefix, 起始类别 = 结构)
    2. name 在 imports 里：
         "pe"  → walk_object(Root::Module("pe"), "", 起始类别 = 结构)
         其它  → skip_opaque(name)
    3. name 在已知规则名里 → Node{ RuleRef(name), Bool, konst: None, prim: true }
    4. 否则 Err（undefined identifier）
```

Order matters: loop variables shadow modules, modules shadow rule names. Without `import "pe"`, `pe` falls to step 4.

### 7.1 `walk_object`: walking object paths by schema

Use the three functions in `sigscan::pe2::schema`: `kind_of(path)`, `is_func(path)`, `overload(path, 签名)`, plus `sigscan::pe2::consts::constant(name)`.

State: `path` (schema path string), `segs` (collected `Seg`s), `at` (what we're currently on: struct / array / dict / function).

```
循环：
  at == 结构：
      下一个必须是 Sym(.)，再下一个必须是 Ident(field)（关键字不行 → Err）
          否则 → Err（wrong usage of identifier：结构不能直接当值）
      full = path 为空 ? field : path + "." + field
      若 path 为空 且 constant(field) 有值 v（只有模块根上才有常量）：
          → 返回 Node{ Int(v), Int, konst: None, prim }        # konst 必须是 None
      按 kind_of(full)：
          Int     → segs 加 Field；返回叶子 Node{ Obj(..), Int, prim }
          Str     → 同上，类型 Str
          Struct  → segs 加 Field；path = full；at = 结构
          Array   → segs 加 Field；path = full + "[]"；at = 数组
          DictStr → segs 加 Field；path = full；at = 字典
          None 且 is_func(full) → segs 加 Field；path = full；at = 函数
          None → Err（invalid field name）
  at == 数组：
      下一个必须是 Sym([) → 吃掉；i = parse_arith(1)，prim 且类型 Int / Opaque，否则 Err；必须跟 Sym(])
          segs 加 Index(i)；at = 结构（数组元素都是结构，path 不变）
      不是 Sym([) → Err（数组不能直接当值）
  at == 字典：
      下一个必须是 Sym([) → 吃掉；k = parse_arith(1)，prim 且类型 Str / Opaque，否则 Err；必须跟 Sym(])
          segs 加 Key(k)；返回叶子 Node{ Obj(..), Str, prim }
  at == 函数：
      下一个必须是 Sym(() → 吃掉；读零个或多个实参，逗号分隔，每个实参用 parse_or()；必须跟 Sym())
          签名：每个实参按类型取一个字符 —— Int→i，Float→f，Bool→b，Str→s，Regex→r
              有实参是 Opaque → 返回 Node{ Abstain("实参类型未知"), Opaque, prim }
          ret = overload(path, 签名)；None → Err（wrong arguments）
          segs 加 Call(实参的 Expr)
          返回叶子 Node{ Obj(..), ret == 'i' ? Int : Str, prim }
      不是 Sym(() → Err（函数不能直接当值）
```

After a leaf, if `Sym(.)`, `Sym([)`, `Sym(()` still follow → Err (not a structure / not indexable / not a function).

`parse_iterator` uses the same loop, only stopping at `at == 数组` or `at == 字典` when the next token isn't `Sym([)`, returning the path and kind.

Unimplemented fields (`signatures`, `imphash` etc.) **parse as usual**: the schema has them, type checking proceeds. At evaluation the object tree lacks that node, so it naturally gives `Unknown`.

### 7.2 `skip_opaque`: unimplemented modules

Consume consecutive `.字段`, `[表达式]`, `(实参, …)`; contents inside brackets and parens are still parsed with `parse_or()` (so syntax checking isn't lost). Returns `Node{ Abstain("模块 <名字> 未实现"), Opaque, konst: None, prim: true }`.

---

## 8. How to split files

Once a file is registered in the budget ledger it **can no longer grow** (see `00-RULES.md`), so split as below, keeping each file within 400 lines:

| File | Contents |
|---|---|
| `y2.rs` | `mod` declarations + `parse_rules_v2` |
| `y2/lex.rs` | Section 1 |
| `y2/file.rs` | Section 2 |
| `y2/strings.rs` | Section 3 |
| `y2/cx.rs` | `Cx`, `Node`, `TyX`, token helper functions, `parse_condition`, `parse_or` / `parse_and` / `parse_not` / `parse_rel` |
| `y2/cx_arith.rs` | `parse_arith`, `parse_unary`, `make_bin`, `make_cmp`, `make_strop`, `make_matches` |
| `y2/cx_atom.rs` | `parse_atom`, string references, `parse_range`, `parse_string_ref` |
| `y2/cx_of.rs` | Section 5 |
| `y2/cx_for.rs` | Section 6 |
| `y2/cx_ident.rs` | Section 7 |

## 9. Easy-to-get-wrong spots

1. **`%`'s two identities.** `5 % 3` is modulo, `50% of them` is percentage. There is only one way to tell: whether the token right after `%` is `Kw(of)`.
2. **Parentheses.** After `(` always call `parse_or()`, then look at the returned node's `prim`. Don't write a separate "parentheses only parse arithmetic" branch.
3. **`konst` propagation.** Only propagate when both sides known; the sole exception is shift amount ≥ 64 where the result konst is directly 0.
4. **`>>`'s konst uses left shift.** Official typo; two vectors specifically verify this.
5. **`@a[i]`'s index isn't type-checked**, while x in `$a at x` is.
6. **Anonymous strings.** `$`'s name is the empty string. It can only be used as "current string" inside `for … of`; multiple can be declared; they can only be referenced via `them` or `($*)`.
7. **A string set is a list, not a set.** Don't deduplicate.
8. **Reference marking.** `them`, `($a*)`, `$a`, `#a`, `@a`, `!a` all count as references; `$` inside `for … of` doesn't.
9. **The `for` nesting limit is checked at the very start**, `for … of` also counts as a level.
10. **Module constants' konst is None.**
11. **Keywords can't be field names**: `pe.all` is an error because `all` lexes as `Kw`, not `Ident`.
12. **Recursion depth.** The repo has a set of fuzz tests (`tests/fuzz_sigscan.rs`) requiring no panic or hang on any input. Recursive descent blows the stack on `((((…` or `not not not …`, so put a depth counter in `Cx`: `parse_not`, `parse_unary`, `parse_atom`'s paren branch, and `parse_for` increment on entry and decrement on exit, over 200 → `Err("嵌套过深")`. The lexer loop must advance by at least one byte each round.
13. **No `unwrap`, no direct indexing.** Always get tokens via `self.toks.get(self.pos)`; the fuzzer feeds you any token sequence.