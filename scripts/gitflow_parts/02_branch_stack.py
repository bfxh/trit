from __future__ import annotations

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


