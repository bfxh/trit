#!/usr/bin/env python3
"""合并证据门的纯判据：给读数，出判决，不碰网络。

从 `gitflow.py` 抽出：抽出来之前那份 3056 行，越过 `docs/engineering/GIT-LOW-CONFLICT.md` 的
“一个模块一个文件”口径；当前受 `scripts/module_budget.py` 的 800 行预算约束。这里每条判据都只吃已经读回来的数据 ⇒
可以用合成数据逐条反证，不需要真去问 GitHub；`gh` 读数与轮询留在 gitflow。

口径两条，别在改动时弄丢：
  - 读不到不等于通过，但偶发读失败只说话不拦（否则会把别人的合并卡死）；
  - 判定者不取载荷：台账取 base 分支那份，保护规则取 base 那份。
"""

from __future__ import annotations

import os
import sys

CHECK_STATES_OK = {"pass", "skipping"}
CHECK_STATES_PENDING = {"pending", "running", "queued", ""}
# gh 的 bucket 实拼写是 `cancel`（2026-12-03 `gh pr checks 1057 --json name,bucket` 读数），
# 不是 check-run 的 conclusion 拼写 `cancelled`。`gh pr checks` 没有 timed_out 桶：超时在
# gh 的 counts 里折进 `fail`，所以这条门在真实读数下只管「被取消」，超时照判红不重跑。
# 留 `cancelled`/`timed_out` 是给直接喂 conclusion 的调用方，别指望 bucket 里出现它们。
CAPACITY_BUCKETS = {"cancel", "cancelled", "timed_out"}

# 幽灵检查的候选面：bucket 明确说“这条还没跑完”的三种拼写。**不含空 bucket** ——
# 空是「读不出状态」（见 `CHECK_STATES_PENDING` 为什么要收它），拿它去查 job 等于把猜
# 当成读数，然后据此动别人的 run。
GHOST_BUCKETS = {"pending", "running", "queued"}
# 只有这一个结论可以动手重跑：success 却被挂着 = 绿被卡住。
# failure 是红被卡住（重跑=把真红推迟一轮再冒充抖动）；cancelled/timed_out 是被中断，另归一格。
GHOST_RERUNABLE = {"success"}
# run 级读数分格：completed 以外这些拼写都还是「没跑完」，不是「格子没写上」。
RUN_DONE_STATES = {"completed"}
RUN_RUNNING_STATES = {"queued", "waiting", "requested", "in_progress"}
# job 被中断 ≠ 被判红：cancelled/timed_out/action_required 是容量与运维，写成红等于把
# 运维事故算成代码错 —— 和"读不到 ≠ 没事"是同一条红线。
GHOST_INTERRUPTED = {"cancelled", "timed_out", "action_required"}


def capacity_rows(rows: list[dict]) -> list[dict]:
    """这一轮里「因容量没跑完」的检查行 —— 只认容量桶。

    为什么单独抽出来：`fail` 是代码问题，重跑等于掩盖抖动；`cancel` 是托管 runner 没抢到，
    重跑才是同一条判据的第二次读数。合并等待器只在这批行非空时才去动 `gh run rerun`，
    所以判据得能只吃读数、不碰网络地被反证。行本身也要给出去：重跑的是**这条检查所属的
    run**，run 编号只在它的 link 里。
    """
    return [row for row in rows
            if isinstance(row, dict)
            and (row.get("bucket") or "").strip().lower() in CAPACITY_BUCKETS]


def capacity_names(rows: list[dict]) -> list[str]:
    """容量事故检查的名字，供回执点名；空表示这一轮没有容量事故。"""
    return [(row.get("name") or "").strip() or "(无名检查)" for row in capacity_rows(rows)]


def capacity_only(rows: list[dict]) -> list[str] | None:
    """这一轮是否**纯**容量事故：是 ⇒ 返回点名的检查名，掺了别的红 ⇒ None。

    为什么不问「有没有 cancelled」而问「有没有非容量的红」：一条真 `fail` 和一条 `cancelled`
    同时在场时，重跑等于把 fail 的判决推迟一轮，读起来像"重跑把它修好了"。
    """
    names = capacity_names(rows)
    if not names:
        return None
    return names if len(names) == len(listing_problems(rows)) else None


def ghost_rows(rows: list[dict]) -> list[dict]:
    """bucket 还说「没跑完」的行 —— 幽灵检查的候选面，重跑要用的 job 编号只在它们的 link 里。"""
    return [row for row in rows
            if isinstance(row, dict)
            and (row.get("bucket") or "").strip().lower() in GHOST_BUCKETS]


def ghost_name(row: dict) -> str:
    """幽灵点名的写法：名字列为空也要有个可指的名字（同 `listing_problems` 的口径）。"""
    return (row.get("name") or "").strip() or "(无名检查)"


def ghost_verdict(job: object) -> tuple[str, str]:
    """一条挂着 pending 的检查，它自己那个 job 的读数说明什么 ⇒ (格子, 读数话术)。

    五格里只有 `ghost` 可以动手：
      - `ghost` ⇒ job 已经 `conclusion=success`，check 却还挂 pending。这是自相矛盾的读数，
        run 本身早就 completed ⇒ **再等多久都不会自己变绿**。2026-12-03 PR #1069 实测：
        33 pass / 1 pending 躺了 3 小时 10 分，`mergeStateStatus` 一直是 BLOCKED，
        bucket 口径既不红也不绿，等待器只会一路睡到超时还说不出原因。
      - `running` ⇒ conclusion 是空的 ⇒ 真在跑或排队，正常等。
      - `red` ⇒ job 出了 `failure` 那类结论还挂 pending：那是红被卡住，不是绿被卡住。
        重跑它等于把真红推迟一轮再冒充抖动 ⇒ 只点名，绝不动手。
      - `interrupted` ⇒ 结论是 `cancelled` / `timed_out` / `action_required`：那是被中断（容量、
        运维、要人点一下），不是被判红。归进红等于把运维事故写成代码错，所以单独一格；
        这里同样不动手 —— 重跑整轮归容量那条路（`capacity_rows`）。
      - `unreadable` ⇒ 读数拿不到或形状不认识 ⇒ 不猜（既不等于幽灵，也不等于没问题）。
    """
    if not isinstance(job, dict):
        return "unreadable", "job 读数不是对象（形状不认识）"
    status = str(job.get("status") or "").strip().lower() or "空"
    raw = job.get("conclusion")
    conclusion = "" if raw is None else str(raw).strip().lower()
    if conclusion in ("", "null", "none"):
        return "running", f"job 还在跑（status={status}，conclusion 空）"
    if conclusion in GHOST_RERUNABLE:
        return "ghost", f"job 已 conclusion={conclusion}（status={status}），check 却还挂 pending"
    if conclusion in GHOST_INTERRUPTED:
        return ("interrupted", f"job 被中断（conclusion={conclusion}，status={status}）"
                " ⇒ 是容量/运维，不是代码红")
    return "red", f"job 已 conclusion={conclusion}，check 却还挂 pending（红被卡住，不是幽灵）"


def run_done_verdict(info: object) -> tuple[str, str]:
    """一条 run 的整体读数说明什么 ⇒ (格子, 话)。

    这里只判「这条 run 还有没有在动」，**不判该不该重跑**：该不该动手仍然由 `ghost_verdict`
    按那条检查自己的 job 结论说（success 是绿被卡住，failure 是红被卡住）。分成三格是因为
    等待器缺的是**时机**不是结论 —— 2026-12-04 实测 #1098：CI 侧 run 早已 completed，
    格子还挂 pending，而探查按墙上轮数节流，26 轮一次都没看它。
      - `done` ⇒ run 已 completed ⇒ 它下面还挂 pending 的行不会自己变绿，去查那一格的 job。
      - `running` ⇒ 还在排队或在跑 ⇒ 正常等，不动别人的 run（被容量挤住的 run 走这格，
        所以「误判成幽灵再重跑」这条路在这层就断了）。
      - `unreadable` ⇒ 读不到或拼写不认识 ⇒ 不猜（既不等于跑完，也不等于没跑完）。
    """
    if not isinstance(info, dict):
        return "unreadable", "run 读数不是对象（形状不认识）"
    status = str(info.get("status") or "").strip().lower()
    if not status:
        return "unreadable", "run 的 status 是空的 ⇒ 不猜它跑没跑完"
    conclusion = str(info.get("conclusion") or "").strip().lower() or "空"
    if status in RUN_DONE_STATES:
        return "done", f"run 已 completed（conclusion={conclusion}）"
    if status in RUN_RUNNING_STATES:
        return "running", f"run 还在 {status} ⇒ 是真在跑，不是格子没写上"
    return "unreadable", f"run 的 status={status} 不认识 ⇒ 不动它"


def probe_reading(round_no: int, pending: int, skip: str, says: list[str]) -> str:
    """这一轮的幽灵探查做了什么、或为什么没做 ⇒ 一句读数（空串 = 没得说）。

    没有这句话时「为什么没开火」只能靠 `run_attempt` 反推（2026-12-04 那一晚就是这么糊的）。
    """
    if pending <= 0:
        return ""
    if skip:
        return f"第 {round_no} 轮：pending {pending} 行 / 这轮不探：{skip}"
    if says:
        return f"第 {round_no} 轮：pending {pending} 行 / 探了没动手：" + "；".join(says)
    return f"第 {round_no} 轮：pending {pending} 行 / 探过，没有一条像格子没写上"


def ledger_note(required: list[str], src: str) -> str:
    """台账为空时要说的话：空清单不等于没要求，必须说出口，不许静默按 bucket 放行。"""
    return "" if required else "注意：" + src + " ⇒ 这轮只按 bucket 判，没跑的检查不拦（这不是绿）"


def listing_problems(rows: list[dict]) -> list[str]:
    """所有"没通过"的检查（按 bucket 口径）。

    为什么合并前还要自己看一遍：`gh pr merge` 只受**分支保护**约束。像
    `bfxh/trit-immune` 那样没设保护的仓，红着也照样合得进去（master 就是这么被弄红的）。
    `skipping` 放行是故意的——非必需的 job 没跑不该拦合并；必需检查没跑由 `green_audit` 判红。
    """
    problems = []
    for row in rows:
        name = (row.get("name") or "").strip() or "(无名检查)"
        state = (row.get("bucket") or "").strip().lower()
        if state not in CHECK_STATES_OK:
            problems.append(name + "=" + (state or "未知状态"))
    return problems


def green_audit(rows: list[dict], required: list[str]) -> list[str]:
    """台账点名的每条检查必须**在场且真跑过**；缺席与被跳过都算没审。

    这是合并链上唯一能被 PR 自己拆掉的一环：把 ci.yml 里 `hazard gate` 改名或删掉，
    checks 清单里就再没有这个名字，`listing_problems` 只看见“剩下的都绿”⇒ 放行。
    `skipping` 对非必需 job 无害（见 `listing_problems`），对必需 job 就是没跑：
    ci.yml 里这些 job 没有 job 级 `if:`，正常 PR 不该出现 skipping，出现了就是有人给门加了条件。
    """
    seen = {(row.get("name") or "").strip(): (row.get("bucket") or "").strip().lower()
            for row in rows}
    problems: list[str] = []
    for name in required:
        bucket = seen.get(name)
        if bucket is None:
            if name in matrix_covered(name, set(seen)):
                continue
            problems.append(f"必需检查 {name} 没出现在清单里（job 被改名或删了？）")
        elif bucket != "pass":
            problems.append(f"必需检查 {name} = {bucket or '未知状态'}（没跑不等于通过）")
    return problems


def verdict(rows: list[dict], state: str, required: list[str] | None = None) -> tuple[str, list[str]]:
    """一轮 checks 读数的决定：("wait"|"refuse"|"merge", 说明)。

    抽成纯函数是因为这几条分支只有在合成数据下才测得住：`state == "none"` 是刚 push 的竞态（要等）、
    `rows` 为空是**读不到**（要拒——读不到不等于通过）、有 pending 要等，其余按 bucket 判。
    留在网络代码里的一串 if 就只能靠真跑碰运气。

    `required` 传台账 ⇒ 额外审“点名过的门有没有真跑”；不传（None）⇒ 维持旧口径只看 bucket。
    """
    if state == "none":
        return "wait", ["检查还没注册"]
    if not rows:
        return "refuse", ["读不到 checks 清单：" + (state or "空返回") + "（读不到不等于通过）"]
    if any((row.get("bucket") or "").strip().lower() in CHECK_STATES_PENDING for row in rows):
        return "wait", ["还有检查在跑"]
    problems = listing_problems(rows) + green_audit(rows, required or [])
    if problems:
        return "refuse", problems
    return "merge", []


def protection_problems(required: list[str], rule: dict, src: str,
                        state: str = "read", is_trunk: bool | None = True) -> tuple[list[str], list[str]]:
    """台账 vs 服务端：点名的门必须真在 `required_status_checks.contexts` 里，且 `strict` 得开。

    这两条都是“绿了也不等于 GitHub 拦过”：contexts 少一条 ⇒ 那道门红着也合得进去；
    strict=false ⇒ 审核之后有人再推一刀也照样合（审的 commit ≠ 合进去的 commit）。
    读不到只说话不拦——偶发的 gh 失败不该把别人的合并卡死（和台账同口径）。
    其余保护开关（force-push / 删分支 / 对管理员生效 / 线性历史 / 人工批准）由 `switch_audit` 一起审。

    `state`/`is_trunk` 把“空规则”拆成两种完全不同的事实：`unprotected` 是读到了“这条分支一条保护
    都没有”——主干上是拆链（GitHub 对合并零拦截，拦），叠栈的中间分支上是常态（说，不拦）；
    `unreadable` 才是读不到（说，不拦）。混成一条“读不到”，删掉主干的保护规则就等价于把门关掉。
    """
    if not rule:
        if state == "unprotected" and is_trunk:
            return [f"{src} ⇒ 主干上一条保护都没有：必需检查、strict、tag 签名、保护开关全都不生效"
                    "（修：python scripts/gitflow.py branch protect --apply）"], []
        if state == "unprotected":
            why = "（叠栈的中间分支本来就这样）" if is_trunk is False else "（默认分支也读不到 ⇒ 不替它猜）"
            return [], [f"注意：{src} ⇒ base 分支没有保护规则，服务端这轮不拦{why}；"
                        "红线全靠本地门，服务端的保证要到它合进主干那一跳"]
        return [], ["注意：" + src + " ⇒ 这轮没验服务端拦不拦（读不到 ≠ 没问题）"]
    status = rule.get("required_status_checks") or {}
    contexts = [str(item).strip() for item in (status.get("contexts") or []) if str(item).strip()]
    problems: list[str] = []
    if required and not contexts:
        problems.append(f"保护里 contexts 是空的，台账却有 {len(required)} 条 ⇒ GitHub 一条都不拦"
                        "（修：python scripts/gitflow.py branch protect --apply）")
    else:
        for name in required:
            if name not in contexts:
                problems.append(f"必需检查 {name} 不在 {src} 的 contexts 里 ⇒ 它红了 GitHub 照样让合"
                                "（修：python scripts/gitflow.py branch protect --apply）")
    if not bool(status.get("strict")):
        problems.append(f"{src} 的 strict=false ⇒ 分支落后主干也能合（审的 commit ≠ 合进去的 commit）")
    switch_problems, switch_notes = switch_audit(rule, src)
    problems += switch_problems
    notes = ([] if required else [f"台账为空 ⇒ 服务端覆盖度无从比对（保护里有 {len(contexts)} 条）"])
    return problems, notes + switch_notes


# 拦的三条都在“拆证据链”上：能换 head、能删分支、能对管理员失效。
# 注意的两条只是弱化历史形状/人工把关，拦错一次就是一次白等的合并，所以只说话。
SWITCH_BLOCK = (
    ("allow_force_pushes", False, "审过的 commit 能在合并前被换掉（绑 SHA 那笔证据整轮作废）"),
    ("allow_deletions", False, "base 分支连它指向的 tag 可以一次删掉（回退点没了）"),
    ("enforce_admins", True, "带 admin 身份能绕过全部必需检查 ⇒ 这条链对管理员不成立"),
)

# 同一张表给两个方向用：`switch_audit` 拿它判红，gitflow 的 `branch protect --apply` 拿它把值翻回来。
# 分成两份副本迟早会漂——门说拦、修法说不动，就是自己造矛盾。
SAFE_SWITCHES = {name: safe for name, safe, _ in SWITCH_BLOCK}


def switch_flips(rule: dict) -> list[tuple[str, bool]]:
    """服务端读得到、又明显不安全的保护开关 ⇒ 修法命令该把它们翻回安全值。

    判据与修法用同一个清单：`switch_audit` 拿它拦，`gitflow branch protect --apply` 拿它写 PUT。
    读不到的不进清单——那是 payload 形状变了，不是有人翻脸，这里不替服务端猜值。
    """
    out: list[tuple[str, bool]] = []
    for name, safe in sorted(SAFE_SWITCHES.items()):
        got = switch_enabled(rule, name)
        if got is not None and got != safe:
            out.append((name, safe))
    return out


def switch_enabled(rule: dict, name: str) -> bool | None:
    """开关的三态：True/False 是真读数，None 是这份 payload 里没有可读的值（读不到 ≠ 关着）。"""
    node = rule.get(name)
    if not isinstance(node, dict) or not isinstance(node.get("enabled"), bool):
        return None
    return node["enabled"]


def switch_reading(rule: dict, name: str) -> str:
    """给外人看的三态读数 ⇒ "开" / "关" / "读不到"（和 `switch_enabled` 同一句口径）。

    payload 里没这个键不等于服务端没开：印成"关"就是一次伪造读数，而这句话会进合并输出、
    进 `branch protect` 的状态表，也进 `tag_gate` 的那行说明。
    """
    got = switch_enabled(rule, name)
    return "读不到" if got is None else ("开" if got else "关")


def signature_reading(rule: dict) -> str:
    """`required_signatures` 的三态读数。"""
    return switch_reading(rule, "required_signatures")


def unreadable_carried(rule: dict, sign: bool | None, keep_switches: bool) -> list[str]:
    """PUT 要“沿用服务端现值”、现值却读不到 ⇒ 点名的键（空 = 可以放心写）。

    PUT 是整份替换：读不到还照默认写下去 = 亲手把 `required_signatures` 关掉，而日志里看起来
    只是“没改这一项”。`enforce_admins` 有判据表兜底（读不到就写安全值并说清），签名没有
    “默认安全”可言 ⇒ 停下来让人看一眼，确认要按默认写才 `--force`。
    """
    out = []
    if keep_switches and switch_enabled(rule, "enforce_admins") is None:
        out.append("enforce_admins")
    if sign is None and switch_enabled(rule, "required_signatures") is None:
        out.append("required_signatures")
    return out


def switch_audit(rule: dict, src: str) -> tuple[list[str], list[str]]:
    """保护开关的对账：值翻了脸就拦，形状不认识就说话，不猜。"""
    problems: list[str] = []
    notes: list[str] = []
    unread: list[str] = []
    for name, safe, harm in SWITCH_BLOCK:
        got = switch_enabled(rule, name)
        if got is None:
            unread.append(name)
        elif got != safe:
            problems.append(f"{src} 的 {name}={'开' if got else '关'} ⇒ {harm}"
                            "（修：`python scripts/gitflow.py branch protect --apply` 会把这三个开关一并翻回安全值，"
                            "要保留服务端现值加 `--keep-server-switches`）")
    linear = switch_enabled(rule, "required_linear_history")
    if linear is False:
        notes.append(f"注意：{src} 的 required_linear_history=关 ⇒ 主干允许 merge commit"
                     "（不拆证据链，但回退点不再是一条直线）")
    elif linear is None:
        unread.append("required_linear_history")
    if "required_pull_request_reviews" not in rule:
        unread.append("required_pull_request_reviews")
    elif rule["required_pull_request_reviews"] is None:
        notes.append(f"注意：{src} 没开 required_pull_request_reviews ⇒ 合并不需要任何批准，把关全在这套门上")
    elif isinstance(rule["required_pull_request_reviews"], dict):
        count = rule["required_pull_request_reviews"].get("required_approving_review_count")
        if isinstance(count, int) and count == 0:
            notes.append(f"注意：{src} 的人工批准数 = 0 ⇒ 没有第二双眼睛，把关全在这套门上（本仓有意如此）")
        elif not isinstance(count, int):
            unread.append("required_approving_review_count")
    if unread:
        notes.append(f"注意：{src} 读不到 {'、'.join(unread)} ⇒ 这几个开关这轮没验（读不到 ≠ 安全）")
    return problems, notes


def server_note_src(base_ref: str) -> str:
    """base 分支读不到时要说的话：服务端那半边没审，必须说出口（和 `ledger_note` 同形状）。

    没有 base 分支名就没有保护规则可读，也没有 tag 可验——但 bucket 和台账在场这两条本地判据照跑
    （head SHA 和 base 分支是同一次 `gh pr list` 读的，这一次多半也一起没了），所以不能判红，
    也不能安静地当成“服务端没问题”。
    """
    return "" if base_ref else ("注意：base 分支读不到 ⇒ 服务端那半边（保护覆盖 + tag 签名）"
                                "这轮没审，本地判据照跑（bucket + 台账在场，这不是绿）")


def tag_gate(tags: list[dict], src: str, enforce: bool, legacy: list[str] | None = None,
             legacy_state: str = "read", legacy_src: str = "") -> tuple[list[str], list[str]]:
    """tag 签名：能判就判；拦不拦取决于服务端是否要求签名（或调用方点名要拦）。

    默认不拦是有原因的：历史 tag 全是 `git tag -a` 打的（不带 `-s`），直接判红就是一把
    **永远关不上的门**——谁都不许合，而那几个 commit 对象又改不回来。升级为拦的条件不变
    （服务端开了 `required_signatures` 或加 `--require-signed-tags`），但现在多了一条出路：
    `.github/legacy-unsigned-tags.txt`（base 分支那份）逐个点名**已发布**的未签名 tag，
    名单之外的仍未签名 ⇒ 拦。于是「过去就这样」和「新打了一个未签名的」第一次能被分开。

    名单本身按 fail-closed 但**不死锁**的口径：
      - `read`：文件在，名单就是名单；
      - `missing`：服务端要求签名却没有任何豁免名单 ⇒ 判红并给修法（这条是当场能修的）；
      - `unreadable`：读文件本身失败（gh 抖动、无权）⇒ 只说话不拦，否则一次网络抖动
        就把所有人的合并卡死。
    """
    allow = {str(name).strip() for name in (legacy or []) if str(name).strip()}
    verdicts = [f"{row.get('name')}={'已验签' if row.get('verified') else '未签名/验不过(' + str(row.get('reason') or '?') + ')'}"
                for row in tags] or ["（没读到 tag）"]
    reading = f"远端 tag 签名：{'、'.join(verdicts)}（{src}）"
    if not enforce:
        return [], [reading + " ⇒ 不拦；要签名得把 scripts/release.py 的 `git tag -a` 换成 `-s` "
                              "并开 required_signatures"]
    if legacy_state == "unreadable":
        return [], [reading, f"签名豁免名单读不到（{legacy_src or '来源不明'}）"
                             "⇒ 这轮 tag 只报数不拦（这不是绿）"]
    problems: list[str] = []
    notes: list[str] = []
    exempt: list[str] = []
    if legacy_state == "missing":
        problems.append("服务端要求签名，但 .github/legacy-unsigned-tags.txt 不存在"
                        " ⇒ 历史未签名 tag 无处交代（修法：把**已发布**的未签名 tag 一行一个列进去）")
    for row in tags:
        name = str(row.get("name") or "")
        if row.get("verified"):
            if name in allow:
                notes.append(f"白名单里的 {name} 已经能验签 ⇒ 名单可以删掉这行")
            continue
        if name in allow:
            exempt.append(name)
            notes.append(f"历史遗留：{name} 未签名（{row.get('kind')}，{row.get('reason')}）⇒ 名单放行")
            continue
        problems.append(f"tag {name} 没有可验证的签名（{row.get('kind')}，{row.get('reason')}）")
    if not tags:
        problems.append(f"要求验签但一个 tag 都没读到（{src}）⇒ 读不到不等于有签名")
    unseen = sorted(allow - {str(row.get("name") or "") for row in tags})
    if unseen and tags:
        notes.append("名单里这些没出现在这轮读数：" + "、".join(unseen) + "（读数窗口有限，不是错误）")
    if exempt:
        # 靠名单放行时补一句总结：这不是“没查”，也不是“查了但没要求”，是“查了、按名单放过”
        notes.insert(0, f"tag 签名按硬门判（{src}）：拦 {len(problems)} 条，名单放行 {len(exempt)} 条")
    return problems, notes


def legacy_tag_names(text: str) -> list[str]:
    """豁免名单文件的内容 ⇒ tag 名（`#` 注释与空行跳过）。"""
    return [line.strip() for line in (text or "").splitlines()
            if line.strip() and not line.strip().startswith("#")]


def tag_enforce(require_signed_tags: bool, rule: dict) -> bool:
    """tag 签名要不要当硬门：调用方点名，或服务端已经要求签名（`required_signatures`）。

    服务端开关优先是因为它已经生效了——那时未签名的 tag 意味着 GitHub 侧的锚点是假的，
    不拦就是装看不见。仓库没开这个开关时不拦（见 `tag_gate` 的历史原因）。
    开了之后也不是一把死门：历史那几个未签名 tag 由 `.github/legacy-unsigned-tags.txt` 交代，
    见 `tag_gate` 的 `legacy`。
    """
    return require_signed_tags or bool(switch_enabled(rule, "required_signatures"))


def protection_gap_pass(flag: bool) -> str:
    """服务端缺口的放行口令 ⇒ 口令名（空串 = 不放行）。

    留这个口子是因为缺口可能**不是本仓能当场修好的**：`branch protect --apply` 会先证明
    开着的 PR 上这些 job 真会跑，某个别人分支读不到 workflow 时它就拒推——那时合并不能跟着一起死。
    放行必须留名（打出口令来源），和 `ALLOW_NON_FF_PUSH` 一个口径。
    """
    if flag:
        return "--allow-protection-gap"
    if os.environ.get("ALLOW_PROTECTION_GAP") == "1":
        return "ALLOW_PROTECTION_GAP=1"
    return ""


def matrix_covered(name: str, present: set[str]) -> set[str]:
    """矩阵展开的检查名：`X (${{ matrix.os }})` 之类按前缀算已覆盖。"""
    covered = set()
    for existing in present:
        for context in (name,):
            if existing.startswith(context.split(" (")[0] + " ("):
                covered.add(context)
    return covered


def merge_lock_verdict(holder: dict | None, alive: bool,
                       allow_concurrent: bool = False) -> tuple[str, str]:
    """把「合并锁目录里读到什么」判成一格：take（能动主干）/ wait（别人正在动）/ forced（显式并行）。

    三条口径，别在改动时弄丢：
      - pid 读不到（缺键、空、0、非数字）⇒ wait：读不到不等于持有者死了，宁可多等一轮，
        也不能让两个 merge 同时改主干（并发合并把主干刷得比检查跑完还快，谁都合不上）。
      - 持有者进程确实不在 ⇒ take，但「接管了谁的锁」必须说出口，陈旧锁不许静默吞。
      - 不算锁龄：拿墙上时间判「挂了一小时」要在等待里读时钟，自测的假时钟没有这个读数，
        与其编一个数不如只报 pid 与分支 —— 持有者活着就该等，死了就该接管。
    """
    if allow_concurrent:
        return "forced", "并行已显式允许（TRIT_MERGE_ALLOW_CONCURRENT=1）"
    if not holder:
        return "take", ""
    raw = holder.get("pid")
    pid = raw if isinstance(raw, int) else 0
    target = str(holder.get("target") or "（读不到分支）")
    if not pid:
        return "wait", f"锁里读不到持有者 pid ⇒ 不猜它死了：{target} 的合并锁先不动（人工确认后再删锁目录）"
    if not alive:
        return "take", f"接管陈旧锁（原持有者 pid {pid} 在合 {target}，进程已不在）"
    return "wait", f"pid {pid} 正在合 {target}"


def self_test() -> int:
    """每条判据一条反证：把它改坏必须在这里变红，不然就是摆设。"""
    total = [0]
    failures: list[str] = []

    def check(label, got, want):
        total[0] += 1
        if got != want:
            failures.append(f"{label}：期望 {want!r}，实际 {got!r}")

    check("台账在场 ⇒ 不啰嗦", ledger_note(["CI"], "o/r:main"), "")
    check("台账为空 ⇒ 话说出口且明说这不是绿",
          ledger_note([], "o/r@main").startswith("注意："), True)
    check("bucket 合口径 ⇒ 没问题", listing_problems([{"name": "CI", "bucket": "pass"}]), [])
    check("非必需 job 的 skipping ⇒ 不算问题（否则没跑的可选门卡死合并）",
          listing_problems([{"name": "docs", "bucket": "skipping"}]), [])
    check("bucket 未知状态 ⇒ 点名", listing_problems([{"name": "CI", "bucket": "stabbing"}]),
          ["CI=stabbing"])
    for bad_bucket in ["fail", "cancelled", "timed_out", "neutral", "action_required"]:
        check(f"bucket={bad_bucket} ⇒ 算未通过",
              listing_problems([{"name": "CI", "bucket": bad_bucket}]), [f"CI={bad_bucket}"])
    check("名字列为空 ⇒ 也要点名成无名检查", listing_problems([{"name": "", "bucket": "fail"}]),
          ["(无名检查)=fail"])
    check("空 bucket ⇒ 当未知状态，不能立刻放行",
          listing_problems([{"name": "CI", "bucket": ""}]), ["CI=未知状态"])
    check("容量口径：cancelled/timed_out 算容量事故",
          capacity_names([{"name": "fmt (macos)", "bucket": "cancelled"},
                          {"name": "stress", "bucket": "timed_out"}]),
          ["fmt (macos)", "stress"])
    # 这条是 #1057 的真读数：`gh pr checks --json bucket` 打出来的是 `cancel`，不是
    # `cancelled`。桶名写错时上面两条照样全过，所以这条要单独钉住真实拼写。
    check("容量口径：gh 的真拼写 `cancel` 必须命中（2026-12-03 #1057 读数）",
          capacity_names([{"name": "fmt + clippy + test (macos-latest)", "bucket": "cancel"}]),
          ["fmt + clippy + test (macos-latest)"])
    check("容量口径：capacity_rows 给行（run 编号只在 link 里，只给名字就重跑不了）",
          [row.get("link") for row in capacity_rows(
              [{"name": "CI", "bucket": "pass", "link": "https://x/actions/runs/1/job/2"},
               {"name": "fmt (macos)", "bucket": "cancel",
                "link": "https://x/actions/runs/9/job/3"}])],
          ["https://x/actions/runs/9/job/3"])
    check("容量口径：fail 不是容量（重跑失败等于掩盖抖动）",
          capacity_names([{"name": "test", "bucket": "fail"},
                          {"name": "docs", "bucket": "cancelled"}]), ["docs"])
    check("容量口径：全绿时返回空，重跑这条路径根本不该进",
          capacity_names([{"name": "CI", "bucket": "pass"},
                          {"name": "docs", "bucket": "skipping"}]), [])
    check("容量口径：名字列空也要点名",
          capacity_names([{"name": "", "bucket": "cancelled"}]), ["(无名检查)"])
    check("纯容量 ⇒ 给名字（调用方据此才动 rerun）",
          capacity_only([{"name": "CI", "bucket": "pass"},
                         {"name": "fmt (macos)", "bucket": "cancelled"}]), ["fmt (macos)"])
    check("cancelled 掺一条 fail ⇒ 不算纯容量（重跑会把 fail 推迟一轮）",
          capacity_only([{"name": "test", "bucket": "fail"},
                         {"name": "fmt (macos)", "bucket": "cancelled"}]), None)
    check("全绿 ⇒ None（重跑这条路根本不该进）",
          capacity_only([{"name": "CI", "bucket": "pass"}]), None)
    check("幽灵候选面：只收 pending/running/queued 三种拼写",
          [row.get("name") for row in ghost_rows(
              [{"name": "a", "bucket": "pending"}, {"name": "b", "bucket": "running"},
               {"name": "c", "bucket": "queued"}, {"name": "d", "bucket": "pass"},
               {"name": "e", "bucket": "fail"}, {"name": "f", "bucket": "cancel"}])],
          ["a", "b", "c"])
    check("空 bucket 不是幽灵候选：读不出状态不去动别人的 run",
          ghost_rows([{"name": "a", "bucket": ""}]), [])
    check("幽灵候选面里的行要带 link（job 编号只在 link 里，只给名字就重跑不了）",
          [row.get("link") for row in ghost_rows(
              [{"name": "a", "bucket": "pending", "link": "https://x/actions/runs/7/job/9"}])],
          ["https://x/actions/runs/7/job/9"])
    check("名字列为空也要点名成无名检查", ghost_name({"name": "  "}), "(无名检查)")
    check("幽灵五格：success + status 仍 in_progress = #1069 的真形状",
          ghost_verdict({"status": "in_progress", "conclusion": "success"})[0], "ghost")
    check("幽灵五格：completed/success 但 check 还挂 pending 同样是幽灵",
          ghost_verdict({"status": "completed", "conclusion": "success"})[0], "ghost")
    check("幽灵五格：conclusion 为空是真在跑，不许当幽灵",
          ghost_verdict({"status": "queued", "conclusion": None})[0], "running")
    check("幽灵五格：conclusion 是 JSON 的 null 字符串也算没结论",
          ghost_verdict({"status": "in_progress", "conclusion": "null"})[0], "running")
    check("幽灵五格：failure 被挂着是红卡住 ⇒ 不是可重跑那一格（重跑=推迟真红）",
          ghost_verdict({"status": "completed", "conclusion": "failure"})[0], "red")
    check("幽灵五格：cancelled 被挂着是被中断，不是被判红（写成红=把运维事故算成代码错）",
          ghost_verdict({"status": "completed", "conclusion": "cancelled"})[0], "interrupted")
    check("幽灵五格：timed_out / action_required 同归被中断那一格",
          [ghost_verdict({"conclusion": c})[0] for c in ("timed_out", "action_required")],
          ["interrupted"] * 2)
    check("幽灵五格：被中断那格的话术不许出现「红被卡住」",
          "红被卡住" in ghost_verdict({"conclusion": "cancelled"})[1], False)
    check("幽灵五格：读数不是对象 ⇒ 不猜", ghost_verdict("success")[0], "unreadable")
    check("幽灵五格：ghost 那格的话术要带 conclusion 读数（回执要能对账）",
          "conclusion=success" in ghost_verdict({"conclusion": "success"})[1], True)
    check("run completed ⇒ 探查该开火（时机看 run 完没完，L213）",
          run_done_verdict({"status": "completed", "conclusion": "success"})[0], "done")
    check("run completed/conclusion 为空也算完 ⇒ 挂着的 pending 不会自己变绿",
          run_done_verdict({"status": "completed"})[0], "done")
    check("run 还在 in_progress/queued/waiting/requested ⇒ 真在跑，一格都不许开火",
          [run_done_verdict({"status": s})[0]
           for s in ("in_progress", "queued", "waiting", "requested")],
          ["running"] * 4)
    check("run status 读不到（空/不是对象/拼写不认识）⇒ 不猜",
          [run_done_verdict(x)[0] for x in ({}, {"status": ""}, "completed", {"status": "随便"})],
          ["unreadable"] * 4)
    check("running 那格的话术要点名 status（「是真在跑」要说出口）",
          "是真在跑" in run_done_verdict({"status": "in_progress"})[1], True)
    check("轮次读数：pending 为零没得说（不往输出里灌水）",
          probe_reading(1, 0, "随便什么理由", []), "")
    check("轮次读数：没探的轮次要带上跳过原因",
          probe_reading(4, 2, "每 3 轮探一次（第 1 轮已探过）", []),
          "第 4 轮：pending 2 行 / 这轮不探：每 3 轮探一次（第 1 轮已探过）")
    check("轮次读数：探了但没动手 ⇒ 把每条的读数并列出来",
          probe_reading(1, 1, "", ["a：run 还在 in_progress ⇒ 是真在跑，不是格子没写上", "b：run 已 completed（conclusion=success）"]),
          "第 1 轮：pending 1 行 / 探了没动手：a：run 还在 in_progress ⇒ 是真在跑，不是格子没写上；b：run 已 completed（conclusion=success）")
    check("轮次读数：探过且一条不像幽灵，也要说一句而不是沉默",
          probe_reading(1, 3, "", []), "第 1 轮：pending 3 行 / 探过，没有一条像格子没写上")
    check("必需检查缺席 ⇒ 判红", green_audit([{"name": "CI", "bucket": "pass"}], ["hazard gate"]),
          ["必需检查 hazard gate 没出现在清单里（job 被改名或删了？）"])
    check("必需检查 skipping ⇒ 算没跑",
          green_audit([{"name": "docs", "bucket": "skipping"}], ["docs"]),
          ["必需检查 docs = skipping（没跑不等于通过）"])
    check("竞态算等不算拒", verdict([], "none"), ("wait", ["检查还没注册"]))
    check("读不到清单 ⇒ 拒", verdict([], "gh 挂了")[0], "refuse")
    check("还有在跑 ⇒ 等",
          verdict([{"name": "CI", "bucket": "pending"}], "")[0], "wait")
    check("bucket 是空的 ⇒ 也算还没跑完（等，不能直接合）",
          verdict([{"name": "CI", "bucket": ""}], "")[0], "wait")
    check("全绿且台账真跑 ⇒ merge",
          verdict([{"name": "CI", "bucket": "pass"}], "", ["CI"]), ("merge", []))
    check("缺一道必需门 ⇒ refuse",
          verdict([{"name": "CI", "bucket": "pass"}], "", ["docs"])[0], "refuse")
    p, n = protection_problems(["CI", "docs"],
                               {"required_status_checks": {"contexts": ["CI"], "strict": True}},
                               "o/r:main 的保护规则")
    check("保护盖不住台账 ⇒ 点名缺的那条", p,
          ["必需检查 docs 不在 o/r:main 的保护规则 的 contexts 里 ⇒ 它红了 GitHub 照样让合"
           "（修：python scripts/gitflow.py branch protect --apply）"])
    check("台账为空 ⇒ 覆盖度无从比对要说出来",
          protection_problems([], {"required_status_checks": {"contexts": ["CI"], "strict": True},
                                   "allow_force_pushes": {"enabled": False},
                                   "allow_deletions": {"enabled": False},
                                   "enforce_admins": {"enabled": True},
                                   "required_linear_history": {"enabled": True},
                                   "required_pull_request_reviews": {
                                       "required_approving_review_count": 1}},
                              "o/r:main 的保护规则")[1],
          ["台账为空 ⇒ 服务端覆盖度无从比对（保护里有 1 条）"])
    check("strict=false ⇒ 单独点名",
          protection_problems(["CI"], {"required_status_checks": {"contexts": ["CI"]}}, "R")[0],
          ["R 的 strict=false ⇒ 分支落后主干也能合（审的 commit ≠ 合进去的 commit）"])

    def rule_ok(**over):
        base = {"required_status_checks": {"contexts": ["CI"], "strict": True},
                "allow_force_pushes": {"enabled": False}, "allow_deletions": {"enabled": False},
                "enforce_admins": {"enabled": True}, "required_linear_history": {"enabled": True},
                "required_pull_request_reviews": {"required_approving_review_count": 1}}
        base.update(over)
        return base

    check("保护值都安全 ⇒ 一条不拦（正常主干不会被这套新判据凭空卡住）",
          protection_problems(["CI"], rule_ok(), "R")[0], [])
    for name, flipped, needle in (
        ("allow_force_pushes", {"enabled": True}, "审过的 commit 能在合并前被换掉"),
        ("allow_deletions", {"enabled": True}, "base 分支连它指向的 tag 可以一次删掉"),
        ("enforce_admins", {"enabled": False}, "这条链对管理员不成立"),
    ):
        check(f"{name} 翻脸 ⇒ 拦（{needle}）",
              any(name in line and needle in line for line in
                  protection_problems(["CI"], rule_ok(**{name: flipped}), "R")[0]), True)
    check("required_linear_history=关 ⇒ 只注意不拦（改的是历史形状，不是证据）",
          (protection_problems(["CI"], rule_ok(required_linear_history={"enabled": False}), "R")[0],
           any("required_linear_history" in line
               for line in protection_problems(["CI"], rule_ok(required_linear_history={"enabled": False}), "R")[1])),
          ([], True))
    check("人工批准数 0 ⇒ 说清“没有第二双眼睛”，不拦",
          (protection_problems(["CI"], rule_ok(
              required_pull_request_reviews={"required_approving_review_count": 0}), "R")[0],
           any("人工批准数 = 0" in line for line in protection_problems(["CI"], rule_ok(
               required_pull_request_reviews={"required_approving_review_count": 0}), "R")[1])),
          ([], True))
    check("没开 required_pull_request_reviews ⇒ 注意“合并不需要任何批准”，不拦",
          (protection_problems(["CI"], rule_ok(required_pull_request_reviews=None), "R")[0],
           any("不需要任何批准" in line for line in protection_problems(
               ["CI"], rule_ok(required_pull_request_reviews=None), "R")[1])),
          ([], True))
    check("开关整块读不到 ⇒ 点名哪几个没验，不拿猜出来的值拦人",
          any("读不到 allow_force_pushes、allow_deletions、enforce_admins、required_linear_history、"
              "required_pull_request_reviews" in line for line in
              protection_problems(["CI"], {"required_status_checks": {"contexts": ["CI"],
                                                                     "strict": True}}, "R")[1]), True)
    check("enabled 是字符串 ⇒ 按读不到处理（“false”这种值不猜意思）",
          protection_problems(["CI"], rule_ok(allow_force_pushes={"enabled": "false"}), "R")[0], [])
    check("SAFE_SWITCHES 与 SWITCH_BLOCK 同源（gitflow 的修法读的就是这张表）",
          SAFE_SWITCHES, {"allow_force_pushes": False, "allow_deletions": False, "enforce_admins": True})
    check("翻脸清单：值全安全 ⇒ 空；三个都翻 ⇒ 点名三个（判据与修法共用这一份）",
          (switch_flips(rule_ok()),
           [name for name, _ in switch_flips(rule_ok(allow_force_pushes={"enabled": True},
                                                    allow_deletions={"enabled": True},
                                                    enforce_admins={"enabled": False}))]),
          ([], ["allow_deletions", "allow_force_pushes", "enforce_admins"]))
    check("拦的那条要给出一条真能修好的命令（报而不修等于没门）",
          any("branch protect" in line and "--keep-server-switches" in line for line in
              protection_problems(["CI"], rule_ok(allow_force_pushes={"enabled": True}), "R")[0]), True)
    check("保护读不到 ⇒ 只说话不拦",
          protection_problems(["CI"], {}, "R 读不到"),
          ([], ["注意：R 读不到 ⇒ 这轮没验服务端拦不拦（读不到 ≠ 没问题）"]))
    check("分支没保护且 base 是主干 ⇒ 拦（404 有两种，删掉保护是读得到的事实）",
          protection_problems(["CI"], {}, "R", "unprotected", True)[0],
          ["R ⇒ 主干上一条保护都没有：必需检查、strict、tag 签名、保护开关全都不生效"
           "（修：python scripts/gitflow.py branch protect --apply）"])
    check("分支没保护但 base 是叠栈分支 ⇒ 说清楚这轮服务端不拦，不拦",
          protection_problems(["CI"], {}, "R", "unprotected", False)[0], [])
    check("签名开关的读数三态：payload 没带 ≠ 服务端关着",
          (signature_reading({}), signature_reading(rule_ok(required_signatures={"enabled": False})),
           signature_reading(rule_ok(required_signatures={"enabled": True}))), ("读不到", "关", "开"))
    check("要沿用的现值读不到 ⇒ 点名；显式给了值就不存在沿用",
          (unreadable_carried({}, None, False), unreadable_carried({}, True, False),
           unreadable_carried(rule_ok(required_signatures={"enabled": False}), None, False)),
          (["required_signatures"], [], []))
    check("--keep-server-switches 要保留的现值压根读不到 ⇒ 也点名（不保留就是静默写默认）",
          unreadable_carried({}, None, True), ["enforce_admins", "required_signatures"])
    check("base 读得到 ⇒ 不用声明", server_note_src("main"), "")
    check("base 读不到 ⇒ 声明服务端那半边没审",
          "服务端那半边" in server_note_src(""), True)
    check("不要求签名 ⇒ 只报读数",
          tag_gate([{"name": "v1", "kind": "附注 tag", "verified": False, "reason": "unsigned"}],
                   "S", False)[0], [])
    check("要求签名 ⇒ 未签名判红",
          tag_gate([{"name": "v1", "kind": "附注 tag", "verified": False, "reason": "unsigned"}],
                   "S", True),
          (["tag v1 没有可验证的签名（附注 tag，unsigned）"], []))
    check("要求签名但一个 tag 都没读到 ⇒ 判红",
          tag_gate([], "S", True)[0], ["要求验签但一个 tag 都没读到（S）⇒ 读不到不等于有签名"])
    two_unsigned = [{"name": "v1", "kind": "附注 tag", "verified": False, "reason": "unsigned"},
                    {"name": "v2", "kind": "附注 tag", "verified": False, "reason": "unsigned"}]
    check("白名单里的历史 tag 放行，名单外的照拦",
          tag_gate(two_unsigned, "S", True, ["v1"], "read", "o/r@main")[0],
          ["tag v2 没有可验证的签名（附注 tag，unsigned）"])
    check("放行要说清是历史遗留",
          any("历史遗留" in line for line in
              tag_gate(two_unsigned, "S", True, ["v1"], "read", "o/r@main")[1]), True)
    check("靠名单放行时要能说清这是硬门判过的（不是没查）",
          any("按硬门判" in line for line in
              tag_gate(two_unsigned, "S", True, ["v1"], "read", "o/r@main")[1]), True)
    check("一个都没放行 ⇒ 不补总结（不啰嗦）",
          any("按硬门判" in line for line in tag_gate(two_unsigned, "S", True, [], "read", "S")[1]),
          False)
    check("名单里的 tag 已能验签 ⇒ 提醒删行",
          any("可以删掉这行" in line for line in
              tag_gate([{"name": "v1", "kind": "附注 tag", "verified": True, "reason": "signed"}],
                       "S", True, ["v1"], "read", "o/r@main")[1]), True)
    check("服务端要求签名但没有名单文件 ⇒ 判红并给修法",
          any("legacy-unsigned-tags.txt 不存在" in line for line in
              tag_gate(two_unsigned, "S", True, [], "missing", "o/r@main")[0]), True)
    check("名单读不到 ⇒ 不拦（一次 gh 抖动不许卡死所有人）",
          tag_gate(two_unsigned, "S", True, [], "unreadable", "gh 挂了")[0], [])
    check("名单读不到也要把免责说出口",
          any("这不是绿" in line for line in
              tag_gate(two_unsigned, "S", True, [], "unreadable", "gh 挂了")[1]), True)
    check("名单里的名字没在这轮读数 ⇒ 只说明不判红",
          any("没出现在这轮读数" in line for line in
              tag_gate([two_unsigned[0]], "S", True, ["v1", "v9"], "read", "S")[1]), True)
    check("名单解析：注释与空行跳过、去空白",
          legacy_tag_names("# 说明\n\nv1\n  v2  \n# v3"), ["v1", "v2"])
    check("服务端开了 required_signatures ⇒ 当硬门",
          tag_enforce(False, {"required_signatures": {"enabled": True}}), True)
    check("没开也没点名 ⇒ 不拦", tag_enforce(False, {}), False)
    check("命令行口令 ⇒ 报出口令名", protection_gap_pass(True), "--allow-protection-gap")
    keep_env = os.environ.pop("ALLOW_PROTECTION_GAP", None)
    try:
        check("没给口令 ⇒ 空串（缺口默认不放行）", protection_gap_pass(False), "")
        os.environ["ALLOW_PROTECTION_GAP"] = "1"
        check("环境变量口令 ⇒ 等效于加命令行口令且报来源",
              protection_gap_pass(False), "ALLOW_PROTECTION_GAP=1")
        os.environ["ALLOW_PROTECTION_GAP"] = "0"
        check("口令值不是 1 ⇒ 不算放行", protection_gap_pass(False), "")
    finally:
        if keep_env is not None:
            os.environ["ALLOW_PROTECTION_GAP"] = keep_env
    check("矩阵展开的前缀算已覆盖",
          "CI (ubuntu)" in matrix_covered("CI (ubuntu)", {"CI (windows-latest)"}), True)
    check("锁不在 ⇒ take（没人动主干就直接合）", merge_lock_verdict(None, False), ("take", ""))
    check("持有者还活着 ⇒ wait 且点名是谁在合哪条",
          merge_lock_verdict({"pid": 4242, "target": "feat/x"}, True),
          ("wait", "pid 4242 正在合 feat/x"))
    check("持有者进程已不在 ⇒ take 并把接管说出口",
          merge_lock_verdict({"pid": 4242, "target": "feat/x"}, False),
          ("take", "接管陈旧锁（原持有者 pid 4242 在合 feat/x，进程已不在）"))
    check("pid 读不到 ⇒ wait（读不到不等于它死了）",
          merge_lock_verdict({"target": "feat/x"}, False)[0], "wait")
    check("pid 读不到时不许变成「接管陈旧锁」那种放行话术",
          "不猜它死了" in merge_lock_verdict({"target": "feat/x"}, False)[1], True)
    check("分支读不到也要说清是谁（有 pid 没分支）",
          merge_lock_verdict({"pid": 7}, True), ("wait", "pid 7 正在合 （读不到分支）"))
    check("并行口令 ⇒ forced 且报出口令名",
          merge_lock_verdict({"pid": 7, "target": "feat/y"}, True, True),
          ("forced", "并行已显式允许（TRIT_MERGE_ALLOW_CONCURRENT=1）"))

    if failures:
        for line in failures:
            print("  FAIL " + line)
        print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
        return 1
    print(f"self-test: {total[0]}/{total[0]} passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(self_test() if "--self-test" in sys.argv[1:] else 0)
