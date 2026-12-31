# Fork-and-Flush: adding "fork + flush" to multi-agent tasks

> Paper: [Fork-and-Flush: Escaping Idea Basins in Autoresearch Agents](https://arxiv.org/abs/2610.07447)
> (Cai et al., Microsoft Research, 2026-10-05). On 13 long-horizon tasks it beats single-run / Best-of-N
> by **66.0% / 44.4%**; the payoff of exploring a new idea is about **9×** refining an existing one;
> 58% of runs never reach the "idea basin" containing the optimum.

This repo's existing multi-agent rules (one worktree per task, read-only shared tree, claims to avoid collisions) already implement the engineering version of
**Fork**; what's missing is **Flush** (clearing conversation history) and **selecting the best trajectory by acceptance score**.
`scripts/fork_flush.py` adds these two steps.

## Rules

1. **S-level tasks fork at least 2 trajectories by default**. Each trajectory:
   - independent worktree (`git worktree add`, branch `fork/<task>-i`);
   - starts from a clean context (Flush): only the task package and workspace, none of the prior exploration history;
   - fixed horizon (default 8 attempts), stop on time, no unbounded refinement.
2. **Scoring**: at the end of each trajectory run the acceptance command; its last stdout line outputs `SCORE=<float>` (higher is better).
3. **Selection**: `pick` compares scores; the highest-scoring trajectory continues to merge; the rest are kept or recycled.
4. **Record exploration ratio**: within a trajectory, counts of "new idea" vs "refinement" attempts should be distinguishable — the paper's 9×
   payoff means the process should favor exploration, not endlessly polishing the same approach.

## Usage

```bash
# 1. 分叉：为同一任务开 3 条轨迹（各自 worktree + FORK_TASK.md）
python scripts/fork_flush.py plan --task docs/AGENT-TASKS/S-YARA-FULL.md --n 3

# 2. 每条轨迹独立执行（不同会话 / 不同智能体，互不共享对话）
#    ...按 FORK_TASK.md 做完，输出 SCORE=...

# 3. 收分：在每个 worktree 里跑验收命令
python scripts/fork_flush.py score \
  --runs ../trit-fork-1 ../trit-fork-2 ../trit-fork-3 \
  --cmd "python scripts/module_budget.py && python -m pytest -q tests/ | tail -1"

# 4. 选最优（--merge 会把它合入当前分支）
python scripts/fork_flush.py pick \
  --runs ../trit-fork-1 ../trit-fork-2 ../trit-fork-3 --merge
```

The acceptance command compresses its result into a final line `SCORE=<float>`, e.g.:

```bash
python -m pytest -q 2>&1 | tail -1        # 不能直接当分数
# 包一层：
python - <<'PY'
import subprocess, re
out = subprocess.run(["python","-m","pytest","-q"], capture_output=True, text=True).stdout
m = re.search(r"(\d+) passed", out)
print(f"SCORE={int(m.group(1)) if m else 0}")
PY
```

## Relation to existing rules

| Existing rule | What Fork-and-Flush adds |
|---|---|
| One worktree per task | **N** worktrees for the same task, no shared conversation |
| Read-only shared tree / claims collision avoidance | Trajectories don't read each other's results, avoiding mutual contamination |
| AGENT-TASK-STANDARD acceptance command | Unified into `SCORE=<float>` for automatic selection |
| Finish gates (test/module_budget etc.) | One source of score, not a replacement |

## Unproven

- The script **calls no model**: it only creates worktrees, scores, and selects; "clearing context" relies on session isolation,
  the script cannot enforce it.
- `SCORE`'s discriminating power depends on the acceptance command; a single metric may reward overfit trajectories (unlike the paper's
  min-max normalization).
- The default horizon of 8 attempts has no tuning basis; the paper's fixed horizon is by time/budget, not attempt count.
- Only ran end-to-end `score/pick/self-test` on a single machine, Windows; `plan` depends on
  `git worktree` permissions and path conventions.