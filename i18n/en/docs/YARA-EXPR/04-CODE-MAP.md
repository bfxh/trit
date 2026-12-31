# 04 Code map: what the seam patch already has, and what's left

> State after applying `ref/0001-seam.patch`. Parts marked "ready interface" don't need rewriting; just understand the interface; parts marked "to write" are the content of task cards.
> All paths are relative to `crates/trit-re/`.

---

## 1. How data flows

```
.yar 文本
  │  yaraparse::parse_rules_v2                        ← 待写（T10–T16）
  ▼
Rule { patterns, condition: Condition::Expr(Box<Expr>), global, private_rule }
  │  SigScan::scan_file / scan_with_context
  ▼
sigscan/xscan.rs  scan_core                            ← 现成接口
  │   每条规则：扫串 → 每条串一个 StrFact{hits, exact, fixed_len}
  │   Condition::Expr → judge() → xeval::eval()
  │   旧的声明式变体 → eval::eval()（旧求值器，行为冻结）
  ▼
sigscan/xeval.rs  eval(&Expr, &XCtx, &mut Env) -> Val   ← 现成接口
  │   算术/比较 → xval.rs      字符串算子 → xstr.rs
  │   串事实 → xfacts.rs       循环与 of → xloop.rs
  │   模块对象 → modreg.rs → pe2::build / pe2::call     ← 这两个待写（T20–T25）
  ▼
Val → 规则裁决 Ternary → global / private 处理 → SigReport
```

The old and new frontends coexist until the switch (T30): `parse_rules` is the old one and works as-is; `parse_rules_v2` is the new one and returns `Err` during the seam stage.

## 2. File inventory

### Ready interfaces (don't change unless a task card explicitly says so)

| File | Lines | Contents | How it was verified |
|---|---|---|---|
| `src/sigscan/expr.rs` | 273 | AST: `Expr`, `Quant`, `Iter`, `OfSet`, `OfTail`, `ObjPath`, `RegexLit` | Compiles; used by evaluator and unit tests |
| `src/sigscan/xval.rs` | 389 | `Val`, sentinel normalization, `bin` / `cmp` / `neg` / `bit_not` / `not` / `defined`, `ss_compare` | 4 unit tests, each matching an official reading |
| `src/sigscan/xstr.rs` | 123 | Seven string operators | Replayed 72 literal readings in the vector files |
| `src/sigscan/xfacts.rs` | 178 | `StrFact`: `found` / `found_at` / `found_in` / `count` / `count_in` / `offset` / `length` / `count_vs` | 2 unit tests |
| `src/sigscan/xloop.rs` | 370 | `run_loop`, `eval_for`, `of_result`, `eval_of` | 3 unit tests |
| `src/sigscan/xeval.rs` | 289 | `XCtx`, `Env`, `Slot`, `eval`, `EVAL_BUDGET` | See next line |
| `src/sigscan/xtests.rs` | 451 | 7 end-to-end unit tests building ASTs by hand, about 100 assertions | Each assertion matches an official reading or a three-state design rule |
| `src/sigscan/xscan.rs` | 210 | `scan_core`, `scan_file`, `judge`, `apply_global`, `Rule::with_flags`, `Rule::report_hits` | Rule-level unit tests in `xtests.rs` |
| `src/sigscan/modreg.rs` | 176 | `Node`, `Mods`, `walk`, `value`, `items`, `c_str` | Compiles; path logic verified by vectors once the pe tree is wired in |
| `src/sigscan/pattern_bytes.rs` | 75 | `Pattern::text_bytes` | 1 unit test |
| `src/sigscan/pe2/rva.rs` | 173 | `pe_header`, `rva_to_offset` | 2 unit tests, matching official readings on synthetic samples |
| `src/sigscan/pe2/schema.rs` | 280 | pe declaration table + `kind_of` / `is_func` / `overload` | Generated file; 1 unit test |
| `src/sigscan/pe2/consts.rs` | 201 | 171 constants + `constant` | Generated file; values read from the official engine |
| `src/sigscan/pe2/ordinals.rs` | 563 | Ordinal name table + `ord_name` | Generated file; 1 unit test |
| `tests/yara_expr_vectors.rs` | 169 | Vector replay | Seam stage: 0 wrong verdicts |
| `tests/data/yara_expr/` | | 2732 vectors + 10 samples | Checked against official engine by `tools/check_vectors.py` |

### Placeholders (to write)

| File | Current state | Task |
|---|---|---|
| `src/yaraparse/y2.rs` | `parse_rules_v2` returns `Err` | T10–T16 |
| `src/sigscan/pe2.rs` | `build` returns `Node::Unknown`, `call` returns `Val::Unknown` | T20–T25 |

### Old files touched

| File | Change |
|---|---|
| `src/sigscan.rs` | `Condition` gains an `Expr(Box<expr::Expr>)` variant; module declarations changed to one per line with comments |
| `src/sigscan/eval.rs` | Adds one branch: old evaluator returns `Unknown` on `Condition::Expr` |
| `src/sigscan/scan.rs` | Loop body moved to `xscan.rs`, leaving only four entry points |
| `src/sigscan/rule.rs` | `Rule` gains `global`, `private_rule`; `RuleVerdict` gains `private`; `report_hits` moved to `xscan.rs` |
| `src/yaraparse.rs` | Adds `mod y2;` and `pub use y2::parse_rules_v2;` |

## 3. Interfaces you will use

### 3.1 What the parser must produce (`sigscan::expr`)

```rust
pub enum Expr {
    Int(i64), Float(u64 /* f64 的位模式 */), Str(Vec<u8>), Bool(bool), Regex(RegexLit),
    Filesize, Entrypoint,
    ReadInt { signed: bool, bytes: u8, big_endian: bool, at: Box<Expr> },
    Found(StrRef), FoundAt(StrRef, Box<Expr>), FoundIn(StrRef, Box<Expr>, Box<Expr>),
    Count(StrRef), CountIn(StrRef, Box<Expr>, Box<Expr>),
    Offset(StrRef, Box<Expr>), Length(StrRef, Box<Expr>),
    Var(u8),                      // 值型循环变量：整数、字符串、字典的键和值
    Obj(ObjPath),                 // 模块对象取值或函数调用
    Neg { float: bool, e: Box<Expr> }, BitNot(Box<Expr>),
    Bin { op: BinOp, float: bool, a: Box<Expr>, b: Box<Expr> },
    Cmp { op: CmpOp, kind: CmpKind, a: Box<Expr>, b: Box<Expr> },
    StrOp(StrOp, Box<Expr>, Box<Expr>), Matches(Box<Expr>, RegexLit),
    Not(Box<Expr>), Defined(Box<Expr>), And(Box<Expr>, Box<Expr>), Or(Box<Expr>, Box<Expr>),
    StrToBool(Box<Expr>),
    Of { quant: Quant, set: OfSet, tail: OfTail },
    For { quant: Quant, iter: Iter, slot: u8, body: Box<Expr> },
    RuleRef(String),
    Abstain(String),              // 记名弃权：求值恒 Unknown
}

pub enum StrRef { Id(usize), Current }
pub enum Quant { All, Any, None, N(Box<Expr>), Percent(Box<Expr>) }
pub enum Iter  { Range(Box<Expr>, Box<Expr>), Ints(Vec<Expr>), Strs(Vec<Expr>),
                 Array(ObjPath), Dict(ObjPath), Strings(Vec<usize>) }
pub enum OfSet { Strings(Vec<usize>), Rules(Vec<String>) }
pub enum OfTail { Plain, At(Box<Expr>), In(Box<Expr>, Box<Expr>) }
pub struct ObjPath { pub root: Root, pub segs: Vec<Seg> }
pub enum Root { Module(String), Var(u8) }
pub enum Seg  { Field(String), Index(Box<Expr>), Key(Box<Expr>), Call(Vec<Expr>) }

impl RegexLit { pub fn new(src: &str, nocase: bool, dotall: bool) -> Self }
```

`CmpOp` is `sigscan::CmpOp` (`Eq Ne Lt Le Gt Ge`), already present in the old code.

Examples of building ASTs are all in `src/sigscan/xtests.rs`; when writing the parser, look there for which node each syntax maps to. A few key points:

- Loop variable slots: the L-th loop level (L starting at 0) has its first variable at `2 * L`, second at `2 * L + 1`.
- Member access `s.name` on an object loop variable `s` (`for any s in pe.sections`) is `Expr::Obj(ObjPath { root: Root::Var(槽位), segs: [Field("name")] })`.
- Dictionary loop `for k, v in pe.version_info`: both `k` and `v` are `Expr::Var(槽位)`.
- `@a` equals `Offset(.., Int(1))`, `!a` equals `Length(.., Int(1))`.
- Strings entering boolean context must be wrapped in `StrToBool`.
- Constant `pe.MACHINE_AMD64` directly produces `Expr::Int(值)`.
- Function call `pe.imports("a", "b")`: `segs = [Field("imports"), Call([Str("a"), Str("b")])]`.

### 3.2 Assembling rules

```rust
// 旧接口，照用：
Rule::from_parts(name: String, patterns: Vec<(String, Pattern)>, condition: Condition, private: Vec<usize>) -> Rule
// 新增：
rule.with_flags(global: bool, private_rule: bool) -> Rule       // 用上它之后删掉它上面那行 #[allow(dead_code)]

Pattern::text_bytes(needle: &[u8], nocase, wide, ascii_too, xor: Option<(u8, u8)>, fullword) -> Pattern
Pattern::hex(spec: &str) -> Result<Pattern, String>             // 旧
Pattern::regex(body: &str, nocase, wide, xor: bool, fullword) -> Pattern   // 旧
Pattern::base64_plan(…)                                         // 旧，签名见 sigscan/b64.rs
```

### 3.3 pe side

```rust
// sigscan/pe2/rva.rs
pub(crate) fn pe_header(d: &[u8]) -> Option<PeHeader>           // 官方的 PE 判定
pub(crate) fn rva_to_offset(d: &[u8], h: &PeHeader, rva: u64) -> Option<u64>   // None = 官方的 -1
impl PeHeader { pub nt: usize; pub plus: bool; fn opt(&self) -> usize; fn section_table(&self, d: &[u8]) -> usize }

// sigscan/pe2/schema.rs
pub(crate) fn kind_of(path: &str) -> Option<Kind>               // Kind: Int Str Struct Array DictStr
pub(crate) fn is_func(path: &str) -> bool
pub(crate) fn overload(path: &str, signature: &str) -> Option<char>   // 返回类型 'i' 或 's'

// sigscan/pe2/consts.rs
pub(crate) fn constant(name: &str) -> Option<i64>

// sigscan/pe2/ordinals.rs
pub(crate) fn ord_name(dll: &[u8], ordinal: u16) -> String
```

The parser lives under `yaraparse`; access these via paths like `crate::sigscan::pe2::schema::kind_of`. Visibility has already been opened up in the seam patch (`pub(crate)`), no need to touch it again.

## 4. The three temporary `#[allow(dead_code)]`

| Location | When to delete |
|---|---|
| `Rule::with_flags` in `src/sigscan/xscan.rs` | T11: the parser starts calling it |
| `enum Node` in `src/sigscan/modreg.rs` | T20: `pe2::build` starts constructing these variants |
| `#![allow(dead_code)]` on line 1 of `src/sigscan/pe2.rs` | After T16 the tables and `rva` are all used; delete it when T20 finishes, and clippy must still pass |

## 5. How to read vector replay

```bash
cargo test -p trit-re --test yara_expr_vectors -- --nocapture
```

```
expr_core.tsv: 一致 334 / 弃权 1074（上限 1074）/ 错判 0
  各组弃权（ID 首字母: 条数）：[('A', 133), ('B', 61), ('U', 103), ('L', 122), ('S', 96), ('N', 48), ('F', 53), ('M', 248), ('I', 181), ('E', 29)]
rule_level.tsv: 一致 35 / 弃权 37（上限 37）/ 错判 0
pe_fields.tsv: 一致 0 / 弃权 1252（上限 1252）/ 错判 0
```

These are seam-stage readings: the new frontend knows nothing, so the 334 + 35 cases where official errors are "agree" (this side also rejects), and everything else abstains. Your job is to bring the abstention count down while keeping wrong verdicts at 0.

To inspect which abstentions remain in a group item by item:

```bash
YARA_EXPR_SHOW=A cargo test -p trit-re --test yara_expr_vectors -- --nocapture     # A 组
YARA_EXPR_SHOW=LM cargo test …                                                     # L 组和 M 组
YARA_EXPR_SHOW=all cargo test …                                                    # 全部
```

How the three outcomes are decided (in `replay` of `tests/yara_expr_vectors.rs`):

| Official | This side | Outcome |
|---|---|---|
| Hit set X | Hit set X | Agree |
| Compile error | Rejects (`Err` or `Unsupported`) | Agree |
| Has a verdict | `Unknown`, or rejects | Abstain |
| Compile error | `Unknown` | Abstain |
| Hit set X | Hit set Y (Y ≠ X) | **Wrong verdict** |
| Compile error | Gave a hit set | **Wrong verdict** |