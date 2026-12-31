# 01 Semantics spec: how official YARA 4.5.4 actually computes

> This file is the **single source of truth**. Every item comes from actual output of the official engine (frozen in `vectors/*.tsv`, 2732 rows total) or from libyara v4.5.4 source.
> Bracketed text is a vector ID, e.g. `[A007]` refers to the row with ID A007 in `vectors/expr_core.tsv`.
> When implementing something not written here: **do not guess**. First check the vector files for a similar reading; if none, make it abstain (`Unknown` / `Unsupported`).

Notation: `U` means `uint8(filesize)`, which is undefined on any file (out-of-bounds read).

---

## 1. Two kinds of "no value"

| Name | Meaning | Examples | Final verdict |
|---|---|---|---|
| `Undef` | Official undefined: **definitely** no value | Out-of-bounds index, out-of-bounds read, `@a[1]` of a zero-hit string, runtime division by zero, pe fields on a non-PE file | No hit (False) |
| `Unknown` | Missing evidence: trit's own abstention | Truncated input, hit table capped, scan budget exhausted, string unscannable, missing PE context, field not implemented, loop budget exhausted | Unknown |

The two propagate separately all the way, merging only at the rule verdict: nonzero value → True; value 0 or `Undef` → False; `Unknown` → Unknown.

**Sentinel value**: when an integer result happens to equal `0xFFFABADAFABADAFF` (i.e. `-0x5452505452501`), official treats it as undefined [A100–A105]. In the implementation all integer results are normalized through `xval::int()`.

---

## 2. Three-state propagation of operators

### 2.1 Strict operations (table 1)

Applies to: `+ - * \ %`, `& | ^ << >>`, `~`, unary `-`, the six comparisons, string operators, `matches`, arguments of `intN()`, array indices, dictionary keys, function arguments, `x` in `$a at x`, range endpoints.

|  | b has value | b = Undef | b = Unknown |
|---|---|---|---|
| **a has value** | Compute per official | Undef | Unknown |
| **a = Undef** | Undef | Undef | Undef |
| **a = Unknown** | Unknown | Undef | Unknown |

- `Unknown` meeting `Undef` gives `Undef`: whatever the unknown side actually is, the official result is undefined, so this is definite.
- Arithmetic has **no short-circuit**: `U * 0`, `U & 0` are undefined [U011–U015], so `Unknown * 0` cannot be treated as 0.
- **The only exception**: float `<`. When either side is undefined the result is 0 (defined); the other five float comparisons remain undefined [U070–U087].

### 2.2 Unary and verdict (table 2)

| x | Has value n | Undef | Unknown |
|---|---|---|---|
| `not x` | n being 0 gives 1, else 0 | Undef | Unknown |
| `defined x` | 1 | 0 | Unknown |
| Rule verdict | n nonzero True, n 0 False | False | Unknown |

Readings: `not (U == 0)` does not hit [U002]; `defined U` does not hit, `not defined U` hits [U024–U025].

### 2.3 `and` and `or` (table 3)

First collapse operands to three values: nonzero is T; 0 or `Undef` is F; `Unknown` is U. Rows are left operand a, columns are right operand b.

| `a and b` | b = T | b = F | b = U |
|---|---|---|---|
| **a = T** | 1 | 0 | Unknown |
| **a = F** | 0 | 0 | 0 |
| **a = U** | Unknown | 0 | Unknown |

| `a or b` | b = T | b = F | b = U |
|---|---|---|---|
| **a = T** | a's **original value** | a's original value | a's original value |
| **a = F** | 1 | 0 | Unknown |
| **a = U** | 1 (when a is boolean) / Unknown | Unknown | Unknown |

Key points:

- The result of `and`, `or` is always defined. So `not (U == 0 or U == 1)` hits and `not (U == 0 and true)` hits [U034–U058].
- `or` returns the left operand's **original value** when it is true, not 1. This is only visible in loop counting: `for 2 i in (0..0) : (5 or false)` hits, `(false or 5)` does not [L056–L057].
- "a is boolean" means `Expr::is_boolean()` is true (comparisons, string operators, `not`, `defined`, `and`, string references, `of`, `for`, rule references). When a is integer-typed the original value is uncertain, so it gives `Unknown`.

### 2.4 Boolean context

Any expression can be a condition [B001–B033]:

| Type | Condition for true | Reading |
|---|---|---|
| Integer | Nonzero | `filesize` hits, `0` doesn't, `-1` hits |
| Float | **Bit pattern** nonzero | `1.5` hits, `0.0` doesn't, `-0.0` hits [B011] |
| String | Nonempty (the parser wraps a `StrToBool` around it) | `"abc"` hits, `""` doesn't |
| Bare regex | Always true | `/a/` hits [B075] |

Places where a string enters boolean context: root of a rule condition, operands of `and` / `or` / `not` / `defined`, loop body.

---

## 3. Integer arithmetic (runtime)

All are 64-bit signed. Implementation in `sigscan/xval.rs::bin` (unit-tested against official readings).

| Operation | Rule | Reading |
|---|---|---|
| `+ - *` | Wrap around | `9223372036854775807 + (filesize - 60) < 0` hits [A066] |
| `\` | Truncate toward zero; divisor 0 or `INT64_MIN \ -1` → Undef | `-5 \ 2 == -2` [A043]; `1 \ (filesize - filesize)` is undefined [A009–A010] |
| `%` | Result takes dividend's sign; divisor 0 or `INT64_MIN % -1` → Undef | `-5 % 3 == -2`, `5 % -3 == 2` [A045–A046] |
| `<<` | Shift amount < 0 → Undef; ≥ 64 → 0; else unsigned left shift | `1 << 63 < 0`, `1 << 64 == 0` [A050–A051] |
| `>>` | Shift amount < 0 → Undef; ≥ 64 → 0 (negative numbers too); else arithmetic right shift | `-8 >> 1 == -4`, `-1 >> 64 == 0` [A049, A054] |
| `~`, unary `-` | Bitwise complement; wrapping negation | `~0 == -1` |

The integer division operator is `\`. `/` is always the start of a regex, so `filesize / 2 > 1` is a syntax error [A007].

## 4. Floats

- Literals look like `1.5` (digits required on both sides of the dot). `1.`, `.5`, `1e3`, `1.5KB` are all errors [A097–A099, F062–F063].
- Mixing integers and floats converts integers to float. Floats only allow `+ - * \`, unary `-`, and the six comparisons; using them with `% & | ^ << >> ~`, `intN()` arguments, or indices is a compile error [F030–F038].
- `==` is "absolute difference < `DBL_EPSILON`", `!=` is "≥"; the other four are exact comparisons. So `0.1 + 0.2 == 0.3` hits while `0.1 + 0.2 > 0.3` also hits [F007–F008].
- Float division by 0 doesn't error: `1.0 \ 0 > 1` hits (infinity); `0.0 \ 0` is NaN, defined, and neither `==` nor `!=` holds [F016–F023].

## 5. Reading functions

`int8 int16 int32 uint8 uint16 uint32` and their `be` variants, 12 in total. No 64-bit versions [N042].

- Argument is any integer expression. Negative offset, out-of-bounds → Undef [N003–N006, N038–N041]. The offset is **not** truncated to 32 bits (unlike array indices).
- Signed versions sign-extend: `int8(255) == -1` [N009].
- Truncated input always gives `Unknown` (existing discipline, unchanged).
- `filesize`: `Unknown` when input is truncated.
- `entrypoint`: `Unknown` when the caller passed no entrypoint (existing discipline). Official gives undefined on non-executable files [N055–N057]; those three are registered abstentions.

## 6. Strings

### 6.1 Literals

Only six escapes: `\t \r \n \" \\ \xHH` (HH exactly two hex digits). Other escapes, newlines in literals, and unclosed literals are all errors [S111–S118]. Literals may contain any non-ASCII bytes (they enter the byte string as-is). Empty string literals are legal in conditions, and an error in the `strings:` section [E004].

### 6.2 Comparisons and operators

Implementation in `sigscan/xval.rs::ss_compare` and `sigscan/xstr.rs` (replayed 72 official readings).

- All six comparisons compare byte by byte as **signed bytes**, shorter is smaller when one is a prefix: `"\xff" < "a"` hits, `"\x00" > "\xff"` hits, `"a\x00" > "a"` hits, `"abc" == "abc\x00"` doesn't hit [S070–S097].
- 8 operators: `contains icontains startswith istartswith endswith iendswith iequals matches`.
- All are length-aware and do not truncate at NUL [S103–S106].
- An empty needle always hits: `"abc" contains ""`, `"" contains ""`, `"abc" startswith ""` [S002–S003, S014].
- Case-insensitive versions only fold ASCII A–Z: `"\xC4" icontains "\xE4"` doesn't hit, `"[" iequals "{"` doesn't hit [S099–S100, S107–S109].
- Operands must be strings, otherwise compile error [S058–S069]. Strings have no `+ - * \` operators [B059–B062].

### 6.3 `matches`

- The right side must be a regex literal [S061]. Flags are only `i` (case-insensitive) and `s` (`.` matches newline); when both are present the order must be `is` [S044–S045].
- It is an **unanchored search**: `"abc" matches /b/` hits, `/^b/` doesn't [S034–S035].
- Without the `s` flag `.` doesn't match newline [S040–S043].
- Empty regex `//` is an error (it's actually treated as a comment) [S053].
- The regex engine is the existing Pike VM (`sigscan/regex.rs`, unchanged). Syntax undefined by the engine: that `matches` node evaluates to `Unknown`.

---

## 7. String-related primary expressions

Notation: `$a` hits in the `text` sample at offsets 0, 20, 39; `$b` has zero hits.

| Expression | Semantics | Reading |
|---|---|---|
| `$a` | 1 if there are hits | [M001] |
| `$a at x` | Any hit exactly at x; x negative just means no hit | `$a at 20` hits [M047]; `$a at -1` doesn't [M054] |
| `$a in (lo..hi)` | A hit in the range, both ends inclusive; runtime lo > hi just means no hit | [M058–M065] |
| `#a` | Hit count | `#a == 3` [M003] |
| `#a in (lo..hi)` | Hit count in the range | `#a in (1..38) == 1` [M035] |
| `@a[i]` | Offset of the i-th hit, **i starts at 1**; `@a` equals `@a[1]` | `@a[2] == 20` [M007] |
| `!a[i]` | Match length of the i-th hit; `!a` equals `!a[1]` | `!a == 2` [M024] |

Undefined cases (all **not** compile errors):

- `@a[0]`, `@a[-1]`, `@a[超过命中数]`, `@b` on a zero-hit string [M009–M016, M181–M185]. Same for `!a`.
- When `x`, `lo`, `hi`, `i` is undefined, the whole expression is undefined [M051–M053, M066–M069].
- The index of `@a[i]` is **not type-checked**: `@a[1.5]`, `@a["x"]` compile, result undefined [M022–M023]. Implementation: float uses its bit pattern as an integer, string directly gives Undef.

x in `$a at x` must be integer-typed (`$a at 1.5` is a compile error [M055]).

When used as integers: `#a` is 3 so true, `@a` is 0 so false, `!a` is 2 so true [M004, M163, M032].

### 7.1 Incomplete scan (trit's own rule, official has no such concept)

"Incomplete" means: input truncated, hit table capped (65536), scan budget exhausted, string unscannable. Implementation in `sigscan/xfacts.rs`.

| Expression | Recorded hits can prove | Can't prove, scan complete | Can't prove, scan incomplete |
|---|---|---|---|
| `$a` | 1 | 0 | Unknown |
| `$a at x` | x in hit table gives 1 | 0 | Unknown |
| `$a in (lo..hi)` | hit in range gives 1 | 0 | Unknown |
| `#a`, `#a in (…)` | Exact count | Exact count | Unknown; but `#a <比较> 常数` still decides when a lower bound decides true/false |
| `@a[i]` | Offset of the i-th hit | Undef | Undef when i ≤ 0, else Unknown |
| `!a[i]` | Fixed-length patterns give static length, variable-length give Unknown | Undef | Same as above |

The two existing folds at the `scan` layer are kept as-is: containing an unscannable string → whole rule Unknown; under incomplete scan a rule being False → folded to Unknown.

---

## 8. `of` quantifiers

Form: `<量词> of <集合>`, with optional tail `at x` or `in (lo..hi)`.

- Quantifiers: `all`, `any`, `none`, integer expression N, percentage `x%`.
- Sets: `them`, `($a, $b*, …)`. The set is a **multiset**: `2 of ($a, $a)` hits [M084–M086]. `$a*` matches all strings whose name starts with `a`; `them` equals `($*)`.
- Let found = number of satisfied items in the set, count = number of items:

| Quantifier | Result |
|---|---|
| `all`, or N is undefined at runtime | found ≥ count |
| `none`, or N is 0 at runtime | found == 0 |
| N (nonzero) | found ≥ N (negative N always true) |
| `x%` | `(found / count) * 100 >= x` (float); x undefined ⇒ result undefined |

Readings: `U of them` hits (as all) [M103]; `(filesize - 61) of them` is 0 of, `$a` has hits so it doesn't hit [M105]; `(0 - filesize) of them` hits [M108]; runtime `0%` always true [M101].

- Operand of the tail is undefined → whole expression undefined [M118–M119, M124–M126].
- Percentage cannot take a tail [M290–M291]; tails cannot be chained [M296–M297].
- Rule sets: `any of (a*)`, `2 of (a1, a2)`. Only for rule names, no tail, not usable in `for … of` [R018–R023].

When items with `Unknown` appear (t / f / u = counts of satisfied / unsatisfied / unknown items): implementation in `sigscan/xloop.rs::of_result`.

- all: f > 0 gives 0; else u > 0 gives Unknown; else 1.
- none: t > 0 gives 0; else u > 0 gives Unknown; else 1.
- N: t ≥ N gives 1; t + u < N gives 0; else Unknown.
- The quantifier itself being Unknown → Unknown.

---

## 9. Loops

Forms:

```
for <量词> <变量> in <迭代源> : ( <体> )
for <量词> of <串集合> : ( <体> )
```

### 9.1 Iteration sources

| Iteration source | Loop variable | Notes |
|---|---|---|
| `(lo..hi)` | One integer | **Both ends inclusive** [L001–L004]; `lo == hi` iterates once [L010] |
| `(e1, e2, …)` | One integer | Elements can be any integer expression, can be undefined (the variable is undefined that round) [L093–L095]; single element works too: `(filesize)` [L091] |
| `("a", "b")` | One string | [L097–L099] |
| Array, e.g. `pe.sections` | One object | Access fields like `s.name` |
| Dictionary, e.g. `pe.version_info` | Two: key (string), value | Variable count must be 2 |
| String set (`for … of`) | None; body uses `$` `#` `@` `!` | See 9.4 |

Three sources of zero iterations: runtime lo > hi; either endpoint undefined; the iterated array or dictionary is undefined (non-PE file).

### 9.2 Official algorithm

When evidence is complete, execute **verbatim** (implementation in `sigscan/xloop.rs::run_loop`, unit-tested):

```
count = 0; iters = 0
对迭代器的每一项：
    body = 求值(循环体)              # 原值，可能是 undefined
    iters += 1
    继续 = 量词是 all（或 N 为 undefined）? body != 0
         : 量词是 none（或 N 为 0）     ? body != 1
         :                               count + body < N
    若 body 有值：count += body      # 累加原值，不是 0/1
    若不继续：跳出
结果 = iters == 0 ? 0
     : all  ? count == iters
     : none ? count == 0
     :        count >= N
```

When body is undefined, the comparisons above use the sentinel bit pattern as-is, and all three quantifiers continue.

Readings that follow:

- Zero iterations: `all`, `any`, `none` are **all false**, and definitely false [L013–L019].
- Body undefined: `all` false, `any` false, `none` true [L029–L034].
- Original-value accumulation: `for 2 i in (0..0) : (5)` hits; `for all i in (0..2) : (5)` doesn't; `for 3 i in (1..2) : (i)` hits [L038–L055].
- Which expression values are 0/1: comparisons, `and`, `not`, `defined`, strings as condition, `false or 5`. Which carry original values: integer expressions, floats (bit pattern), `5 or false` [L056–L070].
- Runtime negative quantifier: true as soon as it iterated once [L079–L080].

### 9.3 When `Unknown` appears

- `Unknown` in a loop body: switch to three-value counting, same rule as section 8 (t is times value 1, f is times value 0 or Undef). If original values other than 0/1 also appeared, the whole loop gives `Unknown`.
- Quantifier, endpoints, or iterated object is `Unknown`: loop gives `Unknown`; if zero iterations can be proved it still gives 0.
- Budget: per-rule limit on total loop-body evaluations `EVAL_BUDGET` (2^22); exhausted gives `Unknown`.

### 9.4 `for … of`

- Iterates **every** string in the set, including zero-hit ones [M206, M207, M235, M237].
- In the body: `$` current string has hits; `$ at x`; `$ in (…)`; `#` hit count; `@` / `@[i]`; `!` / `![i]`.
- These four symbols used outside `for … of` are a compile error [M154–M160].
- `for … of` cannot be nested inside another `for … of`; nesting with `for … in` in either direction is fine [M153, M145, M146].

### 9.5 Scope

- Loop variables are only visible in their own body; using them outside is "undefined identifier" [L122–L123, L126].
- Inner variables cannot share a name with any outer variable [L118–L119].
- At most 4 nesting levels (both `for` kinds count) [L120–L121].
- Loop variables shadow same-named modules: `for any pe in (0..1) : (pe == 1)` hits, `pe.is_pe` in the body is an error [L148–L149].
- Integer or string loop variables cannot be followed by `.` `[` `(` [L150–L152].
- Object loop variables cannot be used directly as values: `for any s in pe.sections : (s == 1)` is an error [I149–I150].

---

## 10. Module objects

### 10.1 Value access

- Array indices are first truncated to a **32-bit signed** number before indexing: `pe.sections[4294967296]` equals `pe.sections[0]` [I007–I011]. Negative or out-of-bounds → Undef.
- Dictionary keys are case-sensitive; not found → Undef [I019–I022]. Keys are truncated at the first NUL.
- Functions: any undefined argument → result undefined.
- Module constants (`pe.MACHINE_AMD64` etc.) are file-independent and defined on any file [I189].

### 10.2 Non-PE files

`pe.is_pe` is 0 (defined); constants are defined; **all other fields and functions are undefined** [I183–I223]. So `not (pe.number_of_sections == 0)` doesn't hit, `not for any s in pe.sections : (true)` hits.

### 10.3 Evidence state (trit's own rule)

| Entry point | Result of `pe.*` |
|---|---|
| `scan`, `scan_with_entrypoint`, `scan_with_context(.., None)` | Unknown (except constants) |
| `scan_with_context(.., Some(info))`, input not truncated | Official semantics |
| `scan_file` (used by CLI) | Official semantics; non-PE as in 10.2 |
| Any entry point, input truncated | Unknown |

For concrete pe field value rules see `03-PE-MODEL.md`.

---

## 11. Rule level

- **Rule references**: when the identifier is a previously defined rule name, the value is whether that rule hits (1 / 0, always defined) [R010–R015]. Referencing a later rule is a compile error [R016]. Self-reference is legal and the value is 0 [R017]. Rule references are boolean-typed and cannot take part in arithmetic or comparisons [R011–R012].
- **`private rule`**: evaluated as usual, can be referenced, does not appear in results [R001–R002].
- **`global rule`**: if any global rule doesn't hit (including undefined), the whole file has no hits, regardless of whether it's written earlier or later [R003–R009].
- **`import`**: modules must be `import`ed before use, and the `import` must come before the rule using it [R025–R027]. Unknown module name is an error [R029].
- Unimplemented modules (`math`, `hash` etc.): usable after `import`, all values `Unknown`.

When `Unknown` appears: a referenced rule being Unknown or Unsupported → the reference site is `Unknown`; a global rule being Unknown → other rules' True degrade to Unknown, False unchanged. Implementation in `sigscan/xscan.rs`.

---

## 12. How to read vector files

| File | Rows | Columns |
|---|---|---|
| `vectors/expr_core.tsv` | 1408 | `id  fixture  strings  cond  official` |
| `vectors/pe_fields.tsv` | 1252 | Same as above |
| `vectors/rule_level.tsv` | 72 | `id  fixture  source  official` |

- `official`: `HIT` / `MISS` / `ERR` (official compile error) / `CRASH` (official compiler crash, treated as ERR); the rule-level file is `HITS:<逗号分隔的规则名>` or `ERR`.
- `strings` being `-` means no strings section; multiple strings are separated by two spaces.
- `\u{HH}` in a field means one raw byte (bytes outside 0x20–0x7E are all written this way).
- The rule source for single-condition vectors is fixed as:

```
import "pe"
rule v {
 strings:
  <strings>
 condition:
  <cond>
}
```

- Samples live in `fixtures/<名字>.hex`, 32 bytes of hex per line. `text` is 61 bytes of text, `bytes256` is 0x00–0xFF, the rest are synthetic PEs.
- The first letter of an ID is the topic: A arithmetic, B boolean context, U undefined propagation, L loops, S strings, N reading functions, F floats, M string primary expressions and `of`, I indices and objects, E string declarations, P/Q pe fields, R rule level.