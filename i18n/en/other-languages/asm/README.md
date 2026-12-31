# Ternary assembly verification: K3, 5 trits/byte, GF(3), Belnap 4

Status: experiment record, not a default build, not in the Cargo workspace.
Goal: verify whether "assembly/low-bit-width instructions for ternary/multi-valued" is worth it, and the gap vs Rust intrinsics and scalar LUT.

## Scope

- **K3 bit-slicing**: `AND` / `OR` / `NOT`, dual rails `(ones, unknowns)`.
- **5 trits/byte**: `pack` / `unpack`, trit uses `i8` `-1/0/+1`, low bit first within a byte, tail padded with trit 0.
- **GF(3)**: `add` / `mul`, input/output bytes `0/1/2`, index `a*3+b`.
- **Belnap 4**: `truth/falsity` two bit planes, `N=(0,0)`, `T=(1,0)`, `F=(0,1)`, `B=(1,1)`; `AND`/`OR`/`NOT`.
- Implementations:
  - `scalar`: K3/Belnap u64 word by word; pack5/GF(3) arithmetic and lookup tables.
  - `intrinsics`: Rust `core::arch::x86_64` AVX2 / BMI2.
  - `asm`: hand-written assembly (Windows x64; other platforms fall back to intrinsics or scalar).
- Also:
  - **ARM64 NEON**: separate `asm-arm64/` crate; local x86-64 does cross-compile check, GitHub `ubuntu-24.04-arm` CI actually runs it.
  - **AVX-512 VBMI**: `src/avx512.rs` GF(3) path; local machine has no AVX-512, GitHub `ubuntu-latest` CI does, already actually run.
- Local machine: Intel Core Ultra 7 270K Plus, Windows x64; `avx2=true`, `bmi2=true`, `avx512f=false`.
- Assembly is a **Class B simulation** on a binary ISA, not native ternary hardware; Class D algorithmic bottlenecks like SAT/BDD/ATPG are outside this slice.

## Correctness

- **K3**: 9 trit combinations × 3 operations truth tables; 23 lengths of random dual-rail input; scalar / AVX2 intrinsics / assembly bit-identical. Tail handled by scalar, covering cross-word boundaries.
- **pack5**: all 243 5-trit combinations; 25 lengths of random input (including tail); pack's scalar arithmetic / LUT / BMI2 intrinsic / assembly four-way identical; unpack's arithmetic / LUT / assembly three-way identical; round-trip restores original trit sequence; illegal byte 243 rejected by scalar path.
- **GF(3)**: 23 lengths of random input; 9 `(a,b)` truth pairs; scalar arithmetic / LUT / AVX2 intrinsics / assembly four-way identical.
- **Belnap 4**: 4×4 = 16 value pairs; 23 lengths of random dual-plane input; scalar / AVX2 intrinsics / assembly three-way identical.
- Fast paths assume valid input: pack5 unpack fast path requires byte `0..=242`; GF(3) requires `0..=2`. Scalar path does bounds checking; safe API should validate at entry.
- **ARM64 NEON**: `cargo check --target aarch64-unknown-linux-gnu` passes; **not run**, no ARM64 execution evidence.
- **AVX-512**: code compiles; runtime checks `avx512f/bw/vbmi`, local machine does not satisfy, so **not executed**.

## Benchmark method

- Bind CPU 0 (Windows `SetThreadAffinityMask`, best effort).
- scalar / intrinsics / asm kernels **interleaved sampling**, avoiding frequency drift making one kernel "measure fast".
- Each group takes median of 100 / 50 samples; `cyc` is TSC reference cycles.
- K3/Belnap 4: 16,384 words (128 KiB/plane, cache/compute dominated) and 1,048,576 words (8 MiB/plane, memory dominated).
- pack5/GF(3): 65,536 and 1,048,576 trit/byte; pack bytes count input+output, GF(3) counts 2 inputs+1 output.
- No P/E core topology level pinning, no fixed multiplier; readings are a single local experiment, not a cross-machine promise.

## K3 readings (earlier round, 2026-11-08)

### 16,384 words (128 KiB/plane)

| kernel | cyc/word | vs scalar |
|---|---:|---:|
| scalar_and | 2.589 | 1.00x |
| avx2_int_and | 2.091 | **1.24x** |
| asm_and | 2.414 | 1.07x |
| scalar_or | 2.478 | 1.00x |
| avx2_int_or | 2.181 | **1.14x** |
| asm_or | 2.369 | 1.05x |
| scalar_not | 2.047 | 1.00x |
| avx2_int_not | 1.811 | 1.13x |
| asm_not | 1.794 | 1.14x |

### 1,048,576 words (8 MiB/plane)

| kernel | cyc/word | vs scalar |
|---|---:|---:|
| scalar_and | 8.120 | 1.00x |
| avx2_int_and | 7.803 | 1.04x |
| asm_and | 7.840 | 1.04x |
| scalar_or | 7.552 | 1.00x |
| avx2_int_or | 6.975 | 1.08x |
| asm_or | 7.866 | 0.96x |
| scalar_not | 4.181 | 1.00x |
| avx2_int_not | 4.376 | 0.96x |
| asm_not | 4.097 | 1.02x |

> The K3/Belnap tables and pack5/GF(3) tables come from different rounds; do not compare absolute numbers across rounds; only relative comparison within a round is valid. Assembly readings for `NOT` fluctuate noticeably; do not treat a single round's number as a stable conclusion.

## 5 trits/byte readings (2026-11-08)

### 65,536 trits

| Direction | kernel | cyc/trit | vs scalar LUT |
|---|---|---:|---:|
| pack | scalar_lut | 0.728 | 1.00x |
| pack | pext_int | 0.182 | **4.01x** |
| pack | asm_pext | 0.180 | **4.05x** |
| unpack | scalar_lut | 0.239 | 1.00x |
| unpack | asm_lut | 0.158 | **1.51x** |

### 1,048,576 trits

| Direction | kernel | cyc/trit | vs scalar LUT |
|---|---|---:|---:|
| pack | scalar_lut | 0.741 | 1.00x |
| pack | pext_int | 0.185 | **4.01x** |
| pack | asm_pext | 0.182 | **4.08x** |
| unpack | scalar_lut | 0.212 | 1.00x |
| unpack | asm_lut | 0.165 | **1.29x** |

**Reading**: pack's 4× comes from **BMI2 `pext` + 1024-entry LUT**, not "hand-written assembly" itself; hand-written asm and Rust `_pext_u64` intrinsic are basically on par (0.180–0.185 cyc/trit). unpack's 1.3–1.5× comes from LUT bulk copying; asm and compiler-generated copying are on the same order.

## GF(3) readings (2026-11-08)

### 65,536 bytes

| Operation | kernel | cyc/byte | vs scalar LUT |
|---|---|---:|---:|
| add | scalar_lut | 1.214 | 1.00x |
| add | avx2_int | 0.065 | **18.64x** |
| add | asm_vpshufb | 0.083 | **14.54x** |
| mul | scalar_lut | 1.215 | 1.00x |
| mul | avx2_int | 0.068 | **17.95x** |
| mul | asm_vpshufb | 0.087 | **14.02x** |

### 1,048,576 bytes

| Operation | kernel | cyc/byte | vs scalar LUT |
|---|---|---:|---:|
| add | scalar_lut | 1.265 | 1.00x |
| add | avx2_int | 0.107 | **11.86x** |
| add | asm_vpshufb | 0.107 | **11.86x** |
| mul | scalar_lut | 1.274 | 1.00x |
| mul | avx2_int | 0.108 | **11.74x** |
| mul | asm_vpshufb | 0.108 | **11.75x** |

**Reading**: 12–19× comes from **AVX2 `vpshufb` 16-entry lookup**: `add` uses `idx=a+b`, `mul` uses `idx=3a+b`. On large arrays asm and intrinsics tie exactly; on small arrays asm is slightly slower. No stable advantage of "hand-written assembly beating intrinsics" observed.

## Belnap 4 readings (2026-11-08)

### 16,384 words (128 KiB/plane)

| kernel | cyc/word | vs scalar |
|---|---:|---:|
| scalar_and | 2.406 | 1.00x |
| avx2_int_and | 2.177 | 1.11x |
| asm_and | 2.178 | 1.10x |
| scalar_or | 2.486 | 1.00x |
| avx2_int_or | 2.412 | 1.03x |
| asm_or | 2.645 | 0.94x |
| scalar_not | 1.970 | 1.00x |
| avx2_int_not | 2.019 | 0.98x |
| asm_not | 2.154 | 0.91x |

### 1,048,576 words (8 MiB/plane)

| kernel | cyc/word | vs scalar |
|---|---:|---:|
| scalar_and | 8.818 | 1.00x |
| avx2_int_and | 8.342 | 1.06x |
| asm_and | 8.590 | 1.03x |
| scalar_or | 9.217 | 1.00x |
| avx2_int_or | 8.854 | 1.04x |
| asm_or | 8.858 | 1.04x |
| scalar_not | 5.904 | 1.00x |
| avx2_int_not | 5.566 | 1.06x |
| asm_not | 5.674 | 1.04x |

**Reading**: Belnap 4 is just `and/or` and swaps on two bit planes; compilers already do it very well; AVX2 is only 1.03–1.11×, assembly has no advantage. The value of multi-valued bit planes is in representation and truth tables, not hand-written instructions.

## ARM64 NEON / AVX-512 (2026-11-08 CI on real machines)

- **ARM64 NEON**: GitHub Actions `ubuntu-24.04-arm` (Linux aarch64) actually runs [`asm-arm64/`](../asm-arm64/):
  - Correctness: 20 lengths + 9 truth pairs all pass.
  - GF(3) add: scalar 1.075 ns/B, NEON 0.047 ns/B, **23.03×**.
  - GF(3) mul: scalar 1.073 ns/B, NEON 0.047 ns/B, **23.02×**.
  - Local x86-64 still only cross-compile check; CI provides ARM64 execution evidence. SVE still deferred.
- **AVX-512 VBMI**: GitHub Actions `ubuntu-latest` (x86-64, `avx512f/bw/vbmi` available) actually runs [`src/avx512.rs`](src/avx512.rs):
  - `AVX512_AVAILABLE=true`, `AVX512_EXECUTED=true`
  - GF(3) add: 0.067 cyc/B, 0.026 ns/B, 109.11 GiB/s, **19.31×** vs scalar LUT
  - GF(3) mul: 0.066 cyc/B, 0.025 ns/B, 110.06 GiB/s, **19.39×** vs scalar LUT
  - runner model/frequency not recorded; this is CI real-machine reading, not a cross-machine promise.
- **SVE**: stable Rust 1.99's SVE intrinsics are still unstable feature `stdarch_aarch64_sve` (rust-lang/rust#145052); deferred.

## Conclusions

1. **K3 bit operations are not assembly's winning zone**: AVX2 intrinsics give 1.13–1.24× on `AND/OR`; hand-written assembly only 1.03–1.07×, did not beat intrinsics.
2. **5 trits/byte is a real low-bit-width gain zone**: BMI2 `pext` + LUT gives about **4×** on pack, unpack LUT gives **1.3–1.5×**.
3. **GF(3) is a strong SIMD gain zone**: local AVX2 `vpshufb` gives **12–19×** on add/mul; CI AVX-512 `vpermb` is **19.3×**, ARM64 NEON is **23.0×**.
4. **Belnap 4 multi-valued bit planes are compiler-friendly**: AVX2 only 1.03–1.11×, assembly no advantage; the value of multi-valued is representation and truth tables.
5. **The big wins come from the instruction set, not assembly syntax**: pack's `pext`, GF(3)'s `vpshufb` can all be obtained directly via Rust intrinsics; hand-written asm and intrinsics basically tie. Assembly's value is cross-ISA / ABI / weak compiler codegen scenarios.
6. **ARM64/AVX-512 already have CI real-machine evidence**: ~23× NEON on `ubuntu-24.04-arm`, ~19.3× AVX-512 VBMI on `ubuntu-latest`; SVE still deferred. Numbers subject to CI logs, no cross-machine promise.
7. **Assembly is still Tier 0, but selected per kernel**: prioritize getting low-bit-width/SIMD kernels right (pack5, GF(3), multi-valued bit planes), use intrinsics by default; only when asm is stably faster than intrinsics by an agreed margin (e.g. ≥10%) and reproducible, let asm into the default path.

## Next steps (by priority)

- **ARM64/AVX-512 extended kernels**: run pack5/Belnap on ARM64 NEON / AVX-512 in CI too (currently only GF(3) ran).
- **AVX-512 `vpternlogd`**: three-input boolean functions for K3/Belnap; currently only GF(3) `vpermb` verified.
- **SVE**: wait for `stdarch_aarch64_sve` to stabilize + SVE hardware.
- **`pdep` / AVX-512 VBMI version of unpack**: current asm LUT is 1.3–1.5×, see whether smaller tables/wider lookup can win more.
- **Merge gate**: correctness all pass, same algorithm same data, at least a pre-agreed margin faster than intrinsics baseline (e.g. ≥10%), reproducible across sizes/machines; otherwise keep intrinsics.

## Reproduce

```bash
# x86-64：K3 / pack5 / GF(3) / Belnap4；AVX-512 路径自动跳过
cd other-languages/asm
cargo run --release

# AVX-512 GF(3) 路径：本机无 AVX-512 会打印 AVAILABLE=false；CI Ubuntu runner 实跑
cargo run --release -- --avx512

# 互操作 conformance：K3/Belnap4/pack5
# 699 条向量 + 2 条长序列自检 = 701 pass / 0 fail / 15 skipped
cargo run --release -- --conformance
# 15 条跳过均为 pack5 错误向量，逐条列在 port.json；asm 快路径假设合法输入

# ARM64：CI conformance workflow 的 `arm64-neon` job 在 ubuntu-24.04-arm 上跑 `cargo run --release`
# 本地 x86-64 只能做交叉编译检查
cd other-languages/asm-arm64
cargo check --target aarch64-unknown-linux-gnu
```

Files: `src/main.rs` (K3), `src/pack5.rs`, `src/gf3.rs`, `src/belnap4.rs`, `src/avx512.rs`, `asm-arm64/src/main.rs`. Both crates are independent workspaces, not entering the main Cargo workspace, and not part of default CI.