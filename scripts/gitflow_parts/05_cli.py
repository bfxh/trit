from __future__ import annotations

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
