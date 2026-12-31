# CLI concurrent write lock

Status: **implemented**. `trit-wspace` write commands take an advisory lock file on `--out` / `--log` paths before dispatch,
preventing multiple processes from reading-modifying-writing the same artifact and overwriting each other (lost update). `atomic_write`
still handles "no half writes"; the two have different jobs.

## 1. Lock protocol

- The lock file is `<target>.lock` (same directory as target), opened read+write, then locked with
  [`File::try_lock`](../../crates/trit-wspace/src/cli/lock.rs) (stable since Rust 1.89) using
  OS locks: `LockFileEx` on Windows, `flock` on POSIX. The lock follows the **open handle**;
  whether the process exits or is killed, the kernel releases it, with no timer needed to judge whether the holder is alive.
- Contents: `pid=<pid>\nunix_ms=<millis>\n`, written once after acquiring the lock; diagnostics only, not used for mutual exclusion.
- Acquisition order is lexicographic by path, so multiple locks (`--out` + `--log`) cannot deadlock each other.
- Default wait 2 seconds (adjustable via `TRIT_LOCK_WAIT_MS` env var), retry every 50 ms; timeout reports
  `FAIL ... 被另一个进程锁定（pid=...）：等待 N ms 超时`, writes no output.
  On Windows an exclusive lock blocks other handles from reading the file; when the record can't be read, truthfully report
  `（持有者未知）`, do not guess the holder.
- `Drop` only `unlock`s, **does not delete the lock file**: deleting and recreating opens a window between "open" and "lock" where
  two writers each lock different inodes and mutual exclusion fails. The leftover `.lock` is an empty rendezvous point,
  not a residual lock.
- Relative paths are normalized via `std::path::absolute` first, avoiding `a.wsp` and `./a.wsp` locking different files.

## 2. Coverage

`cli::run` scans `--out` / `--log` before command dispatch and acquires locks covering the whole read-modify-write cycle:

- Single-artifact outputs: `patch`, `apply-candidate`, `rebase`, `transplant`, `dare-drop`,
  `repair`, `merge`, `task-*`, `unpack-artifact`, `join-artifact`, etc.;
- Directory outputs: `split-artifact` / `shard` etc. lock `<dir>.lock` (parent directory), so concurrent writes to the same directory are serialized too;
- Audit log: `--log` is locked too, avoiding interleaved appends to the same JSONL from two processes.

Read-only commands without `--out` / `--log` take no lock; reads are not blocked (advisory locks don't block reads).

## 3. Real readings

Retested on Windows (10.0.28000) on 2026-12-02 after switching to OS locks, artifact is an `arch 3 2` wsp1 (`out.wsp` 91 bytes):

- 5 concurrent `patch` writes to the same `--out`: **5/5 succeed** (the lock serializes them), `out.wsp` exists and
  `read` parses it, 5 `--log` files each have 1 entry. The 6 `.lock` files for `--out`/`--log` remain in place,
  but are all released—**"no residue" is no longer the criterion**; the criterion is "another process can acquire an exclusive lock".
- With an external process holding the lock (Python `msvcrt.locking` holding `out.wsp.lock`), `patch` with
  `TRIT_LOCK_WAIT_MS=100`: `exit=1`, 117 ms, `out.wsp` not written,
  stderr: `FAIL ... 被另一个进程锁定（持有者未知）：等待 100 ms 超时（锁文件 ...）`.
- Same `patch` after releasing the handle: `exit=0`, `out.wsp` 91 bytes.
- Regression: `cargo test -p trit-wspace --test lock` **5/5**. In particular
  `live_lock_is_not_stolen_by_age` pushes the lock file mtime to 1200 s (past the old 10-minute
  stale threshold) then holds the lock and writes—the new implementation still blocks (the old one would delete the lock and let two writers
  read-modify-write the same artifact simultaneously); `aged_lock_without_holder_is_acquirable` shows an old lock with no holder
  is directly acquirable with no reclamation step needed.

## 4. Boundaries (unproven section)

- **advisory**: only constrains writes going through CLI `run`; library calls, mmap, or external editors writing files directly
  are not blocked.
- MCP tools are not wired to the lock: MCP is single-process multi-session, the write path still only has `atomic_write`, concurrent sessions
  writing the same artifact have no such lock.
- On cross-host / NFS / some network filesystems, `flock` mutual exclusion is not guaranteed (on Windows SMB,
  `LockFileEx` is enforced by the server).
- On Windows, while the lock is held, the holder record can't be read; timeout errors can only say "holder unknown"; after a crash
  the kernel has released the lock and reading the same file shows the previous holder's pid.
- `.lock` files are not deleted, so they show up in artifact directories. When written into a git-tracked directory they are untracked
  noise (do not casually add same-name rules like `Cargo.lock` to `.gitignore`).
- `std::path::absolute` does not resolve `..` / symlinks; alias paths to the same inode may still lock different files.