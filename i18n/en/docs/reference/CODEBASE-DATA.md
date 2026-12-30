# Large codebase data: splitting, quality gates, and context (2026-11-23)

> Plan and criteria. Large codebases (monorepos / full-stack repos) are not "one trajectory",
> and can't be processed only as JSONL rows; split by repo → file → dependency graph → test unit.

## 0. Conclusions

- **Context comes from retrieval, not stuffing the whole repo into the prompt**: RepoCoder (arXiv:2303.12570) uses similarity retrieval + iterative generation,
  significantly outperforming current-file-only on repo-level completion; our data pipeline should also store "retrieved context" and "dependency edges".
- **Quality gates have two levels**:
  - File level: language, size, generated files, license, duplicates, code quality rules (existing);
  - Repo level: parseable/compilable/testable (if it can run, give executable evidence), whether dependencies are closed, whether tests cover the change.
- **Executable verification first**: SWE-bench (arXiv:2310.06770) uses real repos + issues + tests;
  we keep the "verifier + evidence" hard gate; repo-level evidence is the test command and output hash.
- **License and attribution**: The Stack v2 (arXiv:2402.19173) provides SWHID and license filtering; StarCoder (arXiv:2305.06161)
  does PII and attribution tracking; our data cards record source/license/commit.

## 1. Repo scan (RepoUnit)

One `RepoUnit` per file:

```json
{
  "repo": "bfxh/trit",
  "commit": "....",
  "path": "crates/trit-learn/src/manifest.rs",
  "lang": "rust",
  "bytes": 5231,
  "imports": ["trit_core::fingerprint", "trit_learn::json"],
  "generated": false,
  "license": "MIT OR Apache-2.0",
  "tests": ["crates/trit-learn/tests/manifest.rs"]
}
```

Rules:

- Language uses the same feature set + extensions as `code_langs`;
- `generated` uses markers from the code quality rules;
- `imports` parsed per language (`use`/`import`/`require`/`#include`); if unparseable leave empty and mark `imports_unknown`;
- `tests` matched by path/naming conventions (`tests/`, `*_test.*`, `*.test.ts`).

## 2. Splitting and sampling

- **Units**: file → function/class (optional) → directory; keep the import closure and test files.
- **Layered sampling**: bucket by language, directory, file size; downweight giant and generated files; cap per repo.
- **Dedup**: file-level MinHash/SimHash; cross-fork duplicates; keep only one copy of identical content under different paths.
- **Context budget**: retrieval (BM25/embedding) + dependency closure, truncated by token; record the hash of the context actually fed in.

## 3. Quality gates (repo level)

| Gate | Criterion | On failure |
|---|---|---|
| `repo_schema` | repo/commit/path/lang nonempty | reject |
| `license` | Has a license or explicitly allowed | defer/reject (configurable) |
| `generated` | Auto-generated marker | reject |
| `dup` | File content fingerprint duplicated | reject |
| `imports` | Dependencies resolvable or explicitly marked unknown | defer |
| `build` | Optional: compiles/tests pass | reject/defer |
| `tests` | Optional: changes have corresponding tests | defer |

## 4. Context and evaluation

- **Retrieval**: BM25 + dependency edges; following RepoCoder's iterative retrieval idea: retrieve, generate, retrieve again.
- **Evaluation**: RepoEval/RepoBench completion metrics + SWE-bench-style end-to-end resolution rate; also report retrieval hit rate and context tokens.
- **Negative results**: dependencies not retrieved, tests that won't run, missing licenses must all be recorded, never silently dropped.

## 5. Landing points in `trit-data`

- Add a `repo` mode (`--repo <dir>`): scan a repo to produce `RepoUnit` JSONL, then go through the existing gate/dedup/mixing;
- Data cards add `repo` stats: language distribution, file size, generated files, license, dependency parse rate;
- The existing `--jsonl <dir>` only handles trajectory JSONL; `repo` mode handles source trees; both share quality gates and reports.

## 6. Implementation order

- **R0 (next step)**: `repo` scan + RepoUnit + file-level quality gates + data card;
- **R1**: import parsing + dependency closure + test matching;
- **R2**: retrieval context building + RepoEval-style evaluation + dedup (MinHash).

## 7. Boundaries

- Don't treat a whole repo as one sample; don't omit license/source;
- Build/test are optional gates (the environment may lack them), but once claiming "executable", give the command and output hash;
- Generated files, vendored code, third-party copies are excluded by default unless explicitly requested.