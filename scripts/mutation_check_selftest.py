"""mutation_check 自测套件（主链与反脆弱阀门）；分片/门禁面部分见 mutation_check_selftest_shards。"""

from __future__ import annotations

import contextlib
import io
import json
import os
import pathlib
import subprocess
import sys
import tempfile
import time


def run_selftest(api):
    import importlib.util

    _spec = importlib.util.spec_from_file_location(
        "trit_mutation_check_selftest_shards",
        pathlib.Path(__file__).resolve().with_name("mutation_check_selftest_shards.py"),
    )
    _shards = importlib.util.module_from_spec(_spec)
    _spec.loader.exec_module(_shards)
    EXEMPT = api.EXEMPT
    LOCK_DIR = api.LOCK_DIR
    LOCK_WAIT_RC = api.LOCK_WAIT_RC
    MUTANTS = api.MUTANTS
    ROOT = api.ROOT
    TIMEOUT_RC = api.TIMEOUT_RC
    _run = api._run
    acquire_lock = api.acquire_lock
    argv_of = api.argv_of
    baseline_problem = api.baseline_problem
    cited_gates = api.cited_gates
    cited_tools = api.cited_tools
    classify = api.classify
    coverage_report = api.coverage_report
    covered_source = api.covered_source
    gate_scope_audit = api.gate_scope_audit
    hang_secs_of = api.hang_secs_of
    has_own_logic = api.has_own_logic
    load_mutants = api.load_mutants
    lock_path = api.lock_path
    main = api.main
    overlay_entries = api.overlay_entries
    parse_args = api.parse_args
    parse_parallel = api.parse_parallel
    parse_partition = api.parse_partition
    parse_shard = api.parse_shard
    partition_audit = api.partition_audit
    partition_report = api.partition_report
    preflight = api.preflight
    proc_gone = api.proc_gone
    ran_any = api.ran_any
    read_progress = api.read_progress
    release_lock = api.release_lock
    restore_leftovers = api.restore_leftovers
    run_command = api.run_command
    runner_of = api.runner_of
    select = api.select
    select_shard = api.select_shard
    shard_key = api.shard_key
    stale_lock_note = api.stale_lock_note
    tally = api.tally
    target_problem = api.target_problem
    verdicts_from_log = api.verdicts_from_log
    write_atomic = api.write_atomic
    write_progress = api.write_progress
    total = 0
    failures: list[str] = []

    def check(label: str, actual, expected) -> None:
        nonlocal total
        total += 1
        if actual != expected:
            failures.append(f"FAIL {label}: 期望 {expected!r}，实际 {actual!r}")

    # 一、五类裁决：编译红不算锁、崩溃不算断言、空输出不算抓住
    check("cargo 编译红→false_kill", classify("error[E0308]: mismatched types", 1, "cargo")[0], "false_kill")
    check("cargo 栈溢出→crash", classify("thread 'x' has overflowed its stack", 134, "cargo")[0], "crash")
    check("cargo 0xc00000fd→crash", classify("boom", 0xC00000FD, "cargo")[0], "crash")
    check(
        "cargo 点名测试→caught",
        classify("---- t1 stdout ----\nthread 't1' panicked", 101, "cargo"),
        ("caught", "t1 断言失败"),
    )
    check("cargo 无痕迹→unnamed", classify("nothing useful", 1, "cargo")[0], "unnamed")
    check("空输出→没结论（不算抓住）", classify("", 1, "cargo")[0], "inconclusive")
    check("只有空白也算空输出→没结论", classify("\n  \n", 101, "python")[0], "inconclusive")
    check("python SyntaxError→false_kill", classify("SyntaxError: invalid syntax", 1, "python")[0], "false_kill")
    check(
        "python FAIL 点名→caught",
        # 真脚本里 FAIL 行与 `self-test:` 计数行是两行，门会把计数拼在后面
        classify("FAIL red: stale baseline\nself-test: 9/10 passed", 1, "python"),
        ("caught", "FAIL red: stale baseline ｜ self-test: 9/10 passed"),
    )
    check("python 裸 traceback→crash", classify("Traceback (most recent call last):\nKeyError: 1", 1, "python")[0], "crash")
    check(
        "files 过滤只留改动文件（cargo）",
        [m["file"] for m in select([], ["crates/trit-wspace/src/trit.rs"]) if runner_of(m) == "cargo"],
        ["crates/trit-wspace/src/trit.rs"],
    )
    check(
        "files 过滤保留非 cargo 目标",
        all(runner_of(m) != "cargo" for m in select([], ["crates/trit-wspace/src/nope.rs"])),
        True,
    )
    check(
        "files 过滤命中 0 条（cargo）",
        [m for m in select([], ["crates/trit-wspace/src/nope.rs"]) if runner_of(m) == "cargo"],
        [],
    )
    check("python AssertionError→caught", classify("AssertionError: 断言失败: x", 1, "python")[0], "caught")
    check(
        "断言文本里的 SyntaxError 不算编译红",
        classify("FAIL python SyntaxError→false_kill: 期望 a，实际 b\nself-test: 26/27 passed", 1, "python")[0],
        "caught",
    )
    check("bash 中文语法红→false_kill", classify("行 13: 未预期的记号 附近有语法错误", 2, "bash")[0], "false_kill")
    check(
        "bash FAIL 点名→caught",
        classify("FAIL 自测：run 失败后没有中止脚本", 1, "bash"),
        ("caught", "FAIL 自测：run 失败后没有中止脚本"),
    )
    check("ran_any: 0 个测试不算跑过", ran_any("test result: ok. 0 passed; 0 failed"), False)
    check("ran_any: 1 个测试算跑过（反证）", ran_any("test result: ok. 1 passed; 0 failed"), True)

    # 一b、计数口径：unnamed 不计算住且判红（环境坏了把整门"绿化"是踩过的假绿）
    check("全抓住→不判红", tally(3, 0, 0, 0, 0, 0, 0, 0), (3, False))
    check("未点名不算抓住且判红", tally(3, 0, 0, 0, 0, 0, 0, 1), (2, True))
    check("崩溃单列但不判红", tally(3, 0, 0, 1, 0, 0, 0, 0), (2, False))
    check("死循环单列但不判红", tally(3, 0, 0, 0, 0, 1, 0, 0), (2, False))
    check("锁等待不算抓住且判红", tally(3, 0, 0, 0, 0, 0, 0, 0, 1), (2, True))
    check(
        "超时/无输出任一即判红",
        [tally(3, 0, 0, 0, 1, 0, 0, 0)[1], tally(3, 0, 0, 0, 0, 0, 1, 0)[1]],
        [True, True],
    )
    check(
        "缩进两格的 FAIL 也算点名（ci_budget/secret_wiring/oops 的印法）",
        classify("  FAIL red: stale baseline\nself-test: 9/10 passed", 1, "python"),
        ("caught", "FAIL red: stale baseline ｜ self-test: 9/10 passed"),
    )
    check(
        "缩进 FAIL 行里的 SyntaxError 同样不算编译红",
        classify("  FAIL x: 文案里有 SyntaxError 字样\nself-test: 2/3 passed", 1, "python")[0],
        "caught",
    )

    # 二、runner 推断：脚本绝不能落到 cargo 去跑
    check("runner .py→python", runner_of({"pkg": "scripts/x.py"}), "python")
    check("runner .sh→bash", runner_of({"pkg": "crates/a/scripts/x.sh"}), "bash")
    check("runner crate→cargo", runner_of({"pkg": "trit-core"}), "cargo")
    check("runner 显式优先", runner_of({"pkg": "scripts/x.py", "runner": "cargo"}), "cargo")

    # 三、空集 fail-closed：没有登记就"绿"没有含义（真跑 main，输出吞掉免得像报错）
    def rc_of(targets: list[str]) -> object:
        # 判定链被改坏时 main 可能直接抛异常（例如 EXEMPT[pkg] KeyError）；
        # 把异常也变成可比较的返回值，这样它会以断言失败被点名，而不是被算成"崩溃红"。
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                return main(targets)
        except Exception as exc:
            return f"异常 {type(exc).__name__}"

    empty_rc = rc_of(["no-such-target-xyz"])
    exempt_rc = rc_of(["sansheng"])
    # 多目标一起选中时，0 条的那个不能被别的目标"带绿"
    partial_rc = rc_of(["scripts/gen_docs_charts.py", "no-such-target-xyz"])
    covered_rc = rc_of(["sansheng", "scripts/gen_docs_charts.py"])
    saved = MUTANTS[:]
    try:
        MUTANTS.clear()
        whole_empty_rc = rc_of([])
    finally:
        MUTANTS.extend(saved)
    check("空集未豁免→判红", empty_rc, 1)
    # 这三条的夹具是主仓里真实存在的目标（伞包 sansheng、无自测面的 gen_docs_charts.py）；
    # 独立镜像仓里没有 ⇒ 大声 SKIP，不许把它们算成"通过"。
    has_ambient = (ROOT / "crates" / "sansheng").is_dir() and (ROOT / "scripts" / "gen_docs_charts.py").is_file()
    if has_ambient:
        check("空集但自证豁免→放行", exempt_rc, 0)
        check("多目标里 0 条的那个→判红", partial_rc, 1)
        check("全部是自证豁免→放行", covered_rc, 0)
    else:
        print("SKIP 豁免/多目标 3 条：本仓没有夹具目标（主仓专属）")
    check("全仓登记为空→判红", whole_empty_rc, 1)
    check("选中过滤", [m["pkg"] for m in select(["sansheng"])], [])
    check("空选择=全表", len(select([])), len(MUTANTS))
    # 豁免项自己也要可复核：路径写错时 has_own_logic 会返回 False，豁免会静静地套在空气上
    if (ROOT / "crates").is_dir():
        for pkg in EXEMPT:
            exists = pkg.endswith((".py", ".sh")) and (ROOT / pkg).is_file()
            check(f"EXEMPT 路径存在：{pkg}", exists or (ROOT / "crates" / pkg).is_dir(), True)
    else:
        print("SKIP EXEMPT 台账对账：本仓没有 crates/ 目录（台账属于主仓）")

    # 四、豁免过期与 preflight 边界（按语言分判），用临时夹具，不碰真仓
    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        (root / "crates" / "umbrella" / "src").mkdir(parents=True)
        (root / "crates" / "umbrella" / "src" / "lib.rs").write_text("pub use trit_core::*;\n", encoding="utf-8")
        (root / "crates" / "real" / "src").mkdir(parents=True)
        (root / "crates" / "real" / "src" / "lib.rs").write_text("pub fn f() -> u8 {\n    1\n}\n", encoding="utf-8")
        (root / "crates" / "real" / "tests").mkdir()
        (root / "crates" / "real" / "tests" / "wire.rs").write_text("#[test]\nfn t() {}\n", encoding="utf-8")
        (root / "crates" / "real" / "src" / "bin").mkdir()
        (root / "crates" / "real" / "src" / "bin" / "tool.rs").write_text("fn main() {}\n", encoding="utf-8")
        (root / "crates" / "real" / "Cargo.toml").write_text(
            '[package]\nname = "real"\nversion = "0.0.0"\n\n'
            '[[test]]\nname = "deep"\npath = "tests/sub/deep.rs"\n\n'
            '[[test]]\nname = "ghost"\npath = "tests/sub/ghost.rs"\n\n'
            '[[bin]]\nname = "app"\npath = "src/app_main.rs"\n',
            encoding="utf-8",
        )
        (root / "crates" / "real" / "tests" / "sub").mkdir()
        (root / "crates" / "real" / "tests" / "sub" / "deep.rs").write_text(
            "#[test]\nfn t() {}\n", encoding="utf-8")
        (root / "crates" / "real" / "src" / "app_main.rs").write_text(
            "fn main() {}\n", encoding="utf-8")
        (root / "scripts").mkdir()
        (root / "scripts" / "plain.py").write_text("print(1)\n", encoding="utf-8")
        (root / "scripts" / "gate.py").write_text("x = 1\ndef self_test():\n    return 0\ny = 2\n", encoding="utf-8")
        (root / "scripts" / "gate.sh").write_text("a=1\nself_test() {\n  :\n}\nb=2\n", encoding="utf-8")
        check("伞包（只 pub use）→不过期", has_own_logic("umbrella", root=root), False)
        check("自有 fn→过期", has_own_logic("real", root=root), True)
        check("脚本无自测面→不过期", has_own_logic("scripts/plain.py", root=root), False)
        check("python 有自测面→过期", has_own_logic("scripts/gate.py", root=root), True)
        check("bash 有自测面→过期", has_own_logic("scripts/gate.sh", root=root), True)

        # 四b、`--files` 的覆盖口径：改动源码必须有条目；tests / EXEMPT / 已删文件不逼。
        (root / "crates" / "real" / "src" / "new_file.rs").write_text("pub fn g() {}\n", encoding="utf-8")
        fake = [{"name": "m", "pkg": "real", "file": "crates/real/src/lib.rs", "old": "1", "new": "2"}]
        fake_py = [{"name": "py", "pkg": "scripts/gate.py", "file": "scripts/gate.py",
                    "old": "x = 1", "new": "x = 2"}]
        saved_mutants = api.MUTANTS
        saved_exempt = api.EXEMPT
        saved_root = api.ROOT
        api.set_override("MUTANTS", fake + fake_py)
        api.set_override("EXEMPT", {"umbrella": "纯转发"})
        api.set_override("ROOT", root)
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                missing_rc = main(["real"], files=["crates/real/src/new_file.rs"])
                tests_rc = main(["real"], files=["crates/real/tests/wire.rs"])
                deleted_rc = main(["real"], files=["crates/real/src/deleted.rs"])
            check("改动源码文件 0 条→判红", missing_rc, 1)
            check("只改 tests 不逼登记", tests_rc, 0)
            check("已删源码文件不判红", deleted_rc, 0)
            with contextlib.redirect_stdout(io.StringIO()) as part_buf:
                partial_rc = main(
                    ["real"],
                    files=["crates/real/src/new_file.rs", "crates/real/src/lib.rs"],
                    only="zzz",
                )
            check("部分覆盖不判红但要点名（rc 来自 --only 未命中）", partial_rc, 1)
            check("部分覆盖会提醒", "仅提醒" in part_buf.getvalue(), True)
            check("部分覆盖点名未登记文件", "crates/real/src/new_file.rs" in part_buf.getvalue(), True)
            check("源码文件要求登记", covered_source("crates/real/src/new_file.rs"), True)
            check("tests 不要求登记", covered_source("crates/real/tests/wire.rs"), False)
            check("EXEMPT 不要求登记", covered_source("crates/umbrella/src/lib.rs"), False)
            check(
                "--files 不误伤脚本目标",
                [m["name"] for m in select(["scripts/gate.py", "real"], ["crates/real/src/lib.rs"])],
                ["m", "py"],
            )
            check(
                "--files 仍过滤 cargo 条目",
                [m["name"] for m in select(["real"], ["crates/real/tests/wire.rs"])],
                [],
            )
        finally:
            api.set_override("MUTANTS", saved_mutants)
            api.set_override("EXEMPT", saved_exempt)
            api.set_override("ROOT", saved_root)

        # 三b、登记表拆成 mutants/<目标>.json 之后，loader 自己必须钉得住
        with tempfile.TemporaryDirectory() as md:
            mdir = pathlib.Path(md)
            (mdir / "b.json").write_text(
                '[{"name":"y","pkg":"p","file":"f","old":"a","new":"b"}]', encoding="utf-8")
            (mdir / "a.json").write_text(
                '[{"name":"x","pkg":"p","file":"f","old":"a","new":"b"}]', encoding="utf-8")
            check("拆开的表能拼回来", len(load_mutants(mdir)), 2)
            check("拼接顺序按文件名稳定（否则 diff 每次抖）",
                  [entry["name"] for entry in load_mutants(mdir)], ["x", "y"])
            (mdir / "bad.json").write_text('{"不是":"数组"}', encoding="utf-8")
            try:
                load_mutants(mdir)
                problem = "没报错"
            except SystemExit as exc:
                problem = str(exc)
            check("形状不对要报出是哪个文件", "bad.json" in problem, True)
            try:
                load_mutants(mdir / "没有这个目录")
                missing = "没报错"
            except SystemExit as exc:
                missing = str(exc)
            check("目录不存在要判红（没表不等于没变异）", "判红" in missing, True)

        def fixture(file: str, old: str, runner: str) -> list[dict]:
            return [{"name": "fixture", "file": file, "old": old, "pkg": file, "filter": "", "runner": runner}]

        check("preflight 锚点在 python 自测面之后→报错", len(preflight(fixture("scripts/gate.py", "y = 2", "python"), root=root)), 1)
        check("preflight 锚点在自测面之前→放行", preflight(fixture("scripts/gate.py", "x = 1", "python"), root=root), [])
        check("preflight 锚点在 bash 自测面之后→报错", len(preflight(fixture("scripts/gate.sh", "b = 2", "bash"), root=root)), 1)

        # 三c、target 存在性 fail-closed：声明了就必须真存在，认不出/双写/空串都判红。
        def target_fixture(target: str) -> dict:
            return {
                "name": "fixture",
                "file": "crates/real/src/lib.rs",
                "old": "1",
                "pkg": "real",
                "filter": "t",
                "target": target,
            }

        def target_problems(mutant: dict) -> list[str]:
            return preflight([mutant], root=root)

        def has_problem(mutant: dict, needle: str) -> bool:
            return any(needle in problem for problem in target_problems(mutant))

        check("target lib 存在→放行", target_problems(target_fixture("lib")), [])
        check("target test:wire 存在→放行", target_problems(target_fixture("test:wire")), [])
        check("target 裸 wire 推断 test→放行", target_problems(target_fixture("wire")), [])
        check("target bin:tool 存在→放行", target_problems(target_fixture("bin:tool")), [])
        check("target 不存在→判红", has_problem(target_fixture("test:nope"), "test target 不存在"), True)
        check("target 裸名认不出→判红", has_problem(target_fixture("nope"), "认不出的 target"), True)
        # manifest 的 [[test]]/[[bin]] 可以覆盖默认路径：校验必须按 manifest 认，
        # 否则「校验 tests/wire.rs、实际跑 tests/sub/deep.rs」会被当成通过。
        check("target test 自定义 path→放行", target_problems(target_fixture("test:deep")), [])
        check("target 裸名走 manifest 的 test→放行", target_problems(target_fixture("deep")), [])
        check("target bin 自定义 path→放行", target_problems(target_fixture("bin:app")), [])
        check("target 裸名走 manifest 的 bin→放行", target_problems(target_fixture("app")), [])
        check(
            "manifest path 指向不存在的文件→判红",
            has_problem(target_fixture("test:ghost"), "test target 不存在"),
            True,
        )
        dual = target_fixture("lib")
        dual["targets"] = ["lib"]
        check("target 与 targets 同写→判红", has_problem(dual, "只能写一个"), True)
        blank = target_fixture("lib")
        del blank["target"]
        blank["targets"] = ["lib", " "]
        check("targets 有空串→判红", has_problem(blank, "非空字符串"), True)
        script_target = {
            "name": "fixture",
            "file": "scripts/gate.py",
            "old": "x = 1",
            "pkg": "scripts/gate.py",
            "filter": "t",
            "runner": "python",
            "target": "lib",
        }
        check("脚本目标写 target→判红", has_problem(script_target, "不支持 target"), True)

        check(
            "无 target 保持旧 argv",
            argv_of("real", "t", "cargo"),
            ["cargo", "test", "-q", "-p", "real", "t", "--locked"],
        )
        check(
            "lib target 进 argv",
            argv_of("real", "t", "cargo", targets=["lib"]),
            ["cargo", "test", "-q", "-p", "real", "--lib", "t", "--locked"],
        )
        check(
            "test target 进 argv",
            argv_of("real", "t", "cargo", targets=["test:wire"]),
            ["cargo", "test", "-q", "-p", "real", "--test", "wire", "t", "--locked"],
        )
        check(
            "bin target 进 argv",
            argv_of("real", "t", "cargo", targets=["bin:tool"]),
            ["cargo", "test", "-q", "-p", "real", "--bin", "tool", "t", "--locked"],
        )
        many = target_fixture("lib")
        del many["target"]
        many["targets"] = ["lib", "test:wire"]
        check("多个 target 都存在→放行", target_problems(many), [])
        many_bad = dict(many)
        many_bad["targets"] = ["lib", "test:nope"]
        check("多个 target 有一个不存在→判红", has_problem(many_bad, "test target 不存在"), True)
        check(
            "多个 target 同时进 argv",
            argv_of("real", "t", "cargo", targets=["lib", "test:wire"]),
            ["cargo", "test", "-q", "-p", "real", "--lib", "--test", "wire", "t", "--locked"],
        )
        check(
            "features 进 argv（feature 门后的变异必须带开关，否则改的是死代码）",
            argv_of("real", "t", "cargo", features=["tls"]),
            ["cargo", "test", "-q", "-p", "real", "--features", "tls", "t", "--locked"],
        )
        try:
            argv_of("scripts/gate.py", "t", "python", features=["tls"])
            script_features_raised = False
        except ValueError:
            script_features_raised = True
        check("脚本 argv 不接受 features", script_features_raised, True)
        try:
            argv_of("scripts/gate.py", "t", "python", targets=["lib"])
            script_argv_raised = False
        except ValueError:
            script_argv_raised = True
        check("脚本 argv 不接受 target", script_argv_raised, True)
        check(
            "脚本条目可声明自定义 test_args",
            argv_of("tools/gate.py", "t", "python", test_args=["self-test"]),
            [sys.executable, "-X", "utf8", "tools/gate.py", "self-test"],
        )
        check(
            "test_args 空数组表示真的无参",
            argv_of("tools/gate.py", "t", "python", test_args=[]),
            [sys.executable, "-X", "utf8", "tools/gate.py"],
        )

        # 三d、基线 0 测试按 target 逐条判：聚合 ran_any 会让「另一个 target 0 条」混过去。
        saved_run_tests = api.run_tests
        seen_features: list[tuple[str, ...]] = []

        def fake_run_tests(pkg, filt, runner="cargo", timeout=None, targets=None,
                           lock_grace=None, features=None, test_args=None):
            seen_features.append(tuple(features or []))
            outs = []
            for target in targets or []:
                if target == "test:wire":
                    outs.append(
                        "running 0 tests\n"
                        "test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 1 filtered out; "
                        "finished in 0.00s\n"
                    )
                else:
                    outs.append(
                        "running 1 test\n"
                        "test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; "
                        "finished in 0.00s\n"
                    )
            if not targets:
                outs.append(
                    "running 1 test\n"
                    "test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; "
                    "finished in 0.00s\n"
                )
            return subprocess.CompletedProcess(["fake"], 0, stdout="".join(outs), stderr="")

        api.set_override("run_tests", fake_run_tests)
        try:
            check(
                "基线单 target 0 测试→判红",
                "BASELINE NO TESTS" in (
                    baseline_problem(
                        ("real", "t", "cargo", ("test:wire",)),
                        "real", "t", "cargo", ["test:wire"],
                    ) or ""
                ),
                True,
            )
            check(
                "基线多 target 有一个 0 测试→判红",
                "target=test:wire" in (
                    baseline_problem(
                        ("real", "t", "cargo", ("lib", "test:wire")),
                        "real", "t", "cargo", ["lib", "test:wire"],
                    ) or ""
                ),
                True,
            )
            check(
                "基线多 target 都有测试→放行",
                baseline_problem(
                    ("real", "t", "cargo", ("lib", "bin:tool")),
                    "real", "t", "cargo", ["lib", "bin:tool"],
                ),
                None,
            )
            check(
                "基线无 target 保持旧口径",
                baseline_problem(("real", "t", "cargo", ()), "real", "t", "cargo", []),
                None,
            )
            seen_features.clear()
            check(
                "基线带 features 仍放行",
                baseline_problem(
                    ("real", "t", "cargo", ("lib",), (), ("gpu",)),
                    "real", "t", "cargo", ["lib"], features=["gpu"],
                ),
                None,
            )
            check(
                "基线 features 透传给 cargo",
                seen_features[-1],
                ("gpu",),
            )
        finally:
            api.set_override("run_tests", saved_run_tests)

    # 单 crate 布局（仓根就是 package，不在 crates/ 下）也要认。
    with tempfile.TemporaryDirectory() as solo:
        solo_root = pathlib.Path(solo)
        (solo_root / "src").mkdir()
        (solo_root / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        (solo_root / "tests").mkdir()
        (solo_root / "tests" / "one.rs").write_text("#[test]\nfn t() {}\n", encoding="utf-8")
        (solo_root / "Cargo.toml").write_text('[package]\nname = "solo"\n', encoding="utf-8")
        check("单 crate 布局 lib target 存在", target_problem("solo", "lib", root=solo_root), None)
        check("单 crate 布局 test target 存在", target_problem("solo", "test:one", root=solo_root), None)

    # 五、门自己的五条反脆弱阀门：超时 / 杀整棵树 / 死循环声明 / 原子写 / 单实例锁（都是本机踩出来的）
    slow = run_command([sys.executable, "-c", "import time; time.sleep(5)"], timeout=0.5)
    check("超时必须返回哨兵 rc（不是假装跑完）", slow.returncode == TIMEOUT_RC, True)
    check("超时要点名 MUTANT TIMEOUT", "MUTANT TIMEOUT" in slow.stdout, True)
    check("超时要指出 target 目录锁这个成因", "file lock" in slow.stdout, True)
    fast = run_command([sys.executable, "-c", "print(1)"], timeout=30)
    check("给足超时的正常命令不该被判超时（反证）", fast.returncode == 0, True)
    check("正常命令不该带超时字样（反证）", "MUTANT TIMEOUT" in fast.stdout, False)

    # 等锁检测：cargo 只打一行 Blocking waiting for file lock 然后静默；
    # 必须按 grace 提前杀树并单列成 LOCK-WAIT，不能等满 timeout。
    lock_cmd = [
        sys.executable,
        "-c",
        "import time; print('Blocking waiting for file lock on build directory', flush=True); time.sleep(30)",
    ]
    lock_started = time.monotonic()
    locked = run_command(lock_cmd, timeout=30, lock_grace=0.5, detect_lock=True)
    lock_elapsed = time.monotonic() - lock_started
    check("锁等待返回独立哨兵 rc", locked.returncode, LOCK_WAIT_RC)
    check("锁等待要点名 MUTANT LOCK-WAIT", "MUTANT LOCK-WAIT" in locked.stdout, True)
    check("锁等待按 grace 提前结束（不等满 timeout）", lock_elapsed < 8, True)
    quick_lock = run_command(
        [
            sys.executable,
            "-c",
            "print('Blocking waiting for file lock on build directory'); print('ok')",
        ],
        timeout=30,
        lock_grace=0.5,
        detect_lock=True,
    )
    check("锁消息后很快退出→正常返回（不误杀）", quick_lock.returncode, 0)
    check("锁消息后很快退出→输出不丢", "ok" in quick_lock.stdout, True)
    # 反证：python/bash 的 self-test 输出里也可能出现同样的字样，不能被当成 cargo 等锁。
    decoy = run_command(
        [
            sys.executable,
            "-c",
            "import time; print('Blocking waiting for file lock on build directory', flush=True); time.sleep(2); print('ok')",
        ],
        timeout=10,
        lock_grace=0.5,
        detect_lock=False,
    )
    check("非 cargo 输出里的锁字样不误判（反证）", decoy.returncode, 0)
    check("非 cargo 不会被 LOCK-WAIT 杀（反证）", "MUTANT LOCK-WAIT" in decoy.stdout, False)

    check("声明 hang_secs 的变异用短超时", hang_secs_of({"hang_secs": 300}), 300.0)
    check("没声明就是 None（走默认 900）", hang_secs_of({}), None)
    check("hang_secs=0 不算声明（0 秒超时会假杀一切）", hang_secs_of({"hang_secs": 0}), None)

    # 超时只杀直接子进程是不够的：cargo 死了，它拉起的测试 exe 还在原地空转烧核
    # （2026-11-05 本地实测 pid 27480，CPU 每秒 +1，杀掉 cargo 之后它照样活着）。
    with tempfile.TemporaryDirectory() as td:
        pid_file = pathlib.Path(td) / "kid.pid"
        pathlib.Path(td, "kid.py").write_text(
            "import os, time\n"
            'with open(os.environ["MUTANT_KID_PID_FILE"], "w") as f:\n'
            "    f.write(str(os.getpid()))\n"
            "time.sleep(120)\n",
            encoding="utf-8",
        )
        kid_py = str(pathlib.Path(td, "kid.py"))
        pathlib.Path(td, "parent.py").write_text(
            "import os, subprocess, sys, time\n"
            'subprocess.Popen([sys.executable, os.environ["MUTANT_KID_PY"]])\n'
            "time.sleep(120)\n",
            encoding="utf-8",
        )
        parent_py = str(pathlib.Path(td, "parent.py"))
        # 夹具靠环境变量认路：run_command 继承本进程环境，改完必须清掉。
        os.environ["MUTANT_KID_PID_FILE"] = str(pid_file)
        os.environ["MUTANT_KID_PY"] = kid_py
        try:
            tree = run_command([sys.executable, parent_py], timeout=6)
        finally:
            os.environ.pop("MUTANT_KID_PID_FILE", None)
            os.environ.pop("MUTANT_KID_PY", None)
        check("夹具要真的把孙进程起来（否则这条白测）", pid_file.exists(), True)
        check("父命令超时被判哨兵 rc", tree.returncode == TIMEOUT_RC, True)
        if pid_file.exists():
            kid_pid = int(pid_file.read_text(encoding="utf-8"))
            # 给 5 秒收尸窗口：Linux 上刚被 SIGKILL 的孩子会以僵尸身份短暂"还在"
            # （CI 上就是把僵尸读成"没杀掉"，自测自己假红了一次）。
            gone = False
            for _ in range(50):
                if proc_gone(kid_pid):
                    gone = True
                    break
                time.sleep(0.1)
            check("超时要把孙进程（真正的测试进程）一起端掉", gone, True)

    with tempfile.TemporaryDirectory() as td:
        target = pathlib.Path(td) / "src.txt"
        original = "原始" + chr(10)
        target.write_text(original, encoding="utf-8")
        write_atomic(target, ("变异后" + chr(10)).encode("utf-8"))
        check("原子写的内容要落对", target.read_text(encoding="utf-8"), "变异后" + chr(10))
        check("原子写不许留临时文件", list(pathlib.Path(td).glob("*.mutant-tmp")), [])
        write_atomic(target, original.encode("utf-8"))
        check("恢复要回到原文（幂等）", target.read_bytes(), original.encode("utf-8"))
        check("恢复后同样不许留临时文件", list(pathlib.Path(td).glob("*.mutant-tmp")), [])

    # 锁的断言一律跑在注入的临时目录里：CI 自测时外层门正持有仓里那把真锁（踩过）。
    # 守卫问的是"没碰那把真锁"，不是"那把锁不存在"——外层门正在跑时它本来就该在。
    real_pid_file = LOCK_DIR / "pid"
    before = real_pid_file.read_text(encoding="utf-8") if real_pid_file.exists() else None
    with tempfile.TemporaryDirectory() as lock_box:
        os.environ["MUTATION_CHECK_LOCK_DIR"] = str(pathlib.Path(lock_box) / "lock")
        try:
            ok, _ = acquire_lock()
            check("第一次拿锁要成功", ok, True)
            ok2, why = acquire_lock()
            check("同一个仓里第二个门必须被拒（互抢 target 锁会一起挂死）", ok2, False)
            check("拒绝时要点名持有者 pid", str(os.getpid()) in why, True)
            release_lock()
            check("释放后要能再拿", acquire_lock()[0], True)
            release_lock()
            lock_path().mkdir(parents=True, exist_ok=True)
            (lock_path() / "pid").write_text("4000000", encoding="utf-8")
            stale_ok, stale_note = acquire_lock()
            check("陈旧锁（持有者已死）要能接管，不能永久卡住门", stale_ok, True)
            check("接管要说明是陈旧锁", "陈旧" in stale_note, True)
            release_lock()
            check("锁释放后目录要消失", lock_path().exists(), False)
        finally:
            os.environ.pop("MUTATION_CHECK_LOCK_DIR", None)
        check("自测没碰仓里那把真锁（外层门在跑时也不许接管或释放它）",
              (real_pid_file.read_text(encoding="utf-8") if real_pid_file.exists() else None) == before,
              True)

    # 五b、门自己的完成状态落在盘上：被打断要读得出来，不信外围管道 rc（2026-12-03 踩过）。
    check("陈旧锁·进度读不出（形状不认识）单独一格", stale_lock_note(-1, 0).startswith("上一轮跑到哪儿读不出"), True)
    check("陈旧锁·分母为 0 不许当成跑完", stale_lock_note(0, 0).startswith("上一轮跑到哪儿读不出"), True)
    check("陈旧锁·一条变异都没开始", "都没开始" in stale_lock_note(0, 254), True)
    check("陈旧锁·打断在中途要点名分子分母", stale_lock_note(137, 254).count("137/254"), 1)
    check("陈旧锁·打断在中途不许说成跑完", "看着跑完" in stale_lock_note(137, 254), False)
    check("陈旧锁·跑完却没回收锁另说一格", "没回收锁" in stale_lock_note(254, 254), True)
    with tempfile.TemporaryDirectory() as box:
        here = pathlib.Path(box) / "lock"
        here.mkdir(parents=True, exist_ok=True)
        saved_lock = os.environ.get("MUTATION_CHECK_LOCK_DIR")
        os.environ["MUTATION_CHECK_LOCK_DIR"] = str(here)
        try:
            write_progress(3, 7, "某条变异")
            check("进度落在锁目录里", read_progress(here), "3/7 某条变异")
            check("进度也走原子替换（不留临时文件）", list(here.glob("*.mutant-tmp")), [])
            (here / "pid").write_text("4000000", encoding="utf-8")
            stale_ok2, stale_note2 = acquire_lock()
            check("接管陈旧锁要把进度一起念出来", (stale_ok2, "3/7" in stale_note2), (True, True))
            release_lock()
            check("释放锁把进度一起收掉（正常收尾不留半个读数）", read_progress(here), "")
        finally:
            if saved_lock is None:
                os.environ.pop("MUTATION_CHECK_LOCK_DIR", None)
            else:
                os.environ["MUTATION_CHECK_LOCK_DIR"] = saved_lock

    # 五c、收尾自证：按开工记下的字节比，不按 HEAD 比——带着未提交改动跑门是正常用法。
    with tempfile.TemporaryDirectory() as box:
        keep = pathlib.Path(box) / "keep.py"
        keep.write_bytes(b"a\n")
        moved = pathlib.Path(box) / "moved.py"
        moved.write_bytes(b"MUTANT\n")
        vanished = pathlib.Path(box) / "gone.py"
        check("全部复原→无残留", restore_leftovers({keep: b"a\n"}), [])
        check("没复原的文件要点名（不合并成一句「工作树脏」）",
              restore_leftovers({keep: b"a\n", moved: b"b\n"}), [str(moved)])
        check("文件不见了不算复原", restore_leftovers({vanished: b"b\n"}), [str(vanished)])
        check("空记录→空残留（一条变异没跑时不许喊脏）", restore_leftovers({}), [])

    # 五d、端到端跑一轮门（临时树里的假脚本）：收尾自证与进度落盘只在 `_run` 这条路上，纯函数钉不住。
    # 夹具乙故意让测试把**邻居文件**写脏——逐文件的 finally 只看自己那个文件，这种正是它看不见的。
    fake_a = ("VALUE = 1\n"
              "\n\ndef self_test():\n"
              '    if VALUE != 1:\n        print("FAIL 夹具甲：值被改了")\n        return 1\n    return 0\n'
              '\n\nif __name__ == "__main__":\n    raise SystemExit(self_test())\n')
    fake_b = ("import pathlib\n\nMARK = 1\n"
              "\n\ndef self_test():\n"
              "    if MARK != 1:\n"
              '        pathlib.Path(__file__).with_name("a.py").write_text("VALUE = 9\\n", encoding="utf-8")\n'
              '        print("FAIL 夹具乙：顺手把邻居写脏")\n        return 1\n    return 0\n'
              '\n\nif __name__ == "__main__":\n    raise SystemExit(self_test())\n')
    with tempfile.TemporaryDirectory() as box:
        fake_root = pathlib.Path(box)
        (fake_root / "scripts").mkdir()
        (fake_root / "scripts" / "a.py").write_text(fake_a, encoding="utf-8")
        (fake_root / "scripts" / "b.py").write_text(fake_b, encoding="utf-8")
        lock_box = fake_root / "lock"
        lock_box.mkdir()
        fake_mutants = [
            {"name": "夹具甲", "pkg": "scripts/a.py", "file": "scripts/a.py",
             "old": "VALUE = 1", "new": "VALUE = 2", "filter": "", "runner": "python"},
            {"name": "夹具乙", "pkg": "scripts/b.py", "file": "scripts/b.py",
             "old": "MARK = 1", "new": "MARK = 2", "filter": "", "runner": "python"},
        ]
        saved_root = api.ROOT
        saved_lock = os.environ.get("MUTATION_CHECK_LOCK_DIR")
        api.set_override("ROOT", fake_root)
        os.environ["MUTATION_CHECK_LOCK_DIR"] = str(lock_box)
        try:
            with contextlib.redirect_stdout(io.StringIO()) as clean_buf:
                clean_rc = _run(fake_mutants[:1])
            check("端到端·全部复原⇒判绿", clean_rc, 0)
            check("端到端·收尾要自证复原", "全部回到开工原样" in clean_buf.getvalue(), True)
            check("端到端·进度按条落盘", read_progress(lock_box), "1/1 夹具甲")
            with contextlib.redirect_stdout(io.StringIO()) as dirty_buf:
                dirty_rc = _run(fake_mutants)
            check("端到端·邻居被测试写脏⇒判红（逐文件 finally 看不见这种）", dirty_rc, 1)
            check("端到端·判红要点名是哪个文件没复原", "a.py" in dirty_buf.getvalue(), True)
            check("端到端·进度走到第二条仍落盘", read_progress(lock_box), "2/2 夹具乙")
            check("端到端·脏文件确实留在树上（反证：不是夹具自己没生效）",
                  (fake_root / "scripts" / "a.py").read_text(encoding="utf-8"), "VALUE = 9\n")
        finally:
            api.set_override("ROOT", saved_root)
            if saved_lock is None:
                os.environ.pop("MUTATION_CHECK_LOCK_DIR", None)
            else:
                os.environ["MUTATION_CHECK_LOCK_DIR"] = saved_lock

    _shards.run_tail(api, check)

    if failures:
        for line in failures:
            print(line)
        print(f"self-test: {total - len(failures)}/{total} passed")
        return 1
    print(f"self-test: {total}/{total} passed")
    return 0

