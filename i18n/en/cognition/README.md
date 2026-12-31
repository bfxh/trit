# cognition/ — an independent training layer for a future programming model

**Purpose**: this folder is a training/research layer prepared for the **user's future programming model**—corpus contract
(SCHEMA.md), collector (collect.py), knowledge snapshot (knowledge/). By default it depends on nothing in this repo:

- Does not import any code from `tools/`, depends on no trit crate, no network;
- collect.py uses only Python 3 stdlib; `python collect.py` runs directly;
- The only dependency on tools/ is the **data-shape contract** (fields of several JSONL files), written as documentation
  (SCHEMA.md), not a code dependency;
- **Wholly movable**: the whole folder can be mved into the model repo later without dragging anything along (see "Moving to the model
  repo" below).

## Directory layout

```
cognition/
  README.md      本文件：定位、隐私规则、搬家说明
  SCHEMA.md      四份数据契约逐字段写清（signals / watch / pitfalls / corpus 投影）
  collect.py     收集器：读 owner root 的 .agent/ store，产出 corpus/ 与 knowledge/
  .gitignore     只有一条 corpus/——随文件夹走，搬去新仓库后私有语料照样被忽略
  corpus/        （collect 运行后出现；gitignore）交互语料的脱敏投影，私有
  knowledge/     （collect 运行后出现；入库）pitfalls 痛点语料快照，公开知识
```

## Data flow

```
<owner-root>/.agent/
  signals.jsonl   ─┐
  watch.jsonl     ─┼─> collect.py --root <owner-root> ─┬─> corpus/events.jsonl   （私有，gitignore）
  pitfalls.jsonl  ─┘                                   └─> knowledge/pitfalls.jsonl（公开，入库）
```

- `--root` is the **owner root** (the directory containing `.agent/`), given on each run; no path is hard-coded
  in the tool; `--out` can direct both outputs elsewhere, default is beside collect.py itself (moves with the folder).
- If a store is absent → skip and note in the summary, exit 0—**the skeleton state can be collected; no data is not an error**.
- Bad lines fail-closed: if any store has a bad line, the whole collection refuses and reports the line number, **before any disk write**.
- The summary is a single pure-ASCII line, e.g.:
  `collect: corpus=12 events knowledge=10 pitfalls (skipped: watch absent)`

## Privacy rules

1. **corpus/ is private corpus, does not leave the clone.** Interaction signals (triage/penalty projections, behavior event projections) are gitignored
   as a whole directory; clones don't have it. Contents are structured projections (no original text), but the whole is treated as private.
2. **No original text by default, and no --with-text backdoor.** corpus contains no `text` / `task_hints` /
   `reason` / `note`—extracted original snippets are also original text. When the training layer needs original text, the user delivers it manually;
   the tool does not do it for them.
3. **The raw signals ledger (with original text) always stays in the owner root**; collect only reads, never writes; the owner repo already
   gitignores it itself.
4. **knowledge/ is public knowledge, committed with the repo.** The pitfalls corpus is born to teach the next model;
   collect passes through one more user-path privacy gate at snapshot time (the writer adds one gate; collect is the last one before
   committing—the store can be hand-edited).
5. **Bad lines refused.** Hand-corrupted, crash-truncated, or cut-off stores all refuse to produce corpus and report the line number—no "half-read,
   half-guess" corpus enters the training layer.

## Moving to the model repo

Just `mv` the whole folder into the model repo, **nothing to change**:

- collect.py has no hard-coded paths—the owner root is a runtime parameter (`--root`); after moving, point it at the model repo's
  training working directory; only a CLI argument value changes, not code;
- Output locations default relative to collect.py itself; `corpus/` and `knowledge/` move with the folder;
- `corpus/` in `cognition/.gitignore` moves with the folder; private corpus stays ignored in the new repo;
- The only honestly noted residue: this repo's root .gitignore has a line `cognition/corpus/`, used while the folder
  still lives in this repo; after moving, that line's absence in the new repo doesn't matter (the folder's own .gitignore takes over),
  and leaving the line here is harmless—not a dependency needing cleanup.

## Boundaries (honest boundary)

collect is a **snapshot, not a ledger**: rerunning overwrites outputs; if the store is unchanged, bytes are unchanged; when a store is absent, it does not write empty
files pretending to be data. It only transports and projects, does no inference—triage scores are signals, not facts (the writer's own
statement), behavior events are behavioral evidence, not mind-reading. This layer makes no claim about "how the model should be trained": the contract narrows
to data shapes; how to train is the model repo's business.