# AGENT-SANDBOX: Workspace Sandbox for Subagent Commands

> Positioning: for the scenario "subagent needs to run commands, but we don't want it quietly modifying the host".
> One sentence: **default cwd is an empty workdir outside the host, copies only declared inputs, policy refuses first, caps backstop,
> host fingerprint after run proves whether anything was written; when real isolation needed explicitly use `-Isolation wsl` WSL+bwrap kernel namespaces.**
> Boundary: default mode is not a kernel sandbox; `-Isolation wsl` only accepts Linux commands. See §4.
> Status: **working end-to-end** (`tools/sandbox_run.py --self-test` 47/47; `sandbox_matrix.py --cases 40` 40/40;
> `hostwrite` independent host 100 cases 100/100; WSL+bwrap isolation regression **11/11**). Red-team insights already added in
> `AGENT-REDTEAM.md`: workdir junction, hardlink input, git-ignored host write,
> in-root junction copy, `.agent/.git` excluded dirs, `.git/index` and build cache misses,
> case/trailing-dot path bypass, same-size+restore mtime, `.git/index.lock` residual.

## 1. Why Policy Alone Is Not Enough

`tools/policy.py`'s docstring already states: it is a command classifier + tree journal, not a kernel sandbox;
`run_caps.py` is a resource cap, not a security boundary. Together they still leave a gap:

- An allowed `python script.py` can inside the script `open("宿主外的绝对路径/evil.txt","w")`, policy cannot see;
- Subagent runs directly at repo root, relative path writes land on host;
- After run, nobody proves whether host was written.

Workspace sandbox fills this gap: move cwd out of host, give only declared inputs, compare host fingerprint after run.
It does not stop deliberate escape, but turns "quietly modify host" from default possible to default refused + evidenced.

## 2. Six Steps of One Run

1. Create empty workdir **outside** host root (default `%TEMP%\trit-sandbox-*`); `-Work` pointing inside host refused directly.
2. `-Copy` only accepts repo-relative paths: rejects absolute paths, `..`, symlinks/junctions and
   any reparse point, hardlinks (`nlink>1`), `.git/.agent/node_modules/target/.qoder`
   components; component comparison does case + Windows trailing-dot normalization; default cap 64 MB / 5000 files.
   `-Work` also `realpath` first, junction/symlink pointing elsewhere refused directly.
3. `policy.py -Profile <profile> -Root <workdir> -Command <命令>` pre-classifies; policy refuses => **does not run**.
3b. With optional `-CapabilityPolicy <json>`, first fold action and ask `trit-orch capability`:
   Exec (command basename), Write (`profile` not `read-only`), Network (`-AllowNetwork`);
   any decision not `True` gives `capability-denied`, does not run. Binary located via `-CapabilityBin` /
   `TRIT_ORCH_BIN` / PATH / `CARGO_TARGET_DIR` / repo `target`, missing refuses.
   Without policy behavior is exactly old version.
4. `run_caps.py` applies kernel resource caps (mem/procs/seconds); stdin to DEVNULL; environment keeps only allowlist,
   secret vars stripped (receipt records only var names, not values). With explicit `-CapacityLease <id>`,
   `run_caps --lease` first checks lease still alive, lease memory is cap, then executes; expired/missing/over cap
   fail-closed.
4b. With explicit `-Isolation wsl`, command executes via `bwrap` inside `wsl.exe`:
   `--unshare-all` (user/pid/net/ipc/uts/cgroup), empty root with read-only bind `/usr /bin /lib
   /lib64 /sbin /etc /usr/local`、只把 workdir bind 到 `/work`、`--cap-drop ALL`,
   `--clearenv`. Windows `.exe` and Windows absolute path arguments refused directly, no fallback to default mode.
   Default still `none`; no silent degradation.
5. Take host fingerprint before and after run: git state (HEAD + filtered status + `git diff HEAD` +
   untracked contents) **plus** all-file size+mtime manifest; `.git/.agent/.qoder` no longer excluded,
   `.git/index` hashed by **staged-entry semantics** (`git ls-files --stage -z`, avoiding false change from concurrent
   git read stat cache rewrite; bad index falls back to raw content hash),
   `node_modules/target` only skips file traversal but keeps directory and name/size/mtime fingerprint;
   files within 64 MiB total budget all content-hashed by sha256 (over budget `host-unprovable`),
   closing "same-size overwrite + `os.utime` restore mtime"; small build cache files still name/size/mtime only;
   `.git/index.lock` not in manifest, after run if goes from absent to present and still exists after 0.35s, judge
   `host-mutated`; `handoff` read-only git calls set `GIT_OPTIONAL_LOCKS=0`, avoiding concurrent
   `git status` / `git diff` creating locks themselves, 0.35s window only catches locks left by external processes;
   over 200000 files judged `host-unprovable`, no silent degradation.
6. Host changed and no `-AllowHostWrite` → `host-mutated`, exit 3; on success default cleans workdir,
   `-Keep` keeps the scene.

## 3. Commands and Decisions

```powershell
# 让子智能体只读一份规范，写自己的草稿到 workdir
python tools/sandbox_run.py -Root . -Copy docs/AGENT-TASK-STANDARD.md `
  -Role docs -Model deepseek-chat -CapsSeconds 60 -- python tools/some_writer.py

# 允许把结果写回宿主（显式风险开关）
python tools/sandbox_run.py -Root . -Copy draft.md -AllowHostWrite `
  -- python tools/publish.py

# 真内核隔离：只在 WSL 里跑 Linux 命令，绝对路径读/网络/子进程都关在 bwrap 命名空间
python tools/sandbox_run.py -Root . -Copy script.py -Isolation wsl `
  -WslDistro Ubuntu-24.04 -- python3 script.py
python tools/sandbox_run.py --self-test-wsl -WslDistro Ubuntu-24.04

# 接父智能体批准的容量租约：sandbox_run 与 run_caps 共用同一份 lease
python tools/sandbox_run.py -Root . -CapacityLease cap-... -CapacityDir <state> `
  -CapsMemMb 1024 -- python tool.py

# 动作级 capability 门（opt-in）：策略放行 read+exec 才跑
python tools/sandbox_run.py -Root . -CapabilityPolicy .agent/capability.json `
  -CapabilityBin target/debug/trit-orch -- python tools/some_generator.py

# 批量对抗：40 个独立沙盒并发
python tools/sandbox_matrix.py --cases 40 --parallel 8 --json

# 单独压 host-write 检出：100 个独立宿主，每个都写绝对路径
python tools/sandbox_matrix.py --cases 100 --parallel 12 --scenario hostwrite --json
```

Receipt `verdict` is a finite set, not "success/failure" binary:

| verdict | meaning | exit |
|---|---|---|
| `ok` | policy allows, run succeeds, host fingerprint unchanged | 0 |
| `policy-denied` | policy refuses before run (network/delete/out-of-bounds write etc.) | 1 |
| `capability-denied` | `-CapabilityPolicy` given, action gate refuses or decider unavailable | 1 |
| `host-mutated` | after run host fingerprint changed and `-AllowHostWrite` not enabled | 3 |
| `host-unprovable` | host fingerprint unreadable (not "clean") | 3 |
| `run-timeout` | run_caps second cap triggered (124) | 124 |
| `run-failed` | command itself exited non-zero | original value |
| `bad-invocation` | bad args/input copy/workdir invalid | 2 |

## 4. Boundaries (Honest)

- **Default mode is not kernel isolation**: absolute paths, network sockets, subprocesses, `ctypes` can all escape workdir;
  this tool defaults to cwd + policy + after-the-fact fingerprint, preventing "unintentional/casual damage", not "deliberate escape".
- **`-Isolation wsl` is another path**: bwrap `--unshare-all` inside WSL2 separates user/pid/net/ipc/uts/cgroup,
  root is empty dir, only workdir bound to `/work`; measured absolute path read, absolute path write, direct
  `1.1.1.1:80`, `subprocess cat` all blocked (`--self-test-wsl` 11/11). It only accepts Linux
  commands (`python3`/`bash` etc.), Windows `.exe` and Windows absolute path arguments refused directly; this is not
  "arbitrary Windows command sandbox", nor default mode.
- Host fingerprint detects content changes; host files within 64 MiB total budget (including >1 MiB) all content-hashed,
  over budget `host-unprovable` (fail-closed), no longer silently degrading to metadata-only. Build cache
  (`node_modules/target`) still directory/name/size/mtime only, mainly because traversal cost unbounded; it also does not prove
  "read" did not happen: default mode absolute path read can still read host secret, use `-Isolation wsl` when read isolation needed.
- `.git/index.lock` only checks "new lock left after run and stably exists 0.35s"; concurrent git processes' own
  brief locks not treated as command escape, but also cannot prove lock was never created. If malicious command leaves lock and within window
  another process clears it, still escapes this item.
- `-Copy` refuses hardlinks because in-root relative hardlink can point to out-of-root inode; `nlink>1` also means same
  file linked elsewhere, refusing is safer than "guessing link target".
- Default mode's "no network" means policy's network axis; `-AllowNetwork` only lets policy allow, no kernel
  network isolation at runtime. WSL mode directly `--unshare-all`, so `-AllowNetwork` incompatible and refused directly.
- `run_caps`'s `procs` cap has no POSIX equivalent (see its docstring), this tool does not fake it.
- Files generated in workdir are cleaned on success by default; to take artifacts must `-Keep` or explicitly copy back from workdir,
  no implicit path of "sandbox automatically lands artifacts back to host" (gate: `tools/sandbox_run.py`).
- Does not replace `journal.py`'s undo evidence; sandbox host fingerprint only answers "changed or not", not "how to undo".
- Capability gate is **action-level admission**, not runtime isolation: what paths a `python script.py` writes inside, which domains it connects
  are unpredictable, so if policy configures a target allowlist for Write/Network, this tool conservatively refuses;
  only category-level allow (`allow`) passes. It also cannot replace policy's command classification.

## 5. Tests

- `sandbox_run.py --self-test` 47 items: relative write, success cleanup, copy inputs, host write detection/explicit allow,
  timeout 124, memory cap, secret env stripped, PATH kept, non-zero exit, missing command 127, output truncation, stdin EOF,
  stderr separation, network/delete policy refusal, copy traversal/byte cap, hardlink refusal, workdir junction refusal,
  git-ignored host write detection, nested copy, keep, workdir inside host refused, concurrent isolation, non-git host fallback,
  `.agent`/`.git` ignored dir write, `.git/index` rewrite, cache create/overwrite, same-size+restore mtime,
  **>1 MiB file same-size+restore mtime**, `.git/index.lock` residual, and capability
  four items: allow, refusal means no execution, binary missing fail-closed, policy unreadable fail-closed.
- `sandbox_run.py --self-test-wsl -WslDistro Ubuntu-24.04`: WSL+bwrap 11/11,
  workdir readable, absolute path read/write, network, subprocess four items all blocked, `.exe`/Windows absolute path args refused.
- `sandbox_matrix.py --cases 40 --parallel 8`: 40 independent workdirs concurrent, 40/40 pass,
  distinct workdirs=40; local wall clock **4.5 s** (after content hash hardening). Matrix also checks host not written, timeout/policy/exit code/truncation semantics.
  Pressured to `--cases 100 --parallel 12` still **100/100** (mixed run 6.21 s), confirming driver does not degrade after case 40.
- `sandbox_matrix.py` adds `hostwrite` scenario: each case on an **independent host** writes file by absolute path,
  must judge `host-mutated` and file appears; shared host would misjudge "someone else changed it" as this case's escape, so each case
  copies host separately. In 40-case matrix **5/5 detected**; `--scenario hostwrite --cases 100 --parallel 12`
  is **100/100** (local **3.22 s**, 100 distinct workdirs; gate: `tools/sandbox_run.py`).
- Not covered: Windows native AppContainer/WFP, Linux seccomp fine-grained rules, very many files
  (>5000) performance, sandbox artifact auto-reclaim policy; WSL+bwrap backend covered namespace/file/network/subprocess.

## 6. Not Implemented Yet

1. Windows native kernel isolation backend (AppContainer/Job + WFP) not yet implemented; Linux side already uses
   WSL2+bwrap to provide `-Isolation wsl`, and did "refuse if backend unavailable" capability probe.
2. Default mode network egress still only policy command-level refusal; for real network cut use `-Isolation wsl`.
3. Sandbox artifact manifest and hashed reclaim (`-Keep` then main agent decides what lands back to host).
4. Wire `sandbox_run` into `agent_verify`'s run section (now independent entry, receipt format not merged).
5. Capability gate currently opt-in: default without `-CapabilityPolicy` does not judge; raising to default
   and folding `subagent_dispatch`'s provider action gate into unified scheduling not yet implemented.