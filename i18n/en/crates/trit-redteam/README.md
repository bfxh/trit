# trit-redteam

A **red-team/hardening checker** for ternary artifacts (TRB2 blobs, dual-rail `design.v`).

Supports TRB2 **v2** (historical artifacts, 11-byte header) and **v3** (19-byte header + `names_hash` + variable-name section);
length/CRC/canonical-form checks use the same criteria for both versions, while v3 additionally verifies the name-section hash.

## Boundaries

- Only reads **this repo's own artifacts**: `trit-build`'s generated `truth.tritbin` and the `design.v` from `--emit-verilog`.
- Makes no network requests, does no target discovery, and does no evasion detection; there is no "attack some external system" entry point.
- The purpose is to turn "what exploitable properties does our format have" into **reproducible criteria** for hardening our own format and consumers.

## Three checks

| Subcommand | What it probes | Measured (real `a & b` artifact, 2026-10-25) |
|---|---|---|
| `encode <blob>` | Idle trit slots in the final byte of TRB2 ⇒ multiple byte strings for the same table, data can be smuggled | A 14-byte blob has **3 idle trits ⇒ 27 encodings**, steganographic capacity **4.75 bit**; **after hardening, the strict decoder accepts only 1** (`accepted_by_strict_decoder=1`), the other 26 are rejected |
| `crc --trits 9` | CRC-3 error-detection boundary (GF(3) linear code; all error patterns can be enumerated with an all-zero payload) | Weight 1/2 **100%** detected; **weight 3 has misses** (30 misses among 2184 patterns, e.g. positions `[0,1,5]` each +1); minimum undetectable weight **3** |
| `rail <design.v>` | Propagation of the dual-rail `(1,1)` illegal state: fail-open / sticky | 27 legal inputs → illegal outputs **0**; of 37 illegal inputs, **14 output as valid True** (a consumer looking only at `pos` reads True); all `(1,1)` input locks into the illegal state |
| `fuzz <blob>` | TRB2 **differential** fuzz: Rust parser vs C runtime (`trit-build/runtime/trit_runtime.c`) | 5 seeds × 5000 deterministic mutations = **25,000 cases, 0 divergences**. In the first round it caught that this tool's own parser was **more permissive than the production tool** (missing the `len == 3^nvars` check), which has been tightened to the contract |
| `chain <jobs.json>` | Static inventory of the execution surface of `--manifest` (`kind: binary` is executed directly, with no allowlist/sandbox) | Flags shell wrappers, network tools, absolute paths, and `cwd` escapes; a ternary-only manifest has no findings |
| `sidechannel <design.v>` | First-order static model of dual rails: `True/False` each pull up 1 wire, `Unknown` 0 wires | Real export with 27 legal inputs: `H(输出)=1.506 bit`, `H(输出｜重量)=0.531 bit` ⇒ **0.975 bit leaked**; the 11 rows of weight 0 are **all Unknown** (among the 16 rows of weight 1, true/false are 11/5, so weight can only tell "whether unknown", not the value) |
| `binary <file>` | PE/ELF hardening (ASLR/NX/executable stack/W+X/RELRO/BIND_NOW) + key shapes + build-path leaks | Our own `trit-build.exe` (PE64): ASLR ✓, NX ✓, no W+X, CFG ✗; **embeds `%USERPROFILE%\.rustup\...`** (std panic path); fix: `--remap-path-prefix` |

```bash
trit-build e.tri --out out --emit-verilog
trit-redteam encode out/truth.tritbin
trit-redteam crc --trits 9 --max-weight 4
trit-redteam rail out/design.v
trit-redteam fuzz out/truth.tritbin --iterations 5000 --seed 1
trit-redteam chain jobs.json
trit-redteam sidechannel out/design.v
trit-redteam binary target/release/trit-build.exe
# 每个子命令都支持 --strict：有发现就退出 1，可直接当 CI 门
```

## Attribution: is this our problem or the Rust toolchain's

Each finding carries `origin` (`project` / `rust-toolchain`), `area`, and `hint`; the top-level report gives counts.

| Criterion (evidence) | Attribution |
|---|---|
| Missing hardening bits: ASLR / NX / executable stack / W+X / RELRO / BIND_NOW | `project` — linker flags can change this |
| CFG missing on PE with the MinGW runtime (no `VCRUNTIME140`) | `rust-toolchain` — the binutils GNU ld does not support `/GUARD:CF` |
| CFG missing on PE with the MSVC runtime | `project` — adding `/GUARD:CF` is enough |
| Artifact contains `.rustup` / `/rustc/` / `library/core` paths | `rust-toolchain` — std panic paths, removable with `--remap-path-prefix` |
| Artifact contains build-tree / absolute paths (non-std) | `project` — artifact content |
| Key/token-shaped strings | `project` — artifact content |
| TRB2 malleability / CRC-3 detection boundary / dual-rail fail-open / side channel / manifest execution surface | `project` — format and tool design |
| Divergence in differential fuzz | `project` — at least one of the two implementations disagrees with the format contract |

Before the fix (`target/release/trit-build.exe`, PE64): `findings` had only 1 `rust-toolchain-path`
(`%USERPROFILE%\.rustup\...\library\core\...`), CFG missing is recorded in `warnings` as
`rust-toolchain` ⇒ **no hardening/leak findings belong to our code**.

**Fixed**: the Release workflow and local release builds both add `RUSTFLAGS=--remap-path-prefix=$HOME=~`
(`.github/workflows/release.yml` + README "Development"). After the fix, the same artifact:
`findings` is **empty**, leaving only `warnings: [cfg-missing(rust-toolchain), toolchain-path-only]`
— the path is downgraded to `~/.rustup/...`, no longer containing the username.

**Limitation**: attribution is heuristic (string evidence + header fields); it answers "where did these bytes come from", not "who owns the risk".

## Why these are "ternary-specific"

- **5 trits/byte** is not a power of two: every byte may leave 1–4 trit slots, and idle slots neither change semantics nor enter the CRC.
- **The third truth value** means `(pos, neg)` has two wires while only three combinations are legal; `(1,1)` is the fourth state;
  gate-level netlists propagate it, and a consumer that only looks at pos reads it as True (fail-open).
- The error-detection capability of **GF(3) CRC** is determined by minimum distance, differing from binary CRC intuition: with 3 redundant symbols,
  the Singleton bound is `d ≤ 4`, measured `d = 3`, so "an error in 3 trits" is not guaranteed to be detected.

## Not done

- Dual-rail analysis covers only the `~ ! & |` subset generated by `trit-build --emit-verilog`; `^` (strong addition) and implication
  currently do not appear in exports and are not analyzed.
- `fuzz` only does single-byte/short-structure mutations, with no coverage-guided feedback; the corpus is deterministic.
- `sidechannel` is a **static first-order model**: no noise, no dynamic power/timing, and cannot derive an "attack success rate".
- `binary` only looks at header fields and strings; no disassembly, no vulnerability search; ELF recognizes only little-endian 32/64, PE only 32/64.
- `chain` only does a static inventory, neither executes nor sandboxes; it answers "what will run", not "what happens when it runs".