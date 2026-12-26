from __future__ import annotations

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
