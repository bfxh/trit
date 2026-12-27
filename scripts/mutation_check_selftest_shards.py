"""mutation_check 自测套件（分片划分、并行运行与门禁面审计）。"""

from __future__ import annotations

import contextlib
import io
import json
import os
import pathlib
import tempfile


def run_tail(api, check):
    MUTANTS = api.MUTANTS
    cited_gates = api.cited_gates
    cited_tools = api.cited_tools
    coverage_report = api.coverage_report
    gate_scope_audit = api.gate_scope_audit
    main = api.main
    overlay_entries = api.overlay_entries
    parse_args = api.parse_args
    parse_parallel = api.parse_parallel
    parse_partition = api.parse_partition
    parse_shard = api.parse_shard
    partition_audit = api.partition_audit
    partition_report = api.partition_report
    select_shard = api.select_shard
    shard_key = api.shard_key
    verdicts_from_log = api.verdicts_from_log
    # 六、分片与聚合：稳定划分 / 越界拒 / 真空集 / preflight 只查所选 / 逐条对账
    check("shard 形状解析", parse_shard("1/4"), (1, 4))
    check("shard 末片", parse_shard("4/4"), (4, 4))
    for bad in ("0/4", "5/4", "1/0", "abc", "1/4/2", "-1/4", "1.5/4", ""):
        try:
            parse_shard(bad)
            code: object = "没报错"
        except SystemExit as exc:
            code = exc.code
        check(f"shard 越界/形状错必须拒（rc2）: {bad!r}", code, 2)
    try:
        parse_partition("0")
        pcode: object = "没报错"
    except SystemExit as exc:
        pcode = exc.code
    check("partition 0 必须拒（rc2）", pcode, 2)
    check("partition 形状解析", parse_partition("4"), 4)

    synth = [
        {"name": f"entry-{k}", "pkg": "p", "file": f"f{k % 7}.rs", "old": "a", "new": "b", "filter": ""}
        for k in range(40)
    ]
    shards = [select_shard(synth, i, 4) for i in range(1, 5)]
    union = [m["name"] for s in shards for m in s]
    check("分片并集=全表", sorted(union), sorted(m["name"] for m in synth))
    check("分片互不重叠", len(union), len(set(union)))
    check("分片计数和=全表", sum(len(s) for s in shards), len(synth))
    check("n=1 就是全表", select_shard(synth, 1, 1), synth)
    check("空表分片还是空", select_shard([], 1, 4), [])
    rebuilt = [dict(m) for m in reversed(synth)]
    check("分片不依赖登记顺序与对象身份（重建列表后同片归属不变）",
          [sorted(m["name"] for m in select_shard(rebuilt, i, 4)) for i in range(1, 5)],
          [sorted(m["name"] for m in s) for s in shards])
    check("分片键同时认 file 与 name",
          shard_key({"file": "a.rs", "name": "x"}) != shard_key({"file": "b.rs", "name": "x"}), True)
    rep = partition_report(synth, 4)
    check("划分报告：干净划分", (rep["covers_all"], rep["disjoint"], sum(rep["counts"])), (True, True, 40))

    sample = chr(10).join([
        "caught    claims: repair 不改重复 id  [t1 断言失败]",
        "CRASH-KILL 栈溢出  [崩溃红 0xc00000fd]",
        "HANG-KILL 死循环  [登记表声明]",
        "SURVIVED  存活者",
        "TIMEOUT   没结论  [x]",
        "LOCK-WAIT 锁等待  [x]",
        "NO-OUTPUT 空  [x]",
        "FALSE-KILL 编译红  [x]",
        "UNNAMED   未点名  [x]",
        "  TIMEOUT 没结论  [缩进汇总，不是判决]",
        "    - 死循环",
        "断言抓住 8，死循环抓住 1，崩溃抓住 1（共 10）",
    ])
    verdicts = verdicts_from_log(sample)
    check("判决行只认行首（缩进汇总不重计）", len(verdicts), 9)
    check("带空格/中文的名字读全", verdicts[0], ("claims: repair 不改重复 id", "caught"))
    check("九类判决都认得", sorted({k for _, k in verdicts}),
          sorted(["caught", "CRASH-KILL", "HANG-KILL", "TIMEOUT", "LOCK-WAIT",
                  "SURVIVED", "NO-OUTPUT", "FALSE-KILL", "UNNAMED"]))

    def fixture_entry(name: str) -> dict:
        return {"name": name, "pkg": "sansheng", "file": "no/such/file.rs", "old": "a", "new": "b", "filter": ""}

    entry_a = fixture_entry("shard-fixture-a")
    shard_a = shard_key(entry_a) % 4 + 1
    # 键退化成对象身份时 id%4 恒 0（地址对齐）全落片 1：夹具带兜底才构造得出来，让变异死在断言而非 StopIteration。
    candidates = [fixture_entry(f"shard-fixture-b{k}") for k in range(100)]
    entry_b = next((c for c in candidates if shard_key(c) % 4 + 1 != shard_a), candidates[0])
    shard_b = shard_key(entry_b) % 4 + 1

    saved = MUTANTS[:]
    with tempfile.TemporaryDirectory() as box:
        root = pathlib.Path(box)
        os.environ["MUTATION_CHECK_LOCK_DIR"] = str(root / "lock")
        try:
            MUTANTS.clear()
            MUTANTS.extend([entry_a, entry_b])

            def shard_rc(shard: tuple[int, int]) -> tuple[object, str]:
                buf = io.StringIO()
                try:
                    with contextlib.redirect_stdout(buf):
                        rc: object = main(["sansheng"], shard=shard)
                except Exception as exc:
                    rc = f"异常 {type(exc).__name__}"
                return rc, buf.getvalue()

            other = next(s for s in range(1, 5) if s not in (shard_a, shard_b))
            rc_empty, out_empty = shard_rc((other, 4))
            check("真空片放行（rc0）", rc_empty, 0)
            check("真空片要明说是真空集", "真空集" in out_empty, True)
            rc_run, out_run = shard_rc((shard_a, 4))
            check("选中片真的窄化（夹具走到 preflight）", rc_run, 1)
            check("选中片要大声声明部分跑", f"SHARD {shard_a}/4" in out_run, True)
            check("preflight 只查所选（1/1 而不是 2/2）", "PREFLIGHT FAILED（1/1 条）" in out_run, True)
            check("所选条目被点名", "shard-fixture-a" in out_run, True)
            check("别片条目不被 preflight", "shard-fixture-b" not in out_run, True)

            MUTANTS.clear()
            MUTANTS.extend(synth)
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                dispatch_rc = main([], partition=4)
            check("main --partition 直连（干净划分放行）", dispatch_rc, 0)
            check("partition 模式打出 PARTITION 读数", "PARTITION 4 片" in buf.getvalue(), True)

            original_select = api.select_shard
            try:
                api.set_override("select_shard", lambda ms, i, n: original_select(ms, i, n)[:-1])
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    drop_rc = partition_audit(4, None)
                check("聚合：漏片必须判红", drop_rc, 1)
                check("漏片要点名", "有漏片" in buf.getvalue(), True)
                api.set_override("select_shard", lambda ms, i, n: original_select(ms, i, n) + ([ms[0]] if i == 1 and ms else []))
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    dup_rc = partition_audit(4, None)
                check("聚合：重复落片必须判红", dup_rc, 1)
                check("重复落片要点名", "重复" in buf.getvalue(), True)
            finally:
                api.set_override("select_shard", original_select)

            log_dir = root / "logs"
            log_dir.mkdir()
            names = [m["name"] for m in synth]
            half = len(names) // 2
            caught_lines = [f"caught    {n}  [t 断言失败]" for n in names]

            def logs_rc(lines1: list[str], lines2: list[str]) -> tuple[object, str]:
                (log_dir / "shard-1.log").write_text(chr(10).join(lines1) + chr(10), encoding="utf-8")
                (log_dir / "shard-2.log").write_text(chr(10).join(lines2) + chr(10), encoding="utf-8")
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    rc: object = partition_audit(4, log_dir)
                return rc, buf.getvalue()

            rc_full, out_full = logs_rc(caught_lines[:half], caught_lines[half:])
            check("聚合：全覆盖放行", rc_full, 0)
            check("聚合要打出 COVERAGE 读数", "COVERAGE 2 份日志" in out_full, True)
            rc_miss, out_miss = logs_rc(caught_lines[:half], caught_lines[half:-1])
            check("聚合：缺判决必须判红", rc_miss, 1)
            check("缺判决要点名到条目", "缺判决" in out_miss and names[-1] in out_miss, True)
            rc_unk, out_unk = logs_rc(caught_lines[:half], caught_lines[half:] + ["caught    ghost-entry  [x]"])
            check("聚合：不认识条目必须判红", rc_unk, 1)
            check("不认识条目要点名", "不认识条目" in out_unk and "ghost-entry" in out_unk, True)
            rc_dup, out_dup = logs_rc(caught_lines[:half] + [caught_lines[0]], caught_lines[half:])
            check("聚合：重复判决必须判红", rc_dup, 1)
            check("重复判决要点名", "重复判决" in out_dup, True)
            rc_bad, out_bad = logs_rc(caught_lines[:half], caught_lines[half:-1] + [f"SURVIVED  {names[-1]}"])
            check("聚合：非杀死判决必须判红", rc_bad, 1)
            check("非杀死要点名", "非杀死" in out_bad and names[-1] in out_bad, True)
            empty_dir = root / "empty"
            empty_dir.mkdir()
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc_nolog = partition_audit(4, empty_dir)
            check("聚合：读不到日志必须判红", rc_nolog, 1)
            check("无日志要点名 NO SHARD LOGS", "NO SHARD LOGS" in buf.getvalue(), True)

            MUTANTS.clear()
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc_empty_reg = partition_audit(4, None)
            check("聚合：空登记表同样判红", rc_empty_reg, 1)
        finally:
            MUTANTS.clear()
            MUTANTS.extend(saved)
            os.environ.pop("MUTATION_CHECK_LOCK_DIR", None)

    # 六、并行片：分区与铺树都是纯函数，用合成账钉住（真跑要开检出，自测不碰磁盘）
    sample = [{"name": f"m{i}", "file": "scripts/x.py", "pkg": "scripts/x.py",
               "filter": "", "old": "", "new": ""} for i in range(1, 9)]
    report4 = partition_report(sample, 4)
    check("并行：4 片覆盖全表", report4["covers_all"], True)
    check("并行：4 片不重叠", report4["disjoint"], True)
    check("并行：各片条数合起来等于总数", sum(report4["counts"]), len(sample))
    check("并行：overlay 认出已删文件", overlay_entries(" D scripts/a.py\n"), [("scripts/a.py", "delete")])
    check("并行：overlay 拆重命名", overlay_entries("R  old.py -> new.py\n"),
          [("old.py", "delete"), ("new.py", "copy")])
    check("并行：overlay 去掉引号", overlay_entries('?? "a b/c.py"\n'), [("a b/c.py", "copy")])
    check("并行：--parallel 解析", parse_args(["--parallel", "4", "--pkg", "x"])[6], 4)
    check("并行：--parallel=3 解析", parse_args(["--parallel=3"])[6], 3)

    def rejected_parallel(text: str) -> bool:
        try:
            parse_parallel(text)
        except SystemExit as exc:
            return exc.code == 2
        return False

    check("并行：--parallel 0 拒", rejected_parallel("0"), True)
    check("并行：--parallel 非数拒", rejected_parallel("abc"), True)
    merged = coverage_report(sample[:-1], ["caught m1\nCRASH-KILL m2\n", "caught m3\nSURVIVED m4\n"])
    check("并行：缺判决点名", merged["missing"], ["m5", "m6", "m7"])
    check("并行：存活不进 caught", merged["not_killed"], ["m4"])

    # 四c、门禁面：被 workflow / AGENTS.md 点名的门都要有变异条目；欠账冻结在清单里，只许减少。
    with tempfile.TemporaryDirectory() as scope_tmp:
        sroot = pathlib.Path(scope_tmp)
        (sroot / "scripts").mkdir()
        (sroot / ".github" / "workflows").mkdir(parents=True)
        (sroot / "scripts" / "open_gate.py").write_text("x = 1\n", encoding="utf-8")
        (sroot / "scripts" / "orphan.py").write_text("y = 1\n", encoding="utf-8")
        (sroot / ".github" / "workflows" / "ci.yml").write_text(
            "run: python3 scripts/open_gate.py\n", encoding="utf-8")
        check("被点名的门认得出来", sorted(cited_gates(sroot)), ["open_gate.py"])
        check("没被点名的小工具不算门", "orphan.py" in cited_gates(sroot), False)
        (sroot / ".github" / "workflows" / "ghost.yml").write_text(
            "run: python3 scripts/ghost.py\n", encoding="utf-8")
        check("workflow 点名但文件不在 ⇒ 不算门（点错字不等于有一道门）",
              "ghost.py" in cited_gates(sroot), False)
        baseline = sroot / "scripts" / "mutant_scope_baseline.txt"
        baseline.write_text("# 空清单\n", encoding="utf-8")
        gap = gate_scope_audit([], root=sroot)
        check("门一条变异都没有 ⇒ 红", [line.split("（")[0] for line in gap],
              ["gate-no-mutants=scripts/open_gate.py"])
        baseline.write_text("scripts/open_gate.py\n", encoding="utf-8")
        check("冻结在清单里 ⇒ 绿", gate_scope_audit([], root=sroot), [])
        registered = [{"name": "m", "pkg": "scripts/open_gate.py",
                       "file": "scripts/open_gate.py", "old": "x = 1", "new": "x = 2"}]
        check("已补齐却还留在清单 ⇒ 红（清单该减）",
              [line.split("（")[0] for line in gate_scope_audit(registered, root=sroot)],
              ["gate-baseline-stale=scripts/open_gate.py"])
        baseline.write_text("scripts/orphan.py\n", encoding="utf-8")
        check("清单指向不被点名的脚本 ⇒ 红",
              any(line.startswith("gate-baseline-stale=scripts/orphan.py")
                  for line in gate_scope_audit(registered, root=sroot)), True)
        baseline.write_text("open_gate\n", encoding="utf-8")
        check("清单行没写 scripts/ 前缀 ⇒ 红",
              any("gate-baseline-bad-line" in line
                  for line in gate_scope_audit([], root=sroot)), True)
        baseline.unlink()
        check("清单缺失 ⇒ 红（删清单不等于补齐）",
              any("读不到" in line for line in gate_scope_audit([], root=sroot)), True)
        (sroot / "scripts" / "yaml_gate.py").write_text("z = 1\n", encoding="utf-8")
        (sroot / ".github" / "workflows" / "extra.yaml").write_text(
            "run: python3 scripts/yaml_gate.py\n", encoding="utf-8")
        check("workflow 用 .yaml 后缀也被扫到（只认 *.yml 会漏一道门）",
              "yaml_gate.py" in cited_gates(sroot), True)
        (sroot / ".agent" / "checks").mkdir(parents=True)
        for name in ("registry_gate.py", "heavy_gate.py", "local_gate.py"):
            (sroot / "scripts" / name).write_text("v = 1\n", encoding="utf-8")
        (sroot / ".agent" / "checks" / "registry.json").write_text(json.dumps({"checks": [
            {"id": "C1", "kind": "cmd", "tier": "fast",
             "run": "python scripts/registry_gate.py --self\u002dtest"},
            {"id": "C2", "kind": "cmd", "tier": "heavy",
             "run": "python scripts/heavy_gate.py --self\u002dtest"},
            {"id": "C3", "kind": "cmd", "tier": "fast", "local_only": True,
             "run": "python scripts/local_gate.py --self\u002dtest"},
        ]}), encoding="utf-8")
        reg_cg = cited_gates(sroot)
        check("tools/checks.sh 间接跑的 registry fast cmd 门也算门",
              reg_cg.get("registry_gate.py"), ".agent/checks/registry.json#C1")
        check("heavy / local_only 的 registry 检查 CI 不跑，不算门",
              sorted(n for n in ("heavy_gate.py", "local_gate.py") if n in reg_cg), [])
        check("`--gate-scope` 走的是审计不是跑变异",
              parse_args(["--gate-scope"])[7], True)
        (sroot / "tools").mkdir()
        (sroot / "tools" / "tool_gate.py").write_text("q = 1\n", encoding="utf-8")
        (sroot / ".github" / "workflows" / "tool.yml").write_text(
            "run: python tools/tool_gate.py --self\u002dtest\n", encoding="utf-8")
        check("tools 门也被门禁面扫到", "tool_gate.py" in cited_tools(sroot), True)
        tool_gap = gate_scope_audit([], root=sroot)
        check("tools 门缺变异条目 ⇒ 红",
              any(line.startswith("tool-gate-no-mutants=tools/tool_gate.py")
                  for line in tool_gap), True)
        tool_registered = [{"name": "tm", "pkg": "tools/tool_gate.py",
                            "file": "tools/tool_gate.py", "old": "q = 1", "new": "q = 2"}]
        check("tools 门补上变异条目 ⇒ 该条缺口消失",
              any(line.startswith("tool-gate-no-mutants=tools/tool_gate.py")
                  for line in gate_scope_audit(tool_registered, root=sroot)), False)


