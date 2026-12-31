# Training watchdog (parts-guard)

Solves three kinds of incidents: **not knowing it finished**, **hanging and not releasing the GPU**, **needing to resume after crash/reboot**.

## Usage

```bash
# 托管（训练命令放在 -- 之后；必须带 --state 才能断点续跑）
scripts/train_guarded.sh E:/runs/exp1 -- \
  parts-train --data ... --state E:/runs/exp1 --steps 60000 ...
```

Conventions:
- Log `E:/runs/exp1/train.log`: the watchdog uses it for heartbeat (default: no update for **30 minutes** = hung);
- Status `E:/runs/exp1/status.json`: `RUN / DONE / STALL / STALL_STOP / RESTART / FAILED`;
- On finish/hang it **rings the bell** and tries to pop a system notification (`msg`); once the process is stopped the GPU is released immediately.

## Behavior table

| Event | Action | Status |
|---|---|---|
| Training ends normally | Stop, ring, write status | `DONE` |
| Log not updated for 30 minutes | **Kill process**, ring | `STALL_STOP` (no retry) / `RESTART` (with retries) |
| Training crashes (non-zero exit) | Restart same command per `--retries` (with `--state`, resumes automatically) | `RESTART` → `DONE` / `FAILED` |
| Machine reboot | Watchdog itself does not persist; **after reboot rerun the same `train_guarded.sh` to continue from the checkpoint** | — |

## agent-first (quiet by default)

Bell/popup is **off** by default (enable with `--notify`). Default behavior only writes two files:
`status.json` and `RUNS.md`. Reason: this is instrumentation for **agents**, not an alarm clock for the person at the machine.

## The agent's own wait: `parts-guard wait`

```bash
parts-guard wait --status <run>/status.json --timeout-sec 3600
# 退出码：0=DONE  1=FAILED/STALL_STOP/DISK_LOW  3=超时
```

An agent can synchronously wait for the terminal state in one call before acting, with no need for the user to relay "looks like it finished".

## Agent-visible (key)

Besides ringing the bell **for the person at the machine**, the watchdog appends every status change to
`D:/KF/_handoff/RUNS.md` (`--registry`). The first line of `NOW.md` requires "read RUNS.md before starting" —
so across sessions/agents, **the fact that training finished won't stay only in logs**.

```
- 06:09:53 `gt3` **RUN** pid=5920
- 06:10:03 `gt3` **DONE** 训练结束
```

## Disk precheck (`--disk-min-gb`, default 5)

Before start, check free space on the disk holding the status directory; recheck every 30 seconds while running:
below the floor → **kill process**, write `DISK_LOW`, ring. Reason: when disk is full Blender/training can
"rc=0 but outputs are 0 bytes", and silent failure is more dangerous than an error (actually hit 2026-10-31: E: full,
48 render scenes failed silently).

## Parameters

`--stall-sec` (default 900), `--poll-sec` (5), `--retries` (0),
`--status <json>`, `--log <path>`, `--registry <md>`, `--disk-min-gb <GB>`,
`--attach <pid>` (adopt an already-running process), `--quiet`.

## Boundaries (must know)

1. **The watchdog itself fears power loss too**: it only guarantees "process-level finish/hang" is detected; whole-machine power loss relies on
   `--state` checkpoints + manual rerun after reboot (or adding `train_guarded.sh` to startup items, which needs your authorization).
2. **Heartbeat relies on logs**: training must log periodically (`--report` no larger than `--stall-sec`).
   The watchdog **itself** copies the child's stdout/stderr verbatim into `--log` (tee), so as long as the child speaks,
   heartbeat holds; conversely, a task with `--log` set that never writes output will definitely be judged hung.
   (Hit 2026-10-31: the old implementation let the child inherit stdout directly, logs were never created ⇒ rendering judged falsely hung.)
3. **Won't tune hyperparameters/downgrade for you**: it only does "stop/restart/notify"; experiment design is still a human job.