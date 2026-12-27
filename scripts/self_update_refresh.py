#!/usr/bin/env python3
"""self_update 收尾面：落地后棘轮基线刷新、自写基线回滚与依赖报告。"""

from __future__ import annotations

import pathlib
import re
import sys

from self_update_common import git
from self_update_policy import _gate_env, run_cmd

LEDGER_REFRESH = ("module_budget.py", "test_surface.py")
REFRESH_BASELINES = ("scripts/module_budget_baseline.json", "scripts/test_surface_baseline.json")
_BUMP = re.compile(r"^(Updating|Downgrading|Adding|Removing)\s+\S+\s+v\d")


def refresh_ledgers(root: pathlib.Path, lines: list[str]) -> bool:
    """落地后收紧棘轮台账（--refresh-ledgers）：任一门 --update 判红 ⇒ False，交给调用方回滚。

    跑的是落地后树里的脚本——落地之后当前树的 scripts 本来就是下一次更新的判定者，
    这里只是把收紧台账从人手提前到落地那一刻。成功也只报告不提交：基线改动留在工作区
    等人审 diff，本命令永远不提交。
    """
    for script in LEDGER_REFRESH:
        path = root / "scripts" / script
        if not path.is_file():
            lines.append(f"台账刷新：跳过 {script}（落地树里没有这个门）")
            continue
        rc, out = run_cmd([sys.executable, str(path), "--update"], root, env=_gate_env())
        tail = out.splitlines()[-1] if out else ""
        lines.append(f"台账刷新 {script} --update: {'绿' if rc == 0 else '红'}（rc={rc}）{tail[:120]}")
        if rc != 0:
            return False
    return True


def discard_own_baseline_writes(root: pathlib.Path) -> None:
    """刷新半途判红时收走本命令写的基线（按路径限定，别的改动一个不碰）。

    不收走就轮不到自动回滚：rollback 的脏守卫把这半套基线当成「别人的手活」拒绝回滚，
    留下一个滚不回去的脏树。跟踪过的用 checkout 恢复；没跟踪过（本轮新冒出来的）
    checkout 摸不着，直接删——两头都还是「本命令自己写的」。
    """
    rels = [rel for rel in REFRESH_BASELINES if (root / rel).is_file()]
    if not rels:
        return
    tracked = set(git(root, "ls-files", "--", *rels)[1].split())
    checkout = [rel for rel in rels if rel in tracked]
    if checkout:
        git(root, "checkout", "--", *checkout)
    for rel in rels:
        if rel not in tracked:
            (root / rel).unlink()


def deps_report(root: pathlib.Path, lines: list[str], offline: bool) -> None:
    """cargo update 的只报数面（--deps-report）：dry-run 不写 Cargo.lock，也不判红。

    报告不是门——cargo 起不来、离线、没有锁，都只是「这轮没有依赖读数」，不影响 rc；
    「会升什么」的升级决定仍然归人。
    """
    if offline:
        lines.append("依赖报告：--offline 跳过")
        return
    if not (root / "Cargo.lock").is_file():
        lines.append("依赖报告：没有 Cargo.lock，跳过")
        return
    rc, out = run_cmd(["cargo", "update", "--dry-run"], root)
    if rc != 0:
        lines.append(f"依赖报告：cargo update --dry-run rc={rc}（没有读数，不是门红）")
        return
    bumps = [line.strip() for line in out.splitlines() if _BUMP.match(line.strip())]
    if bumps:
        lines.append(f"依赖报告：dry-run 报 {len(bumps)} 条变更（不落锁）：")
        lines += [f"  {b}" for b in bumps[:8]]
        if len(bumps) > 8:
            lines.append(f"  …还有 {len(bumps) - 8} 条")
    else:
        lines.append("依赖报告：dry-run 无可升条目")
