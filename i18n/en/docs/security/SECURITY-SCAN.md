# SECURITY-SCAN: unified gate for static/dynamic/runtime scanning

> Positioning: one report answers "what security findings does this project have now, which scanners didn't run, and why".
> Not about installing 100 security tools; about making the existing engines, optional external tools, and gaps clear.
> Code: `tools/security_gate.py`; receipt: `security-gate/1`; audit: `tools/agent_audit.py`.

## 1. Why not a list of tool names

"Ran clippy" is not "did a security scan": lint, dependency CVEs, secrets, privacy content, unsafe,
fuzz, runtime MCP config are different evidence surfaces. `security_gate` fixes each adapter's
`status` to `pass / findings / unavailable / not_applicable / error / planned`,
then uses `findings` and `gaps` to give a single verdict. A missing required scanner is not "skipped", it's a
`gap`; `--allow-gaps` is off by default, so a required gap exits 1 directly.

## 2. Adapter matrix

| id | Category | Command/source | When applicable | Failure semantics |
|---|---|---|---|---|
| `secrets` | static | `scripts/secret_scan.py --root . --json` | Use the project copy if the project has that script, else trit's own engine | high, required |
| `privacy` | static | `scripts/privacy_scan.py --root . --json` | Same as above; only `new` judged high; baseline `details` not re-reported | high, required |
| `rust-deps` | deps | `cargo audit --json` | `Cargo.lock` exists | vulnerability high; unmaintained medium; unsound high |
| `rust-lint` | lint | `cargo clippy --workspace --all-targets --locked -- -D warnings` | `Cargo.toml` exists | medium, doesn't block high gate alone |
| `trit-unsafe` | static | `cargo run -q -p trit-unsafe -- scan --root . --strict` | `crates/trit-unsafe` exists | strict nonzero high |
| `semgrep` | static | `semgrep scan --config auto --json --quiet .` | Command exists | by `extra.severity` ERROR/WARNING/INFO |
| `bandit` | static | `bandit -r . -f json -q` | Python project + command exists | HIGH/MEDIUM/LOW |
| `trivy` | deps | `trivy fs --format json --scanners vuln,secret,misconfig --quiet .` | Command exists | CRITICAL/HIGH/... |
| `govulncheck` | deps | `govulncheck ./...` | `go.mod` + command exists | nonzero high |
| `npm-audit` | deps | `npm audit --json` | `package-lock.json` + npm | by npm severity |
| `cargo-fuzz` | dynamic | `cargo fuzz list` then each `cargo fuzz run <target> -- -runs=1000` | `fuzz/Cargo.toml` | no target = not_applicable; any target crash/timeout high; build failure = required gap |
| `mcp-audit` | runtime | `cargo run -q -p trit-procscan -- mcp <config> --timeout-ms 8000 --strict` | In-repo MCP config | nonzero high |
| `security.commands` | user-defined | argv list, timeout/severity/required configurable | User explicitly configures | by config; never goes through shell |

External tools are not auto-installed. CI only installs `cargo-audit` in `security gate (quick, fail-closed)`;
Semgrep/Trivy etc. are provided by the user or a separate job. Reason: the supply chain of security tools
is itself an attack surface; unaudited auto-install turns "scanning" into "expanding privileges".

## 3. Commands

```bash
python tools/security_gate.py --root . --mode quick --out target/agent-security/security-gate.json
python tools/security_gate.py --root . --mode all --fail-on critical,high
python tools/security_gate.py --root . --mode static --scanner rust-deps --scanner semgrep
python tools/security_gate.py --self-test
```

`quick` = secrets + privacy + dependency audit; `static` adds lint/unsafe/SAST;
`dynamic` runs fuzz targets; `runtime` runs MCP config health check; `all` enables everything.
`--list` only prints the plan and missing reasons, doesn't execute.

## 4. Receipt and one-shot audit

To enable by default in a project, write in `<root>/.agent/settings.json`:

```json
{"version": 1, "security": {"enabled": true, "mode": "quick",
  "fail_on": ["critical", "high"], "allow_gaps": false}}
```

User-level fields of the same name go to `%APPDATA%\trit\agent\settings.json` (POSIX
`$XDG_CONFIG_HOME/trit/agent/settings.json`); project settings override user settings; to temporarily change a mode use
`--security-mode static`, without editing files.

`agent_verify --security` calls the same gate before the run; the receipt only writes:

```json
"security": {"verdict": "pass", "exit": 0, "mode": "quick",
             "findings": 0, "blocking": 0, "gaps": 0,
             "report": "target/agent-security/security-gate.json",
             "sha256": "..."}
```

`python tools/agent_audit.py --root . --receipt full.json` gives a one-shot audit: the scan report pointed to by receipt
`security.report` is fetched automatically, and `security.sha256` in the receipt must
match the report file (mismatch = red). Can also explicitly `--scan target/agent-security/security-gate.json`
to override auto-discovery. Compact view, delta envelope, exit≠0, root mismatch, high-risk findings all go red;
audit originals are not deleted.

## 5. This round's measurements and fixes

- `security_gate --mode quick` first run on this repo found 2 high dependency vulnerabilities:
  `libsqlite3-sys 0.37.0` (RUSTSEC-2026-0459) and `rustix 1.1.5`
  (RUSTSEC-2026-0486).
- Upgraded `rusqlite` in `crates/trit-clean`, `crates/trit-orch` from `=0.39.0` to
  `=0.41.0` (`libsqlite3-sys 0.39.1`), and `rustix` to `1.1.6`;
  `cargo check -p trit-clean --locked` and
  `cargo check -p trit-orch --features tritdb-sql --locked` both pass.
- Reran `cargo audit --json`: **0 vulnerabilities**; 2 remaining medium
  unmaintained (`fxhash`, `rustls-pemfile`), don't block the high gate but stay in the report.
- `quick` rerun verdict=pass, findings=2 (both medium), gaps=0.

## 7. MCP / plugin review rules (don't treat the supply chain as a free lunch)

- Only integrate MCP/plugins with traceable origin: repo, publisher, version, command argv all writable into config;
  unknown packages are not auto-`install`ed, no `npx -y <unknown>` as default.
- MCP config only allows env var names, no key literals; `trit-procscan mcp <config> --strict`
  does stdio handshake and context-cost health check; failure/timeout accounted as a runtime gap.
- Findings from third-party plugins are not treated as this repo's conclusions directly: `security_gate` first normalizes
  severity and paths, then humans decide whether to add to `security.commands`.
- Same for the 100+ LSP registry: the registry is a candidate pool, `detect/plan` first checks what's on the machine,
  `install --apply` only runs allowlisted reviewed package-manager recipes; no full silent installation.

## 6. Boundaries (state clearly what isn't done)

- Semgrep/Trivy/CodeQL are not all built in as dependencies: they are optional adapters, run only if the command exists.
- Dynamic scanning only does bounded fuzz (1000 runs) on existing fuzz targets, not full libFuzzer long runs;
  long runs are in the `fuzz smoke` matrix of `.github/workflows/quality.yml`. With explicit `--mode dynamic`
  or `--mode all`, if the project has `fuzz/Cargo.toml` but `cargo-fuzz` is not installed, it records a **required gap**
  and fails-closed, not pretending "dynamic scan passed". Windows GNU toolchains may fail to build
  sanitizer targets, also recorded as gap; the real dynamic gate runs on Ubuntu CI/WSL.
- Runtime scanning only does MCP config stdio handshake/context cost, not application process ETW/kernel-level tracing;
  the latter needs admin privileges, and the `trit-procscan` README already states what it can't collect.
- **privacy scanning needs the git index** (`git ls-files`). A non-git tree records privacy as a
  **required gap** and fails-closed, not pretending pass; users can `git init`/`git add` first, or
  explicitly disable the `privacy` scanner in `.agent/settings.json`.
- "unknown" is never treated as pass: required scanner gaps, unparsed scanner output, and timeouts are all kept as
  gap or high finding.