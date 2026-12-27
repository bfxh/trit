# What every document must have

> Audience: people adding documents under `docs/` or editing existing ones. This file defines the **skeleton and hard rules**; where a document goes and how it enters the index is in [DOC-INDEX.md](../../../../docs/specs/DOC-INDEX.md), and terminology is in [TERMINOLOGY.md](../../../../docs/specs/TERMINOLOGY.md).
> The rules in this file apply to this file itself as well.

## 1. Skeleton (four parts; missing one means it should not be submitted)

| Part | Content | Why |
|---|---|---|
| **Positioning** | Two or three opening lines: what this is, who should read it, what problem reading it solves | Lets readers decide within three steps whether to keep reading |
| **Boundary** | Explicitly state "what this does not do / what is out of scope" | A repeated lesson in this repo: unwritten boundaries get treated as promises |
| **Body** | Measurements, mechanisms, reproduction steps | See §2 hard rules |
| **Unverified section** | List one by one "what has not been verified and what evidence would be needed" | Conclusions without an unverified section are treated as unverified |

Historical review records under `review/` stay as-is; they are snapshots from that time.

## 2. Hard rules (each states what enforces it)

1. **Capability claims must carry a reading or a reproduction pointer.** When words such as "supported / implemented / complete / meets target" appear, the same sentence must have a **reading (with unit and scale)** or a **directly executable command / file line number** (checker script `scripts/claims_evidence.py`).
   Enforcement: gate `python scripts/claims_evidence.py` (source of truth [STATUS.md](../../../../docs/positioning/STATUS.md) §1).
2. **There are only four status words**: verified / implemented-not-tested / component / refuted (source of truth `docs/positioning/STATUS.md`).
   Enforcement: gate `python scripts/model_status.py` checks the table in [STATUS.md](../../../../docs/positioning/STATUS.md) §2.
3. **Classify ternary conclusions before drawing them**: `[A]` native advantage / `[B]` emulation tax / `[C]` ecosystem path dependence /
   `[D]` radix-independent complexity, and always include a binary baseline.
   Enforcement: human review + gate `python scripts/cite_check.py` checks citation format; classification itself has no gate.
4. **Do not write machine state**: no local drive-letter paths, usernames, or temporary directories.
   Enforcement: gate `python scripts/docs_hygiene.py` (drive-letter paths are counted per file and may only decrease).
5. **Line-number pointers must point correctly**: for path:line pointers, the file must exist, the line must be in range,
   and the line content must match the description.
   Enforcement: gate `python scripts/doc_pointers.py`.
6. **Markdown links must be reachable**: relative links and `docs/` paths must resolve to real files.
   Enforcement: gate `python scripts/doc_pointers.py` (link reachability is checked in the same scan as line pointers).
7. **Every document must have a row in the index**: the grouped table in [README.md](../../../../docs/README.md).
   Enforcement: gate `python scripts/doc_pointers.py` unindexed-document check.
8. **Do not rewrite history**: `CHANGELOG.md` and `review/` records keep the paths and readings from their time; when files move, do not rewrite the body;
   only update **clickable links** to new paths so readers do not hit 404.
9. **Naming**: file names are uppercase English plus hyphens (`WSP-SHIELD.md`), directory names are lowercase English
   (`positioning/ reference/ results/ research/ security/ engineering/ plans/ specs/ review/`).
   Enforcement: human review (non-conforming names are not red, but do not introduce new styles).
10. **File references must point to real paths, and source line-number pointers must not drift**: repository paths named in backticks in active docs and source comments must exist;
    :line pointers in source comments must be in range and a nearby symbol must appear within 3 lines above or below the target line; Lean comments must not contain bare filename line numbers;
    historical records, counterexamples, or external repo references must put `stale-ref-ok` on the same line.
    Enforcement: gate `python scripts/stale_refs.py`.
10. **Numbers come from the same machine and same command**: give the command, the scale, and the control; numbers from different machines are listed separately, never averaged together.
    Enforcement: human review.
11. **Document translations must be complete**: translated documents mirror the source block by block and lock source/target hashes; new documents need a complete translation, while legacy untranslated documents follow the `i18n/baseline.json` ratchet and may only shrink.
    Enforcement: gate `python3 scripts/docs_translation_gate.py` (contract `i18n/README.md`).

## 3. Wording that gets blocked by gates (counterexamples)

- "Implemented WSP2 block index" — missing reading and pointer ⇒ rule 1 red (`scripts/claims_evidence.py` blocks it).
  "Implemented; `cargo run -p trit-wspace -- index-artifact`; 10240² base plane reads one block in 0.4 ms" — passes.
- "Some `docs/` file line 42 says ..." but that line says something else ⇒ rule 5 red.
- "See `docs/WSP-SHIELD.md`" when the file moved to `docs/security/` ⇒ rule 6 red. <!-- stale-ref-ok: rule 6 counterexample -->
- New document is written but `docs/README.md` does not list it ⇒ rule 7 red.
- Writing <local drive>/…/target in a document ⇒ rule 4 red.

## 4. How to write the unverified section

- One item per line: "what is unverified + where current evidence stops + what data/machine is needed to verify it".
- Aggregate unverified sections are in [WSP-LIMITS.md](../../../../docs/research/WSP-LIMITS.md) (research line) and
  [LESSONS.md](../../../../docs/results/LESSONS.md) (engineering negative results).
- The unverified section is not a disclaimer: it does not affect whether a conclusion is usable; it only states the applicable boundary.

## 5. Comparison baselines: weak baselines inflate "N× faster" by an order of magnitude

> This section is not a moral exhortation but a publicly measured failure mode: pick a weak baseline and any method looks fast.

**External evidence** (McGreivy & Hakim, *Weak baselines and reporting biases lead to overoptimism in machine
learning for fluid-related partial differential equations*, Nature Machine Intelligence 6, 1256–1269,
2024; DOI `10.1038/s42256-024-00897-5`; preprint arXiv:2407.07218):

- Of 76 papers claiming to beat standard numerical methods, **60 (79%)** used a weak baseline;
- Of 82 papers meeting inclusion criteria, **76 (93%)** claimed to be faster and only **4 (5%)** admitted being slower;
- **94.8% (220/232)** of abstracts mentioned only positive results; in the PINN group only **12% (7/60)** reported efficiency
  relative to a standard solver anywhere in the paper;
- Strong-baseline recheck: Kochkov et al. (429 citations) reported 40–80× against finite volume; rerunning with a pseudospectral baseline showed pseudospectral is itself
  **80×+ faster** than that finite-volume baseline, and DG is **20–40× faster**. The speedup came from baseline choice.

**Three hard rules**:

1. For speed / energy conclusions state: who the baseline is, whether it is the strongest available for the problem, and whether it is the same machine and same command (§2 rule 10).
When the baseline is weaker than the strongest public implementation, write only "relative to this repo's old implementation / relative to a weak baseline", not "state of the art".
2. Leave at least one negative result per direction in [LESSONS.md](../../../../docs/results/LESSONS.md); directions that report only positive results are treated as "unverified".
   A negative result must include a criterion (how much slower, what judged it, under what conditions), otherwise it cannot be reused.
3. Citation counts and journal prestige are not evidence; cross-paper numbers (different process / PDK / workloads) are only order-of-magnitude references, marked
   "literature numbers, not measured on the same machine".

**Self-check for this repository (two places checked when writing this section)**:

- The mask / tryte baseline for `trit-ops` is i64 and the local memory wall (21.5 / 24.9 GB/s vs 33 GB/s), with no
  hand-written AVX-512 kernel ⇒ "faster than i64" does not mean close to the hardware limit ([LESSONS.md](../../../../docs/results/LESSONS.md) §1).
- The `trit-gpu` subgroup conclusion (1.341 vs SIMT 0.298 ps/MAC, 4.5×) uses its own SIMT as the baseline, not cuBLAS /
  cuDNN ⇒ it only shows this path is not worth pursuing; it cannot be extrapolated to "GPUs are unsuitable for ternary".

## 6. This file's own unverified section

- Rule 3 (A/B/C/D classification) and rule 10 (same machine and command) currently have **only review**, no gate;
  building a gate requires defining a machine-readable format for "binary baseline fields", which has not been designed yet.
- Rule 9 (naming) is the same: no gate, and none is planned — avoid building a checker just for style.
- "Baseline strength" in §5 also has no gate: `scripts/claims_evidence.py` only checks whether a reading and a reproduction pointer exist; it cannot tell whether the reading
  was measured against a weak baseline. To make it red, first define machine-readable baseline fields (name / source / strongest? / same machine).
- The ratios cited in §5 are literature readings, not measurements from this repository; this repository has not run a "rerun with a strong baseline" experiment.