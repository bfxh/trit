# Task cards: complete YARA semantics (T00–T32)

> One PR per card. Acceptance commands in `README.md` §4; spec in `01`–`04`.
> Any semantics not written on a card abstain per red line 1; don't guess.

---

## P0 Infrastructure (blocking, must be done first)

### T00 Seam patch and baseline check

- **Effort**: 0.5 day
- **Prerequisite**: None (external patch not provided; the seam was implemented from scratch per 02/03/04, so this card becomes a check).
- **What to do**:
  1. On `e0f37d8`, check the committed seam modules (`expr/xval/xstr/xfacts/xloop/xeval/xscan/modreg/rule/pe2`).
  2. Verify all "verified" files in `04-CODE-MAP.md` §2 exist, and `y2.rs` /
     `pe2.rs` are still placeholders (`Err` / `Unknown`).
  3. Run `cargo test -p trit-re`, confirm the new `yara_expr_vectors` replay
     prints the seam readings (369 / 2363 / 0).
- **Acceptance**: Replay three numbers = 369 / 2363 / 0; all other gates green.
- **Off-limits**: Don't modify old files; don't delete existing tests; don't raise the ledger.
- **Depends on**: None.

### T01 Vector set, fixtures, and replay harness

- **Effort**: 1 day (if vectors must be generated now, add 0.5 day + a `yara-python 4.5.4` environment)
- **Prerequisite**: Externally provided 2732 vectors and `pe_fields.tsv`; minimal set already committed
  (`tools/gen_vectors.py` generates 79 + 4 rows).
- **What to do**:
  1. Commit the 2732 vectors and fixtures (hand edits forbidden).
  2. `tests/yara_expr_vectors.rs`: replay per the three-state verdict of `04-CODE-MAP.md` §5;
     `GAP_CEILING = 2363`; optional `YARA_EXPR_SHOW` grouping.
  3. `tools/check_vectors.py` verifies against the official engine; `tools/cite.py find '<条件>'`
     searches similar vectors by condition.
- **Acceptance**: Minimal-set replay **9 / 74 / 0**; `YARA_EXPR_SHOW=A` lists group A abstentions.
  After the full vector set is wired in, reset `GAP_CEILING` to the full set's non-ERR count.
- **Off-limits**: Vectors and fixtures are read-only; if wrong verdicts aren't 0, do not commit.
- **Depends on**: T00.

### T02 Budget ledger and task cards landed

- **Effort**: 0.5 day
- **What to do**:
  1. `git checkout e0f37d8 -- scripts/module_budget_baseline.json`.
  2. `python -I scripts/module_budget.py --update` registers new files and tightens old files.
  3. Copy this file into `tasks/T*.md` (if agents read cards as files).
- **Acceptance**: `module_budget.py` reports `capped == files`, `debt=0`.
- **Off-limits**: Don't hand-edit JSON; old file caps unchanged.

---

## P1 Frontend (`yaraparse/y2/`, parallel with P2)

### T10 Lexer `y2/lex.rs`

- **Effort**: 0.5 day
- **Must read**: `02-FRONTEND.md` §1 (including all of 1.8's unit test table).
- **Output**: `Tok` enum, `lex() -> Vec<Tok>` (never fails; errors use `Bad`).
- **Acceptance**: All 11 unit-test rows of §1.8 pass; `lex` doesn't panic or hang on any input
  (advances at least 1 byte each round).
- **Off-limits**: Whitespace is only ` \t\r\n`; `0X`/`0o8`/`1e3` etc. split into number+identifier per the spec.

### T11 Rule skeleton `y2/file.rs`

- **Effort**: 0.5 day
- **Must read**: `02-FRONTEND.md` §2.
- **Output**: `parse_rules_v2` top level and single-rule splitting; section order, duplicate names, tags,
  unreferenced-string checks; `Rule::from_parts(..., private)` + `with_flags`.
- **Acceptance**: An error inside a single rule only affects that rule (`Unsupported`), not later rules;
  record the rule name in the table before parsing the next one.
- **Off-limits**: `include` makes the whole file `Err`; unknown `import` makes the whole file `Err`.

### T12 strings section `y2/strings.rs`

- **Effort**: 0.5 day
- **Must read**: `02-FRONTEND.md` §3; old `yaraparse/valuemod.rs` (semantics unchanged).
- **Output**: Three value kinds (Text/Hex/Regex) + modifier matrix; wire in `Pattern::text_bytes` /
  `base64_plan` / `regex`.
- **Acceptance**: Duplicate modifiers, `xor`+`nocase`, non-`private` modifiers on hex →
  rule `Unsupported`; empty text string → `Unsupported`.
- **Off-limits**: Don't change `Pattern` semantics; non-UTF-8 + base64 → `Unscannable`.

### T13 Condition framework `y2/cx.rs`

- **Effort**: 0.5 day
- **Must read**: `02-FRONTEND.md` §4.1–4.2.
- **Output**: `Cx`, `Node`, `TyX`, `prim` propagation, `parse_condition` /
  `parse_or` / `parse_and` / `parse_not` / `parse_rel`, depth counting (>200 errors).
- **Acceptance**: Associativity of `not a == b`, `not a and b`, `defined a == b` matches
  the spec; extra trailing tokens in a condition → `Err`.
- **Off-limits**: The parenthesized branch always goes through `parse_or()`, don't write a separate "arithmetic only" path.

### T14 Arithmetic and comparison `y2/cx_arith.rs`

- **Effort**: 1 day
- **Must read**: `02-FRONTEND.md` §4.3–4.5; `01-SEMANTICS.md` §2, §3, §4.
- **Output**: Precedence climbing, unary `-`/`~`, `make_bin` / `make_cmp` /
  `make_strop` / `make_matches`, constant folding and compile-time div-by-zero/overflow checks.
- **Acceptance**: `INT64_MIN * 2` doesn't error, `1 * INT64_MIN` errors; `>>`'s konst
  uses left shift (official typo); float `==` uses `DBL_EPSILON`.
- **Off-limits**: `konst` is only for compile-time error checks, don't change the AST; module constants `konst=None`.

### T15 Atoms and string references `y2/cx_atom.rs`

- **Effort**: 1 day
- **Must read**: `02-FRONTEND.md` §4.4, §4.6; `01-SEMANTICS.md` §7.
- **Output**: Literals, `filesize`/`entrypoint`, `intN`, `#`/`@`/`!`,
  `$ref`/`at`/`in`, `parse_range`.
- **Acceptance**: `@a[i]` index isn't type-checked; x in `$a at x` must be Int; zero-hit
  `@b` is Undef, not a compile error.
- **Off-limits**: `StrWild` may only appear in string sets.

### T16 of / for / identifiers `y2/cx_of.rs`, `cx_for.rs`, `cx_ident.rs`

- **Effort**: 1.5 days (can split into three sub-cards)
- **Must read**: `02-FRONTEND.md` §5–§7; `01-SEMANTICS.md` §8–§10.
- **Output**: Quantifiers, string/rule sets, `for … of`, `for … in` (range/enum/array/dict),
  loop stack and slots (`2L` / `2L+1`), module paths `walk_object`, `skip_opaque`.
- **Acceptance**: Loop nesting ≤4; inner variables don't share names; `for … of` cannot nest; array iteration
  must use `[i]`; dictionary requires two variables; `pe.all` errors because a keyword isn't an `Ident`.
- **Off-limits**: Sets are multisets, no dedup; `for`'s level number is taken before entry.

### T17 Wire in `parse_rules_v2`

- **Effort**: 0.5 day
- **What to do**: Replace the placeholder `Err` with the real implementation; `yaraparse.rs` keeps only `mod y2;`
  and `pub use` (line count only decreases).
- **Acceptance**: Replay abstention count below the `GAP_CEILING` after T16; wrong verdicts 0.
- **Depends on**: T10–T16.

---

## P2 pe object model (`sigscan/pe2/`, parallel with P1)

### T20 Header / data directories / section table / overlay

- **Effort**: 1 day
- **Must read**: `03-PE-MODEL.md` §1–§3.
- **Output**: `build()`'s PE detection, COFF/optional header fields, data directories, section table,
  `full_name`, overlay; on non-PE `is_pe=0` + `missing_undef:true`.
- **Acceptance**: Zero wrong verdicts on header/section-table/overlay vectors in `pe_fields.tsv`;
  `entry_point` is `-1` when unmappable (defined).
- **Off-limits**: Don't use `crate::pe::PeInfo`; bounds-check every read.

### T21 Rich header

- **Effort**: 0.5 day
- **Must read**: `03-PE-MODEL.md` §4.
- **Output**: `rich_signature` structure + `version`/`toolid` functions.
- **Acceptance**: `pe64_full`'s `version(0x7809)==7`, `toolid(0x103)==14`,
  `version(0x7809,0x105)==2`; without Rich the whole node is `Undef`.
- **Off-limits**: Decrypt as 4-byte little-endian; functions give `Undef` when `len<16`.

### T22 Import table

- **Effort**: 1 day
- **Must read**: `03-PE-MODEL.md` §5.
- **Output**: `import_details`, `number_of_imports`,
  `number_of_imported_functions`, `imports()` overloads.
- **Acceptance**: `pe64_full`'s 3 DLLs / 6 functions; invalid DLL names and function names skipped;
  ordinal imports look up `ordinals`; delayed imports and regex overloads return `Unknown` per spec.
- **Off-limits**: `call` checks `is_pe` first; DLL/function name comparison is case-insensitive.

### T23 Export table

- **Effort**: 1 day
- **Must read**: `03-PE-MODEL.md` §6.
- **Output**: `export_details`, `number_of_exports`, `exports()` /
  `exports_index()` overloads.
- **Acceptance**: `pe64_full` 3 exports, ordinals 5–7; `exports(5)` doesn't hit
  (5 > 3); forwarder and name/offset Undef rules match.
- **Off-limits**: Follow §6's early-return order strictly; explicitly `Undef` missing fields.

### T24 Resources and version info

- **Effort**: 1.5 days
- **Must read**: `03-PE-MODEL.md` §7.
- **Output**: Resource traversal (including the official quirk of not advancing when `OffsetToData==0`),
  `resource_timestamp` / `resource_version`, `resources` array,
  `version_info` dictionary and list, `locale` / `language`.
- **Acceptance**: `pe64_full`'s 4 version-info entries; `ProductName` narrowed to
  `caf\xe9 -`; `Empty` is an empty string (defined); UTF-16 helper bounds rules match.
- **Off-limits**: Collection cap 65536; don't collect when `Size` is not in `1..=0x3FFFFFFF`.

### T25 Remaining properties and gap table

- **Effort**: 1 day
- **Must read**: `03-PE-MODEL.md` §8–§9.
- **Output**: `is_dll()` (returns `0x2000`/`0`), `is_32bit`/`is_64bit`,
  `section_index`, `rva_to_offset`, `calculate_checksum`, `pdb_path`;
  unimplemented items in §9 registered one by one in the `docs/YARA-EXPR.md` gap table.
- **Acceptance**: checksum folding order matches official; `pdb_path` three signatures.
- **Off-limits**: No special-casing for individual samples.

---

## P3 Wrap-up

### T30 Switch over the old frontend

- **Effort**: 1 day
- **Prerequisite**: T10–T17, T20–T25 all merged.
- **What to do**: Delete old frontend files per the switch card in `04-CODE-MAP.md`; `main.rs` /
  `yaraparse.rs` keep only the new entry points; line-by-line changes follow the card.
- **Acceptance**: Full tests + replay with 0 wrong verdicts; each old assertion change lists its vector ID.
- **Off-limits**: Separate PR; don't touch the pe model at the same time.

### T31 Docs and gap table

- **Effort**: 0.5 day
- **What to do**: `docs/YARA-EXPR.md` (syntax table, three-value propagation, known differences, gap table);
  `CHANGELOG.md` Unreleased; `SECURITY-RE.md` N4; `CALIBRATION.md`.
- **Acceptance**: `docs_hygiene` passes; every `Unknown`/`Unsupported` has a reason.

### T32 Full gates and real-sample cross-check

- **Effort**: 0.5 day
- **What to do**: All gates; `scripts/yara_diff.py` on N1 four-quadrant samples runs
  per-field rules generated by `tools/gen_value_probes.py`; DIFF 0.
- **Acceptance**: DIFF 0; `SUBSET-GAP` registered item by item; test count only increases.

---

## Task dependency graph

```
T00 → T01 → T02
        ├→ T10 → T11 → T12 → T13 → T14 → T15 → T16 → T17
        └→ T20 → T21 → T22 → T23 → T24 → T25
                                   ↓
                              T30 → T31 → T32
```

**Parallelizable**: `T10–T17` and `T20–T25` are two lines; `T30` waits for both to merge.