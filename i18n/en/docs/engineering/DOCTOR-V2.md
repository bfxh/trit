# DOCTOR-V2: Checkup Cost Governance, Multi-Valued Encoding Evaluation, and Orchestration To-Do

> Positioning: for people running `trit-doctor` (main entry) or `tools/doctor.py` (reference oracle) in this repository,
> or maintaining the guardrail toolchain. It answers three things: where doctor's time goes,
> how the cache is repaired (readings in §1), Rust implementation vs ternary / quaternary, and how orchestration proceeds next (Rust is measured, the rest only gives criteria).
> Boundaries: covers only doctor's gates / simchain faces and the journal L124 fix; does not cover cargo / test / CI wall clock;
> makes no cross-machine cache promises and no tamper-protection promises. `trit-doctor` is already the main entry (§5.6), `tools/doctor.py` is kept as the
> byte-for-byte reference oracle and the fallback without a Rust binary; multi-valued encoding lands only in the state layer (Belnap four-valued), without changing hashing or JSON encoding.

## 1. Readings: 1.26 s → 0.54 s (same machine, same command)

| Tier | Command | Runs | Median | Range |
|---|---|---|---|---|
| Gate re-verify | `python -I tools/doctor.py --refresh` | 3 | **1.257 s** | 1.230–1.257 (first cold-disk run 2.155) |
| Cache hit | `python -I tools/doctor.py` | 4 | **0.536 s** | 0.516–0.560 |

Ratio **2.3×** (1.257 / 0.536). Components (single run, same machine): `scripts/privacy_scan.py` 0.675 s,
`scripts/docs_hygiene.py` 0.068 s, interpreter startup `python -I -c pass` 0.024 s. The two gates total 0.743 s,
**59%** of forced re-verification. The first-round figures (privacy_scan 0.91 s / total 1.55 s) are readings from another day and another process load,
not mixed into this table — repository rule: numbers from different machines are listed separately (`docs/specs/DOCUMENTATION.md` §2 rule 10).

Re-measured 2026-11-22 (same machine, same command, after adding the simchain seventh face): forced re-verification median **1.312 s**
(n=3, 1.303–1.336), cache-hit median **0.538 s** (n=4, 0.533–0.553), ratio 2.4×.
The difference from the first measurement is within gate script load fluctuation; the two tiers are listed separately and not averaged. The simchain face only reads an
83.8 KB report, single-run median **0.34 ms** (n=7), not a cost source.

On a cache hit, the gates face detail carries `[cached fp=<前 8 位> --refresh to re-verify]`, readable directly via
`python -I tools/doctor.py --json`; the table view does not print OK-face detail, so looking only at the table misjudges it as "no hit".
The seconds in §1 are the pre-switch Python baseline, kept for regression comparison; readings for the current main entry `trit-doctor` are in §4.

## 2. Mechanism: stat fingerprint as a verifying trace

- Fingerprint (`tools/doctor.py:297`): for every file under `-Root` take `(相对路径, mtime_ns, size)`, sort then
  SHA-256, take the first 16 hex digits. The directory skip set follows `tools/journal.py`'s discipline (`.git`, `target`,
  `__pycache__` and other local artifacts are not gate inputs — otherwise the gate's own writes to `__pycache__` would invalidate its own cache).
- Cache (`tools/doctor.py:288`, `:346`): `.agent/doctor-cache.json` stores only the gates face's
  `{status, evidence, detail}` + fingerprint; reused only when the fingerprint matches, `--refresh` (`:453`) forces re-run and rewrite.
  Before writing to disk it passes `tools/doctor.py:337`'s `cache_allowed`: write only if the tree can ignore this file (`git check-ignore`);
  repositories without `.gitignore` do not write — a checkup tool must not dirty the object it checks.
- simchain face (`tools/doctor.py:390`): reads only `.agent/last-simchain.json`, `violations > 0` judges FAIL;
  missing file / bad JSON / self-contradictory (top-level counts disagree with `scenario_details` row count or violation counts) judges
  UNAVAILABLE and gives a rerun command. Does not judge report freshness, only puts `at` into evidence/detail — same discipline as the selftest face;
  doctor does not run the simulator (200 scenarios are minutes, not seconds).
- Semantics: **only the gates face is cached**. The other six faces (selftest / ledger / registry / backlog / git / simchain)
  are computed fresh each time, so a "cache hit" does not distort the freshness of the ledger, branches, self-test records, or simulation reports.
- This is the build-system literature's *verifying trace*: store hashes of dependencies rather than results, skip tasks that verify;
  dirty-bit schemes cannot do early cutoff, verifying traces can (Mokhov, Mitchell & Peyton Jones,
  *Build Systems à la Carte*, ICFP 2018, DOI `10.1145/3236774`).

## 3. Boundaries: it is a saving, not a security boundary

- `mtime_ns + size` can theoretically miss a rewrite with "same size, same timestamp" — Git's index also accepts the same trade-off
  and calls such entries racy (`git-scm.com/docs/racy-git`). The escape hatch is `--refresh`; for a stronger guarantee, re-verify every time.
- The cache file and the checked tree are in the same trust domain: whoever can write `.agent/` can also modify the gate scripts. It guards against **repeated cost**,
  not tampering.
- Cache is not shared across machines / worktrees; a `git checkout` that changes mtime triggers full re-verification (correctness first).
- The cache file is already in `.gitignore` (same discipline as `.agent/last-selftest.json` and `.agent/last-simchain.json`),
  so doctor does not leave its own artifacts dirty.

## 4. Rust / ternary / quaternary: do the accounting before talking replacement

**Rust**. The bulk of the remaining 0.538 s is not interpreter startup (startup is only 0.024 s) but collection itself:
single-run medians on the same machine: `git` face **252 ms** (n=5, git subprocess is the bulk), `selftest` face **0.16 ms** (n=5),
tree fingerprint **113 ms** (n=3), ledger face **104 ms** (n=7; of which `parse_ledger` is only 0.28 ms,
the cost is assertion-number scanning of 300.8 KB of selftest source), registry face **32 ms** (n=7),
simchain face **0.34 ms** (n=7). So the upper bound of Rust gains is at the "0.5 s level", not "startup cost". In Pereira et al.'s cross-language benchmark, Rust's
time/energy is about 1.04×/1.03× of C, Python 71.9×/75.9× (*Energy efficiency across programming
languages*, SLE 2017, DOI `10.1145/3136014.3136031`; 2021 re-check in *Science of Computer
Programming* 205:102609). That is the compute-intensive benchmark lens, not startup, not I/O — motivation only, not a promise.

**Implementation (landed 2026-11-22, now the main entry)**. `crates/trit-doctor` replicates the seven faces (selftest / ledger / registry /
backlog / git / gates / simchain), emitting the same `--json` schema as `tools/doctor.py`. The state layer does not keep using
a string enum, but uses this repository's `trit-belnap::B4` four-valued lattice: `OK=T`, `WARN=B` (both green/red evidence),
`FAIL=F`, `UNAVAILABLE=N` (evidence absent), with `B4::and` as the aggregation operator (the weakest evidence decides the whole, not an average).
This places "multi-valued" in the semantic layer without touching the SHA-256 fingerprint, filesystem stat, or JSON encoding — those three are, per §4's judgment,
**[D] radix-independent**; forcing ternary on them is only simulation tax.

Performance route: Rust implements tree fingerprinting, ledger scanning, and registry existence probing itself; the gates face reuses the Python-written
`.agent/doctor-cache.json` (the fingerprint algorithm matches byte for byte: sort `(相对路径, mtime_ns, size)` then SHA-256 first 16 digits);
the git face cold-runs a `git` subprocess, warm-runs cached by "tree fingerprint + HEAD + index + refs tree + packed-refs" into
`.agent/trit-doctor-git-cache.json` (already in `.gitignore`, does not dirty `git status`).

Same-machine A/B (Windows, this repository's worktree, git/cargo on PATH, `RUSTC_WRAPPER=''`):

| Tier | Command | Runs | Median | Range |
|---|---|---|---|---|
| Warm Python | `python -I tools/doctor.py --json` | 7 | **0.673 s** | 0.669–0.677 |
| Warm Rust | `trit-doctor --root . --json` | 7 | **0.110 s** | 0.109–0.114 |
| Cold Python | `python -I tools/doctor.py --json --refresh` | 3 | **1.393 s** | 1.388–1.396 |
| Cold Rust | `trit-doctor --root . --json --refresh` | 3 | **1.109 s** | 1.106–1.124 |

Ratios: warm **6.1×**, cold **1.26×**. Acceptance line "warm median < 0.15 s" **passes** (0.110 s). The cold bulk is still
the two gate scripts' own 0.74 s; Rust can only save collection and interpreter startup, not the gate scripts' execution time.
This round's Python warm 0.673 s and §1's 0.538 s are not from the same period/worktree (dirty files and branch counts have changed),
so the ratio is computed only within this table, not merged with §1. Another rerun on the same worktree (higher system load), n=7: Python 0.735 s /
Rust 0.125 s, acceptance still PASS; absolute seconds from different periods are not merged, only order of magnitude and within-round ratios are used.

After rebasing onto latest `main` (`6fc80401`, 2026-11-23) and re-measuring: warm n=7 Python **0.820 s** / Rust
**0.078 s** (**10.56×**), cold n=3 **1.720 s** / **1.251 s** (1.38×). This round deduplicated registry
command probes by token (`grep`/`cargo` previously rescanned PATH on every check), and switched tree fingerprinting to
`DirEntry::metadata()` for `(mtime_ns,size)`, avoiding a per-file path stat; warm still PASSes, JSON
still matches byte for byte except top-level `at`. The table above keeps the switch-day readings and is not merged with post-rebase absolute values.

Correctness: in the real repository under both warm/warm and cold/cold orders, apart from the top-level volatile `at`, JSON is **byte-for-byte identical** (single line 1432 bytes,
all seven faces field-for-field identical, including the gates `[cached fp=...]` suffix); the text table view is likewise identical; `--fingerprint` equals
Python `tree_fingerprint` at `aa2a0409faea0812`; `--help` / bad `--root` exit codes are 0 / 2 respectively, matching
Python. Additionally 11 fixtures were run (empty repo, ledger debt, bad selftest, self-contradictory simchain, registry bare array /
empty object / missing command, selftest boolean fields, simchain integer flags, `scenario_details: null`, missing one gate script,
legit violation simchain): 10 match field for field; the bad-JSON case differs only in the `JSONDecodeError` error message
(serde vs Python parser wording), status is still UNAVAILABLE.

`cargo test -p trit-doctor` **16/16**, `cargo clippy -p trit-doctor --all-targets -- -D warnings` clean;
release binary 4,598,936 bytes (4.4 MiB). No stable peak-memory reading; see §7.
`tools/doctor_ab.ps1` hardens the A/B above into a re-runnable command; it dispatches through pwsh functions and reads slightly higher than direct processes
(latest n=7: Python 0.696 s / Rust 0.129 s, 5.4×), still below 0.15 s.

- Wiring (switched 2026-11-22, option ②): `trit-doctor` is the main entry; `tools/doctor.py` is kept as the reference
  oracle, not turned into a forwarding shell — the two implementations stay independent so A/B continues as regression. Install once then run directly:
  `cargo install --path crates/trit-doctor --locked`, then `trit-doctor --json`. Environments without cargo or not installed
  fall back to `python -I tools/doctor.py --json`; `tools/selftest.ps1`'s AI group prefers the release
  binary, and when cargo is available but the build fails AI0 goes red (no silent pass); only machines without cargo fall back to the Python reference.
  After the switch the AI group is 39/39 (AI0 pins the Rust binary build, the other 38 assertions use the Rust binary; machines without cargo
  record AI0 as SKIP).

**Ternary**. Balanced ternary's digit-density advantage is information-theoretic: the same range needs only `log3 2 ≈ 63%` of the digits
(Knuth's conclusion; for the Setun practice see Brousentsov et al., *Development of ternary computers at Moscow
State University*). Applied to this tool: a 64-bit fingerprint = 41 trits; packing at 5 trits/byte (3⁵=243) is 9 bytes,
currently written as 16 hex chars. Saving 7 bytes per call is noise; and SHA-256 and filesystems are binary domains,
so conversion is a new cost. Classification follows `docs/positioning/TERNARY-BOUNDARIES.md`: hashing and I/O are **[D] radix-independent**,
forcing ternary is **[B] simulation tax**.

**Quaternary**. 2 bits/digit, naturally compatible with binary; the hardware dividend of multi-valued logic (wire count, area, power) appears at the
device layer (Chaudhuri, *Beyond Bits: A Quaternary FPGA Architecture Using Multi-Vt Multi-Vdd
FDSOI Devices*, ISMVL 2018, DOI `10.1109/ISMVL.2018.00015`; a nonvolatile MTJ + CNTFET version is in
*IEEE Access* 13:46810, 2025, DOI `10.1109/ACCESS.2025.3550778`); in x86 software "quaternary" is just 2-bit packing, equivalent to base4 text encoding, with no speedup for SHA-256. Classification **[C] ecosystem path dependency + [D]**.

**Conclusion**: the Rust-implementation candidate has landed, passed A/B, and become the main entry (§4); ternary / quaternary are **not adopted** for fingerprinting, I/O, or JSON
encoding (not "disproven" — no end-to-end experiment was done, see §7). Multi-valued remains only in the state layer: `OK/WARN/FAIL/UNAVAILABLE`
is isomorphic to the Belnap four values, aggregated with `B4::and`; this is a semantic choice and does not pretend to be numeric encoding speedup.

## 5. Orchestration to-do (1 wired, 5 unwired)

1. **doctor's simchain face is wired (2026-11-22)**. `.agent/last-simchain.json` is written by the simulation run of 50 seeds × 4 fault families;
   the `faces` list now has a seventh face, implemented as `face_simchain`
   (`tools/doctor.py:390`): `violations > 0` judges FAIL; missing file / bad JSON / self-contradictory judges
   UNAVAILABLE and gives a rerun command; `at` only goes into detail and does not judge freshness — same discipline as the selftest face.
   Six selftest AI30–AI35 pins (AI1b updated from six faces to seven in sync). Not done: report expiry criteria.
2. **Cache covers gates only: measured, decided not to expand**. The original hypothesis "parsing the 88 KB ledger is expensive" was falsified: `parse_ledger`
   is only **0.28 ms**; the real cost is face_ledger scanning 300.8 KB of selftest source assertion by assertion
   (**104 ms**), plus registry existence probing at **32 ms**, the two together 136 ms, which is 25% of the 0.538 s hit tier.
   But the registry face's semantics is "can the current machine run it" (is the command on PATH, does the scope file exist);
   caching would keep reporting stale WARN after a missing command is installed / a scope file is created — a cache that lies, so not wired.
   Caching the ledger face alone saves only ~104 ms (19%) but needs a new input fingerprint and invalidation surface; the gain does not cover the complexity.
   Conclusion: cache keeps covering gates only; if the ledger face becomes heavy in the future, re-measure first.
3. **journal's cross-platform path semantics are untested**. `safe_rel` (`tools/journal.py:107`) is pinned by G5/G8/AM25 on Windows;
   on POSIX backslash is a legal filename character, and the two semantics have no on-machine readings.
4. **ECC frames are still off on the orchestration default path**. `crates/trit-orch/src/trace_store/core.rs:59`'s `ecc: None`
   is the default construction; enabling requires explicitly using the opt-in constructor (same file `crates/trit-orch/src/trace_store/core.rs:87`).
   No decision record on whether to default it on, or its effect on existing ledger bytes.
5. **Running out of feed still needs a human**. `tools/resume.py` only handles suspending/resuming the ledger; picking work up across sessions
   still relies on a human reading the ledger; this is not a defect but protocol three's boundary, with no "auto-continue" promise.
6. **The Rust main entry is switched**. `crates/trit-doctor` passed §4's A/B, and `trit-doctor` is now the main entry;
   `tools/doctor.py` stays as the reference oracle (byte-for-byte comparison + no-binary fallback), not a forwarding shell.
   Fallback path: without cargo / not installed `trit-doctor`, use `python -I tools/doctor.py`; output schema is identical.
   `tools/selftest.ps1`'s AI group is already switched to the release binary; when cargo is available but the build fails AI0 goes red,
   only machines without cargo fall back to the Python reference.
   Still open is "binary delivery and checksum signing for machines without cargo" (§7), not the main entry itself.

## 6. Reproduction

```bash
# 主入口：安装一次，之后直接跑（暖态 0.110 s）
cargo install --path crates/trit-doctor --locked
trit-doctor --refresh
trit-doctor
trit-doctor --json        # gates.detail 看 [cached fp=...]，simchain 面看 violations

# 不安装的仓库内跑法
cargo run --release -p trit-doctor -- --root . --json

# reference oracle / 无 Rust 二进制回退（输出 schema 相同）
python -I tools/doctor.py --refresh
python -I tools/doctor.py
python -I tools/doctor.py --json

# 分量
python -I scripts/privacy_scan.py
python -I scripts/docs_hygiene.py

# Rust：测试、构建、同机 A/B（暖态中位 < 0.15 s + JSON 逐字节比对）
cargo test -p trit-doctor
cargo build --release -p trit-doctor
pwsh tools/doctor_ab.ps1 -Runs 7
# 直接跑（路径以 cargo metadata 的 target_directory 为准）
# <target>/release/trit-doctor --root . --json

# L124 的三条钉子（fixture 内自建，不碰真仓）
pwsh tools/selftest.ps1                 # AM25 / AM25b / AM26 + AI30–AI35
```

## 7. Unproven list

- Rust implementation: wall clock and binary size have readings (§4: warm 0.110 s, cold 1.109 s, 4,598,936 bytes); **peak memory has
  no stable reading** (cannot get `PeakWorkingSet64` after process exit). The bad-JSON error wording is not matched verbatim
  (serde vs Python `JSONDecodeError` wording differs); status is still UNAVAILABLE.
- The Rust main entry is switched and the fallback path is fixed (`python -I tools/doctor.py`, same schema); how to deliver a prebuilt binary
  to machines without cargo, and how to sign binary checksums, still **has no plan**.
- End-to-end comparison of ternary / quaternary versions: **no experiment**; this document only gives information theory and classification, not multipliers.
- Real cache hit rate (how much mtime jitters during a continuous development session): **no statistics**; only two tiers were measured locally: steady-state and forced re-verify.
- racy miss (same-size, same-mtime rewrite): **no attack sample constructed**; only Git's analogous boundary as reference.
- POSIX behavior of journal's `safe_rel`: **no on-machine verification**.
- Freshness of simchain reports: **no expiry criteria**; doctor only puts `at` into detail, and how long without a run counts as stale,
  or whether to judge WARN, is undefined.
- The simchain face's violation branch was verified only in fixtures (AI32/AI33); the real repo's latest report has 0 violations,
  so there are no on-machine readings of "a real violation report entering doctor".