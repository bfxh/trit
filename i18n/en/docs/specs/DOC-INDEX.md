# Documentation index rules: adding / moving / renaming

> Audience: anyone adding files under `docs/`, moving directories, or renaming files. This file defines the **process and red conditions**,
> so that "a document was added but nobody can find it" no longer depends on memory.
> See [DOCUMENTATION.md](../../../../docs/specs/DOCUMENTATION.md) for the skeleton, and [docs/README.md](../../../../docs/README.md) for the entry point.

## 1. Directories and grouping

| Directory | Criterion (put it here if satisfied) |
|---|---|
| `positioning/` | Answers "what this library is / is not / where it belongs / how far it has come" |
| `reference/` | Answers "what a component or format looks like" — usable as a manual, stable across experiments |
| `results/` | Conclusions with reproducible commands and readings (including negative results) |
| `research/` | Research-line process: methods, readings, unverified sections; conclusions not yet in the stable API |
| `security/` | Threat models, red-team/defense experiments, concurrency and hazard policy |
| `engineering/` | Build, worktree, updates, operations |
| `plans/` | Plans not yet implemented; move to `results/` or crate docs once implemented |
| `specs/` | Writing and governance specifications themselves |
| `review/` | Dated review snapshots (history, never rewritten) |

A document that fits none of these directories usually belongs in **crate docs** (`crates/*/README.md` or rustdoc),
not under `docs/`.

## 2. Adding a document (three steps; missing one means not submitted)

1. **Write the file**: follow the four-part skeleton in [DOCUMENTATION.md](../../../../docs/specs/DOCUMENTATION.md); file name is uppercase English + hyphens.
2. **Enter the index**: add a row (filename + one sentence) to the matching group table in [docs/README.md](../../../../docs/README.md).
3. **Create an inbound link**: have **at least one other document** point to it — the most natural place is an entry outside its own group
   (`positioning/` or a "related docs" section in a `results/` document).

Step 3 used to be missed most often: at one point 25 documents had no inbound links except `CHANGELOG.md`,
so readers could only guess content from the file name.

## 3. Moving or renaming (four steps)

1. Move the file with `git mv` (preserve history).
2. **Update references across the repo**: relative links and `docs/` paths inside `docs/`, the root `README.md`, `crates/*/README.md`, `AGENTS.md`,
   and `CONTRIBUTING.md`. Directory depth changes after a move; `../x.md` may need to become `../../x.md`; recompute each one from the new location.
3. **Update paths in scripts**: scan surfaces and default output paths of gate scripts under `scripts/`, keys in `scripts/*_baseline.json`,
   and paths in `sweeps/*.json`. Miss one and the gate silently scans nothing (more dangerous than scanning the wrong thing).
4. **Run the gates again** (see §4).

`CHANGELOG.md` and `review/` are historical records: only update **clickable links** to new paths; keep old path descriptions in the body.

## 4. Red conditions and commands

```bash
python scripts/doc_pointers.py     # line pointers accurate + markdown links reachable + every doc indexed
python scripts/stale_refs.py       # path / line references in active docs and source comments are accurate
python scripts/docs_hygiene.py     # CHANGELOG shape + no new drive-letter paths
python scripts/claims_evidence.py  # capability claims carry readings/reproduction pointers (ratchet, only decrease)
python scripts/model_status.py     # STATUS.md table matches the code
```

Red cases:

- A new document is not in the table in `docs/README.md` ⇒ `doc_pointers.py` reports "unindexed".
- A link points to an old path after a move ⇒ `doc_pointers.py` reports "unreachable link".
- A document contains a local drive-letter path ⇒ `docs_hygiene.py` reports "new drive-letter path".
- A capability claim has no reading or pointer ⇒ `claims_evidence.py` reports "unsupported capability sentence, baseline allows 0".
- Active docs/source comments mention a nonexistent repository path, or a line number/nearby symbol does not match ⇒ `stale_refs.py` reports "old path / drifted line / bare filename pointer".

## 5. Current enforcement level (do not mistake rules for existing gates)

| Rule | Enforcement |
|---|---|
| Line pointers, link reachability, index coverage | gate `scripts/doc_pointers.py` |
| File references and source line pointers in active docs/source comments | gate `scripts/stale_refs.py` (no baseline; historical/counterexample/external repo lines carry `stale-ref-ok`) |
| CHANGELOG shape, drive-letter paths | gate `scripts/docs_hygiene.py` |
| Capability claims carry readings | gate `scripts/claims_evidence.py` (ratchet: new docs count from 0) |
| Layering and dependency direction | gate `scripts/layers.py` (cross-layer exceptions registered in `allows` in `scripts/layers.json`) |
| Handoff ledger IDs are unique | gate `scripts/tech_collide.py` — by default reads the **in-repo sanitized snapshot** `scripts/ledger-snapshot/`,
  so it really runs in CI; the source of truth is outside the repo (`_handoff/LEDGER.md`), and the snapshot is generated by
  `python scripts/sync_handoff_snapshot.py`; when stale, `--check` is red. A missing snapshot is red, never skipped |
| Grouping criteria, inbound links, naming | human review — no gate, and none planned for style |

## 6. Unverified section

- "Inbound link" only requires "some other document points to it"; it does not check whether the pointer is sensible (it could just be a mention in CHANGELOG).
  Judging quality still requires review.
- Index coverage is based on filename resolution; files with the same name in different directories must write full relative paths, otherwise reachability may be misjudged.