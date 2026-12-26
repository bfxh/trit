from __future__ import annotations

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


