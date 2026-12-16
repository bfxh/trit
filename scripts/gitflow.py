#!/usr/bin/env python3
"""gitflow：一句话把改动送达 GitHub——提交 / 推送 / 开 PR / 看 CI / 绿即合。

用法：
  python scripts/gitflow.py publish --title "标题" [--body-file 正文.md] --files a b c
                                     [--branch 分支名] [--base main] [--no-merge] [--dry-run]
  python scripts/gitflow.py secret-scan --files a b c
  python scripts/gitflow.py status
  python scripts/gitflow.py branch list|start <名>|sync|prune [--apply]
                                      |protect [--apply] [--dry-run] [--require-signed-commits]
                                      [--keep-server-switches]
  python scripts/gitflow.py worktree add|list|remove
  python scripts/gitflow.py pr triage|sync <n> [--dry-run]
  python scripts/gitflow.py stack [--repair [--apply]] | diagnose --pr <n> | flaky | dco | queue
  python scripts/gitflow.py merge <分支或 PR 号> [--wait-minutes N] [--auto-sync [--auto-sync-max N]]
                                     [--require-signed-tags] [--allow-protection-gap]
                                     （同仓同一时刻只让一个 merge 动主干；确实要并行才设
                                       TRIT_MERGE_ALLOW_CONCURRENT=1，锁落在 git-common-dir 下）
  python scripts/gitflow.py --self-test

为什么不是"git add -A"：
  开源仓库最怕把密钥/大文件/无关改动顺手提交。这里**必须显式点名文件**，
  提交前对内容做密钥扫描（sk-*、GitHub/Slack token、私钥头、AKIA…），命中就拒绝。
  没有任何路径会 force-push；`--dry-run` 只打印将执行的命令，不碰远端。

为什么 commit 前先问一次索引：
  改动可能已经在分支上提交过（`git reset --soft` 之后重来、或提交完又补了文件）。那时 `git commit`
  返回 1 是状态不是错误——判据落在 `git diff --cached --quiet` 的退出码上（那句输出是本地化的，
  认文字在中文/英文机器上必错一边），空就跳过 commit，推送与开 PR 照旧走。

调用方只需要说"提交"，由代理跑这条命令——用户不必自己敲 git/gh。
"""

from __future__ import annotations

import contextlib
import datetime
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]

# 模式串在运行期拼接：本文件自己的源码里不许出现能被这些模式命中的字面量，
# 否则扫描器会把"它自己"判成泄密，工具就永远提交不了自己（自锁时真踩到过）。
SECRET_PATTERNS = [
    (re.compile("sk" + r"-[A-Za-z0-9]{16,}"), "OpenAI/DeepSeek 形状的 sk- 密钥"),
    (re.compile("gh" + r"p_[A-Za-z0-9]{36}"), "GitHub PAT"),
    (re.compile("AK" + r"IA[0-9A-Z]{16}"), "AWS access key"),
    (re.compile("xox" + r"[baprs]-[A-Za-z0-9-]{10,}"), "Slack token"),
    (re.compile(r"-----BEGIN " + r"[A-Z ]*PRIVATE KEY-----"), "私钥"),
]
ALLOW_MARKER = "secret-scan: allow"
SECRET_FILE_NAMES = {"credentials.json", "id_rsa", "id_ed25519", "id_dsa", ".npmrc", ".pypirc", "secrets.json", "secrets.yaml"}


# 纯判据在 merge_gate.py（gitflow 单文件越了 3000 行口径）；按脚本同目录找，不依赖 cwd。
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import merge_gate  # noqa: E402


def git(args: list[str], cwd: pathlib.Path | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["git", *args], cwd=ROOT if cwd is None else cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        text=True, encoding="utf-8", errors="replace",
    )


def gh(args: list[str], cwd: pathlib.Path | None = None,
       timeout: int | None = None) -> subprocess.CompletedProcess[str]:
    """跑 gh。`timeout` 是给那些自己不带截止时间的子命令用的（只有 `pr checks --watch`）。

    到点折算成 rc=`WATCH_UNSETTLED_RC`：那是"没落定"，既不是绿也不是红 —— 调用方必须能把它
    交回轮次循环，而不是当成失败退出（L213：那一晚 18 分钟就吃在这一行没有超时上）。
    """
    try:
        return subprocess.run(
            ["gh", *args], cwd=ROOT if cwd is None else cwd,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, encoding="utf-8", errors="replace", timeout=timeout,
        )
    except subprocess.TimeoutExpired:
        return subprocess.CompletedProcess(["gh", *args], WATCH_UNSETTLED_RC,
                                          f"到点没落定（按 {timeout} 秒掐断）\n", "")


def pick_base(branches: list[str]) -> str:
    """默认 base：有这个仓的默认分支就用它（main / master），否则 main。"""
    return "main" if "main" in branches else ("master" if "master" in branches else "main")


def detect_remote(root: pathlib.Path = ROOT) -> str:
    remotes = git(["remote"], root).stdout.split()
    if "origin" in remotes:
        return "origin"
    return remotes[0] if remotes else "origin"


def detect_base(remote: str, root: pathlib.Path = ROOT) -> str:
    names = [line.split()[-1] for line in git(["branch", "-r"], root).stdout.splitlines() if line.strip()]
    return pick_base([name.split("/", 1)[-1] for name in names])


REMOTE_RE = re.compile(r"github\.com[:/]([^/]+/[^/]+?)(?:\.git)?$")


def repo_from_url(url: str) -> str:
    """从 git remote URL 抠 `owner/name`；认不出就回落到默认仓。"""
    match = REMOTE_RE.search(url.strip().rstrip("/"))
    return match.group(1) if match else ""


def detect_repo(root: pathlib.Path = ROOT) -> str:
    """默认仓 = 本仓 remote 指向的那个；换仓使用同一份脚本不必改参数。"""
    lines = git(["remote", "-v"], root).stdout.splitlines()
    urls = [line.split()[1] for line in lines if len(line.split()) >= 2]
    for url in urls:
        name = repo_from_url(url)
        if name:
            return name
    return "bfxh/trit"


BRANCH_BAD = set(" ~^:?*[\\")
REPO_RE = re.compile(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$")


def branch_problems(name: str) -> list[str]:
    """分支名会直接进 git 命令：拒绝选项注入与 git 自己也不收的形态。"""
    problems: list[str] = []
    if not name:
        problems.append("分支名为空")
    if name.startswith("-"):
        problems.append("分支名不许以 - 开头（会被当成 git 选项）")
    if any(ch in BRANCH_BAD or ord(ch) < 32 for ch in name):
        problems.append("分支名含空白/控制字符或 ~^:?*[\\")
    if ".." in name or "//" in name or name.endswith("/") or name.endswith(".lock"):
        problems.append("分支名形态非法（..、//、结尾 / 或 .lock）")
    return problems


def repo_problems(repo: str) -> list[str]:
    return [] if REPO_RE.match(repo) else [f"仓库名应为 owner/name：{repo}"]


def staged_outside(root: pathlib.Path, files: list[str]) -> list[str]:
    """索引里已有的、但不在本次点名列表里的文件——提交会把它们一起带上。"""
    staged = [line for line in git(["diff", "--cached", "--name-only"], root).stdout.splitlines() if line.strip()]
    return sorted(set(staged) - set(files))


PROTECTED = {"main", "master"}


def parse_ahead_behind(text: str) -> tuple[int, int]:
    """`git rev-list --left-right --count` 的输出 -> (ahead, behind)。"""
    parts = text.split()
    if len(parts) == 2 and all(part.isdigit() for part in parts):
        return int(parts[0]), int(parts[1])
    return 0, 0


def prune_candidates(names: list[str], merged: set[str], current: str, bases: set[str]) -> list[str]:
    """可安全删除的本地分支：已并入 base、不是当前分支、不是受保护分支。"""
    return sorted(name for name in names if name in merged and name != current and name not in bases)


def evidence_candidates(
    names: list[str],
    tips: dict[str, str],
    merged_heads: dict[str, str],
    current: str,
    bases: set[str],
    checked_out: set[str],
) -> list[str]:
    """squash 合并把分支压成一个新提交，本地 tip 不是 base 的祖先 ⇒ `branch --merged` 认不出。
    改靠 MERGED PR 的 headRefOid == 本地 tip 来认：tip 不一致（本地多了提交）、当前分支、
    受保护分支、别的 worktree 正检出 ⇒ 一律不删。"""
    return sorted(
        name for name in names
        if name in merged_heads
        and tips.get(name) == merged_heads[name]
        and name != current
        and name not in bases
        and name not in checked_out
    )


def merged_pr_heads(repo: str) -> dict[str, str] | None:
    """分支名 → 已合 PR 的 headRefOid（同分支多次 PR 取最新）。
    读不到（gh 失败 / 输出不是 JSON）回 None，调用方判红；真空集回 {}（真的没有已合 PR）。"""
    result = gh(["pr", "list", "--repo", repo, "--state", "merged", "--limit", "1000",
                 "--json", "headRefName,headRefOid"])
    if result.returncode != 0:
        return None
    try:
        rows = json.loads(result.stdout or "[]")
    except json.JSONDecodeError:
        return None
    heads: dict[str, str] = {}
    for row in rows:
        heads[row["headRefName"]] = row["headRefOid"]
    return heads


def mark_stale(rows: list[dict], now: int, stale_days: int) -> list[dict]:
    for row in rows:
        row["stale"] = bool(row.get("merged")) and (now - int(row.get("last_commit", now))) > stale_days * 86400
    return sorted(rows, key=lambda row: (not row["stale"], row["name"]))


def sanitize(branch: str) -> str:
    return branch.replace("/", "-").replace("\\", "-")


def worktree_path_for(root: pathlib.Path, branch: str) -> pathlib.Path:
    """默认放在仓的**旁边**：放进仓里会被自身扫描/提交。"""
    return root.parent / f"{root.name}-{sanitize(branch)}"


def parse_worktrees(text: str) -> list[dict]:
    entries: list[dict] = []
    current: dict = {}
    for line in text.splitlines():
        if not line.strip():
            if current:
                entries.append(current)
                current = {}
            continue
        key, _, value = line.partition(" ")
        if key == "worktree":
            current["path"] = value
        elif key == "branch":
            current["branch"] = value.replace("refs/heads/", "")
        elif key == "HEAD":
            current["head"] = value
        elif key == "bare":
            current["bare"] = True
        elif key == "detached":
            current["detached"] = True
    if current:
        entries.append(current)
    return entries


def pr_chains(prs: list[dict]) -> tuple[list[list[dict]], list[dict]]:
    """把 open PR 按 base->head 串成链；返回 (链列表, 基不是主干的 PR)。"""
    by_base: dict[str, list[dict]] = {}
    for pr in prs:
        by_base.setdefault(pr["baseRefName"], []).append(pr)
    heads = {pr["headRefName"] for pr in prs}
    roots = [pr for pr in prs if pr["baseRefName"] not in heads]
    chains: list[list[dict]] = []
    for root in roots:
        chain = [root]
        seen = {root["number"]}
        while True:
            children = [c for c in by_base.get(chain[-1]["headRefName"], []) if c["number"] not in seen]
            if not children:
                break
            chain.append(children[0])
            seen.add(children[0]["number"])
        chains.append(chain)
    off_trunk = [pr for pr in prs if pr["baseRefName"] not in PROTECTED]
    return chains, off_trunk


def file_jaccard(left: list[str], right: list[str]) -> float:
    a, b = set(left), set(right)
    return len(a & b) / len(a | b) if (a | b) else 0.0


def classify_pr(pr: dict, now: float, stale_days: int, required: list[str], others: list[dict]) -> list[str]:
    """给一个 open PR 打标签：draft / stale / conflicting / missing-required-check / superseded-by-#N。"""
    labels: list[str] = []
    if pr.get("isDraft"):
        labels.append("draft")
    updated = pr.get("updatedAt") or ""
    try:
        # ISO8601 -> epoch（只用于比较天数，粗糙到秒即可）
        stamp = time.mktime(time.strptime(updated[:19].replace("T", " "), "%Y-%m-%d %H:%M:%S"))
        if now - stamp > stale_days * 86400:
            labels.append("stale")
    except (ValueError, TypeError):
        pass
    if (pr.get("mergeable") or "").upper() == "CONFLICTING":
        labels.append("conflicting")
    present = {check.get("name") for check in (pr.get("statusCheckRollup") or [])}
    missing = [name for name in required if name not in present and name not in merge_gate.matrix_covered(name, present)]
    if missing:
        labels.append("missing-required-check")
    files = [entry.get("path", "") for entry in (pr.get("files") or [])]
    for other in others:
        if other["number"] == pr["number"]:
            continue
        overlap = file_jaccard(files, [entry.get("path", "") for entry in (other.get("files") or [])])
        if overlap >= 0.8:
            labels.append(f"superseded-by-#{other['number']}")
            break
    return labels


def missing_signoff(log_text: str) -> list[str]:
    """`git log --format=%H%x1f%B%x1e` 的输出 -> 缺 Signed-off-by 的短 sha 列表。"""
    missing: list[str] = []
    for record in log_text.split(chr(30)):
        record = record.strip("\n")
        if not record.strip():
            continue
        sha, _, body = record.partition(chr(31))
        if "Signed-off-by:" not in body:
            missing.append(sha.strip()[:12])
    return missing


def flaky_groups(rows: list[dict]) -> list[dict]:
    """同一提交多次运行、同一 job 结论不一致的组。

    rows: [{"sha", "run", "jobs": {job_name: conclusion}}]
    """
    # 按 (提交, workflow) 分组：同一提交的 CI / t3 / mutation 是不同 workflow，job 集合本来就不同
    buckets: dict[tuple[str, str], list[dict]] = {}
    for row in rows:
        buckets.setdefault((row["sha"], row.get("workflow", "")), []).append(row)
    out: list[dict] = []
    for (sha, workflow), group in buckets.items():
        if len(group) < 2:
            continue
        names = set().union(*(row["jobs"].keys() for row in group))
        unstable = {}
        for name in names:
            conclusions = sorted({row["jobs"].get(name, "missing") for row in group})
            if len(conclusions) > 1:
                unstable[name] = conclusions
        if unstable:
            out.append({"sha": sha[:8], "workflow": workflow, "retries": len(group), "unstable": unstable})
    return out


def failed_checks(rollup: list[dict]) -> list[dict]:
    """从 PR 的 statusCheckRollup 里挑出失败的；成功/跳过/未完成都不算失败。"""
    bad: list[dict] = []
    for check in rollup:
        conclusion = (check.get("conclusion") or "").upper()
        if conclusion in ("SUCCESS", "SKIPPED", "NEUTRAL", ""):
            continue
        bad.append(check)
    return bad


def branch_list(repo: str, base: str, stale_days: int, remote_state: bool) -> int:
    refs = git(["for-each-ref", "--format=%(refname:short)|%(committerdate:unix)", "refs/heads"]).stdout
    names: list[str] = []
    dates: dict[str, int] = {}
    for line in refs.splitlines():
        if "|" not in line:
            continue
        name, stamp = line.rsplit("|", 1)
        names.append(name)
        dates[name] = int(stamp) if stamp.strip().isdigit() else 0
    merged = {
        line.strip().lstrip("* ").strip()
        for line in git(["branch", "--merged", base]).stdout.splitlines()
        if line.strip()
    }
    current = git(["rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip()
    rows: list[dict] = []
    for name in names:
        ahead, behind = parse_ahead_behind(git(["rev-list", "--left-right", "--count", f"{base}...{name}"]).stdout)
        row = {"name": name, "ahead": ahead, "behind": behind, "merged": name in merged, "last_commit": dates[name]}
        if remote_state and name not in PROTECTED:
            listing = gh(["pr", "list", "--repo", repo, "--head", name, "--state", "all", "--json", "number,state", "--limit", "1"])
            if listing.returncode == 0 and listing.stdout.strip():
                try:
                    data = json.loads(listing.stdout)
                    row["pr"] = f"#{data[0]['number']}/{data[0]['state']}" if data else "-"
                except (json.JSONDecodeError, KeyError, IndexError):
                    row["pr"] = "?"
        rows.append(row)
    rows = mark_stale(rows, int(time.time()), stale_days)
    print(f"本地分支（base={base}，当前={current}，陈旧阈值={stale_days} 天）")
    for row in rows:
        flags = []
        if row["name"] == current:
            flags.append("当前")
        if row["merged"]:
            flags.append("已并入")
        if row["stale"]:
            flags.append("陈旧")
        if row.get("pr"):
            flags.append(row["pr"])
        print(f"  {row['name']:<40} +{row['ahead']}/-{row['behind']}  " + " ".join(flags))
    return 0


def branch_start(name: str, base: str, remote: str, dry_run: bool) -> int:
    problems = branch_problems(name)
    if problems:
        for problem in problems:
            print(f"拒绝：{problem}")
        return 2
    if name in PROTECTED:
        print(f"拒绝：{name} 是受保护分支名")
        return 2
    if git(["branch", "--list", name]).stdout.strip():
        print(f"拒绝：分支已存在：{name}")
        return 2
    commands = [
        ["git", "fetch", remote, base],
        ["git", "checkout", "-b", name, "--no-track", f"{remote}/{base}"],
    ]
    if dry_run:
        print("dry-run：将执行")
        for command in commands:
            print("  " + " ".join(command))
        return 0
    for command in commands:
        result = git(command[1:])
        print(f"$ {' '.join(command[:3])} … rc={result.returncode}")
        if result.returncode != 0:
            print(result.stdout[-1000:])
            return 1
    print(f"已从 {remote}/{base} 起分支：{name}")
    return 0


def branch_sync(base: str, remote: str, dry_run: bool) -> int:
    current = git(["rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip()
    if current in PROTECTED:
        print(f"拒绝：当前在受保护分支 {current} 上，先切到你的分支")
        return 2
    dirty = [line for line in git(["status", "--porcelain"]).stdout.splitlines() if line.strip()]
    if dirty:
        print("拒绝：工作树有未提交改动，先提交或清理（rebase 会拒绝/丢改动）")
        return 2
    target = f"{remote}/{base}"
    if dry_run:
        print(f"dry-run：git fetch {remote} {base} && git rebase {target}")
        return 0
    fetched = git(["fetch", remote, base])
    if fetched.returncode != 0:
        print(fetched.stdout[-1000:])
        return 1
    rebase = git(["rebase", target])
    if rebase.returncode != 0:
        conflicted = [line for line in git(["diff", "--name-only", "--diff-filter=U"]).stdout.splitlines() if line.strip()]
        print("rebase 冲突，已 abort（分支回到原样）：")
        for name in conflicted:
            print(f"  {name}")
        git(["rebase", "--abort"])
        return 1
    print(f"已把 {current} rebase 到 {target}")
    return 0


def branch_prune(base: str, apply_changes: bool, repo: str) -> int:
    current = git(["rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip()
    names = [line.strip().lstrip("* ").strip() for line in git(["branch", "--format=%(refname:short)"]).stdout.splitlines() if line.strip()]
    merged = {
        line.strip().lstrip("* ").strip()
        for line in git(["branch", "--merged", base]).stdout.splitlines()
        if line.strip()
    }
    bases = PROTECTED | {base}
    checked_out = {
        row["branch"] for row in parse_worktrees(git(["worktree", "list", "--porcelain"]).stdout)
        if row.get("branch")
    }
    ancestry = [n for n in prune_candidates(names, merged, current, bases) if n not in checked_out]
    heads = merged_pr_heads(repo)
    if heads is None:
        print(f"读不到 {repo} 的已合 PR 清单（不许把\"查不到\"当\"没有\"）：不删任何分支")
        return 1
    tips: dict[str, str] = {}
    for line in git(["for-each-ref", "--format=%(refname:short) %(objectname)", "refs/heads"]).stdout.splitlines():
        parts = line.split()
        if len(parts) == 2:
            tips[parts[0]] = parts[1]
    evidence = [n for n in evidence_candidates(names, tips, heads, current, bases, checked_out) if n not in ancestry]
    candidates = ancestry + evidence
    if not candidates:
        print(f"没有可清理的分支（base={base}，当前={current}）")
        return 0
    for name in ancestry:
        print(f"  {'删除' if apply_changes else '候选'} {name}（已并入 {base}）")
    for name in evidence:
        print(f"  {'删除' if apply_changes else '候选'} {name}（MERGED PR 证据，tip 一致）")
    if not apply_changes:
        print(f"dry-run：加 --apply 才会删除这 {len(candidates)} 个本地分支（{len(ancestry)} 已并入 + {len(evidence)} PR 证据）")
        return 0
    failed = 0
    for name in ancestry:
        result = git(["branch", "-d", name])
        print(f"$ git branch -d {name} … rc={result.returncode}")
        if result.returncode != 0:
            failed += 1
    for name in evidence:
        result = git(["branch", "-D", name])
        print(f"$ git branch -D {name} … rc={result.returncode}")
        if result.returncode != 0:
            failed += 1
    return 1 if failed else 0


def branch_cmd(repo: str, argv: list[str]) -> int:
    base_arg = argv[argv.index("--base") + 1] if "--base" in argv else ""
    base = base_arg or detect_base(detect_remote())
    remote = argv[argv.index("--remote") + 1] if "--remote" in argv else detect_remote()
    sub = argv[0] if argv else "list"
    rest = positional_args(argv[1:], VALUE_FLAGS)
    if sub == "list":
        stale_days = int(argv[argv.index("--stale-days") + 1]) if "--stale-days" in argv else 14
        return branch_list(repo, base, stale_days, remote_state="--no-remote" not in argv)
    if sub == "start":
        if not rest:
            return usage("用法：gitflow.py branch start <名字> [--from main]")
        source = argv[argv.index("--from") + 1] if "--from" in argv else base
        return branch_start(rest[0], source, remote, "--dry-run" in argv)
    if sub == "sync":
        return branch_sync(base, remote, "--dry-run" in argv)
    if sub == "prune":
        if "--remote" in argv:
            return branch_prune_remote(repo, base, remote, "--apply" in argv)
        return branch_prune(base, "--apply" in argv, repo)
    if sub == "protect":
        target = argv[argv.index("--branch") + 1] if "--branch" in argv else base
        sign = True if "--require-signed-commits" in argv else None
        return protect(repo, target, "--apply" in argv, "--dry-run" in argv, "--force" in argv, sign,
                       "--keep-server-switches" in argv)
    return usage(f"未知分支子命令: {sub}（list / start / sync / prune）")


def worktree_list() -> int:
    rows = parse_worktrees(git(["worktree", "list", "--porcelain"]).stdout)
    current = git(["rev-parse", "--show-toplevel"]).stdout.strip()
    for row in rows:
        flags = []
        if row.get("path") == current:
            flags.append("当前")
        if row.get("bare"):
            flags.append("裸仓")
        if row.get("detached"):
            flags.append("detached")
        print(f"  {row.get('path', '?'):<60} {row.get('branch', '-')}  {' '.join(flags)}")
    return 0


def reclaim_command(env=None) -> list[str] | None:
    """新开 worktree 前先回收已合 PR 的旧树（worktree_guard 四条件；脏的/有本地提交的一律留）。

    2026-11-15 实测：规则写进 AGENTS.md 后仍攒下 33 个已合 PR 的工作树——挂在「新建」这一步
    才会真执行。`TRIT_NO_AUTO_RECLAIM=1` 关闭。
    """
    env = os.environ if env is None else env
    if env.get("TRIT_NO_AUTO_RECLAIM"):
        return None
    return [sys.executable, str(pathlib.Path(__file__).resolve().parent / "worktree_guard.py"), "--apply"]


def worktree_add(branch: str, base: str, remote: str, path: str, dry_run: bool) -> int:
    problems = branch_problems(branch)
    if problems:
        for problem in problems:
            print(f"拒绝：{problem}")
        return 2
    target = pathlib.Path(path) if path else worktree_path_for(ROOT, branch)
    if target.resolve() == ROOT.resolve() or ROOT.resolve() in target.resolve().parents:
        print(f"拒绝：worktree 不能放在仓里（{target}）")
        return 2
    if target.exists():
        print(f"拒绝：目标已存在：{target}")
        return 2
    exists = bool(git(["branch", "--list", branch]).stdout.strip())
    commands = [["git", "fetch", remote, base]]
    if exists:
        commands.append(["git", "worktree", "add", str(target), branch])
    else:
        commands.append(["git", "worktree", "add", "-b", branch, str(target), f"{remote}/{base}"])
    reclaim = reclaim_command()
    if dry_run:
        print("dry-run：将执行")
        if reclaim:
            print("  " + " ".join(reclaim) + "   # 尽力而为，失败不拦新建")
        for command in commands:
            print("  " + " ".join(command))
        return 0
    if reclaim:
        swept = subprocess.run(reclaim, cwd=str(ROOT), capture_output=True, text=True,
                               encoding="utf-8", errors="replace")
        print(f"$ worktree_guard.py --apply（新建前回收已合 PR 的旧树）… rc={swept.returncode}")
        for line in [line for line in (swept.stdout or "").splitlines() if line.strip()][-3:]:
            print("  " + line)
    for command in commands:
        result = git(command[1:])
        print(f"$ {' '.join(command[:3])} … rc={result.returncode}")
        if result.returncode != 0:
            print(result.stdout[-1000:])
            return 1
    print(f"worktree 已就绪：{target}（分支 {branch}）")
    return 0


def worktree_remove(path: str, force: bool) -> int:
    target = pathlib.Path(path).resolve()
    current = pathlib.Path(git(["rev-parse", "--show-toplevel"]).stdout.strip()).resolve()
    if target == current:
        print("拒绝：不能删当前所在的工作树")
        return 2
    args = ["worktree", "remove", str(target)]
    if force:
        args.append("--force")
    result = git(args)
    print(f"$ git worktree remove {target} … rc={result.returncode}")
    if result.returncode != 0:
        print(result.stdout[-1000:])
        return 1
    return 0


def remote_heads(root: pathlib.Path) -> set[str]:
    """远端还在的分支名（去掉 `origin/` 前缀）。读不到就返回空集，由调用方判红。"""
    result = git(["branch", "--remotes", "--format=%(refname:short)"], root)
    names: set[str] = set()
    if result.returncode != 0:
        return names
    for line in result.stdout.splitlines():
        name = line.strip()
        if name.startswith("origin/"):
            name = name[len("origin/"):]
        if name and name != "HEAD":
            names.add(name)
    return names


def pick_trunk(live: set[str]) -> str:
    return "main" if "main" in live else "master"


def orphaned_bases(prs: list[dict], live: set[str], trunk: str) -> list[dict]:
    """base 分支已经不存在的 PR —— squash 合并并删分支后，GitHub **不会**把叠在上面的 PR 改指主干。

    这种 PR 的合并按钮永远不亮，而且 `mergeable` 要等我们手动 retarget 后才重算。
    今天连撞三次（#221 / #222 / #224），所以做成"检测 + 保守修复"：
    只把 base 改到主干、再把主干合进来——**不 force-push、不改写别人的分支**。
    """
    out: list[dict] = []
    for pr in prs:
        base = (pr.get("baseRefName") or "").strip()
        head = (pr.get("headRefName") or "").strip()
        if not base or base in PROTECTED or base == trunk:
            continue
        if base in live:
            continue
        out.append({"number": pr.get("number"), "base": base, "head": head, "trunk": trunk})
    return out


def repair_plan(orphans: list[dict]) -> list[list[str]]:
    """修一个孤儿 PR 的命令序列：先改 base，再同步主干（顺序错了会白跑一轮 CI）。"""
    plan: list[list[str]] = []
    for item in orphans:
        number = str(item["number"])
        plan.append(["gh", "pr", "edit", number, "--base", item["trunk"]])
        plan.append([sys.executable, "scripts/gitflow.py", "pr", "sync", number, "--apply"])
    return plan


def repair_orphans(root: pathlib.Path, orphans: list[dict], apply_changes: bool) -> int:
    if not orphans:
        return 0
    verb = "执行" if apply_changes else "将要执行（dry-run；加 --apply 才动远端）"
    print(f"发现 {len(orphans)} 个 base 已被删的 PR ⇒ {verb}")
    for item in orphans:
        print(f"    #{item['number']} base={item['base']}（远端已无此分支）→ 改指 {item['trunk']}")
    for step in repair_plan(orphans):
        if not apply_changes:
            print("    $ " + " ".join(step))
            continue
        made = subprocess.run(step, cwd=str(root), stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True,
                              encoding="utf-8", errors="replace")
        text = (made.stdout or "").strip()
        if made.returncode != 0:
            print("    步骤失败（rc=" + str(made.returncode) + "）：" + " ".join(step))
            for line in text.splitlines()[:6]:
                print("      " + line)
            return 1
        print("    rc=0 " + " ".join(step))
    return 0


def stack(repo: str, remote_state: bool, repair: bool = False,
          apply_changes: bool = False) -> int:
    if not remote_state:
        print("stack 需要 gh（去掉 --no-remote）")
        return 2
    listing = gh(["pr", "list", "--repo", repo, "--state", "open", "--json",
                  "number,title,headRefName,baseRefName", "--limit", "100"])
    if listing.returncode != 0:
        print(listing.stdout[-1000:])
        return 1
    try:
        prs = json.loads(listing.stdout or "[]")
    except json.JSONDecodeError:
        print("gh 输出解析失败")
        return 1
    if not prs:
        print("没有 open PR")
        return 0
    chains, off_trunk = pr_chains(prs)
    for chain in chains:
        flow = " → ".join(f"{pr['baseRefName']}" for pr in chain)
        flow += f" → {chain[-1]['headRefName']}"
        print(flow)
        for pr in chain:
            print(f"    #{pr['number']} {pr['title'][:60]}")
    if off_trunk:
        print("警告：下列 PR 的 base 不是 main/master。按 base 过滤的 CI 可能零 check，合并前先确认：")
        for pr in off_trunk:
            print(f"    #{pr['number']} base={pr['baseRefName']}")
    live = remote_heads(ROOT)
    if not live:
        print("读不到远端分支 ⇒ 判红（分不清「base 被删」还是「网络/权限问题」）")
        return 1
    live |= {pr.get("headRefName", "") for pr in prs}
    trunk = pick_trunk(live)
    orphans = orphaned_bases(prs, live, trunk)
    if orphans:
        code = repair_orphans(ROOT, orphans, repair and apply_changes)
        if not repair:
            print("提示：`gitflow stack --repair` 看修复步骤；`--repair --apply` 执行（只改 base + 同步主干，不 force-push）")
            return 1
        return code
    return 0


def parse_required_checks(text: str) -> list[str]:
    """.github/required-checks.txt 的正文行（# 注释与空行不算）。"""
    return [line.strip() for line in text.splitlines()
            if line.strip() and not line.lstrip().startswith("#")]


def read_required_checks(path: pathlib.Path) -> list[str]:
    if not path.is_file():
        return []
    return parse_required_checks(path.read_text(encoding="utf-8"))


def strip_urls(node):
    """GET 保护规则会带回只读的 url 字段，PUT 不认——原样送回会被 422。"""
    if isinstance(node, dict):
        return {key: strip_urls(value) for key, value in node.items() if key != "url"}
    if isinstance(node, list):
        return [strip_urls(item) for item in node]
    return node


def diff_contexts(got: list[str], wanted: list[str]) -> list[str]:
    """推送后复核：远端与本地台账的差异，空列表才叫真对上。"""
    problems = [f"少 {context}" for context in sorted(set(wanted) - set(got))]
    problems += [f"多 {context}" for context in sorted(set(got) - set(wanted))]
    return problems


DEFAULT_CHECK_APP_ID = 15368  # GitHub Actions App：本仓 workflow 上报的 status 都来自它


def check_entries(rule: dict, wanted: list[str]) -> list[dict]:
    """为 PUT 的 required_status_checks.checks 组条目：已有上下文沿用 app_id，新门绑定 Actions App。

    PUT 是整份替换，只送 contexts 不送 checks 会把服务端已绑定的 app_id 洗掉
    （变成任何 App 都能报同名 status，等于削弱分支保护）。
    """
    status = rule.get("required_status_checks") or {}
    existing: dict[str, int] = {}
    for item in status.get("checks") or []:
        if not isinstance(item, dict):
            continue
        context = item.get("context")
        app_id = item.get("app_id")
        if isinstance(context, str) and isinstance(app_id, int):
            existing[context] = app_id
    return [{"context": context, "app_id": existing.get(context, DEFAULT_CHECK_APP_ID)}
            for context in wanted]


def diff_check_apps(got: object, wanted: list[dict]) -> list[str]:
    """推送后复核 checks 的 app_id 绑定，别让 contexts 对上但 App 绑定被洗成任意 App。"""
    mapping: dict[str, object] = {}
    if isinstance(got, list):
        for item in got:
            if isinstance(item, dict) and isinstance(item.get("context"), str):
                mapping[item["context"]] = item.get("app_id")
    problems: list[str] = []
    for entry in wanted:
        context = entry["context"]
        if mapping.get(context) != entry["app_id"]:
            problems.append(f"{context}: app_id 期望 {entry['app_id']} 实得 {mapping.get(context)}")
    return problems


def load_ci_integrity():
    """复用 ci_integrity 的 job 解析与矩阵匹配，避免两边口径漂移。"""
    import importlib.util

    path = pathlib.Path(__file__).resolve().parent / "ci_integrity.py"
    spec = importlib.util.spec_from_file_location("trit_ci_integrity", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def delta_contexts(current: list[str], wanted: list[str]) -> list[str]:
    """这次要新增的必需检查（老 PR 已经卡着的不在本次责任里）。"""
    return sorted(set(wanted) - set(current))


def missing_on_branch(jobs, wanted: list[str], ci) -> list[str]:
    """这个分支上不会上报的上下文。jobs=None（取不到 workflow）按"全都缺"算——
    证明不了它会跑，就不许把它设成必需。"""
    if jobs is None:
        return list(wanted)
    return [context for context in wanted
            if not any(ci.matches_context(job, context) for job in jobs)]


def protection_blockers(prs: list[dict], jobs_by_ref: dict, added: list[str], ci) -> list[str]:
    """加必需检查之前的拦路清单：开着的 PR 里，谁的 head 根本不会跑这些 job。

    GitHub 的行为是"必需检查从不出现 ⇒ 这个 PR 永远合不了"，所以这一步不能省，
    也不能靠人肉记得（本仓差点就把两个新门推上去，卡住三条在跑的 PR）。

    按 `headRefOid` 而不是分支名索引：fork PR 的分支名在 base 仓不存在（#1052 就是这么
    被误判成"读不到 workflow"的），而 SHA 在 base 仓一定能解析，且正是 CI 要跑的那个 commit。
    """
    blockers: list[str] = []
    if not added:
        return blockers
    for pr in prs:
        branch = pr.get("headRefName") or ""
        oid = pr.get("headRefOid") or ""
        ref = oid or branch
        label = f"{branch}@{oid[:8]}" if oid else branch
        if jobs_by_ref.get(ref) is None:
            blockers.append(f"#{pr.get('number')}（{label}）读不到 workflow ⇒ 无法证明会跑："
                            f"{'、'.join(added)}")
            continue
        gaps = missing_on_branch(jobs_by_ref[ref], added, ci)
        if gaps:
            blockers.append(f"#{pr.get('number')}（{label}）不会上报：{'、'.join(gaps)}")
    return blockers


# API 路径只认正斜杠；ci_integrity.WORKFLOWS 是本地 os.path 常量（Windows 上是反斜杠）
WORKFLOWS_URL = ".github/workflows"


def remote_workflow_jobs(ci, repo: str, ref: str) -> list[dict] | None:
    """读某个 ref（分支名或 commit SHA）上的 job 清单；读不到一律返回 None（不等于没有 job）。"""
    import base64

    listing = gh(["api", f"repos/{repo}/contents/{WORKFLOWS_URL}?ref={ref}"])
    if listing.returncode != 0:
        return None
    try:
        entries = json.loads(listing.stdout or "[]")
    except json.JSONDecodeError:
        return None
    if not isinstance(entries, list):
        return None
    with tempfile.TemporaryDirectory() as tmp:
        box = pathlib.Path(tmp)
        (box / WORKFLOWS_URL).mkdir(parents=True, exist_ok=True)
        found = 0
        for entry in entries:
            name = entry.get("name") or ""
            if not name.endswith((".yml", ".yaml")):
                continue
            raw = gh(["api", f"repos/{repo}/contents/{WORKFLOWS_URL}/{name}?ref={ref}",
                      "--jq", ".content"])
            if raw.returncode != 0:
                return None
            (box / WORKFLOWS_URL / name).write_bytes(base64.b64decode(raw.stdout))
            found += 1
        if found == 0:
            return None
        return ci.parse_workflows(box)


def open_pr_list(repo: str) -> list[dict] | None:
    result = gh(["pr", "list", "--repo", repo, "--state", "open",
                 "--json", "number,headRefName,headRefOid,baseRefName"])
    if result.returncode != 0:
        return None
    try:
        data = json.loads(result.stdout or "[]")
    except json.JSONDecodeError:
        return None
    return data if isinstance(data, list) else None


def build_protection_body(rule: dict, wanted: list[str], sign: bool | None = None,
                          keep_switches: bool = False) -> dict:
    """组 PUT /branches/<b>/protection 的请求体。GitHub 这套 schema 很挑：

    - GET 回来的只读 `url` 原样送回 ⇒ 422；
    - `restrictions` 整个键缺失（哪怕它本该是 null）⇒ 422；
    - `enforce_admins` 这里要布尔，不是 GET 那种 `{"enabled": true}`；`required_signatures`
      同一个 PUT 里也要布尔——按 GET 的形状回送会被整份 422 拒（"is not a boolean"），
      实测 2026-12-03 在 `bfxh/trit:main` 上就是这道 422。
    - `required_status_checks` 里 `contexts` 与 `checks` 不能同时送：实测 2026-12-16
      两者都带会被 GitHub 的 oneOf 校验整份 422 拒；只送 `checks`（带 app_id）才能
      既过 schema 又保住 App 绑定，服务端回读时仍会同时给出 `contexts` 与 `checks`。
    所以显式列要送的字段，而不是把 GET 结果改两下就发出去（第一版就这么被拒了）。

    `required_signatures` 必须**逐次带上**：PUT 是整份替换，不送就等于把它的值交给默认 ⇒
    一次普通的 `branch protect --apply`（只为推台账那几条）就能把刚开的签名门关掉。
    `sign=None` 沿用服务端现值，`True/False` 才是显式改。

    三个拆证据链的开关（`allow_force_pushes`/`allow_deletions`/`enforce_admins`）反过来：默认**不**沿用现值。
    现值是坏的时，"整份 PUT 只带 contexts 和 strict" 意味着翻脸会永久留在服务端——`branch protect --apply`
    既是这道门的修法，就不该把坏值原封送回去。`keep_switches=True` 是留给确有理由的例外。
    """
    status = rule.get("required_status_checks") or {}
    reviews = rule.get("required_pull_request_reviews")
    restrictions = rule.get("restrictions")
    kept = merge_gate.switch_enabled(rule, "required_signatures")
    admins = merge_gate.switch_enabled(rule, "enforce_admins")
    body = {
        "required_status_checks": {"strict": bool(status.get("strict", True)),
                                   "checks": check_entries(rule, wanted)},
        "required_pull_request_reviews": strip_urls(reviews) if reviews else None,
        "restrictions": strip_urls(restrictions) if restrictions else None,
        # 读不到现值时不留在 GitHub 的默认（=关）：判据表里有安全值，写它并在改动里说清。
        "enforce_admins": (bool(admins) if admins is not None
                           else merge_gate.SAFE_SWITCHES["enforce_admins"]),
        "required_signatures": bool(kept) if sign is None else bool(sign),
    }
    for flag in ("allow_force_pushes", "allow_deletions", "required_linear_history",
                 "required_conversation_resolution"):
        node = rule.get(flag)
        if isinstance(node, dict) and "enabled" in node:
            body[flag] = bool(node["enabled"])
    if not keep_switches:
        for name, safe in merge_gate.switch_flips(rule):
            body[name] = safe
    return body


def has_url_key(node) -> bool:
    """递归查只读 url：payload 里残留一个就等于整份被拒。"""
    if isinstance(node, dict):
        return "url" in node or any(has_url_key(value) for value in node.values())
    if isinstance(node, list):
        return any(has_url_key(item) for item in node)
    return False


def apply_required_checks(repo: str, branch: str, rule: dict, wanted: list[str],
                          dry_run: bool, force: bool = False, sign: bool | None = None,
                          keep_switches: bool = False, create: bool = False) -> int:
    """把本地台账推到分支保护，并把改动前的规则存成回滚点。

    这里唯一不能出错的是"空清单"：台账读出来是空（文件没了/全被注释）就当"撤掉所有必需检查"
    推上去，等于自己把保护关掉 ⇒ 必须先拒绝。

    `sign`：`None` = 不动签名开关（带上服务端现值，别让它被整份 PUT 顺手关掉），
    `True/False` = 显式改；改了必须读回来核对，PUT 返回 200 不代表那个开关真生效。
    `keep_switches=True`：不翻服务端上那三个拆证据链的保护开关（默认翻，见 `build_protection_body`）。
    """
    if not wanted:
        print("拒收：本地必需检查清单是空的（文件缺失或全是注释）。"
              "真要撤掉保护请显式操作，不许由一次读空触发。")
        return 1
    current = (rule.get("required_status_checks") or {}).get("contexts") or []
    added = delta_contexts(current, wanted)
    if added and not force:
        ci = load_ci_integrity()
        prs = open_pr_list(repo)
        if prs is None:
            print("拒推：读不到开着的 PR 清单，无法证明新检查不会把别人的 PR 卡死。"
                  "确认无误再加 --force。")
            return 1
        jobs_by_ref: dict[str, list[dict] | None] = {}
        for pr in prs:
            ref = pr.get("headRefOid") or pr.get("headRefName") or ""
            if ref not in jobs_by_ref:
                jobs_by_ref[ref] = remote_workflow_jobs(ci, repo, ref)
        blockers = protection_blockers(prs, jobs_by_ref, added, ci)
        if blockers:
            print(f"拒推：这次要新增 {len(added)} 条必需检查，但 {len(blockers)} 条开着的 PR "
                  "的分支上这些 job 不会跑 ⇒ 设成必需就把它们永久卡住：")
            for line in blockers:
                print(f"  - {line}")
            print("补救：先 `gitflow pr sync <n>` 把 main 并进那个分支（带来 workflow），"
                  "或本次先不加这两条必需。确认要强行加才用 --force。")
            return 1
    blind = [] if create else merge_gate.unreadable_carried(rule, sign, keep_switches)
    if blind and not force:
        print(f"这些开关要沿用服务端现值、现值却读不到：{'、'.join(blind)} ⇒ PUT 是整份替换，"
              "按默认写下去等于把它们关掉（日志里看起来只是“没改这两项”）：")
        for name in blind:
            print(f"  · {name} — 只有读到布尔值才写；读不到不替你猜（先确认 token 有权读 "
                  f"repos/{repo}/branches/{branch}/protection）")
        print("签名那一项也可以点名：--require-signed-commits 会显式写开。明知要按默认写下去才用 --force。")
        return 1
    body = build_protection_body(rule, wanted, sign, keep_switches)
    if create:
        # 分支原本一条保护都没有 ⇒ 没有“现值”可沿用，判据表的安全值就是写入值。
        for name, safe in sorted(merge_gate.SAFE_SWITCHES.items()):
            body[name] = safe
    flips = (sorted(merge_gate.SAFE_SWITCHES.items()) if create
             else [] if keep_switches else merge_gate.switch_flips(rule))
    want_sign = bool(body["required_signatures"])
    if dry_run:
        print(f"dry-run：将把 {len(wanted)} 条必需检查写入 {repo}:{branch}")
        for context in wanted:
            print(f"  + {context}")
        print(f"  required_signatures → {'开' if want_sign else '关'}"
              + ("（沿用服务端现值）" if sign is None else "（这次显式改）"))
        for name, safe in flips:
            print(f"  {name} → {'开' if safe else '关'}"
                  + ("（这条分支原本没有保护 ⇒ 按判据表写安全值）" if create else
                     "（服务端现值会拆证据链，这次顺手翻回；要保留加 --keep-server-switches）"))
        return 0
    stamp = time.strftime("%Y%m%dT%H%M%SZ", time.gmtime())
    rollback = pathlib.Path(tempfile.gettempdir()) / f"protection_before_{repo.replace('/', '_')}_{stamp}.json"
    rollback.write_text(json.dumps(rule, ensure_ascii=False, indent=1), encoding="utf-8")
    payload = tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".json", delete=False)
    try:
        json.dump(body, payload, ensure_ascii=False)
        payload.close()
        result = gh(["api", "-X", "PUT", f"repos/{repo}/branches/{branch}/protection",
                     "--input", payload.name])
    finally:
        pathlib.Path(payload.name).unlink(missing_ok=True)
    if result.returncode != 0:
        print(f"写入失败（回滚点在 {rollback}）：{result.stdout.strip()[:600]}")
        return 1
    after = gh(["api", f"repos/{repo}/branches/{branch}/protection/required_status_checks"])
    try:
        data = json.loads(after.stdout) or {}
        got = data.get("contexts") or []
        got_checks = data.get("checks")
    except json.JSONDecodeError:
        print(f"写完读不回，无法核对（回滚点：{rollback}）")
        return 1
    problems = diff_contexts(got, wanted)
    app_problems = diff_check_apps(got_checks, body["required_status_checks"]["checks"])
    if problems or app_problems:
        detail = "、".join(problems + app_problems)
        print(f"写完复核不一致：远端 {len(got)} 条｜{detail}（回滚点：{rollback}）")
        return 1
    if flips:
        back = gh(["api", f"repos/{repo}/branches/{branch}/protection"])
        try:
            now = json.loads(back.stdout or "{}")
        except json.JSONDecodeError:
            now = {}
        stale = []
        for name, safe in flips:
            got_switch = merge_gate.switch_enabled(now, name)
            want_txt = "开" if safe else "关"
            got_txt = "读不到" if got_switch is None else ("开" if got_switch else "关")
            if got_switch != safe:
                stale.append(f"{name} 要 {want_txt}、读到 {got_txt}")
        if stale:
            print(f"保护开关没真翻回去：{'、'.join(stale)}"
                  f"（PUT 返回 200 不等于生效；回滚点：{rollback}）")
            return 1
        print(f"已把 {'、'.join(name for name, _ in flips)} "
              + ("按判据表写好并核对过" if create else "翻回安全值并核对过"))
    if sign is not None:
        back = gh(["api", f"repos/{repo}/branches/{branch}/protection/required_signatures"])
        try:
            node = (json.loads(back.stdout or "{}") or {}).get("enabled")
            got_sign = node if isinstance(node, bool) else None
        except json.JSONDecodeError:
            got_sign = None
        if back.returncode != 0 or got_sign is None:
            print(f"签名开关写完读不回（{repo}:{branch}）⇒ 不能算生效（回滚点：{rollback}）")
            return 1
        if got_sign != bool(sign):
            print(f"签名开关写下去没生效：要 {sign}，远端读到 {got_sign}"
                  f"（token 无权或 schema 被忽略；回滚点：{rollback}）")
            return 1
        print(f"required_signatures 已{'开' if got_sign else '关'}并核对过")
    print(f"已写入 {len(got)} 条必需检查；改动前的规则存在 {rollback}")
    return 0


def protect(repo: str, branch: str, apply_changes: bool = False, dry_run: bool = False,
          force: bool = False, sign: bool | None = None, keep_switches: bool = False) -> int:
    info = gh(["api", f"repos/{repo}/branches/{branch}"])
    if info.returncode != 0:
        print(f"查不到分支 {branch}：")
        print(info.stdout[-800:])
        return 1
    try:
        data = json.loads(info.stdout)
    except json.JSONDecodeError:
        print("gh api 输出解析失败")
        return 1
    protected = bool(data.get("protected"))
    print(f"{repo}:{branch} 受保护={protected}")
    if not protected:
        print("提示：这条分支一条保护都没有 ⇒ 服务端对合并零拦截（publish 仍会拒绝直接提交主干，但那只是本地话）。")
        if not apply_changes:
            return 0
        # 这里必须继续往下走：合并那半边把"主干没保护"判红了，修法就不能只报一句"没保护"。
        wanted = read_required_checks(ROOT / ".github" / "required-checks.txt")
        print(f"本地台账 {len(wanted)} 条 ⇒ 给 {repo}:{branch} 新建保护规则")
        return apply_required_checks(repo, branch, {}, wanted, dry_run, force, sign,
                                     keep_switches, create=True)
    rules = gh(["api", f"repos/{repo}/branches/{branch}/protection"])
    if rules.returncode != 0:
        print("（有保护，但当前 token 无权读规则详情）")
        return 0
    try:
        rule = json.loads(rules.stdout)
    except json.JSONDecodeError:
        return 0
    checks = (rule.get("required_status_checks") or {}).get("contexts") or []
    reviews = (rule.get("required_pull_request_reviews") or {}).get("required_approving_review_count")
    print(f"  必需检查：{', '.join(checks) if checks else '（无）'}")
    print(f"  必需审批数：{reviews if reviews is not None else '（无）'}")
    print(f"  强制直推：{merge_gate.switch_reading(rule, 'enforce_admins')}")
    print(f"  提交必须签名：{merge_gate.switch_reading(rule, 'required_signatures')}")
    risky = [name for name, _ in merge_gate.switch_flips(rule)]
    if risky:
        print(f"  保护开关翻了脸：{'、'.join(risky)} ⇒ --apply 会把它们翻回安全值"
              "（要保留现值加 --keep-server-switches）")
    if apply_changes:
        wanted = read_required_checks(ROOT / ".github" / "required-checks.txt")
        print(f"本地台账 {len(wanted)} 条 ⇒ 推送到 {repo}:{branch}")
        return apply_required_checks(repo, branch, rule, wanted, dry_run, force, sign, keep_switches)
    if sign is not None:
        print("注意：--require-signed-commits 要配 --apply 才写；这里只报了现状态。")
    return 0


def branch_prune_remote(repo: str, base: str, remote: str, apply_changes: bool) -> int:
    listing = git(["branch", "-r", "--merged", f"{remote}/{base}", "--format=%(refname:short)"])
    names = []
    for line in listing.stdout.splitlines():
        name = line.strip()
        if not name or name.endswith("/HEAD"):
            continue
        short = name.split("/", 1)[-1]
        if short in PROTECTED or short == base:
            continue
        names.append(short)
    if not names:
        print(f"没有已并入 {remote}/{base} 的远端分支")
        return 0
    candidates: list[str] = []
    for name in sorted(set(names)):
        merged_pr = gh(["pr", "list", "--repo", repo, "--head", name, "--state", "merged",
                        "--json", "number", "--limit", "1"])
        if merged_pr.returncode == 0 and merged_pr.stdout.strip() not in ("", "[]"):
            candidates.append(name)
    if not candidates:
        print("有已并入的远端分支，但没有 MERGED 的 PR 记录（不删，避免误删他人分支）")
        return 0
    for name in candidates:
        print(f"  {'删除' if apply_changes else '候选'} 远端 {name}")
    if not apply_changes:
        print(f"dry-run：加 --apply 才会删这 {len(candidates)} 个远端分支")
        return 0
    failed = 0
    for name in candidates:
        result = git(["push", remote, "--delete", name])
        print(f"$ git push {remote} --delete {name} … rc={result.returncode}")
        if result.returncode != 0:
            failed += 1
    return 1 if failed else 0


def pr_list_payload(repo: str) -> list[dict]:
    listing = gh(["pr", "list", "--repo", repo, "--state", "open", "--limit", "100", "--json",
                  "number,title,headRefName,baseRefName,isDraft,updatedAt,mergeable,statusCheckRollup,files"])
    if listing.returncode != 0:
        print(listing.stdout[-1000:])
        return []
    try:
        return json.loads(listing.stdout or "[]")
    except json.JSONDecodeError:
        print("gh 输出解析失败")
        return []


def pr_triage(repo: str, stale_days: int, as_json: bool, apply_changes: bool) -> int:
    prs = pr_list_payload(repo)
    if not prs:
        print("没有 open PR")
        return 0
    required = []
    required_file = ROOT / ".github" / "required-checks.txt"
    if required_file.is_file():
        required = [
            line.strip()
            for line in required_file.read_text(encoding="utf-8").splitlines()
            if line.strip() and not line.strip().startswith("#")
        ]
    now = time.time()
    rows = []
    for pr in prs:
        others = [other for other in prs if other["number"] != pr["number"]]
        rows.append({"pr": pr, "labels": classify_pr(pr, now, stale_days, required, others)})
    if as_json:
        print(json.dumps(
            [{"number": row["pr"]["number"], "title": row["pr"]["title"],
              "branch": row["pr"]["headRefName"], "labels": row["labels"]} for row in rows],
            ensure_ascii=False, indent=1,
        ))
        return 0
    actionable = 0
    for row in rows:
        pr = row["pr"]
        labels = row["labels"] or ["ok"]
        print(f"#{pr['number']:<4} {pr['headRefName']:<40} [{', '.join(labels)}] {pr['title'][:50]}")
        if set(labels) & {"stale", "conflicting", "missing-required-check"}:
            actionable += 1
    print(f"\n可动作 {actionable} / 共 {len(rows)}")
    if actionable and not apply_changes:
        print("dry-run：对可动作项跑 `gitflow pr sync <编号>` 把 main 合进分支（不 force、不改写历史）；"
              "`--apply` 会逐个执行")
        return 0
    if apply_changes:
        for row in rows:
            if set(row["labels"]) & {"stale", "conflicting", "missing-required-check"}:
                print(f"== 同步 #{row['pr']['number']}（{row['pr']['headRefName']}）")
                if pr_sync(repo, str(row["pr"]["number"])) != 0:
                    print("  失败，停下（后面不继续动）")
                    return 1
    return 0


CONFLICT_RECORD = re.compile(r"^\s+(?:base|our|their|ancestor)\s+\d{6}\s+[0-9a-f]+\s+(\S.*)$")


def merge_tree_conflicts(text: str) -> list[str]:
    """从 `git merge-tree <base> <ours> <theirs>` 的输出里抠出冲突文件。

    "changed in both" 只是**块头**，路径在紧随其后的 base/our/their 三行里——
    只印块头等于什么都没点名（第一版就是这样：预览说"会冲突"却不说是哪几个文件）。
    """
    paths: list[str] = []
    in_block = False
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.endswith("in both") or stripped.startswith("<<<<<<<"):
            in_block = True
            continue
        if not in_block:
            continue
        match = CONFLICT_RECORD.match(line)
        if match:
            if match.group(1) not in paths:
                paths.append(match.group(1))
        elif line[:1] not in (" ", "\t"):
            in_block = False
    return paths


OID_RE = re.compile(r"^[0-9a-f]{40}$")


def merge_preview(modern_rc: int, modern_out: str, legacy_out: str) -> tuple[bool, list[str], str]:
    """这次合并会不会冲突、冲突在哪些文件、用的哪种 merge-tree 口径。

    老式 `git merge-tree <base> <ours> <theirs>` 的 `changed in both` 只是块头，
    而且**两边都改过但能自动合并的文件也打这块** ⇒ 拿它判冲突会过度报警
    （#198/#199 就被它报成"有真冲突"，实际干净合上了）。
    所以优先 `--write-tree`（rc≠0 才是真冲突，oid 之后是冲突文件名），不可用才退回老口径。
    """
    lines = [line for line in modern_out.splitlines() if line.strip()]
    if lines and OID_RE.fullmatch(lines[0].strip()) and modern_rc in (0, 1):
        paths = [line.strip() for line in lines[1:]
                 if not line.strip().startswith(("Auto-merging", "CONFLICT"))]
        return (modern_rc != 0 or bool(paths)), paths, "write-tree"
    paths = merge_tree_conflicts(legacy_out)
    return bool(paths) or "in both" in legacy_out, paths, "legacy"


def pr_sync(repo: str, number: str, dry_run: bool = False) -> int:
    """把 main merge 进 PR 分支并 push：不改写历史，不动别人的提交。"""
    view = gh(["pr", "view", number, "--repo", repo, "--json", "headRefName,number"])
    if view.returncode != 0:
        print(view.stdout[-1000:])
        return 1
    try:
        branch = json.loads(view.stdout)["headRefName"]
    except (json.JSONDecodeError, KeyError):
        print("解析 PR 分支失败")
        return 1
    base = detect_base(detect_remote())
    if dry_run:
        # 只预览冲突：merge-tree 不碰工作树，也不产生提交
        git(["fetch", "origin", base])
        base_sha = git(["rev-parse", f"origin/{base}"]).stdout.strip()
        branch_sha = git(["rev-parse", f"origin/{branch}"]).stdout.strip()
        if not branch_sha:
            print(f"拉不到 origin/{branch}（先 push 或 fetch）")
            return 1
        merge_base = git(["merge-base", base_sha, branch_sha]).stdout.strip() or base_sha
        modern = git(["merge-tree", "--write-tree", "--name-only", base_sha, branch_sha])
        legacy = git(["merge-tree", merge_base, base_sha, branch_sha])
        conflicted, conflicts, how = merge_preview(modern.returncode, modern.stdout, legacy.stdout)
        if conflicted:
            print(f"预览：把 {base} 合进 {branch} 会冲突（{len(conflicts)} 个文件，口径 {how}）")
            for path in conflicts[:12]:
                print(f"  - {path}")
            if not conflicts:
                print("  （merge-tree 说有冲突但没解析出文件名，原文前几行：）")
                raw = modern.stdout if how == "write-tree" else legacy.stdout
                for line in raw.splitlines()[:6]:
                    print(f"    {line}")
            return 1
        print(f"预览：把 {base} 合进 {branch} 无冲突（口径 {how}）")
        return 0
    # 分支可能正被另一个 worktree 占用（多会话常态）：在**那里**操作，不强行 checkout
    worktrees = parse_worktrees(git(["worktree", "list", "--porcelain"]).stdout)
    host = next((entry.get("path") for entry in worktrees if entry.get("branch") == branch), "")
    workdir = pathlib.Path(host) if host else ROOT
    if host and workdir.resolve() != ROOT.resolve():
        print(f"分支在另一个 worktree：{workdir}（就在那里操作）")
    dirty = [line for line in git(["status", "--porcelain"], workdir).stdout.splitlines() if line.strip()]
    if dirty:
        print(f"拒绝：{workdir} 有未提交改动（先提交或清理）")
        return 2
    original = git(["rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip() if not host else ""

    def run(actions: list[list[str]]) -> int:
        for command in actions:
            result = git(command[1:], workdir)
            print(f"$ {' '.join(command[:3])} … rc={result.returncode}")
            if result.returncode == 0:
                continue
            if command[1] == "merge" and command[2] != "--ff-only":
                conflicted = [
                    line for line in git(["diff", "--name-only", "--diff-filter=U"], workdir).stdout.splitlines()
                    if line.strip()
                ]
                print("合并冲突，已 abort（分支保持原样）：")
                for name in conflicted:
                    print(f"  {name}")
                git(["merge", "--abort"], workdir)
            if original:
                git(["checkout", original])
            print(result.stdout[-800:])
            return 1
        return 0

    head = [["git", "fetch", "origin", base]]
    if not host:
        head.append(["git", "checkout", branch])
    if run(head) != 0:
        return 1
    # 分支可能被别的会话推过：先比远端头，别拿过期的本地头去 merge/push（#1057 因此本地绿、push 被拒、证据作废）
    remote_sha = git(["rev-parse", "--verify", "--quiet", f"origin/{branch}"], workdir).stdout.strip()
    local_sha = git(["rev-parse", "--verify", "--quiet", "HEAD"], workdir).stdout.strip()
    tail: list[list[str]] = []
    if remote_sha and local_sha and remote_sha != local_sha:
        if git(["merge-base", "--is-ancestor", local_sha, remote_sha], workdir).returncode != 0:
            print(f"FAIL 判红：{branch} 这里在 {local_sha[:12]}、远端在 {remote_sha[:12]} ⇒ 已分叉，不猜也不 force-push")
            print(f"  先看差距：git -C {workdir} log --oneline HEAD..origin/{branch}，人工对齐后再重跑")
            if original:
                git(["checkout", original])
            return 1
        print(f"远端 {branch} 比这里新（{local_sha[:12]} → {remote_sha[:12]}）⇒ 先无分叉跟上，再合主干")
        tail.append(["git", "merge", "--ff-only", f"origin/{branch}"])
    tail += [
        ["git", "merge", f"origin/{base}", "--no-edit"],
        ["git", "push", "origin", branch],
    ]
    if run(tail) != 0:
        return 1
    print(f"已把 {base} 合入 #{number}（{branch}）并推送")
    return 0


def dco(range_text: str) -> int:
    text = git(["log", "--format=%H%x1f%B%x1e", range_text]).stdout
    missing = missing_signoff(text)
    if missing:
        print(f"缺 Signed-off-by 的提交（{len(missing)} 个）：")
        for sha in missing:
            print(f"  {sha}")
        print("补救：git rebase --signoff <range>  （或后续提交用 git commit -s）")
        return 1
    print(f"DCO：{range_text} 范围内所有提交都有 Signed-off-by")
    return 0


def judge_runs(buckets: dict[tuple[str, str], list[dict]], detail, budget: int = 10) -> tuple[list[dict], list[str]]:
    """把「同一提交的多次运行」逐个取 job 明细。返回（可判的行, 没判到的理由）。

    取不到 / 看不懂 / 超预算都不能静默 `continue`：以前这么跳过之后，收尾那句
    「没有发现同提交结论不一致的 job」会把没看的组算成「看过且一致」。
    """
    rows: list[dict] = []
    unjudged: list[str] = []
    fetched = 0
    for (sha, workflow), group in buckets.items():
        if len(group) < 2:
            continue
        label = f"{sha[:8]}/{workflow or '?'}"
        for index, run in enumerate(group):
            if fetched >= budget:
                unjudged.append(f"{label}: 后 {len(group) - index} 个 run 超出明细预算（上限 {budget} 次 run view）")
                break
            code, text = detail(run)
            fetched += 1
            if code != 0:
                unjudged.append(f"{label}/#{run['databaseId']}: 取 job 明细失败（gh rc={code}）")
                continue
            try:
                jobs = {job["name"]: job.get("conclusion") or "pending" for job in json.loads(text)["jobs"]}
            except (json.JSONDecodeError, KeyError, TypeError):
                unjudged.append(f"{label}/#{run['databaseId']}: job 明细解析不出来（gh 的输出形状变了？）")
                continue
            rows.append({"sha": sha, "workflow": workflow, "run": run["databaseId"], "jobs": jobs})
    return rows, unjudged


def flake_report(runs: int, rows: list[dict], unjudged: list[str]) -> tuple[int, list[str]]:
    """flake 的判决：返回（退出码, 要打印的行）。没判到的地方不许被算成「看过且一致」。"""
    lines: list[str] = []
    if unjudged:
        lines.append(f"未判 {len(unjudged)} 处 —— 不能说「没有发现不一致」：")
        lines += [f"  {line}" for line in unjudged[:10]]
    groups = flaky_groups(rows)
    if groups:
        for group in groups:
            lines.append(f"{group['sha']}（{group['workflow']}，{group['retries']} 次运行）不稳定：")
            for name, conclusions in group["unstable"].items():
                lines.append(f"  {name}: {', '.join(map(str, conclusions))}")
        return 0, lines
    if unjudged:
        return 1, lines
    lines.append(f"最近 {runs} 次运行里，没有发现同提交结论不一致的 job（{len(rows)} 个 run 有明细可判）")
    return 0, lines


def flaky(repo: str, limit: int) -> int:
    listing = gh(["run", "list", "--repo", repo, "--limit", str(limit), "--json",
                  "databaseId,headSha,workflowName,conclusion"])
    if listing.returncode != 0:
        print(listing.stdout[-1000:])
        return 1
    try:
        runs = json.loads(listing.stdout or "[]")
    except json.JSONDecodeError:
        print("gh 输出解析失败")
        return 1
    buckets: dict[tuple[str, str], list[dict]] = {}
    for run in runs:
        buckets.setdefault((run["headSha"], run.get("workflowName", "")), []).append(run)

    def detail(run: dict) -> tuple[int, str]:
        out = gh(["run", "view", str(run["databaseId"]), "--repo", repo, "--json", "jobs"])
        return out.returncode, out.stdout

    rows, unjudged = judge_runs(buckets, detail)
    code, lines = flake_report(len(runs), rows, unjudged)
    for line in lines:
        print(line)
    return code



def queue_status(repo: str) -> int:
    listing = gh(["api", f"repos/{repo}/rulesets"])
    if listing.returncode != 0:
        print("读不到 rulesets（可能没开 rulesets 或权限不足）：")
        print(listing.stdout[-500:])
        return 1
    try:
        rulesets = json.loads(listing.stdout or "[]")
    except json.JSONDecodeError:
        print("rulesets 解析失败")
        return 1
    found = []
    for item in rulesets:
        detail = gh(["api", f"repos/{repo}/rulesets/{item['id']}"])
        if detail.returncode != 0:
            continue
        try:
            rules = json.loads(detail.stdout).get("rules", [])
        except json.JSONDecodeError:
            continue
        if any(rule.get("type") == "merge_queue" for rule in rules):
            found.append(item.get("name", item["id"]))
    if found:
        print(f"merge queue：已开启（ruleset: {', '.join(map(str, found))}）")
        print("注意：之后合并要走队列（`gh pr merge --merge-queue`），普通 merge 会被拒。")
        return 0
    print("merge queue：未开启")
    print("开启前先想清楚：合并会变成排队执行，`gitflow merge` 需要改用 --merge-queue；")
    print("建议做法：新建 ruleset（target=branch, 只对 main），加 merge_queue 规则，然后在 PR 上试一次。")
    return 0


def diagnose(pr: str, repo: str) -> int:
    """把失败检查的**地址**逐条列出来：检查名 → 运行链接 → 失败日志尾部。"""
    view = gh(["pr", "view", pr, "--repo", repo, "--json", "number,title,headRefName,statusCheckRollup"])
    if view.returncode != 0:
        print(view.stdout[-1000:])
        return 1
    data = json.loads(view.stdout)
    print(f"#{data['number']} {data['title']}｜分支 {data['headRefName']}｜{repo}")
    bad = failed_checks(data.get("statusCheckRollup") or [])
    if not bad:
        print("没有失败检查（可能还在跑）")
        return 0
    for check in bad:
        print(f"- 失败：{check.get('name')} [{check.get('conclusion')}]")
        url = check.get("detailsUrl") or ""
        print(f"  地址：{url}")
        match = re.search(r"/runs/(\d+)", url)
        if match:
            logs = gh(["run", "view", match.group(1), "--repo", repo, "--log-failed"])
            tail = [line for line in logs.stdout.splitlines() if line.strip()][-20:]
            for line in tail:
                print("  | " + line[:300])
    return 1


def secret_scan(root: pathlib.Path, files: list[str]) -> list[str]:
    """返回命中说明；空列表表示干净。只扫**要点名提交的这几个文件**。"""
    hits: list[str] = []
    for name in files:
        path = root / name
        if path.name in SECRET_FILE_NAMES or path.name == ".env" or path.name.startswith(".env."):
            hits.append(f"{name}: 按文件名判为敏感文件")
            continue
        if not path.is_file():
            hits.append(f"{name}: 文件不存在")
            continue
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError as exc:
            hits.append(f"{name}: 读不了（{exc}）")
            continue
        lines = text.splitlines()
        for index, line in enumerate(lines):
            # 与 scripts/secret_scan.py 同口径：本行或上一行带显式豁免标记就跳过
            if ALLOW_MARKER in line or (index > 0 and ALLOW_MARKER in lines[index - 1]):
                continue
            for pattern, label in SECRET_PATTERNS:
                if pattern.search(line):
                    hits.append(f"{name}:{index + 1}: 命中 {label}")
    return hits


def base_ok(root: pathlib.Path, files: list[str]) -> list[str]:
    problems: list[str] = []
    if not files:
        problems.append("必须显式点名要提交的文件（--files）；不做 git add -A")
    for name in files:
        posix = pathlib.PurePosixPath(name)
        if ".." in posix.parts or posix.is_absolute() or pathlib.Path(name).is_absolute():
            problems.append(f"{name}: 不许跳出仓库")
    top = git(["rev-parse", "--show-toplevel"], root)
    if top.returncode != 0:
        problems.append("不在 git 仓库里")
    return problems


def resolve_branch(args: dict, current: str) -> str:
    """要发的分支名：`--branch` 优先，否则用当前分支；当前在主干 ⇒ 空串（调用方必须拒绝）。"""
    if args["branch"]:
        return args["branch"]
    return "" if current in ("main", "master") else current


def plan(args: dict, branch: str, index: str = "staged", has_pr: bool = False) -> list[list[str]]:
    """把要执行的东西列出来 —— dry-run、自测、真正执行共用这一份口径。

    以前 dry-run 走这里、执行走 `publish_steps`，于是两边各写了一遍序列：没给 `--branch` 时
    dry-run 打印的分支名是**空的**（真实执行才从 HEAD 解析），commit 也永远排上（真实执行会按索引
    跳过）。"将执行"三个字说的和做的不是同一件事，比不打印更糟。
    """
    commands: list[list[str]] = [["git", "add", "--", *args["files"]]]
    commands += publish_steps(args, branch, index, "<message-file>", has_pr)
    if not args["no_merge"]:
        commands.append(["gh", "pr", "checks", "--repo", args["repo"], branch, "--watch"])
        commands.append(["gh", "pr", "merge", "--repo", args["repo"], branch, "--squash"])
        commands.append(["gh", "api", "-X", "DELETE",
                         f"repos/{args['repo']}/git/refs/heads/{branch}"])
    return commands


def index_verdict(rc: int) -> tuple[str, str]:
    """`git diff --cached --quiet` 的退出码 → 索引里有没有东西可提交。

    只看退出码，不解析 commit 的输出文字：中文 Windows 上 git 那句是本地化的
    （「无文件要提交，干净的工作区」），英文机器上是 "nothing to commit"，
    拿字符串判「没东西可提交」在两边必错一边。
    """
    if rc == 0:
        return "empty", "索引里没有新改动 ⇒ 改动大概已经提交过"
    if rc == 1:
        return "staged", "索引里有改动 ⇒ 要提交"
    return "unreadable", f"读不到索引状态（rc={rc}）⇒ 不猜，停下来"


def publish_steps(args: dict, branch: str, index: str, message_file: str,
                  has_pr: bool) -> list[list[str]]:
    """publish 真正要执行的命令序列；git add 已在探测索引前单独跑过，故这里不列它。

    index 为空时不排 commit：改动已经在分支上提交过是 publish 的正常用法，不是错误，
    后面的 push / pr create 照旧要跑。
    """
    commands: list[list[str]] = []
    if index != "empty":
        commands.append(["git", "commit", "-F", message_file])
    commands.append(["git", "push", "-u", args["remote"], branch])
    if not has_pr:
        commands.append([
            "gh", "pr", "create", "--repo", args["repo"], "--base", args["base"], "--head", branch,
            "--title", args["title"], "--body-file", args["body_file"] or message_file,
        ])
    return commands


def publish(args: dict) -> int:
    problems = base_ok(ROOT, args["files"])
    if not problems:
        problems += repo_problems(args["repo"])
        if args["branch"]:
            problems += branch_problems(args["branch"])
        outside = staged_outside(ROOT, args["files"])
        if outside:
            problems.append(
                "索引里已有不在本次列表的文件（提交会带上它们）：" + ", ".join(outside)
            )
    hits = secret_scan(ROOT, args["files"]) if not problems else []
    if problems or hits:
        for line in problems + hits:
            print(f"拒绝：{line}")
        return 1
    current = git(["rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip()
    branch = resolve_branch(args, current)
    if not branch:
        print("拒绝：当前在主干上，必须给 --branch（不做直接在 main 上提交）")
        return 1
    if args["dry_run"]:
        print(f"dry-run：将执行（分支 {branch}）")
        for command in plan(args, branch):
            print("  " + " ".join(command))
        print("  索引里没有新改动时会跳过 commit（git diff --cached --quiet 判），照样推送与开 PR")
        print("  该分支已有 open PR 时会跳过 gh pr create（gh pr list --head 判）")
        return 0

    if branch == current:
        pass
    elif branch in git(["branch", "--list", branch]).stdout:
        print(f"拒绝：分支已存在：{branch}")
        return 1
    else:
        created = git(["checkout", "-b", branch])
        if created.returncode != 0:
            print(created.stdout[-1000:])
            return 1

    message = args["title"] + "\n"
    if args["body_file"]:
        body = (ROOT / args["body_file"]).read_text(encoding="utf-8")
        message += "\n" + body

    existing = gh(["pr", "list", "--repo", args["repo"], "--head", branch, "--state", "open", "--json", "number"])
    has_pr = existing.returncode == 0 and existing.stdout.strip() not in ("", "[]")
    staged = git(["add", "--", *args["files"]])
    print(f"$ git add -- … rc={staged.returncode}")
    if staged.returncode != 0:
        print(staged.stdout[-2000:])
        return 1
    # 先问索引里有没有东西，再决定排不排 commit：改动已经在分支上提交过（reset --soft 之后
    # 再 publish、或提交后补了个说明再 publish）是正常用法，`git commit` 那句本地化输出
    # 不是错误，不能让整条「提交→推送→开 PR→等 CI→合并」在这里断掉。
    probe = git(["diff", "--cached", "--quiet"])
    kind, note = index_verdict(probe.returncode)
    if kind == "unreadable":
        print(f"拒绝：{note}")
        return 1
    print(f"$ git diff --cached --quiet … rc={probe.returncode} ⇒ {kind}（{note}）")
    if kind == "empty":
        print("  跳过 commit，直接把已有提交推上去")

    with tempfile.NamedTemporaryFile("w", encoding="utf-8", suffix=".txt", delete=False) as handle:
        handle.write(message)
        message_file = handle.name

    steps = publish_steps(args, branch, kind, message_file, has_pr)
    if has_pr:
        print("该分支已有 open PR：跳过 create，直接等 CI")
    try:
        for command in steps:
            result = git(command[1:]) if command[0] == "git" else gh(command[1:])
            print(f"$ {' '.join(command[:3])} … rc={result.returncode}")
            if result.returncode != 0:
                print(result.stdout[-2000:])
                return 1
    finally:
        pathlib.Path(message_file).unlink(missing_ok=True)
    if args["no_merge"]:
        print("已开 PR（--no-merge）：等 CI，绿了自己合或再来一次 gitflow merge")
        return 0
    return watch_and_merge(branch, args["repo"], allow_gap=merge_gate.protection_gap_pass(False),
                       log_prefix="publish")


def checks_not_yet(output: str) -> bool:
    """检查还没注册时 gh 会说 no checks reported——这是竞态，不是失败。"""
    lowered = output.lower()
    return "no checks reported" in lowered or "no checks" in lowered


def pr_number_for_branch(repo: str, branch: str) -> str:
    """分支 → 它那一个 open PR 的编号。

    查不到、读不到、或有多个 ⇒ 返回空串：自动同步只认唯一解，
    **猜一个编号去同步 = 可能动到别人的 PR**。
    """
    prs = open_pr_list(repo)
    if prs is None:
        return ""
    hits = [str(pr.get("number")) for pr in prs
            if isinstance(pr, dict) and pr.get("headRefName") == branch]
    return hits[0] if len(hits) == 1 else ""

def wait_for_checks(repo: str, branch: str, attempts: int = 40, pause: int = 15) -> int:
    """等检查**注册**（不是等它们绿）：pending 时 gh 返回非零(8)，那也算已注册。

    真正的通过/失败交给后面的 `gh pr checks --watch` 判。
    """
    for index in range(attempts):
        rows, state = check_rows(repo, branch)
        if rows and state == "":
            return 0
        if "形状不认识" in state:
            print("checks 输出形状不认识 ⇒ 判红（这不是竞态，重试不会变好）：" + state)
            return 1
        if state and state != "none":
            print("读 checks 失败：" + state + "（继续等，超时则判红）")
        if index == 0:
            print("检查还没注册，先等它们出现…")
        time.sleep(pause)
    print(f"等检查出现超时（{attempts} 次 × {pause} 秒）")
    return 1


def has_pending(output: str) -> bool:
    lowered = output.lower()
    return "pending" in lowered or "in_progress" in lowered or "queued" in lowered


def check_rows(repo: str, branch: str) -> tuple[list[dict], str]:
    """用 `gh pr checks --json name,bucket,link` 拿结构化行，返回 (行, 状态说明)。

    状态说明三种：""=正常；"none"=还没注册（刚 push 的竞态，要继续等）；其他=读取失败的原因。
    为什么非用 JSON：对齐表格的**名字列可能是空的**——今天真撞上一次，那条行的 URL 落到第一列、
    空串被当成状态列，于是一条 completed/success 的检查被判成"未知状态"，合并被永久卡住。
    解析表格等于把判断建在别人的排版上。
    为什么带 `link`：容量重跑要知道「这条红检查属于哪个 run」，而这个编号只在 URL 里；
    run 级结论筛不出来（见 `rerun_capacity_runs`）。判据本身不读 link。
    """
    result = gh(["pr", "checks", "--repo", repo, branch, "--json", "name,bucket,link"])
    body = (result.stdout or "").strip()
    if checks_not_yet(body):
        return [], "none"
    if result.returncode != 0 and not body:
        return [], "gh pr checks 返回码 " + str(result.returncode) + " 且没有输出"
    try:
        rows = json.loads(body)
    except json.JSONDecodeError:
        return [], "checks 输出不是 JSON（形状不认识）：" + body[:120]
    if not isinstance(rows, list):
        return [], "checks 返回的不是数组（形状不认识）"
    return [row for row in rows if isinstance(row, dict)], ""


def pr_evidence(repo: str, branch: str) -> tuple[str, str]:
    """分支 → (它 open PR 的 head SHA, base 分支名)；读不到就都给空串。

    空串表示“证据没读到”，不表示“没通过”：调用处只在**两次读数对不上**时判红，
    不把偶发的 gh 失败当代码问题（那会把合并卡死在别人机器上）。
    """
    result = gh(["pr", "list", "--repo", repo, "--head", branch, "--state", "open",
                 "--json", "headRefOid,baseRefName"])
    if result.returncode != 0:
        return "", ""
    try:
        rows = json.loads(result.stdout or "[]")
    except json.JSONDecodeError:
        return "", ""
    if not isinstance(rows, list) or len(rows) != 1 or not isinstance(rows[0], dict):
        return "", ""
    row = rows[0]
    return str(row.get("headRefOid") or ""), str(row.get("baseRefName") or "")


def required_ledger(repo: str, base_ref: str) -> tuple[list[str], str]:
    """必需检查台账读 **base 分支那一份**，不读 PR 自带的那份；返回 (清单, 来源说明)。

    读 PR 的那份等于让被审代码自己定要求：`.github/required-checks.txt` 删两行，
    那两道门就“没被要求过”了——和更新链一样，判定者不取载荷。
    base 读不到时退回本地工作树那份（只在本仓），并在来源里明说是退路。
    """
    rel = ".github/required-checks.txt"
    if base_ref:
        result = gh(["api", "-H", "Accept: application/vnd.github.raw+json",
                     f"repos/{repo}/contents/{rel}?ref={base_ref}"])
        if result.returncode == 0 and result.stdout.strip():
            return parse_required_checks(result.stdout), f"{repo}@{base_ref}"
    if repo == detect_repo() and (ROOT / rel).is_file():
        return read_required_checks(ROOT / rel), "本地工作树（base 读不到时的退路）"
    return [], f"{repo} 的必需检查台账读不到"


def legacy_unsigned_tags(repo: str, base_ref: str) -> tuple[list[str], str, str]:
    """历史未签名 tag 的豁免名单 ⇒ (名字, 状态, 来源说明)。状态见 `merge_gate.tag_gate`。

    三态不能塌成两态：`missing`（确实没这个文件）判红是有修法可查的，`unreadable`（gh 抖动、
    无权）判红会把所有人的合并卡在一次网络故障上——同 `protection_evidence` 的口径。
    名单只认 base 分支那份：读 PR 自带的那份等于让被审代码自己决定豁免谁（同 `required_ledger`）。
    """
    rel = ".github/legacy-unsigned-tags.txt"
    if base_ref:
        result = gh(["api", "-H", "Accept: application/vnd.github.raw+json",
                     f"repos/{repo}/contents/{rel}?ref={base_ref}"])
        if result.returncode == 0:
            return merge_gate.legacy_tag_names(result.stdout or ""), "read", f"{repo}@{base_ref}"
        if "HTTP 404" in (result.stdout or ""):
            why, missing = f"{repo}@{base_ref} 没有 {rel}", True
        else:
            why, missing = f"{repo}@{base_ref} 的 {rel} 读不到", False
    else:
        why, missing = "base 分支名读不到", False
    if repo == detect_repo() and (ROOT / rel).is_file() and not missing:
        return (merge_gate.legacy_tag_names((ROOT / rel).read_text(encoding="utf-8")),
                "read", f"本地工作树（{why} ⇒ 退路）")
    return [], ("missing" if missing else "unreadable"), why


def default_branch(repo: str) -> str:
    """仓的默认分支名（只在保护规则读失败时多打一次，用来判 base 是不是主干）。"""
    result = gh(["api", f"repos/{repo}"])
    if result.returncode != 0:
        return ""
    try:
        return str((json.loads(result.stdout or "{}") or {}).get("default_branch") or "")
    except json.JSONDecodeError:
        return ""


def protection_evidence(repo: str, ref: str) -> tuple[dict, str, str, bool | None]:
    """base 分支的保护规则（服务端事实）⇒ (规则, 来源说明, 读数状态, 是否主干)。

    台账说“该跑哪些门”，保护说“GitHub 真不真拦”。只对着台账判等于承认台账可以单方面生效：
    往 `.github/required-checks.txt` 加一行但不推保护，那扇门在服务端从来不存在。
    这里不碰本机 gpg：`git log --format=%G?` 和 `git verify-tag` 会拉起 gpg-agent，
    这台机上它挂着陈旧锁 ⇒ 整条命令卡死；服务端已经把验签结果算好在 `verification` 里。

    状态必须分三种（`read` / `unprotected` / `unreadable`）：保护规则 GET 失败时，
    `404` 既可能是“这条分支一条保护都没有”，也可能是“token 无权看保护”。不问一句就统一记成
    “读不到 ⇒ 只说话不拦”，等于让**删掉保护规则**成为绕过整条服务端门的正门——合并照走，
    日志里只有一句“读不到”。所以失败时再读一次分支自身的 `protected` 字段（普通读权限就够），
    它说 false 就是读到了“没保护”这件事；主干上这是拆链（拦），叠栈的中间分支上是常态（说）。
    """
    if not ref:
        return {}, f"{repo} 的 base 分支名读不到", "unreadable", None
    result = gh(["api", f"repos/{repo}/branches/{ref}/protection"])
    if result.returncode != 0:
        shown = gh(["api", f"repos/{repo}/branches/{ref}"])
        try:
            protected = (json.loads(shown.stdout or "{}") or {}).get("protected")
        except json.JSONDecodeError:
            protected = None
        if shown.returncode != 0 or not isinstance(protected, bool):
            return {}, f"{repo}:{ref} 的保护规则读不到（token 无权或分支不存在）", "unreadable", None
        if protected:
            return {}, f"{repo}:{ref} 受保护但规则详情读不到（token 无权）", "unreadable", None
        trunk = default_branch(repo)
        return ({}, f"{repo}:{ref} 没有保护规则", "unprotected",
                (ref == trunk) if trunk else None)
    try:
        rule = json.loads(result.stdout or "")
    except json.JSONDecodeError:
        return {}, f"{repo}:{ref} 的保护规则不是 JSON（形状不认识）", "unreadable", None
    if not isinstance(rule, dict):
        return {}, f"{repo}:{ref} 的保护规则不是对象（形状不认识）", "unreadable", None
    return rule, f"{repo}:{ref} 的保护规则", "read", None


def remote_tag_evidence(repo: str, limit: int = 3) -> tuple[list[dict], str]:
    """远端最近 limit 个 tag 的验签读数 ⇒ ([{name, kind, verified, reason}], 来源说明)。

    取 gh api 不取 git：本检出一个 tag 都没有（`git tag --list` 空），拉 tag 要写 `.git`；
    而且 gh 的 `git/tags` 直接给 `verification.verified/reason`，判定不依赖本机有没有密钥。
    """
    listing = gh(["api", f"repos/{repo}/tags?per_page={max(1, limit)}"])
    if listing.returncode != 0:
        return [], f"{repo} 的远端 tag 读不到"
    try:
        listed = json.loads(listing.stdout or "[]")
    except json.JSONDecodeError:
        return [], f"{repo} 的 tag 清单不是 JSON（形状不认识）"
    if not isinstance(listed, list):
        return [], f"{repo} 的 tag 清单不是数组（形状不认识）"
    out: list[dict] = []
    for row in listed[:limit]:
        name = str(row.get("name") or "").strip() if isinstance(row, dict) else ""
        if not name:
            continue
        ref = gh(["api", f"repos/{repo}/git/ref/tags/{name}"])
        if ref.returncode != 0:
            out.append({"name": name, "kind": "读不到", "verified": False, "reason": "ref-unreadable"})
            continue
        try:
            obj = (json.loads(ref.stdout or "{}") or {}).get("object") or {}
        except json.JSONDecodeError:
            obj = {}
        if str(obj.get("type")) != "tag":
            out.append({"name": name, "kind": "轻量 tag（没有 tag 对象）",
                        "verified": False, "reason": "lightweight"})
            continue
        tag = gh(["api", f"repos/{repo}/git/tags/{obj.get('sha')}"])
        try:
            ver = (json.loads(tag.stdout or "{}") or {}).get("verification") or {}
        except json.JSONDecodeError:
            ver = {}
        if tag.returncode != 0:
            out.append({"name": name, "kind": "附注 tag", "verified": False, "reason": "unreadable"})
            continue
        out.append({"name": name, "kind": "附注 tag",
                    "verified": bool(ver.get("verified")),
                    "reason": str(ver.get("reason") or "unknown")})
    return out, f"{repo} 最近 {len(out)} 个 tag"


def server_evidence(repo: str, base_ref: str, required: list[str], require_signed_tags: bool,
                    allow_gap: str = "") -> tuple[list[str], list[str]]:
    """服务端那半边的总入口 ⇒ (拦的问题, 要说的话)。一次命令只读一遍，别在轮询里刷 gh。"""
    rule, rule_src, rule_state, is_trunk = protection_evidence(repo, base_ref)
    problems, notes = merge_gate.protection_problems(required, rule, rule_src, rule_state, is_trunk)
    if problems and allow_gap:
        notes = [f"服务端缺口放行（{allow_gap}）⇒ {len(problems)} 条这次不拦，但 GitHub 确实没替你拦："] \
            + [f"  · {line}" for line in problems] + notes
        problems = []
    sig_state = merge_gate.signature_reading(rule)
    legacy, legacy_state, legacy_src = legacy_unsigned_tags(repo, base_ref)
    if require_signed_tags and legacy_state != "read":
        # 点名要拦（--require-signed-tags）时不许被“名单读不到”把口令吞掉：按空名单硬判。
        legacy, legacy_state, legacy_src = [], "read", "点名要拦 ⇒ 不认退路"
    tags, tag_src = remote_tag_evidence(repo, limit=max(3, len(legacy)))
    tag_problems, tag_notes = merge_gate.tag_gate(
        tags, f"{tag_src}，required_signatures={sig_state}",
        merge_gate.tag_enforce(require_signed_tags, rule), legacy, legacy_state,
        f"{legacy_src}（.github/legacy-unsigned-tags.txt）")
    return problems + tag_problems, notes + tag_notes


RUN_ID_IN_LINK = re.compile(r"/actions/runs/(\d+)")
JOB_ID_IN_LINK = re.compile(r"/actions/runs/(\d+)/job/(\d+)")

# 幽灵探查的节奏：**第 1 轮就探一次**，之后每 GHOST_PROBE_EVERY 轮再看一次（默认 3 ⇒ 约 90 秒）。
# 以前写的是「等满 3 轮才开始探」，把「刚 push 那几分钟多数检查真在跑」这个假设当成了
# 「run 一定还在跑」：2026-12-04 #1098 实测 run 早已 completed、格子还挂 pending，26 轮一次没开火。
# 节流的意思留住（别每轮白打 gh），但第一次判断交给 run 自己的读数，不交给墙上轮数。
GHOST_PROBE_EVERY = 3

# `gh pr checks --watch` 自己**没有**超时（`--help` 只有 --interval / --fail-fast），而一条永远
# pending 的幽灵 check 正好是它等不到头的那种形状：2026-12-04 那一晚 18 分钟全卡在这一句，
# 后面的幽灵探查一次都没被执行到 —— 门修得再对也轮不到它开火。给它一个截止时间，到点算
# "没落定"（rc=WATCH_UNSETTLED_RC），交回轮次循环；watch 不再掌握生死。
WATCH_INLINE_WAIT = 90
WATCH_UNSETTLED_RC = 124

# 等检查的节奏：轮次越往后越稀（30 → 60 → 90 封顶），gh 调用能少一半以上。
# 预算不变：总睡眠仍以 attempts×pause 封顶，退避只改「什么时候问」，不改「等多久」——
# 否则 `--wait-minutes 30` 会偷偷变成 60 分钟。截断那一步让最后几轮睡不满，也不会超支。


def settle_delay(pause: int, round_no: int, budget_left: int) -> int:
    """这一轮睡多久：pause × min(3, 轮次)，再被剩余预算截断（≤0 表示预算睡完了）。"""
    if budget_left <= 0:
        return 0
    return min(pause * min(3, max(1, round_no)), budget_left)


def run_completed(repo: str, run_id: str) -> tuple[str, str]:
    """这条 run 还在动吗 ⇒ (格子, 一句话)，格子含义见 `merge_gate.run_done_verdict`。

    一次 `run view` 同时读 status 与 conclusion；判据留在 merge_gate 的纯函数里，这里只管取数。
    """
    seen = gh(["run", "view", run_id, "--repo", repo, "--json", "status,conclusion"])
    if seen.returncode != 0:
        return "unreadable", f"run {run_id} 读不到（rc={seen.returncode}）⇒ 不动它，照旧等"
    try:
        info = json.loads((seen.stdout or "").strip() or "{}")
    except json.JSONDecodeError:
        return "unreadable", f"run {run_id} 的读数形状不认识 ⇒ 不动它"
    return merge_gate.run_done_verdict(info)


def rerun_capacity_runs(repo: str, rows: list[dict], head_sha: str) -> tuple[list[str], list[str]]:
    """重跑「被容量判红的那些检查所属的 run」，返回 (点名, 报错)。

    三条判据，少一条就变成拿重跑掩盖红：
      - run 编号从**那条红检查自己的 link** 里取，不去 run 清单里按结论筛：
        `gh run view 46957753916` 实测 run 级 conclusion 是 `failure`，而里面那个
        `fmt + clippy + test (macos-latest)` job 是 `cancelled`（2026-12-03 PR #1057）。
        按 run 级结论筛的话一条也挑不到，容量事故会被说成代码红。
      - 这条 run 的 `headSha` 必须等于当前 PR 的 head；读不到也算证明不了 ⇒ 不重跑，
        否则重跑的是上一轮、等的却是这一轮的绿。
      - 次数不在这里：调用方给预算（每个 PR 一次）。
    """
    done: list[str] = []
    errs: list[str] = []
    want = head_sha.strip().lower()
    seen: set[str] = set()
    for row in merge_gate.capacity_rows(rows):
        name = (row.get("name") or "").strip() or "(无名检查)"
        link = str(row.get("link") or "")
        found = RUN_ID_IN_LINK.search(link)
        if not found:
            errs.append(f"{name} 的 link 里没有 run 编号（{link[:70] or '空'}）⇒ 不重跑")
            continue
        run_id = found.group(1)
        if run_id in seen:
            continue
        seen.add(run_id)
        viewed = gh(["run", "view", run_id, "--repo", repo, "--json", "headSha,conclusion"])
        if viewed.returncode != 0:
            errs.append(f"run {run_id}（{name}）读不到 head：rc={viewed.returncode} ⇒ "
                        "证明不了它落在当前 head，不重跑")
            continue
        try:
            info = json.loads((viewed.stdout or "").strip() or "{}")
        except json.JSONDecodeError:
            errs.append(f"run {run_id}（{name}）的 head 读数形状不认识："
                        + (viewed.stdout or "").strip()[:80])
            continue
        if not isinstance(info, dict):
            errs.append(f"run {run_id}（{name}）的 head 读数不是对象（形状不认识）")
            continue
        got = str(info.get("headSha") or "").strip().lower()
        if got != want:
            errs.append(f"run {run_id}（{name}）的 head 是 {got[:8] or '空'}，当前 PR head 是 "
                        f"{want[:8] or '空'} ⇒ 不是这一轮，不重跑")
            continue
        # 整轮重跑，不加 `--failed`：run 级结论可以是 failure，但没有一个 job 是 failure ——
        # 那个 macOS job 是 cancelled，`--failed` 在这种 run 上挑不出活儿，等于什么都没重跑。
        again = gh(["run", "rerun", run_id, "--repo", repo])
        if again.returncode != 0:
            errs.append(f"run {run_id}（{name}）重跑失败 rc={again.returncode}："
                        + (again.stdout or "").strip()[:160])
            continue
        done.append(f"run {run_id}（{name}，run 级 conclusion="
                    f"{str(info.get('conclusion') or '空')}）head {got[:8]} 就是当前 head ⇒ 整轮重跑")
    return done, errs


def ghost_candidates(repo: str, rows: list[dict]) -> tuple[list[dict], list[str]]:
    """把 bucket 说 pending 的行查成 (确认的幽灵, 点名话)；只读，不动任何 run。

    为什么要专门查这个（2026-12-03 PR #1069 实测）：workflow run 早已 `completed/success`、
    job 也带着 `conclusion=success`，但它的 **check run 停在 `status=in_progress`**。
    `gh pr checks` 于是永远报 pending —— 既不红也不绿，等待器只会一路睡到超时，
    最后一句「合并超时」把「GitHub 少写了一格」说成「我们的门没跑完」。
    一次调用一行：`actions/jobs/<id>` 里就是那对矛盾的读数，job 编号只在检查自己的 link 里。
    动手前先问那条 run 还在不在动（`run_completed`，一个 run 一次调用）：run 没 completed ⇒
    pending 是常态，一句「还在排队/在跑」说完就等；run 已 completed ⇒ 才去读那一格的 job 结论。
    「真在跑」这一格现在要说出口（每个 PR 一次）：2026-12-04 那一晚缺的就是这句话，
    只能靠 `run_attempt=1` 反推探查到底开火没有。
    """
    hits: list[dict] = []
    says: list[str] = []
    seen: set[str] = set()
    run_cache: dict[str, tuple[str, str]] = {}
    for row in merge_gate.ghost_rows(rows):
        name = merge_gate.ghost_name(row)
        link = str(row.get("link") or "")
        found = JOB_ID_IN_LINK.search(link)
        if not found:
            says.append(f"{name} 的 link 里没有 job 编号（{link[:70] or '空'}）⇒ "
                        "判不了是不是幽灵，照旧等")
            continue
        run_id, job_id = found.group(1), found.group(2)
        if job_id in seen:
            continue
        seen.add(job_id)
        # 先看那条 run 还在不在动：一个 run 一次调用（多条 pending 行同源时不重复打 gh）。
        # run 没 completed ⇒ 它下面挂 pending 是正常的，不该被说成幽灵，也不该去动它的 job。
        if run_id not in run_cache:
            run_cache[run_id] = run_completed(repo, run_id)
        run_kind, run_says = run_cache[run_id]
        if run_kind != "done":
            says.append(f"{name}：{run_says}")
            continue
        got = gh(["api", f"repos/{repo}/actions/jobs/{job_id}"])
        if got.returncode != 0:
            says.append(f"{name} 的 job {job_id} 读不到（rc={got.returncode}）⇒ 不猜它跑没跑完")
            continue
        try:
            job = json.loads((got.stdout or "").strip() or "{}")
        except json.JSONDecodeError:
            says.append(f"{name} 的 job 读数形状不认识：" + (got.stdout or "").strip()[:80])
            continue
        kind, reading = merge_gate.ghost_verdict(job)
        if kind == "ghost":
            # 动手前要这对编号自洽：link 说 job 属于 run R，job 自己的读数也得说它在 R 里。
            # 否则 POST 打到哪条 run 的哪个 job 就由那份 checks 读数说了算 —— 那是拿别人的
            # 数据做写操作，重跑会变成「在同一个仓里挑任意 job 重启」。
            job_run = str(job.get("run_url") or job.get("url") or "")
            inside = RUN_ID_IN_LINK.search(job_run)
            if not inside or inside.group(1) != run_id:
                says.append(f"{name}：job 读数里的 run（{inside.group(1) if inside else '读不到'}）"
                            f"和 link 里的 {run_id} 对不上 ⇒ 不重跑")
                continue
            hits.append({"name": name, "run_id": run_id, "job_id": job_id, "reading": reading})
        elif kind == "red":
            says.append(f"{name}：{reading} ⇒ 这是红被卡住，去 run 里看那条红；"
                        "重跑它等于把真红推迟一轮")
        elif kind == "interrupted":
            says.append(f"{name}：{reading} ⇒ 这里不重跑，被中断的归容量那条路（run 级 rerun）")
        elif kind == "unreadable":
            says.append(f"{name}：{reading} ⇒ 不算幽灵，也不算绿（这不是没跑完的说明）")
    return hits, says


def rerun_ghost_jobs(repo: str, hits: list[dict], head_sha: str) -> tuple[list[str], list[str]]:
    """只重跑幽灵的那一个 job，返回 (回执, 话)。

    重跑前照旧要证明这条 run 落在当前 head 上（与 `rerun_capacity_runs` 同一条理由：
    否则重跑的是上一轮、等的却是这一轮的绿）。用 `actions/jobs/<id>/rerun` 而不是整轮
    `gh run rerun`：整轮会把三平台的 fmt/clippy/test 再跑一遍，为一条卡死的检查花 30 分钟。
    """
    done: list[str] = []
    errs: list[str] = []
    want = head_sha.strip().lower()
    if not hits:
        return done, errs
    if not want:
        return done, ["读不到当前 head ⇒ 证明不了这些幽灵检查属于这一轮，一个 job 都不重跑"]
    for hit in hits:
        viewed = gh(["run", "view", hit["run_id"], "--repo", repo, "--json", "headSha,status"])
        if viewed.returncode != 0:
            errs.append(f"{hit['name']}：run {hit['run_id']} 读不到 head（rc={viewed.returncode}）"
                        "⇒ 不重跑")
            continue
        try:
            info = json.loads((viewed.stdout or "").strip() or "{}")
        except json.JSONDecodeError:
            errs.append(f"{hit['name']}：run {hit['run_id']} 的读数形状不认识"
                        " ⇒ 不重跑")
            continue
        if not isinstance(info, dict):
            errs.append(f"{hit['name']}：run {hit['run_id']} 的读数不是对象（形状不认识）⇒ 不重跑")
            continue
        got = str(info.get("headSha") or "").strip().lower()
        if got != want:
            errs.append(f"{hit['name']}：run {hit['run_id']} 的 head 是 {got[:8] or '空'}，当前 PR head "
                        f"是 {want[:8] or '空'} ⇒ 不是这一轮，不重跑")
            continue
        again = gh(["api", "-X", "POST", f"repos/{repo}/actions/jobs/{hit['job_id']}/rerun"])
        if again.returncode != 0:
            errs.append(f"{hit['name']}：job {hit['job_id']} 重跑失败 rc={again.returncode}："
                        + (again.stdout or "").strip()[:160])
            continue
        done.append(f"job {hit['job_id']}（{hit['name']}，run {hit['run_id']} 的 head {got[:8]} "
                    f"就是当前 head）：{hit['reading']} ⇒ 只重跑这一个 job，不整轮")
    return done, errs


MERGE_LOCK_WAIT = 8
MERGE_LOCK_NAME = "trit-merge.lock"


def round_log_dir() -> tuple[pathlib.Path, str]:
    """等待期读数的落盘位置 + 一句来源话术。

    `TRIT_LOG_DIR`（自测与自定义）> 仓库根的 `.agent/logs`（已在 .gitignore 里，不会撞脏守卫）
    > 临时目录（读不到仓库根时）。第三档要说得出来源，否则人会去 `.agent` 下找一个不在那儿的文件。
    """
    env = (os.environ.get("TRIT_LOG_DIR") or "").strip()
    if env:
        return pathlib.Path(env), "TRIT_LOG_DIR"
    top = git(["rev-parse", "--show-toplevel"]).stdout.strip()
    if top:
        return pathlib.Path(top) / ".agent" / "logs", "仓库根 .agent/logs"
    return pathlib.Path(tempfile.gettempdir()) / "trit-logs", "临时目录（读不到仓库根）"


class WaitLog:
    """等待期间的每轮读数同时写一份到文件：标准输出会被管道吃掉，文件不会。

    为什么要它（L209 的收尾）：调用方是智能体，`cmd 2>&1 | tail -40` 这种写法会把 stdout 连同
    退出码一起吞掉 —— 2026-12-04 那一晚变异门与一次 publish 都是这么"报 exit 0 其实还在跑"的，
    事后连"幽灵探查开火没有"都问不出来，只能靠 `run_attempt=1` 反推。提醒"别用管道"挡不住
    下一次，那就让用了管道也追得回。逐行追加（不开缓冲句柄），所以进程被杀掉时已经说过的那
    些话还在盘上。开不出来不影响判定。
    """

    def __init__(self, prefix: str, branch: str) -> None:
        self.path: pathlib.Path | None = None
        self.where = ""
        try:
            root, src = round_log_dir()
            root.mkdir(parents=True, exist_ok=True)
            # 走 datetime 不走 time：自测把模块 time 换成只有 sleep 的假钟（L200 那一族坑），
            # 文件名戳跟睡多久无关，不该被假钟管着。
            stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
            safe = re.sub(r"[^0-9A-Za-z._-]", "-", (branch or "").strip()) or "detached"
            self.path = root / f"{prefix}-{safe}-{stamp}.log"
            self.where = src
            self.path.write_text("", encoding="utf-8")
        except OSError as exc:
            self.path = None
            self.where = f"日志开不出来（{exc}）⇒ 只走标准输出，不影响判定"

    def note(self, text: str) -> None:
        """只写文件，不打印：给人看的那一份由调用处自己 print，输出格式保持不变。"""
        if self.path is None:
            return
        with contextlib.suppress(OSError):
            with self.path.open("a", encoding="utf-8") as fh:
                fh.write(text + "\n")


def _pid_alive(pid: int) -> bool:
    """这个 pid 还在不在。查不到就当还在：宁可多等一轮，也不许两个 merge 同时动主干。"""
    if pid <= 0:
        return False
    if os.name == "nt":
        import ctypes

        kernel32 = ctypes.windll.kernel32  # type: ignore[attr-defined]
        handle = kernel32.OpenProcess(0x1000, False, pid)  # PROCESS_QUERY_LIMITED_INFORMATION
        if not handle:
            return False
        kernel32.CloseHandle(handle)
        return True
    try:
        os.kill(pid, 0)
    except OSError:
        return False
    return True


def merge_lock_dir(root: pathlib.Path | None = None) -> pathlib.Path:
    """锁放 git-common-dir 下：同一仓库的多个 worktree 共用一把，各树各锁等于没锁。"""
    override = os.environ.get("TRIT_MERGE_LOCK_DIR")
    if override:
        return pathlib.Path(override)
    base = root or ROOT
    out = git(["rev-parse", "--git-common-dir"], base)
    raw = out.stdout.strip() if out.returncode == 0 else ""
    common = pathlib.Path(raw) if raw else base / ".git"
    if raw and not (common.is_absolute() or pathlib.PureWindowsPath(raw).is_absolute()):
        common = base / common
    return common / MERGE_LOCK_NAME


def merge_lock_read(here: pathlib.Path) -> dict | None:
    """锁目录里读到什么就是什么：读不到的键留缺，不填 0（判据要分得开「没有」和「是 0」）。"""
    if not here.exists():
        return None
    holder: dict = {}
    for name, cast in (("pid", int), ("target", str)):
        try:
            text = (here / name).read_text(encoding="utf-8").strip()
        except OSError:
            continue
        if not text:
            continue
        try:
            holder[name] = cast(text)
        except ValueError:
            continue
    return holder


def merge_lock_hold(target: str) -> None:
    here = merge_lock_dir()
    here.mkdir(parents=True, exist_ok=True)
    (here / "pid").write_text(str(os.getpid()), encoding="utf-8")
    (here / "target").write_text(target, encoding="utf-8")


def merge_lock_release() -> None:
    """只放自己攥着的那把：接管过一次之后持有者可能已经不是原来的进程，别人的锁不许顺手删。"""
    here = merge_lock_dir()
    with contextlib.suppress(OSError):
        if (here / "pid").read_text(encoding="utf-8").strip() != str(os.getpid()):
            return
        for name in ("pid", "target"):
            (here / name).unlink(missing_ok=True)
        here.rmdir()


def merge_lock_acquire(target: str, attempts: int = MERGE_LOCK_WAIT, pause: int = 30) -> bool:
    """同仓同一时刻只让一个 merge 动主干；拿不到就返回 False，让调用方把这轮当成「没试过」。

    为什么不无限排队干等：攥着已经审过的证据等，等完 head 早动了，等于白等一轮还多刷一次主干
    （A444 的活锁：并发合并把主干变得比检查跑完还快，谁的 mergeStateStatus 都是 BLOCKED）。
    """
    here = merge_lock_dir()
    allow = os.environ.get("TRIT_MERGE_ALLOW_CONCURRENT") == "1"
    why = ""
    for attempt in range(max(1, attempts)):
        holder = merge_lock_read(here)
        pid = holder.get("pid") if holder else None
        alive = bool(isinstance(pid, int) and pid > 0 and _pid_alive(pid))
        state, why = merge_gate.merge_lock_verdict(holder, alive, allow)
        if state == "forced":
            print("主干单飞跳过：" + why)
            return True
        if state == "take":
            merge_lock_hold(target)
            if why:
                print("  " + why)
            return True
        if attempt % 2 == 0:
            print(f"主干单飞：{why} ⇒ 先不动主干（第 {attempt + 1}/{attempts} 次等）")
        time.sleep(pause)
    print(f"等单飞锁用尽 {attempts} 次还没轮到：{why}")
    return False


GATE_FILE = "scripts/gitflow.py"


def gate_provenance(here: pathlib.Path | None = None) -> tuple[str, str]:
    """手上这份 gitflow.py 相对 main 是哪一份：same / old / new / diverged / local / unknown。

    为什么要读数：合并链的判据长在 gitflow.py 自己里 ⇒ 跑哪份副本就用哪份的门。队列脚本的 cd 停在一个
    旧分支的 worktree 上时，main 早已合并的加固（绑 SHA 合并、合并前复读保护）一条都不生效，而输出看着
    和最新那份一模一样（2026-12-03 实测：跑合并的那份副本落后 main 17 个 commit）。
    比的是 blob 而不是 commit：工作区里改了没提交的门也算数——那正是人当下在用的判据。
    """
    path = pathlib.Path(here) if here else pathlib.Path(__file__).resolve()
    mine = git(["hash-object", str(path)])
    if mine.returncode != 0 or not mine.stdout.strip():
        return "unknown", "手上这份算不出 blob（工作区文件被移走了？）"
    trunk = git(["rev-parse", f"origin/main:{GATE_FILE}"])
    if trunk.returncode != 0 or not trunk.stdout.strip():
        return "unknown", "main 上那份取不到 blob（origin/main 引用不在？）"
    if mine.stdout.strip() == trunk.stdout.strip():
        return "same", ""
    behind = git(["rev-list", "--count", "HEAD..origin/main"])
    ahead = git(["rev-list", "--count", "origin/main..HEAD"])
    text = (behind.stdout.strip() if behind.returncode == 0 else "") + "," + (
        ahead.stdout.strip() if ahead.returncode == 0 else "")
    back, fwd = text.split(",")
    if not back.isdigit() or not fwd.isdigit():
        return "unknown", "读不出与 main 的领先/落后关系"
    if int(back) and int(fwd):
        return "diverged", f"与 main 分叉（本地多 {fwd} 个、少 {back} 个 commit）"
    if int(back):
        return "old", f"落后 main {back} 个 commit"
    if int(fwd):
        return "new", f"比 main 新 {fwd} 个 commit（用的是还没合并的判据）"
    return "local", "同一个 commit，但工作区这份改过没提交"


def report_gate_provenance(here: pathlib.Path | None = None) -> str:
    """把上面的读数打成一行话；只说话，不拦合并。"""
    state, why = gate_provenance(here)
    if state == "same":
        print("门版本：这份 gitflow.py 与 main 上那份逐字相同")
    elif state == "unknown":
        print(f"门版本：读不到（{why}）⇒ 不猜它和 main 一致")
    else:
        lead = {"old": "⚠ 门版本比 main 旧", "new": "门版本比 main 新",
                "diverged": "⚠ 门版本与 main 分叉", "local": "门版本：工作区改过没提交"}[state]
        print(f"{lead}：{why}")
        if state in ("old", "diverged"):
            print("  ⇒ 这份副本的门不含 main 上已合并的加固（绑 SHA 合并、合并前复读保护、主干单飞）。"
                  "先把这个 worktree 跟上 main 再跑合并，别因为输出长得像新版就以为判据是新的")
    return state


MERGE_BEHIND_STATES = ("dirty", "behind")


def merge_at_sha(repo: str, number: str, sha: str) -> tuple[bool, str, str]:
    """服务端绑 SHA 的 squash 合并：`PUT repos/<repo>/pulls/<n>/merge` 带 `sha=<我审的那个>`。

    为什么不直接用 `gh pr merge`：它先读自己那次查询里的 mergeable_state，而这个值是 GitHub
    异步算的、主干刚动过会滞后 —— 2026-12-03 #1064 实测：台账 22 条全绿、分支含全部 main，
    gh 仍报 "the base branch policy prohibits the merge" 并让等待器空睡到超时；同一条 PR 的
    这个 PUT 当场合出 000f8d74，且 `verification.verified=true`（签名门开着也不拦 squash）。
    带 sha 还顺手把「审的 SHA == 合的 SHA」交给服务端判：head 动过 GitHub 自己返 405。
    返回 (是否合入, 给人在看的短句, mergeable_state)；state 只在失败时读一次。
    """
    called = gh(["api", "-X", "PUT", f"repos/{repo}/pulls/{number}/merge",
                 "-f", "merge_method=squash", "-f", f"sha={sha}"])
    if called.returncode == 0:
        return True, "", ""
    detail = " ".join(((called.stdout or "") + " " + (called.stderr or "")).split())[:240]
    read = gh(["api", f"repos/{repo}/pulls/{number}", "--jq", ".mergeable_state"])
    state = (read.stdout or "").strip().lower() if read.returncode == 0 else ""
    return False, " ".join(part for part in (detail, f"mergeable_state={state}" if state else "")
                           if part)[:300], state


def open_base_index(repo: str) -> dict[str, list[int]] | None:
    """open PR 按 base 分支分组：`{base 分支名: [PR 号]}`。`None` = 读不到，不等于「没人用」。"""
    rows = open_pr_list(repo)
    if rows is None:
        return None
    out: dict[str, list[int]] = {}
    for row in rows:
        base = (row.get("baseRefName") or "").strip() if isinstance(row, dict) else ""
        number = str(row.get("number") or "") if isinstance(row, dict) else ""
        if base and number.isdigit():
            out.setdefault(base, []).append(int(number))
    return {base: sorted(set(nums)) for base, nums in out.items()}


def stack_base_users(repo: str, branch: str) -> list[int] | None:
    """还有谁拿 `branch` 当 base（叠栈的落脚点）。`None` = 读不到，不是「没人在用」。

    squash 合并后 GitHub 不会把叠在上面的 PR 改指主干：head 分支一删，下层 PR 的合并按钮
    永远不亮，`mergeable` 还要人肉 retarget 才重算。2026-12-03 实测 #1074/#1077：远端分支
    没了、内容也没进 main，活只剩本地 worktree，账面上看像"在排队"，实际是死档。
    """
    index = open_base_index(repo)
    return None if index is None else sorted(index.get(branch, []))


def head_branch_already_gone(repo: str, branch: str) -> bool:
    """DELETE 报错之后追一句：远端是真没这条分支了，还是这次查询自己挂了。

    只认 404：gh 抖动、网络不通都不该被说成「分支早没了」，那种照原样报出去。
    """
    probe = gh(["api", f"repos/{repo}/git/refs/heads/{branch}"])
    return probe.returncode != 0 and "404" in (probe.stdout or "")


def delete_head_branch(repo: str, branch: str) -> None:
    """squash 合并后删掉 head 分支：绑 SHA 的服务端合并不会替我们删。

    删不掉不影响「已经合进去」这件事，所以只说话不判红。但报错的原因要分清：
    合入时 GitHub 可能已经把分支删了（查它是 404），这时别再拿「fork 在别人仓里」
    当借口——#1085 就是这么被说错的，分支其实早没了。
    但还有 open PR 拿它当 base 时**不删**：那几条会当场变成没有落脚点的死档。
    """
    users = stack_base_users(repo, branch)
    if users is None:
        print(f"  head 分支 {branch} 留着不删：读不出还有谁拿它当 base（gh 失败/输出坏）"
              "⇒ 不赌它没人用，宁可得罪分支列表也别废掉下层 PR")
        return
    if users:
        print(f"  head 分支 {branch} 留着不删：它还是 "
              + "、".join(f"#{n}" for n in users)
              + " 的 base（叠栈）⇒ 那几条合进来之前删了就没落脚点；都合完再走 "
                "`gitflow branch prune --apply`")
        return
    gone = gh(["api", "-X", "DELETE", f"repos/{repo}/git/refs/heads/{branch}"])
    if gone.returncode != 0:
        if head_branch_already_gone(repo, branch):
            print(f"  head 分支 {branch} 不用管：远端查它是 404（多半合入时 GitHub 顺手删了），"
                  "刚才那句 DELETE 报错只是没东西可删。")
            return
        print(f"  ! head 分支 {branch} 没删掉（rc={gone.returncode}）：主干已合入，"
              "这条只是留了个来源分支；fork PR 的分支在别人仓里，删不了是正常"
              "（远端查它还在，不是重复删）。")


def protect_after_merge(repo: str, base: str, number: str) -> int:
    """合并后若 `.github/required-checks.txt` 变了，立刻把新清单推上服务端。

    为什么放在合并之后而不是之前：清单要合进主干才算数；先推保护会把「还没合的条目」
    设成 required，开着的 PR 从此永远等一个不存在的 job。

    返回 0 = 不需要 / 已同步；1 = 清单变了但保护没推上去——此时 PR **已经合进去**，
    红的是「服务端还按旧清单拦」，不是「没合」。读不到 PR/commit 时只说话，不判红：
    自动同步是锦上添花，不能反过来吞掉合并结果。
    """
    try:
        pr = gh(["api", f"repos/{repo}/pulls/{number}"])
        if pr.returncode != 0:
            print("  （合并后读不到 PR 的 merge_commit_sha ⇒ 不自动改保护）")
            return 0
        merge_sha = (json.loads(pr.stdout) or {}).get("merge_commit_sha") or ""
        if not merge_sha:
            print("  （PR 没有 merge_commit_sha ⇒ 不自动改保护）")
            return 0
        commit = gh(["api", f"repos/{repo}/commits/{merge_sha}"])
        if commit.returncode != 0:
            print("  （合并后读不到合入 commit 的文件表 ⇒ 不自动改保护）")
            return 0
        files = json.loads(commit.stdout).get("files") or []
        if not any(f.get("filename") == ".github/required-checks.txt" for f in files):
            return 0
        print("必需检查清单随本次合并变了 ⇒ 自动 branch protect --apply")
        rc = protect(repo, base, True, False, False, None, False)
        if rc == 0:
            print("服务端保护已跟上新清单")
            return 0
        print("FAIL 合并已成功，但保护没同步上 ⇒ 人工跑 `gitflow branch protect --apply`；"
              "在那之前服务端仍按旧清单拦")
        return 1
    except Exception as error:  # noqa: BLE001 - 自动同步失败不该吞掉「已经合了」
        print(f"  （合并后自动保护跳过：{error}）")
        return 0


def watch_and_merge(branch: str, repo: str, attempts: int = 60, pause: int = 30,
                    auto_sync: bool = False, require_signed_tags: bool = False,
                    allow_gap: str = "", log_prefix: str = "merge",
                    auto_sync_budget: int = 2) -> int:
    """等检查**真正**落定再合，并且只合“我审过的那个 commit”。

    只靠 `gh pr checks --watch` 不够：push 之后新的 run 还没注册时，它会拿着上一轮的
    结果返回——然后 merge 被"requirements have not been met"拒掉（实跑踩过）。
    反过来也不能让它当闸门：这条子命令自己没有任何截止（`--help` 只有 --interval /
    --fail-fast），一条永远 pending 的 check 就能把整个流程挂死在这一行，后面的等待与探查
    一次都跑不到（2026-12-04 #1098 白等 18 分钟就是这么来的）。所以这里只给它
    `WATCH_INLINE_WAIT` 秒当一个"省轮询的快速通道"，到点算"没落定"，交回下面的轮次循环。
    每轮读数除了打印还逐行追加进 `.agent/logs/`（L213）：`... | tail -40` 那种写法会把 stdout
    连退出码一起吃掉（L209），文件不会被吃掉。`--wait-minutes` 管的是轮次循环那一段，watch 这
    条快速通道最多在其前面再加 `WATCH_INLINE_WAIT` 秒。
    所以这里再轮询到没有 pending，并且失败时重试合并。

    四条证据门（`gh pr merge` 只受分支保护约束，保护没设或 `strict=false` 时 GitHub 不替你拦）：
    - **审的 SHA == 合的 SHA**：checks 按分支名读，读的是“读的那一刻的 head”；有人在
      审核后追一个 commit，合进去的就是从没跑过门的代码。所以合并前再读一次 head，对不上
      就作废这轮证据重审（不是警告，是不合）。
    - **必需检查在场**：台账（base 分支那份）点名的 job 若整条不见了 = job 被改名/删掉，
      在 bucket 口径下是隐形的；`skipping` 同理。见 `green_audit`。
    - **服务端真拦**：台账 ⊆ `required_status_checks.contexts` 且 `strict=true`。见
      `protection_problems`——台账只是本地意图，GitHub 上的规则才是拦截。
      缺口当场修不掉时用 `--allow-protection-gap` / `ALLOW_PROTECTION_GAP=1` 放行，口令会打出来。
    - **tag 签名有读数**：远端最近几个 tag 的验签结果一定打出来；只有服务端开了
      `required_signatures` 或加了 `--require-signed-tags` 才升级为拦。升级为拦时不重写历史：
      已发布的未签名 tag 由 base 分支的 `.github/legacy-unsigned-tags.txt` 逐个点名放行，
      名单之外照样点名。见 `tag_gate`。
    - **容量事故只给一次重跑**：这一轮的红**全部**是 `cancel`（gh 的桶名）时，重跑那些红检查
      所属的 run 一次（run 的 headSha 必须等于当前 PR head），回执点名是哪个 run；
      第二次仍 cancel 照判红。掺一条 `fail` 就不重跑 —— 重跑失败等于把真红推迟一轮再冒充抖动。
      run 编号取那条红检查自己的 link，不取 run 清单的结论（#1057：run 级 failure、job 级
      cancelled）。见 `rerun_capacity_runs`。
    - **幽灵 check 只重跑那一个 job**：wait 的第 1 轮就去问那条 run 还在不在动（之后每
      `GHOST_PROBE_EVERY` 轮一次）。run 已 `completed` 而格子还挂 pending ⇒ 再等多久也不会自己
      变绿（#1069 实测躺了 3 小时 10 分，`mergeStateStatus` 一直 BLOCKED），这时才去读那一格
      自己的 job 结论：`conclusion=success` ⇒ 确认是 GitHub 少写了一格，`actions/jobs/<id>/rerun`
      单 job 重跑（**每个 job 一次**额度，不是每个 PR 一次 —— 一条 PR 上可能先后卡住两个不同的
      job，老的「每 PR 一次」在第一个用掉后只能干等；整轮重跑要为一条卡死的检查白跑三平台）；job 出的是
      `failure` 那类结论 ⇒ 只点名不重跑（那是红被卡住，重跑等于推迟真红）；`cancelled` /
      `timed_out` / `action_required` ⇒ 是被中断，单独点名走容量那条路，不写成代码红；run 还在
      queued/in_progress ⇒ 是真在跑或被容量挤着，不动它，但这句话要说出口。
      见 `ghost_candidates` / `run_completed` / `rerun_ghost_jobs`。
    """
    syncs_left = max(0, auto_sync_budget)
    reruns_left = 1
    ghost_used: set[str] = set()  # 每个 job 只给一次重跑额度（不是每个 PR 一次）
    sleep_budget = max(0, attempts * pause)
    slept = 0
    ghost_said = False
    probe_skip_said = False
    ledger_warned = False
    gap_warned = False
    server_read = False
    server_problems: list[str] = []
    # 超时时要说得出"为什么这 40 分钟没合上"，而不是一句"合并超时"。
    head_moves = 0
    waited = 0
    tried = 0
    syncs_used = 0
    lock_waits = 0
    last_refuse = ""
    rows: list[dict] = []
    required: list[str] = []
    log = WaitLog(log_prefix, branch)
    log.note(f"开工：分支 {branch}（{repo}），额度 幽灵=每 job 一次 容量={reruns_left} 同步={syncs_left}"
             f"，等待预算 {sleep_budget}s（30→60→90 退避）")
    if log.path is not None:
        print(f"每轮读数同时落盘：{log.path}（{log.where}）")
    else:
        print(f"  {log.where}")

    def capacity_rerun(rows: list[dict], sha: str) -> bool:
        """纯容量事故时重跑一次；True=已重跑，调用方继续等下一轮而不是判红。

        预算 1 次：macOS runner 抢不到是短时容量问题，第二次还 cancelled 就当红处理并
        把话说明白 —— 无上限重跑等于把 CI 变成随机数发生器。
        """
        nonlocal reruns_left
        if not reruns_left or not sha:
            return False
        capped = merge_gate.capacity_only(rows)
        if not capped:
            return False
        reruns_left -= 1
        done, errs = rerun_capacity_runs(repo, rows, sha)
        if done:
            print("容量事故重跑（每个 PR 只给一次；fail 不算容量）：" + "、".join(capped))
            for line in done:
                print(f"  - {line}")
        for line in errs:
            print(f"  ! {line}")
        return bool(done)

    if wait_for_checks(repo, branch, attempts=attempts, pause=pause) != 0:
        return 1
    checks = gh(["pr", "checks", "--repo", repo, branch, "--watch"], timeout=WATCH_INLINE_WAIT)
    log.note(f"watch 这一遍：rc={checks.returncode} 输出 {len(checks.stdout or '')} 字")
    if checks.returncode == WATCH_UNSETTLED_RC:
        # 到点没落定 ≠ 红也 ≠ 绿：把生死交回下面的轮次循环（幽灵探查在那里面才开得了火）。
        print(f"gh 的 --watch 等满 {WATCH_INLINE_WAIT} 秒没落定 ⇒ 换成按轮次等"
              f"（每 {pause} 秒一遍，最多 {attempts} 遍）")
    elif checks.returncode != 0 and not has_pending(checks.stdout or ""):
        rows0, _state0 = check_rows(repo, branch)
        if not (rows0 and capacity_rerun(rows0, pr_evidence(repo, branch)[0])):
            print("CI 未通过：")
            print(checks.stdout[-2000:])
            return 1
    for index in range(attempts):
        rows, state = check_rows(repo, branch)
        head_sha = ""
        required = []
        if state == "" and rows:
            # 只有 checks 真读到了才去要证据：读不到时不平白多打两次 gh（自测也是这条口径）
            head_sha, base_ref = pr_evidence(repo, branch)
            required, ledger_src = required_ledger(repo, base_ref)
            note = merge_gate.ledger_note(required, ledger_src)
            if note and not ledger_warned:
                ledger_warned = True
                print(note)
            gap_note = merge_gate.server_note_src(base_ref)
            if gap_note and not gap_warned:
                gap_warned = True
                print(gap_note)
            if base_ref and not server_read:
                # 服务端事实的整份读数一次命令只取一遍（tag 那半边要打好几次 gh）；
                # 保护规则本身在真要合并的那一刻还会复读一次，见下面的"等 CI 期间改了保护"。
                server_read = True
                server_problems, server_notes = server_evidence(repo, base_ref, required,
                                                                require_signed_tags, allow_gap)
                for line in server_notes:
                    print(line)
        action, notes = merge_gate.verdict(rows, state, required)
        if action == "wait":
            waited += 1
            if index == 0:
                print("先等一轮：" + notes[0])
            pending_rows = merge_gate.ghost_rows(rows)
            probed = bool(pending_rows) and (waited == 1 or (waited - 1) % GHOST_PROBE_EVERY == 0)
            log.note(f"第 {waited} 轮：state={state or '空'} pending={len(pending_rows)} "
                     f"探查={'开' if probed else '隔轮'} 已重跑过 {len(ghost_used)} 个 job")
            if probed:
                hits, says = ghost_candidates(repo, rows)
                fresh = [hit for hit in hits if hit["job_id"] not in ghost_used]
                stale = [hit for hit in hits if hit["job_id"] in ghost_used]
                if fresh:
                    ghost_used.update(hit["job_id"] for hit in fresh)
                    done, errs = rerun_ghost_jobs(repo, fresh, head_sha)
                    names = "；".join(f"{h['name']}（run {h['run_id']} / job {h['job_id']}："
                                      f"{h['reading']}）" for h in fresh)
                    log.note(f"  第 {waited} 轮判成幽灵：{names}")
                    log.note("  重跑回执：" + ("；".join(done) or "无")
                             + ("｜报错：" + "；".join(errs) if errs else ""))
                    for line in done:
                        print(f"假绿卡死（等不出结果的那种，第 {waited} 轮探到）⇒ 重跑那一个 job，"
                              f"每个 job 只给一次额度：{line}")
                    for line in errs:
                        print(f"  ! {line}")
                elif stale:
                    if not ghost_said:
                        ghost_said = True
                        names = "、".join(f"{h['name']}（job {h['job_id']}）" for h in stale)
                        line = f"{names} 已经重跑过一次 ⇒ 不再重跑（额度按 job 计），继续等它落定"
                        print(line)
                        log.note("  " + line)
                elif not ghost_said:
                    ghost_said = True
                    reading = merge_gate.probe_reading(waited, len(pending_rows), "", says)
                    if reading:
                        print(reading)
                        log.note("  " + reading)
            elif not probe_skip_said:
                probe_skip_said = True
                why = f"每 {GHOST_PROBE_EVERY} 轮探一次（第 1 轮已探过）"
                reading = merge_gate.probe_reading(waited, len(pending_rows), why, [])
                if reading:
                    print(reading)
                    log.note("  " + reading)
            delay = settle_delay(pause, waited, sleep_budget - slept)
            if delay <= 0:
                # 预算睡完 ≠ 轮到超时出口判红：跳出循环，让下面统一的超时诊断把读数打全
                # （哪条必需检查没绿、幽灵几条、服务端最后一次拒的原话）。
                log.note("  等待预算睡完，转超时诊断出口")
                break
            slept += delay
            time.sleep(delay)
            continue
        problems = [] if action == "merge" else notes
        if problems and capacity_rerun(rows, head_sha):
            time.sleep(pause)
            continue
        if problems:
            log.note(f"第 {index + 1} 遍判定：拒绝合入（{len(problems)} 条检查没过），"
                     f"首条：{problems[0][:120] if problems else '空'}")
            print("拒绝合入：有检查没通过（这个仓可能没有分支保护，GitHub 不会替你拦）：")
            for line in problems[:12]:
                print(f"  - {line}")
            if merge_gate.capacity_names(rows):
                print("  提示：`cancel` 是托管 runner 容量（macOS 常见），等待器每个 PR 只自动"
                      "重跑一次；额度用完了要再试得人 `gh run rerun <run-id>`。")
            return 1
        if server_problems:
            print("拒绝合入：服务端那半边没闭合（GitHub 的保护规则对不上台账，红着也合得进去）：")
            for line in server_problems[:12]:
                print(f"  - {line}")
            if len(server_problems) > 12:
                print(f"  （另有 {len(server_problems) - 12} 条同类）")
            return 1
        fresh_sha, _ = pr_evidence(repo, branch)
        if head_sha and fresh_sha and head_sha != fresh_sha:
            head_moves += 1
            print(f"head 从 {head_sha[:12]} 动到 {fresh_sha[:12]} ⇒ 刚才那轮证据作废，重审")
            continue
        if base_ref and server_read and not allow_gap:
            # 服务端也可能在等 CI 的半小时里被改：绑 SHA 只保证"合的是审过的 commit"，
            # 不保证"审的时候那道保护还在"。这里只复读保护这一份（tag 那半边不重跑，太贵）。
            # allow_gap 已经声明"知道服务端没拦仍然合"，再复读一遍只是自我矛盾。
            late_rule, late_src, late_state, late_trunk = protection_evidence(repo, base_ref)
            late_problems, _ = merge_gate.protection_problems(required, late_rule, late_src,
                                                              late_state, late_trunk)
            if late_problems:
                print(f"服务端在等 CI 期间改了保护规则（{len(late_problems)} 条）⇒ 这轮不合并，重审：")
                for line in late_problems[:6]:
                    print(f"  - {line}")
                server_read = False
                continue
        if not merge_lock_acquire(branch):
            lock_waits += 1
            continue
        try:
            number = pr_number_for_branch(repo, branch) if head_sha else ""
            state = ""
            if number:
                merged, reason, state = merge_at_sha(repo, number, head_sha)
            else:
                if head_sha:
                    print("  （PR 编号对不上唯一的 open PR ⇒ 退回不绑 SHA 的 `gh pr merge`，"
                          "「合的就是审的那个 commit」只剩本地一遍复读，证据弱一档）")
                merge = gh(["pr", "merge", "--repo", repo, branch, "--squash"])
                merged = merge.returncode == 0
                reason = " ".join((merge.stdout or "").split())[:220]
            if not merged:
                tried += 1
                last_refuse = reason
                log.note(f"这一遍真试合没成（第 {tried} 次）：{reason[:160]}")
            if merged:
                delete_head_branch(repo, branch)
                evidence = (f"（审的是 {head_sha[:12]}，必需检查 {len(required)} 条在场）"
                            if head_sha else "")
                log.note(f"合入成功：{branch}{evidence}")
                print(f"CI 全绿，已 squash 合入 {branch}{evidence}")
                if number:
                    return protect_after_merge(repo, base_ref or "main", number)
                return 0
            if any(mark in reason for mark in MERGE_BLOCKED_FOREVER) or state in MERGE_BEHIND_STATES:
                if not auto_sync:
                    print("合并判红（重试没用，这种要先并主干）：" + reason)
                    print("  提示：python scripts/gitflow.py pr sync <n> --dry-run，无冲突再加 --apply")
                    return 1
                if syncs_left <= 0:
                    print(f"FAIL 判红：自动同步的 {auto_sync_budget} 次额度用完还合不上（主干一直在动）"
                          "⇒ 停手，人工对齐或加 --auto-sync-max 后再跑")
                    return 1
                number = pr_number_for_branch(repo, branch)
                if not number:
                    print("FAIL 判红：" + branch + " 对应不上唯一的 open PR ⇒ 不猜编号去同步别人的 PR")
                    return 1
                syncs_left -= 1
                syncs_used += 1
                print(f"自动同步（剩 {syncs_left} 次额度）：把主干合进 #{number}（不 force-push、不改写历史）")
                if pr_sync(repo, number, dry_run=False) != 0:
                    return 1
                continue
        finally:
            merge_lock_release()
        if number and (state or any(mark in reason for mark in ("405", "422", "not mergeable"))):
            # 服务端已经明确拒绝过这一次（`sha` 对得上、要求没满足）⇒ 重试只是空睡到超时。
            # 读不到 head/编号而走 `gh pr merge` 的那条路照旧重试；纯网络抖动（state 也没读到、
            # 句子里没有 405/422）也不算判定，留给下一轮 —— 别把 gh 抖动写成代码红。
            print("服务端判红（GitHub 自己拒了这次合并，重试不改变结论）：" + reason)
            return 1
        if index == 0:
            print("合并暂时失败（继续重试）：" + reason)
        if index == attempts - 1:
            print("合并失败：")
            print(reason)
            return 1
        time.sleep(pause)
    print(f"合并超时（约 {attempts * pause // 60} 分钟）：不是「CI 判红」，是「一直没走到能合的那一格」")
    print(f"  - 这 {attempts} 轮里：等检查 {waited} 轮、真试过合并 {tried} 次、等主干单飞锁 {lock_waits} 轮、"
          f"head 被主干带着动了 {head_moves} 次（每动一次上一轮证据作废）、自动同步用掉 {syncs_used} 次")
    if lock_waits:
        print("    等锁的轮次说明同仓有别的 merge 正在动主干 —— 并发合并本身就是活锁成因，"
              "把它们排开（一次只跑一个 `gitflow.py merge`）比抬额度有用")
    audit = merge_gate.green_audit(rows, required)
    for line in audit[:10]:
        print(f"  - {line}")
    if len(audit) > 10:
        print(f"  （另有 {len(audit) - 10} 条同类）")
    hits, says = ghost_candidates(repo, rows)
    for line in says:
        print(f"  - {line}")
    for hit in hits:
        print(f"  - 假绿卡死：{hit['name']} 的 {hit['reading']} ⇒ 别再等，它不会自己变绿："
              f"gh api -X POST repos/{repo}/actions/jobs/{hit['job_id']}/rerun")
    if hits:
        print("    （上面那句是单 job 重跑，比整轮 `gh run rerun` 便宜得多；"
              "额度用完了要人自己发）")
    log.note(f"超时出口：{attempts} 轮里等检查 {waited} 轮、真试合 {tried} 次、等单飞锁 {lock_waits} 轮、"
             f"head 动了 {head_moves} 次、自动同步用掉 {syncs_used} 次；这遍判出的幽灵 {len(hits)} 条")
    if last_refuse:
        print(f"  - 服务端最后一次拒的话术：{last_refuse}")
    print("  补救：先分清是「主干一直在动」（head 动了几次 ⇒ 等主干安静再跑一次 "
          "python scripts/gitflow.py merge <n>，或由人来合）还是「某条必需检查压根没跑」"
          "（上面点名的名字 ⇒ 去 ci.yml/台账对账）。别抬同步额度：那只会多刷 merge commit，"
          "把主干动得更快，活锁藏得更深。")
    return 1


def status(repo: str) -> int:
    branch = git(["rev-parse", "--abbrev-ref", "HEAD"]).stdout.strip()
    dirty = git(["status", "--porcelain"]).stdout.strip().splitlines()
    prs = gh(["pr", "list", repo, "--limit", "5", "--json", "number,title,state,mergeStateStatus"])
    print(f"分支：{branch}｜未提交改动：{len(dirty)} 个文件")
    if prs.returncode == 0 and prs.stdout.strip():
        for pr in json.loads(prs.stdout):
            print(f"  #{pr['number']} {pr['title'][:60]} [{pr['state']}/{pr['mergeStateStatus']}]")
    return 0


# 只有这几类失败是"重试也不会变好"的：要先并主干或有冲突。
# 反过来，`base branch policy prohibits the merge` 多半只是必需检查还没落定 ⇒ 继续等。
# 实测教训：#234 同步 main 之后 watcher 被这句误判成"永远合不上"而提前退出（见 A291）。
MERGE_BLOCKED_FOREVER = ("not up to date", "cannot be cleanly created", "merge conflict")
VALUE_FLAGS = ("--repo", "--remote", "--base", "--from", "--path", "--stale-days", "--wait-minutes", "--auto-sync-max")

def positional_args(tokens: list[str], value_flags: tuple[str, ...]) -> list[str]:
    """挑位置参数：`--flag 值` 的**值也是不带 -- 的裸词**，必须连 flag 一起跳掉。

    早先用 `a for a in argv if not a.startswith("--")` 取位置参数，于是
    `merge --repo o/r` 会把 `o/r` 当成分支名去 watch/合并 —— 参数被吞成**另一个对象**，
    比报错更糟（2026-11-03 另一会话报 usage 不一致时顺带撞出来，自测把它抓到了）。
    """
    out: list[str] = []
    skip_next = False
    for token in tokens:
        if skip_next:
            skip_next = False
            continue
        if token.startswith("--"):
            skip_next = token in value_flags
            continue
        out.append(token)
    return out


def usage(text: str) -> int:
    """用法/参数错误也打 `FAIL ` 前缀。

    只印中文说明时，`... > log; tail -4 log` 这类包法会把退出码吞成 tail 的 0 ⇒
    「根本没跑」被记成「跑过了」（2026-11-03 另一个会话实测撞到）。前缀让它在日志里可 grep。
    """
    print("FAIL " + text)
    return 2


def resolve_merge_target(repo: str, token: str) -> str:
    """`merge <参数>`：纯数字当 PR 号查它的 headRefName，否则当分支名用。

    查不到返回空串 ⇒ 调用方判红。**不猜分支名**：猜错就是去动别的分支。
    """
    if not token.isdigit():
        return token
    result = gh(["pr", "view", token, "--repo", repo, "--json", "headRefName"])
    try:
        data = json.loads(result.stdout or "{}")
    except json.JSONDecodeError:
        return ""
    if result.returncode != 0:
        return ""
    return (data.get("headRefName") or "").strip()

def main(argv: list[str]) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()
    command = argv[0] if argv else "status"
    repo = argv[argv.index("--repo") + 1] if "--repo" in argv else detect_repo()
    remote = argv[argv.index("--remote") + 1] if "--remote" in argv else detect_remote()
    base = argv[argv.index("--base") + 1] if "--base" in argv else detect_base(remote)
    if command == "status":
        return status(repo)
    files: list[str] = []
    if "--files" in argv:
        index = argv.index("--files") + 1
        while index < len(argv) and not argv[index].startswith("--"):
            files.append(argv[index])
            index += 1
    if command == "secret-scan":
        if not files:
            print("拦：--files 一个都没点 ⇒ 一个文件也没扫。扫描面为空不能算「干净」。")
            return 1
        hits = secret_scan(ROOT, files)
        for line in hits:
            print(f"命中：{line}")
        if hits:
            return 1
        print(f"未发现敏感串（扫了 {len(files)} 个文件、{len(SECRET_PATTERNS)} 条内容规则 + 文件名规则）")
        return 0
    if command == "branch":
        return branch_cmd(repo, argv[1:])
    if command == "worktree":
        sub = argv[1] if len(argv) > 1 else "list"
        rest = positional_args(argv[2:], VALUE_FLAGS)
        if sub == "list":
            return worktree_list()
        if sub == "add":
            if not rest:
                return usage("用法：gitflow.py worktree add <分支> [--path 目录] [--from main]")
            base = argv[argv.index("--from") + 1] if "--from" in argv else detect_base(detect_remote())
            path = argv[argv.index("--path") + 1] if "--path" in argv else ""
            return worktree_add(rest[0], base, detect_remote(), path, "--dry-run" in argv)
        if sub == "remove":
            if not rest:
                return usage("用法：gitflow.py worktree remove <目录> [--force]")
            return worktree_remove(rest[0], "--force" in argv)
        return usage(f"未知 worktree 子命令: {sub}（list / add / remove）")
    if command == "stack":
        return stack(repo, remote_state="--no-remote" not in argv,
                     repair="--repair" in argv, apply_changes="--apply" in argv)
    if command == "dco":
        default_range = f"{detect_remote()}/{detect_base(detect_remote())}..HEAD"
        return dco(argv[argv.index("--range") + 1] if "--range" in argv else default_range)
    if command == "flaky":
        limit = int(argv[argv.index("--limit") + 1]) if "--limit" in argv else 20
        return flaky(repo, limit)
    if command == "queue":
        return queue_status(repo)
    if command == "pr":
        sub = argv[1] if len(argv) > 1 else "triage"
        rest = positional_args(argv[2:], VALUE_FLAGS)
        if sub == "triage":
            stale_days = int(argv[argv.index("--stale-days") + 1]) if "--stale-days" in argv else 14
            return pr_triage(repo, stale_days, "--json" in argv, "--apply" in argv)
        if sub == "sync":
            if not rest:
                return usage("用法：gitflow.py pr sync <编号> [--dry-run]")
            return pr_sync(repo, rest[0], dry_run="--dry-run" in argv)
        return usage(f"未知 pr 子命令: {sub}（triage / sync）")
    if command == "merge":
        positional = positional_args(argv[1:], VALUE_FLAGS + ("--branch",))
        raw = argv[argv.index("--branch") + 1] if "--branch" in argv else (positional[0] if positional else "")
        if not raw:
            return usage("用法：gitflow.py merge <分支或 PR 号> [--wait-minutes N] "
                         "[--auto-sync [--auto-sync-max N]] [--require-signed-tags] "
                         "[--allow-protection-gap]（也接受 --branch <分支>）")
        target = resolve_merge_target(repo, raw)
        if not target:
            return usage(f"判红：拿不到 {raw} 的分支名（不猜分支名去合并）")
        wait = int(argv[argv.index("--wait-minutes") + 1]) if "--wait-minutes" in argv else 30
        sync_kwargs: dict = {}
        if "--auto-sync-max" in argv:
            try:
                budget = int(argv[argv.index("--auto-sync-max") + 1])
            except (IndexError, ValueError):
                return usage("--auto-sync-max 需要一个 0..10 的整数")
            if not 0 <= budget <= 10:
                return usage("--auto-sync-max 超出范围（0..10）")
            sync_kwargs["auto_sync_budget"] = budget
        report_gate_provenance()
        return watch_and_merge(target, repo, attempts=max(1, wait * 2), pause=30,
                               require_signed_tags="--require-signed-tags" in argv,
                               allow_gap=merge_gate.protection_gap_pass("--allow-protection-gap" in argv),
                               auto_sync="--auto-sync" in argv, **sync_kwargs)
    if command == "diagnose":
        pr = argv[argv.index("--pr") + 1] if "--pr" in argv else ""
        if not pr:
            return usage("用法：gitflow.py diagnose --pr <编号>")
        return diagnose(pr, repo)
    if command == "publish":
        args = {
            "title": argv[argv.index("--title") + 1] if "--title" in argv else "",
            "body_file": argv[argv.index("--body-file") + 1] if "--body-file" in argv else "",
            "files": files,
            "branch": argv[argv.index("--branch") + 1] if "--branch" in argv else "",
            "base": base,
            "remote": remote,
            "repo": repo,
            "no_merge": "--no-merge" in argv,
            "dry_run": "--dry-run" in argv,
        }
        if not args["title"]:
            print("publish 需要 --title")
            return 2
        return publish(args)
    print(__doc__)
    return 2


def self_test() -> int:
    failures: list[str] = []
    total = [0]

    def check(name: str, actual, expected) -> None:
        total[0] += 1
        if actual != expected:
            failures.append(name)
            print(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    # 合并单飞锁落到临时目录：自测不许碰真仓库的 git-common-dir，更不能被并行在跑的 merge 卡住。
    lock_keep = os.environ.get("TRIT_MERGE_LOCK_DIR")
    lock_box = pathlib.Path(tempfile.mkdtemp(prefix="gitflow-lock-selftest-"))
    os.environ["TRIT_MERGE_LOCK_DIR"] = str(lock_box)
    # 每轮读数的落盘同理：自测不许往真仓库的 .agent/logs 里刷一堆文件。
    log_keep = os.environ.get("TRIT_LOG_DIR")
    log_box = pathlib.Path(tempfile.mkdtemp(prefix="gitflow-log-selftest-"))
    os.environ["TRIT_LOG_DIR"] = str(log_box)
    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        (root / "clean.py").write_text("x = 1\n", encoding="utf-8")
        (root / "leak.py").write_text('KEY = "sk' + '-abcdefghijklmnopqrstu"\n', encoding="utf-8")
        (root / ".env").write_text("A=1\n", encoding="utf-8")
        (root / "key.pem").write_text("-----BEGIN " + "RSA PRIVATE KEY-----\n", encoding="utf-8")

        check("干净文件不报", secret_scan(root, ["clean.py"]), [])
        check("sk- 形状命中", any("sk-" in h for h in secret_scan(root, ["leak.py"])), True)
        check(".env 按文件名命中", any(".env" in h for h in secret_scan(root, [".env"])), True)
        check("私钥头命中", any("私钥" in h for h in secret_scan(root, ["key.pem"])), True)
        (root / "allowed.py").write_text(
            'KEY = "sk' + '-abcdefghijklmnopqrstu"  # secret-scan: allow 夹具' + chr(10), encoding="utf-8"
        )
        check("显式豁免标记被认", secret_scan(root, ["allowed.py"]), [])
        (root / ".env.production").write_text("A=1\n", encoding="utf-8")
        check(".env.* 也按敏感文件拒收",
              any(".env.production" in h for h in secret_scan(root, [".env.production"])), True)
        check("POSIX 绝对路径被拒", any("跳出仓库" in p for p in base_ok(root, ["/etc/passwd"])), True)
        check("不存在的文件要报", any("不存在" in h for h in secret_scan(root, ["nope.txt"])), True)
        real_scan_root = globals()["ROOT"]
        globals()["ROOT"] = root
        import contextlib as _scl
        import io as _sio
        try:
            buf = _sio.StringIO()
            with _scl.redirect_stdout(buf):
                rc_clean = main(["secret-scan", "--repo", "o/r", "--remote", "origin",
                                 "--base", "main", "--files", "clean.py"])
            check("干净也要报扫描面：静默通过分不清「跑了」和「没跑」",
                  (rc_clean, "扫了 1 个文件" in buf.getvalue()), (0, True))
            buf2 = _sio.StringIO()
            with _scl.redirect_stdout(buf2):
                rc_dirty = main(["secret-scan", "--repo", "o/r", "--remote", "origin",
                                 "--base", "main", "--files", "leak.py"])
            check("命中要点名且 rc=1（不只给个退出码）",
                  (rc_dirty, "sk-" in buf2.getvalue()), (1, True))
            buf3 = _sio.StringIO()
            with _scl.redirect_stdout(buf3):
                rc_empty = main(["secret-scan", "--repo", "o/r", "--remote", "origin",
                                 "--base", "main"])
            check("一个文件都没点 ⇒ 判红（扫描面为空≠干净）",
                  (rc_empty, "一个文件也没扫" in buf3.getvalue()), (1, True))
        finally:
            globals()["ROOT"] = real_scan_root

        args = {
            "title": "t", "body_file": "body.md", "files": ["a.py", "b.py"],
            "branch": "feat/x", "base": "main", "no_merge": False, "repo": "o/r", "dry_run": True,
            "remote": "origin",
        }
        commands = plan(args, "feat/x")
        check("第一条是显式 add", commands[0], ["git", "add", "--", "a.py", "b.py"])
        check("有 push", any(c[:2] == ["git", "push"] for c in commands), True)
        check("有开 PR", any(c[:3] == ["gh", "pr", "create"] for c in commands), True)
        check("默认绿即合", any(c[:3] == ["gh", "pr", "merge"] for c in commands), True)
        check("删远端分支指向解析出来的分支",
              ["gh", "api", "-X", "DELETE", "repos/o/r/git/refs/heads/feat/x"] in commands, True)
        check("dry-run 的序列就是执行用的那一份（同一函数产出的）",
              commands[1:4], publish_steps(args, "feat/x", "staged", "<message-file>", False))
        check("索引为空时计划里也不排 commit",
              any(c[:2] == ["git", "commit"] for c in plan(args, "feat/x", "empty")), False)
        check("已有 open PR 时计划里不排 create",
              any(c[:3] == ["gh", "pr", "create"] for c in plan(args, "feat/x", "staged", True)), False)
        args["no_merge"] = True
        check("--no-merge 不出合并",
              any(c[:3] == ["gh", "pr", "merge"] for c in plan(args, "feat/x")), False)
        check("不做 git add -A", any("-A" in c for c in plan(args, "feat/x")), False)
        args["no_merge"] = False
        check("给了 --branch 就用它", resolve_branch({"branch": "y"}, "feat/x"), "y")
        check("没给 --branch 用当前分支（以前 dry-run 在这里打印空串）",
              resolve_branch({"branch": ""}, "feat/x"), "feat/x")
        check("在 main 上且没给 --branch ⇒ 空串，由调用方拒绝",
              resolve_branch({"branch": ""}, "main"), "")
        check("索引探测：rc=0 读成空", index_verdict(0)[0], "empty")
        check("索引探测：rc=0 的读数说明改动大概已提交", "提交" in index_verdict(0)[1], True)
        check("索引探测：rc=1 读成有东西可提交", index_verdict(1)[0], "staged")
        check("索引探测：别的退出码不猜", index_verdict(128)[0], "unreadable")
        check("索引探测：猜不了时把退出码说给对方", "rc=128" in index_verdict(128)[1], True)
        check("有东西可提交 ⇒ 执行序列排 commit",
              [c[:2] for c in publish_steps(args, "feat/x", "staged", "<msg>", False)],
              [["git", "commit"], ["git", "push"], ["gh", "pr"]])
        check("索引空 ⇒ 不排 commit，但照样推送与开 PR",
              [c[:2] for c in publish_steps(args, "feat/x", "empty", "<msg>", False)],
              [["git", "push"], ["gh", "pr"]])
        check("已有 open PR ⇒ 不再排 create",
              [c[:2] for c in publish_steps(args, "feat/x", "staged", "<msg>", True)],
              [["git", "commit"], ["git", "push"]])
        check("执行序列不重复 add：add 在探测索引之前已经跑过",
              any(c[:2] == ["git", "add"] for c in publish_steps(args, "feat/x", "staged", "<msg>", False)),
              False)
        pub_calls: list[str] = []

        def make_pub_fake(index_rc: int, add_rc: int = 0, head: str = "feat/x"):
            def fake_git(gargs):
                if gargs[:2] == ["add", "--"]:
                    return subprocess.CompletedProcess(gargs, add_rc, "", "")
                if gargs[:2] == ["diff", "--cached"]:
                    return subprocess.CompletedProcess(gargs, index_rc, "", "")
                if gargs[:1] == ["rev-parse"]:
                    return subprocess.CompletedProcess(gargs, 0, head + "\n", "")
                if gargs[:1] == ["branch"]:
                    return subprocess.CompletedProcess(gargs, 0, "* feat/x\n  main\n", "")
                if gargs[:1] == ["commit"]:
                    pub_calls.append("commit")
                    return subprocess.CompletedProcess(gargs, 0, "", "")
                if gargs[:1] == ["push"]:
                    pub_calls.append("push")
                    return subprocess.CompletedProcess(gargs, 0, "", "")
                return subprocess.CompletedProcess(
                    gargs, 1, "自测里不该走到的 git 调用：" + " ".join(gargs), "")

            def fake_gh(gargs):
                if gargs[:2] == ["pr", "list"]:
                    return subprocess.CompletedProcess(gargs, 0, "[]", "")
                if gargs[:2] == ["pr", "create"]:
                    pub_calls.append("create")
                    return subprocess.CompletedProcess(gargs, 0, "https://github.com/o/r/pull/1\n", "")
                return subprocess.CompletedProcess(
                    gargs, 1, "自测里不该走到的 gh 调用：" + " ".join(gargs), "")
            return fake_git, fake_gh

        pub_keep = {name: globals()[name] for name in
                    ("git", "gh", "base_ok", "repo_problems", "branch_problems",
                     "staged_outside", "secret_scan", "watch_and_merge")}
        try:
            for name, value in (("base_ok", lambda root, files: []),
                                ("repo_problems", lambda repo: []),
                                ("branch_problems", lambda branch: []),
                                ("staged_outside", lambda root, files: []),
                                ("secret_scan", lambda root, files: []),
                                ("watch_and_merge", lambda *a, **k: 0)):
                globals()[name] = value
            pub_args = {**args, "body_file": "", "dry_run": False, "no_merge": True}
            for index_rc, want in ((1, ["commit", "push", "create"]), (0, ["push", "create"])):
                pub_calls.clear()
                globals()["git"], globals()["gh"] = make_pub_fake(index_rc)
                check(f"索引 rc={index_rc} ⇒ publish 跑到底，依次是 {want}",
                      (publish(dict(pub_args)), list(pub_calls)), (0, want))
            pub_calls.clear()
            globals()["git"], globals()["gh"] = make_pub_fake(128)
            check("索引读不出来 ⇒ publish 拒绝，一条命令都不发",
                  (publish(dict(pub_args)), list(pub_calls)), (1, []))
            pub_calls.clear()
            check("dry-run 不执行：索引读不出来也只列计划",
                  (publish({**pub_args, "dry_run": True}), list(pub_calls)), (0, []))
            buf_dry = _sio.StringIO()
            with _scl.redirect_stdout(buf_dry):
                rc_dry = publish({**pub_args, "branch": "", "dry_run": True})
            check("没给 --branch 时 dry-run 念得出 HEAD 解析的分支（以前打印空串）",
                  (rc_dry, "feat/x" in buf_dry.getvalue()), (0, True))
            globals()["git"], globals()["gh"] = make_pub_fake(1, head="main")
            buf_main = _sio.StringIO()
            with _scl.redirect_stdout(buf_main):
                rc_main = publish({**pub_args, "branch": "", "dry_run": True})
            check("在主干上没给 --branch ⇒ dry-run 也拒绝，不列一份做不到的计划",
                  (rc_main, "必须给 --branch" in buf_main.getvalue()), (1, True))
            pub_calls.clear()
            globals()["git"], globals()["gh"] = make_pub_fake(1, add_rc=128)
            check("git add 自己没成 ⇒ 不猜它加了什么，一条命令都不发",
                  (publish(dict(pub_args)), list(pub_calls)), (1, []))
        finally:
            for name, value in pub_keep.items():
                globals()[name] = value
        check("SSH remote 解析", repo_from_url("git@github.com:bfxh/trit.git"), "bfxh/trit")
        check("HTTPS remote 解析", repo_from_url("https://github.com/bfxh/trit-immune"), "bfxh/trit-immune")
        check("认不出的 remote 为空", repo_from_url("file:///tmp/x"), "")
        check("失败检查只挑失败的",
              [c["name"] for c in failed_checks([
                  {"name": "ok", "conclusion": "SUCCESS"},
                  {"name": "skip", "conclusion": "SKIPPED"},
                  {"name": "bad", "conclusion": "FAILURE"},
                  {"name": "run", "conclusion": None},
              ])], ["bad"])
        check("分支名以 - 开头被拒", bool(branch_problems("-x")), True)
        check("分支名含 .. 被拒", bool(branch_problems("feat/../x")), True)
        check("分支名带空格被拒", bool(branch_problems("feat x")), True)
        check("正常分支名放行", branch_problems("feat/x-1"), [])
        check("仓库名要 owner/name", bool(repo_problems("trit")), True)
        check("正常仓库名放行", repo_problems("bfxh/trit"), [])
        check("ahead/behind 解析", parse_ahead_behind("2\t5"), (2, 5))
        check("ahead/behind 脏输入回 0", parse_ahead_behind("oops"), (0, 0))
        check(
            "可清理分支：只挑已并入且非当前/非保护",
            prune_candidates(["a", "b", "main", "cur"], {"a", "main", "cur"}, "cur", {"main"}),
            ["a"],
        )
        check("PR 证据：tip 一致才认（squash 不是祖先）",
              evidence_candidates(["sq", "diverged"], {"sq": "a", "diverged": "b"},
                                  {"sq": "a", "diverged": "X"}, "cur", {"main"}, set()), ["sq"])
        check("PR 证据：保护分支不删",
              evidence_candidates(["main", "sq"], {"main": "m", "sq": "a"},
                                  {"main": "m", "sq": "a"}, "cur", {"main"}, set()), ["sq"])
        check("PR 证据：当前分支不删",
              evidence_candidates(["cur", "sq"], {"cur": "c", "sq": "a"},
                                  {"cur": "c", "sq": "a"}, "cur", {"main"}, set()), ["sq"])
        check("PR 证据：别的 worktree 检出中不删",
              evidence_candidates(["wt", "sq"], {"wt": "w", "sq": "a"},
                                  {"wt": "w", "sq": "a"}, "cur", {"main"}, {"wt"}), ["sq"])
        check("PR 证据：无 MERGED 记录不删",
              evidence_candidates(["norec", "sq"], {"norec": "n", "sq": "a"},
                                  {"sq": "a"}, "cur", {"main"}, set()), ["sq"])
        check("PR 证据：本地 tip 读不到不删",
              evidence_candidates(["ghost"], {}, {"ghost": "a"}, "cur", {"main"}, set()), [])

        real_git, real_gh = globals()["git"], globals()["gh"]

        def prune_wiring(gh_rc: int, gh_body: str, sq_tip: str, apply_changes: bool):
            deleted: list[tuple[str, str]] = []

            def fg(args, cwd=None):
                class R:
                    returncode = 0
                    stdout = ""
                r = R()
                if args[:2] == ["rev-parse", "--abbrev-ref"]:
                    r.stdout = "cur\n"
                elif args[:1] == ["branch"] and "--merged" in args:
                    r.stdout = "anc\ncur\nmain\n"
                elif args[:1] == ["branch"] and "--format=%(refname:short)" in args:
                    r.stdout = "anc\nsq\ncur\nmain\n"
                elif args[:1] == ["branch"] and args[1] in ("-d", "-D"):
                    deleted.append((args[1], args[2]))
                elif args[:1] == ["worktree"]:
                    r.stdout = "worktree /w\nHEAD c\nbranch refs/heads/cur\n"
                elif args[:1] == ["for-each-ref"]:
                    r.stdout = f"anc {'1' * 40}\nsq {sq_tip}\ncur {'3' * 40}\nmain {'4' * 40}\n"
                return r

            def fgh(args, cwd=None):
                class R:
                    returncode = gh_rc
                    stdout = gh_body
                return R()

            globals()["git"], globals()["gh"] = fg, fgh
            buf = _sio.StringIO()
            try:
                with _scl.redirect_stdout(buf):
                    rc = branch_prune("main", apply_changes, "o/r")
            finally:
                globals()["git"], globals()["gh"] = real_git, real_gh
            return rc, deleted, buf.getvalue()

        sq_head = "2" * 40
        ok_body = json.dumps([{"headRefName": "sq", "headRefOid": sq_head}])
        rc, deleted, out = prune_wiring(0, ok_body, sq_head, False)
        check("prune dry-run 不删且点名两类候选",
              (rc, deleted, "sq" in out and "anc" in out and "dry-run" in out), (0, [], True))
        rc, deleted, out = prune_wiring(0, ok_body, sq_head, True)
        check("prune --apply：祖先用 -d、PR 证据用 -D",
              (rc, sorted(deleted)), (0, [("-D", "sq"), ("-d", "anc")]))
        rc, deleted, out = prune_wiring(1, "gh: error", sq_head, True)
        check("prune gh 读不到判红且不删（查不到≠没有）",
              (rc, deleted, "读不到" in out), (1, [], True))
        rc, deleted, out = prune_wiring(0, "[]", sq_head, True)
        check("prune 真空集（无已合 PR）只删祖先",
              (rc, sorted(deleted)), (0, [("-d", "anc")]))
        rc, deleted, out = prune_wiring(0, ok_body, "9" * 40, True)
        check("prune tip 不一致不删 squash 分支",
              (rc, sorted(deleted)), (0, [("-d", "anc")]))
        stale = mark_stale(
            [
                {"name": "old-merged", "merged": True, "last_commit": 0},
                {"name": "new-merged", "merged": True, "last_commit": 1_999_996_400},
                {"name": "old-open", "merged": False, "last_commit": 0},
            ],
            now=2_000_000_000,
            stale_days=14,
        )
        check("陈旧只标已并入的", [r["name"] for r in stale if r["stale"]], ["old-merged"])
        check("陈旧排在最前", stale[0]["name"], "old-merged")
        check("分支名转目录名", sanitize("feat/x-y"), "feat-x-y")
        wt = worktree_path_for(pathlib.Path("/repo/trit"), "feat/x")
        check("worktree 放在仓外", wt.name == "trit-feat-x" and wt.parent.name == "repo", True)
        guard = str(pathlib.Path(__file__).resolve().parent / "worktree_guard.py")
        check("新建 worktree 前自动回收：跑的是 worktree_guard --apply", (reclaim_command({}) or [])[-2:],
              [guard, "--apply"])
        check("TRIT_NO_AUTO_RECLAIM=1 关掉自动回收", reclaim_command({"TRIT_NO_AUTO_RECLAIM": "1"}), None)
        sample = "worktree /a/b\nHEAD abc\nbranch refs/heads/feat/x\n\nworktree /a/c\nHEAD def\ndetached\n"
        rows = parse_worktrees(sample)
        check("worktree 解析条数", len(rows), 2)
        check("worktree 解析分支", rows[0]["branch"], "feat/x")
        prs = [
            {"number": 1, "title": "a", "headRefName": "feat/a", "baseRefName": "main"},
            {"number": 2, "title": "b", "headRefName": "feat/b", "baseRefName": "feat/a"},
            {"number": 3, "title": "c", "headRefName": "feat/c", "baseRefName": "feat/missing"},
        ]
        chains, off = pr_chains(prs)
        check("链长度", [len(c) for c in chains], [2, 1])
        check("离干 PR 被标出", sorted(p["headRefName"] for p in off), ["feat/b", "feat/c"])
        check("竞态识别：no checks reported", checks_not_yet("no checks reported on the 'x' branch"), True)
        check("真实失败不算竞态", checks_not_yet("some check failed"), False)
        check("pending 识别", has_pending("CI\tpending\t0\thttps://x"), True)
        check("合并前自己看表格：fail 要拦（没保护的仓 GitHub 不替你拦）",
              merge_gate.listing_problems([{"name": "fmt", "bucket": "pass"}, {"name": "CI", "bucket": "fail"}]),
              ["CI=fail"])
        check("cancelled 算没通过（master 那次红就是这么来的）",
              merge_gate.listing_problems([{"name": "t", "bucket": "cancelled"}]), ["t=cancelled"])
        check("非必需 job 的 skipping 不拦", merge_gate.listing_problems([{"name": "m", "bucket": "skipping"}]), [])
        check("状态为空不许当通过", merge_gate.listing_problems([{"name": "x", "bucket": ""}]),
              ["x=未知状态"])
        check("名字列为空也不许悄悄放过（点名成无名检查）",
              merge_gate.listing_problems([{"name": "", "bucket": "fail"}]), ["(无名检查)=fail"])
        check("merge_gate：刚注册竞态算等不算拒", merge_gate.verdict([], "none"), ("wait", ["检查还没注册"]))
        check("merge_gate：读不到清单 ⇒ 拒绝合并（读不到不等于通过）",
              merge_gate.verdict([], "gh pr checks 返回码 1 且没有输出")[0], "refuse")
        check("merge_gate：有 pending ⇒ 等",
              merge_gate.verdict([{"name": "a", "bucket": "pass"}, {"name": "b", "bucket": "pending"}],
                         "")[0], "wait")
        check("merge_gate：全绿才允许合",
              merge_gate.verdict([{"name": "a", "bucket": "pass"}, {"name": "m", "bucket": "skipping"}], ""),
              ("merge", []))
        check("merge_gate：失败就点名是谁",
              merge_gate.verdict([{"name": "CI", "bucket": "fail"}], ""), ("refuse", ["CI=fail"]))
        # 合并时的证据门：bucket 口径看不见“审的是哪个 commit”和“必需的门跑没跑”这两件事
        check("green_audit：台账点名的 job 整条不见 ⇒ 判红（改名/删 job 是这个洞的正门）",
              merge_gate.green_audit([{"name": "CI", "bucket": "pass"}], ["hazard gate (concurrency/memory)"]),
              ["必需检查 hazard gate (concurrency/memory) 没出现在清单里（job 被改名或删了？）"])
        check("green_audit：改完名字的新 job 不算顶替旧要求",
              merge_gate.green_audit([{"name": "hazard gate v2", "bucket": "pass"}],
                          ["hazard gate"])[0].startswith("必需检查 hazard gate 没出现在清单里"), True)
        check("green_audit：矩阵展开的名字按前缀算在场",
              merge_gate.green_audit([{"name": "alloc guard (ubuntu-24.04)", "bucket": "pass"}],
                          ["alloc guard (matrix)"]), [])
        check("green_audit：必需 job 被 skipping = 没跑（非必需才放行）",
              merge_gate.green_audit([{"name": "docs (rustdoc -D warnings)", "bucket": "skipping"}],
                          ["docs (rustdoc -D warnings)"]),
              ["必需检查 docs (rustdoc -D warnings) = skipping（没跑不等于通过）"])
        check("green_audit：必需检查全绿 ⇒ 不吭声",
              merge_gate.green_audit([{"name": "CI", "bucket": "pass"}], ["CI"]), [])
        check("merge_gate 传台账 ⇒ 缺席即拒",
              merge_gate.verdict([{"name": "CI", "bucket": "pass"}], "", ["secret scan (repo-wide)"])[0], "refuse")
        check("merge_gate 不传台账 ⇒ 维持旧口径（不许假装审过）",
              merge_gate.verdict([{"name": "CI", "bucket": "pass"}], ""), ("merge", []))
        seen_api: list[str] = []
        gh_real_ledger = globals()["gh"]

        def fake_ledger_gh(args):
            if args[:1] == ["api"]:
                seen_api.append(" ".join(args))
                return subprocess.CompletedProcess(args, 0, "CI\n只在 base 台账里的门\n", "")
            return subprocess.CompletedProcess(args, 0, "[]", "")

        try:
            globals()["gh"] = fake_ledger_gh
            names, src = required_ledger("o/r", "main")
            check("台账读的是 base 分支那份 ⇒ PR 删不掉自己的要求", names, ["CI", "只在 base 台账里的门"])
            check("读台账把 ref 钉在 base 上（不是 PR head）", all("ref=main" in line for line in seen_api), True)
            check("来源说明带上读的是哪个仓哪个分支", src, "o/r@main")
            check("base 分支读不到 ⇒ 空清单（调用处要明说这不是绿）", required_ledger("o/r", "")[0], [])
            local = required_ledger(detect_repo(), "")
            check("本仓退路读工作树，且退路要写明", "退路" in local[1] and len(local[0]) >= 20, True)
            check("台账为空 ⇒ 话要说出口（空清单不等于没要求）", merge_gate.ledger_note([], "台账读不到"),
                  "注意：台账读不到 ⇒ 这轮只按 bucket 判，没跑的检查不拦（这不是绿）")
            check("台账有内容 ⇒ 不啰嗦", merge_gate.ledger_note(["CI"], "o/r@main"), "")
            check("base 分支读不到 ⇒ 服务端没审这件事要说出口（不是静默跳过）",
                  "这轮没审" in merge_gate.server_note_src(""), True)
            check("base 分支读到了 ⇒ 不啰嗦（真去读服务端）", merge_gate.server_note_src("main"), "")
        finally:
            globals()["gh"] = gh_real_ledger
        legacy_real_gh = globals()["gh"]
        legacy_reply = [subprocess.CompletedProcess([], 0, "# 历史遗留\nv0.11.0\n\nv0.9.0\n", "")]
        legacy_seen: list[str] = []

        def fake_legacy_gh(args):
            line = " ".join(args)
            if "legacy-unsigned-tags.txt" in line:
                legacy_seen.append(line)
                return legacy_reply[0]
            return subprocess.CompletedProcess(args, 1, "自测里不该走到的调用：" + line, "")

        try:
            globals()["gh"] = fake_legacy_gh
            names, state, src = legacy_unsigned_tags("o/r", "main")
            check("豁免名单认注释与空行", (names, state), (["v0.11.0", "v0.9.0"], "read"))
            check("名单的 ref 钉在 base 分支 ⇒ PR 删不掉对自己的豁免",
                  all("ref=main" in line for line in legacy_seen), True)
            check("名单来源写清读的是哪个仓哪个分支", src, "o/r@main")
            legacy_reply[0] = subprocess.CompletedProcess([], 1, "gh: Not Found (HTTP 404)", "")
            check("确实没有这个文件 ⇒ 单独一个状态（修法不同）",
                  legacy_unsigned_tags("o/r", "main")[1], "missing")
            legacy_reply[0] = subprocess.CompletedProcess([], 1, "gh: Bad credentials (HTTP 401)", "")
            check("读失败不算“没有名单”（否则一次抖动等价于把门关掉）",
                  legacy_unsigned_tags("o/r", "main")[1], "unreadable")
            legacy_reply[0] = subprocess.CompletedProcess([], 0, "", "")
            check("空文件是读到了 ⇒ 零豁免（严格），不是读不到",
                  legacy_unsigned_tags("o/r", "main")[:2], ([], "read"))
            check("base 分支名读不到 ⇒ 不去猜是哪个 ref 的名单",
                  legacy_unsigned_tags("o/r", "")[1], "unreadable")
        finally:
            globals()["gh"] = legacy_real_gh
        # 服务端那半边：台账得在 GitHub 的保护里真存在；tag 签名至少要有读数（口径见各函数文档）
        # 开关按 origin/main 的实测值给（force/deletions 关、admins/线性历史开、批准数 1）；
        # 真实 main 的批准数是 0，那条口径由 merge_gate 自测的“批准数 0 ⇒ 注意不拦”钉住。
        srv_rule = {"required_status_checks": {"strict": True, "contexts": ["CI", "docs"]},
                    "required_signatures": {"enabled": False},
                    "allow_force_pushes": {"enabled": False},
                    "allow_deletions": {"enabled": False},
                    "enforce_admins": {"enabled": True},
                    "required_linear_history": {"enabled": True},
                    "required_pull_request_reviews": {"required_approving_review_count": 1}}
        check("保护覆盖了台账且 strict 开着 ⇒ 不拦",
              merge_gate.protection_problems(["CI", "docs"], srv_rule, "R"), ([], []))
        check("台账有但保护没有 ⇒ 点名拦（红着也合得进去）",
              merge_gate.protection_problems(["CI", "security gate (quick, fail-closed)"], srv_rule, "R")[0],
              ["必需检查 security gate (quick, fail-closed) 不在 R 的 contexts 里 ⇒ 它红了 GitHub 照样让合"
               "（修：python scripts/gitflow.py branch protect --apply）"])
        check("strict=false ⇒ 拦（审的 commit ≠ 合进去的 commit）",
              merge_gate.protection_problems(["CI"], {"required_status_checks": {"strict": False,
                                                                      "contexts": ["CI"]}}, "R")[0],
              ["R 的 strict=false ⇒ 分支落后主干也能合（审的 commit ≠ 合进去的 commit）"])
        check("contexts 整块为空但台账非空 ⇒ 一条汇总，不刷屏",
              len(merge_gate.protection_problems(["CI", "docs"], {"required_status_checks": {"strict": True,
                                                                                 "contexts": []}}, "R")[0]), 1)
        check("台账为空 ⇒ 不拦但要说无从比对",
              merge_gate.protection_problems([], srv_rule, "R"), ([], ["台账为空 ⇒ 服务端覆盖度无从比对（保护里有 2 条）"]))
        check("保护读不到 ⇒ 只说话不拦（偶发 gh 失败不该把合并卡死）",
              merge_gate.protection_problems(["CI"], {}, "读不到"), ([], ["注意：读不到 ⇒ 这轮没验服务端拦不拦（读不到 ≠ 没问题）"]))
        check("分支没保护 + base 是主干 ⇒ 拦（404 不等于“读不到”）",
              merge_gate.protection_problems(["CI"], {}, "R", "unprotected", True)[0],
              ["R ⇒ 主干上一条保护都没有：必需检查、strict、tag 签名、保护开关全都不生效"
               "（修：python scripts/gitflow.py branch protect --apply）"])
        check("分支没保护 + base 是叠栈分支 ⇒ 说清楚但不拦（服务端保证在合进主干那一跳）",
              merge_gate.protection_problems(["CI"], {}, "R", "unprotected", False),
              ([], ["注意：R ⇒ base 分支没有保护规则，服务端这轮不拦（叠栈的中间分支本来就这样）；"
                    "红线全靠本地门，服务端的保证要到它合进主干那一跳"]))
        check("默认分支也读不到 ⇒ 不替它猜 base 是不是主干",
              merge_gate.protection_problems(["CI"], {}, "R", "unprotected", None),
              ([], ["注意：R ⇒ base 分支没有保护规则，服务端这轮不拦（默认分支也读不到 ⇒ 不替它猜）；"
                    "红线全靠本地门，服务端的保证要到它合进主干那一跳"]))
        check("required_signatures 节点缺失 ⇒ 读数说读不到，不印成“关”",
              (merge_gate.signature_reading({}),
               merge_gate.signature_reading({"required_signatures": {"enabled": False}})), ("读不到", "关"))
        check("开关形状不认识就当读不到（裸布尔不许让判定炸在一次 AttributeError 上）",
              merge_gate.tag_enforce(False, {"required_signatures": True}), False)
        check("PUT 要沿用的签名现值读不到 ⇒ 点名（签名没有“默认安全”可言）",
              merge_gate.unreadable_carried({}, None, False), ["required_signatures"])
        check("显式点名了签名值 ⇒ 不用沿用现值，也就不存在读不到",
              merge_gate.unreadable_carried({}, True, False), [])
        check("--keep-server-switches 要原样保留、值却读不到 ⇒ 一并点名",
              merge_gate.unreadable_carried({}, None, True), ["enforce_admins", "required_signatures"])
        tag_signed = [{"name": "v1.0.0", "kind": "附注 tag", "verified": True, "reason": "signed"}]
        tag_plain = [{"name": "v0.11.0", "kind": "附注 tag", "verified": False, "reason": "unsigned"}]
        check("要求验签且 tag 全验过 ⇒ 不拦不啰嗦", merge_gate.tag_gate(tag_signed, "S", True), ([], []))
        check("要求验签但 tag 未签名 ⇒ 点名拦", merge_gate.tag_gate(tag_plain, "S", True)[0],
              ["tag v0.11.0 没有可验证的签名（附注 tag，unsigned）"])
        check("服务端没要求签名 ⇒ 只报读数（不做永远关不上的门）", merge_gate.tag_gate(tag_plain, "S", False)[0], [])
        note0 = merge_gate.tag_gate(tag_plain, "S", False)[1][0]
        check("不拦也得把签名状态和改法说出口",
              ("未签名/验不过(unsigned)" in note0) and ("release.py" in note0), True)
        check("一个 tag 都没读到 ⇒ 要求验签时不能当成有签名", merge_gate.tag_gate([], "S", True)[0],
              ["要求验签但一个 tag 都没读到（S）⇒ 读不到不等于有签名"])
        check("服务端开了 required_signatures ⇒ 不加口令也当硬门",
              merge_gate.tag_enforce(False, {"required_signatures": {"enabled": True}}), True)
        check("服务端没开、调用方也没点名 ⇒ 不拦（但读数照打）", merge_gate.tag_enforce(False, srv_rule), False)
        check("保护读不到时不因服务端升级成硬门（口令照样有效）",
              (merge_gate.tag_enforce(False, {}), merge_gate.tag_enforce(True, {})), (False, True))
        gh_real_srv = globals()["gh"]
        sig_on = [False]
        prot_fail = [False]
        branch_flag = [False]
        trunk_name = ["main"]
        legacy_srv = [subprocess.CompletedProcess([], 1, "gh: Not Found (HTTP 404)", "")]

        def fake_srv_gh(args):
            line = " ".join(args)
            if line == "api repos/o/r":
                return subprocess.CompletedProcess(args, 0,
                                                   json.dumps({"default_branch": trunk_name[0]}), "")
            if "/branches/" in line and not line.endswith("/protection"):
                return subprocess.CompletedProcess(args, 0, json.dumps({"protected": branch_flag[0]}), "")
            if "/branches/" in line:
                if prot_fail[0]:
                    return subprocess.CompletedProcess(args, 1, "gh: Not Found (HTTP 404)", "")
                rule = dict(srv_rule)
                rule["required_signatures"] = {"enabled": sig_on[0]}
                return subprocess.CompletedProcess(args, 0, json.dumps(rule), "")
            if "legacy-unsigned-tags.txt" in line:
                return legacy_srv[0]
            if "/tags?" in line:
                return subprocess.CompletedProcess(args, 0, json.dumps([{"name": "v0.11.0"},
                                                                       {"name": "light"}]), "")
            if "/git/ref/tags/v0.11.0" in line:
                return subprocess.CompletedProcess(args, 0, json.dumps({"object": {"type": "tag",
                                                                                   "sha": "t1"}}), "")
            if "/git/tags/t1" in line:
                return subprocess.CompletedProcess(args, 0, json.dumps(
                    {"verification": {"verified": False, "reason": "unsigned"}}), "")
            if "/git/ref/tags/light" in line:
                return subprocess.CompletedProcess(args, 0, json.dumps({"object": {"type": "commit",
                                                                                   "sha": "c1"}}), "")
            return subprocess.CompletedProcess(args, 1, "自测里不该走到的调用：" + line, "")

        try:
            globals()["gh"] = fake_srv_gh
            check("保护读的是 base 分支那一份（判定者不取载荷）",
                  protection_evidence("o/r", "main")[0], srv_rule)
            check("base 分支名空 ⇒ 不去猜哪个分支的保护", protection_evidence("o/r", ""),
                  ({}, "o/r 的 base 分支名读不到", "unreadable", None))
            prot_fail[0] = True
            branch_flag[0] = False
            trunk_name[0] = "main"
            check("保护 404 + 分支自身说没保护 ⇒ 读的是“没保护”，不是“读不到”",
                  protection_evidence("o/r", "main"),
                  ({}, "o/r:main 没有保护规则", "unprotected", True))
            branch_flag[0] = True
            check("保护 404 但分支说受保护 ⇒ 是 token 无权，照旧只说话",
                  protection_evidence("o/r", "main")[2], "unreadable")
            branch_flag[0] = False
            trunk_name[0] = ""
            check("默认分支也读不到 ⇒ 不猜 base 是不是主干",
                  protection_evidence("o/r", "main")[3], None)
            trunk_name[0] = "main"
            problems_np, notes_np = server_evidence("o/r", "main", ["CI"], False)
            check("主干一条保护都没有 ⇒ 拦（删保护不等于把服务端那半边降成一句注意）",
                  (len(problems_np), "branch protect --apply" in "".join(problems_np)), (1, True))
            _, notes_st = server_evidence("o/r", "fix/mid", ["CI"], False)
            check("叠栈分支没保护 ⇒ 说清楚这轮服务端不拦（不冒充“读不到”）",
                  any("没有保护规则" in line and "fix/mid" in line for line in notes_st), True)
            prot_fail[0] = False
            rows, _ = remote_tag_evidence("o/r")
            check("tag 验签读服务端的 verification（本机一个 tag 都没拉、gpg 还会挂）",
                  [(row["name"], row["verified"]) for row in rows], [("v0.11.0", False), ("light", False)])
            check("轻量 tag 单独标出来：没有 tag 对象就谈不上签名",
                  rows[1]["kind"], "轻量 tag（没有 tag 对象）")
            check("附注 tag 认得出对象类型", rows[0]["kind"], "附注 tag")
            check("未签名的原因照实带出来（不许糊成 unknown）", rows[0]["reason"], "unsigned")
            problems, notes = server_evidence("o/r", "main", ["CI"], False)
            check("台账在保护里 + 签名没要求 ⇒ 只剩读数不拦", problems, [])
            check("服务端读数要能被说出口（不拦 ≠ 不说）",
                  any("tag 签名" in line for line in notes), True)
            check("签名开关的状态要在读数里说清", any("required_signatures=关" in line for line in notes), True)
            problems2, _ = server_evidence("o/r", "main", ["CI"], True)
            check("--require-signed-tags 把签名升级成硬门（附注与轻量都算没过）",
                  len(problems2), 2)
            sig_on[0] = True
            legacy_srv[0] = subprocess.CompletedProcess([], 0, "# 已发布的\nv0.11.0\nlight\n", "")
            problems4, notes4 = server_evidence("o/r", "main", ["CI"], False)
            check("服务端开了 required_signatures ⇒ 名单盖住的历史 tag 不拦死合并", problems4, [])
            check("放行时要把开关状态说清（required_signatures=开）",
                  any("required_signatures=开" in line for line in notes4), True)
            legacy_srv[0] = subprocess.CompletedProcess([], 0, "v0.11.0\n", "")
            check("名单只盖住一个 ⇒ 另一个照拦（新打的未签名 tag 混不过去）",
                  len(server_evidence("o/r", "main", ["CI"], False)[0]), 1)
            legacy_srv[0] = subprocess.CompletedProcess([], 1, "gh: Not Found (HTTP 404)", "")
            check("开了签名却没有名单文件 ⇒ 判红并给修法",
                  any("legacy-unsigned-tags.txt 不存在" in line for line in
                      server_evidence("o/r", "main", ["CI"], False)[0]), True)
            legacy_srv[0] = subprocess.CompletedProcess([], 1, "gh: Bad credentials (HTTP 401)", "")
            check("名单读不到 ⇒ 这轮不拦，但免责要说出口",
                  server_evidence("o/r", "main", ["CI"], False)[0], [])
            check("点名要拦时“名单读不到”不能把口令吞掉",
                  len(server_evidence("o/r", "main", ["CI"], True)[0]), 2)
            sig_on[0] = False
            legacy_srv[0] = subprocess.CompletedProcess([], 1, "gh: Not Found (HTTP 404)", "")
            problems3, notes3 = server_evidence("o/r", "main", ["CI", "没进保护的门"], False,
                                                "--allow-protection-gap")
            check("放行口令把缺口降级成话，但要留名",
                  (problems3, any("--allow-protection-gap" in line for line in notes3)), ([], True))
            check("放行时每条缺口还得列出来（不许顺手吞掉）",
                  sum(1 for line in notes3 if "没进保护的门" in line), 1)
        finally:
            globals()["gh"] = gh_real_srv
        env_gap = os.environ.get("ALLOW_PROTECTION_GAP")
        try:
            os.environ["ALLOW_PROTECTION_GAP"] = "1"
            check("ALLOW_PROTECTION_GAP=1 等效于加口令（不给人一把全放行的钥匙，只放这一段）",
                  merge_gate.protection_gap_pass(False), "ALLOW_PROTECTION_GAP=1")
            os.environ.pop("ALLOW_PROTECTION_GAP")
            check("没口令不放行（默认拦）", merge_gate.protection_gap_pass(False), "")
            check("命令行口令优先且留名", merge_gate.protection_gap_pass(True), "--allow-protection-gap")
        finally:
            if env_gap is None:
                os.environ.pop("ALLOW_PROTECTION_GAP", None)
            else:
                os.environ["ALLOW_PROTECTION_GAP"] = env_gap
        # 叠栈 PR 的 base 被 squash 合并后删掉：GitHub 不会替我们改指主干（今天连撞三次）
        prs_fixture = [
            {"number": 221, "baseRefName": "feat/registry-split", "headRefName": "feat/flake-ledger"},
            {"number": 220, "baseRefName": "main", "headRefName": "feat/registry-split"},
            {"number": 300, "baseRefName": "feat/gone", "headRefName": "feat/gone"},
        ]
        live_fixture = {"main", "feat/flake-ledger"}
        orphans = orphaned_bases(prs_fixture, live_fixture, "main")
        check("只点名 base 已消失的那些", [item["number"] for item in orphans], [221, 300])
        check("修复目标写的是主干", [item["trunk"] for item in orphans], ["main", "main"])
        check("主干上的 PR 不算孤儿",
              orphaned_bases([prs_fixture[1]], live_fixture, "main"), [])
        check("master 也算保护分支（就算主干判成了 main、远端又没列出它）",
              orphaned_bases([{"number": 9, "baseRefName": "master", "headRefName": "feat/x"}],
                             {"main", "feat/x"}, "main"), [])
        check("base 与 head 同名（自指）也算孤儿，但要能看清",
              [item["number"] for item in orphaned_bases([prs_fixture[2]], live_fixture, "main")], [300])
        check("base 还在远端（叠栈正常态）不算孤儿",
              orphaned_bases([{"number": 11, "baseRefName": "feat/flake-ledger",
                               "headRefName": "feat/top"}], live_fixture, "main"), [])
        check("主干识别：有 main 用 main", pick_trunk({"main", "dev"}), "main")
        check("主干识别：只有 master 用 master", pick_trunk({"master", "dev"}), "master")
        steps = repair_plan(orphans)
        check("修一个孤儿要两步（两个孤儿就四步）", len(steps), 4)
        check("第一步必须先改 base（顺序错了会白跑一轮 CI）",
              (steps[0][:4], steps[1][:4]),
              (["gh", "pr", "edit", "221"], [sys.executable, "scripts/gitflow.py", "pr", "sync"]))
        check("没有孤儿时计划是空的（不拿空列表去执行）", repair_plan([]), [])
        git_real = globals()["git"]
        try:
            globals()["git"] = lambda args, cwd=None: subprocess.CompletedProcess(
                args, 0, "origin/main\norigin/HEAD\norigin/feat/x\n", "")
            check("remote_heads 剥 origin/ 前缀、不收 HEAD",
                  sorted(remote_heads(pathlib.Path("."))), ["feat/x", "main"])
            globals()["git"] = lambda args, cwd=None: subprocess.CompletedProcess(
                args, 1, "origin/main\n", "boom")
            check("remote_heads：git 失败 ⇒ 空集（判红交给调用方，脏输出也不收）",
                  remote_heads(pathlib.Path(".")), set())
        finally:
            globals()["git"] = git_real

        _CP = subprocess.CompletedProcess

        class _Runner:
            PIPE = -1
            STDOUT = -2

            def __init__(self, codes):
                self.codes = list(codes)
                self.seen: list[list[str]] = []

            def run(self, cmd, *args, **kwargs):
                self.seen.append([str(part) for part in cmd])
                code = self.codes.pop(0) if self.codes else 0
                return _CP(cmd, code, "ok", "")

        orphan = [{"number": 221, "base": "feat/gone", "head": "feat/x", "trunk": "main"}]
        real_subprocess = globals()["subprocess"]
        try:
            dry = _Runner([0, 0])
            globals()["subprocess"] = dry
            check("dry-run 只出计划：一个 subprocess 都不发（发了就是动远端）",
                  repair_orphans(pathlib.Path("."), orphan, False), 0)
            check("dry-run 真的没发命令", dry.seen, [])
            ran = _Runner([0, 0])
            globals()["subprocess"] = ran
            check("执行模式返回 0", repair_orphans(pathlib.Path("."), orphan, True), 0)
            check("执行模式两步都发、先改 base 再同步主干（带 --apply）", ran.seen,
                  [["gh", "pr", "edit", "221", "--base", "main"],
                   [sys.executable, "scripts/gitflow.py", "pr", "sync", "221", "--apply"]])
            boom = _Runner([1, 0])
            globals()["subprocess"] = boom
            check("第一步就失败 ⇒ 返回 1（不拿 rc=1 当成功）",
                  repair_orphans(pathlib.Path("."), orphan, True), 1)
            check("失败后立刻停，不跑第二步", len(boom.seen), 1)
            idle = _Runner([0])
            globals()["subprocess"] = idle
            import io as _io
            from contextlib import redirect_stdout as _redirect
            out = _io.StringIO()
            with _redirect(out):
                empty = repair_orphans(pathlib.Path("."), [], True)
            check("没有孤儿时一行都不印、也不发命令（不拿『发现 0 个』糊弄）",
                  (empty, out.getvalue().strip(), idle.seen), (0, "", []))
        finally:
            globals()["subprocess"] = real_subprocess

        remote_real = globals()["remote_heads"]
        gh_real = globals()["gh"]
        prs_on_trunk = json.dumps([{"number": 5, "title": "t", "headRefName": "feat/a",
                                   "baseRefName": "main"}])
        prs_orphan = json.dumps([{"number": 5, "title": "t", "headRefName": "feat/a",
                                 "baseRefName": "feat/gone"}])
        prs_stacked = json.dumps([{"number": 10, "title": "t", "headRefName": "feat/mid",
                                   "baseRefName": "main"},
                                  {"number": 11, "title": "t", "headRefName": "feat/top",
                                   "baseRefName": "feat/mid"}])
        try:
            globals()["gh"] = lambda args, timeout=None: _CP(args, 0, prs_on_trunk, "")
            globals()["remote_heads"] = lambda root: set()
            check("stack：读不到远端分支 ⇒ 判红（分不清 base 被删还是网络问题）",
                  stack("o/r", True), 1)
            globals()["remote_heads"] = lambda root: {"main", "feat/a"}
            check("stack：主干在、base 也在 ⇒ 不判红", stack("o/r", True), 0)
            globals()["gh"] = lambda args, timeout=None: _CP(args, 0, prs_stacked, "")
            globals()["remote_heads"] = lambda root: {"main"}
            check("stack：base 是另一个开着的 PR 的分支 ⇒ 不算孤儿（head 在就算活）",
                  stack("o/r", True), 0)
            globals()["gh"] = lambda args, timeout=None: _CP(args, 0, prs_orphan, "")
            globals()["remote_heads"] = lambda root: {"main", "feat/a"}
            check("stack：有孤儿但没给 --repair ⇒ 判红", stack("o/r", True), 1)
            plan_only = _Runner([0, 0])
            globals()["subprocess"] = plan_only
            check("stack：--repair 不带 --apply ⇒ 只出计划（返回 0）",
                  stack("o/r", True, repair=True), 0)
            check("stack：--repair 不带 --apply 时一条命令都不发（发就是动远端）",
                  plan_only.seen, [])
            go = _Runner([0, 0])
            globals()["subprocess"] = go
            check("stack：--repair --apply 才真的执行",
                  stack("o/r", True, repair=True, apply_changes=True), 0)
            check("stack：--repair --apply 第一步是改 base", go.seen[0],
                  ["gh", "pr", "edit", "5", "--base", "main"])
            stack_real = globals()["stack"]
            wired: dict[str, object] = {}

            def fake_stack(repo: str, remote_state: bool, repair: bool = False,
                           apply_changes: bool = False) -> int:
                wired.clear()
                wired.update({"repo": repo, "remote": remote_state,
                              "repair": repair, "apply": apply_changes})
                return 0

            globals()["stack"] = fake_stack
            try:
                check("main 把 --repair/--apply 接到 stack 上",
                      main(["stack", "--repo", "o/r", "--remote", "origin", "--base", "main",
                          "--repair", "--apply"]), 0)
                check("命令行两个开关都传到（少一个就是 flag 被吞）",
                      (wired["repair"], wired["apply"]), (True, True))
                check("main：--no-remote 传到 remote_state=False",
                      main(["stack", "--repo", "o/r", "--remote", "origin", "--base", "main", "--no-remote"]), 0)
                check("--no-remote 时 remote_state 必须关掉", wired["remote"], False)
                check("main：不给开关时 repair/apply 都是 False（默认只读）",
                      (main(["stack", "--repo", "o/r", "--remote", "origin", "--base", "main"]), wired["repair"], wired["apply"]),
                      (0, False, False))
            finally:
                globals()["stack"] = stack_real
        finally:
            globals()["gh"] = gh_real
            globals()["remote_heads"] = remote_real
            globals()["subprocess"] = real_subprocess

        class _Clock:
            def __init__(self):
                self.slept: list[int] = []

            def sleep(self, seconds):
                self.slept.append(seconds)

        real_time = globals()["time"]
        real_rows = globals()["check_rows"]
        try:
            clock = _Clock()
            globals()["time"] = clock
            globals()["check_rows"] = lambda repo, branch: ([], "none")
            check("wait_for_checks 听话：给几次试几次、给多长睡多长（不是写死 40×15）",
                  (wait_for_checks("o/r", "b", attempts=3, pause=7), clock.slept), (1, [7, 7, 7]))
            clock3 = _Clock()
            probes = {"n": 0}

            def registered_later(repo, branch):
                probes["n"] += 1
                if probes["n"] < 2:
                    return ([], "none")
                return ([{"name": "CI", "bucket": "pass"}], "")

            globals()["check_rows"] = lambda repo, branch: ([], "checks 输出不是 JSON（形状不认识）：CI pass")
            shape_clock = _Clock()
            globals()["time"] = shape_clock
            check("形状不认识 ⇒ 立刻判红、一次都不睡（旧代码会按整个预算空睡）",
                  (wait_for_checks("o/r", "b", attempts=4, pause=6), shape_clock.slept), (1, []))
            globals()["check_rows"] = lambda repo, branch: ([], "gh pr checks 返回码 1 且没有输出")
            blip_clock = _Clock()
            globals()["time"] = blip_clock
            check("网络类失败仍按预算重试（不把偶发当永久）",
                  (wait_for_checks("o/r", "b", attempts=2, pause=4), blip_clock.slept), (1, [4, 4]))
            globals()["check_rows"] = lambda repo, branch: ([], "none")

            globals()["check_rows"] = registered_later
            globals()["time"] = clock3
            check("注册一旦出现就返回 0（不空等到超时）",
                  (wait_for_checks("o/r", "b", attempts=9, pause=1), clock3.slept), (0, [1]))
            globals()["check_rows"] = lambda repo, branch: ([], "none")
            clock2 = _Clock()
            globals()["time"] = clock2
            check("watch_and_merge 把预算转给注册等待（--wait-minutes 不再被吞）",
                  (watch_and_merge("feat/x", "o/r", attempts=2, pause=5), clock2.slept), (1, [5, 5]))
        finally:
            globals()["time"] = real_time
            globals()["check_rows"] = real_rows
        real_watch = globals()["wait_for_checks"]
        real_gh_ref = globals()["gh"]
        try:
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            clock4 = _Clock()
            globals()["time"] = clock4

            def gh_refuse(args, timeout=None):
                if args[:2] == ["pr", "checks"]:
                    return _CP(args, 0, chr(91) + chr(123) + "\"name\":\"CI\",\"bucket\":\"pass\"" + chr(125) + chr(93), "")
                return _CP(args, 1, "X Pull request o/r#9 is not mergeable: "
                           "the head branch is not up to date with the base branch.", "")

            globals()["gh"] = gh_refuse
            check("分支落后主干时立刻判红并给出可执行提示（不再静默重试半小时）",
                  (watch_and_merge("feat/x", "o/r", attempts=6, pause=30), clock4.slept), (1, []))
        finally:
            globals()["gh"] = real_gh_ref
            globals()["wait_for_checks"] = real_watch
            globals()["time"] = real_time

        cap_real_gh = globals()["gh"]
        cap_real_watch = globals()["wait_for_checks"]
        cap_head = "a" * 40
        rerun_ids: list[str] = []

        def make_capacity_gh(bad_bucket: str, run_sha: str, heals: bool = False,
                             extra_bucket: str = "", red_link: str = "https://x/o/r/actions/runs/111/job/9"):
            """假 gh：`bad_bucket` 是那条不绿的检查，`run_sha` 是那条 run 的 head。

            checks 是 job 级、run 是 workflow 级，两边的结论可以不一致：#1057 的真形状是
            run 级 `failure` + macOS job `cancelled`，所以 `run view` 固定回 failure，
            挑不挑得中只看那条红检查的 link。`red_link=\"\"` 用来测「编号取不到就不重跑」。
            """
            calls = {"reruns": 0, "reads": 0}
            ok_link = "https://x/o/r/actions/runs/7/job/1"

            def fake(args, timeout=None):
                if args[:2] == ["pr", "checks"] and "--json" in args:
                    calls["reads"] += 1
                    bucket = "pass" if heals and calls["reruns"] else bad_bucket
                    rows = [{"name": "CI", "bucket": "pass", "link": ok_link},
                            {"name": "fmt + clippy + test (macos-latest)",
                             "bucket": bucket, "link": red_link}]
                    if extra_bucket:
                        rows.append({"name": "stress (high pressure invariants)",
                                     "bucket": extra_bucket, "link": red_link})
                    return _CP(args, 0, json.dumps(rows), "")
                if args[:2] == ["pr", "checks"]:
                    return _CP(args, 0, "", "")
                if args[:2] == ["pr", "list"]:
                    return _CP(args, 0, json.dumps(
                        [{"headRefOid": cap_head, "baseRefName": "main"}]), "")
                if args[:1] == ["api"]:
                    return _CP(args, 0, "CI\n", "")
                if args[:2] == ["run", "view"]:
                    return _CP(args, 0, json.dumps({"headSha": run_sha,
                                                    "conclusion": "failure"}), "")
                if args[:2] == ["run", "rerun"]:
                    calls["reruns"] += 1
                    rerun_ids.append(str(args[2]))
                    return _CP(args, 0, "✓ Requested run", "")
                if args[:2] == ["pr", "merge"]:
                    return _CP(args, 0, "Merged", "")
                return _CP(args, 1, "自测里不该走到的调用：" + " ".join(args), "")
            return fake, calls

        try:
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            cap_clock = _Clock()
            globals()["time"] = cap_clock

            fake, calls = make_capacity_gh("cancel", cap_head, heals=True)
            globals()["gh"] = fake
            rerun_ids.clear()
            check("纯容量事故（gh 的真桶名 cancel）⇒ 按那条红检查的 link 重跑一轮，然后照绿合入",
                  (watch_and_merge("feat/x", "o/r", attempts=4, pause=3), calls["reruns"],
                   rerun_ids), (0, 1, ["111"]))

            fake, calls = make_capacity_gh("cancelled", cap_head, heals=True)
            globals()["gh"] = fake
            check("桶名给成 conclusion 的拼写（cancelled）也认 ⇒ 两种拼写都在容量口径里",
                  (watch_and_merge("feat/x", "o/r", attempts=4, pause=3), calls["reruns"]), (0, 1))

            fake, calls = make_capacity_gh("fail", cap_head)
            globals()["gh"] = fake
            check("fail 不是容量事故 ⇒ 一次都不重跑（重跑失败等于把真红推迟一轮）",
                  (watch_and_merge("feat/x", "o/r", attempts=4, pause=3), calls["reruns"]), (1, 0))

            fake, calls = make_capacity_gh("cancel", "f" * 40)
            globals()["gh"] = fake
            check("重跑的 run 必须落在当前 head 上：旧 SHA 的容量红不重跑",
                  (watch_and_merge("feat/x", "o/r", attempts=4, pause=3), calls["reruns"]), (1, 0))

            fake, calls = make_capacity_gh("cancel", cap_head, heals=False)
            globals()["gh"] = fake
            check("重跑一轮仍 cancel ⇒ 照判红且不再重跑（预算 1 次，不是无限抖）",
                  (watch_and_merge("feat/x", "o/r", attempts=6, pause=3), calls["reruns"]), (1, 1))

            fake, calls = make_capacity_gh("cancel", cap_head, extra_bucket="fail")
            globals()["gh"] = fake
            check("同一轮里一条真 fail 掺着一条 cancel ⇒ 不重跑（红不是容量造成的）",
                  (watch_and_merge("feat/x", "o/r", attempts=4, pause=3), calls["reruns"]), (1, 0))

            fake, calls = make_capacity_gh("cancel", cap_head, red_link="")
            globals()["gh"] = fake
            check("红检查的 link 里取不到 run 编号 ⇒ 不重跑（不拿猜出来的 id 去动 run）",
                  (watch_and_merge("feat/x", "o/r", attempts=4, pause=3), calls["reruns"]), (1, 0))

            rerun_ids.clear()
            fake, calls = make_capacity_gh("cancel", cap_head, extra_bucket="cancel")
            globals()["gh"] = fake
            check("两条容量红同属一个 run ⇒ 那个 run 只重跑一次",
                  (watch_and_merge("feat/x", "o/r", attempts=4, pause=3), rerun_ids), (1, ["111"]))
        finally:
            globals()["gh"] = cap_real_gh
            globals()["wait_for_checks"] = cap_real_watch
            globals()["time"] = real_time

        gh_real_gh = globals()["gh"]
        gh_real_watch = globals()["wait_for_checks"]
        gh_head = "b" * 40
        rerun_jobs: list[str] = []
        import contextlib as _gcl
        import io as _gio

        def make_ghost_gh(job_conclusion, run_sha: str, heals: bool = True,
                          link: str = "https://x/o/r/actions/runs/222/job/8",
                          run_url: str = "https://api.github.com/repos/o/r/actions/runs/222",
                          job_status: str = "in_progress", head_visible: bool = True,
                          run_status: str = "completed", extra_pending: bool = False,
                          watch: str = "green"):
            """假 gh：一条永远 pending 的检查，它自己的 job 按 `job_conclusion` 回读数。

            形状就是 2026-12-03 #1069 那一格：run 早 completed，job 已 conclusion=success，
            check 还挂 pending。`heals=False` 用来测「重跑额度只给一次」；`run_url` 给成
            另一条 run ⇒ 测编号不自洽时那个 POST 一次都不许发出去。`run_status` 是探查的
            时机闸门（L213）：给 `in_progress` 就是"真在跑"，给空串就是"读不到"。
            `watch` 管的是**控制流能不能走到探查**：默认短接返回（旧夹具的形状），给
            `unsettled` 就按 rc=124 回"到点没落定"，而 `calls["watch_timeout"]` 记下每一次
            watch 有没有被掐表 —— 真 gh 的 --watch 没有超时，夹具再短接就等于对这个形状全盲。
            """
            calls = {"reruns": 0, "job_reads": 0, "run_reads": 0, "watch_timeout": []}

            def fake(args, timeout=None):
                if args[:2] == ["pr", "checks"] and "--json" in args:
                    bucket = "pass" if heals and calls["reruns"] else "pending"
                    rows = [{"name": "CI", "bucket": "pass",
                             "link": "https://x/o/r/actions/runs/7/job/1"},
                            {"name": "test surface (ratchet)", "bucket": bucket, "link": link}]
                    if extra_pending:
                        rows.append({"name": "hazard gate", "bucket": bucket,
                                     "link": "https://x/o/r/actions/runs/222/job/9"})
                    return _CP(args, 0, json.dumps(rows), "")
                if args[:2] == ["pr", "checks"]:
                    if "--watch" in args:
                        # 真 gh 的 --watch 没有截止：拿到 timeout 才可能"到点回来"，没拿到就等于
                        # 挂在这一行（L213 那 16 分钟）。自测不许真挂，所以记下有没有被掐表。
                        calls["watch_timeout"].append(timeout)
                        if watch == "unsettled":
                            return _CP(args, WATCH_UNSETTLED_RC, "到点没落定\n", "")
                        return _CP(args, 0, "", "")
                    return _CP(args, 0, "", "")
                if args[:2] == ["pr", "list"]:
                    return _CP(args, 0, json.dumps([{"headRefOid": gh_head,
                                                    "baseRefName": "main"}]
                                                   if head_visible else []), "")
                if args[:1] == ["api"] and "-X" in args and "/rerun" in args[-1]:
                    calls["reruns"] += 1
                    found = re.search(r"/jobs/(\d+)", args[-1])
                    rerun_jobs.append(found.group(1) if found else args[-1])
                    return _CP(args, 0, "{}", "")
                if args[:1] == ["api"] and "-X" in args:
                    return _CP(args, 0, "{}", "")
                if args[:1] == ["api"] and len(args) > 1 and "/actions/jobs/" in args[1]:
                    calls["job_reads"] += 1
                    return _CP(args, 0, json.dumps({"status": job_status,
                                                    "conclusion": job_conclusion,
                                                    "run_url": run_url}), "")
                if args[:1] == ["api"]:
                    return _CP(args, 0, "CI\n", "")
                if args[:2] == ["run", "view"]:
                    calls["run_reads"] += 1
                    return _CP(args, 0, json.dumps({"headSha": run_sha, "status": run_status,
                                                    "conclusion": "success"}), "")
                if args[:2] == ["pr", "merge"]:
                    return _CP(args, 0, "Merged", "")
                return _CP(args, 1, "自测里不该走到的调用：" + " ".join(args), "")
            return fake, calls

        try:
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            ghost_clock = _Clock()
            globals()["time"] = ghost_clock

            fake, calls = make_ghost_gh("success", gh_head)
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=8, pause=3)
            check("幽灵 check（job 已 success 但 check 挂 pending）⇒ 只重跑那个 job，然后照绿合入",
                  (rc, rerun_jobs, calls["reruns"], "假绿卡死" in out.getvalue()),
                  (0, ["8"], 1, True))

            fake, calls = make_ghost_gh("success", gh_head, watch="unsettled")
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            check("watch 到点没落定 ⇒ 不当红也不当绿，交回轮次循环（第 1 轮就探查重跑并合入）",
                  (rc, rerun_jobs, "没落定" in out.getvalue()), (0, ["8"], True))

            fake, calls = make_ghost_gh("success", gh_head)
            globals()["gh"] = fake
            with _gcl.redirect_stdout(_gio.StringIO()):
                watch_and_merge("feat/x", "o/r", attempts=3, pause=3)
            check("watch 那一遍必须带截止时间（真 gh 的 --watch 自己不会停 ⇒ 幽灵来了就挂死）",
                  (len(calls["watch_timeout"]),
                   all(t == WATCH_INLINE_WAIT for t in calls["watch_timeout"])), (1, True))

            fake, calls = make_ghost_gh("success", gh_head)
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=2, pause=3)
            text = out.getvalue()
            check("run 已 completed 而 check 挂 pending ⇒ 第 1 轮等待就发 actions/jobs/<id>/rerun"
                  "（时机看 run 完没完，不数墙上轮数）",
                  (rc, rerun_jobs, "第 1 轮探到" in text), (0, ["8"], True))
            hit = re.search(r"每轮读数同时落盘：(\S+\.log)", text)
            body = ""
            if hit:
                with contextlib.suppress(OSError):
                    body = pathlib.Path(hit.group(1)).read_text(encoding="utf-8")
            check("每轮读数同时写进仓库内文件：路径说过、里面有点名轮数的那一行（管道吃不掉）",
                  (bool(hit), "第 1 轮" in body), (True, True))

            fake, calls = make_ghost_gh("success", gh_head, heals=False,
                                        run_status="in_progress")
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            text = out.getvalue()
            check("run 还在 in_progress ⇒ 不重跑、也不点名幽灵（是真在跑，不是格子没写上）",
                  (rc, rerun_jobs, "假绿卡死" in text, "是真在跑" in text),
                  (1, [], False, True))

            fake, calls = make_ghost_gh("success", gh_head, heals=False, run_status="")
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            check("run 读数空/形状不认识 ⇒ 不动它，照旧等（读不到 ≠ 幽灵）",
                  (rc, rerun_jobs, "假绿卡死" in out.getvalue()), (1, [], False))

            fake, calls = make_ghost_gh("success", gh_head, heals=False,
                                        run_status="in_progress")
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            check("没探的轮次也要说清为什么没探（跳过原因点名，不静默等）",
                  ("每 3 轮探一次" in out.getvalue(), "pending 1 行" in out.getvalue()),
                  (True, True))

            fake, calls = make_ghost_gh(None, gh_head)
            globals()["gh"] = fake
            rerun_jobs.clear()
            check("job 的 conclusion 是空的 ⇒ 真在跑，一次都不许重跑",
                  (watch_and_merge("feat/x", "o/r", attempts=6, pause=3), calls["job_reads"],
                   rerun_jobs), (1, 3, []))

            fake, calls = make_ghost_gh("failure", gh_head)
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            check("job 已 conclusion=failure 还挂 pending ⇒ 点名「红被卡住」但不重跑"
                  "（重跑等于把真红推迟一轮）",
                  (rc, rerun_jobs, "红被卡住" in out.getvalue()), (1, [], True))

            fake, calls = make_ghost_gh("success", "c" * 40)
            globals()["gh"] = fake
            rerun_jobs.clear()
            check("幽灵那条 run 的 head 不是当前 head ⇒ 不重跑（重跑的是上一轮）",
                  (watch_and_merge("feat/x", "o/r", attempts=6, pause=3), rerun_jobs), (1, []))

            fake, calls = make_ghost_gh("success", gh_head, head_visible=False)
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            check("当前 head 读不到 ⇒ POST 一次都不发，并把「证明不了属于这一轮」说出口",
                  (rc, rerun_jobs, "读不到当前 head" in out.getvalue()), (1, [], True))

            fake, calls = make_ghost_gh("success", gh_head,
                                        link="https://x/o/r/actions/runs/222")
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            check("link 里取不到 job 编号 ⇒ 不探不重跑，且话说出口（不静默等到超时）",
                  (rc, rerun_jobs, "没有 job 编号" in out.getvalue()), (1, [], True))

            fake, calls = make_ghost_gh("success", gh_head,
                                        run_url="https://api.github.com/repos/o/r/actions/runs/999")
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            check("job 读数里的 run 和 link 里的对不上 ⇒ POST 一次都不发"
                  "（拿别人的读数做写操作，重跑会变成任意 job 重启）",
                  (rc, rerun_jobs, calls["reruns"]), (1, [], 0))

            fake, calls = make_ghost_gh("cancelled", gh_head, heals=False)
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            check("job 被中断（cancelled）⇒ 点名「被中断」而不是写成代码红，也不重跑",
                  (rc, rerun_jobs, "被中断" in out.getvalue(), "红被卡住" in out.getvalue()),
                  (1, [], True, False))

            fake, calls = make_ghost_gh(None, gh_head, heals=False, extra_pending=True)
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=6, pause=3)
            check("一个 run 挂多条 pending ⇒ 按 run id 分组：一次探查只问一次 run，job 才逐条读",
                  (rc, rerun_jobs, calls["run_reads"], calls["job_reads"]), (1, [], 3, 6))

            fake, calls = make_ghost_gh("success", gh_head, heals=False)
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=8, pause=3)
            check("同一个 job 重跑一轮还是幽灵 ⇒ 不再重跑（额度按 job 计，跳过原因说「已经重跑过一次」）",
                  (rc, rerun_jobs, calls["reruns"], "已经重跑过一次" in out.getvalue()),
                  (1, ["8"], 1, True))

            check("退避：30→60→90 封顶，且被剩余预算截断（不超支）",
                  (settle_delay(30, 1, 10 ** 6), settle_delay(30, 2, 10 ** 6),
                   settle_delay(30, 3, 10 ** 6), settle_delay(30, 9, 10 ** 6),
                   settle_delay(30, 9, 20), settle_delay(30, 1, 0)),
                  (30, 60, 90, 90, 20, 0))

            fake, calls = make_ghost_gh("success", gh_head, heals=False, extra_pending=True)
            globals()["gh"] = fake
            rerun_jobs.clear()
            out = _gio.StringIO()
            with _gcl.redirect_stdout(out):
                rc = watch_and_merge("feat/x", "o/r", attempts=8, pause=3)
            check("一条 PR 上两个不同 job 都卡死 ⇒ 各重跑一次（额度按 job 计，不是每 PR 一次）",
                  (rc, rerun_jobs, calls["reruns"]), (1, ["8", "9"], 2))

            fake, calls = make_ghost_gh("success", gh_head, heals=False, run_status="in_progress")
            globals()["gh"] = fake
            pace_clock = _Clock()
            globals()["time"] = pace_clock
            rc = watch_and_merge("feat/x", "o/r", attempts=4, pause=3)
            check("等待节奏退避：3→6→9，总睡眠仍等于预算（--wait-minutes 不被拖长）",
                  (rc, pace_clock.slept, sum(pace_clock.slept)), (1, [3, 6, 3], 12))
        finally:
            globals()["gh"] = gh_real_gh
            globals()["wait_for_checks"] = gh_real_watch
            globals()["time"] = real_time

        def _boom(*_a, **_kw):
            raise subprocess.TimeoutExpired(cmd=["gh", "pr", "checks", "--watch"], timeout=1)

        _run_real = subprocess.run
        subprocess.run = _boom
        try:
            hung = gh(["pr", "checks", "--repo", "o/r", "feat/x", "--watch"], timeout=1)
        finally:
            subprocess.run = _run_real
        check("gh 到点自己掐表：TimeoutExpired 折算成「没落定」的 rc，不崩也不判红（L213）",
              (hung.returncode, "没落定" in (hung.stdout or "")), (WATCH_UNSETTLED_RC, True))

        sync_git_real, sync_gh_real = globals()["git"], globals()["gh"]

        def sync_wiring(mode: str):
            """pr_sync 的假 git/gh：behind=远端领先、diverged=两边分叉、same=本地就是远端头、ffrace=跟上的瞬间又被推。"""
            seen: list[str] = []
            local = "a" * 40
            remote = {"behind": "b" * 40, "diverged": "c" * 40, "same": local, "ffrace": "b" * 40}[mode]

            def fg(args, cwd=None):
                seen.append(" ".join(args))

                class R:
                    returncode = 0
                    stdout = ""

                r = R()
                if args[:1] == ["remote"]:
                    r.stdout = "origin\n"
                elif args[:1] == ["branch"]:
                    r.stdout = "  origin/HEAD -> origin/main\n  origin/main\n  origin/fix/x\n"
                elif args[:2] == ["rev-parse", "--abbrev-ref"]:
                    r.stdout = "main\n"
                elif args[:1] == ["worktree"]:
                    r.stdout = "worktree /w\nHEAD c\nbranch refs/heads/main\n"
                elif args[:3] == ["rev-parse", "--verify", "--quiet"]:
                    r.stdout = remote if args[3] == "origin/fix/x" else local
                elif args[:2] == ["merge-base", "--is-ancestor"]:
                    r.returncode = 1 if mode == "diverged" else 0
                elif args[:2] == ["merge", "--ff-only"] and mode == "ffrace":
                    r.returncode = 1
                    r.stdout = "fatal: Not possible to fast-forward, aborting.\n"
                return r

            globals()["git"] = fg
            globals()["gh"] = lambda args, timeout=None: subprocess.CompletedProcess(
                args, 0, json.dumps({"headRefName": "fix/x", "number": 7}), "")
            buf = _sio.StringIO()
            try:
                with _scl.redirect_stdout(buf):
                    rc = pr_sync("o/r", "7")
            finally:
                globals()["git"], globals()["gh"] = sync_git_real, sync_gh_real
            return rc, seen, buf.getvalue()

        rc_behind, seen_behind, out_behind = sync_wiring("behind")
        check("自动同步先比远端头：别人推过 ⇒ 先 --ff-only 跟上，再合主干（不拿过期头去 push）",
              (rc_behind, [line for line in seen_behind if line.startswith("merge ")]),
              (0, ["merge --ff-only origin/fix/x", "merge origin/main --no-edit"]))
        rc_div, seen_div, out_div = sync_wiring("diverged")
        check("两边分叉 ⇒ 判红、不 push、更不 force-push（宁可停手也不猜谁的提交该留）",
              (rc_div, any(line.startswith("push") for line in seen_div), "分叉" in out_div),
              (1, False, True))
        rc_same, seen_same, _ = sync_wiring("same")
        check("本地就是远端头 ⇒ 不多发一条 ff-only（序列与从前一致，白跑的命令一个不加）",
              (rc_same, [line for line in seen_same if line.startswith("merge ")],
               any("--ff-only" in line for line in seen_same)),
              (0, ["merge origin/main --no-edit"], False))
        rc_ff, seen_ff, out_ff = sync_wiring("ffrace")
        check("比完又被推（ff-only 自己判红）⇒ 说清是分叉，不谎报成合并冲突、不去 abort 不存在的合并",
              (rc_ff, any(line.startswith("merge --abort") for line in seen_ff),
               "合并冲突" in out_ff), (1, False, False))

        bound_real = {name: globals()[name] for name in
                      ("gh", "wait_for_checks", "time", "open_pr_list", "pr_sync")}
        bound = {"put_rc": 0, "merge_sha": "", "puts": 0, "deleted": [], "gh_merges": 0,
                 "gh_merge_rc": 1, "state": "clean", "merge_args": [],
                 "put_err": "gh: Pull Request not mergeable (HTTP 405)"}

        def make_bound_gh(sha: str):
            """假 gh：checks 全绿、head 读得到，合并只能走 `api PUT .../merge`。

            `pr merge` 故意回 #1064 那句 "the base branch policy prohibits the merge"：
            gh 的预检读的是缓存的 mergeable_state，主干刚动过时它会一直拦。所以这条路径
            只要落到 `pr merge` 就说明绑 SHA 的判定没生效。
            """
            def fake(args, timeout=None):
                if args[:2] == ["pr", "checks"] and "--json" in args:
                    return _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass",
                                                     "link": "https://x/o/r/actions/runs/7/job/1"}]), "")
                if args[:2] == ["pr", "checks"]:
                    return _CP(args, 0, "", "")
                if args[:2] == ["pr", "list"]:
                    return _CP(args, 0, json.dumps([{"headRefOid": sha, "baseRefName": "main"}]), "")
                if args[:2] == ["pr", "merge"]:
                    bound["gh_merges"] += 1
                    bound["merge_args"].append(list(args))
                    return _CP(args, bound["gh_merge_rc"],
                               "Merged" if not bound["gh_merge_rc"] else
                               "X Pull request o/r#9 is not mergeable: the base branch policy "
                               "prohibits the merge.", "")
                if args[:3] == ["api", "-X", "PUT"]:
                    bound["puts"] += 1
                    bound["merge_sha"] = next((a.split("=", 1)[1] for a in args[4:]
                                              if a.startswith("sha=")), "")
                    return _CP(args, bound["put_rc"],
                               '{"sha":"beef","merged":true}' if not bound["put_rc"]
                               else bound["put_err"], "")
                if args[:3] == ["api", "-X", "DELETE"]:
                    bound["deleted"].append(args[3])
                    return _CP(args, 0, "", "")
                if args[:1] == ["api"] and ".mergeable_state" in args:
                    return _CP(args, 0, bound["state"] + "\n", "")
                if args[:1] == ["api"]:
                    return _CP(args, 0, "CI\n", "")
                return _CP(args, 1, "自测里不该走到的调用：" + " ".join(args), "")
            return fake

        try:
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            bound_clock = _Clock()
            globals()["time"] = bound_clock
            globals()["open_pr_list"] = lambda repo: [{"number": 900, "headRefName": "feat/x"}]
            globals()["gh"] = make_bound_gh(cap_head)
            rc_bound = watch_and_merge("feat/x", "o/r", attempts=4, pause=3)
            check("head 与 PR 编号都读得到 ⇒ 用绑 SHA 的服务端合并；gh 的滞后预检一次都不该碰",
                  (rc_bound, bound["merge_sha"], bound["deleted"], bound["gh_merges"]),
                  (0, cap_head, ["repos/o/r/git/refs/heads/feat/x"], 0))

            bound.update(put_rc=1, state="behind", merge_sha="", deleted=[], puts=0, gh_merges=0)
            sync_calls: list[str] = []

            def sync_ok(repo, number, dry_run=False):
                sync_calls.append(number)
                bound["put_rc"] = 0
                bound["state"] = "clean"
                return 0

            globals()["pr_sync"] = sync_ok
            rc_behind = watch_and_merge("feat/x", "o/r", attempts=4, pause=3, auto_sync=True)
            check("服务端 405 且 mergeable_state=behind ⇒ 自动同步再合，不空睡到超时",
                  (rc_behind, sync_calls, bound["puts"]), (0, ["900"], 2))

            bound.update(put_rc=1, state="blocked", merge_sha="", deleted=[], puts=0, gh_merges=0)
            bound_clock.slept.clear()
            rc_stuck = watch_and_merge("feat/x", "o/r", attempts=9, pause=3)
            check("服务端明确判红（不是落后也不是冲突）⇒ 立刻停手，不进重试睡眠",
                  (rc_stuck, bound["puts"], bound_clock.slept), (1, 1, []))

            bound.update(put_rc=1, state="", merge_sha="", deleted=[], puts=0, gh_merges=0,
                         put_err="gh: could not reach api.github.com")
            bound_clock.slept.clear()
            rc_flaky = watch_and_merge("feat/x", "o/r", attempts=2, pause=3)
            check("405 之外什么都没读到（gh 抖动）⇒ 不算服务端判定，照旧下一轮再试",
                  (rc_flaky, bound["puts"] > 1), (1, True))

            bound.update(put_rc=0, state="clean", merge_sha="", deleted=[], puts=0,
                         gh_merges=0, gh_merge_rc=0, merge_args=[])
            globals()["open_pr_list"] = lambda repo: []
            rc_no_num = watch_and_merge("feat/x", "o/r", attempts=4, pause=3)
            check("PR 编号对不上唯一的 open PR ⇒ 退回不绑 SHA 的 gh pr merge（并说明证据弱一档）",
                  (rc_no_num, bound["puts"], bound["gh_merges"]), (0, 0, 1))
            check("退回路径也不带 --delete-branch：删分支统一走会看叠栈落脚点的 delete_head_branch",
                  (all("--delete-branch" not in a for a in bound["merge_args"]),
                   bound["deleted"], len(bound["merge_args"])),
                  (True, ["repos/o/r/git/refs/heads/feat/x"], 1))
        finally:
            for name, value in bound_real.items():
                globals()[name] = value

        head_reads = {"n": 0}
        merge_calls: list[str] = []
        gh_settle = globals()["gh"]

        def gh_moving_head(args, timeout=None):
            if args[:2] == ["pr", "checks"]:
                return _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"}]), "")
            if args[:2] == ["pr", "list"]:
                head_reads["n"] += 1
                sha = "a" * 40 if head_reads["n"] == 1 else "b" * 40
                return _CP(args, 0, json.dumps([{"headRefOid": sha, "baseRefName": "main"}]), "")
            if args[:1] == ["api"]:
                return _CP(args, 0, "CI\n", "")
            if args[:2] == ["pr", "merge"]:
                merge_calls.append(args[4])
                return _CP(args, 0, "Merged", "")
            return _CP(args, 1, "自测里不该走到的调用：" + " ".join(args), "")

        try:
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            globals()["gh"] = gh_moving_head
            rc_settle = watch_and_merge("feat/x", "o/r", attempts=4, pause=30)
            check("审核中途 head 动了一刀 ⇒ 那轮证据作废、不拿旧证据合",
                  (rc_settle, merge_calls, head_reads["n"] >= 4), (0, ["feat/x"], True))
        finally:
            globals()["gh"] = gh_settle
            globals()["wait_for_checks"] = real_watch
            globals()["time"] = real_time

        gh_gap = globals()["gh"]
        gap_merges: list[str] = []

        def gh_server_gap(args, timeout=None):
            line = " ".join(args)
            if args[:2] == ["pr", "checks"]:
                return _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"},
                                                {"name": "secret scan (repo-wide)",
                                                 "bucket": "pass"}]), "")
            if args[:2] == ["pr", "list"]:
                return _CP(args, 0, json.dumps([{"headRefOid": "c" * 40, "baseRefName": "main"}]), "")
            if args[:1] == ["api"] and "contents" in line:
                return _CP(args, 0, "CI\nsecret scan (repo-wide)\n", "")
            if args[:1] == ["api"] and "/branches/" in line:
                return _CP(args, 0, json.dumps({"required_status_checks": {"strict": True,
                                                                          "contexts": ["CI"]}}), "")
            if args[:1] == ["api"] and "/tags?" in line:
                return _CP(args, 0, json.dumps([]), "")
            if args[:2] == ["pr", "merge"]:
                gap_merges.append(args[4])
                return _CP(args, 0, "Merged", "")
            return _CP(args, 1, "自测里不该走到的调用：" + line, "")

        try:
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            globals()["gh"] = gh_server_gap
            import contextlib as _cl2
            import io as _io2
            buf_gap = _io2.StringIO()
            with _cl2.redirect_stdout(buf_gap):
                rc_gap = watch_and_merge("feat/x", "o/r", attempts=3, pause=30)
            check("checks 全绿但台账有道门没进保护 ⇒ 不合（服务端没拦就等于没审）",
                  (rc_gap, gap_merges, "服务端那半边没闭合" in buf_gap.getvalue()), (1, [], True))
            buf_pass = _io2.StringIO()
            with _cl2.redirect_stdout(buf_pass):
                rc_pass = watch_and_merge("feat/x", "o/r", attempts=3, pause=30,
                                          allow_gap="--allow-protection-gap")
            check("留名放行才继续合，且放行要留名（缺口不会自己消失）",
                  (rc_pass, gap_merges, "放行" in buf_pass.getvalue()), (0, ["feat/x"], True))
        finally:
            globals()["gh"] = gh_gap
            globals()["wait_for_checks"] = real_watch

        # 等 CI 的半小时里服务端被改了保护：绑 SHA 只证明"合的是审过的 commit"，不证明"那道保护还在"
        gh_late = globals()["gh"]
        late_reads: list[int] = [0]
        late_merges: list[str] = []

        def gh_late_gap(args, timeout=None):
            line = " ".join(args)
            if args[:2] == ["pr", "checks"]:
                return _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"}]), "")
            if args[:2] == ["pr", "list"]:
                return _CP(args, 0, json.dumps([{"headRefOid": "d" * 40, "baseRefName": "main"}]), "")
            if args[:1] == ["api"] and "contents" in line:
                return _CP(args, 0, "CI\n", "")
            if args[:1] == ["api"] and "/branches/" in line:
                late_reads[0] += 1
                # 第 1 次（开工那遍）保护还在；真要合并时复读的第 2 次已经被撤了
                contexts = ["CI"] if late_reads[0] == 1 else []
                return _CP(args, 0, json.dumps({"required_status_checks": {"strict": True,
                                                                          "contexts": contexts}}), "")
            if args[:1] == ["api"] and "/tags?" in line:
                return _CP(args, 0, json.dumps([]), "")
            if args[:2] == ["pr", "merge"]:
                late_merges.append(args[4])
                return _CP(args, 0, "Merged", "")
            return _CP(args, 1, "自测里不该走到的调用：" + line, "")

        try:
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            globals()["gh"] = gh_late_gap
            import contextlib as _cl3
            import io as _io3
            buf_late = _io3.StringIO()
            with _cl3.redirect_stdout(buf_late):
                rc_late = watch_and_merge("feat/x", "o/r", attempts=3, pause=30)
            check("服务端在等 CI 期间被改了保护 ⇒ 合并前复读抓到、重审那遍真把服务端重读了一遍",
                  (rc_late, late_merges, "等 CI 期间改了保护规则" in buf_late.getvalue(),
                   "服务端那半边没闭合" in buf_late.getvalue(), late_reads[0]),
                  (1, [], True, True, 3))
        finally:
            globals()["gh"] = gh_late
            globals()["wait_for_checks"] = real_watch

        # 等 CI 期间整条保护规则被删：复读拿到 404。从前"404"和"token 无权"混成同一条读不到，
        # 于是删保护 = 把这道门降格成一句注意，合并照走。
        gh_late2 = globals()["gh"]
        strip_reads: list[int] = [0]
        strip_merges: list[str] = []
        strip_calls: list[str] = []

        def gh_late_strip(args, timeout=None):
            line = " ".join(args)
            strip_calls.append(line)
            if args[:2] == ["pr", "checks"]:
                return _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"}]), "")
            if args[:2] == ["pr", "list"]:
                return _CP(args, 0, json.dumps([{"headRefOid": "d" * 40, "baseRefName": "main"}]), "")
            if args[:1] == ["api"] and "contents" in line:
                return _CP(args, 0, "CI\n", "")
            if args[:1] == ["api"] and line.endswith("/protection"):
                strip_reads[0] += 1
                if strip_reads[0] > 1:
                    return _CP(args, 1, "gh: Not Found (HTTP 404)", "")
                return _CP(args, 0, json.dumps({"required_status_checks":
                                               {"strict": True, "contexts": ["CI"]}}), "")
            if args[:1] == ["api"] and "/branches/" in line:
                return _CP(args, 0, json.dumps({"protected": False}), "")
            if args[:1] == ["api"] and line == "api repos/o/r":
                return _CP(args, 0, json.dumps({"default_branch": "main"}), "")
            if args[:1] == ["api"] and "/tags?" in line:
                return _CP(args, 0, json.dumps([]), "")
            if args[:2] == ["pr", "merge"]:
                strip_merges.append(args[4])
                return _CP(args, 0, "Merged", "")
            return _CP(args, 1, "自测里不该走到的调用：" + line, "")

        try:
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            globals()["gh"] = gh_late_strip
            import contextlib as _cl4
            import io as _io4
            buf_strip = _io4.StringIO()
            with _cl4.redirect_stdout(buf_strip):
                rc_strip = watch_and_merge("feat/x", "o/r", attempts=3, pause=30)
            check("保护规则在等 CI 期间被整条删掉 ⇒ 复读抓到“没保护”这件事，不合",
                  (rc_strip, strip_merges, "等 CI 期间改了保护规则" in buf_strip.getvalue()),
                  (1, [], True))
            check("删保护那轮真去问了分支自身受没受保护、默认分支是谁（不拿 404 直接猜）",
                  ("api repos/o/r/branches/main" in strip_calls, "api repos/o/r" in strip_calls),
                  (True, True))
        finally:
            globals()["gh"] = gh_late2
            globals()["wait_for_checks"] = real_watch

        merge_real = globals()["watch_and_merge"]
        gh_real_merge = globals()["gh"]
        seen_branch: list[str] = []
        seen_auto: list[bool] = []
        seen_signed: list[bool] = []
        seen_gap: list[str] = []
        seen_budget: list[int] = []

        def fake_watch(branch: str, repo: str, attempts: int = 60, pause: int = 30,
                       auto_sync: bool = False, require_signed_tags: bool = False,
                       allow_gap: str = "", **kwargs) -> int:
            seen_branch.append(branch)
            seen_auto.append(auto_sync)
            seen_signed.append(require_signed_tags)
            seen_gap.append(allow_gap)
            seen_budget.append(kwargs.get("auto_sync_budget", 2))
            return 0

        try:
            globals()["watch_and_merge"] = fake_watch
            globals()["gh"] = lambda args, timeout=None: _CP(args, 0, json.dumps({"headRefName": "feat/from-pr"}), "")
            import contextlib as _mcl
            import io as _mio
            check("merge 吃位置参数：分支名直接用",
                  main(["merge", "--repo", "o/r", "feat/x", "--wait-minutes", "1"]), 0)
            check("位置参数是分支名时不查远端", seen_branch[-1], "feat/x")
            check("merge <PR 号> ⇒ 先查 headRefName（文档里那条形状真的能用）",
                  main(["merge", "--repo", "o/r", "234", "--wait-minutes", "1"]), 0)
            check("PR 号被换成真实分支名", seen_branch[-1], "feat/from-pr")
            check("--branch 仍旧能用（不破坏老写法）",
                  main(["merge", "--repo", "o/r", "--branch", "feat/y", "--wait-minutes", "1"]), 0)
            check("--branch 的值被取到", seen_branch[-1], "feat/y")
            check("默认不开自动同步（没人要求就不许动远端）", seen_auto[-1], False)
            check("默认不把 tag 签名当硬门（本仓历史上全是未签名，见 tag_gate）",
                  seen_signed[-1], False)
            check("--require-signed-tags 转成参数（且不被当成分支名吞掉）",
                  (main(["merge", "--repo", "o/r", "feat/t", "--require-signed-tags"]),
                   seen_signed[-1], seen_branch[-1]),
                  (0, True, "feat/t"))
            check("默认不带放行口令",
                  (main(["merge", "--repo", "o/r", "feat/g"]), seen_gap[-1]), (0, ""))
            check("--allow-protection-gap 转成留名口令",
                  (main(["merge", "--repo", "o/r", "feat/g", "--allow-protection-gap"]), seen_gap[-1]),
                  (0, "--allow-protection-gap"))
            check("--auto-sync 才转下去",
                  (main(["merge", "--repo", "o/r", "--remote", "origin", "--base", "main",
                         "feat/z", "--auto-sync"]), seen_auto[-1], seen_branch[-1]),
                  (0, True, "feat/z"))
            check("默认自动同步额度仍是 2", seen_budget[-1], 2)
            check("--auto-sync-max 可调额度（不吞分支名）",
                  (main(["merge", "--repo", "o/r", "feat/m", "--auto-sync", "--auto-sync-max", "4"]),
                   seen_budget[-1], seen_branch[-1]),
                  (0, 4, "feat/m"))
            check("--auto-sync-max 越界判用法错",
                  main(["merge", "--repo", "o/r", "feat/m", "--auto-sync-max", "11"]), 2)
            globals()["gh"] = lambda args, timeout=None: _CP(args, 1, "", "")
            buf = _mio.StringIO()
            with _mcl.redirect_stdout(buf):
                rc_missing = main(["merge", "--repo", "o/r", "999", "--wait-minutes", "1"])
            check("查不到分支名 ⇒ 判红且不拿猜的名字去合并",
                  (rc_missing, "拿不到 999 的分支名" in buf.getvalue()), (2, True))
            buf2 = _mio.StringIO()
            with _mcl.redirect_stdout(buf2):
                rc_usage = main(["merge", "--repo", "o/r"])
            check("用法错误也打 FAIL 前缀（管道 tail 吞不掉它）",
                  (rc_usage, buf2.getvalue().startswith("FAIL 用法")), (2, True))
            buf3 = _mio.StringIO()
            with _mcl.redirect_stdout(buf3):
                rc_sync = main(["pr", "sync", "--repo", "o/r"])
            check("其余用法入口同样带 FAIL 前缀", (rc_sync, buf3.getvalue().startswith("FAIL 用法")), (2, True))
        finally:
            policy_rows = globals()["check_rows"]
            real_watch = merge_real
            policy_msg = ("X Pull request o/r#34 is not mergeable: the base branch policy "
                          "prohibits the merge. To have the pull request merged after all the "
                          "requirements have been met, add the `--auto` flag.")
            behind_msg = ("X Pull request o/r#34 is not mergeable: the head branch is not up to "
                          "date with the base branch.")
            try:
                globals()["check_rows"] = lambda repo, branch: ([{"name": "CI", "bucket": "pass"}], "")

                def gh_policy(args, timeout=None):
                    if args[:2] == ["pr", "checks"] and "--watch" in args:
                        return _CP(args, 0, "", "")
                    if args[:2] == ["pr", "checks"]:
                        return _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"}]), "")
                    return _CP(args, 1, policy_msg, "")

                globals()["gh"] = gh_policy
                wait_clock = _Clock()
                globals()["time"] = wait_clock
                rc_policy = real_watch("feat/x", "o/r", attempts=3, pause=2)
                check("policy prohibits 只是检查没落定 ⇒ 继续按预算重试，不许提前放弃",
                      (rc_policy, wait_clock.slept), (1, [2, 2]))

                def gh_behind(args, timeout=None):
                    if args[:2] == ["pr", "checks"] and "--watch" in args:
                        return _CP(args, 0, "", "")
                    if args[:2] == ["pr", "checks"]:
                        return _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"}]), "")
                    return _CP(args, 1, behind_msg, "")

                globals()["gh"] = gh_behind
                forever_clock = _Clock()
                globals()["time"] = forever_clock
                check("head 落后主干 ⇒ 仍然立刻判红、一次都不重试",
                      (real_watch("feat/x", "o/r", attempts=3, pause=2), forever_clock.slept),
                      (1, []))
            finally:
                globals()["check_rows"] = policy_rows
                globals()["time"] = real_time
                globals()["gh"] = gh_real_merge
            globals()["watch_and_merge"] = merge_real
            globals()["gh"] = gh_real_merge

        sync_state = {"calls": [], "synced": False}
        BEHIND = ("X Pull request o/r#9 is not mergeable: the head branch is not up to date "
                  "with the base branch.")

        def pr_sync_ok(repo, number, dry_run=False):
            sync_state["calls"].append((repo, number, dry_run))
            sync_state["synced"] = True
            return 0

        def gh_auto(args, timeout=None):
            if args[:2] == ["pr", "checks"]:
                return _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"}]), "")
            if args[:2] == ["pr", "merge"] and sync_state["synced"]:
                return _CP(args, 0, "", "")
            return _CP(args, 1, BEHIND, "")

        keep_rows = globals()["check_rows"]
        keep_gh = globals()["gh"]
        keep_time = globals()["time"]
        keep_sync = globals()["pr_sync"]
        keep_list = globals()["open_pr_list"]
        auto_clock = _Clock()
        try:
            globals()["check_rows"] = lambda repo, branch: ([{"name": "CI", "bucket": "pass"}], "")
            globals()["time"] = auto_clock
            globals()["pr_sync"] = pr_sync_ok
            globals()["open_pr_list"] = lambda repo: [{"number": 233, "headRefName": "feat/x"}]
            globals()["gh"] = gh_auto
            rc_auto = watch_and_merge("feat/x", "o/r", attempts=4, pause=6, auto_sync=True)
            check("--auto-sync：自动把主干合进那一个 open PR 再试（不空睡）",
                  (rc_auto, sync_state["calls"], auto_clock.slept),
                  (0, [("o/r", "233", False)], []))
            sync_state["calls"] = []
            sync_state["synced"] = False
            globals()["gh"] = lambda args, timeout=None: (
                _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"}]), "")
                if args[:2] == ["pr", "checks"] else _CP(args, 1, BEHIND, ""))
            rc_cap = watch_and_merge("feat/x", "o/r", attempts=9, pause=3, auto_sync=True)
            check("--auto-sync 只有 2 次额度（主干一直动就停手，不许刷 merge commit）",
                  (rc_cap, len(sync_state["calls"])), (1, 2))
            sync_state["calls"] = []
            rc_cap3 = watch_and_merge("feat/x", "o/r", attempts=9, pause=3, auto_sync=True,
                                      auto_sync_budget=3)
            check("--auto-sync-max 放宽额度（3 次）",
                  (rc_cap3, len(sync_state["calls"])), (1, 3))
            sync_state["calls"] = []
            globals()["open_pr_list"] = lambda repo: [
                {"number": 7, "headRefName": "feat/x"}, {"number": 8, "headRefName": "feat/x"}]
            rc_two = watch_and_merge("feat/x", "o/r", attempts=4, pause=3, auto_sync=True)
            check("对应不上唯一 open PR ⇒ 判红且一次同步都不发（不猜编号去动别人的 PR）",
                  (rc_two, sync_state["calls"]), (1, []))
        finally:
            globals()["check_rows"] = keep_rows
            globals()["gh"] = keep_gh
            globals()["time"] = keep_time
            globals()["pr_sync"] = keep_sync
            globals()["open_pr_list"] = keep_list

        import contextlib as _ecx_to
        import io as _eix_to
        keep_srv = globals()["server_evidence"]
        keep_req = globals()["required_ledger"]
        keep_pe = globals()["pr_evidence"]
        try:
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            globals()["time"] = _Clock()
            globals()["server_evidence"] = lambda *a, **k: ([], [])
            globals()["required_ledger"] = lambda repo, base: (["CI"], "台账")
            globals()["pr_evidence"] = lambda repo, branch: ("c" * 40, "main")

            def gh_to(args, timeout=None):
                if args[:2] == ["pr", "checks"]:
                    return _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"}]), "")
                if args[:2] == ["pr", "merge"]:
                    return _CP(args, 1, "gh: could not reach api.github.com", "")
                return _CP(args, 0, "", "")

            globals()["gh"] = gh_to
            globals()["check_rows"] = lambda repo, branch: ([{"name": "CI", "bucket": "pending"}], "")
            buf_to = _eix_to.StringIO()
            with _ecx_to.redirect_stdout(buf_to):
                rc_timeout = watch_and_merge("feat/x", "o/r", attempts=3, pause=3)
            out_to = buf_to.getvalue()
            check("合并超时要把读数打出来：等了几轮、哪条必需检查没绿，而不是一句「合并超时」",
                  (rc_timeout, "等检查 3 轮" in out_to,
                   "必需检查 CI = pending（没跑不等于通过）" in out_to, "别抬同步额度" in out_to),
                  (1, True, True, True))

            rounds = {"i": 0}

            def rows_then_pending(repo, branch):
                rounds["i"] += 1
                bucket = "pass" if rounds["i"] <= 2 else "pending"
                return ([{"name": "CI", "bucket": bucket}], "")

            globals()["check_rows"] = rows_then_pending
            globals()["open_pr_list"] = lambda repo: []
            buf_tr = _eix_to.StringIO()
            with _ecx_to.redirect_stdout(buf_tr):
                rc_tried = watch_and_merge("feat/x", "o/r", attempts=3, pause=3)
            out_tr = buf_tr.getvalue()
            check("超时前真试过合并 ⇒ 报出试了几次和服务端最后一次拒的原话（不许只说超时）",
                  (rc_tried, "真试过合并 2 次" in out_tr,
                   "服务端最后一次拒的话术：gh: could not reach api.github.com" in out_tr),
                  (1, True, True))

            moves = {"n": 0}

            def pe_moving(repo, branch):
                moves["n"] += 1
                return ("a" * 40 if moves["n"] % 2 else "b" * 40), "main"

            globals()["pr_evidence"] = pe_moving
            globals()["check_rows"] = lambda repo, branch: ([{"name": "CI", "bucket": "pass"}], "")
            buf_hm = _eix_to.StringIO()
            with _ecx_to.redirect_stdout(buf_hm):
                rc_head = watch_and_merge("feat/x", "o/r", attempts=3, pause=3,
                                          allow_gap="自测放行")
            check("超时诊断点名 head 被主干带着动了几刀（活锁的读数，不写就等于没诊断）",
                  (rc_head, "head 被主干带着动了 3 次" in buf_hm.getvalue()), (1, True))

            keep_mas = globals()["merge_at_sha"]
            keep_pnb = globals()["pr_number_for_branch"]
            keep_psy = globals()["pr_sync"]
            globals()["pr_evidence"] = lambda repo, branch: ("c" * 40, "main")
            globals()["check_rows"] = lambda repo, branch: ([{"name": "CI", "bucket": "pass"}], "")
            globals()["pr_number_for_branch"] = lambda repo, branch: "900"
            globals()["merge_at_sha"] = lambda repo, number, sha: (
                False, "X the head branch is not up to date with the base branch.", "behind")
            globals()["pr_sync"] = lambda repo, number, dry_run=False: 0
            buf_sy = _eix_to.StringIO()
            with _ecx_to.redirect_stdout(buf_sy):
                rc_sync = watch_and_merge("feat/x", "o/r", attempts=2, pause=3,
                                         auto_sync=True, allow_gap="自测放行")
            check("超时诊断点名自动同步用了几次（抬额度就是把活锁藏起来，要说得出刷了几个 merge commit）",
                  (rc_sync, "自动同步用掉 2 次" in buf_sy.getvalue()), (1, True))
            globals()["merge_at_sha"] = keep_mas
            globals()["pr_number_for_branch"] = keep_pnb
            globals()["pr_sync"] = keep_psy
        finally:
            globals()["check_rows"] = keep_rows
            globals()["server_evidence"] = keep_srv
            globals()["required_ledger"] = keep_req
            globals()["pr_evidence"] = keep_pe
            globals()["open_pr_list"] = keep_list
            globals()["gh"] = keep_gh
            globals()["time"] = keep_time
            globals()["wait_for_checks"] = real_watch

        import contextlib as _ecx_lk
        import io as _eix_lk
        lk_names = ("_pid_alive", "merge_at_sha", "pr_number_for_branch", "check_rows", "gh",
                    "pr_evidence", "required_ledger", "server_evidence", "wait_for_checks",
                    "time", "delete_head_branch")
        keep_lk = {name: globals()[name] for name in lk_names}
        keep_lock_dir = os.environ.get("TRIT_MERGE_LOCK_DIR")
        lock_case = root / "merge-lock-case"
        os.environ["TRIT_MERGE_LOCK_DIR"] = str(lock_case)
        calls_lk: list[str] = []
        try:
            globals()["_pid_alive"] = lambda pid: True
            globals()["merge_at_sha"] = lambda repo, number, sha: (
                calls_lk.append(number) or (True, "", ""))
            globals()["pr_number_for_branch"] = lambda repo, branch: "233"
            globals()["check_rows"] = lambda repo, branch: ([{"name": "CI", "bucket": "pass"}], "")
            globals()["pr_evidence"] = lambda repo, branch: ("c" * 40, "main")
            globals()["required_ledger"] = lambda repo, base: (["CI"], "台账")
            globals()["server_evidence"] = lambda *a, **k: ([], [])
            globals()["wait_for_checks"] = lambda repo, branch, attempts=1, pause=1: 0
            globals()["delete_head_branch"] = lambda repo, branch: None
            globals()["time"] = _Clock()
            globals()["gh"] = lambda args, timeout=None: (
                _CP(args, 0, json.dumps([{"name": "CI", "bucket": "pass"}]), "")
                if args[:2] == ["pr", "checks"] else _CP(args, 0, "", ""))

            def write_lock(pid, target):
                lock_case.mkdir(parents=True, exist_ok=True)
                for name, value in (("pid", pid), ("target", target)):
                    if value is not None:
                        (lock_case / name).write_text(str(value), encoding="utf-8")

            write_lock(None, None)
            rc_free = watch_and_merge("feat/x", "o/r", attempts=1, pause=3)
            check("没人占主干 ⇒ 照旧合并，用完把锁放掉（不留残锁挡下一轮）",
                  (rc_free, calls_lk, (lock_case / "pid").exists()), (0, ["233"], False))

            calls_lk.clear()
            write_lock(4242, "feat/other")
            buf_busy = _eix_lk.StringIO()
            with _ecx_lk.redirect_stdout(buf_busy):
                rc_busy = watch_and_merge("feat/x", "o/r", attempts=1, pause=3)
            check("别的 merge 正占着主干 ⇒ 一轮都不动它（不插队），等锁轮次要进超时诊断",
                  (rc_busy, calls_lk, "等主干单飞锁 1 轮" in buf_busy.getvalue()), (1, [], True))

            calls_lk.clear()
            globals()["_pid_alive"] = lambda pid: False
            buf_stale = _eix_lk.StringIO()
            with _ecx_lk.redirect_stdout(buf_stale):
                rc_stale = watch_and_merge("feat/x", "o/r", attempts=1, pause=3)
            check("持锁进程已经死了 ⇒ 接管陈旧锁照样合，并把接管说出口（不许静默吞）",
                  (rc_stale, calls_lk, "接管陈旧锁" in buf_stale.getvalue()), (0, ["233"], True))

            calls_lk.clear()
            globals()["_pid_alive"] = lambda pid: True
            write_lock(None, "feat/other")
            buf_nopid = _eix_lk.StringIO()
            with _ecx_lk.redirect_stdout(buf_nopid):
                rc_nopid = watch_and_merge("feat/x", "o/r", attempts=1, pause=3)
            check("锁里读不到 pid ⇒ 不猜持有者死了，照样不动主干（读不到 ≠ 空着）",
                  (rc_nopid, calls_lk, "不猜它死了" in buf_nopid.getvalue()), (1, [], True))

            calls_lk.clear()
            write_lock(4242, "feat/other")
            os.environ["TRIT_MERGE_ALLOW_CONCURRENT"] = "1"
            buf_force = _eix_lk.StringIO()
            with _ecx_lk.redirect_stdout(buf_force):
                rc_force = watch_and_merge("feat/x", "o/r", attempts=1, pause=3)
            check("显式并行口令 ⇒ 放行并报出口令名，且不删别人的锁（口令是免责不是清场）",
                  (rc_force, calls_lk, (lock_case / "pid").read_text(encoding="utf-8"),
                   "并行已显式允许" in buf_force.getvalue()), (0, ["233"], "4242", True))

            merge_lock_hold("feat/hold")
            held_lk = merge_lock_read(merge_lock_dir())
            check("锁里要写清是谁、在合哪条（接管时点不出名字就等于没说）",
                  (held_lk.get("pid") == os.getpid(), held_lk.get("target")), (True, "feat/hold"))
            merge_lock_release()
            check("放锁要把目录清掉（残锁会让下一轮白等）", merge_lock_dir().exists(), False)
        finally:
            os.environ.pop("TRIT_MERGE_ALLOW_CONCURRENT", None)
            if keep_lock_dir is None:
                os.environ.pop("TRIT_MERGE_LOCK_DIR", None)
            else:
                os.environ["TRIT_MERGE_LOCK_DIR"] = keep_lock_dir
            globals().update(keep_lk)

        # 2**31-1 是奇数，而 Windows 的 pid 都是 4 的倍数；POSIX 上 pid_max 也远不到它 ⇒ 必然不存在。
        check("自己的 pid 说得出活着；pid≤0 与不存在的 pid 说得出死（判据不吃异常）",
              (_pid_alive(os.getpid()), _pid_alive(0), _pid_alive(-1), _pid_alive(2 ** 31 - 1)),
              (True, False, False, False))

        # 上一条在 Windows 上杀不掉「pid≤0 也去探」这个变异：OpenProcess 对 0/负数本来就失败。
        # POSIX 上少了这道守卫，os.kill(-1, 0) 是向调用者能碰到的**全体进程**广播信号，不是查存活，
        # os.kill(0, 0) 查的是进程组 ⇒ 必须断言「非正的 pid 压根不许走到探 OS 那一步」。
        keep_os = globals()["os"]
        probed = []

        class _Posixish:
            name = "posix"

            def kill(self, pid, sig):
                probed.append(pid)
                return None

            def __getattr__(self, key):
                return getattr(keep_os, key)

        globals()["os"] = _Posixish()
        try:
            check("pid≤0 在 POSIX 口径下也不去探 OS（os.kill(-1,0) 是广播信号，不是查存活）",
                  (_pid_alive(0), _pid_alive(-1), probed), (False, False, []))
        finally:
            globals()["os"] = keep_os
        keep_dir_env = os.environ.pop("TRIT_MERGE_LOCK_DIR", None)
        keep_git_fn = globals()["git"]
        try:
            globals()["git"] = lambda args, cwd=None: _CP(
                args, 0, ("C:/x/trit/.git/worktrees/t2\n" if "--git-dir" in args
                          else "C:/x/trit/.git\n"), "")
            check("锁落在 git-common-dir：worktree 各拿一把等于没锁（并发合并就是这么来的）",
                  merge_lock_dir(pathlib.Path("C:/x/trit")).as_posix(), "C:/x/trit/.git/trit-merge.lock")
            globals()["git"] = lambda args, cwd=None: _CP(args, 0, ".git\n", "")
            check("common-dir 是相对路径时拼回仓库根（每个 worktree 的 cwd 不一样）",
                  merge_lock_dir(pathlib.Path("C:/x/trit")).as_posix(), "C:/x/trit/.git/trit-merge.lock")
            os.environ["TRIT_MERGE_LOCK_DIR"] = "D:/other/lock"
            check("口令指到哪就锁哪（自测与并行调试都靠它）",
                  merge_lock_dir(pathlib.Path("C:/x/trit")).as_posix(), "D:/other/lock")
            os.environ.pop("TRIT_MERGE_LOCK_DIR", None)
            globals()["git"] = lambda args, cwd=None: _CP(args, 1, "", "")
            check("git 读不到 common-dir ⇒ 退回仓库自己的 .git，不编绝对路径",
                  merge_lock_dir(pathlib.Path("C:/x/trit")).as_posix(), "C:/x/trit/.git/trit-merge.lock")
            keep_pl = pathlib.Path

            class _PosixPathLike:
                # 在 Windows 上模拟 POSIX 的 Path：只有 / 开头才算绝对路径（C:/ 盘符路径不算）。
                def __init__(self, s):
                    self._s = str(s)

                def is_absolute(self):
                    return self._s.startswith("/")

                def __truediv__(self, other):
                    return _PosixPathLike(self._s + "/" + str(other))

                def __rtruediv__(self, other):
                    return _PosixPathLike(str(other) + "/" + self._s)

                def as_posix(self):
                    return self._s.replace("\\", "/")

            try:
                pathlib.Path = _PosixPathLike
                globals()["git"] = lambda args, cwd=None: _CP(args, 0, "C:/x/trit/.git\n", "")
                check("POSIX 的 pathlib 把 C:/ 当相对路径 ⇒ 盘符口径兜住，锁不落在拼错的目录里",
                      merge_lock_dir(pathlib.Path("C:/x/trit")).as_posix(), "C:/x/trit/.git/trit-merge.lock")
            finally:
                pathlib.Path = keep_pl
        finally:
            globals()["git"] = keep_git_fn
            if keep_dir_env is not None:
                os.environ["TRIT_MERGE_LOCK_DIR"] = keep_dir_env

        import contextlib as _ecx_pv
        import io as _eix_pv
        keep_git_pv = globals()["git"]
        blob_a, blob_b = "a" * 40, "b" * 40

        def pv_git(mine=blob_a, mine_rc=0, trunk=blob_a, trunk_rc=0, back="0", fwd="0"):
            def _g(args, cwd=None):
                if args[0] == "hash-object":
                    return _CP(args, mine_rc, (mine + "\n") if mine_rc == 0 else "")
                if args[0] == "rev-parse":
                    return _CP(args, trunk_rc, (trunk + "\n") if trunk_rc == 0 else "")
                if args[0] == "rev-list":
                    return _CP(args, 0, (back if "HEAD..origin/main" in args else fwd) + "\n")
                return _CP(args, 0, "")
            return _g

        def pv_case(**kw):
            buf_pv = _eix_pv.StringIO()
            globals()["git"] = pv_git(**kw)
            try:
                with _ecx_pv.redirect_stdout(buf_pv):
                    got = report_gate_provenance()
            finally:
                globals()["git"] = keep_git_pv
            return got, buf_pv.getvalue()

        try:
            st_pv, out_pv = pv_case(mine=blob_a, trunk=blob_a)
            check("门与 main 逐字相同 ⇒ 只说相同，不说旧", (st_pv, "旧" in out_pv), ("same", False))
            st_pv, out_pv = pv_case(mine=blob_a, trunk=blob_b, back="17")
            check("副本比 main 旧 ⇒ 点名旧、给出落后的 commit 数、并说清哪些门没生效",
                  (st_pv, "17" in out_pv, "绑 SHA" in out_pv, "工作区" in out_pv),
                  ("old", True, True, False))
            st_pv, out_pv = pv_case(mine=blob_a, trunk=blob_b, fwd="3")
            check("只是比 main 新（正在做合并链的改动）⇒ 说新，不说旧",
                  (st_pv, "旧" in out_pv), ("new", False))
            st_pv, out_pv = pv_case(mine=blob_a, trunk=blob_b, back="4", fwd="2")
            check("与 main 分叉 ⇒ 不许挑一边说成旧或新", (st_pv, "4" in out_pv, "2" in out_pv),
                  ("diverged", True, True))
            st_pv, out_pv = pv_case(mine=blob_a, trunk=blob_b)
            check("同一 commit 但工作区改过 ⇒ 说没提交，不说落后", (st_pv, "落后" in out_pv),
                  ("local", False))
            st_pv, out_pv = pv_case(trunk_rc=128)
            check("读不到 main 上那份 ⇒ 说读不到，不许当成一致",
                  (st_pv, "逐字相同" in out_pv, "不猜" in out_pv), ("unknown", False, True))
            st_pv, out_pv = pv_case(mine="", mine_rc=128)
            check("手上这份算不出 blob ⇒ 同样是读不到，不猜", (st_pv, out_pv.startswith("门版本：读不到")),
                  ("unknown", True))
            globals()["git"] = pv_git(mine=blob_a, trunk=blob_b, back="17")
            rc_pv = gate_provenance()
            globals()["git"] = keep_git_pv
            check("读数只说话不拦路：比 main 旧也照样给出状态", rc_pv[0], "old")
        finally:
            globals()["git"] = keep_git_pv

        import contextlib as _ecx_sb
        import io as _eix_sb
        keep_gh_sb = globals()["gh"]
        sb_box = {"deleted": [], "listed": [], "probed": []}

        def sb_gh(rows=None, rc=0, raw=None, del_rc=0, probe_rc=0, probe_out="sha"):
            """假 gh：open PR 清单按夹具给，DELETE 记进 sb_box["deleted"]，ref 查询按 probe_* 给。"""
            def _g(args):
                if args[:2] == ["pr", "list"]:
                    sb_box["listed"].append(list(args))
                    if rc:
                        return _CP(args, rc, "", "gh: could not reach api.github.com")
                    return _CP(args, 0, json.dumps(rows) if raw is None else raw, "")
                if args[:3] == ["api", "-X", "DELETE"]:
                    sb_box["deleted"].append(args[3])
                    return _CP(args, del_rc, "", "gh: could not be found")
                if args[0] == "api" and len(args) > 1 and args[1].startswith("repos/"):
                    sb_box["probed"].append(args[1])
                    return _CP(args, probe_rc, probe_out, "")
                return _CP(args, 0, "CI\n", "")
            return _g

        def sb_case(branch="feat/a", **kw):
            sb_box.update(deleted=[], listed=[], probed=[])
            globals()["gh"] = sb_gh(**kw)
            buf_sb = _eix_sb.StringIO()
            try:
                with _ecx_sb.redirect_stdout(buf_sb):
                    delete_head_branch("o/r", branch)
            finally:
                globals()["gh"] = keep_gh_sb
            return buf_sb.getvalue(), list(sb_box["deleted"])

        try:
            out_sb, del_sb = sb_case(rows=[])
            check("没人拿这条分支当 base ⇒ 照旧删掉 head 分支",
                  (del_sb, "留着不删" in out_sb), (["repos/o/r/git/refs/heads/feat/a"], False))
            out_sb, del_sb = sb_case(rows=[{"number": 1077, "baseRefName": "feat/a"}])
            check("还有 open PR 拿它当 base ⇒ 不删，并点名是哪一条（删了下层就没落脚点）",
                  (del_sb, "留着不删" in out_sb, "#1077" in out_sb), ([], True, True))
            out_sb, del_sb = sb_case(rows=[{"number": 1082, "baseRefName": "feat/a"},
                                           {"number": 1081, "baseRefName": "feat/a"},
                                           {"number": 1082, "baseRefName": "feat/a"}])
            check("两条叠在上面 ⇒ 都点名，编号去重且升序（不是只说「有下层」）",
                  (del_sb, "#1081" in out_sb, "#1082" in out_sb, out_sb.count("#1082")),
                  ([], True, True, 1))
            out_sb, del_sb = sb_case(rows=[{"number": 9, "baseRefName": "feat/other"}])
            check("当 base 的是别的分支 ⇒ 与这条无关，照删",
                  (len(del_sb), "留着不删" in out_sb), (1, False))
            out_sb, del_sb = sb_case(rows=[], rc=128)
            check("gh 读不到 open PR ⇒ 不删（读不到 ≠ 没人在用）",
                  (del_sb, "留着不删" in out_sb, "读不出" in out_sb), ([], True, True))
            out_sb, del_sb = sb_case(raw="不是 json")
            check("清单输出不是 JSON ⇒ 同样算读不到，不删也不抛异常",
                  (del_sb, "留着不删" in out_sb), ([], True))
            gone_404 = '{"message":"Not Found","status":"404"}gh: Not Found (HTTP 404)'
            out_sb, del_sb = sb_case(rows=[], del_rc=1, probe_rc=1, probe_out=gone_404)
            check("DELETE 报错但远端查它是 404 ⇒ 说「没东西可删」，别再赖 fork 在别人仓",
                  ("不用管" in out_sb, "fork" in out_sb, sb_box["probed"]),
                  (True, False, ["repos/o/r/git/refs/heads/feat/a"]))
            out_sb, del_sb = sb_case(rows=[], del_rc=1, probe_rc=0)
            check("DELETE 报错且分支确实还在 ⇒ 照旧说明原因，不许改口说已经删过",
                  ("没删掉" in out_sb, "不用管" in out_sb), (True, False))
            out_sb, del_sb = sb_case(rows=[], del_rc=1, probe_rc=1,
                                     probe_out="gh: could not reach api.github.com")
            check("确认查询自己挂了（不是 404）⇒ 保守当「还在」报，没核实的不说成已删",
                  ("没删掉" in out_sb, "不用管" in out_sb), (True, False))
            keep_gh_idx = globals()["gh"]
            globals()["gh"] = sb_gh(rows=[{"number": 1080, "baseRefName": "feat/a"},
                                          {"number": 1074, "baseRefName": "main"},
                                          {"baseRefName": "feat/a"},
                                          {"number": "x", "baseRefName": "feat/b"}])
            idx_sb = open_base_index("o/r")
            globals()["gh"] = keep_gh_idx
            check("open_base_index 按 base 分组：没编号的行不进索引，main 也照实分组",
                  idx_sb, {"feat/a": [1080], "main": [1074]})
            globals()["gh"] = sb_gh(rows=[], rc=128)
            users_sb = stack_base_users("o/r", "feat/a")
            globals()["gh"] = keep_gh_sb
            check("读不到时 stack_base_users 给 None 而不是空表（空表=可以删）", users_sb, None)
        finally:
            globals()["gh"] = keep_gh_sb

        real_gh = globals()["gh"]
        import subprocess as _sp
        try:
            globals()["gh"] = lambda args, timeout=None: _sp.CompletedProcess(args, 0,
                                                                 '[{"name":"a","bucket":"pass"}]', "")
            check("check_rows 走 JSON：正常返回行",
                  check_rows("o/r", "b"), ([{"name": "a", "bucket": "pass"}], ""))
            globals()["gh"] = lambda args, timeout=None: _sp.CompletedProcess(
                args, 1, "no checks reported on this pull request", "")
            check("check_rows：还没注册算竞态，返回 none 而不是空表冒充通过",
                  check_rows("o/r", "b"), ([], "none"))
            globals()["gh"] = lambda args, timeout=None: _sp.CompletedProcess(args, 0, "not json", "")
            bad_rows, bad_state = check_rows("o/r", "b")
            check("check_rows：输出形状不认识 ⇒ 返回原因（不静默）",
                  (bad_rows, bad_state != ""), ([], True))
            globals()["gh"] = lambda args, timeout=None: _sp.CompletedProcess(args, 1, "", "")
            err_rows, err_state = check_rows("o/r", "b")
            globals()["gh"] = lambda args, timeout=None: _sp.CompletedProcess(args, 0, '{"a": 1}', "")
            obj_rows, obj_state = check_rows("o/r", "b")
            check("checks 返回对象而不是数组 ⇒ 返回原因（不静默当成没检查）",
                  (obj_rows, obj_state != ""), ([], True))
            check("bucket 为空当知不了状态：先等而不是立刻判过",
                  merge_gate.verdict([{"name": "x", "bucket": ""}], "")[0], "wait")
            check("check_rows：gh 失败且没输出 ⇒ 返回原因",
                  (err_rows, err_state.startswith("gh pr checks 返回码")), ([], True))
        finally:
            globals()["gh"] = real_gh
        check("通过不算 pending", has_pending("CI\tpass\t1s\thttps://x"), False)
        check("文件重叠 Jaccard", round(file_jaccard(["a", "b"], ["a", "b", "c"]), 6), 0.666667)
        now = 2_000_000_000
        sample = [
            {"number": 1, "isDraft": False, "updatedAt": "2033-05-18T03:00:00Z", "mergeable": "MERGEABLE",
             "statusCheckRollup": [{"name": "CI"}], "files": [{"path": "a"}]},
            {"number": 2, "isDraft": True, "updatedAt": "2033-05-18T03:00:00Z", "mergeable": "MERGEABLE",
             "statusCheckRollup": [{"name": "CI"}], "files": [{"path": "b"}]},
            {"number": 3, "isDraft": False, "updatedAt": "2020-01-01T00:00:00Z", "mergeable": "CONFLICTING",
             "statusCheckRollup": [], "files": [{"path": "x"}]},
        ]
        labels1 = classify_pr(sample[0], now, 14, ["CI"], sample[1:])
        check("正常 PR 无标签", labels1, [])
        check("草稿被标", classify_pr(sample[1], now, 14, ["CI"], [sample[0], sample[2]]), ["draft"])
        labels3 = classify_pr(sample[2], now, 14, ["CI"], [sample[0], sample[1]])
        check("陈旧+冲突+缺检查", set(labels3) >= {"stale", "conflicting", "missing-required-check"}, True)
        duplicate = {"number": 9, "isDraft": False, "updatedAt": "2033-05-18T03:00:00Z",
                     "mergeable": "MERGEABLE", "statusCheckRollup": [{"name": "CI"}], "files": [{"path": "a"}]}
        check("重复 PR 被标", classify_pr(duplicate, now, 14, ["CI"], [sample[0]]), ["superseded-by-#1"])
        sep, end = chr(31), chr(30)
        sample_log = f"aaa111{sep}feat: x{chr(10)}Signed-off-by: t <t@e>{end}bbb222{sep}fix: y{end}"
        check("DCO 找出缺签名的提交", missing_signoff(sample_log), ["bbb222"])
        rows = [
            {"sha": "same", "workflow": "CI", "run": 1, "jobs": {"CI": "success", "t3": "success"}},
            {"sha": "same", "workflow": "CI", "run": 2, "jobs": {"CI": "failure", "t3": "success"}},
            {"sha": "other", "workflow": "CI", "run": 3, "jobs": {"CI": "success"}},
            {"sha": "other", "workflow": "CI", "run": 4, "jobs": {"CI": "success"}},
            # 不同 workflow 的 job 集合不同，不该互相比出 "missing"
            {"sha": "same", "workflow": "t3", "run": 5, "jobs": {"t3 fmt + clippy + test": "success"}},
        ]
        groups = flaky_groups(rows)
        check("flake 只报不一致的 job", [(g["sha"], list(g["unstable"])) for g in groups], [("same", ["CI"])])
        # flake 取明细：取不到 / 看不懂 / 超预算，都不许算成「看过且一致」
        pair = {("aaaaaaaa", "CI"): [{"databaseId": 1}, {"databaseId": 2}]}
        ok_detail = lambda run: (0, '{"jobs": [{"name": "CI", "conclusion": "success"}]}')
        judged, skipped = judge_runs(pair, ok_detail)
        check("明细取得到 ⇒ 两个 run 都可判", (len(judged), skipped), (2, []))
        judged, skipped = judge_runs(pair, lambda run: (1, "HTTP 502"))
        check("明细取不到 ⇒ 逐个算未判（不静默跳过）", (judged, len(skipped)), ([], 2))
        judged, skipped = judge_runs(pair, lambda run: (0, '{"job": []}'))
        check("输出形状变了 ⇒ 算未判而不是「没有 job」", (judged, any("解析不出来" in s for s in skipped)), ([], True))
        judged, skipped = judge_runs(pair, ok_detail, 1)
        check("超预算的 run 点名（不能当成看过）", (len(judged), len(skipped)), (1, 1))
        check("有未判又没有不一致 ⇒ rc=1（收尾不许报绿）", flake_report(3, [], ["x"])[0], 1)
        check("都判过又没有不一致 ⇒ rc=0",
              flake_report(3, [{"sha": "s", "workflow": "CI", "run": 1, "jobs": {"CI": "success"}}], [])[0], 0)
        check("真发现不一致 ⇒ rc=0（口径不变，只修假绿）",
              flake_report(2, [{"sha": "s", "workflow": "CI", "run": 1, "jobs": {"CI": "success"}},
                               {"sha": "s", "workflow": "CI", "run": 2, "jobs": {"CI": "failure"}}], [])[0], 0)
        check("默认 base 优先 main", pick_base(["main", "master"]), "main")
        check("只有 master 时用 master", pick_base(["master"]), "master")
        check("都没有时回落 main", pick_base([]), "main")

        # 保护规则一键对账（本地台账 → GitHub）：读空不许当成"撤掉保护"
        checks_file = root / "checks.txt"
        checks_file.write_text("# 注释\n\nMSRV (1.88)\n  wasm (wasm32 build)  \n", encoding="utf-8")
        check("必需检查台账读正文", read_required_checks(checks_file),
              ["MSRV (1.88)", "wasm (wasm32 build)"])
        check("台账不存在算空清单", read_required_checks(root / "nope.txt"), [])
        check("PUT 前剥掉只读 url", strip_urls({"url": "x", "a": {"url": "y", "b": [1]}}),
              {"a": {"b": [1]}})
        bare = build_protection_body(
            {"required_status_checks": {"strict": True, "contexts": ["CI"], "url": "https://api/x"},
             "url": "https://api/y",
             "enforce_admins": {"enabled": True, "url": "https://api/z"},
             "restrictions": {"url": "https://api/r", "users": ["a"]}},
            ["CI", "新门"])
        check("payload 里不许有任何只读 url（GET 原样送回必 422）", has_url_key(bare), False)
        check("payload 必须带 restrictions 键（缺了也 422）", "restrictions" in bare, True)
        check("enforce_admins 要布尔不是对象", bare["enforce_admins"], True)
        check("要推的清单原样进 checks 的 context", [c["context"] for c in bare["required_status_checks"]["checks"]],
              ["CI", "新门"])
        check("required_status_checks 不能同时送 contexts 与 checks（GitHub oneOf 必 422）",
              sorted(bare["required_status_checks"]), ["checks", "strict"])
        check("PUT 必须带上 checks 的 app_id 绑定（只送 contexts 会洗掉服务端绑定）",
              bare["required_status_checks"]["checks"],
              [{"context": "CI", "app_id": 15368}, {"context": "新门", "app_id": 15368}])
        bound = build_protection_body(
            {"required_status_checks": {"strict": True, "contexts": ["CI"],
                                        "checks": [{"context": "CI", "app_id": 12345}]}},
            ["CI", "新门"])
        check("已有上下文的 app_id 原样沿用，新门才落到 Actions App",
              bound["required_status_checks"]["checks"],
              [{"context": "CI", "app_id": 12345}, {"context": "新门", "app_id": 15368}])
        check("没有 restrictions 时也显式给 null", build_protection_body({}, ["CI"])["restrictions"], None)
        check("签名开关不点名就沿用服务端现值（PUT 是整份替换，不送等于关掉它）",
              build_protection_body({"required_signatures": {"enabled": True}}, ["CI"])
              ["required_signatures"], True)
        check("GET 回来的规则里没有签名节点 ⇒ 按关处理",
              build_protection_body({}, ["CI"])["required_signatures"], False)
        check("点名要开才写 True",
              build_protection_body({"required_signatures": {"enabled": False}}, ["CI"], True)
              ["required_signatures"], True)
        # 2026-12-03 实测：按 GET 的形状送 `{"enabled": true}` 被 GitHub 整份 422 拒
        # （"is not a boolean"），而上面三条只对了值、没对形状——值对而形状错的 payload
        # 一个也拦不住，所以把 schema 本身钉成断言。
        check("PUT 里的签名开关必须是布尔而不是对象（对象形状必 422）",
              isinstance(build_protection_body({}, ["CI"])["required_signatures"], dict), False)
        hostile = {"required_status_checks": {"strict": True, "contexts": ["CI"]},
                   "allow_force_pushes": {"enabled": True}, "allow_deletions": {"enabled": True},
                   "enforce_admins": {"enabled": False}}
        flip_keys = ("allow_force_pushes", "allow_deletions", "enforce_admins")
        check("服务端开关翻脸 ⇒ PUT 顺手翻回安全值（报缺口的命令得真修得动）",
              [build_protection_body(hostile, ["CI"])[k] for k in flip_keys], [False, False, True])
        check("--keep-server-switches ⇒ 一个开关都不动",
              [build_protection_body(hostile, ["CI"], keep_switches=True)[k] for k in flip_keys],
              [True, True, False])
        check("开关读不到 ⇒ 不新增没读过的键，但 enforce_admins 落回判据表的安全值（留默认=关掉）",
              ("allow_force_pushes" in build_protection_body({}, ["CI"]),
               build_protection_body({}, ["CI"])["enforce_admins"]), (False, True))
        check("翻脸清单点名的是同那三个开关（与安全值表同源）",
              merge_gate.switch_flips(hostile),
              [("allow_deletions", False), ("allow_force_pushes", False), ("enforce_admins", True)])
        sign_calls: list[str] = []
        app_back: list[int] = [15368]
        gh_real_sign = globals()["gh"]

        def fake_sign_gh(args):
            line = " ".join(args)
            sign_calls.append(line)
            if line.startswith("api -X PUT"):
                return subprocess.CompletedProcess(args, 0, "{}", "")
            if line == "api repos/o/r/branches/main":
                return subprocess.CompletedProcess(args, 0, json.dumps({"protected": True}), "")
            if line == "api repos/o/r/branches/main/protection":
                return subprocess.CompletedProcess(args, 0, json.dumps({
                    "required_status_checks": {"strict": True, "contexts": ["CI"],
                                               "checks": [{"context": "CI", "app_id": 15368}]},
                    "required_signatures": {"enabled": bool(sign_back[0])},
                    **switch_back[0]}), "")
            if "required_status_checks" in line:
                return subprocess.CompletedProcess(args, 0, json.dumps({
                    "contexts": ["CI"],
                    "checks": [{"context": "CI", "app_id": app_back[0]}]}), "")
            if "required_signatures" in line:
                if sign_back[0] is None:
                    return subprocess.CompletedProcess(args, 1, "gh: Not Found (HTTP 404)", "")
                return subprocess.CompletedProcess(args, 0,
                                                   json.dumps({"enabled": sign_back[0]}), "")
            return subprocess.CompletedProcess(args, 1, "自测里不该走到的调用：" + line, "")

        sign_back: list[object] = [True]
        switch_back: list[dict] = [{}]
        try:
            import contextlib as _pcl
            import io as _pio
            globals()["gh"] = fake_sign_gh
            check("签名开关写完读回一致 ⇒ 过",
                  apply_required_checks("o/r", "main", {"required_status_checks":
                                                        {"strict": True, "contexts": ["CI"]},
                                                        "required_signatures": {"enabled": True}},
                                        ["CI"], False, sign=True), 0)
            app_back[0] = 0
            buf_app = _pio.StringIO()
            with _pcl.redirect_stdout(buf_app):
                rc_app = apply_required_checks(
                    "o/r", "main", {"required_status_checks":
                                    {"strict": True, "contexts": ["CI"],
                                     "checks": [{"context": "CI", "app_id": 15368}]},
                                    "required_signatures": {"enabled": True}},
                    ["CI"], False)
            check("PUT 200 但 checks 的 app_id 被洗掉/改掉 ⇒ 判红",
                  (rc_app, "app_id 期望 15368 实得 0" in buf_app.getvalue()), (1, True))
            app_back[0] = 15368
            sign_back[0] = False
            check("PUT 返回 200 但开关没生效 ⇒ 判红（不许当写过）",
                  apply_required_checks("o/r", "main", {"required_status_checks":
                                                        {"strict": True, "contexts": ["CI"]}},
                                        ["CI"], False, sign=True), 1)
            sign_back[0] = None
            buf_noread = _pio.StringIO()
            with _pcl.redirect_stdout(buf_noread):
                rc_noread = apply_required_checks("o/r", "main", {"required_status_checks":
                                                                  {"strict": True,
                                                                   "contexts": ["CI"]}},
                                                  ["CI"], False, sign=True)
            check("签名开关写完读不回 ⇒ 判红（读不到不算生效）",
                  (rc_noread, "写完读不回" in buf_noread.getvalue()), (1, True))
            sign_back[0] = False
            sign_calls.clear()
            check("没点名 sign ⇒ 不去读签名开关（少一次无谓的 GET）",
                  apply_required_checks("o/r", "main", {"required_status_checks":
                                                        {"strict": True, "contexts": ["CI"]},
                                                        "required_signatures": {"enabled": False}},
                                        ["CI"], False), 0)
            check("没点名时确实没读签名开关",
                  any("required_signatures" in line for line in sign_calls), False)
            buf_dry = _pio.StringIO()
            with _pcl.redirect_stdout(buf_dry):
                rc_dry = apply_required_checks("o/r", "main", {"required_status_checks":
                                                               {"strict": True,
                                                                "contexts": ["CI"]}},
                                               ["CI"], True, sign=True)
            check("dry-run 要说清签名开关将被写成什么",
                  (rc_dry, "required_signatures → 开（这次显式改）" in buf_dry.getvalue()), (0, True))
            sign_back[0] = True
            buf_keep = _pio.StringIO()
            with _pcl.redirect_stdout(buf_keep):
                apply_required_checks("o/r", "main", {"required_status_checks":
                                                      {"strict": True, "contexts": ["CI"]},
                                                      "required_signatures": {"enabled": True}},
                                      ["CI"], True)
            check("不点名时 dry-run 说「沿用服务端现值」且报的是现值",
                  "required_signatures → 开（沿用服务端现值）" in buf_keep.getvalue(), True)
            hostile_rule = {"required_status_checks": {"strict": True, "contexts": ["CI"]},
                            "required_signatures": {"enabled": False},
                            "allow_force_pushes": {"enabled": True}}
            buf_fdry = _pio.StringIO()
            with _pcl.redirect_stdout(buf_fdry):
                rc_fdry = apply_required_checks("o/r", "main", hostile_rule, ["CI"], True)
            check("dry-run 要点名哪个开关被翻回什么（不写远端也要看得见）",
                  (rc_fdry, "allow_force_pushes → 关" in buf_fdry.getvalue()), (0, True))
            switch_back[0] = {"allow_force_pushes": {"enabled": False}}
            buf_flip = _pio.StringIO()
            with _pcl.redirect_stdout(buf_flip):
                rc_flip = apply_required_checks("o/r", "main", hostile_rule, ["CI"], False)
            check("翻脸值写下去并核对过 ⇒ 过，且要说清改了哪个开关",
                  (rc_flip, "已把 allow_force_pushes 翻回安全值并核对过" in buf_flip.getvalue()), (0, True))
            switch_back[0] = {"allow_force_pushes": {"enabled": True}}
            buf_stale = _pio.StringIO()
            with _pcl.redirect_stdout(buf_stale):
                rc_stale = apply_required_checks("o/r", "main", hostile_rule, ["CI"], False)
            check("PUT 200 但开关没翻 ⇒ 判红并点名（不许当成写过）",
                  (rc_stale, "保护开关没真翻回去" in buf_stale.getvalue()), (1, True))
            switch_back[0] = {}
            sign_calls.clear()
            rc_keep_sw = apply_required_checks("o/r", "main",
                                               {**hostile_rule, "enforce_admins": {"enabled": False}},
                                               ["CI"], False, keep_switches=True)
            check("--keep-server-switches ⇒ 不动开关，也不为此多读一遍整份规则",
                  (rc_keep_sw, any(line == "api repos/o/r/branches/main/protection"
                                   for line in sign_calls)), (0, False))
            buf_blind = _pio.StringIO()
            with _pcl.redirect_stdout(buf_blind):
                rc_blind = apply_required_checks("o/r", "main", hostile_rule, ["CI"], False,
                                                 keep_switches=True)
            check("keep-server-switches 但开关值压根没读到 ⇒ 拒写（PUT 会把读不到的项按默认关掉）",
                  (rc_blind, "读不到" in buf_blind.getvalue()), (1, True))
            buf_note = _pio.StringIO()
            with _pcl.redirect_stdout(buf_note):
                rc_note = protect("o/r", "main", False, False, False, True)
            check("开关没写服务端时必须明说没写",
                  (rc_note, "要配 --apply" in buf_note.getvalue()), (0, True))
        finally:
            globals()["gh"] = gh_real_sign
        # 分支一条保护都没有时，`branch protect --apply` 必须真能把保护建起来——
        # 合并那半边已经把"主干没保护"判红了，修法只报一句"确实没保护"就是 L196 那类报而不修。
        gh_real_create = globals()["gh"]
        create_calls: list[str] = []
        create_bodies: list[dict] = []

        def fake_create_gh(args):
            line = " ".join(args)
            create_calls.append(line)
            if line.startswith("api -X PUT"):
                create_bodies.append(json.loads(pathlib.Path(args[-1]).read_text(encoding="utf-8")))
                return _CP(args, 0, "{}", "")
            if line == "api repos/o/r/branches/main":
                return _CP(args, 0, json.dumps({"protected": False}), "")
            if line.endswith("/protection"):
                return _CP(args, 0, json.dumps({name: {"enabled": val}
                                                for name, val in merge_gate.SAFE_SWITCHES.items()}), "")
            if "required_status_checks" in line:
                got_checks = (create_bodies[-1]["required_status_checks"]["checks"]
                              if create_bodies else [])
                got_ctx = [c["context"] for c in got_checks]
                return _CP(args, 0, json.dumps({"contexts": got_ctx, "checks": got_checks}), "")
            if args[:2] == ["pr", "list"]:
                return _CP(args, 0, "[]", "")
            return _CP(args, 1, "自测里不该走到的调用：" + line, "")

        try:
            globals()["gh"] = fake_create_gh
            import contextlib as _pc2
            import io as _pi2
            buf_create = _pi2.StringIO()
            with _pc2.redirect_stdout(buf_create):
                rc_create = protect("o/r", "main", True, False)
            check("没保护的分支 + --apply ⇒ 真去 PUT 新建，并把按判据表写的开关核对过",
                  (rc_create, bool(create_bodies), "按判据表写好并核对过" in buf_create.getvalue()),
                  (0, True, True))
            check("新建的保护把判据表三个开关一起写上（PUT 不送就是 GitHub 默认，enforce_admins 会被关掉）",
                  [{k: create_bodies[0].get(k) for k in merge_gate.SAFE_SWITCHES}]
                  if create_bodies else [{}], [dict(merge_gate.SAFE_SWITCHES)])
            buf_read = _pi2.StringIO()
            create_calls.clear()
            with _pc2.redirect_stdout(buf_read):
                rc_read = protect("o/r", "main", False, False)
            check("不加 --apply 只看状态 ⇒ 一条 PUT 都不发",
                  (rc_read, any("PUT" in line for line in create_calls)), (0, False))
        finally:
            globals()["gh"] = gh_real_create
        import contextlib as _ecx
        import io as _eix
        buf_empty = _eix.StringIO()
        with _ecx.redirect_stdout(buf_empty):
            rc_empty = apply_required_checks("o/r", "main", {}, [], True)
        check("空清单拒推（读空不等于撤保护，拒的原因是清单空不是别的）",
              (rc_empty, "本地必需检查清单是空的" in buf_empty.getvalue()), (1, True))
        buf_carried = _eix.StringIO()
        with _ecx.redirect_stdout(buf_carried):
            rc_carried = apply_required_checks(
                "o/r", "main", {"required_status_checks": {"strict": True, "contexts": ["CI"]}},
                ["CI"], True, sign=None, keep_switches=True)
        check("要沿用现值却读不到 ⇒ 停下点名是哪几个开关（PUT 整份替换，按默认写等于关掉）",
              (rc_carried, "沿用服务端现值" in buf_carried.getvalue(),
               "required_signatures" in buf_carried.getvalue()), (1, True, True))
        check("dry-run 只打印不碰远端",
              apply_required_checks("o/r", "main", {"required_status_checks":
                                                    {"strict": True, "contexts": ["CI"]},
                                                    "required_signatures": {"enabled": False}},
                                    ["CI"], True), 0)
        check("新增必需检查时先过拦路检查（无网络就拒，不许盲推）",
              apply_required_checks("o/r", "main", {"required_status_checks":
                                                    {"strict": True, "contexts": []}}, ["CI"], True), 1)
        check("写完复核：一致没话说", diff_contexts(["CI", "t3"], ["t3", "CI"]), [])
        check("写完复核：少了要点名", diff_contexts(["CI"], ["CI", "t3"]), ["少 t3"])
        check("写完复核：多了也要点名", diff_contexts(["CI", "旧门"], ["CI"]), ["多 旧门"])
        check("写完复核：app_id 一致没话说",
              diff_check_apps([{"context": "CI", "app_id": 15368}],
                              [{"context": "CI", "app_id": 15368}]), [])
        check("写完复核：app_id 对不上要点名（contexts 对上也不放过）",
              diff_check_apps([{"context": "CI", "app_id": 0}],
                              [{"context": "CI", "app_id": 15368}]), ["CI: app_id 期望 15368 实得 0"])
        check("写完复核：远端根本没回 checks ⇒ 不算核对过",
              len(diff_check_apps(None, [{"context": "CI", "app_id": 15368}])), 1)

        # 推保护之前先看开着的 PR 会不会被卡住（本仓差点把两个新门推上去卡住三条 PR）
        ci = load_ci_integrity()
        check("只对本次新增的必需检查负责", delta_contexts(["CI", "t3"], ["CI", "t3", "新门"]), ["新门"])
        jobs_ok = [{"workflow": "ci.yml", "id": "surface", "name": "test surface (ratchet)",
                    "if": "", "on_pr": True, "has_matrix": False}]
        jobs_missing = [{"workflow": "ci.yml", "id": "old", "name": "old job",
                         "if": "", "on_pr": True, "has_matrix": False}]
        check("分支上有这个 job ⇒ 不缺", missing_on_branch(jobs_ok, ["test surface (ratchet)"], ci), [])
        check("分支上没这个 job ⇒ 缺",
              missing_on_branch(jobs_missing, ["test surface (ratchet)"], ci), ["test surface (ratchet)"])
        check("取不到 workflow 按全缺算（证明不了就不许放行）",
              missing_on_branch(None, ["a", "b"], ci), ["a", "b"])
        check("矩阵展开名也要能对上",
              missing_on_branch([{"workflow": "ci.yml", "id": "x", "name": "fmt + clippy + test",
                                  "if": "", "on_pr": True, "has_matrix": True}],
                                ["fmt + clippy + test (ubuntu-latest)"], ci), [])
        prs = [{"number": 7, "headRefName": "feat/a"}, {"number": 8, "headRefName": "feat/b"}]
        check("只点名会卡住的 PR",
              protection_blockers(prs, {"feat/a": jobs_ok, "feat/b": jobs_missing},
                                  ["test surface (ratchet)"], ci),
              ["#8（feat/b）不会上报：test surface (ratchet)"])
        check("没有新增就没有拦路", protection_blockers(prs, {"feat/a": None, "feat/b": None}, [], ci), [])
        check("读不到 workflow 要单独点名（不许混成\"确实没这个 job\"）",
              protection_blockers([{"number": 9, "headRefName": "feat/z"}], {"feat/z": None},
                                  ["新门"], ci),
              ["#9（feat/z）读不到 workflow ⇒ 无法证明会跑：新门"])
        fork = [{"number": 1052, "headRefName": "feat/hardware-h1-h2",
                 "headRefOid": "4ac4eaed362a0d2ad17b3c2abc3671b8e47eaa7b"}]
        check("fork PR 按 head SHA 证明：分支名在 base 仓 404 不算读不到",
              protection_blockers(fork, {"4ac4eaed362a0d2ad17b3c2abc3671b8e47eaa7b": jobs_ok},
                                  ["test surface (ratchet)"], ci), [])
        check("只按分支名喂 job 表 ⇒ 仍算读不到（不许拿分支名糊过去）",
              protection_blockers(fork, {"feat/hardware-h1-h2": jobs_ok},
                                  ["test surface (ratchet)"], ci),
              ["#1052（feat/hardware-h1-h2@4ac4eaed）读不到 workflow ⇒ 无法证明会跑："
               "test surface (ratchet)"])
        seen_refs: list[str] = []
        keep_prs = globals()["open_pr_list"]
        keep_jobs = globals()["remote_workflow_jobs"]
        try:
            globals()["open_pr_list"] = lambda repo: fork
            globals()["remote_workflow_jobs"] = lambda c, r, ref: (
                seen_refs.append(ref), jobs_ok)[1]
            rc_fork = apply_required_checks(
                "o/r", "main", {"required_status_checks": {"strict": True, "contexts": []},
                                "required_signatures": {"enabled": False}},
                ["test surface (ratchet)"], True)
            check("推保护时取的 ref 是 PR 的 head commit（不是分支名）",
                  (rc_fork, seen_refs), (0, ["4ac4eaed362a0d2ad17b3c2abc3671b8e47eaa7b"]))
        finally:
            globals()["open_pr_list"] = keep_prs
            globals()["remote_workflow_jobs"] = keep_jobs
        seen_pr_args: list[list[str]] = []
        keep_gh_prs = globals()["gh"]
        try:
            def gh_prs(args, timeout=None):
                seen_pr_args.append(list(args))
                return _CP(args, 0, '[{"number":1,"headRefName":"feat/a","headRefOid":"aaaa1111"}]', "")

            globals()["gh"] = gh_prs
            got_prs = open_pr_list("o/r")
            check("open_pr_list 把 headRefOid 一起读回来（少了它 fork PR 永远证明不了）",
                  ("headRefOid" in " ".join(seen_pr_args[-1]), got_prs[0].get("headRefOid")),
                  (True, "aaaa1111"))
        finally:
            globals()["gh"] = keep_gh_prs
        legacy = (
            "Auto-merging a.txt\n"
            "changed in both\n"
            "  base   100644 " + "1" * 40 + " a.txt\n"
            "  our    100644 " + "2" * 40 + " a.txt\n"
            "  their  100644 " + "3" * 40 + " a.txt\n"
            "\n"
            "merged\n"
            "changed in both\n"
            "  base   100644 " + "4" * 40 + " b/c.txt\n"
            "  our    100644 " + "5" * 40 + " b/c.txt\n"
            "  their  100644 " + "6" * 40 + " b/c.txt\n"
        )
        check("冲突预览点名到文件", merge_tree_conflicts(legacy), ["a.txt", "b/c.txt"])
        check("没有冲突块就不点名", merge_tree_conflicts("merged\n  our 100644 a.txt\n"), [])
        check("预览优先 write-tree：能自动合并的不算冲突",
              merge_preview(0, "d" * 40 + "\nAuto-merging a.txt\n", ""), (False, [], "write-tree"))
        check("write-tree 报冲突时点名文件",
              merge_preview(1, "d" * 40 + "\nsrc/x.rs\nCONFLICT (content): Merge conflict in src/x.rs\n",
                            ""), (True, ["src/x.rs"], "write-tree"))
        check("write-tree 不可用才退回老口径",
              merge_preview(129, "usage: git merge-tree",
                            "changed in both\n  our    100644 " + "1" * 40 + " b/y.rs\n  their  100644 "
                            + "2" * 40 + " b/y.rs\n"),
              (True, ["b/y.rs"], "legacy"))
        check("write-tree 干净但列了文件名也算冲突",
              merge_preview(0, "d" * 40 + "\nsrc/y.rs\n", "")[0], True)
        check("write-tree rc≠0 但没列文件也算冲突（只看文件名会漏）",
              merge_preview(1, "d" * 40 + "\n", "")[0], True)
        check("has_url_key 是递归查的", has_url_key({"a": {"b": [{"url": "x"}]}}), True)

        problems = base_ok(root, [])
        check("空文件列表被拒（点名 --files）", any("--files" in p for p in problems), True)
        check("跳出仓库被拒", any("跳出仓库" in p for p in base_ok(root, ["../x"])), True)

    if lock_keep is None:
        os.environ.pop("TRIT_MERGE_LOCK_DIR", None)
    else:
        os.environ["TRIT_MERGE_LOCK_DIR"] = lock_keep
    for name in ("pid", "target"):
        with contextlib.suppress(OSError):
            (lock_box / name).unlink(missing_ok=True)
    with contextlib.suppress(OSError):
        lock_box.rmdir()

    if log_keep is None:
        os.environ.pop("TRIT_LOG_DIR", None)
    else:
        os.environ["TRIT_LOG_DIR"] = log_keep
    for junk in sorted(log_box.glob("*.log")):
        with contextlib.suppress(OSError):
            junk.unlink(missing_ok=True)
    with contextlib.suppress(OSError):
        log_box.rmdir()

    if failures:
        print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
        return 1
    print(f"self-test: {total[0]}/{total[0]} passed")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
