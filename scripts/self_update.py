#!/usr/bin/env python3
"""一键更新：--check 预检 + 门读数（零写入）；--apply 先审后落 + 门红默认自动回滚。

用法：
  python scripts/self_update.py --check [--offline] [--base main] [--repo-root <路径>]
                        [--deps-report|--no-deps-report] [--allow-payload-build]
                        [--payload-build check|clippy|nextest] [--allow-ledger-drop]
                        [--align-preview] [--preview] [--no-lean]
  python scripts/self_update.py --apply [--offline] [--base main] [--keep-on-red]
                        [--allow-payload-cargo-config] [--refresh-ledgers]
                        [--deps-report|--no-deps-report] [--allow-payload-build]
                        [--payload-build check|clippy|nextest] [--allow-ledger-drop]
                        [--no-history] [--align-preview] [--no-lean]
  python scripts/self_update.py --self-test

口径（docs/engineering/AUTO-UPDATE.md §2/§4）：
  - 预检：非 detached HEAD；工作区干净（脏 ⇒ rc1，点名脏条目）；
  - fetch origin <base>（--offline 跳过）；fetch 失败 ⇒ rc1（看不见不等于没有）；
  - 分类：已最新 / 可快进 / 本地领先 / 分叉（分叉 ⇒ rc1，打印旧 SHA、新 SHA、分叉点）；
  - 门读数：只读门逐条跑（cargo fmt --check + 存在的 python 门），红 ⇒ rc1；
  - fmt 门逐包跑：根 workspace 的成员用 `cargo fmt -p <包>`，**workspace 之外的路径依赖**
    （被 `exclude` 的 `third_party/` 之类）用 `cargo fmt --manifest-path <清单>` —— 覆盖面与
    `cargo fmt --all` 一致（`--all` 会把它们一起格式化，而 `cargo metadata --no-deps` 的
    `packages` 里没有它们，`cargo fmt -p <非成员>` 直接报 not a member）；
  - 载荷 cargo 配置面：新树里被跟踪的 `.cargo/config{,.toml}` 与更新前逐字节不同 ⇒ 点名文件与
    「由载荷决定跑什么程序 / 从哪取源」的键并**拒绝落地**（`--allow-payload-cargo-config` 才落，
    落地回执记一行「未隔离」）；审副本时那份配置在跑任何门之前就被摘除，门永远读不到载荷的 cargo 配置；
  - 载荷台账面：三本棘轮台账（module_budget / test_surface / docs_hygiene）按 git 对象与更新前
    逐条比，**更松**（上限抬高 / 测试计数改小 / CHANGELOG 字节下限降低 / 盘符路径上限抬高）⇒
    点名并**拒绝落地**；台账被删、载荷新增而更新前没有、JSON 或形状读不懂 ⇒ 按最坏处理。
    这一面必须单独判：审副本时判定者的 `scripts/` 整份盖进副本，载荷自己的台账在副本里根本不存在。
  - 追加型台账面：`scripts/mutants/*.json`（按 `name`）与 `.agent/checks/registry.json`（按 `id`）
    逐条比，**条目被删而它覆盖的代码还在载荷里** ⇒ 点名并拒绝落地（`--allow-ledger-drop` 才落）；
    条目连同它覆盖的文件一起没了 ⇒ 合法删除，只报数；清单形状读不懂 ⇒ **只报数不拦**：
    改形状的载荷一旦被拦，判定者（更新前的树）永远学不到新形状，而脏树不能改判定者、
    改了又变成「本地领先」，那就把更新路径锁死了。
  - 载荷编译门（`--allow-payload-build`，默认关）：在隔离副本里跑
    `cargo check --workspace --all-targets [--locked]`，红 ⇒ 不落地。**这一步会执行载荷的
    build.rs**，正是「判定者不取载荷」要避免的，所以必须显式放行；副本里的载荷 cargo 配置先摘掉，
    超时按 `TRIT_BUILD_TIMEOUT_SECS`（默认 1800 秒）算没结论 = 红。
    `--payload-build check|clippy|nextest` 选档（`check` = 默认那档；`clippy` 带 `-D warnings`；
    `nextest` **会真跑载荷的测试代码**，执行面最大）—— 档位起不来也算红（没跑过不等于绿）。
  - 落地后 Lean 门（默认开；`--no-lean` 关，并记进更新台账）：负载触碰证明域才跑 ——
    清单是 `.github/lean-scope.txt`（与 CI 的 lean job 同一份，`scripts/lean_scope.py` 判）。
    落地（--apply 快进 + 依赖 fetch）之后在当前树跑 `lake build` + 存在的
    `scripts/lean_align.py` / `scripts/wsp_lean_align.py` / `scripts/native_lean_align.py`；红 ⇒ 走默认自动回滚。
    为什么放在落地后：对齐器要 `cargo run` 载荷代码，落地前跑就违反「判定者不取载荷」；
    落地后这棵树本来就是你的，跑的是本地验证，不是替载荷背书。没装 `lake` ⇒ 红（没跑过
    不等于绿），装 elan 或显式 `--no-lean`。`TRIT_LAKE_BIN` 可指定 lake（允许带参数），
    超时按 `TRIT_LEAN_TIMEOUT_SECS`（默认 1800 秒）算没结论 = 红。
    **未证明面**（`.github/lean-pending.txt`）被改时不跑证明（那里没有证明），但跑窄门：
    `scripts/wsp_lean_align.py` + 只建 `TritFormal.WspVectors`。不跑这份对齐，Rust 语义改了、
    Lean 向量没跟上，缺口清单就从「已知」变成「未知」。
  - 单实例锁（`--apply`）：仓库外的 `self-update-lock-<仓库哈希>.json`，`O_EXCL` 抢；别的会话还活着
    ⇒ rc1 不动任何东西；pid 已死 ⇒ 接管并点名；锁读不懂 / 别的机器写的 ⇒ 按最坏处理拒绝
    （判不出死活），回执给出路径让人手工清。`--check` 只报数不抢锁。
  - 更新台账（`--apply`，默认开；`--no-history` 关）：仓库外 append-only 的
    `self-update-history-<仓库哈希>.jsonl`，每次 `--apply` 两行（start / end：时间、分支、
    old→new、rc、HEAD、旗标、回执）。start 行写不进去 ⇒ 不落地（这次更新会没记录）；
    end 行写不进去只大声报（落地已发生，不为记账回滚）。
  - 对齐预演（`--align-preview`，读数不是门）：分叉时用 `git merge-tree --write-tree` 无副作用地
    算出 merge(本地, origin) 的结果树，在隔离副本里跑同一套门（判定者仍是当前树）。
    审的是**载荷＋你本地提交的混合树**，不是纯载荷；rc 不受影响（分叉照旧红）。
    合并树写进**仓库外的临时对象库**（`GIT_OBJECT_DIRECTORY` + alternates），仓库本身零写入；
    有冲突 ⇒ 不跑门（那棵树满是冲突标记）。
  - 回执编码：子进程输出先按 utf-8 严格解，解不动再按本机首选编码解；python 门另加
    `PYTHONIOENCODING=utf-8` —— 中文 Windows 上子进程默认按 cp936 写，判定者按 utf-8 解会出乱码。
  - 零写入自证：前后 `git status --porcelain` 逐字节一致，不一致 ⇒ rc1 大声报；
  - --apply 先审后落：新树先用 `git archive` 物化成仓库外的隔离副本，用**更新前的树里的
    门脚本**审它；红 ⇒ 主检出一动不动（载荷里的 scripts/*.py 从没被执行过）；绿 ⇒ 快进 +
    依赖 fetch，落地后任一步判红 ⇒ 默认 `git reset --hard <旧 SHA>` 自动回滚，除非
    --keep-on-red 或更新后又冒出别的改动（不回滚别人的手活）。
  - --refresh-ledgers（--apply，默认关）：落地后跑 module_budget.py --update 与
    test_surface.py --update 收紧棘轮台账；任一 rc≠0 ⇒ 先按路径收走**本命令自己写的**
    基线（半套基线不是「别人的手活」，不清走就轮不到自动回滚），再走默认回滚；
    --keep-on-red 则两边都不动，半套基线连现场一起留着查证。
    跑的是落地后树里的脚本——落地后当前树的 scripts 本来就是下一次更新的判定者，
    这只是把收紧台账从人手提前到落地那一刻；刷新出的基线改动只报告不提交。
  - --deps-report（--check/--apply，默认开；`--no-deps-report` 关）：Cargo.lock 在场且非 --offline
    时跑 cargo update --dry-run，报出会升哪些依赖；dry-run 不写锁，也不判红（报告不是门）。
    默认开是因为真仓量过：9.2 秒、零写入、72 条读数（A462）。

exit：0 预检与门全绿；1 预检/分叉/门红/零写入被破坏；2 用法错误。
"""

from __future__ import annotations

import fnmatch
import hashlib
import json
import locale
import os
import pathlib
import re
import shlex
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time
import zipfile

try:
    import tomllib
except ImportError:
    tomllib = None  # type: ignore[assignment]

from self_update_common import git, say
from self_update_policy import (BUILD_TIMEOUT_SECS, CARGO_CONFIG_NAMES, GATE_EXEMPT,
                               GATE_SCRIPTS, _decode, _is_cargo_config,
                               align_gate_surface, ancestor_cargo_configs,
                               cargo_config_keys, cargo_surface_note,
                               cargo_surface_lines, ci_gate_names, fmt_check, fmt_plan,
                               gates_for, isolate_cargo_config, new_cargo_config_surface,
                               precheck, run_cmd, run_gates, run_json,
                               tracked_cargo_configs)
from self_update_ledgers import (append_note, append_regressions, ledger_note,
                                ledger_regressions, _regress_caps, _regress_counts,
                                _regress_docs)
from self_update_build import (BUILD_LEVELS, LEAN_TIMEOUT_SECS, build_check, build_cmd,
                              build_target_dir, kill_tree, lake_command, lean_gate,
                              lean_scope_decision, run_timed, wsp_align_gate)
from self_update_refresh import (REFRESH_BASELINES, deps_report,
                                discard_own_baseline_writes, refresh_ledgers)
from self_update_runtime import (_apply, _host, _now, _pid_alive, acquire_lock,
                                align_preview, apply, audit_base, audit_root,
                                build_gate_on_payload, check, history_append, history_path,
                                lock_note, lock_path, merge_tree, mirror_scripts,
                                quarantine, read_lock, release_lock, repo_key, rollback,
                                stable_base, unquarantine)


def set_override(name: str, value: object) -> None:
    """测试夹具替换模块级可变量时，同步到所有拆分出去的 self_update 子模块。"""
    for mod_name, mod in list(sys.modules.items()):
        if mod_name in {"self_update", "self_update_common", "self_update_policy",
                        "self_update_ledgers", "self_update_build",
                        "self_update_refresh", "self_update_runtime"} or \
                mod_name.startswith("self_update_selftest"):
            if mod is not None and hasattr(mod, name):
                setattr(mod, name, value)
    globals()[name] = value


def main(argv: list[str]) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()

    def value(flag: str, default: str = "") -> str:
        return argv[argv.index(flag) + 1] if flag in argv and argv.index(flag) + 1 < len(argv) else default

    apply_mode = "--apply" in argv
    if not apply_mode and "--check" not in argv:
        say("用法：self_update.py --check|--apply [--offline] [--base main] "
            "[--keep-on-red] [--allow-payload-cargo-config] [--refresh-ledgers] "
            "[--deps-report|--no-deps-report] [--allow-payload-build] "
            "[--payload-build check|clippy|nextest] [--allow-ledger-drop] "
            "[--no-history] [--align-preview] [--preview] [--no-lean] [--repo-root <路径>]")
        return 2
    build_level = value("--payload-build", "check")
    if build_level not in BUILD_LEVELS:
        say(f"用法：--payload-build 要 {'/'.join(BUILD_LEVELS)} 之一（给了 {build_level!r}）")
        return 2
    if "--payload-build" in argv and apply_mode is False and "--allow-payload-build" not in argv:
        say("提示：--payload-build ⇒ 等同 --allow-payload-build + 指定档位")
    if apply_mode and "--keep-on-red" in argv:
        say("提示：--keep-on-red ⇒ 门红/落地后失败时保留新树，只打印回滚命令")
    if apply_mode and "--allow-payload-cargo-config" in argv:
        say("提示：--allow-payload-cargo-config ⇒ 载荷的 cargo 配置照落，回执记「未隔离」")
    if apply_mode and "--refresh-ledgers" in argv:
        say("提示：--refresh-ledgers ⇒ 落地后收紧 module_budget/test_surface 台账；"
            "刷新红按路径收走基线后默认回滚，基线改动只报告不提交")
    allow_build = "--allow-payload-build" in argv or "--payload-build" in argv
    if allow_build:
        say(f"提示：载荷编译门（{build_level} 档）⇒ 在隔离副本里跑 {' '.join(build_cmd(build_level, False, False))}；"
            + ("这一档会**真跑载荷的测试代码**，执行面最大" if build_level == "nextest"
               else "这一步会执行载荷的 build.rs（默认关就是这个原因）"))
    if "--allow-ledger-drop" in argv:
        say("提示：--allow-ledger-drop ⇒ 追加型清单（mutants / 检查登记）被删的条目照落，回执点名")
    if "--align-preview" in argv:
        say("提示：--align-preview ⇒ 分叉时预演 merge(本地, origin) 的门读数（读数不是门）")
    if "--preview" in argv:
        if apply_mode:
            say("用法：--preview 只用于 --check（落地前的预演；--apply 自己就会先审后落）")
            return 2
        say("提示：--preview ⇒ 快进前把新树物化到仓库外副本跑一遍门（仓库零写入；读数不是绿）")
    if apply_mode and "--no-history" in argv:
        say("提示：--no-history ⇒ 本次不写更新台账（仓库外的 append-only 记录）")
    lean_after = "--no-lean" not in argv
    if not lean_after:
        say("提示：--no-lean ⇒ 落地后不跑 Lean 门（lake build + 对齐）；没证明，不是绿")
    if "--deps-report" in argv and "--no-deps-report" in argv:
        say("用法：--deps-report 与 --no-deps-report 二选一")
        return 2
    if "--no-deps-report" in argv:
        say("提示：--no-deps-report ⇒ 本次不跑 cargo update --dry-run（默认是开的）")
    root = pathlib.Path(value("--repo-root")) if "--repo-root" in argv else pathlib.Path.cwd()
    if not (root / ".git").exists():
        rc, out = git(root, "rev-parse", "--show-toplevel")
        if rc != 0:
            say(f"FAIL 不在 git 仓库里：{root}")
            return 2
        root = pathlib.Path(out.strip())
    offline, base = "--offline" in argv, value("--base", "main")
    depsr = not ("--no-deps-report" in argv)
    allow_drop = "--allow-ledger-drop" in argv
    preview = "--align-preview" in argv
    if apply_mode:
        rc, lines = apply(root.resolve(), offline, base, "--keep-on-red" in argv,
                          "--allow-payload-cargo-config" in argv,
                          "--refresh-ledgers" in argv, depsr, allow_build, allow_drop,
                          build_level, "--no-history" not in argv, preview, lean_after)
    else:
        rc, lines = check(root.resolve(), offline, base, depsr, allow_build, allow_drop,
                          build_level, preview, lean_after, "--preview" in argv)
    for line in lines:
        say(line)
    return rc


def self_test() -> int:
    from self_update_selftest import run_selftest

    rc = run_selftest(globals())
    assert rc in (0, 1)
    return rc


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
