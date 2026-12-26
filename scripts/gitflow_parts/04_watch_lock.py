from __future__ import annotations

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

    为什么要读数：合并链的判据长在 gitflow.py 与 gitflow_parts/ 分段里 ⇒ 跑哪份副本就用哪份的门。
    队列脚本的 cd 停在一个旧分支的 worktree 上时，main 早已合并的加固（绑 SHA 合并、合并前复读保护）
    一条都不生效，而输出看着和最新那份一模一样（2026-12-03 实测：跑合并的那份副本落后 main 17 个 commit）。
    比的是 blob 而不是 commit：工作区里改了没提交的门也算数——那正是人当下在用的判据。
    """
    if here is not None:
        pairs = [(pathlib.Path(here), GATE_FILE)]
    else:
        base = pathlib.Path(__file__).resolve().parent
        pairs = [(base / "gitflow.py", GATE_FILE)] + [
            (base / "gitflow_parts" / name, f"scripts/gitflow_parts/{name}") for name in _PARTS]
    same = True
    for path, rel in pairs:
        mine = git(["hash-object", str(path)])
        if mine.returncode != 0 or not mine.stdout.strip():
            return "unknown", "手上这份算不出 blob（工作区文件被移走了？）"
        trunk = git(["rev-parse", f"origin/main:{rel}"])
        if trunk.returncode != 0 or not trunk.stdout.strip():
            return "unknown", "main 上那份取不到 blob（origin/main 引用不在？）"
        if mine.stdout.strip() != trunk.stdout.strip():
            same = False
            break
    if same:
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
