# GPU Test-Vector Gate

The n=12 exhaustive path of `crosscheck` has an optional exact GPU backend. It only takes over pure ternary, 10–12 variables, no constraints, no binary variables `count_exhaustive`; everything else falls back to CPU. The backend is not an approximation and does not change assertions: GPU results are compared against the 531,441 rows of `trit_eval::truth_table` case by case.

## Runner requirements

The workflow `.github/workflows/gpu.yml` needs a self-hosted runner registered with these labels:

- `self-hosted`
- `windows`
- `x64`
- `gpu` (a trust label added by maintainers, not a GitHub default label)

The runner must have an NVIDIA driver and `nvidia-smi`. The first workflow step is a hard check; without a physical GPU it fails directly instead of falling back to the WARP software backend to pretend it ran.

## Trigger rules

- `workflow_dispatch`: run manually.
- `push` to `main`, when changes hit `crates/trit-count/**`, `Cargo.toml`, `Cargo.lock`, or this workflow.
- `pull_request`: only run PRs with the `gpu` label. A self-hosted runner executes PR code, so unreviewed PRs do not run by default; the label is a maintainer trust signal.

## Gate commands

```text
cargo nextest run -p trit-count --features gpu --locked
cargo run -p trit-count --features gpu --example gpu_exhaustive --release --locked
cargo clippy -p trit-count --features gpu --all-targets --locked -- -D warnings
```

`nextest` also covers the complete per-case comparison in `tests/gpu_backend.rs` and the GPU path in `tests/crosscheck.rs::random_n_twelve_match_exhaustive`. `gpu_exhaustive` prints GPU/CPU readings and `value_mismatches` / `count_mismatches` for the fixed expression and 9 random expressions.

## Reference readings

RTX 4060 Ti 8188 MiB, driver 616.92:

- fixed all-operator expression, 531,441 cases × 3 algebras: GPU 1.68–2.06 ms; CPU `truth_table` 11.2–11.5 ms; CPU oracle across three targets 877.95–894.49 ms.
- `random_n_twelve` 9 groups: GPU 3.39–6.71 ms; CPU truth table 3.56–5.46 ms; CPU oracle 229.69–413.76 ms/target; 9 groups total 4,782,969 assignments with 0 per-case mismatches.
- `crosscheck` unit test: CPU 5.53 s → GPU feature 2.43 s; the whole test file CPU 4.73 s → GPU 1.08 s (affected by test-harness parallelism; order-of-magnitude reference only).

## Boundaries

- The default build does not compile `wgpu`; behavior is unchanged without `--features gpu`.
- GPU only replaces exhaustive counting in `crosscheck`; DPLL, BDD, CLI, and file/process tests are untouched.
- Only 10–12 pure ternary variables are supported; larger n, binary variables, and constraints go to CPU.
- GitHub-hosted windows-latest has no physical GPU, so this workflow is not triggered by default CI.