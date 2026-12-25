"""agent_claims 的自测：假数据与反向用例放在单独模块，主文件只留闸门实现。

自测通过 `self_test(api)` 注入被测模块，不反向 import 主脚本；共享口径表由
本模块从仓库位置读取（表读不到就是判红，而不是跳过）。
"""

from __future__ import annotations

import json
import pathlib
import subprocess
import sys
import time

# 共享表在单体仓里跟着库走；镜像仓（repo-tools）没有 crates/，就把同一份表放在 fixtures/。
# 两处都读不到才算失败——不是跳过。
PARITY_TABLES = (
    pathlib.Path(__file__).resolve().parents[1]
    / "crates" / "trit-orch" / "tests" / "fixtures" / "claim_gate_cases.json",
    pathlib.Path(__file__).resolve().parents[1] / "fixtures" / "claim_gate_cases.json",
)


def parity_cases() -> tuple[list[dict], str]:
    """读共享表。读不到不"跳过"——没有表就等于两侧口径没人对过，必须当成判决失败。"""
    table = next((cand for cand in PARITY_TABLES if cand.is_file()), None)
    if table is None:
        return [], f"共享表读不到（找过 {len(PARITY_TABLES)} 个位置：{', '.join(str(c) for c in PARITY_TABLES)}）"
    try:
        data = json.loads(table.read_text(encoding="utf-8"))
    except ValueError as exc:
        return [], f"共享表不是合法 JSON：{exc}"
    if data.get("spec") != "bfxh/trit claim-gate parity v1":
        return [], f"共享表版本对不上：{data.get('spec')!r}"
    return data.get("cases", []), ""


def self_test(api) -> int:
    """每条判红都要有真的会红的反证；绿例必须真跑。"""
    HEADER = api.HEADER
    MAX_CLAIM_PATHS = api.MAX_CLAIM_PATHS
    MAX_PATH_LEN = api.MAX_PATH_LEN
    SEP = api.SEP
    TTL_CAP_MIN = api.TTL_CAP_MIN
    _say = api._say
    canonical_who = api.canonical_who
    check = api.check
    cmd_claim = api.cmd_claim
    cmd_compare = api.cmd_compare
    cmd_gate = api.cmd_gate
    cmd_plan = api.cmd_plan
    cmd_release = api.cmd_release
    cmd_renew = api.cmd_renew
    cmd_repair = api.cmd_repair
    conflicts = api.conflicts
    crate_of_repo = api.crate_of_repo
    crate_relatives = api.crate_relatives
    crate_twin = api.crate_twin
    gate = api.gate
    now = api.now
    read_claims = api.read_claims
    read_plan = api.read_plan
    render = api.render
    CLAIMS_SCRIPT = api.__file__
    import contextlib
    import io
    import tempfile

    total, failures = 0, []

    def check_at(name: str, actual, expected) -> None:
        nonlocal total
        total += 1
        if actual != expected:
            failures.append(name)
            _say(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    def refuse(label: str, ledger: pathlib.Path, args: list[str], want: str) -> None:
        """拒绝必须连原因一起判：`cmd_claim` 里有好几条路都返回 1，
        只判 rc 时后一道门会替前一道门顶绿（这次踩到的正是「漏了 --paths 也能登记」）。"""
        sink = io.StringIO()
        with contextlib.redirect_stdout(sink):
            rc = cmd_claim(ledger, args)
        check_at(label, (rc, want in sink.getvalue()), (1, True))

    base = now()
    a = {"id": "c1", "who": "qoder:s1", "repo": "bfxh/trit", "paths": ["crates/trit-immune/src"],
         "ts": base, "ttl": 90, "note": "治理门"}
    b = {"id": "c2", "who": "zcode:zoder", "repo": "bfxh/trit-immune",
         "paths": ["src/tls.rs", "src/diag.rs"], "ts": base, "ttl": 90, "note": "TLS"}
    same = {"id": "c3", "who": "zcode:zoder", "repo": "bfxh/trit", "paths": ["scripts"],
            "ts": base, "ttl": 90, "note": "同仓不同路径"}

    # 正例：路径不相交 ⇒ 绿（注意 repo 不同但 paths 名字像，也不该因为字符串像就判红）
    red, warn = conflicts([a, b], base)
    check_at("路径不相交时判绿", red, [])
    check_at("跨仓同一份代码的两个落点 ⇒ 警并点名 crate",
             [w for w in warn if "两个落点" in w and "trit-immune" in w] != [], True)
    check_at("反向也算（左边才是独立仓）",
             crate_twin({**b, "who": "z"}, {**a, "who": "q"}), "trit-immune")
    check_at("同一个仓不报两个落点（那是拦/警的活）",
             crate_twin(a, {**b, "repo": "bfxh/trit"}), "")
    check_at("同一个仓即使形状像两个落点也不报（拦/警两档不许串）",
             crate_twin({"repo": "bfxh/trit-immune", "paths": ["crates/trit-immune/src"], "who": "x"},
                        {"repo": "bfxh/trit-immune", "paths": ["src/bin/trit.rs"], "who": "y"}), "")
    check_at("不相干的 crate 不报（独立仓 trit-re vs 单体仓 crates/trit-net）",
             crate_twin({"repo": "bfxh/trit", "paths": ["crates/trit-net/src"], "who": "x"},
                        {"repo": "bfxh/trit-re", "paths": ["src/pe.rs"], "who": "y"}), "")
    check_at("整仓声明也算两个落点（paths 为空 = 全部）",
             crate_twin(a, {"repo": "bfxh/trit-immune", "paths": [], "who": "z"}), "trit-immune")
    check_at("crate_relatives 只认 crates/<名>/ 形状",
             crate_relatives(["crates/trit-net/src", "scripts/x.py", "crates"]),
             {"trit-net": ["src"]})
    check_at("仓名尾段即 crate 名", crate_of_repo("bfxh/trit-immune/"), "trit-immune")
    twin_a = {"id": "t1", "who": "Q", "repo": "bfxh/trit", "paths": ["crates/trit-circuit/src"],
              "ts": base, "ttl": 90, "note": "拆文件"}
    twin_b = {"id": "t2", "who": "Z", "repo": "bfxh/trit-circuit", "paths": ["src/sdf.rs"],
              "ts": base, "ttl": 90, "note": "独立仓改原件"}
    red, warn = conflicts([twin_a, twin_b], base)
    check_at("两个落点只警不拦（不同仓不该拦，但必须留痕）",
             (red, [w for w in warn if "两个落点" in w] != []), ([], True))
    # 反证 1：同一个仓 + 路径前缀相交（src 覆盖 src/tls.rs）⇒ 红，双方都在文案里
    red, _ = conflicts([a, {**b, "repo": "bfxh/trit",
                             "paths": ["crates/trit-immune/src/tls.rs"]}], base)
    check_at("前缀相交被判出", len(red), 1)
    check_at("双方都被点名", "qoder:s1 ↔ zcode:zoder" in red[0], True)
    # 反证 1b：不同仓、路径名相交 ⇒ 不拦，但必须出声（同一份代码的两个副本就是这个形状）
    red, warn = conflicts([a, {**b, "paths": ["crates/trit-immune/src/tls.rs"]}], base)
    check_at("跨仓同名路径不判红", red, [])
    check_at("跨仓同名路径要警告", len(warn), 1)
    # 反证 2：同一个 repo + 分支，路径不同也算撞（今天真实形状：两份同名 crate）
    red, warn = conflicts([a, same], base)
    check_at("同仓但路径不相交 ⇒ 不拦（否则闸门自己变噪音源头）", red, [])
    check_at("同仓路径不相交也要点名双方（共享工作树的账）",
             (len(warn), "qoder:s1 ↔ zcode:zoder" in warn[0], "HEAD" in warn[0]), (1, True, True))
    # 反证 3：空路径集 = 整个仓，与同仓的任何声明都重叠
    red, _ = conflicts([a, {**b, "repo": "bfxh/trit", "paths": []}], base)
    check_at("整仓声明与任何人在建的都算重叠", len(red), 1)
    red, warn = conflicts([a, {**b, "paths": []}], base)
    check_at("整仓声明跨仓时也是警告不是拦", (red, len(warn)), ([], 1))
    # 反证 4：过期的不算撞，但要单列成警告（不能悄悄消失）
    red, warn = conflicts([a, {**b, "ts": base - 60 * 600}], base)
    check_at("过期声明不再拦路", red, [])
    check_at("过期未收要警告（必须点名过期这条，不能被别的警告顶数）",
             (len(warn), "过期" in warn[0]), (1, True))
    # 反证 5：坏行必须判红（不知道是谁在动什么 ≠ 没人动）
    with tempfile.TemporaryDirectory() as tmp:
        path = pathlib.Path(tmp) / "CLAIMS.md"
        path.write_text(HEADER + "\n" + SEP + "\n| --- | --- | --- | --- | --- | --- | --- |\n"
                        "| cX | 谁? |  |  | 不是数字 | 90 |  |\n", encoding="utf-8")
        result = check(path)
        check_at("坏行不判绿", result["green"], False)
        check_at("坏行有点名", any("解析不了" in line for line in result["red"]), True)
        # 反证 6：claim/release 往返（真写文件）
        path.unlink()
        check_at("claim 需要 who+repo",
                 cmd_claim(path, ["claim", "--repo", "o/r"]), 1)
        refuse("缺 who 时点名的就是 who（不是被别的门顶绿）", path,
               ["claim", "--repo", "o/r"], "需要 --who")
        check_at("claim 写进去了", cmd_claim(path, ["claim", "--who", "qoder:s1", "--repo", "o/r",
                                                    "--paths", "src/a", "src/b", "src/c/d.rs",
                                                    "--ttl", "30", "--note", "治理门"]), 0)
        check_at("读回来是 1 条", len(read_claims(path)), 1)
        check_at("--paths 允许多个值（只取一个等于把声明面丢掉）",
                 read_claims(path)[0]["paths"], ["src/a", "src/b", "src/c/d.rs"])
        check_at("备注存得下来（对方要知道你在干什么）", read_claims(path)[0]["note"], "治理门")
        # 反证 3b：自己写的名单自己必须能读干净（表头/分隔行被当坏行时，
        # 一次本来没冲突的检查会直接判红——这类"工具自己造假红"今天犯过一次）
        check_at("自己写的名单没有坏行", check(path)["broken"], [])
        check_at("同一会话重复 claim 被拒", cmd_claim(path, ["claim", "--who", "qoder:s1",
                                                             "--repo", "o/r",
                                                             "--paths", "src/a"]), 1)
        check_at("同一会话可以另开一个仓的声明（一人守多仓是常态）",
                 cmd_claim(path, ["claim", "--who", "qoder:s1", "--repo", "other/r",
                                  "--paths", "src/a"]), 0)
        refuse("ttl=0 当永久占用被拒", path,
               ["claim", "--who", "eac:x", "--repo", "o/r", "--ttl", "0", "--paths", "src/q"],
               "永久占用")
        check_at("另一会话同仓但路径不相交 ⇒ 登记成功（只提醒不拦）",
                 cmd_claim(path, ["claim", "--who", "zcode:zoder", "--repo", "o/r",
                                  "--paths", "src/z"]), 0)
        check_at("另一会话同仓且路径相交 ⇒ 拦并点名双方",
                 cmd_claim(path, ["claim", "--who", "qoder:s3", "--repo", "o/r",
                                  "--paths", "src/a/inner"]), 1)
        check_at("release 能收掉", cmd_release(path, ["--who", "qoder:s1"]), 0)
        check_at("判红那条也是登记过的（等双方对齐后各自 release）", len(read_claims(path)), 2)
        check_at("第二条也收得掉", cmd_release(path, ["--who", "zcode:zoder"]), 0)
        check_at("第三条也收得掉", cmd_release(path, ["--who", "qoder:s3"]), 0)
        check_at("收完确实空了", read_claims(path), [])
        # 反证 6b：路径必须按库口径在写入时就验掉（core.rs::normalize_paths 拒的这里也拒）。
        # 漏过去就是「登记过但看不见」的声明：gate() 拿它和任何路径都不重叠，谁也挡不住。
        refuse("不给 --paths 也没显式 --whole-repo ⇒ 拒并给出路", path,
               ["claim", "--who", "qoder:s1", "--repo", "o/r"], "需要 --paths")
        check_at("显式 --whole-repo 才登记成整仓声明（paths 记空）",
                 (cmd_claim(path, ["claim", "--who", "qoder:s1", "--repo", "o/r",
                                   "--whole-repo"]), read_claims(path)[0]["paths"]), (0, []))
        check_at("整仓声明在 gate 里按全覆盖判（别人撞它 ⇒ false）",
                 gate(read_claims(path), "qoder:other", ["anything/at/all"], base), "false")
        check_at("整仓声明在 gate 里对自己是全覆盖（不能一边拦人一边说自己没占）",
                 gate(read_claims(path), "qoder:s1", ["anything/at/all"], base), "true")
        check_at("整仓声明也真把别人拦在 CLI 退出码上（退 1）",
                 cmd_gate(path, ["--who", "qoder:other", "--paths", "anything/at/all"]), 1)
        cmd_release(path, ["--who", "qoder:s1"])
        refuse("空路径值被拒（库侧 ClaimBlankPath）", path,
               ["claim", "--who", "qoder:s1", "--repo", "o/r", "--paths", ""], "ClaimBlankPath")
        refuse("绝对路径被拒（库侧 ClaimPathEscape）", path,
               ["claim", "--who", "qoder:s1", "--repo", "o/r", "--paths", "/abs/x"], "ClaimPathEscape")
        refuse("带盘符被拒（库侧 ClaimPathEscape）", path,
               ["claim", "--who", "qoder:s1", "--repo", "o/r", "--paths", r"C:\x\y"], "ClaimPathEscape")
        refuse("`..` 逃逸被拒（库侧 ClaimPathEscape）", path,
               ["claim", "--who", "qoder:s1", "--repo", "o/r", "--paths", "src/../../etc"], "ClaimPathEscape")
        refuse("`*` 通配被拒（库里没有这种作用域）", path,
               ["claim", "--who", "qoder:s1", "--repo", "o/r", "--paths", "src/*"], "ClaimPathEscape")
        refuse("归一后为空的写法被拒（./ 这种）", path,
               ["claim", "--who", "qoder:s1", "--repo", "o/r", "--paths", "./"], "归一后为空")
        check_at("上面那些拒绝一条也没写进账", read_claims(path), [])
        refuse("超长路径被拒（库侧 ClaimPathTooLong）", path,
               ["claim", "--who", "qoder:s1", "--repo", "o/r",
                "--paths", "crates/" + "x" * MAX_PATH_LEN], "ClaimPathTooLong")
        refuse("路径条数超上限被拒（库侧 ClaimTooManyPaths）", path,
               ["claim", "--who", "qoder:s1", "--repo", "o/r", "--paths"]
               + [f"src/f{i}.rs" for i in range(MAX_CLAIM_PATHS + 1)], "ClaimTooManyPaths")
        check_at("反例：合法路径照写，且写 1 条",
                 (cmd_claim(path, ["claim", "--who", "qoder:s1", "--repo", "o/r",
                                   "--paths", "src/a"]), len(read_claims(path))), (0, 1))
        cmd_release(path, ["--who", "qoder:s1"])
        # gate 子命令：三态判定 + 退出码（0=能动，1=别人占着）。用单独一本台账，别搅后面的用例
        gate_ledger = pathlib.Path(tmp) / "GATE.md"
        check_at("gate：台账空 ⇒ unknown 且放行（没登记不等于不能动）",
                 cmd_gate(gate_ledger, ["--who", "qoder:s1", "--paths", "src/a"]), 0)
        cmd_claim(gate_ledger, ["claim", "--who", "qoder:s1", "--repo", "o/r",
                               "--paths", "src/a", "src/b"])
        check_at("gate：自己登记过 ⇒ true（目录覆盖其下文件）",
                 cmd_gate(gate_ledger, ["--who", "qoder:s1", "--paths", "src/a/deep.rs"]), 0)
        check_at("gate：--paths 的多个值都收（只取一个就把声明面丢掉）",
                 cmd_gate(gate_ledger, ["--who", "qoder:s1", "--paths", "src/b"]), 0)
        cmd_claim(gate_ledger, ["claim", "--who", "zcode:zoder", "--repo", "o/r", "--paths", "src/c"])
        check_at("gate：别人占着 ⇒ 拦（退 1）",
                 cmd_gate(gate_ledger, ["--who", "qoder:s1", "--paths", "src/c"]), 1)
        check_at("gate：没登记的第三方也算撞（unknown 不是给别人的通行证）",
                 cmd_gate(gate_ledger, ["--who", "codex:newbie", "--paths", "src/c"]), 1)
        cmd_release(gate_ledger, ["--who", "zcode:zoder"])
        check_at("gate：对方 release 之后不再拦",
                 cmd_gate(gate_ledger, ["--who", "codex:newbie", "--paths", "src/c"]), 0)
        # —— 账本硬化：who 归一 / TTL 上限 / id 唯一 / renew ——
        hard = pathlib.Path(tmp) / "HARD.md"
        check_at("三种历史写法国一成同一个键",
                 {canonical_who("Qoder(sess dc34ac09)"), canonical_who("qoder-dc34ac09"),
                  canonical_who("qoder:dc34ac09")}, {"qoder:dc34ac09"})
        check_at("前缀写法的第三种方向也认（zodER(ZCode)）",
                 canonical_who("zodER(ZCode)"), "zcode:zoder")
        check_at("归不出的写法返回空串（交给调用方拒绝）",
                 (canonical_who("随便"), canonical_who("")), ("", ""))
        check_at("claim 用旧写法也存成规范形",
                 (cmd_claim(hard, ["claim", "--who", "qoder-abcdef12", "--repo", "o/r",
                                   "--paths", "src/x"]),
                  read_claims(hard)[0]["who"]), (0, "qoder:abcdef12"))
        refuse("归不出的 who 直接拒收（带上 --paths，不让它被路径门顶绿）", hard,
               ["claim", "--who", "随便", "--repo", "o/r3", "--paths", "src/z"], "归不出")
        check_at("归不出的 who 一条也没写进账", len(read_claims(hard)), 1)
        check_at("ttl 超过上限被拒（长任务走 renew）",
                 cmd_claim(hard, ["claim", "--who", "qoder:abcdef12", "--repo", "o/r2",
                                  "--paths", "src/y", "--ttl", str(TTL_CAP_MIN + 60)]), 1)
        before = read_claims(hard)[0]["ts"]
        check_at("renew 推进时间并计数",
                 (cmd_renew(hard, ["--who", "qoder:abcdef12"]),
                  read_claims(hard)[0]["renewed"] >= 1), (0, True))
        check_at("renew 用旧写法也能续规范形的行",
                 cmd_renew(hard, ["--who", "qoder-abcdef12"]), 0)
        check_at("renew 找不到就报错",
                 cmd_renew(hard, ["--who", "zcode:nobody"]), 1)
        check_at("renew 的 ttl 也受上限约束",
                 cmd_renew(hard, ["--id", read_claims(hard)[0]["id"],
                                 "--ttl", str(TTL_CAP_MIN + 1)]), 1)
        check_at("release 用旧写法能收掉规范形的行",
                 cmd_release(hard, ["--who", "qoder-abcdef12"]), 0)
        check_at("收完之后确实是空的", read_claims(hard), [])

        dup = pathlib.Path(tmp) / "DUP.md"
        dup_rows = ["| c1 | qoder:a | o/r | src/x | 1000000000 | 90 | one | 0 |",
                    "| c1 | zcode:b | o/r | src/y | 1000000000 | 90 | two | 0 |"]
        dup.write_text(chr(10).join([HEADER.rstrip(), "", SEP,
                                    "| --- | --- | --- | --- | --- | --- | --- |", *dup_rows])
                       + chr(10), encoding="utf-8")
        res = check(dup)
        check_at("同名 id 判红（按 id 收声明会收错人）",
                 any("同名声明" in line for line in res["red"]), True)

        legacy = pathlib.Path(tmp) / "LEG.md"
        leg_rows = ["| c1 | Qoder(sess dc34ac09) | o/r | src/x | 1000000000 | 600 | three | 0 |"]
        legacy.write_text(chr(10).join([HEADER.rstrip(), "", SEP,
                                       "| --- | --- | --- | --- | --- | --- | --- |", *leg_rows])
                          + chr(10), encoding="utf-8")
        res = check(legacy)
        check_at("旧 who 给警告并给出照抄值",
                 any("qoder:dc34ac09" in line for line in res["warn"]), True)
        check_at("历史行 ttl 超上限也只警告（不追溯判红）",
                 any("超过上限" in line for line in res["warn"]), True)
        check_at("这些警告不改绿/红结论", res["green"], True)

        check_at("含 | 的备注不会把名单写坏",
                 cmd_claim(path, ["claim", "--who", "qoder:s3", "--repo", "third/r",
                                  "--paths", "docs", "--note", "在合并 A|B 两条"]), 0)
        check_at("备注里的 | 被换掉（否则解析被截断）", read_claims(path)[0]["note"], "在合并 A/B 两条")
        check_at("转义后仍只有一条", len(read_claims(path)), 1)
        check_at("带 | 的名单也没有坏行", check(path)["broken"], [])
        check_at("没东西可释放时报错不静默", cmd_release(path, ["--who", "qoder:s1"]), 1)
        cmd_claim(path, ["claim", "--who", "yan:multi", "--repo", "m/r", "--paths", "x"])
        before = len(read_claims(path))
        check_at("release 的 --who 与 --id 是且不是或（id 不匹配就一条都不许删）",
                 (cmd_release(path, ["--who", "yan:multi", "--id", "不存在"]), len(read_claims(path))),
                 (1, before))
        multi = [c for c in read_claims(path) if canonical_who(c["who"]) == "yan:multi"]
        check_at("两个条件都对上才删",
                 cmd_release(path, ["--who", "yan:multi", "--id", multi[0]["id"]]), 0)
        # 反证 7：名单文件不存在 ≠ 没人，只是闸门还没启用（不判红，但必须说）
        absent = check(path.parent / "没有这个文件.md")
        check_at("没有声明文件时不判红但要说",
                 (absent["green"], len(absent["warn"]) >= 1), (True, True))
        # —— 方案优先（不是先到先得）+ 并发锁 + 重复 id 修复 ——
        policy = pathlib.Path(tmp) / "POLICY.md"
        check_at("claim 带方案可登记",
                 cmd_claim(policy, ["claim", "--who", "qoder:plan-a", "--repo", "o/p",
                                    "--paths", "src/core",
                                    "--plan", "问题：X；兼容：无 API 变；牵连：Y；回滚：revert"]), 0)
        first = [c for c in read_claims(policy) if canonical_who(c["who"]) == "qoder:plan-a"][0]
        check_at("方案落盘", (read_plan(policy, first["id"]) or "").startswith("问题：X"), True)
        check_at("第二家无方案也能登记（但重叠判红）",
                 cmd_claim(policy, ["claim", "--who", "zcode:plan-b", "--repo", "o/p",
                                    "--paths", "src/core"]), 1)
        check_at("check 点名缺方案",
                 any("--plan" in line for line in check(policy)["warn"]), True)
        buffer = io.StringIO()
        saved_out = sys.stdout
        sys.stdout = buffer
        try:
            rc_compare = cmd_compare(policy, ["--paths", "src/core"])
        finally:
            sys.stdout = saved_out
        check_at("compare 缺方案时判红", rc_compare, 1)
        check_at("compare 点出缺失", "缺失" in buffer.getvalue(), True)
        second = [c for c in read_claims(policy) if canonical_who(c["who"]) == "zcode:plan-b"][0]
        check_at("给第二家补方案",
                 cmd_plan(policy, ["--id", second["id"], "--plan", "方案 B：先复现"]), 0)
        buffer = io.StringIO()
        sys.stdout = buffer
        try:
            rc_compare = cmd_compare(policy, ["--paths", "src/core"])
        finally:
            sys.stdout = saved_out
        check_at("两家都有方案后 compare 不再判红", rc_compare, 0)
        check_at("compare 并排给出两家",
                 ("plan-a" in buffer.getvalue(), "plan-b" in buffer.getvalue()), (True, True))

        repair_ledger = pathlib.Path(tmp) / "REPAIR.md"
        repair_ledger.write_text(chr(10).join([
            HEADER.rstrip(), "", SEP, "| --- | --- | --- | --- | --- | --- | --- |",
            "| c1 | qoder:a | o/r | src/x | 1000000000 | 90 | one | 0 |",
            "| c1 | zcode:b | o/r | src/y | 1000000000 | 90 | two | 0 |",
        ]) + chr(10), encoding="utf-8")
        check_at("repair 默认只 dry-run（不写）",
                 (cmd_repair(repair_ledger, []),
                  len({c["id"] for c in read_claims(repair_ledger)})), (0, 1))
        check_at("repair --apply 后 id 唯一",
                 (cmd_repair(repair_ledger, ["--apply"]),
                  len({c["id"] for c in read_claims(repair_ledger)}) == 2), (0, True))
        check_at("repair 后不再判同名 id 红",
                 any("同名声明" in line for line in check(repair_ledger)["red"]), False)

        lock_ledger = pathlib.Path(tmp) / "LOCK.md"
        holder = subprocess.Popen(
            [sys.executable, str(pathlib.Path(CLAIMS_SCRIPT)), "hold-lock", "1.2",
             "--claims", str(lock_ledger)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        marker = lock_ledger.parent / "hold-lock.ready"
        waited = 0.0
        while not marker.exists() and waited < 5.0:
            time.sleep(0.05)
            waited += 0.05
        started = time.monotonic()
        claim_proc = subprocess.run(
            [sys.executable, str(pathlib.Path(CLAIMS_SCRIPT)), "claim", "--who", "qoder:lk",
             "--repo", "o/lk", "--paths", "lk", "--claims", str(lock_ledger)],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        elapsed = time.monotonic() - started
        holder.wait(timeout=30)
        check_at("并发 claim 能登记", claim_proc.returncode, 0)
        check_at("并发 claim 会等锁（>=0.6s）", elapsed >= 0.6, True)

        # —— 牵连面接进认领：合成 cargo workspace，真跑 cargo metadata ——
        ws = pathlib.Path(tmp) / "ws"
        for crate in ("a", "b", "c"):
            (ws / "crates" / crate / "src").mkdir(parents=True)
            (ws / "crates" / crate / "src" / "lib.rs").write_text("", encoding="utf-8")
        (ws / "Cargo.toml").write_text(chr(10).join([
            "[workspace]", 'members = ["crates/a", "crates/b", "crates/c"]',
            'resolver = "2"', ""]), encoding="utf-8")
        (ws / "crates" / "a" / "Cargo.toml").write_text(chr(10).join([
            "[package]", 'name = "a"', 'version = "0.1.0"', 'edition = "2021"', ""]),
            encoding="utf-8")
        (ws / "crates" / "b" / "Cargo.toml").write_text(chr(10).join([
            "[package]", 'name = "b"', 'version = "0.1.0"', 'edition = "2021"',
            "[dependencies]", 'a = { path = "../a" }', ""]), encoding="utf-8")
        (ws / "crates" / "c" / "Cargo.toml").write_text(chr(10).join([
            "[package]", 'name = "c"', 'version = "0.1.0"', 'edition = "2021"',
            "[dev-dependencies]", 'a = { path = "../a" }', ""]), encoding="utf-8")
        subprocess.run(["git", "init", "-q"], cwd=ws,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run(["git", "remote", "add", "origin", "https://github.com/t/x.git"],
                       cwd=ws, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        def claim_out(ledger, args):
            buf = io.StringIO()
            saved_out = sys.stdout
            sys.stdout = buf
            try:
                rc = cmd_claim(ledger, args)
            finally:
                sys.stdout = saved_out
            return rc, buf.getvalue()

        imp = pathlib.Path(tmp) / "IMP.md"
        rc, out = claim_out(imp, ["claim", "--who", "qoder:imp-a", "--repo", "t/x",
                                  "--paths", "crates/a/src", "--root", str(ws)])
        check_at("claim 自动算牵连面（rc0）", rc, 0)
        check_at("未认领下游被点名（b 运行时 / c 测试面）",
                 any("未被认领" in line and "b" in line and "c" in line
                     for line in out.splitlines()), True)
        check_at("dev 依赖单列测试面",
                 any("仅测试面牵连" in line and "c" in line for line in out.splitlines()), True)
        imp2 = pathlib.Path(tmp) / "IMP2.md"
        rc, out = claim_out(imp2, ["claim", "--who", "qoder:imp-a", "--repo", "t/x",
                                   "--paths", "crates/a/src", "--root", str(ws), "--strict"])
        check_at("--strict 未认领牵连判红", rc, 1)
        check_at("判红但声明已写入", len(read_claims(imp2)), 1)
        imp3 = pathlib.Path(tmp) / "IMP3.md"
        claim_out(imp3, ["claim", "--who", "qoder:imp-b", "--repo", "t/x",
                         "--paths", "crates/b/src", "--root", str(ws), "--no-impact"])
        claim_out(imp3, ["claim", "--who", "qoder:imp-c", "--repo", "t/x",
                         "--paths", "crates/c/src", "--root", str(ws), "--no-impact"])
        rc, out = claim_out(imp3, ["claim", "--who", "qoder:imp-a", "--repo", "t/x",
                                   "--paths", "crates/a/src", "--root", str(ws), "--strict"])
        check_at("下游都认领后 --strict 转绿", rc, 0)
        check_at("全覆盖时明说", "全部有活动声明覆盖" in out, True)
        imp4 = pathlib.Path(tmp) / "IMP4.md"
        rc, out = claim_out(imp4, ["claim", "--who", "qoder:imp-a", "--repo", "t/x",
                                   "--paths", "crates/a/src", "--root", str(ws), "--no-impact"])
        check_at("--no-impact 跳过", (rc, "牵连" not in out), (0, True))
        imp5 = pathlib.Path(tmp) / "IMP5.md"
        rc, out = claim_out(imp5, ["claim", "--who", "qoder:imp-whole", "--repo", "t/x",
                                   "--root", str(ws), "--whole-repo"])
        check_at("整仓声明不算窄化", (rc, "整仓声明" in out), (0, True))
        imp6 = pathlib.Path(tmp) / "IMP6.md"
        auto = subprocess.run(
            [sys.executable, str(pathlib.Path(CLAIMS_SCRIPT)), "claim", "--who", "qoder:imp-auto",
             "--repo", "t/x", "--paths", "crates/a/src", "--claims", str(imp6)],
            cwd=ws, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        auto_out = auto.stdout.decode("utf-8", "replace")
        check_at("cwd 检出自动匹配（不用 --root）",
                 (auto.returncode, "反向依赖闭包" in auto_out), (0, True))
        imp7 = pathlib.Path(tmp) / "IMP7.md"
        mismatch = subprocess.run(
            [sys.executable, str(pathlib.Path(CLAIMS_SCRIPT)), "claim", "--who", "qoder:imp-mis",
             "--repo", "other/y", "--paths", "crates/a/src", "--claims", str(imp7)],
            cwd=ws, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        mis_out = mismatch.stdout.decode("utf-8", "replace")
        check_at("检出与声明不同仓 ⇒ 警并不算",
                 (mismatch.returncode, "本地检出是" in mis_out, "反向依赖闭包" not in mis_out),
                 (0, True, True))
        plain = pathlib.Path(tmp) / "plain"
        plain.mkdir()
        imp8 = pathlib.Path(tmp) / "IMP8.md"
        rc, out = claim_out(imp8, ["claim", "--who", "qoder:imp-a", "--repo", "t/x",
                                   "--paths", "crates/a/src", "--root", str(plain)])
        check_at("非 Rust 检出静默跳过", (rc, "牵连" not in out), (0, True))
        badws = pathlib.Path(tmp) / "badws"
        badws.mkdir()
        (badws / "Cargo.toml").write_text("[workspace", encoding="utf-8")
        imp9 = pathlib.Path(tmp) / "IMP9.md"
        rc, out = claim_out(imp9, ["claim", "--who", "qoder:imp-a", "--repo", "t/x",
                                   "--paths", "crates/a/src", "--root", str(badws)])
        check_at("cargo 取证失败 ⇒ 警（不是没有牵连）",
                 (rc, any(line.startswith("[警]") and "取证失败" in line
                          for line in out.splitlines())), (0, True))

        # 反证 8：cp936 控制台下不许把闸门自己崩掉。
        # 注意打印的判决里**必须真有一个 GBK 放不下的字符**，否则这条夹具是空转的
        # （第一版拿一份干净名单去打印，变异把降级去掉也不崩 ⇒ 门报 SURVIVED）。
        arrow_path = path.parent / "坏名单.md"
        arrow_path.write_text(HEADER + "\n" + SEP + "\n| --- | --- | --- | --- | --- | --- | --- |\n"
                              "| x | 谁? |  |  | 不是数字 | 90 |  |\n", encoding="utf-8")
        probe_verdict = check(arrow_path)
        check_at("夹具里确实有一条带 ⇒ 的判决",
                 any("⇒" in line for line in probe_verdict["red"]), True)
        probe = io.TextIOWrapper(io.BytesIO(), encoding="cp936", errors="strict", newline="\n")
        saved, sys.stdout = sys.stdout, probe
        try:
            render(probe_verdict)
            rc = 0
        except UnicodeEncodeError:
            rc = -1
        finally:
            sys.stdout = saved
        check_at("cp936 控制台下打印判决不崩", rc, 0)

    cases, table_error = parity_cases()
    if table_error:
        check_at("认领闸门共享表可读", table_error, "")
    else:
        checked = {"true": 0, "false": 0, "unknown": 0}
        for case in cases:
            query = case["query"]
            got = gate(case["claims"], query["owner"], query["paths"], query["now"])
            checked[case["expect"]] = checked.get(case["expect"], 0) + 1
            check_at(f"共享表 {case['name']}", got, case["expect"])
        check_at("共享表三态都覆盖到", all(v > 0 for v in checked.values()), True)

    _say(f"self-test: {total - len(failures)}/{total} passed")
    return 1 if failures else 0
