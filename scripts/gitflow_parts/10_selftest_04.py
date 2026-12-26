from __future__ import annotations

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
