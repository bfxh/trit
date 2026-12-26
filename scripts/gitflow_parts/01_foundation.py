from __future__ import annotations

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


