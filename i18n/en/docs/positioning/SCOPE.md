# Repository boundaries: what belongs in the main repo and what does not

> This is a **set of criteria**, not a wish list. Each item states what enforces it:
> gate = a script in CI that can fail; table = a registry such as `scripts/layers.json`; human = review only (keep these few,
> and always write down "why a gate cannot decide it") (gate: `scripts/doc_gate.py`).
> Layering and placement are in [LAYERS.md](LAYERS.md); scheduling of what moves in is in [ROADMAP.md](ROADMAP.md).

## 0. In one sentence

**The main repo `bfxh/trit` is the foundation for ternary/multi-valued computing**: semantics, operators, algorithms, and learning mechanisms are implemented **once** here;
the layer that connects the foundation to a particular product, dataset, or platform (the production chain) lives in its own repo.
The criterion is not "does this code matter", it is "**if I replaced the project in front of me, would this still be meaningful**" — only if yes can it enter the main repo.

## 1. The four admission rules (all must hold; missing one means it should not enter)

| # | Criterion | What a counterexample looks like | Enforcement |
|---|---|---|---|
| R1 | **Independent of any specific project**: does not depend on one project's data layout, services, accounts, or UI | `parts_depth.rs` reads a scenario directory name | human (review checks imports and constants) |
| R2 | **Has an independent oracle**: can be cross-checked (exhaustive enumeration / closed form / another engine / upstream reference), not only compared with itself | a new algorithm has no oracle at all, only "it ran once" | gate `scripts/mutation_check.py` (mutating one truth-table entry must fail) + gate `scripts/test_surface.py` (tests without assertions are warned) |
| R3 | **Has a place to live**: fits into one of L0–L4 definitions (see LAYERS §1) | cannot tell whether it is an operator or product logic | gate `scripts/layers.py` (fails if unregistered) |
| R4 | **Can be maintained long term**: public surface follows semver, or is explicitly marked as experimental with `publish = false` | half-finished implementation, unfinished work left for three months | gate `publish_graph` + table `layers.json` |

## 2. The six categories that do not enter (each with a real example and destination)

| Category | Example (actually present on this machine) | Correct destination |
|---|---|---|
| Production chain / integration layer | diffusion training scripts and data pipeline, BSHSQ physics engine, memtri's MCP shell, DSH/desktop-pet style tools | their own project repos, depending on the main repo by **git pin + tag** |
| Governance and CI tooling | `repo-tools` (claim gate, handoff sync, tech-tag index), `gitflow`, `snapshot`, `pr_hygiene` | `bfxh/repo-tools`; the main repo only **calls** it and does not copy the implementation |
| One-off analyses and notes | three analysis notes on external math corpora, memos outside the reverse-engineering ledger, agent-wiki, `_handoff/*` | local notes / `_handoff`; if a conclusion belongs in the main repo, write it as a section of `docs/`, do not move the original text |
| Large data and non-regenerable material | 1,299 256² texture samples, rendered scene frames, style-sample videos, GGUF weights | see the fingerprint policy in §3, **do not enter the repo** |
| Finished dependencies from other language ecosystems | torch / triton / numpy / external C++ libraries | do not enter the repo; the main repo keeps only interfaces and readings, dependencies live in each production-chain environment |
| Private environments and credentials | local paths, tokens, accounts, hosts configuration | `secret scan` fails; documents describe capabilities, not machines |

## 3. Data and binary policy (the rule easiest to get wrong; fixed here)

To decide whether material enters the repo, ask three questions:

1. **Is it part of an oracle?** (without it, some test proves nothing)
2. **Can it be regenerated?** (can a script plus a fixed seed reproduce it bit for bit)
3. **How large is it?** (single file limit for entering the repo is 1 MiB, whole fixture directory limit is 8 MiB; above that use the fingerprint path)

- If 1 is yes and 2 is "regenerable" ⇒ store **the generation script + seed** in the repo, not the artifact.
- If 1 is yes and 2 is no (real-device samples, external downloads) ⇒ store **a content-level SHA-256 manifest + fetch script + the smallest slice that can fail a gate**;
  keep the full material in a local data directory, and state fingerprints and scale clearly in the manifest. Manifest format and fingerprint algorithm follow
  `docs/reference/DATASETS.md` and `trit-learn`'s `fingerprint` surface (content-level, not just file name and size).
- If 3 exceeds the limit, use the previous rule, not "stuff it in first and deal with it later".
- Weights, caches, `target/`, virtual environments, model checkpoints ⇒ **never enter the repo** (`.gitignore` + gate).

Enforcement: gate `hazard_gate` (large files / binary surface), gate `secret scan`, human review checks whether answers to the three questions are written in the PR.

## 4. Build artifacts and machine state

In-repo documents (`CHANGELOG.md`, `docs/*.md`, crate header comments) record **readings and conventions**, not machine state:
no drive-letter absolute paths, no "how many GB are left on my machine", no directories only understandable on this machine.
To refer to a local action, write a machine-independent description such as "clean stale old target directories".
gate `scripts/docs_hygiene.py`: new drive-letter paths fail; existing ones are counted per directory into a ratchet baseline that may only decrease.

## 5. Whose work lives in which repo (division of labor)

| Repo | Responsible for | Not responsible for |
|---|---|---|
| `bfxh/trit` (this repo) | semantics, operators, algorithms, learning mechanisms, foundation-level gates (layers / budgets / publish graph / mutation) | product integration, data pipelines, UI, governance automation |
| `bfxh/repo-tools` | cross-repo governance: claim gate, handoff sync, repo health checks, tech-tag index | ternary semantics itself |
| Project repos (production chains) | connecting the foundation to that product: data, product-side conventions of evaluation protocols, rollout and rollback | re-implementing foundation operators/algorithms |
| Local `_handoff/`, notes | state and scheduling between sessions | not external documentation, do not enter any public repo |

## 6. Admission process (which steps a new thing goes through)

1. First determine its nature using the four questions of §1 + the six categories of §2: **accept / reject / move in (from elsewhere) / split out (move away)**.
2. Accept or move in ⇒ register the layer in `scripts/layers.json`; for cross-layer dependencies register `allows` and give a reason;
   if an authoritative implementation of the same capability already exists ⇒ register `capabilities`, and the second copy must carry a `measured_gap` **containing numbers** (gate: `scripts/layers.py`).
3. Adding a `[[bin]]`/CLI surface ⇒ think about whether it belongs in `trit-cli` (publishable); do not let foundation crates grow their own shells.
4. Data/fixtures ⇒ answer the three questions of §3 and write the answers into the PR description.
5. Wrap-up: `fmt` / **`cargo clippy --workspace --all-targets --locked -- -D warnings`** (verbatim this command;
   `cargo clippy -p <crate> --tests` is a weak convention — it misses examples/benches and also skips packages not named,
   which is exactly how on 2026-11-06 the Clippy step went red on all three platform CIs) / `doc` / `cargo test --workspace --locked` /
   `mutation_check` / `module_budget` / `god_object_surface_nonrust` / `test_surface` / `publish_graph` / `deps` / `ci_integrity` /
   `hazard` / `layers` / `docs_hygiene` / `claims_evidence` / `model_status` / `doc_pointers` / `stale_refs`.
6. **Failures on the gate line after merging `origin/main` must be booked to two separate accounts**: first run `git diff --name-only origin/main...HEAD` to confirm the file with the red item is not in this slice's changes,
   then assign the red to a debt entry (whoever owns the file fixes it). Two forbidden moves: do not widen the baseline to make it green, and do not write "this slice is not red" as "all gates are green" (gate: `scripts/ratchet_guard.py`).
   `docs_hygiene` / `claims_evidence` / `tech_collide` / `layers` / `model_status` / `doc_pointers` /
   `stale_refs` are all wired into the CI `docs-gates` job; any red blocks the PR.

## 7. Rules ↔ gates (which are judged by machine, which only by humans)

| Rule | Enforced by | Failure conditions |
|---|---|---|
| Dependencies point downward, crates must be placed | gate `scripts/layers.py` | back edges, unregistered crates, stale exceptions, stale registrations, unknown layer names |
| A second implementation of the same capability must carry a measured gap | gate `scripts/layers.py` (`capabilities`) | missing fields, readings without numbers, missing reason, two entries for the same capability |
| Publishable crates do not depend on unpublished crates | gate `publish_graph.py` | direction violation, missing required field |
| No god modules | gate `module_budget.py` | single file >800 lines and no registered debt |
| No god objects (non-Rust) | gate `scripts/god_object_surface_nonrust.py` | module public declarations/functions or class/structure/inductive responsibility surface exceeds the ledger; new file/new type over limit unregistered; parse failure |
| Tests must really assert something and must not be deleted | gate `scripts/test_surface.py` | assertion-free tests (warning), count below ledger (red) |
| Breaking key rules must be detected | gate `scripts/mutation_check.py` | surviving mutants, anchors not found, empty/equivalent mutants mixed in |
| Line-number pointers in docs must resolve and point correctly | gate `scripts/doc_pointers.py` | file missing; ambiguous same-name file (must write path with directory); line out of range; identifier next to pointer not within ±2 lines of that line (line drifted); bad pointers increased over baseline |
| Path/line references in active docs and source comments must resolve and point correctly | gate `scripts/stale_refs.py` | old path missing; source line out of range; nearby symbol not within ±3 lines of target line; bare file-name pointer in Lean comments; no baseline allowance, any hit is red (history/counterexamples/external repos must write `stale-ref-ok` on each line) |
| Capability sentences must carry a reading or recomputation pointer (completion convention) | gate `scripts/claims_evidence.py` | completion verb without either reading or pointer; reading without unit; unsupported sentences increased over baseline |
| Counts and verdicts in the completion table must match the code | gate `scripts/model_status.py` | four column counts in table disagree with recomputation; judged "tested" but `tests/` mentions 0 and no file/§/PR pointer; verdict word outside §1 vocabulary; table header unreadable (blindness also fails) |
| Two people must not each build the same technology; cross-domain overlap must state the difference | gate `scripts/tech_collide.py` | two active declarations hit the same tech index entry; ledger number reused by two items |
| In-repo docs do not contain local paths / CHANGELOG is not overwritten | gate `scripts/docs_hygiene.py` | new drive-letter paths, CHANGELOG structure and byte-count ratchet below baseline |
| Secrets do not leak | gate secret scan (CI) | matching secret shapes |
| "If I replace this project, is it still meaningful" (R1) | human | gates cannot judge semantic relevance; relies on review; listed here so we do not pretend it is a gate |
| Material three questions (§3) | human + PR description | same as above |

<!-- claims-ok: this section restates the conventions of STATUS.md and belongs to the rule definition -->
## 7.1 Completion convention (against "I thought it was done")

When a sentence contains capability assertions such as "supports / can / implemented / complete / meets target / fastest", it **must also give**
① a recomputable command or file line number, ② a reading (with unit and scale), otherwise write only implemented-untested or component (gate: `scripts/claims_evidence.py`).
There are only four status words: tested / implemented-untested / component / falsified. Examples and evidence are in [STATUS.md](STATUS.md).

<!-- claims-end -->

## 8. Current state and debts (no sugar-coating)

- The prod layer is 11/34 heavy; `trit-orch`/`trit-procscan`/`trit-redteam`/`trit-unsafe`/`trit-lsp`
  are slated to split out into `bfxh/trit-tools`, **scheduled after the layers gate enters CI** (see ROADMAP §3).
- The three evaluation-protocol items (manifest / content fingerprint / independent re-checker) are still in `trit-parts` and should sink into `trit-learn` (ROADMAP §1).
- Existing `docs/` documents contain local absolute paths (`GENERAL-PLAN.md`, `DATASETS.md`, `VISUAL-PLAN.md`, etc.);
  `docs_hygiene` counts them per directory into the baseline, **may only decrease** (gate: `scripts/docs_hygiene.py`); I did not bulk-edit other people's history records.
- Document/layer gates such as `scripts/layers.py` and `docs_hygiene.py` are already wired into the CI `docs-gates` job;
  this old debt is cleared (can still be verified locally by rerunning the corresponding `--self-test`).
- Historical legacy debt verbatim re-run on 2026-11-06 after merging `origin/main` into `feat/trit-bench` (not introduced by this slice; numbers and recomputation commands are recorded in handoff ledger **A399** / **A367**; current readings are based on actual gate runs):
  `claims_evidence` **blocks 2** — `docs/security/SECURITY-NET.md` unsupported capability sentences **5** / baseline 4; new `docs/reference/CALIBRATION.md` **2** sentences / baseline 0 (new files have no exemption).
  `tech_collide` **blocks 8** — handoff ledger `LEDGER.md` reuses numbers A129/A130/A131/A134/A153/A155/A157/A267.
  `docs_hygiene` went from **block 1 → green** on the same day: `docs/plans/GENERAL-PLAN.md` drive-letter absolute paths 25 → 27 → **24** (= baseline),
  cleared by commit `#293` — recorded here because it is a live example of "legacy red gets cleaned up by someone else, but readings do not follow on their own";
  rerun `python scripts/docs_hygiene.py` before quoting old readings. All these fixes modify documents, not baselines;
  §6 rule 6 states that these three gates must not enter CI before legacy red is cleared to zero.
- On this machine, drive E: was measured at 2026-11-06 06:0x as having **0 bytes free**; `cargo test --workspace` directly reported
  `rustc-LLVM ERROR: IO failure on output stream: No space left on device` (rc=101, not a single `test result` line ⇒ not a test red, a disk red).
  The criterion was "no cargo/rustc/gcc process + last directory write ≥24 h", and 6 build artifact directories totaling **15.4 G** were reclaimed (du convention: 7.0+5.4+1.6+0.9+0.3+0.2),
  after which E: had **16.5 G** free. Build artifacts are regenerable, but the deleted packages will need to be rebuilt next time — recorded here so "red" and "no disk" no longer mix in the same rc.
