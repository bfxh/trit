# Cross-language port contract

`other-languages/<lang>/` holds one language implementation (Lean formal semantics in `interop/lean/`). The directory must have
`README.md` and `port.json`; `port.json` is the single source of truth for coverage status, the README table is generated from it.

To add a language, only add the directory + `port.json` + conformance job, no gate script changes. The gate runs in default CI's `docs-gates`,
`conformance.yml` runs the language's real tests.

## port.json

```json
{
  "schema": 1,
  "language": "Go",
  "path": "other-languages/go",
  "kind": "port",
  "role": "K3/KGate/pack5 参考实现",
  "scope": "K3 语义、KGate、pack5",
  "ci_job": "go",
  "conformance": "cd other-languages/go && go test ./...",
  "surfaces": {
    "k3": {"status": "complete", "covered": 21},
    "pack5": {"status": "complete", "covered": 657},
    "belnap4": {"status": "out_of_scope", "covered": 0, "reason": "不实现"}
  }
}
```

The above is an excerpt; actual `surfaces` must list all vector files.

- Keys of `surfaces` must exactly match filenames in `interop/vectors/*.json`; after adding a vector file,
  all language manifests immediately turn red until every language explicitly registers coverage or `out_of_scope`.
- `complete`: `covered == 该文件向量总数`, no `skipped` allowed.
- `partial`: must list `skipped` vector ids one by one, and `covered == total - len(skipped)`;
  `gap` states the nature of the gap. Just writing "partially done" doesn't count.
- `out_of_scope`: `covered == 0`, must write `reason`.
- `kind` is only `port` and `kernel-bench`. `kernel-bench` is a single-point kernel benchmark, not an interop port,
  all `surfaces` must be `out_of_scope`.
- `ci_job` must find a same-named job in `.github/workflows/conformance.yml`; that job runs
  the command in `conformance`.

## Gate

```sh
python3 scripts/other_languages_gate.py            # 检查
python3 scripts/other_languages_gate.py --write    # 由 port.json 重写两张 README 表
python3 scripts/other_languages_gate.py --self-test
```

Red items: directory missing `port.json` / missing README; `surfaces` inconsistent with golden vector files; coverage count
mismatches vector count or `skipped`; `skipped` contains nonexistent id; `ci_job` doesn't exist; generated README table stale.

## Adding a new language

1. Create `other-languages/<lang>/README.md`: scope, non-goals, how to run, correspondence to spec.
2. Write `port.json`: take a stance on every vector file; not done → `out_of_scope`, half done → `partial`
   with `skipped` listed item by item. Only want to verify a local kernel → `kind: "kernel-bench"`.
3. Add a job in `.github/workflows/conformance.yml` (name into `ci_job`), run real vectors or
   output JSONL to `interop/runner --bridge`.
4. After `python3 scripts/other_languages_gate.py --write`, rerun check and self-test.