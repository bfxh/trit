#!/usr/bin/env python3
"""变异门：对关键规则做单点文本变异，跑对应回归；测试必须变红。

用法：python scripts/mutation_check.py [--pkg <目标>]... [--only <名字片段>] [--shard i/n]
目标 = crate 名，或带自测面的脚本路径（`scripts/*.py`、`crates/*/scripts/*.sh`）。
`--only` 只用于本地复跑个别条目，会大声打 `PARTIAL RUN`，且一条都没选中时判红（打错字不等于跑过）。
`--shard i/n` 只跑第 i 片（crc32(file\0name) 稳定分片，1 ≤ i ≤ n，越界 rc2）；
各片必须在**不同检出**里跑（同树有单实例锁与共享文件）；空片是真空集，明说后放行。
`--partition n [--logs <目录>]` 是聚合门（不跑测试）：核对分片是干净划分；给了日志再逐条对账——
全表每条在日志里恰好一个判决且是杀死。CI 的 full 矩阵各片上传日志，聚合 job 用它收口。
`--parallel n` 是**本地**并行门（不落任何改动）：按同一套 crc32 分片开 n 棵临时检出
（`git worktree add --detach`，共享对象库，每棵约 26 MB），把当前未提交改动/未跟踪文件铺进去，
各片带着自己那把锁跑完，再按全表逐条对账。它替代「四片手动开四个终端」；
CI 不用它（CI 是矩阵分片 + 聚合 job），两边判决口径相同。
每个变异都会在 finally 里**按字节、原子替换**恢复原文件；退出码 1 表示有变异存活、假杀、超时或无输出。
跑完再拿开工时记下的原样**逐文件复核**（打印 `收尾自证`），并把进度落在锁目录里 ——
门自己得能被看出"跑完了"还是"被打断在中途"，不能靠外围管道 rc 猜（2026-12-03 实测：
后台 `... | tail` 报 exit 0 时门还在跑，工作树停在一个未还原的变异体上）。

六个反脆弱的阀门（都是本机踩出来的，不是设想）：
  · **每条变异有超时**（`MUTANT_TIMEOUT_SECS`，默认 900 秒）。踩过两次：同一台机器两个会话各跑一轮门，
    抢同一把 target 目录锁 ⇒ `cargo` 只等不编（有 cargo 无 rustc 子进程），整轮静默挂 20 分钟以上。
    超时报 `TIMEOUT` 并判红 —— 那是"没结论"，不是"抓住"。杀超时进程时杀**整棵树**：
    `subprocess.run` 只杀直接子进程，cargo 死了、它拉起的测试 exe 还在原地烧一个核
    （2026-11-05 本地实测：pid 27480 空转，CPU 每秒 +1）。
  · **等 target 目录锁要单列**：cargo 打 `Blocking waiting for file lock` 后不再静默等满 900 秒；
    最多等 `MUTANT_LOCK_GRACE_SECS`（默认 120 秒）就杀整棵树，报 `LOCK-WAIT` 并判红（没结论）。
  · **target 存在性 fail-closed**：变异条目可声明 `target: "wire"` / `"test:wire"` / `"lib"` /
    `"bin:name"`（或 `targets: [...]`）。声明后只编这些 target；文件不存在、类型认不出，
    或基线跑出 0 个测试，都在 preflight/基线阶段判红，绝不静默当成"绿"。
  · **必然死循环的变异在登记表里写 `hang_secs`**：拆掉终止守卫这类变异（`if rows.pop().is_none() { break }`
    → 永不 break）没有断言可钉，只能靠超时判。写 `hang_secs` = 用短超时 + 单列成 `HANG-KILL`，
    **不计入"断言抓住"**；没写这条声明的超时仍然判红，防止把环境卡死当成抓住。
  · **单实例锁**（`scripts/.mutation-check.lock/`，记 pid）。已有活着的门在跑就直接拒；
    持有者已死算陈旧锁，接管并点名。确认要并行：`MUTATION_CHECK_ALLOW_CONCURRENT=1`。
  · **写文件走 temp + os.replace**。踩过：SIGKILL 正好落在 `write_text` 中间 ⇒ 源文件被截成 0 字节。

语言口径见 RUNNERS：
  cargo  —— `cargo test -p <crate> <测试名> --locked`
  python —— `<python> <脚本> --self-test`
  bash   —— `bash <脚本> --self-test`
登记表里没写 runner 时按 pkg 后缀推断（.py / .sh），避免脚本被当成 crate 去跑 cargo。
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import tomllib
import zlib

import importlib.util

_SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))


def _load_sibling(name: str, filename: str):
    path = os.path.join(_SCRIPT_DIR, filename)
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


import mutation_check_registry as _REGISTRY_MOD
import mutation_check_runtime as _RUNTIME_MOD
_SELFTEST = _load_sibling("trit_mutation_check_selftest", "mutation_check_selftest.py")

from mutation_check_registry import (  # noqa: E402
    EXEMPT, GATE_BASELINE, GATE_CITE, MUTANTS, MUTANT_DIR, REGISTRY, ROOT,
    SELFTEST_FUNC, SELFTEST_MARKER, SELFTEST_MARKER_SH, TEST_MODULE, TOOL_CITE,
    VERDICT_LINE, FN_OR_IMPL, argv_of, cited_gates, cited_tools, coverage_report,
    covered_source, crate_root, declared_targets, gate_scope_audit, hang_secs_of,
    has_own_logic, load_gate_baseline, load_mutants, manifest_target_paths,
    partition_audit, partition_report, preflight, ran_any, registry_cited_gates,
    registry_cited_tools, runner_of, select, select_shard, selftest_marker,
    shard_key, target_problem, target_spec, unregistered_sources,
    verdicts_from_log,
)
from mutation_check_runtime import (  # noqa: E402
    DEFAULT_LOCK_GRACE_SECS, DEFAULT_TIMEOUT_SECS, LOCK_DIR, LOCK_WAIT_RC,
    LOCK_WAIT_RE, PARALLEL_TIMEOUT_SECS, PROGRESS_NAME, TIMEOUT_RC,
    _pid_alive, acquire_lock, git_text, kill_tree, lock_path, overlay_copy,
    overlay_entries, proc_gone, read_progress, release_lock, restore_leftovers,
    run_command, run_parallel, run_tests, stale_lock_note, write_atomic,
    write_progress,
)
from mutation_check_cli import parse_args, parse_parallel, parse_partition, parse_shard  # noqa: E402

# 每种语言一条命令口径：pkg 就是要跑的目标（crate 名 或 脚本路径），
# 由 CI 的 collect 步骤按改动文件生成 `--pkg <目标>`。
# 门脚本自测面的标记串只能拼出来：本文件自己也是被检测对象，
# 写死字面量会让 `has_own_logic("scripts/mutation_check.py")` 把自己判成"有自测面"。
SELFTEST_MARKER = "def self_" + "test("
# bash 侧同理：标记串拼出来，别让自己的字面量把检测结果带偏。
SELFTEST_MARKER_SH = "self_" + "test() {"

RUNNERS: dict[str, dict[str, str]] = {
    # cargo：跑 crate 里被点名的那个测试
    "cargo": {"cmd": "cargo", "syntax": "error[E"},
    # python：门脚本自带的 --self-test（正例 + 逐项反证），失败时打印 `FAIL <例名>`
    "python": {"cmd": "python", "syntax": "SyntaxError"},
    # bash：冒烟/门脚本自带的 --self-test，失败时同样打印 `FAIL <例名>`
    # 语法判红的签名分语言环境：中文 Windows 的 bash 打「语法错误」而不是 "syntax error"
    "bash": {"cmd": "bash", "syntax": "syntax error|语法错误"},
}


def classify(out: str, rc: int, runner: str) -> tuple[str, str]:
    """把一次变异运行的结果判成五类：caught / false_kill / crash / unnamed / inconclusive。

    rc==0 的"存活"由调用方先判，不在这里。
    返回 (kind, detail)：caught 的 detail 是点名，crash 的 detail 是崩溃提示。
    这一层是门最容易被改坏的地方（编译红当抓住、把崩溃当断言各踩过一次），
    所以抽成纯函数，由 `--self-test` 用合成输出逐类钉住。
    """
    syntax = RUNNERS[runner]["syntax"]
    if not out.strip():
        # 一条输出都没有 ⇒ 测试根本没跑起来（被杀、被锁挡在编译前）。
        # 这类"红"最容易被当成抓住：昨晚手工杀掉死循环的测试 exe，cargo 空输出退出，
        # 门就把那条记成了 caught。单列成没结论，判红。
        return "inconclusive", "无输出：进程没跑完就被杀或没跑起来"
    # 只认工具链自己打的诊断：断言行的例名里可能出现 "SyntaxError" 这类字样，
    # 把断言文本当成编译失败就会把"真抓住"误判成假杀（门自测第一版就这么翻车）。
    # lstrip 不是装饰：`ci_budget / secret_wiring / oops` 印的是缩进的 `  FAIL <例名>`，
    # 不认缩进 ⇒ 这 50 条既进不了 diag 剔除、也点不出名，全落 unnamed（2026-11-03 全表普查实测）。
    diag = "\n".join(line for line in out.splitlines() if not line.lstrip().startswith("FAIL "))
    if "could not compile" in diag or any(tok in diag for tok in syntax.split("|")):
        # 变异让代码编不过 ⇒ 测试根本没跑，这条"红"不证明任何断言。
        return "false_kill", ""
    named = next((line for line in out.splitlines() if "FAILED" in line), None)
    if runner in ("python", "bash"):
        # 门脚本自测面的点名方式各不相同，按能点名的优先：
        #   `FAIL <例名>`（module_budget / publish_graph / bash 冒烟脚本）、
        #   `SELF-TEST FAIL: <规则>`（hazard_gate）、
        #   裸 `assert` 抛出的 `AssertionError: <话>`（pr_hygiene）—— 那也是断言。
        for probe in (
            lambda: next((l for l in out.splitlines() if l.lstrip().startswith(("FAIL ", "FAIL:"))), None),
            lambda: next((l for l in out.splitlines() if "SELF-TEST FAIL" in l), None),
            lambda: next(
                (
                    "断言失败: {} ｜ 位置 {}".format(
                        l.split("AssertionError", 1)[-1].strip(": ").strip() or "(无消息)",
                        next(
                            (
                                f"{m.group(1).rsplit('/', 1)[-1].rsplit(chr(92), 1)[-1]}:{m.group(2)} in {m.group(3)}"
                                for m in reversed(
                                    [
                                        fr
                                        for fr in re.finditer(
                                            r'File "([^"]+)", line (\d+), in (\S+)', out
                                        )
                                    ]
                                )
                                if "mutation_check" not in m.group(1)
                            ),
                            "?",
                        ),
                    )
                    for l in out.splitlines()
                    if "AssertionError" in l
                ),
                None,
            ),
        ):
            if named is None:
                named = probe()
        if named is not None and "self-test:" in out:
            tally = next((l for l in out.splitlines() if "self-test:" in l), "")
            named = f"{named.strip()} ｜ {tally.strip()}"
    tests = sorted({m.group(1) for m in re.finditer(r"^---- (\S+) stdout ----", out, re.M)})
    if named is None and tests:
        named = " / ".join(tests) + " 断言失败"
    if named is None:
        # 没有断言痕迹，只有进程异常退出（Windows 上常见 0xC00000FD 栈溢出、
        # 0xC0000005 访问违例；Linux 上是 signal: 6/11）。这类"红"只证明
        # 去掉守卫会炸，不证明有断言钉住它 ⇒ 单列成 CRASH-KILL，不与断言混计。
        crash = rc < 0 or rc >= 0xC0000000 or bool(
            re.search(r"overflowed its stack|signal: \d+|exit code: 0xc00000", out)
        ) or (
            runner == "python"
            and "Traceback (most recent call last)" in out
            and "AssertionError" not in out
        )
        if crash:
            hint = next(
                (
                    line.strip()
                    for line in out.splitlines()
                    if "overflowed" in line or "exit code" in line or "signal:" in line
                ),
                f"rc={rc}",
            )
            return "crash", hint
        return "unnamed", ""
    return "caught", named.strip()


def main(pkgs: list[str], only: str = "", shard: tuple[int, int] | None = None,
         partition: int = 0, logs: str = "", files: list[str] | None = None,
         parallel: int = 0, gate_scope: bool = False) -> int:
    # Windows 控制台默认可能是 GBK；变异名里有中国字与 Ł，统一按 UTF-8 输出。
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if gate_scope:
        gaps = gate_scope_audit(MUTANTS)
        if gaps:
            print(f"门禁面判红（{len(gaps)} 处）：")
            for line in gaps:
                print("  " + line)
            print("修法：给这道门补一条变异（锚点 + 对应测试名），或把它从 workflow / "
                  "AGENTS.md 里的点名删掉；清单只许减少，不许为新欠账加行。")
            return 1
        print(f"OK 门禁面：{len(cited_gates())} 道 scripts 门、{len(cited_tools())} 道 tools 门"
              "都有变异条目或冻结在清单里")
        return 0
    if partition:
        return partition_audit(partition, pathlib.Path(logs) if logs else None)
    mutants = select(pkgs, files)
    # fail-closed（**逐目标**）：某个目标在登记表里 0 条时，"它绿了"没有任何含义。
    # 多个目标一起选中时更危险——别的目标有变异可杀，这个目标会被静默跳过
    # （2026-11-02 的 trit-immune 就是这样在 CI 报 14s 通过的）。
    # 唯一的松口是 EXEMPT：必须是"纯转发/无判决面"这种**可自证**的理由，自证一失效就判红。
    counts = {pkg: sum(1 for mutant in MUTANTS if mutant["pkg"] == pkg) for pkg in pkgs}
    uncovered = [pkg for pkg, n in counts.items() if n == 0]
    unexplained = [pkg for pkg in uncovered if pkg not in EXEMPT]
    stale = [pkg for pkg in uncovered if pkg in EXEMPT and has_own_logic(pkg)]
    if unexplained or stale:
        scope = ", ".join(unexplained or ["(全仓)"]) if unexplained else ", ".join(stale)
        print(f"NO MUTANTS REGISTERED：{scope} 在 MUTANTS 里是 0 条 ⇒ 判红。"
              "补登记（锚点 + 对应测试名），或确认它是纯转发后登记进 EXEMPT 并写理由。")
        for pkg in stale:
            print(f"EXEMPT 过期：{pkg} 已经有自己的 fn/impl 了，豁免不再成立 ⇒ 请补登记变异。")
        return 1
    for pkg in uncovered:
        print(f"EXEMPT（已自证无自有逻辑）: {pkg} —— {EXEMPT[pkg]}")
    # `--files` 是 CI 的改动面：选中的源码文件必须真的有条目，否则这个文件没被任何变异覆盖。
    # 只查 crates/<pkg>/src/** 且文件仍在 HEAD 上：tests/benches/examples 改动不要求变异，
    # EXEMPT 的 crate 不逼登记，删除型 PR 的已删文件也不该判红。
    if files:
        missing_src = unregistered_sources(files, MUTANTS, root=ROOT)
        if missing_src and not mutants:
            print("UNREGISTERED CHANGED FILES：改动的源码文件没有变异条目，选中 0 条 ⇒ 判红。")
            for name in missing_src:
                print(f"  {name}")
            print("补登记（锚点 + 对应测试名）；纯转发/无判决面的包先进 EXEMPT 并写理由。")
            return 1
        if missing_src:
            print("UNREGISTERED CHANGED FILES（仅提醒，不判红）：这些改动源码文件没有变异条目，本次不会跑到：")
            for name in missing_src:
                print(f"  {name}")
            print("同一批里有别的条目在跑，所以不判红；补登记后这些文件才会被覆盖。")
    if not mutants:
        if not pkgs:
            print("NO MUTANTS REGISTERED：（全仓）MUTANTS 是空的 ⇒ 判红。")
            return 1
        return 0
    if pkgs:
        selected = {pkg: 0 for pkg in pkgs}
        for mutant in mutants:
            selected[mutant["pkg"]] = selected.get(mutant["pkg"], 0) + 1
        detail = ", ".join(f"{pkg}={selected[pkg]}/{counts[pkg]}" for pkg in sorted(counts))
        print(f"只跑所选包（{detail}）：{len(mutants)} 个变异")
    if only:
        picked = [m for m in mutants if only in m["name"]]
        if not picked:
            print(f"NO MUTANTS MATCHED --only {only!r}：{len(mutants)} 条里一条都没选中 ⇒ 判红（打错字不等于跑过了）")
            return 1
        print(f"PARTIAL RUN --only {only!r}：{len(picked)}/{len(mutants)} 条 —— 这不是全量复跑，CI 仍按包跑全部")
        mutants = picked
    if parallel > 1:
        if shard is not None:
            print("--parallel 与 --shard 不能同时给：并行模式自己分片 ⇒ 用法错误")
            return 2
        if len(mutants) > 1:
            return run_parallel(mutants, min(parallel, len(mutants)), pkgs, only, files or [])
        print(f"PARALLEL {parallel}：只有 {len(mutants)} 条，退化成单跑")
    if shard is not None:
        i, n = shard
        picked = select_shard(mutants, i, n)
        print(f"SHARD {i}/{n}: {len(picked)}/{len(mutants)} 条 —— 这不是全量复跑；各片必须在**不同检出**里跑（同树有单实例锁与共享文件）")
        if not picked:
            print(f"SHARD {i}/{n}: 0 条（真空集：登记条目都落在别的片）⇒ 本片放行")
            return 0
        mutants = picked
    held, lock_note = acquire_lock()
    if not held:
        print(f"REFUSED：{lock_note}")
        return 1
    if lock_note:
        print(f"锁：{lock_note}")
    try:
        return _run(mutants)
    finally:
        release_lock()


def tally(
    total: int, survived: int, false_kills: int, crash_kills: int,
    timed_out: int, hang_kills: int, no_output: int, unnamed: int,
    lock_waits: int = 0,
) -> tuple[int, bool]:
    """抓住多少条，以及门该不该判红。

    `unnamed` = 进程 rc≠0 但既没有断言点名也没有崩溃签名：磁盘写满导致链接失败、
    cargo 不在 PATH、harness 自己报错都落这一格。它不证明任何断言钉住了什么 ⇒
    既不能计成抓住，也不能静默算过（原先就是把它计进 killed，于是环境一坏门反而"全绿"）。
    `lock_waits` 同理：等 target 目录锁等超时被杀的条目没有结论，既不算抓住也不算存活，
    但要判红（重跑一次就好，绝不能把"没跑起来"读成"绿"）。
    `crash` / `hang` 单列但维持不判红：崩溃至少证明把守卫去掉会炸，只是没有断言兜着；
    hang 是登记表声明的死循环，无断言可钉。
    """
    killed = (total - survived - false_kills - crash_kills
              - timed_out - hang_kills - no_output - unnamed - lock_waits)
    return killed, bool(survived or false_kills or timed_out or no_output or unnamed or lock_waits)


def baseline_problem(
    key: tuple[object, ...],
    pkg: str,
    filt: str,
    runner: str,
    targets: list[str],
    test_args: list[str] | None = None,
    features: list[str] | None = None,
) -> str | None:
    """基线自检：声明的**每个** target 都必须真跑到测试。

    `ran_any` 看的是整条输出，多个 target 一起跑时「一个 target 有测试」就会掩盖另一个
    target 0 个测试（`--lib` 1 条 + `--test wire` 0 条仍算绿）。这里按 target 分开跑基线：
    少编译一次的时间，换「声明的 target 真被测到」这条口径。返回人话错误，None = 放行。
    """
    specs = [[target] for target in targets] if len(targets) > 1 else [targets]
    for spec in specs:
        result = run_tests(pkg, filt, runner, targets=spec or None,
                           features=features, test_args=test_args)
        label = key if len(targets) <= 1 else f"{key} target={spec[0]}"
        if result.returncode == LOCK_WAIT_RC:
            return f"BASELINE LOCK-WAIT：{label}\n{result.stdout[-1200:]}"
        if result.returncode == TIMEOUT_RC:
            return f"BASELINE TIMEOUT：{label}\n{result.stdout[-1200:]}"
        if result.returncode != 0:
            return f"BASELINE RED: {label}\n{result.stdout[-2000:]}"
        if spec and not ran_any(result.stdout):
            return (
                f"BASELINE NO TESTS：{label}\n"
                "声明的 target 里 filter 没匹配到任何测试 ⇒ 判红（fail-closed，"
                "不能把“0 个测试”算成基线绿）。"
            )
    return None


def _run(mutants: list[dict]) -> int:
    problems = preflight(mutants, root=ROOT)
    if problems:
        print(f"PREFLIGHT FAILED（{len(problems)}/{len(mutants)} 条）:")
        for problem in problems:
            print(f"  {problem}")
        return 1

    baseline: dict[tuple[object, ...], bool] = {}
    timed_out: list[str] = []
    hang_kills: list[str] = []
    lock_waits: list[str] = []
    no_output: list[str] = []
    survived = 0
    false_kills: list[str] = []
    crash_kills: list[str] = []
    unnamed: list[str] = []
    originals: dict[pathlib.Path, bytes] = {}
    total = len(mutants)
    write_progress(0, total, "")
    for index, mutant in enumerate(mutants, start=1):
        pkg = mutant["pkg"]
        filt = mutant["filter"]
        runner = runner_of(mutant)
        targets = declared_targets(mutant)
        test_args = test_args_of(mutant)
        features = mutant.get("features") or []
        key = (pkg, filt, runner, tuple(targets),
               None if test_args is None else tuple(test_args), tuple(features))
        if key not in baseline:
            problem = baseline_problem(key, pkg, filt, runner, targets, test_args,
                                       features=features)
            if problem:
                print(problem)
                return 1
            baseline[key] = True

        path = ROOT / mutant["file"]
        original_bytes = path.read_bytes()
        # setdefault 不是赋值：同一文件被多条变异轮流改，记的必须是开工第一手那份原样。
        # 写成赋值时，只要有一轮恢复悄悄失败，下一轮就把残留当成"原样"，收尾复核必然自证通过。
        originals.setdefault(path, original_bytes)
        # 与 preflight 的 read_text 同口径（通用换行）：CRLF 工作树里锚点仍按 \n 匹配
        original = original_bytes.decode("utf-8").replace("\r\n", "\n")
        count = original.count(mutant["old"])
        if count != 1:
            print(f"BAD MUTANT {mutant['name']}: anchor 出现 {count} 次")
            return 1

        # newline="" 是硬要求：默认写回会把整篇 \n 翻成 \r\n（Windows），
        # bash/sh 见到 \r 直接语法错，结果被误判成"崩溃"而不是断言——本地与 CI 就分叉了。
        write_atomic(path, original.replace(mutant["old"], mutant["new"]).encode("utf-8"))
        # 声明了 hang_secs 的变异：拆掉终止守卫后测试永不返回，短超时即可判死循环
        hang = hang_secs_of(mutant)
        try:
            result = run_tests(pkg, filt, runner, timeout=hang, targets=targets,
                               features=features, test_args=test_args)
        finally:
            # 恢复按字节，保证工作树回到原样（换行风格也不许被门顺手改掉）
            write_atomic(path, original_bytes)
            assert path.read_bytes() == original_bytes, "恢复失败"
        write_progress(index, total, mutant["name"])

        if result.returncode == LOCK_WAIT_RC:
            lock_waits.append(mutant["name"])
            print(f"LOCK-WAIT {mutant['name']}  [等 target 目录锁超时：没有结论，不算抓住也不算存活]")
            continue
        if result.returncode == TIMEOUT_RC:
            if hang is not None:
                hang_kills.append(mutant["name"])
                print(f"HANG-KILL {mutant['name']}  [登记表声明的死循环 {hang:.0f}s：无断言可钉，不计入断言抓住]")
                continue
            timed_out.append(mutant["name"])
            print(f"TIMEOUT   {mutant['name']}  [没结论：不算抓住，也不算存活]")
            continue
        if result.returncode == 0:
            if targets and not ran_any(result.stdout):
                no_output.append(mutant["name"])
                print(f"NO-OUTPUT {mutant['name']}  [声明的 target 里 0 个测试：不算存活]")
                continue
            survived += 1
            print(f"SURVIVED  {mutant['name']}")
            continue
        out = result.stdout
        kind, detail = classify(out, result.returncode, runner)
        if kind == "inconclusive":
            no_output.append(mutant["name"])
            print(f"NO-OUTPUT {mutant['name']}  [没结论：{detail}]")
            continue
        if kind == "false_kill":
            false_kills.append(mutant["name"])
            print(f"FALSE-KILL {mutant['name']}  [{runner} 编译/语法红：测试没跑，不算锁]")
            continue
        if kind == "crash":
            crash_kills.append(mutant["name"])
            print(f"CRASH-KILL {mutant['name']}  [崩溃红 {hex(result.returncode & 0xFFFFFFFF)}：{detail[:100]}]")
            continue
        if kind == "unnamed":
            unnamed.append(mutant["name"])
            print(f"UNNAMED   {mutant['name']}  [既无断言也无崩溃签名，多半是环境/工具链坏了]")
            continue
        print(f"caught    {mutant['name']}  [{detail}]")

    killed, red = tally(
        len(mutants), survived, len(false_kills), len(crash_kills),
        len(timed_out), len(hang_kills), len(no_output), len(unnamed),
        len(lock_waits),
    )
    leftovers = restore_leftovers(originals)
    if leftovers:
        print(f"收尾自证：{len(originals)} 个被改过的文件里，{len(leftovers)} 个没回到开工原样：")
        for path in leftovers:
            print(f"  - {path}")
        print("  ⇒ 门判红：这一轮的读数是拿改过的源码跑出来的，别当结论用；"
              "先 `git checkout -- <上面这些路径>`（确认不是你自己的手活再动）再重跑。")
        red = True
    else:
        print(f"收尾自证：{len(originals)} 个被改过的文件全部回到开工原样")

    print(
        f"\n断言抓住 {killed}，死循环抓住 {len(hang_kills)}，崩溃抓住 {len(crash_kills)}，"
        f"编译红假杀 {len(false_kills)}，存活 {survived}，超时 {len(timed_out)}，"
        f"锁等待 {len(lock_waits)}，无输出 {len(no_output)}，未点名 {len(unnamed)}（共 {len(mutants)}）"
    )
    for name in timed_out:
        print(f"  TIMEOUT {name}")
    for name in lock_waits:
        print(f"  LOCK-WAIT {name}")
    for name in no_output:
        print(f"  NO-OUTPUT {name}")
    for name in false_kills:
        print(f"  FALSE-KILL {name}")
    if hang_kills:
        print("  HANG-KILL（登记表声明的必然死循环：拆掉守卫会转不停，没有断言能钉住）：")
        for name in hang_kills:
            print(f"    - {name}")
    if crash_kills:
        print("  CRASH-KILL（证明守卫移除会炸，但不是断言钉住）：")
        for name in crash_kills:
            print(f"    - {name}")
    if unnamed:
        print(f"  未点名（既无断言也无崩溃签名）: {', '.join(unnamed)}")
    if red:
        print("⇒ 门判红：假杀的条目要么改成语义变异（编得过、只改行为），要么删除；"
              "超时/无输出的条目要么等锁空闲重跑，要么抬 MUTANT_TIMEOUT_SECS 并写理由；"
              "锁等待的条目等 target 目录锁释放后重跑，或给并发实例独立的 CARGO_TARGET_DIR；"
              "未点名的条目要先把它跑红的原因查清（盘满 / cargo 缺失 / harness 自身报错）；"
              "确实只会死循环的条目在登记表里写 hang_secs 声明，别让它冒充抓住。")
        return 1
    return 0


def test_args_of(mutant: dict) -> list[str] | None:
    return _REGISTRY_MOD._test_args_of(mutant)


def set_override(name: str, value) -> None:
    """自测替换模块级可变量时同步到拆分后的子模块，确保所有读取方看到同一份。"""
    globals()[name] = value
    for module in (_REGISTRY_MOD, _RUNTIME_MOD):
        if hasattr(module, name):
            setattr(module, name, value)


def self_test() -> int:
    rc = _SELFTEST.run_selftest(sys.modules[__name__])
    assert rc in (0, 1), f"mutation_check self-test 返回异常码：{rc!r}"
    return rc


if __name__ == "__main__":
    if "--self-test" in sys.argv[1:]:
        sys.exit(self_test())
    sys.exit(main(*parse_args(sys.argv[1:])))
