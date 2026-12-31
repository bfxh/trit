# LOGGING: Unified Runtime Logging

> Positioning: the single switch for diagnostic output across the repository. Answers three questions: should this message appear, with which level should it appear,
> and where should it go (terminal or file, text or JSONL).
> Boundary: logging only; no metrics collection, no distributed tracing, no log rotation or compression; after `TRIT_LOG_FILE`
> is enabled the file grows forever and the caller owns its lifecycle.
> Status: **implemented** (`cargo test -p trit-log` 8/8 + doctest; repository-wide `eprintln!` diagnostics
> migrated, long-task progress lines moved to `info/debug`, result output still goes to stdout).

## 1. Why Separate "Diagnostics / Results"

Before migration the repository had 625 `println!` and 240 `eprintln!` calls (`crates/*/src`), with two kinds of things mixed together: training progress, GPU adapters, skip reasons, JSON, tables, and paths all wrote to the same stdout. Consequences:

- when scripts wanted to parse results, progress lines were mixed in;
- to keep a log of a long task for tomorrow, one had to `tee` manually, and `tee` does not distinguish levels;
- when debugging and wanting only errors, one could only use `2>/dev/null` or guess formats with `grep`.

So the rule is fixed: **stdout is results, stderr is diagnostics**. Results (tables, JSON, manifests, verdicts) continue to use `println!`; diagnostics (errors, warnings, progress, adapters, resume, skip) go through `trit_log`. Default level is `info`; diagnostics printed before migration are still printed by default after migration.

## 2. Interface

```rust
trit_log::init();                    // 可选：进程里调一次；不调也会在第一条日志时懒初始化
trit_log::info!("加载模型 {}", path);
trit_log::debug!("逐帧 mid 转储 {}", n);
trit_log::warn!("跳过 {}: {}", name, why);
trit_log::error!("读取失败: {e}");
```

Macros use `module_path!()` as target, and the filter table matches by target prefix. Manual calls also work: `trit_log::log(Level::Info, "trit_parts::train", format_args!("..."))`.

| Environment variable | Values | Description |
| --- | --- | --- |
| `TRIT_LOG` | `error/warn/info/debug/trace/off`, or a comma list of `target=level` | Longest prefix wins; `-` normalizes to `_` |
| `TRIT_LOG_FILE` | Path | Append mode; stderr if unset |
| `TRIT_LOG_FORMAT` | `text` (default) / `jsonl` | JSONL puts one object per line: `ts/level/target/msg` |

Examples:

```bash
TRIT_LOG=warn cargo run -p trit-parts --bin parts-train -- ...
TRIT_LOG=trit_parts=debug,trit_parts::train=trace TRIT_LOG_FILE=train.log \
  cargo run -p trit-parts --bin parts-train -- ...
TRIT_LOG_FORMAT=jsonl TRIT_LOG_FILE=train.jsonl ...   # 给下游 jq / pandas
```

Text line format: `2026-11-24T06:12:03.456Z INFO  trit_parts::train - 续跑自 ...`; UTC, milliseconds. JSONL escapes quotes/backslashes/newlines/control characters, ensuring one entry per line and direct use with `jq`.

## 3. Choosing Levels

| Level | Use | Examples |
| --- | --- | --- |
| `error` | This operation failed, results are untrustworthy, exit required | cannot read weights, manifest mismatch, audit-chain verification failure |
| `warn` | Can continue but environment is wrong, feature skipped | no GPU adapter, feature not enabled, optional file missing |
| `info` | Progress and key state of long tasks | resume from step N, step/loss, ckpt, saved |
| `debug` | Process details needed only for debugging | holdout manifest under `DEPTH_DEBUG`, mid dump |
| `trace` | Per-record data flow | currently no call sites; reserved for later |

The default `info` avoids losing output; to quiet long tasks use `TRIT_LOG=warn`. `off` turns everything off.

## 4. Migration Rules and Current State

- **Migrated**: 192 `eprintln!` diagnostics in `crates/*/src` → `error!/warn!` (classified semantically); 41 progress statements in `trit-parts` training/depth/texture long tasks → `info!/debug!`.
- **Kept**: 48 `eprintln!` calls — 41 are usage/help text (including 14 multi-line `用法:\n...` blocks), plus 7 failure lines starting with `FAIL `. The latter are a stderr contract (`trit-wspace` and other CLI tests assert `stderr` starts with `FAIL `); adding timestamp/level prefixes breaks the contract, so they stay in place.
- **Kept**: result output in `println!` (headers, per-line readings, JSON, manifest paths, verdicts, usage text). They are external output contracts; turning them into logs would break scripts and tests together.
- **Tests**: `eprintln!` in tests remains; test output is not runtime logging.
- The rule is one sentence: **is this line showing status to a human, or serving as a result for a program/human?** The former is logging, the latter is stdout.

Honest boundaries:

- The logger writes serially under one lock; under high concurrency correctness comes first, throughput is not promised.
- File-write failures do not panic or fall back to stderr (a caller passing a bad path owns that mistake); `set_file` returns the error.
- No rotation, no cap, no compression; `TRIT_LOG_FILE` writes wherever it points.
- No trace/span correlation IDs and no metrics; those are out of this crate's scope.
- Timestamps are UTC, not local time; compare logs in UTC.

## 5. Verification

```bash
cargo test -p trit-log --offline
cargo clippy -p trit-log --offline --all-targets -- -D warnings
TRIT_LOG=debug cargo run -p trit-parts --bin parts-train -- --help   # 级别过滤手验
```

`cargo test -p trit-log` covers: level and alias parsing, `TRIT_LOG` bare-level and `target=level` filtering (longest prefix wins), text line format and UTC conversion (including leap day), JSONL escaping, and `off` disabling everything.