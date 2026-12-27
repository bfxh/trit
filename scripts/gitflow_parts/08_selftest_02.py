from __future__ import annotations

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

