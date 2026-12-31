# t3 — ternary-logic binary triage engine

A ternary (Kleene K3 / Belnap FOUR) triage toolchain for reverse engineering. Zero third-party dependencies, `t3-core` forbids `unsafe`, SIMD kernels come with scalar reference implementations.

**In one sentence**: treat "don't know" as a value that must be computed, propagated, and reported, rather than a branch that quietly degrades to `false`.

```bash
cargo build --release
./target/release/t3 selftest                                  # 运行时自检
./target/release/t3 scan   C:/Windows/System32 --quiet        # 批量分诊
./target/release/t3 explain C:/Windows/System32/notepad.exe   # 单文件证据与反事实
./target/release/t3 bench  --dir C:/Windows/System32          # 实测吞吐与阈值标定
```

The exit code itself encodes three values: `0` definitely clean · `1` suspicious · `2` definitely malicious · `3` undetermined · `4` evidence conflict · `10` usage/IO error.

---

## 1. Why three values instead of a score

Traditional triage weights and sums every feature, then compares against a magic threshold. This model has three fatal problems:

| Problem | Consequence |
|---|---|
| Mixing up "not measured" and "measured, clean" | truncated files, corrupted section tables, incompletely read import tables are all reported as clean |
| A point estimate hides measurement noise | entropy 7.19 and 7.21 fall on opposite sides of the threshold, flipping the verdict from "clean" to "packed" |
| Scores can be amplified by accumulation | triggering the same detector twice manufactures severity; there is no conservation of evidence |

`t3` addresses them with three mechanisms:

1. **Facts default to `Unknown`**. If a parser cannot read something it does not write `false`, `Unknown` propagates all the way to the verdict.
2. **Verdict bands instead of thresholds**. When a continuous measurement falls into the calibrated fuzzy interval, report `Unknown` together with the measured value.
3. **Severity merges by lattice join, not sum**. The maximum of `Clean < Suspicious < Malicious` is the **lattice join** — idempotent, commutative, associative, so duplicate evidence does not amplify severity (summing does).

---

## 2. Three verifiable design claims

### 2.1 The hypothesis algebra forbids negation, so interval semantics are exact

`Expr` has no `Not` constructor and can only be composed of `∧`, `∨` and positive fact references, so it is monotone in every fact. This yields a **provable** property:

```
lo = 把所有 Unknown 事实强制为 False 后求值
hi = 把所有 Unknown 事实强制为 True  后求值
```

For a monotone formula these two values are the **minimum and maximum** over all `2^k` "unknown completions", so `[lo, hi]` is a tight, sound enclosure. One traversal computes both ends, at the cost of a single ordinary evaluation.

> This one is not a claim, it is a test: `expr::tests::interval_equals_exhaustive_enumeration` exhaustively enumerates all completions for 4 formulas and compares interval endpoints one by one. `t3 selftest` verifies it again at runtime.

Negation is not eliminated, it is **pushed down to the leaves**: detectors directly determine `signed.present`, hypotheses only consume it positively. That is also why the rule language supports `forbid` (it is reduced to a single trit before the hypothesis layer).

### 2.2 Belnap FOUR is used for "conflict", but it is a bilattice, not a De Morgan lattice

A signed program is structurally like a packed one — this is not "true", "false", or "don't know", but **evidence on both sides**. `B4` is represented by two independent bits `(支持真, 支持假)`, merge is bitwise OR.

During development tests caught a mistake: I initially wrote the assertion assuming "distributive lattice + De Morgan", but `¬(T ∧ F) = N` does not equal `¬T ∨ ¬F = B`. After checking, FOUR is a **bilattice**: bitwise AND/OR are lattice operations on the **information order**, negation swaps the two rails, preserves the information order, and reverses the truth order. De Morgan does not hold on this lattice; neither code nor docs rely on it anymore.

What is actually needed is a weaker property that does hold: merge is commutative, associative, idempotent, and monotone growing — which is exactly why the verdict does not depend on detector order or thread scheduling.

### 2.3 Missing bytes must propagate as `Unknown`, not "no match"

Each position in the signature engine has four predicates: must equal, any, **must not equal**, belongs to a set. `Region` carries both `data` and `declared_len`, so a section that "declares 0x2000 bytes while the file has only 0x800" can be recognized.

So "exists some match" is evaluated as a Kleene disjunction:

- some complete window matches → `True`
- all measurable positions were measured and did not match → `False`
- no match, but some key position falls in bytes the file does not have → **`Unknown`**

A boolean matcher reports the third case as "no match", indistinguishable from a true negative — which is exactly why samples with truncated downloads or a section table with one section altered can get a "clean" verdict.

Also distinguish **applicability** from **decidability**: when a rule's scope is `.rsrc` and the file has no `.rsrc`, that is a decidable "not applicable" (the structure was successfully read and truthfully declared), not `Unknown`. Confusing the two would make every rule contribute uncertainty to every file, and the verdict would always be undetermined — theoretically exact, practically useless. `Hit` carries both `value` and `applicable`, so reports can state them separately.

---

## 3. Measured results

All measured on this machine (Windows 11, x86_64, 32 logical cores, AVX2), corpus is the full `C:\Windows\System32`.

### 3.1 False positives: 0 malicious verdicts on a clean corpus

```
扫描 25424 个文件 · 12.34 GiB · 6.76 s · 1.83 GiB/s · 3761 文件/s

确定干净 19481 (76.6%) · 可疑 1399 (5.5%) · 恶意 0 (0.00%)
未定  4213 (16.6%) · 冲突 7 · 跳过 342（权限拒绝）
```

On 25 424 known-clean system binaries, the number of `malicious` verdicts is **0**. This was not tuned out: four real sources of false positives were exposed and fixed along the way, each located from data rather than guesses.

### 3.2 Calibration: thresholds come from quantiles, not gut feeling

The verdict band for `section.high_entropy` is determined from the measured distribution of 6 503 executable sections:

```
p50 6.115 · p95 6.487 · p99 6.643 · p99.5 6.675 · p99.9 7.369 · max 7.930
```

`lo = p99.5`、`hi = p99.9`: 0.5% of clean files fall into the undetermined band, 0.1% are above it. These two numbers are the real cost of the rule, not a "high precision" claim.

### 3.3 Kernels

| Kernel | scalar baseline | optimized | speedup |
|---|---|---|---|
| byte search (128 MiB, full scan) | 1.87 GiB/s | **26.98 GiB/s** (AVX2) | 14.4× |
| byte count (32 MiB × 4 needles) | 0.71 GiB/s | **5.12 GiB/s** | 7.2× |
| entropy histogram (32 MiB, 75% zero bytes) | 1.0–1.3 GiB/s | **1.8–2.1 GiB/s** (4 interleaved tables) | 1.5–1.8× |
| entropy histogram (same, uniform random) | 1.7–2.0 GiB/s | 1.7–2.1 GiB/s | ≈1.0× |
| pure in-memory analysis (parse+features+signatures, single thread) | — | 0.50 GiB/s | — |

Three conclusions worth remembering:

- **Entropy speedup depends on data skew, not on tricks.** On uniform data a single table rarely stalls, interleaved tables earn only single-digit percent; real binaries (padding, alignment, repeated machine code) earn 1.5–1.8×.
- **Files that need entropy most benefit least.** Packed/encrypted sections are themselves uniform data. Any single "entropy is N× faster" number is half of a bimodal distribution.
- **8 tables and 4 tables are indistinguishable within noise**, so the default uses 4: half the L1 footprint, no measurable loss. The 8-table version stays in the tree so the comparison can be redone on other hardware, not for people to take on faith.

### 3.4 Two self-debunkings of benchmark code

- The first benchmark used `let _ = f()` to discard the return value; the optimizer eliminated the whole loop as dead code and reported **104 166 GiB/s** for byte counting. Adding `black_box` returned it to realistic magnitude.
- The second version's `black_box` moved a 1 KiB histogram return value, whose cost exceeded the difference being measured. Reducing to a checksum inside the closure made the noise acceptable.

Benchmark errors always skew "too fast", so this kind of mistake must be caught by oneself.

---

## 4. Structure

```
crates/
  t3-core/     决策层，无 I/O、无 unsafe
    tri.rs       K3 强 Kleene（∧=min，∨=max，U 是 ¬ 的不动点）
    b4.rs        Belnap FOUR，双比特，合并=逐位或；文档记录 De Morgan 不成立
    band.rs      判定带与分位数标定
    fact.rs      45 个固定事实槽，零分配的 [Cell; 45]
    expr.rs      单调假设代数，区间语义精确
    verdict.rs   等级格并、Belnap 冲突、反事实分析
    rules.rs     20 条内置假设
  t3-kernel/   热循环
    scan.rs      AVX2/SSE2 find/count/nonzero + 标量参考
    entropy.rs   4/8/1 交错直方图，全部带标量基线
  t3-format/   零拷贝、无 panic 的容器分诊
    reader.rs    全边界检查读取器（无 unsafe）
    pe.rs        PE32/PE32+：节区、叠加段、PDB、Rich、TLS
    pe/imports.rs  导入表解析与能力位分类
    elf.rs       ELF32/64、双字节序、动态符号、build-id、GNU_STACK
    detect.rs    解析结果 → 三值事实；标定带集中在此
    detect/elf_fill.rs  ELF 侧的事实填充
    region.rs    带截断标记的具名区域
  t3-sig/      三值签名
    pattern.rs   四态逐字节谓词 + 存在性位图预筛
    rule.rs      规则语言、 applicability、三值求值
    builtin.rs   12 条内置规则（纯文本，走同一套解析器）
  t3-cli/      scan / explain / sig / bench / selftest
```

t3 shares one set of gates with the main repo: `scripts/module_budget.py` scans `t3/crates` (800-line single-file limit),
`.github/workflows/t3.yml` runs fmt / clippy `-D warnings` / test.

**Tests**: 102 unit tests + 1 doc test, all passing. Includes lattice-law enumeration, interval-semantics enumeration, SIMD vs scalar equivalence at every alignment and length, truncated-region propagation, no panic on random buffers, rule parse error locations.

---

## 5. Four verdicts changed by data during development

These four were all written wrong first, then overturned by the real corpus. They are kept because they are the real source of value of this tool.

1. **`imports.absent` is true on 39% of clean files** (`KernelBase.dll` once reported the injection trio). The former is because `.mui` resource DLLs have no import table at all; the latter is because I counted generic memory APIs such as `NtAllocateVirtualMemory` in the "remote injection trio". The real three injection steps are MITRE T1055's `VirtualAllocEx` + `WriteProcessMemory` + remote thread primitive.
2. **`ntoskrnl.exe` was judged suspicious**, because `Pad2`/`Pad3` are linker-generated padding sections: virtual size, no raw data, executable — exactly the same shape as a packer's empty shell section.
3. **The timestamp "earlier than 1980" criterion was a total false positive**. Modern MSVC's `/Brepro` writes `TimeDateStamp` as a deterministic hash; system binaries are full of 1970 and future values. Only "equals 0" remains meaningful.
4. **All graphics drivers were judged packed**. The high entropy of `amdocl64.dll` is in `.data` (compiled GPU kernels), not in the code section. `section.high_entropy` was therefore split into "executable section high entropy" and "non-executable section high entropy".

Item 4 also led to a severity-model correction: **capability ≠ malicious**. Debuggers, browser sandbox agents, and Windows itself all link injection primitives; that is a design fact. So `Malicious` now requires "capability **and** structural stealth"; capability alone only reaches `Suspicious`.

---

## 6. Boundaries and known issues

- **No disassembly, no behavioral verdict.** Everything here is metadata: sections, import names, entropy, timestamps. So it can only speak of "attack surface" and "structural anomaly", not "what this code does".
- **No temporal logic, no SMT, no full hardware emulation.**
- **The signature engine is the single-threaded bottleneck** (0.50 GiB/s). It currently uses a single-byte presence bitmap for prefiltering, limited for large files; the next step should be a 16-bit anchor bitmap or a real multi-pattern automaton, expected 5–10×.
- **Overlay entropy threshold is uncalibrated**: only 4 files in the clean corpus have overlays, too few samples to set quantiles. This is the only threshold that is "a priori rather than measured", and is marked truthfully in code.
- **`file.high_entropy` does not participate in PE/ELF hypotheses**: section entropy strictly dominates it. It is only meaningful for unrecognized containers.
- **Authenticode only checks whether the directory exists, it does not verify the signature.** "Signed" here is an **interpretation** (only unexplainable packing is a conflict), not "trusted".
- Corpus bias: all calibration comes from Windows system binaries. Distributions of enterprise software, game packers, and malicious samples were not measured; migrating thresholds to those domains requires recalibration.

---

## 7. Relation to reference projects

While designing, I read [`bfxh/trit`](https://github.com/bfxh/trit) (cloned at `../ref/trit`, read only, not compiled). Its treatment of "unknown" as a first-class citizen is right, and `trit-re`'s `Judgment` (support/refute/undecided three columns) together with `benign` explanations producing four-valued conflict is worth borrowing.

Three deliberate differences:

1. **Its fact ids are `&'static str` + `BTreeMap`, allocating a `String` on every lookup**; here it is a stack array of 45 fixed slots, zero allocation per file.
2. **Its hypothesis expressions include `Not`/`Xor`/`Implies`/`Equiv`**, so reliable interval semantics are impossible and only point conclusions can be given; here negation is forbidden to obtain an **exact and exhaustively verifiable** enclosure.
3. **It has no ternary signature engine.** Here `required / forbidden / indifferent` three-state per byte + truncation propagation is the most distinctive part of the whole toolchain.

Its own `docs/positioning/TERNARY-BOUNDARIES.md` sets a hard rule: *any comparison must give a binary baseline; without a baseline it is not a conclusion*. All performance numbers in this project follow that rule.
