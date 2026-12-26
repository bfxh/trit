from __future__ import annotations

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
