# trit-unsafe

Audit `unsafe` with three-valued logic (K3): judge each site **Safe / Unknown / Risky**, and combine per crate with K3's "or".

## Why three-valued

In an audit, most sites prove neither safe nor dangerous. Binarization has only two outcomes: report everything (noise drowns people) or report nothing (misses). Three values keep "can't tell" explicitly as `Unknown`:

| Verdict | Mapping | Meaning |
|---|---|---|
| Safe | `Ternary::False` | High-risk pattern + `// SAFETY:`/`# Safety` explanation + nearby assertions/bounds checks all present |
| Unknown | `Ternary::Unknown` | Only one piece of evidence (or no known high-risk pattern) |
| Risky | `Ternary::True` | High-risk pattern + neither explanation nor checks |

Combination uses `trit_core::Algebra::Kleene.or`: `F∨U=U`、`U∨T=T` (take the strongest evidence).
So one Risky site in a file makes the whole crate Risky.

## Usage

```bash
# 只看本仓
trit-unsafe scan --root .

# 连 Cargo.lock 里的依赖一起扫（从 ~/.cargo/registry 读源码）
trit-unsafe scan --root . --deps --top 20

# 排除机器生成的绑定（它们的每个 FFI 调用都会命中外联规则）
trit-unsafe scan --root . --deps --exclude windows --exclude linux-raw-sys --exclude spirv
```

`--strict`: exit 1 on any Risky. The workspace is currently clean (see below), so it can be used directly as a gate.

## What it detects

- **Sites**: `unsafe { ... }`, `unsafe fn`, `unsafe impl`, `unsafe trait`
- **High-risk patterns**: `transmute`, `from_raw_parts`, `get_unchecked`, `set_len`, `assume_init`,
  `copy_nonoverlapping`, `ptr::read/write`, `static mut`, `extern "C"`, `unreachable_unchecked`,
  `new_unchecked`, `align_to`, `offset_from`
- **Evidence**: `SAFETY` / `Safety` in comments up to 30 lines above (including `/// # Safety` doc sections);
  `assert`/`debug_assert`/`is_null`/`checked_`/`len` comparisons/`align`/`try_into`/`matches!` etc. within ±15/±20 lines
- **Signature-level** `unsafe fn/impl/trait` are always `Unknown` (they are only promises); undocumented signatures are counted separately as
  `undocumented_unsafe_signatures`; Risky in tests/examples/benches is counted separately and not included in strict

## Measurements (local machine, 2026-10-25)

| Scope | Files | Sites | Safe | Unknown | Risky |
|---|---|---|---|---|---|
| This repo `crates/` | 209 | 4 | 0 | 4 | **0** |
| This repo + 193 dependency crates | — | 224,696 | 312 | 180,997 | 43,376 |

**Risk mass is concentrated in binding crates**: `windows` 184,979 sites / 38,042 Risky, `linux-raw-sys` 5,900/3,730,
`spirv` 414/414 — these are machine-generated FFI wrappers hitting "every raw call has no SAFETY comment".

After excluding them, what's worth human review is:

| crate | Sites | Risky |
|---|---|---|
| `ash` (Vulkan bindings, hand-written) | 7,439 | **856** |
| `rustix` | 1,584 | 53 |
| `allocator-api2` | 214 | 20 |
| `tokio` | 868 | 15 |

Together with `cargo audit` (local offline DB): this repo's dependencies have **0 known vulnerabilities**, 1 unmaintained.

## Limitations (important)

- **`Safe` is not a UB proof**: it only means "common defensive evidence is present". Falsification needs Miri/loom/fuzzing.
- Lexical-level scan: no macro expansion, no cross-function reasoning; strings/comments are stripped (`r#"..."#` handled, char literals treated as ordinary chars).
- Generated bindings explode the Risky count—use `--exclude` or look at density, not absolute numbers.
- Does not replace `cargo clippy -W clippy::undocumented_unsafe_blocks` (which has AST precision but only runs on the workspace).