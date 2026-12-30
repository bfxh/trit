## What this PR does

<!-- One paragraph on motivation and scope of change; list new/changed public API and CLI behavior. -->

## Criteria (reproducible)

<!-- Give commands and readings; performance changes must show before/after comparison. -->

## Gates

- [ ] `cargo fmt --all -- --check`
- [ ] `cargo clippy --workspace --all-targets -- -D warnings`
- [ ] `cargo test --workspace`
- [ ] MSRV 1.101 builds (CI `MSRV (1.101)` job)
- [ ] Mutation gate: registered entry for the changed surface, `python scripts/mutation_check.py --pkg <改动面>` all green
- [ ] Gate script self-tests: `snapshot` / `deps plan` / `vendor` / `mutation gate`
- [ ] `python scripts/secret_scan.py` (synthetic fixtures use `secret-scan: allow` explicit exemption)
- [ ] base is `main`; for stacked PRs, use `python scripts/gitflow.py stack` to confirm chain shape (CI filtered by base gets zero checks)

## Risk and rollback

<!-- Does default behavior change; rollback method (revert this PR / specific commit). -->