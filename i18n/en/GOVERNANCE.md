# Governance

## Model: BDFL

This project uses the **BDFL (Benevolent Dictator For Life)** model: the technical direction is locked down, and final decision authority is retained institutionally.

- **BDFL**: [@bfxh](https://github.com/bfxh)
- Final technical direction, architecture changes, releases, and code review authority belong to the BDFL.
- Contributors may be delegated routine small fixes (docs, tests, clear bug fixes); CI must still pass before merging, and critical paths still require review from the CODEOWNERS-designated owner.
- Architecture changes (public API, module boundaries, dependencies, release process, governance files themselves) require explicit written approval from the BDFL in an issue/PR first; "CI is green" does not replace design approval.
- Releases, rollbacks, and yanks may only be approved and executed by the BDFL; nobody may tag or publish crates/binaries on their own.
- How security issues are handled and disclosed is decided by the BDFL.

## Decisions and Disagreements

1. **Small changes**: explain motivation and impact in the issue/PR; merge once CI is green and review passes.
2. **Architecture/contract changes**: write a proposal first (problem, design, alternatives, migration and rollback), implement only after the BDFL explicitly agrees.
3. **Disagreements**: the BDFL retains final decision authority; technical reasoning must be recorded in the PR/issue for future review.
4. Changes to this document require BDFL approval.

## Versions and Releases

- Versions use the `major.minor.patch` form; the project is currently in the **0.x** phase, so minor releases may include breaking changes.
- When to start major versioning (1.0 and later) is decided by the BDFL once the project is mature enough; there is no rush to 1.0 during 0.x.
- Release process: update workspace versions and CHANGELOG → run all gates (fmt/clippy/test/rustdoc/wasm/mutation) → tag → trigger Release → publish to crates.io when needed.
- Releases must be executed or explicitly authorized in writing by the BDFL; rollbacks and yanks are likewise decided by the BDFL.

## Review and CODEOWNERS

- `.github/CODEOWNERS` assigns source, build, CI, scripts, fuzz, Actions, and governance files to the BDFL.
- Changes to critical paths require an approving review from the BDFL before merging; whether branch protection enforces "require code owner reviews" is decided by the BDFL in repository settings.
- Non-critical paths (examples, ordinary docs) may be merged by contributors, but still require CI.

## Succession

The BDFL may designate a successor or temporary proxy in writing; until then, final authority belongs solely to the BDFL.