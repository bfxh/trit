# WORK-BENCH: Work Task Artifact Benchmark

**One sentence**: `agent_bench` proves "code patches can execute and wrong patches are blocked"; `work_bench`
proves "office task artifacts can be deterministically checked". It runs neither GitHub PRs nor compilers; instead it treats
documents, spreadsheets, JSON, CSV, XLSX, DOCX, PPTX, and file trees as deliverables, using reference artifacts + negative artifacts + checkers
to build a recomputable work-task matrix.

## 1. Why a Separate Suite

Code benchmarks look at patches and test commands; work tasks look at **artifacts**:

- Documents: title, sections, key facts, minimum length, forbidden placeholder words;
- Spreadsheets: column names, row count, nulls, lookup by primary key, budget formula;
- JSON records: fields, exact values, list length, nested bullet count;
- Calendar/planning: ISO time, non-overlapping intervals, acyclic dependencies;
- File organization: files moved not copied, mapping table verifiable;
- Compliance/extraction/translation: risk IDs, invoice fields, terminology hits.

These checks need no LLM grading and no external services; the same `tasks.json` on any machine with
Python 3.10+ gives the same readings.

External lineage: OfficeBench, WorkBench, OdysseyBench, APEX-Agents, OfficeEditBench,
EVOCowork, OmegaUse-OfficeVal, EnterpriseClawBench, plus office/long-horizon workflow slices of TheAgentCompany,
OSWorld. This repository implements only a **local, synthetic-data, recomputable** slice, not claiming to reproduce these leaderboards' scale or real enterprise data.

- OfficeBench: https://arxiv.org/abs/2407.19056
- WorkBench: https://arxiv.org/pdf/2405.00823v2.pdf
- OdysseyBench: https://arxiv.org/html/2508.09124
- APEX-Agents: https://arxiv.org/pdf/2601.14242v2
- OfficeEditBench: https://arxiv.org/pdf/2609.34469
- EVOCowork: https://arxiv.org/pdf/2610.14828
- OmegaUse-OfficeVal: https://arxiv.org/pdf/2607.27155v2
- EnterpriseClawBench: https://arxiv.org/pdf/2606.23654

## 2. Current Matrix

20 tasks, 15 categories, 81 checks, 22 artifact paths (some tasks produce multiple files).

| # | Task | Category | Artifact | Check focus |
|---|---|---|---|---|
| 1 | `doc-project-brief` | document | `brief.md` | title/goal/scope/milestone/budget/risk/owner, key facts, minimum length, no placeholder markers |
| 2 | `doc-meeting-notes` | document | `meeting.md` | conclusion/decision/action-item table, owner, due date, background |
| 3 | `doc-research-brief` | research | `research.md` | three source citations, comparison table, recommendation, minimum length, no absolute claims |
| 4 | `doc-release-notes` | document | `release-notes.docx` | native DOCX, version/new/fixed/risk headings, ticket IDs, minimum length |
| 5 | `doc-handoff` | handoff | `handoff.md` | current state/changed/next steps/blockers/owner/verification record |
| 6 | `data-clean-csv` | data | `clean.csv` | fixed columns, 10 rows, no nulls, lookup score by id |
| 7 | `data-weekly-metrics` | data | `metrics.json` | exact week/orders/revenue/aov/growth values |
| 8 | `data-budget-xlsx` | finance | `budget.xlsx` | native XLSX, `Budget` sheet, `B3` is `=SUM(B2:B3)` |
| 9 | `data-variance` | data | `variance.csv` | columns, 4 rows, positive/negative variance recomputable |
| 10 | `email-status` | email | `email.json` | recipient/subject/body, three facts, body length, no placeholders |
| 11 | `slides-outline` | slides | `deck.pptx` | native PPTX, 7 slides, at least 2 bullets per slide, goal/scope/milestone/progress/budget & risk/next steps |
| 12 | `calendar-plan` | calendar | `schedule.json` | 4 time blocks, ISO time, no overlap, all tasks present |
| 13 | `file-triage` | files | `triage.json` + `sorted/**` | files moved, mapping correct, original inbox no longer has leftovers |
| 14 | `form-fill` | form | `form.json` | name/email/amount/date, amount is numeric |
| 15 | `extract-invoice` | extraction | `invoice.json` | vendor/date/total/tax four fields |
| 16 | `kb-answer` | research | `answer.json` | 30 minutes/72 hours, two sources, no "don't know/immediately" |
| 17 | `compliance-review` | compliance | `flags.json` | PII-01, RET-02, high/medium risks |
| 18 | `translation-glossary` | translation | `translated.md` | translation, terminology count, key terms follow glossary |
| 19 | `task-plan` | planning | `plan.json` | 6 tasks, owner, dependencies acyclic |
| 20 | `risk-register` | risk | `risks.csv` | columns, 5 rows, high risks, owner |

## 3. What a Task Consists Of

```json
{
  "id": "data-budget-xlsx",
  "category": "finance",
  "prompt": "读取 budget.csv，生成 budget.xlsx……",
  "inputs": {"budget.csv": "..."},
  "artifacts": {"budget.xlsx": {"format": "xlsx", "sheets": [...]}},
  "negative": {"budget.xlsx": {"format": "xlsx", "sheets": [...]}},
  "checks": [
    {"artifact": "budget.xlsx", "type": "xlsx_sheet", "values": ["Budget"]},
    {"artifact": "budget.xlsx", "type": "xlsx_cell", "sheet": "Budget", "cell": "B3", "equals": "=SUM(B2:B3)"}
  ]
}
```

- **Reference artifact** passes all checks;
- **Negative artifact** fails at least one check, otherwise the task is not valid;
- Checker reads files by artifact path, no "only check prompt" or "let a human grade" mode (see `tools/work_bench.py`);
- `remove_inputs` is used for "move files" tasks; reference artifact deletes original input, negative keeps it,
  so `files_absent` checks truly distinguish done from not done.

## 4. Checkers

| Group | Types |
|---|---|
| Markdown | `md_sections`, `md_phrases`, `md_min_chars`, `md_forbidden` |
| JSON | `json_keys`, `json_value`, `json_min_chars`, `json_contains`, `json_forbidden`, `json_list_len`, `json_list_field_min`, `json_no_overlap`, `json_dag` |
| CSV | `csv_columns`, `csv_row_count`, `csv_no_nulls`, `csv_lookup` |
| XLSX | `xlsx_sheet`, `xlsx_cell`, `xlsx_formula` |
| DOCX | `docx_headings`, `docx_text_contains`, `docx_min_chars` |
| PPTX | `pptx_slide_count`, `pptx_slide_bullets_min`, `pptx_text_contains` |
| Files | `files_exist`, `files_absent` |

`xlsx_formula` uses `openpyxl` with `data_only=False` to read formula strings, not treating cached values
as formulas; thus `B3=540` cannot masquerade as `=SUM(B2:B3)`. DOCX/PPTX are generated by `tools/work_ooxml.py`
using stdlib `zipfile` + `ElementTree` as minimal OOXML packages and parsed with `word/document.xml`,
`ppt/presentation.xml`, and each slide's `slide*.xml`; only heading levels, bullet structure, and text are verified,
**not** claiming pixel-level layout, font, or color fidelity.

## 5. Readings

Local machine 2026-11-23, Windows / Python 3.13 / openpyxl 3.1.5:

```text
python tools/work_bench.py -SelfTest
work-bench self-test: 182/182

python tools/work_bench.py -Run -Out target/agent-quality/work-bench-report.json
work-bench: 20 tasks / 81 checks / reference 81/81 / negative 20/20 / wall 0.428s

python tools/work_bench.py -Run -Repeat 2 -Out target/agent-quality/work-bench-repeat2.json
两次运行：reference 81/81、negative 20/20、repeat_all_ok=true，wall 0.552s
```

`-SelfTest`'s 182 items come from three parts: 1 suite structure check, 81 reference artifact checks,
20 negative detection checks, plus 4 structure invariants per task (20×4=80). Full self-test also re-verifies
`AT1/AT2` in `tools/selftest.ps1`.

`-Candidates <dir>` copies only **actually existing** `<task-id>/...` artifacts from the candidate directory; missing files
fail directly, no fallback to reference artifacts. A candidate cannot pass by "doing nothing". Full candidate artifact
readings 81/81; empty candidate directory only 0/5, `-Strict` returns 1.

Full repo self-test (`pwsh tools/selftest.ps1`) readings **681 passed / 0 failed / 0 skipped**,
where `AT1`/`AT2` are work-task assertions, `AU1`/`AU2` are PTC command-line error-reduction assertions.

## 6. One Command Run (PTC Error Reduction)

`testdata/work-bench/ptc-plan.json` compresses the original multiple manual commands into 4 steps:

1. preflight: Python/openpyxl;
2. `work_bench.py -SelfTest`, verify `182/182`;
3. `work_bench.py -Run`, verify report `metrics.failed=0`, reference 81/81, negative 20/20;
4. `work_bench.py -Run -Repeat 2`, verify `repeat_all_ok=true`.

```powershell
python tools/cmd_driver.py -Plan testdata/work-bench/ptc-plan.json -Out target/agent-quality/ptc-receipt.json
```

Measured:

```text
cmd-driver: 4/4 steps ok / quality-gates 13/13 / retries 0 / errors 0
            context 117B (local-detail 51172B) / wall 1.92s
```

This is not trading "fewer checks" for "fewer error reports": the 13 verifications include work-bench reference 81/81, negative 20/20, and repeat consistency; any single failure makes the driver exit 1. Full report and stdout/stderr stay in receipt, summary returns only 117B. `cmd_driver.py`'s own 34/34 self-tests cover missing executable, bad cwd, low disk, non-zero, timeout, verification failure, no blind retry, and dry-run.

## 7. Boundaries and Next Steps

**Proven**:

- 20 classes of work tasks execute repeatably locally, reference 81/81, negative 20/20;
- Documents (Markdown and native DOCX), JSON, CSV, native XLSX, native PPTX, file moves — six artifact classes all enter the same deterministic check suite;
- Two repeated runs consistent, no network, model, or external data dependency;
- Slice-recomputable with `-Task` / `-Category`, `-Out` outputs per-check details.

**Not proven**:

- Document semantic quality, factual truth, writing style — checks only cover explicit facts encoded in fixtures;
- Real enterprise data, real customer files, real email/calendar accounts;
- Multi-app long-horizon tasks at OfficeBench scale; currently 20 synthetic slices;
- Pixel-level layout, font, color, pagination, rendering fidelity of DOCX/PPTX: current checks only verify OOXML
  structure, heading levels, bullets, and text, not passing "can parse text" off as "layout correct"; also not verified
  by opening each artifact with Microsoft Office/LibreOffice.

**Extension directions**: cross-app workflows (spreadsheet→document→email), calendar and meeting invites, real attachment extraction,
more negative cases (missing fields, wrong formulas, missing citations, wrong dates, duplicate files), and wiring `-Candidates`
to actual agent artifact directories for regression.