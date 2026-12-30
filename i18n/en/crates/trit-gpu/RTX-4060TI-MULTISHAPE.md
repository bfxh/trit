# RTX 4060 Ti multi-shape re-check: 8×4 and split-K

This note answers two questions:

1. Does `main_reuse_r8c4` (8×4 direct micro-block)'s advantage over `main_stripe_solo` hold only on the fixed `512×4096×512` used by `confirm-duel`?
2. Fixing 8×4, can splitting the K dimension into 2/4 slices (split-K=2/4) extend it to more shapes?

Baseline branch `feat/mask2-reuse-r8c4-rtx`, starting HEAD `54f7c2ae`. All entry points are opt-in experimental entry points; the default kernel order of `matmul::run` is unchanged, and old profile output is unchanged.

## Conclusions

**8×4 holds only for some shapes and should be used as a per-shape whitelist, not set as a global default.**

| Shape (M×K×N) | wins/20 | paired median change | verdict |
|---|---:|---:|---|
| 512×4096×512 | 20 | **−11.58%** | pass |
| 512×2048×512 | 17 | **−6.93%** | pass |
| 1024×1024×1024 | 20 | **−25.81%** | pass |
| 256×4096×256 | 2 | **+7.48%** | fail (negative result) |

So the shapes whitelisted for 8×4 are `512×4096×512`, `512×2048×512`, `1024×1024×1024`; `256×4096×256` is explicitly excluded. This is a "passes per shape" conclusion, not "8×4 is generally better than Solo".

**split-K only pays off on shapes with clearly too few CTAs, and is only compared against the 8×4 base, so it cannot be generalized.**

- `main_reuse_r8c4_s2`: `512×4096×512` 16/20, −3.47% pass; `256×4096×256` 19/20, −20.41% pass; `512×2048×512` 3/20, +8.37% fail; `1024×1024×1024` 1/20, +23.79% fail.
- `main_reuse_r8c4_s4`: only `256×4096×256` 19/20, −27.20% pass; the other three shapes all fail, `1024×1024×1024` is 0/20, +67.05%.

So split-K can also only be an opt-in per-shape whitelist: `_s2` may be used for `512×4096×512`, `256×4096×256`; `_s4` may only be used for `256×4096×256`. No global split, and do not set `_s4` as the default for any shape.

`main_reuse_r4c8` got a second independent process: 16/20, −3.45%. Both independent processes (16/20, −4.26%; 16/20, −3.45%) clear the default-shape threshold of 15 wins / ≤−2%, so it is not eliminated; but it is weaker than 8×4 and has no multi-shape evidence, so it is only a backup.

## Measurement conventions

- Device: `NVIDIA GeForce RTX 4060 Ti 8 GB`, Vulkan, driver `616.92`, DiscreteGpu. The adapter/backend/driver/type fields in the first line of all 49 raw JSONL files are identical.
- `confirm-duel` keeps its original behavior: default `512×4096×512`, four blocks `AB/BA/BA/AB`, 5 rounds per block, 20 pairs total; `duel_complete` still outputs only the old fields. The new `--shape MxKxN` only changes the shape, not the scheduling.
- `confirm-sweep BASE NEW --shape MxKxN --order ab|ba`: a single process runs one block (5 rounds × 2 positions × 20 submits per sample), outputting 10 samples, 5 pairs.
- `confirm-sweep-all BASE NEW --out DIR`: uses `std::env::current_exe()` to sequentially start 4 shapes × 4 truly independent child processes, in fixed order `AB/BA/BA/AB`, each child writes a `<shape>-<order>-<seq>.jsonl`.
- Every process has 20 warmups, 5 rounds, 20 submits per sample; the `protocol` line in the JSONL explicitly records `warmups:20, rounds:5, submits_per_sample:20`, `series_start`/`protocol` record M/K/N, `process`/`duel_complete` record shape and order.
- Pairing: within the same process, pair candidate and baseline by `block+round`, compute `100*(cand/base-1)`; take the median of the 20 paired differences. For absolute values take `ns_per_mac*1000` from each process's `median` line, then take the median of the four process values.

**Absolute ps/MAC is only compared between candidate and baseline within the same row; never compare across shapes.** Different shapes have different MAC counts, CTA counts and cache behavior; absolute values in the table are not a cross-shape performance ranking.

## 8×4 vs Solo: four shapes, four independent processes

| Shape | process | wins/20 | paired median | 8×4 ps/MAC | Solo ps/MAC | verdict |
|---|---:|---:|---:|---:|---:|---|
| 512×4096×512 | 4 | 20 | −11.58% | 0.0992 | 0.1114 | pass |
| 512×2048×512 | 4 | 17 | −6.93% | 0.1297 | 0.1383 | pass |
| 1024×1024×1024 | 4 | 20 | −25.81% | 0.0910 | 0.1214 | pass |
| 256×4096×256 | 4 | 2 | +7.48% | 0.2838 | 0.2659 | fail |

Per-process results (format `wins / 配对中位`; file name sequence number is the independent process number):

| Shape | ab-1 | ba-2 | ba-3 | ab-4 |
|---|---|---|---|---|
| 512×4096×512 | 5 / −10.47% | 5 / −13.10% | 5 / −10.65% | 5 / −11.90% |
| 512×2048×512 | 4 / −5.19% | 4 / −5.63% | 5 / −8.23% | 4 / −8.34% |
| 1024×1024×1024 | 5 / −26.49% | 5 / −25.67% | 5 / −25.19% | 5 / −25.95% |
| 256×4096×256 | 0 / +8.84% | 1 / +3.08% | 0 / +9.17% | 1 / +7.92% |

All four processes for `256×4096×256` are negative: 0/5, 1/5, 1/5, 0/5. The combined 2/20 is not sampling noise, nor is it "some process being accidentally slow", so it is recorded as a negative result without cherry-picking favorable samples.

## Fixed 8×4: split-K=2/4

split-K=1 is `main_reuse_r8c4` itself; no extra `_s1` alias was created, avoiding two names for the same kernel. `_s2`/`_s4` are compared against the 8×4 base, not against Solo.

| Shape | candidate | wins/20 | paired median | candidate ps/MAC | 8×4 ps/MAC | verdict |
|---|---|---|---:|---:|---:|---:|
| 512×4096×512 | `_s2` | 16 | −3.47% | 0.0985 | 0.1024 | pass |
| 512×4096×512 | `_s4` | 9 | +0.13% | 0.0995 | 0.0990 | fail |
| 512×2048×512 | `_s2` | 3 | +8.37% | 0.1351 | 0.1232 | fail |
| 512×2048×512 | `_s4` | 4 | +15.41% | 0.1641 | 0.1492 | fail |
| 1024×1024×1024 | `_s2` | 1 | +23.79% | 0.1139 | 0.0913 | fail |
| 1024×1024×1024 | `_s4` | 0 | +67.05% | 0.1646 | 0.0929 | fail |
| 256×4096×256 | `_s2` | 19 | −20.41% | 0.2511 | 0.2930 | pass |
| 256×4096×256 | `_s4` | 19 | −27.20% | 0.2092 | 0.2866 | pass |

Observed phenomena:

- On `1024×1024×1024` and `512×2048×512`, split is clearly slower; `_s4` on 1024³ is 0/20, +67.05%.
- On `256×4096×256`, both `_s2`/`_s4` are much faster than 8×4; `_s4`'s −27.20% is the largest split gain among the four shapes.
- On `512×4096×512`, `_s2` passes slightly (−3.47%), `_s4` is basically a tie (+0.13%, 9/20).

**No causal claim about split-K can be made from this.** There is no register usage, occupancy, or hardware counter data; it can only be said as a phenomenon that "split gains more on shapes with fewer CTAs", the cause cannot be attributed to occupancy or atomic reduction. In particular, do not infer from `_s4` being −27.20% vs 8×4 that it beats Solo: this run did not pair `_s4` against `main_stripe_solo` in the same process, and 8×4 on `256×4096×256` itself is 2/20, +7.48% vs Solo. Absolute values from different experiments cannot replace same-process pairing.

## 4×8 second independent process

| Run | Shape | process | wins/20 | paired median | 4×8 ps/MAC | Solo ps/MAC |
|---|---|---:|---:|---:|---:|---:|
| first (historical) | 512×4096×512 | 1 | 16 | −4.26% | not recorded | not recorded |
| second (this run) | 512×4096×512 | 1 | 16 | −3.45% | 0.1084 | 0.1114 |

Both clear the threshold "default shape 15/20, ≤−2%", so 4×8 is not eliminated. But both are weaker than 8×4's historical and current results (−9.80%, −11.07%, −11.58%), and 4×8 has no multi-shape data, so it can only be a backup, not a main candidate for the shape policy.

## Old 8×8 conclusion (phenomenon, not cause)

The two independent processes recorded in `RTX-4060TI.md`: `main_reuse_r8c8` vs Solo is 3/20, 4/20, paired median +7.07%, +8.41%. This run adds no new 8×8 multi-shape data. Since register/occupancy/counter data is still absent, this is only written as the phenomenon "8×8 is slower than Solo on 4060 Ti", without claiming the cause is register pressure or occupancy.

## Implementation and compatibility

- `main_reuse_r8c4_s2` / `main_reuse_r8c4_s4` are non-default members of `Micro`; `Micro::ALL` is still the original `R4C4/R8C4/R4C8/R8C8`, the `Kernel` enum is unchanged, and the default order of `matmul::run` is unchanged.
- split only changes the K loop into the contiguous range `begin..end`, and writes back via `atomicAdd` at the end; the dot-product main generation code is unchanged. `grid.z` is set to 2/4, reusing the existing `clear_buffer` zeroing path for `grid.z>1`.
- `confirm-duel`'s old parsing, old scheduling, and old `duel_complete` fields are kept; `--shape` is a new optional parameter. Old text entry points such as `reuse-wgsl`/`reuse-ir` were compared before and after the change with `Get-FileHash`, output byte-for-byte identical.
- `verify-reuse --rtx`: **784 full-matrix checks, 0 mismatch** (rerun after the change).
- `verify-reuse-split --rtx`: **378 full-matrix checks, 0 mismatch** (27 shapes × 7 input distributions × 2 split entry points).

Reproduction commands (from repo root, `CARGO_TARGET_DIR` set per machine):

```powershell
cargo build --locked --release -p trit-gpu --features gpu --example mask2_lab
$bin = "$env:CARGO_TARGET_DIR\release\examples\mask2_lab.exe"
& $bin verify-reuse --rtx
& $bin verify-reuse-split --rtx
& $bin confirm-duel main_stripe_solo main_reuse_r4c8 --rtx
& $bin confirm-sweep-all main_stripe_solo main_reuse_r8c4 --rtx --out crates\trit-gpu\measurements\reuse-multishape\r8c4-vs-solo
& $bin confirm-sweep-all main_reuse_r8c4 main_reuse_r8c4_s2 --rtx --out crates\trit-gpu\measurements\reuse-multishape\r8c4-s2-vs-r8c4
& $bin confirm-sweep-all main_reuse_r8c4 main_reuse_r8c4_s4 --rtx --out crates\trit-gpu\measurements\reuse-multishape\r8c4-s4-vs-r8c4
```

## Gates

The following results were all rerun on the final code of this change (local Windows, `CARGO_TARGET_DIR` pointing to drive F:; drive E: was full, affecting only build artifact location, not repo configuration):

- `verify-reuse --rtx`: **784 exact checks, 0 mismatch**.
- `verify-reuse-split --rtx`: **378 exact checks, 0 mismatch**.
- `cargo test --locked -p trit-gpu --features gpu --lib`: 18 passed, 0 failed, 1 ignored. The ignored test is the `k16` test that explicitly requires Vulkan; "not run" is not written as pass.
- `cargo test --locked -p trit-gpu --features gpu --example mask2_lab`: 14 passed, 0 failed, 3 ignored. The ignored ones are three explicit-adapter tests; the newly added `shape_parser`, `sweep_covers_four_shapes` and other tests actually ran.
- `cargo test --locked -p trit-policy --test god_object_surface`: 4 passed, 0 failed, 1 ignored. `Micro`'s responsibility surface stays at 4 (the new `_s2/_s4` add no pub methods); the new `Split` impl=3, `Split` type=0, `Opts` type=0 are registered, and existing limits were not raised.
- `cargo clippy --locked -p trit-gpu --features gpu --all-targets -- -D warnings`: green.
- `cargo clippy --locked --workspace --all-targets -- -D warnings`: green.
- `python scripts/module_budget.py`: 1997 `.rs` files, single-file limit 800, capped 1997, debt 0; `reuse.rs` dropped from 92 to 58 lines, `mask2_lab.rs` from 314 to 247.
- `python scripts/test_surface.py`: 162 units / 4202 tests / 0 blocked / 40 existing "assertion-free test" warnings; `crate/trit-gpu` ledger 56→58 (two new `render.rs` unit tests).
- `python scripts/docs_hygiene.py`: OK.
- Old text entry points compared byte-for-byte with the old binary at HEAD `54f7c2ae`: all four `reuse-wgsl` outputs for `main_reuse_r4c4/r8c4/r4c8/r8c8` and `reuse-ir.jsonl` are identical (compared after rebuilding the old binary in a temporary detached worktree).

**Two exceptions caused by the local environment, not disguised as all-green:**

1. `cargo fmt --all --check` cannot complete on this Windows machine: cargo concatenates the workspace's 577 files into one rustfmt invocation, exceeding the CreateProcess command line limit and reporting `os error 206` ("filename or extension too long"); the same error reproduces with a short-path junction. The equivalent `cargo fmt -p trit-gpu --check` is green, and running `cargo fmt -p <name> --check` for each of the 49 workspace packages listed by `cargo metadata` is all green. It is not written as "fmt all green".
2. `cargo test --locked --workspace` hangs on tests that need to create symlinks: `symlink_target_is_not_written` in `trit-learn --test json_write_symlink` and `symlinked_png_is_skipped` in `trit-texture --test pack_symlink` both return `Os { code: 1314, kind: Uncategorized, message: "客户端没有所需的特权。" }` at `symlink_file`. The current account has no symlink creation privilege (`whoami /priv` has no `SeCreateSymbolicLinkPrivilege`), this is an environment limitation, not a failure of this code. The `trit-gpu`-related `--lib`, `--example mask2_lab`, and the `trit-policy` responsibility-surface tests are all green; skipped tests are not counted as passed.

## Raw data

Raw JSONL is in the following directories, 49 files total:

- `crates/trit-gpu/measurements/reuse-multishape/r8c4-vs-solo/`: 16 (4 shapes × 4 processes).
- `crates/trit-gpu/measurements/reuse-multishape/r8c4-s2-vs-r8c4/`: 16.
- `crates/trit-gpu/measurements/reuse-multishape/r8c4-s4-vs-r8c4/`: 16.
- `crates/trit-gpu/measurements/reuse-multishape/r4c8-second/512x4096x512-abba.jsonl`: 1 (`confirm-duel`, 20 pairs).

The `ab-1/ba-2/ba-3/ab-4` in file names correspond to the order of the four independent processes; `r4c8-second` is the single independent process of `confirm-duel`.

## Boundaries

- The conclusions apply only to `NVIDIA GeForce RTX 4060 Ti 8 GB / Vulkan / 616.92`. Changing adapter, driver, or backend requires re-measurement; the paired medians here cannot be applied directly to other devices.
- All pairing requires the same adapter, same process, same shape; this record contains no cross-shape absolute ranking, nor any "estimated win rate" stitched across experiments.
- Mechanistic explanation of split requires register/occupancy/counter data; currently there is only phenomenon and correctness.
- Default `matmul::run`, old profile output, and default states of experimental entry points are unchanged.
