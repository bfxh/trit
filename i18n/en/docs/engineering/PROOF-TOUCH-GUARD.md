# Generic Proof-Surface Touch Guard (Lean / Verus / Kani)

> Status: integrated into local pre-commit and CI `lean.yml` / `verus.yml` / `kani.yml`.
> Implementation in `scripts/proof_touch_guard.py`, segmented protection manifest in
> `.github/proof-touch-protected.txt`, shared developer allowlist in `.github/proof-developers.txt`.

## 1. Goal

The guard answers only one question: relative to the base commit, **was the proof surface touched**? It does not judge whether a proof change is good, nor replace Lean build/axiom audit/proof trio gates, or Verus/Kani verification report gates; it guarantees "untouched" has a verifiable receipt and "touched" leaves an append-only log and alert regardless of change quality, and blocks directly when unauthorized. The protected surface is split into `[common]` / `[lean]` / `[verus]` / `[kani]`, covering only proof bodies and proof gates themselves, not normal Rust implementation files.

## 2. Domains and Protected Surface

| Domain | Description |
|---|---|
| `lean` | `lean/**`, Lean scope/gap/spec manifests, Lean gate scripts and mutant/baseline JSON, `lean.yml`, etc. |
| `verus` | `verus/**`, `scripts/check_k3_impl.py`, `verus.yml`, shared report gate |
| `kani` | `crates/trit-core/kani/**`, `crates/trit-ops/kani/**`, `crates/trit-ir/kani/**`, `kani.yml`, shared report gate |
| `common` | Guard script itself, protection manifest, allowlist, all three proof workflows, shared `scripts/verify*.py` / report gate / skip allowlist for Verus/Kani |

- Verifying a domain uses [common] + that domain; `--domain all` (default) verifies all three proof surfaces at once.
- All three workflows live in `[common]`: if any proof CI entry is changed, the guard run by the other unchanged workflows still sees and blocks it, avoiding blindness from "change one domain workflow to delete the guard step".
- Each domain must be non-empty and include core anchors (`lean/**`, `verus/**`, `crates/trit-core/kani/**`), and common + that domain must cover the three self paths guard script/manifest/allowlist, otherwise fail-closed (hard-checked by `load_manifest` in `scripts/proof_touch_guard.py`).
- Manifest grammar: `[section]` sections; git-style glob (`**` crosses directories, `*` does not cross `/`, `?` single char); `#` starts a comment; every pattern must hit at least one tracked file (`scripts/proof_touch_guard.py --verify` checks dead entries).

## 3. Verdicts

| Verdict | Exit code | Meaning |
|---|---|---|
| `UNTOUCHED` | 0 | This domain's protected surface matches base byte-for-byte/by pattern; writes untouched receipt |
| `DEVELOPER_AUTHORIZED_TOUCH` | 0 | Allowlisted developer + explicit reason; still logs, writes alert and warning |
| `UNAUTHORIZED_TOUCH` | 1 | Changes but missing developer identity or reason; stderr/GitHub annotation/step summary turns red |
| fail-closed | 2 | Manifest unreadable/missing section/missing anchor/does not cover guard itself, identity unavailable, corrupt log, or other undecidable cases |

`--verify` checks manifest dead entries and whether each domain covers itself; both it and `--self-test` run first in CI. The default base locally/CI is `origin/main`'s merge-base; `--staged` looks only at the index (pre-commit usage).

## 4. Audit Log and Alerts

- Every verdict appends to `<git-common-dir>/proof-touch-audit.jsonl` (`--log` overrides), each record containing `seq`, `ts`, `verdict`, `domain`, `actor`, `base`, `head`, `changed`, `surface_digest_*`, and hash chain `prev_hash`/`payload_hash`/`entry_hash`; a side `.head` anchor records entry count and tail hash.
- Before appending, the whole chain and head anchor are verified; if the log is tampered with, truncated, or the head anchor disagrees, appending is refused and fails closed; `--verify-log PATH` can verify independently. `kind` is `proof-touch-receipt`.
- On touch, also writes `<log>.alert.json` (`--alert-file` overrides, `kind` is `proof-touch-alert`); under GitHub Actions outputs `::notice::` / `::warning::` / `::error::` and automatically appends `GITHUB_STEP_SUMMARY`. All three workflows upload logs, head anchor, and alert artifact with `if: always()` at the end (30-day retention).

## 5. Developer Exception

Allowlisted identity (login or email in `.github/proof-developers.txt`) and explicit reason are both mandatory:

- Local: `python -X utf8 scripts/proof_touch_guard.py --domain all --base origin/main --developer-reason "更新证明"` (or env var `PROOF_TOUCH_DEV_REASON`, compatible with old name `LEAN_TOUCH_DEV_REASON`).
- CI: PR author is on the allowlist and the PR has the `proof-touch-approved` label (compatible with old label `lean-touch-approved`), the workflow converts the label into `PROOF_TOUCH_DEV_REASON`; actor is the PR author (otherwise `github.actor`).
- A non-allowlisted identity is still `UNAUTHORIZED_TOUCH` even with a reason; an allowlisted identity without a reason is also treated as unauthorized. Authorized touch is recorded as `DEVELOPER_AUTHORIZED_TOUCH` rather than `UNTOUCHED`, and alert and log are still written.

## 6. Integration Points and Local Commands

- CI: `.github/workflows/lean.yml` runs `--domain lean`, `verus.yml` runs `--domain verus`, `kani.yml` runs `--domain kani`; each runs `--self-test`, `--verify`, and the main check after checkout. PRs fetch base SHA then use `--base FETCH_HEAD`, pushes use `--base HEAD`.
- Local: pre-commit installed by `scripts/hooks.py install` calls `scripts/proof_touch_guard.py --base HEAD --staged --quiet-clean` (default `--domain all`) before shared-tree/main checks; a manifest without the guard fails closed.
- Common commands: `python -X utf8 scripts/proof_touch_guard.py --self-test`, `--verify`, `--domain verus --base origin/main`, `--verify-log <path>`. Mutant registration in `scripts/mutants/scripts__proof_touch_guard.py.json`; run the mutation gate with `python -X utf8 scripts/mutation_check.py --pkg scripts/proof_touch_guard.py`.
- Compatible env vars: `PROOF_TOUCH_ACTOR` / `PROOF_TOUCH_ACTOR_EMAIL` / `PROOF_TOUCH_DEV_REASON` / `PROOF_TOUCH_BASE` / `PROOF_TOUCH_LOG` / `PROOF_TOUCH_ALERT_FILE`; old `LEAN_TOUCH_*` are still read.

## 7. Honest Boundaries

The guard records/alerts and lets CI and local pre-commit block unauthorized touches, but it is not a kernel sandbox: a repository admin who fully controls the worktree and CI can bypass in-repo checks; strong adversarial guarantees rely on branch protection and required checks. It also does not stop a developer from authorizing proof changes per §5; its value is making every touch visible, traceable, and impossible to silently disguise as untouched.