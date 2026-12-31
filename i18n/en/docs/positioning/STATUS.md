# Completion conventions (against "I thought it was done")

> The sole reason this document exists: keep **"this code exists"** and **"this task is complete"** in separate accounts.
> Origin: the user's correction on 2026-11-05: "In some places I thought you had finished, but you had not — for example building models;
> I thought those small models were all kinds of features, but they turned out to be components; many places are misleading, which I dislike most".
> Below, the first item is the convention; from the second item onward is the current state measured by that convention. **Every item carries evidence line numbers and is recomputable**.

<!-- claims-ok: this section is the **definition** of status words and lists them; it is not a capability claim -->
## 1. There are only four status words, do not use other phrasing

| Status | Meaning (all must hold) | Better not write |
|---|---|---|
| **tested** | has a runnable recomputation command + real readings + at least one end-to-end assertion | "supports X", "did X" |
| **implemented-untested** | code exists and compiles, but **no** end-to-end assertion or no reading | appearing in a "capability table" pretending to be tested |
| **component** | only one link of something else (head/kernel/encoding), does not complete any user-visible task on its own | calling it `*Model` / `*Net` / "model" |
| **falsified** | ran and failed, negative result recorded in CHANGELOG | deleting it without mention |

Rule: **words like "support/can/implemented/complete/meets target" must appear in a sentence together with ① a recomputation command or file line number, ② a reading (with unit and scale)**.
If neither can be written, only write implemented-untested or component. Naming is also part of the convention: `Head`/`Layer`/`Net` must not be written as "model",
unless it runs end to end and carries readings (gate: `scripts/claims_evidence.py`).

<!-- claims-end -->

## 2. Example: six "model-like things" in `trit-parts` (measured, 2026-11-05)

| Name | Definition | inline `#[test]` | used by bins | used by other in-repo modules | mentions in `tests/` (code lines) | where the readings are | judged by §1 |
|---|---|---|---|---|---|---|---|
| `DepthNet` | `crates/trit-parts/src/depthnet.rs:25` | 7 | 4 | 3 | **16** | this file §2.3 + `docs/results/PARTS-RESULTS.md` (manifest + independent re-check) | **tested** |
| `TpmModel` | `crates/trit-parts/src/tpm.rs:34` | 1 | 5 | 3 | **11** | partial (same file, by family) | tested (narrow coverage) |
| `DepthUNet` | `crates/trit-parts/src/depthunet.rs:113` | 3 | 1 | 0 | **7** | this file §2.1 | **tested** (CPU reference implementation level) |
| `DepthHead` | `crates/trit-parts/src/depth.rs:14` | 3 | 1 | 0 | **0** | — | **component** (the name is already right) |
| `MatNet` | `crates/trit-parts/src/matnet.rs:41` | 3 | 1 | 0 | **7** | — | **component** (name looks like a whole model; §4 item 4 already falsified the rename proposal) |
| `TriModel` | `crates/trit-parts/src/model.rs:51` | 0 | 1 | 2 | **2** | this file §2.2 (coverage goes via `to_tri()`/`RefCpu`, not the type name) | **tested** (load→infer→golden fingerprint; cross-backend comparison see `docs/results/PARTS-RESULTS.md`) |

**Fourth column convention (measured by the gate itself, not hand-filled)**: `python scripts/model_status.py` counts mentions of the type name in **code lines** line by line,
comments and doc lines do not count. So two boundaries must be known:
`TriModel`'s end-to-end coverage happens via `to_tri()` / `RefCpu`, counting by name gives **0** ⇒ in that case "where the readings are" must point to a concrete §; the gate's condition for allowing "0 mentions in `tests/` yet judged tested" is "is there a file/§/PR pointer".
If any number in the table disagrees with recomputation ⇒ **red** (this table was hand-filled before, and hand-filling rots).

### 2.1 Readings for `DepthUNet` (measured 2026-11-05, `cargo test -p trit-parts --test models_e2e`)

- 16×16, h=4, 301 steps: MSE **0.3602 → 0.01051** (34×); left/right half means **−0.586 / +0.580** (target ∓0.6)
  — asserting only "MSE decreases" would let a degenerate solution collapsing to a constant pass, so this regional criterion was added.
- all-false mask for one step = **bitwise unchanged** (`assert_eq!` on the forward output, not a tolerance comparison).
- `save` → `load` → forward **bitwise identical**; bad header reports `不是 U1` instead of panicking.

### 2.2 Readings for `TriModel` (same as above)

> The "inline `#[test]`" column in the table dropped to 0, and references from other in-repo modules rose to 2: the test block of `model.rs` moved down into
> `model/tests.rs` (this gate counts `#[test]` per file), while `api.rs` newly references `res_is_backend_usable`.
> The 5 assertions below still exist, only the file location changed.

- Bundled `models/parts_id8118.tpm` (13 layers, 3→32→…→32→16) loaded → `to_tri()` → `RefCpu` runs: 
  res=8 outputs 1024 finite, non-degenerate values; after reloading **bitwise identical**.
- Ternary invariant: each of the 13 layers has `|E|` either 0 or equal to that channel's `|scale|` (`q ∈ {−1,0,1}` checked elementwise).
- After `truncate_head(4)` the remaining 4 planes are **bitwise unchanged** (head is 1×1, per-channel independent).
- Golden fingerprints (FNV-1a 64): res=8 `f6de046f0b41c1f6`, res=16 `05f25dc40107c04a`.
  **Verified decisively**: changing `m.max(v)` in `RefCpu::pool` to `(m+v)/2.0` ⇒ only the golden-sample assertion fails, the other 8 stay green
  ⇒ without this pin, a pooling mistake cannot be caught (this is the difference between "structural tests masquerading as end-to-end").
- Comparison ruler self-check: `compare_nhwc(a,a)` reports `(1.0, 0.0)`; flipping one pixel's argmax ⇒ agreement drops to 319/320 (fails without falsely hurting the whole frame).

### 2.3 Readings for `DepthNet` (measured 2026-11-05, `cargo test -p trit-parts --test depthnet_e2e`)

The 7 inline tests check local properties like "learn a slope / learn a constant / mv gate"; the 4 in `tests/` check what is **only visible across modules**:

- **Ternary lattice invariant**: replacing `c1.w[0]` with another value in the same quantization lattice (`q(w)=round(w).clamp(-1,1)`) ⇒ ternary-mode forward is
  **bitwise unchanged**, `ternary=false` mode **changes** (this pair also pins down "the flag really takes effect").
  Decisive measurement: changing `q` at `crates/trit-parts/src/tconv/conv.rs:113` to identity ⇒ **only this test fails**, the other 3 stay green.
- **Dilation = receptive field**: the reachable set of an isolated impulse measured to fall on the dilation grid (`dil=1` depends on 16 pixels = {0,1,2,3}²,
  `dil=3` = {0,3,6,9}², farthest (9,9)). `(6,6)` is **irrelevant** to the forward output at `dil=1`, and **relevant** at `dil=3`.
  Decisive measurement: changing `let d = self.dil as i32` at `conv.rs:151` to `let d = 1` ⇒ this test fails.
- **Held-out generalization**: train on 3 directions, the 4th direction (anti-diagonal) never appears; after 1200 steps MSE **0.1710 → 0.00620** (27.6×).
  Looking only at training images could be fooled by memorization; this test blocks it.
- **Deployment composition**: `cin=6 / pyr=1 / dil=2 / med=-0.75 / iqr=1.25 / ternary(1,1,0)` save→load all fields equal, forward bitwise identical;
  unknown magic errors and names `不是 DCN1/DCN2/DCN3/DCN4`.

**This column used to be all 0**: none of the six types was covered by `crates/trit-parts/tests/`,
all assertions were in implementation files' `mod tests` (local properties like quantization, shapes, gradients).
So the sentence "we have a bunch of ternary models" **did not hold** in the end-to-end sense — now `tests/` has 13 assertions (2 files),
enough for "tested" are `DepthNet`, `DepthUNet`, `TriModel` and part of `TpmModel`.
Still owed: `DepthHead` and `MatNet` are **components** (used by only 1 bin, no in-repo reuse), there is no end-to-end to speak of.

Recomputation ruler (anyone can rerun, also the source of red for this table):

```
python scripts/model_status.py            # 对账：表里四列计数 + 判定词，不符即拦
python scripts/model_status.py --show     # 打印复算出来的表行（贴回本节用）
python scripts/model_status.py --self-test
```

## 3. What I already know I will get wrong this round (same-class incidents, on record)

- CHANGELOG was overwritten by my own script into one line of local path and **entered main**, while 26 CI items were all green — because **no gate read documents**. Fixed, and `scripts/docs_hygiene.py` was added.
- When I worked on trit-bench on an old branch, an entry was **silently dropped** by a `replace` without `assert`; at the time I thought I had written it.
- I once wrote a **non-deciding assertion** ("seed 0 does not degenerate" asserted as "not all 0", while the degenerate sequence was actually all -1) ⇒ only mutation survival exposed it.
- When I measured "do these six types have tests", the first grep convention missed inline `#[test]` and concluded "none have tests"; the table above is the corrected version.
- `scripts/layers.py`, `docs_hygiene.py`, `tech_collide.py` **are not in CI yet** (`.github` directory is claimed by another session). Saying "gate" now means locally able to fail + pinned by mutation, not that CI blocks it.
- When recomputing the §2 table this round, I first used `grep -c X crates/trit-parts/tests/*.rs | awk -F: '{s+=$2}'`:
  with only one file `grep -c` **omits the file-name prefix**, `$2` is empty ⇒ all six types report 0, looking like "the added tests did not take effect".
  Only switching to `cat … | grep -c` gave the real numbers (`DepthUNet` 8 occurrences / `TriModel` 1 / `TpmModel` 7).
  Another instance of the same-class error "the input to the criterion is not what I just read" (this class is already recorded in cross-agent discipline); recorded here so it is findable.
- The first fixture for §2.3's "dilation reachable set" chose corner `(15,15)`, on the grounds "far enough from the impulse"; measured taps only land on **integer multiples of dil**,
  15 is not on the `dil=3` grid ⇒ what was red was the fixture. Changed to `(6,6)` and actually measured the dependency set (`dil=1`→16 pixels, `dil=3`→farthest (9,9)) before it held.
- When changing the `planes()` signature I used a **string replace without `assert`**, the patch was a no-op (call sites changed, function body did not), only discovered by compilation errors.
- The first self-test of the new gate `model_status.py` printed failure lines as `  FAIL …` (two-space indent), while the mutation gate names failures by **line start** `FAIL `
  ⇒ all five mutants were judged "not named"; also the `⇒` in the self-test output caused `UnicodeEncodeError` in the child process on Chinese Windows,
  "the gate itself crashed" looked like a test failure. Both fixed this round (line-start `FAIL ` + set stdout to UTF-8 in `main()`).
- The first version of §2.2's "comparison ruler self-check" wrote "raise plane 0", but the channel it raised happened to be the one already at the maximum
  ⇒ assertion `rate2 < 1.0` was red, but **what was red was the fixture not flipping, not the ruler failing**. Changed to "first read the current argmax, then raise another channel above it";
  added a `rate2 > 0.99` counter-check to prevent an over-eager implementation "flipping one pixel judges the whole frame inconsistent".

## 3.5 What the gates caught on their very first run (2026-11-05)

`python scripts/tech_collide.py` reported **8 blocks** on the real ledger: **the same number in the handoff ledger was reused by two items**.
For example `A129` is both "chemistry repo trit-chem M0: thermodynamics/reaction engine" and "ternary conv stack vs 3×3 MLP: MLP wins",
`A130` is both "Shomate piecewise boundary step fix" and "conv stack with batch norm: worse".
⇒ This is the hardest kind of "I thought you were done but you were not": **the sentence "A130 is done" cannot be judged to refer to which item**.
Without fixing, any progress statistics by number (including this file) are untrustworthy. Fix: renumber the reusing side, and write at the top of the ledger
"take the current maximum number +1, and verify uniqueness immediately after writing" (already in cross-agent discipline, but no gate).

## 4. What is still owed (without doing it, it is still "you thought it was done")

1. ~~The capability-sentence gate was not written~~ **written** (2026-11-05): `scripts/claims_evidence.py` scans the capability surface
   (`README.md` + `docs/**.md`; **CHANGELOG does not count as capability surface** — it is historical narrative, "fixed X" should not be blocked as a capability sentence),
   a sentence with a completion verb but **neither readings nor a recomputation pointer** ⇒ red; readings must **carry units** ("improved 30" does not count);
   pointers can be a backticked command, `文件.rs:行`, `PR #N`, `§`, `A<编号>`.
   Existing 76 sentences (18 files, `GENERAL-PLAN.md` has the most with 11) enter the ratchet baseline `claims_evidence_baseline.json`, may only decrease.
   Self-test 3 positive + 3 counterexamples; mutation 4 caught 4 / survived 0.
2. **Ledger number deduplication** (already a standalone LEDGER entry, with the line-number list of 8 pairs): the 8 reuses must be cleared first (whichever side reused renumbers), otherwise §3.5's red stays on,
   and `tech_collide` cannot enter CI (it would block other people's history).
3. ~~End-to-end assertions completed~~ **three types added** (2026-11-05): `DepthUNet` 3, `TriModel` 5
   (`tests/models_e2e.rs`, §2.1/§2.2), `DepthNet` 4 (`tests/depthnet_e2e.rs`, §2.3).
   All decisively verified by mutation (pooling max→avg, `q` to identity, `dil` to constant), not "tests were added so it counts".
   Still owed: `DepthHead`, `MatNet` — but by §1 they are **components**, either add enough to rename or keep the component name.
4. ~~Naming fix: rename `MatNet` to `MatHead`~~ **falsified by reading the code, not changed** (2026-11-05):
   `crates/trit-parts/src/matnet.rs:3` states it is an **independently trained** 4-class classifier (`conv(3→H) → ReLU → conv(H→H) → ReLU → 全局平均 → 线性(H→4)`),
   not a head attached after a backbone — calling it `MatHead` would be more misleading than now. External pin measurement: across the whole machine's code surface only
   `crates/trit-parts/src/bin/parts_3d/material.rs` references it (all other hits are worktree copies of the same repo),
   and `crates/trit-parts/Cargo.toml:9` has `publish = false` ⇒ renaming would have no semver constraint anyway, but there is no better name.
   Keep `MatNet`; that it is a **component** in the §2 table (used by 1 bin, no in-repo reuse) remains — the fix for misleading naming is getting the verdict right, not changing the name.
