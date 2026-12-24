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

# 审面 = 判定者在被审树里真跑起来比对读数的门脚本；GATE_EXEMPT = CI 跑了但不进审面的，逐条给理由。
# 两边由 run_gates 里的「审面对齐 CI」兜住漂移，所以加门的顺序是固定的：
# **先把脚本写进判定者的名单，再往 .github/workflows 加那一步** —— 反过来的话更新会拒落。
# 进审面的硬条件：零参数就能跑、离线可跑、只读（判定者不写盘）、且在没有 .git 的隔离副本里也判得动。
GATE_SCRIPTS = ("module_budget.py", "test_surface.py", "docs_hygiene.py",
                "doc_pointers.py", "hazard_gate.py", "layers.py",
                "output_write_gate.py", "ai_vendor_scan.py", "tech_collide.py",
                "readme_crates.py", "publish_graph.py", "alloc_guard.py",
                "model_status.py", "claims_evidence.py", "secret_scan.py",
                "crypto_scan.py", "ci_integrity.py", "doc_gate.py",
                "stale_refs.py", "god_object_surface_nonrust.py", "wgsl_lean_align.py")
GATE_EXEMPT = {
    "semantics_drift.py": "CI 传 --bin target/release/trit 才有读数；审面零参数无法构建/运行",
    "mcp_smoke.py": "CI 先 cargo build 再真起 mcp 子进程才有读数；审面零参数既不能构建也不能起进程",
    # —— CI 只跑它的 `--self-test`（工具自测），它本身不是判定门 ⇒ 没有门读数可对齐 ——
    "autoflow.py": "CI 只跑 --self-test，工具自测不是判定门",
    "deps.py": "CI 只跑 --self-test，工具自测不是判定门",
    "dev.py": "CI 只跑 --self-test，工具自测不是判定门",
    "gitflow.py": "CI 只跑 --self-test，工具自测不是判定门",
    "green_audit.py": "CI 只跑 --self-test，且判它要 PR 号（审面只会零参数调用）",
    "merge_forensics.py": "CI 只跑 --self-test，工具自测不是判定门",
    "oops.py": "CI 只跑 --self-test，工具自测不是判定门",
    "release.py": "CI 只跑 --self-test；真跑会写 tag/CHANGELOG ⇒ 判定者不许写盘",
    "release_preflight.py": "CI 只跑 --self-test，工具自测不是判定门",
    "release_size.py": "CI 的 fast 层只跑 --self-test 与 validate（基线格式校验）；真体积门要构建产物路径，只在 release.yml 三平台 build 里有读数",
    "release_verify.py": "CI 在 guard 只跑 --self-test；真校验要 GitHub API / 发布资产目录（tag 签名与 SHA256SUMS），不在审面里",
    "snapshot.py": "CI 只跑 --self-test；真跑会建快照目录 ⇒ 判定者不许写盘",
    "sync_handoff_snapshot.py": "CI 只跑 --self-test，工具自测不是判定门",
    "vendor.py": "CI 只跑 --self-test；真跑会往仓里落 vendor/ ⇒ 判定者不许写盘",
    "worktree_guard.py": "CI 只跑 --self-test，工具自测不是判定门",
    "wt_target.py": "CI 只跑 --self-test，工具自测不是判定门",
    # —— 形状对不上审面：要么带参数，要么依赖仓外/机器上的东西 ——
    "mutation_check.py": "一条变异 = 一次全量自测，跑进审面会把更新拖成几小时；CI 自己有分片 job",
    "package_publishable.py": "真跑 `cargo package` 会产出 .crate（判定者写盘面）且单跑 80 秒，"
                              "而其余审面门在无 .git 的副本里合计 33 秒",
    "privacy_scan.py": "裸跑要 .git（`git ls-files` 取公开面），隔离副本没有 .git ⇒ 进审面必假红"
                       "（实测 rc1：privacy: 需要在 git 仓库里跑）",
    "ci_budget.py": "CI 那一步带 --offline/--repo 参数读远端用量清单，审面只会零参数调用",
    "ci_scope.py": "CI 按 diff 上下文带参数调用它，零参数形态不是那道判定门",
    "ratchet_guard.py": "CI 带 --base <sha> 参数调用（要 fetch-depth: 0 的 base 提交原文），"
                        "零参数形态只出用法 ⇒ 不进审面",
    "disk_guard.py": "判的是本机磁盘余量（CI 用 --json 取数），不是仓库里的数据",
    "flake_ledger.py": "要 `ledger` 子命令加远端 run 记录才能判，零参数形态只出帮助",
    "secret_wiring.py": "要 --repo/--offline 拉远端 secrets 清单，审面里没有网络",
    "agent_quality_gate.py": "要 --out 产物路径，且判的是 agent 行为面不是仓库内容",
    "lean_align.py": "零参数形态会 `cargo run -p trit-core --example lean_tables` ⇒ 等于在被审树里"
                     "**执行载荷代码**（判定者不取载荷），所以它进不了落地前的审面；"
                     "CI 里由 lean.yml 常驻 job 按 .github/lean-scope.txt 判作用域后跑，"
                     "落地后由 self_update 的「Lean 门」在同一棵树上补证（见 Lean 门口径）",
    "lean_axioms.py": "只读扫文本，但判据带**载荷自己的**棘轮基线"
                      "（scripts/lean_native_decide_baseline.json）：审副本里 scripts/ 会被判定者整份盖掉，"
                      "拿判定者基线判载荷，会把「抬基线 + 加 native_decide」这种合法改动误杀。"
                      "CI 每轮跑（lean.yml），落地后由 Lean 门在同一棵树上补证",
    "lean_proof_triple.py": "只读扫文本，但判据带**载荷自己的**历史豁免基线"
                            "（scripts/lean_proof_triple_baseline.json）：审副本里 scripts/ 会被判定者整份盖掉，"
                            "拿判定者基线判载荷，会把「新文件已补齐三件套但尚未进基线」的合法改动误杀。"
                            "CI 每轮跑 --self-test 与主检查（lean.yml），落地后由 Lean 门在同一棵树上补证",
    "proof_touch_guard.py": "依赖仓库 git 历史（base 快照）、触碰者身份与本地审计日志；零参数形态不是判定门。"
                             "CI 每轮跑 --self-test / --verify，PR 上用 FETCH_HEAD 跑主判定"
                             "（lean.yml / verus.yml / kani.yml 各跑本域），落地后由对应证明门在同一棵树上补证",
    "lean_choice_free.py": "要 `lake env lean` 对已编译的目标模块跑 #print axioms，"
                           "审面里既没有 Lean 工具链也不构建载荷；CI 在 lean.yml 的 Build Lean proofs 之后常驻跑",
    "lean_engine_matrix.py": "只读校验矩阵、文档同步与载荷自己的棘轮基线"
                             "（scripts/lean_engine_matrix_baseline.json）；审副本里 scripts/ 会被判定者整份盖掉，"
                             "拿判定者基线判载荷会误杀。CI 每轮跑 --self-test 与 --verify（lean.yml）",
    "wsp_lean_align.py": "同 lean_align.py：要先 cargo run 载荷的 lean_vectors 例子；"
                         "CI 与落地后 Lean 门按存在性调用，落地前不执行载荷代码",
    "wsp_trace_align.py": "同 wsp_lean_align.py：要先 cargo run 载荷的 lean_canonical_trace 例子；"
                          "CI 与落地后 Lean 门按存在性调用，落地前不执行载荷代码",
    "native_lean_align.py": "同 wsp_lean_align.py：要先 cargo run 载荷的 native_vectors 例子；"
                            "CI 与落地后 Lean 门按存在性调用，落地前不执行载荷代码",
    "lean_scope.py": "按 .github/lean-scope.txt 判作用域，是判据的输入面不是判定门；"
                     "零参数只打印读数，不产红绿",
    "verify.py": "verus 门，CI 带 --install/--json，要 verus 工具链且要编译载荷 ⇒ 判定者不取载荷",
    "verify_report_gate.py": "要一份报告路径（CI 里由 verify.py 现写后传参），零参数形态只出帮助；"
                             "判的是报告内容，不是仓库里的数据",
    "cert_manifest_gate.py": "零参数形态先 `cargo build -p trit-cli` 再跑真二进制，"
                             "等于在被审树里编译并执行载荷（判定者不取载荷）；"
                             "CI 里它是测试 job 的一步，生成物只落临时目录",
    "ir_align.py": "要 `cargo run` 与 `lake build/--run` 两侧都跑，等于在审面里编译并执行"
                   "两套载荷（判定者不取载荷）；CI 里它是 lean job 的一步，需要 Lean 工具链",
    "prove_align.py": "同 ir_align.py：先 `cargo run -p trit-cli -- prove` 现写证书，"
                      "再 `lake build/--run` 独立重算，两侧都在审面里编译并执行载荷"
                      "（判定者不取载荷）；CI 里它是 lean job 的一步，需要 Lean 工具链",
}
CARGO_CONFIG_NAMES = ("config", "config.toml")
_EXEC_PARTS = ("runner", "rustc-wrapper", "rustdoc-wrapper", "rustflags")
_REDIRECT_HEADS = ("source", "sources", "registries", "registry", "patch")
_RISKY_ENV = re.compile(r"^(RUSTC|CARGO_|LD_|DYLD_|PATH$)")
# 载荷编译门的墙钟上限：超时是「没结论」，按红处理（不是绿）。
BUILD_TIMEOUT_SECS = float(os.environ.get("TRIT_BUILD_TIMEOUT_SECS", "1800"))


def say(text: str) -> None:
    encoding = getattr(sys.stdout, "encoding", None) or "utf-8"
    try:
        print(text)
    except UnicodeEncodeError:
        print(text.encode(encoding, "replace").decode(encoding, "replace"))


def git(root: pathlib.Path, *args: str) -> tuple[int, str]:
    proc = subprocess.run(
        ["git", "-C", str(root), *args],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
    )
    return proc.returncode, proc.stdout.decode("utf-8", "replace")


def gates_for(payload: pathlib.Path, judge: pathlib.Path | None = None,
              ) -> tuple[list[tuple[str, list[str]]], list[str], list[str]]:
    """只读门清单：按存在性挑，空集要明说（真空集 ≠ 绿）。

    返回 `(可跑的门, 判不到的, 被拒的)`。payload = 被审的树（数据），judge = 判定者树。
    先审后落靠把两者分开：刚快进下来的 `scripts/*.py` 属于载荷，让载荷自己判自己等于
    「合并即在你机器上执行」。judge 缺省等于 payload（审当前检出，没有新载荷）。

    执行路径取 `payload/scripts/`：门脚本用 `__file__` 的父目录当仓库根，只有先把判定者的
    scripts/ 镜像进来（quarantine → mirror_scripts），才是「跑旧树的码、审新树的数据」。
    这里再逐字节比一次：镜像没做到（副本脚本 ≠ 判定者脚本）⇒ 判红并拒跑，绝不因为
    「忘了镜像」就静默退回成载荷自判。
    """
    judge = judge or payload
    gates: list[tuple[str, list[str]]] = []
    unjudged: list[str] = []
    tampered: list[str] = []
    if (payload / "Cargo.toml").is_file():
        gates.append(("cargo fmt --check", ["cargo", "fmt", "--all", "--", "--check"]))
    for script in GATE_SCRIPTS:
        src, dst = judge / "scripts" / script, payload / "scripts" / script
        if src.is_file():
            if judge != payload and not _same_bytes(src, dst):
                tampered.append(script)
            else:
                gates.append((script, [sys.executable, str(dst)]))
        elif dst.is_file():
            unjudged.append(script)
    return gates, unjudged, tampered


def _same_bytes(a: pathlib.Path, b: pathlib.Path) -> bool:
    try:
        return a.read_bytes() == b.read_bytes()
    except OSError:
        return False


def _is_cargo_config(rel: str) -> bool:
    parts = rel.replace("\\", "/").split("/")
    return len(parts) >= 2 and parts[-2] == ".cargo" and parts[-1] in CARGO_CONFIG_NAMES


def _leaves(node: object, prefix: str = ""):
    if isinstance(node, dict):
        for key, value in node.items():
            yield from _leaves(value, f"{prefix}.{key}" if prefix else str(key))
    else:
        yield prefix, node


def cargo_config_keys(text: str) -> list[str]:
    """一份 cargo 配置里「由载荷决定跑什么程序 / 从哪取源」的键；读不懂 ⇒ 按最坏处理。

    按路径**分段**匹配而不是只看叶子：`build.rustc-wrapper` 既可能是字符串也可能是
    `{ path = …, args = […] }`，`target.<三元组>.runner` 同理 —— 只看叶子会漏掉表形式。
    """
    if tomllib is None:
        return ["<没有 tomllib ⇒ 读不懂>"]
    try:
        data = tomllib.loads(text)
    except Exception as exc:
        return [f"<解析失败 {type(exc).__name__} ⇒ 按最坏处理>"]
    hits: set[str] = set()
    for key, value in _leaves(data):
        parts = key.split(".")
        low = [part.lower() for part in parts]
        for i, part in enumerate(low):
            if part in _EXEC_PARTS and (part != "rustflags"
                                        or "linker" in str(value).lower()):
                hits.add(".".join(parts[:i + 1]))
        head = low[0]
        if head in _REDIRECT_HEADS or head == "alias" or (
                head == "env" and len(parts) > 1 and _RISKY_ENV.match(parts[1].upper())):
            hits.add(".".join(parts[:2]))
        elif key.lower() == "net.git-fetch-with-cli":
            hits.add(key)
    return sorted(hits)


def tracked_cargo_configs(root: pathlib.Path, sha: str) -> dict[str, str]:
    """<sha> 里被跟踪的 cargo 配置：路径 → blob OID（OID 相等 = 内容逐字节相同）。"""
    rc, out = git(root, "ls-tree", "-r", "--name-only", sha)
    if rc != 0:
        return {}
    blobs = {}
    for rel in out.splitlines():
        if _is_cargo_config(rel):
            blobs[rel.replace("\\", "/")] = git(root, "rev-parse", f"{sha}:{rel}")[1].strip()
    return blobs


def new_cargo_config_surface(root: pathlib.Path, old: str,
                             new: str) -> list[tuple[str, list[str]]]:
    """载荷相对更新前**新增或改动**的 cargo 配置：`(路径, 危险键)`；键为空 = 只是带进来的。"""
    before, after = tracked_cargo_configs(root, old), tracked_cargo_configs(root, new)
    out: list[tuple[str, list[str]]] = []
    for rel, oid in sorted(after.items()):
        if before.get(rel) == oid:
            continue
        rc, text = git(root, "show", f"{new}:{rel}")
        out.append((rel, cargo_config_keys(text) if rc == 0 else ["<blob 读不到 ⇒ 按最坏处理>"]))
    return out


def cargo_surface_lines(items: list[tuple[str, list[str]]]) -> list[str]:
    return [f"载荷 cargo 配置：{rel}（键：{', '.join(keys)}）" if keys else
            f"载荷 cargo 配置：{rel}（这次带进来的，但没有执行/取源键）" for rel, keys in items]


def isolate_cargo_config(payload: pathlib.Path, lines: list[str]) -> list[str] | None:
    """跑门之前摘掉副本里的 cargo 配置；返回被摘掉的路径，摘不动 ⇒ None（调用方判红）。

    cargo 从 cwd 往上找 `.cargo/config{,.toml}`，门是以副本根为 cwd 跑的 ⇒ 根级那份一定会读到。
    载荷的嵌套 `.cargo/` 不会被这份 cwd 看到，但它们仍会随落地进到你自己的树里 —— 那部分由
    new_cargo_config_surface 在落地前判。
    """
    stripped: list[str] = []
    for dirpath, _, filenames in os.walk(payload):
        if pathlib.Path(dirpath).name != ".cargo":
            continue
        for name in filenames:
            if name not in CARGO_CONFIG_NAMES:
                continue
            f = pathlib.Path(dirpath) / name
            try:
                f.unlink()
            except OSError as exc:
                lines.append(f"FAIL 摘除 {f.relative_to(payload).as_posix()} 失败（{exc}）"
                             f"⇒ cargo 门不跑（宁可没审，不读载荷配置）")
                return None
            stripped.append(f.relative_to(payload).as_posix())
    if stripped:
        lines.append(f"副本隔离：摘掉载荷 cargo 配置 {len(stripped)} 个"
                     f"（{', '.join(sorted(stripped))}）⇒ 门读不到载荷指定的 wrapper/runner/源")
    return stripped


def precheck(root: pathlib.Path, offline: bool, base: str) -> tuple[int, list[str], dict]:
    """共享预检：返回 (rc, lines, state)；state 含 branch/old/new/status/relation。"""
    state = {"branch": "", "old": "", "new": "", "status": "", "relation": ""}
    rc_st, status = git(root, "status", "--porcelain")
    if rc_st != 0:
        return 1, [f"FAIL 读不了 git status（{status.strip()[:200]}）"], state
    state["status"] = status
    rc_sym, ref = git(root, "symbolic-ref", "-q", "HEAD")
    if rc_sym != 0:
        return 1, ["FAIL detached HEAD：更新只认分支（先 switch 回分支）"], state
    branch = ref.strip().removeprefix("refs/heads/")
    state["branch"] = branch
    if status.strip():
        dirty = status.strip().splitlines()
        return 1, [f"FAIL 脏工作区（{len(dirty)} 条）⇒ 拒绝更新，零改动："] + \
                  ["  " + line for line in dirty[:5]], state
    if not offline:
        rc_f, fout = git(root, "fetch", "origin", base)
        if rc_f != 0:
            return 1, [f"FAIL fetch origin {base} 失败（看不见不等于没有）：{fout.strip()[-200:]}"], state
    rc_o, old = git(root, "rev-parse", "HEAD")
    rc_n, new = git(root, "rev-parse", f"origin/{base}")
    if rc_o != 0 or rc_n != 0:
        return 1, [f"FAIL 读不到 HEAD 或 origin/{base}（--offline 且从没 fetch 过？）"], state
    old, new = old.strip(), new.strip()
    state["old"], state["new"] = old, new
    lines = [f"旧 SHA {old[:12]} → 新 SHA {new[:12]}（分支 {branch}）"]
    if old == new:
        state["relation"] = "latest"
        lines.append("已是最新（无需更新）")
    elif git(root, "merge-base", "--is-ancestor", old, new)[0] == 0:
        state["relation"] = "fast-forward"
        lines.append("可快进")
    elif git(root, "merge-base", "--is-ancestor", new, old)[0] == 0:
        state["relation"] = "ahead"
        lines.append("本地领先 origin（无需更新；推送走你自己的 PR 流程）")
    else:
        _, mb = git(root, "merge-base", old, new)
        state["relation"] = "diverged"
        return 1, lines + [f"FAIL 分叉（两边互不为祖先）⇒ 拒绝：分叉点 {mb.strip()[:12]}，"
                           "先自行 merge/rebase 对齐"], state
    return 0, lines, state


def _decode(data: bytes) -> str:
    """子进程输出：先按 utf-8 严格解，解不动再按本机首选编码解。

    中文 Windows 上 python 门默认按 cp936 写（stdout 是管道时更甚），只按 utf-8 解会出一行
    「OK CHANGELOG ��״��ã�」——判定用的是 rc 不受影响，但回执看着像坏了。
    """
    try:
        return data.decode("utf-8")
    except UnicodeDecodeError:
        return data.decode(locale.getpreferredencoding(False) or "utf-8", "replace")


def _gate_env() -> dict:
    """python 门另加 `PYTHONIOENCODING=utf-8`：让子进程直接按 utf-8 写，不靠解码回退。"""
    return {**os.environ, "PYTHONIOENCODING": "utf-8"}


def run_cmd(cmd: list[str], cwd: pathlib.Path, env: dict | None = None) -> tuple[int, str]:
    """跑一条外部命令；程序起不来也算红（没跑过不等于绿），但不炸栈。"""
    try:
        proc = subprocess.run(cmd, cwd=cwd, env=env, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT)
    except OSError as exc:
        return 127, f"未执行（起不来：{exc}）"
    return proc.returncode, _decode(proc.stdout).strip()


def run_json(cmd: list[str], cwd: pathlib.Path) -> tuple[int, str, str]:
    """跑一条输出 JSON 的命令，stderr 单独收：cargo 的 warning 混进合并流，JSON 就解不开了。"""
    try:
        proc = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    except OSError as exc:
        return 127, "", f"未执行（起不来：{exc}）"
    return proc.returncode, _decode(proc.stdout), _decode(proc.stderr).strip()


def fmt_plan(root: pathlib.Path) -> tuple[list[tuple[str, list[str]]], str]:
    """逐包 fmt 的调用计划：`(标签, 命令)` 列表 + 错误说明（空串 = 成）。

    覆盖面必须等于 `cargo fmt --all`：根 workspace 的成员逐包 `-p`；**workspace 之外的
    路径依赖**（被 `exclude` 的 `third_party/` 之类）逐包 `--manifest-path`。实测：`--all`
    会把那些包连同它们自己 workspace 里的全部成员（含从根不可达的）一起格式化，而
    `cargo metadata --no-deps` 的 `packages` 里只有根成员，`cargo fmt -p <非成员>` 直接报
    "not a member of the workspace" —— 只遍历根成员就是漏审（本地绿、CI 的
    `cargo fmt --all -- --check` 红）。
    枚举只读 `--no-deps` 的 metadata（不解析依赖 ⇒ 离线可用），沿 `dependencies[].path`
    逐层往外走；`dev` / `build` / 可选 / target 专属的 path 依赖都在里面。
    """
    plan: list[tuple[str, list[str]]] = []
    seen_manifest: set[str] = set()
    seen_ws: set[str] = set()
    seen_pkg: set[str] = set()
    queue: list[str | None] = [None]
    while queue:
        manifest = queue.pop(0)
        key = os.path.normcase(manifest) if manifest else ""
        if key in seen_manifest:
            continue
        seen_manifest.add(key)
        cmd = ["cargo", "metadata", "--no-deps", "--format-version", "1"]
        if manifest is not None:
            cmd += ["--manifest-path", manifest]
        rc, out, err = run_json(cmd, root)
        if rc != 0:
            tail = (err or out).splitlines()[-1][:160] if (err or out) else ""
            return [], f"cargo metadata 失败（{manifest or '仓库根'}）：{tail}"
        try:
            data = json.loads(out)
        except json.JSONDecodeError as exc:
            return [], f"cargo metadata 输出解不开（{exc}）"
        ws_root = os.path.normcase(str(data.get("workspace_root") or root))
        if ws_root in seen_ws:
            continue
        seen_ws.add(ws_root)
        packages = data.get("packages", [])
        if manifest is None and not packages:
            return [], "workspace 里没有包（空集不是绿）"
        for pkg in packages:
            name = str(pkg.get("name", ""))
            manifest_path = str(pkg.get("manifest_path", ""))
            pkg_key = os.path.normcase(manifest_path)
            if not name or not manifest_path or pkg_key in seen_pkg:
                continue
            seen_pkg.add(pkg_key)
            label = name if all(label != name for label, _ in plan) else \
                f"{name}@{pathlib.Path(manifest_path).parent.name}"
            if manifest is None:
                plan.append((label, ["cargo", "fmt", "-p", name, "--", "--check"]))
            else:
                plan.append((label, ["cargo", "fmt", "--manifest-path", manifest_path,
                                     "--", "--check"]))
            for dep in pkg.get("dependencies") or []:
                dep_path = dep.get("path")
                if dep_path:
                    dep_manifest = pathlib.Path(str(dep_path))
                    queue.append(str(dep_manifest if dep_manifest.suffix == ".toml"
                                      else dep_manifest / "Cargo.toml"))
    return plan, ""


def fmt_check(root: pathlib.Path) -> tuple[int, str]:
    """逐包跑 `cargo fmt --check`，返回 (rc, 末行读数)。

    为什么不是 `cargo fmt --all -- --check`：`--all` 会把所有包的文件拼进 cargo-fmt 的
    一次调用，在 Windows 的隔离副本里会撞 `os error 206（文件名或扩展名太长）`。实测同一棵
    树：`rustfmt` 单文件与 `cargo fmt -p <包>` 逐包都绿，`--all` 在长根下必红（A468）。
    逐包跑把每次调用的路径集合压小；覆盖面由 `fmt_plan` 补齐到与 `--all` 一致。
    """
    plan, err = fmt_plan(root)
    if err:
        return 1, err
    if not plan:
        return 1, "没有可 fmt 的包（空集不是绿）"
    names = [label for label, _ in plan]
    red: list[str] = []
    detail = ""
    for label, cmd in plan:
        rc_pkg, out_pkg = run_cmd(cmd, root)
        if rc_pkg != 0:
            red.append(label)
            if not detail:
                detail = out_pkg.splitlines()[-1][:120] if out_pkg else ""
    if red:
        return 1, f"{len(red)}/{len(names)} 个包红：{', '.join(red[:5])}；{detail}"
    return 0, f"{len(names)} 个包全绿"


WF_GATE_REF = re.compile(r"scripts/([a-z0-9_]+\.py)")


def ci_gate_names(root: pathlib.Path) -> tuple[set[str], str]:
    """读「CI 点名跑过哪些 `scripts/*.py`」：只吃非注释行。返回 (集合, 错误说明)，错误非空 ⇒ 调用方判红。

    有 `.github/workflows` 却一个引用都读不出，比「这仓没配门」更可能是解析坏了 ⇒ 报错误，
    空集不是绿。真的没有这个目录（夹具仓、别处的库副本）才交空集合 + 空错误，让调用方明说跳过。
    """
    wf = root / ".github" / "workflows"
    if not wf.is_dir():
        return set(), ""
    try:
        files = sorted(p for p in wf.iterdir() if p.suffix in (".yml", ".yaml"))
    except OSError as exc:
        return set(), f"读不到 .github/workflows（{exc}）"
    if not files:
        return set(), "有 .github/workflows 目录但里面没有 yml ⇒ 清单读不出"
    names: set[str] = set()
    for path in files:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError as exc:
            return set(), f"读不了 {path.name}（{exc}）"
        for ln in text.splitlines():
            if ln.strip().startswith("#"):
                continue
            names.update(WF_GATE_REF.findall(ln))
    if not names:
        return set(), "workflow 里（非注释行）一个 scripts/*.py 都没点名 ⇒ 清单是空的，不是绿"
    return names, ""


def align_gate_surface(root: pathlib.Path, lines: list[str]) -> bool:
    """审面 ↔ CI 对齐：CI 点名的门脚本要么真跑（GATE_SCRIPTS），要么在豁免名单里带理由。返回是否判红。

    拦的是「往 CI 加了一道门、判定者的审面却没跟着加」——那样更新会把这道门整个跳过还报绿。
    顺序因此固定：**先改判定者的名单，再往 workflow 加门**。豁免必须逐条写理由，空理由判红；
    名单里 CI 已不再点名的条目算陈旧，只报数不判红（拦了没人愿意清名单）。
    """
    names, err = ci_gate_names(root)
    if err:
        lines.append(f"门 审面对齐 CI: 红（{err}）")
        return True
    if not names:
        lines.append("门 审面对齐 CI: 跳过（这棵树没有 .github/workflows ⇒ 没得对齐；跳过，不是绿）")
        return False
    drift = sorted(names - set(GATE_SCRIPTS) - set(GATE_EXEMPT))
    hollow = sorted(n for n, why in GATE_EXEMPT.items() if n in names and not str(why).strip())
    if drift or hollow:
        if drift:
            lines.append(f"门 审面对齐 CI: 红（CI 点名 {len(names)} 个，其中 {len(drift)} 个既没进审面也没豁免："
                         + ", ".join(drift[:6]) + ("…" if len(drift) > 6 else "")
                         + "）⇒ 加进 GATE_SCRIPTS 或写进 GATE_EXEMPT 的理由，先改判定者再加 CI 的门")
        if hollow:
            lines.append("门 审面对齐 CI: 红（豁免没理由：" + ", ".join(hollow[:6]) + "）")
        return True
    stale = sorted(n for n in GATE_EXEMPT if n not in names)
    run = sorted(names & set(GATE_SCRIPTS))
    lines.append(f"门 审面对齐 CI: 绿（CI 点名 {len(names)} 个 scripts/*.py，审面真跑 {len(run)} 个，"
                 f"豁免 {len(names) - len(run)} 个）"
                 + (f"；豁免名单里 {len(stale)} 条 CI 已不再点名（陈旧，只报数）" if stale else ""))
    return False


def run_gates(payload: pathlib.Path, lines: list[str],
              judge: pathlib.Path | None = None) -> list[str]:
    """跑只读门并把读数追加到 lines；返回红项名字。判定者默认就是被审树。"""
    gates, unjudged, tampered = gates_for(payload, judge)
    red: list[str] = []
    if judge is not None and judge != payload:
        if isolate_cargo_config(payload, lines) is None:
            red.append("cargo 配置隔离")
            gates = [(name, cmd) for name, cmd in gates if cmd[0] != "cargo"]
    if not gates and not tampered:
        lines.append("门：无（没有 Cargo.toml / 门脚本）——空集，不是绿")
    for name in tampered:
        lines.append(f"门 {name}: 拒跑（副本里的脚本与判定者逐字节不一致 ⇒ 不执行载荷代码）")
        red.append(name)
    for name, cmd in gates:
        if name == "cargo fmt --check":
            rc, out = fmt_check(payload)
        else:
            rc, out = run_cmd(cmd, payload, env=_gate_env() if cmd[0] == sys.executable else None)
        tail = out.splitlines()[-1] if out else ""
        lines.append(f"门 {name}: {'绿' if rc == 0 else '红'}（rc={rc}）{tail[:120]}")
        if rc != 0:
            red.append(name)
    for name in unjudged:
        lines.append(f"门 {name}: 未审（脚本只在被审树里 ⇒ 判定者不取载荷，本次不执行）")
    if align_gate_surface(payload, lines):
        red.append("审面对齐 CI")
    return red


def cargo_surface_note(root: pathlib.Path, state: dict, lines: list[str],
                       apply_mode: bool) -> bool:
    """把载荷的 cargo 配置面写进回执；返回「有没有要拦的新增面」。只读 git 对象，不碰工作区。"""
    if state["relation"] != "fast-forward":
        return False
    items = new_cargo_config_surface(root, state["old"], state["new"])
    if not items:
        lines.append("载荷 cargo 配置：没有新增/改动的 .cargo/config*")
        return False
    lines += cargo_surface_lines(items)
    blocked = [rel for rel, keys in items if keys]
    if blocked:
        lines.append("这些键能让载荷决定 cargo 跑什么程序、从哪取源 ⇒ " +
                     ("拒绝落地" if apply_mode else
                      "--apply 会拒绝落地（除非 --allow-payload-cargo-config）"))
    return bool(blocked)


LEDGER_BASELINES = {
    "scripts/module_budget_baseline.json": "caps",
    "scripts/test_surface_baseline.json": "counts",
    "scripts/docs_hygiene_baseline.json": "docs",
}


def _is_int(value: object) -> bool:
    return isinstance(value, int) and not isinstance(value, bool)


def _blob_text(root: pathlib.Path, sha: str, rel: str) -> str | None:
    """读某个提交里的一个文件：对象不存在 ⇒ None；读不出来 ⇒ 空串（后面按读不懂处理）。"""
    if git(root, "cat-file", "-e", f"{sha}:{rel}")[0] != 0:
        return None
    rc, out = git(root, "show", f"{sha}:{rel}")
    return out if rc == 0 else ""


def _ledger_caps(data: dict) -> dict[str, int] | None:
    """module_budget 台账 → `{文件: 行数上限}`；形状不对 ⇒ None（读不懂 ≠ 没有）。"""
    for key in ("caps", "over_budget"):
        if key not in data:
            continue
        entries = data[key]
        if not isinstance(entries, list):
            return None
        caps: dict[str, int] = {}
        for entry in entries:
            if not isinstance(entry, dict) or not isinstance(entry.get("file"), str) \
                    or not _is_int(entry.get("lines")):
                return None
            caps[entry["file"]] = entry["lines"]
        return caps
    return None


def _ledger_counts(data: dict) -> dict[str, int] | None:
    """test_surface 台账 → `{单位: 测试条数}`；形状不对 ⇒ None。"""
    counts: dict[str, int] = {}
    for unit, count in data.items():
        if not _is_int(count):
            return None
        counts[str(unit)] = count
    return counts


def _ledger_docs(data: dict) -> tuple[int, dict[str, int]] | None:
    """docs_hygiene 台账 → `(CHANGELOG 字节下限, {文件: 盘符路径上限})`；形状不对 ⇒ None。"""
    floor, paths = data.get("changelog"), data.get("drive_paths")
    if not _is_int(floor) or not isinstance(paths, dict):
        return None
    ceilings: dict[str, int] = {}
    for rel, allowed in paths.items():
        if not _is_int(allowed):
            return None
        ceilings[str(rel)] = allowed
    return floor, ceilings


def _regress_caps(old: dict, new: dict) -> list[str]:
    """模块预算：行数上限抬高 / 预算线抬高 = 把「变胖」写成合法。"""
    old_caps, new_caps = _ledger_caps(old), _ledger_caps(new)
    if old_caps is None or new_caps is None:
        return ["module_budget 台账形状读不懂（要 {caps:[{file,lines}]}）⇒ 按最坏处理"]
    problems: list[str] = []
    old_limit, new_limit = old.get("limit"), new.get("limit")
    if _is_int(old_limit) != _is_int(new_limit):
        problems.append("module_budget 台账的 limit 一边有一边没有 ⇒ 形状变了，按最坏处理")
    elif _is_int(old_limit) and new_limit > old_limit:
        problems.append(f"module_budget 预算线抬高：{old_limit} → {new_limit}")
    for file in sorted(set(old_caps) & set(new_caps)):
        if new_caps[file] > old_caps[file]:
            problems.append(
                f"module_budget 行数上限抬高：{file} {old_caps[file]} → {new_caps[file]}")
    return problems


def _regress_counts(old: dict, new: dict) -> list[str]:
    """测试面：计数改小 = 删测试不再有人拦。"""
    old_counts, new_counts = _ledger_counts(old), _ledger_counts(new)
    if old_counts is None or new_counts is None:
        return ["test_surface 台账形状读不懂（要 {单位: 测试条数}）⇒ 按最坏处理"]
    return [f"test_surface 测试计数改小：{unit} {old_counts[unit]} → {new_counts[unit]}"
            for unit in sorted(set(old_counts) & set(new_counts))
            if new_counts[unit] < old_counts[unit]]


def _regress_docs(old: dict, new: dict) -> list[str]:
    """文档卫生：字节下限降低 / 盘符路径上限抬高（含载荷新增的键）= 门变瞎。"""
    old_doc, new_doc = _ledger_docs(old), _ledger_docs(new)
    if old_doc is None or new_doc is None:
        return ["docs_hygiene 台账形状读不懂（要 {changelog, drive_paths}）⇒ 按最坏处理"]
    (old_floor, old_paths), (new_floor, new_paths) = old_doc, new_doc
    problems: list[str] = []
    if new_floor < old_floor:
        problems.append(f"docs_hygiene CHANGELOG 字节下限降低：{old_floor} → {new_floor}")
    for rel in sorted(new_paths):
        if new_paths[rel] > old_paths.get(rel, 0):
            problems.append(f"docs_hygiene 盘符路径上限抬高：{rel} "
                            f"{old_paths.get(rel, 0)} → {new_paths[rel]}")
    return problems


_LEDGER_REGRESS = {"caps": _regress_caps, "counts": _regress_counts, "docs": _regress_docs}


def ledger_regressions(root: pathlib.Path, old: str, new: str) -> tuple[list[str], int]:
    """三本棘轮台账：更新前 vs 载荷，只点名「更松」的地方；返回 `(倒退清单, 比过的本数)`。

    只读 git 对象。审副本时判定者的 scripts/ 整份盖进副本，载荷自己的台账在副本里根本不存在
    —— 门读的是判定者的台账，载荷把上限抬高 / 计数改小在审的那一步完全隐形。
    台账被删、载荷新增、JSON 或形状读不懂 ⇒ 一律点名（"不知道有多少"不等于"没有"）。
    """
    problems: list[str] = []
    compared = 0
    for rel, kind in LEDGER_BASELINES.items():
        old_text, new_text = _blob_text(root, old, rel), _blob_text(root, new, rel)
        if old_text is None and new_text is None:
            continue
        compared += 1
        if old_text is None:
            problems.append(f"{rel}：更新前没有这本台账，载荷新增 ⇒ 按最坏处理")
            continue
        if new_text is None:
            problems.append(f"{rel}：载荷把这本台账删了 ⇒ 棘轮没了，按最坏处理")
            continue
        try:
            old_data, new_data = json.loads(old_text), json.loads(new_text)
        except json.JSONDecodeError as exc:
            problems.append(f"{rel}：JSON 读不懂（{exc}）⇒ 按最坏处理")
            continue
        if not isinstance(old_data, dict) or not isinstance(new_data, dict):
            problems.append(f"{rel}：顶层不是对象 ⇒ 按最坏处理")
            continue
        problems += _LEDGER_REGRESS[kind](old_data, new_data)
    return problems, compared


def ledger_note(root: pathlib.Path, state: dict, lines: list[str], apply_mode: bool) -> bool:
    """把载荷台账面的读数写进回执；返回「有没有要拦的倒退」。只读 git 对象，不碰工作区。"""
    if state["relation"] != "fast-forward":
        return False
    problems, compared = ledger_regressions(root, state["old"], state["new"])
    if not compared:
        lines.append("载荷台账：更新前后都没有棘轮台账（这棵树不跑这三本账）")
        return False
    if not problems:
        lines.append(f"载荷台账：{compared} 本棘轮台账逐条比过，没有比更新前更松")
        return False
    lines += [f"载荷台账倒退：{problem}" for problem in problems]
    lines.append("台账变松 = 把「不许变胖 / 不许删测试 / 不许新增盘符路径」写成合法，"
                 "下一次判定就瞎了 ⇒ " +
                 ("拒绝落地" if apply_mode else "--apply 会拒绝落地（没有放行旗标）"))
    return True


APPEND_LEDGERS = (
    # (路径前缀, 清单形状, 条目键, 判「这条还覆盖现存代码」用哪个字段)
    ("scripts/mutants/", "list", "name", "file"),
    (".agent/checks/registry.json", "checks", "id", "scope"),
)


def _tree_oids(root: pathlib.Path, sha: str) -> dict[str, str]:
    """<sha> 里全部被跟踪文件的 blob OID：路径 → OID（OID 相同 = 内容逐字节相同）。"""
    rc, out = git(root, "ls-tree", "-r", sha)
    if rc != 0:
        return {}
    oids: dict[str, str] = {}
    for line in out.splitlines():
        head, tab, path = line.partition("\t")
        parts = head.split()
        if tab and len(parts) == 3:
            oids[path.replace("\\", "/")] = parts[2]
    return oids


def _append_entries(text: str, shape: str, key: str) -> dict[str, dict] | None:
    """追加型清单 → `{条目键: 条目}`；形状读不懂 / 键重复 ⇒ None（读不懂 ≠ 没有）。"""
    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        return None
    if shape == "list":
        rows = data
    else:
        rows = data.get(shape) if isinstance(data, dict) else None
    if not isinstance(rows, list):
        return None
    out: dict[str, dict] = {}
    for row in rows:
        if not isinstance(row, dict) or not isinstance(row.get(key), str):
            return None
        if row[key] in out:
            return None
        out[row[key]] = row
    return out


def _still_covered(row: dict, field: str, new_paths: set[str]) -> bool | None:
    """这条登记在载荷里还覆盖不覆盖现存代码：True / False；判不出来 ⇒ None。"""
    if field == "file":
        target = row.get("file")
        if not isinstance(target, str) or not target:
            return None
        return target.replace("\\", "/") in new_paths
    scope = row.get("scope")
    if not isinstance(scope, list) or not scope or not all(isinstance(s, str) for s in scope):
        return None
    return any(fnmatch.fnmatch(path, pattern) for pattern in scope for path in new_paths)


def append_regressions(root: pathlib.Path, old: str, new: str) -> tuple[list[str], list[str], int]:
    """追加型清单（mutants / 检查登记）：条目被删 = 门少了覆盖面。返回 `(要拦的, 只报数的, 处数)`。

    删除本身是合法操作（合并门那边就按「一边删一边改」判冲突），所以只拦「它覆盖的代码还在载荷里」
    的被删条目；条目连同它覆盖的文件一起没了 ⇒ 只报数。已有条目被改写 ⇒ 只报数（方向判不出）。
    形状读不懂 ⇒ 只报数**不拦**：改形状的载荷一旦被拦，判定者（更新前的树）永远学不到新形状，
    而脏树不能改判定者、改了又变成「本地领先」—— 那就把更新路径锁死了。
    """
    old_oids, new_oids = _tree_oids(root, old), _tree_oids(root, new)
    if not old_oids or not new_oids:
        return ["清单读不到（git ls-tree 失败或空树）⇒ 这轮没有追加型台账读数（不是绿）"], [], 0
    problems: list[str] = []
    notes: list[str] = []
    compared = 0
    new_paths = set(new_oids)
    for prefix, shape, key, field in APPEND_LEDGERS:
        old_files = sorted(p for p in old_oids
                           if p.startswith(prefix) and p.endswith(".json"))
        compared += len(old_files)
        for path in old_files:
            if new_oids.get(path) == old_oids[path]:
                continue
            old_rows = _append_entries(_blob_text(root, old, path) or "", shape, key)
            if old_rows is None:
                notes.append(f"{path}：更新前的清单形状读不懂（要 {shape} + {key}）"
                             "⇒ 这轮没有这条读数（不是绿）")
                continue
            new_text = _blob_text(root, new, path)
            if new_text is None:
                new_rows: dict[str, dict] = {}
            else:
                parsed = _append_entries(new_text, shape, key)
                if parsed is None:
                    notes.append(f"{path}：载荷把清单形状改了（要 {shape} + {key}）"
                                 "⇒ 这轮没有这条读数（不是绿）")
                    continue
                new_rows = parsed
            changed = sorted(name for name in set(old_rows) & set(new_rows)
                             if old_rows[name] != new_rows[name])
            if changed:
                more = "…" if len(changed) > 3 else ""
                notes.append(f"{path}：载荷改写了 {len(changed)} 条已有条目"
                             f"（{', '.join(changed[:3])}{more}）⇒ 改写方向判不出，只报数")
            for name in sorted(set(old_rows) - set(new_rows)):
                covered = _still_covered(old_rows[name], field, new_paths)
                if covered is None:
                    problems.append(f"{path}：条目被删且判不出它还覆盖不覆盖现存代码：{name}"
                                    " ⇒ 按最坏处理")
                elif covered:
                    problems.append(f"{path}：条目被删而它覆盖的代码还在载荷里：{name}"
                                    " ⇒ 门少了这条覆盖面")
                else:
                    notes.append(f"{path}：条目连同它覆盖的代码一起没了（合法删除）：{name}")
    return problems, notes, compared


def append_note(root: pathlib.Path, state: dict, lines: list[str], apply_mode: bool,
                allow_drop: bool = False) -> bool:
    """把追加型台账面的读数写进回执；返回「有没有要拦的倒退」。只读 git 对象，不碰工作区。"""
    if state["relation"] != "fast-forward":
        return False
    problems, notes, compared = append_regressions(root, state["old"], state["new"])
    if not compared:
        lines.append("追加型台账：更新前后都没有 mutants 清单 / 检查登记（这棵树不跑这两样）")
        return False
    lines += [f"追加型台账：{note}" for note in notes]
    if not problems:
        lines.append(f"追加型台账：{compared} 处清单逐条比过，没有覆盖面被悄悄删掉")
        return False
    lines += [f"追加型台账倒退：{problem}" for problem in problems]
    if allow_drop:
        lines.append("--allow-ledger-drop ⇒ 放行：被删的条目照落，点名如上")
        return False
    lines.append("追加型清单少了覆盖面 = 下一次判定少查一条 ⇒ " +
                 ("拒绝落地" if apply_mode else
                  "--apply 会拒绝落地（除非 --allow-ledger-drop）"))
    return True


def ancestor_cargo_configs(root: pathlib.Path) -> list[str]:
    """副本的祖先目录里有没有 `.cargo/config{,.toml}`：那是本机环境不是载荷，但 cargo 读得到。"""
    found: list[str] = []
    cur = root.resolve().parent
    while True:
        for name in CARGO_CONFIG_NAMES:
            candidate = cur / ".cargo" / name
            if candidate.is_file():
                found.append(str(candidate))
        if cur.parent == cur:
            return found
        cur = cur.parent


def _tree_flags() -> dict:
    """让子进程自成一组/会话：超时时才能连它的整棵进程树一起收掉。"""
    if os.name == "nt":
        return {"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP}
    return {"start_new_session": True}


def kill_tree(proc: subprocess.Popen) -> None:
    """超时后收掉整棵进程树：`Popen.kill()` 只杀直接子进程，cargo 拉起的 rustc 会留在原地烧核。"""
    if os.name == "nt":
        subprocess.run(["taskkill", "/T", "/F", "/PID", str(proc.pid)],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        try:
            os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
        except (ProcessLookupError, PermissionError):
            pass
    proc.kill()


def build_target_dir(payload: pathlib.Path) -> tuple[pathlib.Path, bool]:
    """编译门的 target 目录：默认落在副本自己的暂存目录里，用完随副本一起删。

    为什么不用环境里的 `CARGO_TARGET_DIR`：这台机器上它是共享的（`E:\\cargo-target\\…`），
    同一台机器两个会话各跑一轮就会抢同一把 target 锁 —— cargo 只等不编，编译门静默挂到超时
    （变异门那边 2026-11-05 实测踩过）。要图快可以 `TRIT_BUILD_TARGET_DIR` 指一个共享目录，
    代价是可能等锁、也可能把载荷的产物写进你自己的 target。
    """
    shared = os.environ.get("TRIT_BUILD_TARGET_DIR", "").strip()
    if shared:
        return pathlib.Path(shared), True
    return payload.parent / "target", False


BUILD_LEVELS = ("check", "clippy", "nextest")


def build_cmd(level: str, has_lock: bool, offline: bool) -> list[str]:
    """编译门按档拼命令：`check`（默认）/ `clippy`（带 `-D warnings`）/ `nextest`（真跑测试）。

    档位越往后执行面越大：`nextest` 会**跑载荷的测试代码**（不只是编译），所以它只在
    `--payload-build nextest` 显式点名时才用。档位起不来（没装 cargo-nextest 之类）算红。
    """
    if level == "clippy":
        cmd = ["cargo", "clippy", "--workspace", "--all-targets"]
    elif level == "nextest":
        cmd = ["cargo", "nextest", "run", "--workspace"]
    else:
        cmd = ["cargo", "check", "--workspace", "--all-targets"]
    if has_lock:
        cmd.append("--locked")
    if offline:
        cmd.append("--offline")
    if level == "clippy":
        cmd += ["--", "-D", "warnings"]
    return cmd


def build_check(payload: pathlib.Path, lines: list[str], offline: bool,
                level: str = "check") -> tuple[int, str]:
    """载荷编译门（`--allow-payload-build` / `--payload-build <档>` 才跑）：隔离副本里编译。

    这一步会**执行载荷里的 build.rs**（以及它拉起的任何程序）—— 正是「判定者不取载荷」要避免的，
    所以默认关、必须显式放行。副本里的载荷 cargo 配置先摘掉（摘不动就不跑，按红处理）；
    `--locked` 只在载荷带 `Cargo.lock` 时加（没有锁硬加会直接报错）。
    """
    if isolate_cargo_config(payload, lines) is None:
        return 1, "载荷 cargo 配置摘不掉 ⇒ 编译门不跑（宁可没审）"
    if not (payload / "Cargo.toml").is_file():
        return 0, "没有 Cargo.toml ⇒ 这棵树不编译（跳过，不是红）"
    ambient = ancestor_cargo_configs(payload)
    if ambient:
        lines.append("编译门环境：副本祖先目录有 cargo 配置（本机环境，不是载荷；编译门读得到）："
                     + "；".join(ambient[:3]))
    target_dir, shared = build_target_dir(payload)
    lines.append(f"编译门 target：{target_dir}"
                 + ("（TRIT_BUILD_TARGET_DIR 指定 ⇒ 与别的会话共享，可能等锁）" if shared
                    else "（副本自己的暂存目录，不与本机别的构建抢锁）"))
    cmd = build_cmd(level, (payload / "Cargo.lock").is_file(), offline)
    lines.append(f"编译门档位：{level}（{' '.join(cmd)}）")
    env = {**os.environ, "CARGO_TARGET_DIR": str(target_dir)}
    try:
        proc = subprocess.Popen(cmd, cwd=payload, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, **_tree_flags())
    except OSError as exc:
        return 127, f"编译门起不来（{exc}）⇒ 没跑过不等于绿"
    try:
        out_bytes, _ = proc.communicate(timeout=BUILD_TIMEOUT_SECS)
    except subprocess.TimeoutExpired:
        kill_tree(proc)
        proc.communicate()
        return 1, (f"编译门超时（>{BUILD_TIMEOUT_SECS:.0f} 秒）⇒ 没结论，按红处理"
                   "（进程树已一起收掉）")
    out = _decode(out_bytes)
    if proc.returncode == 0:
        return 0, f"{' '.join(cmd)} 全绿"
    errors = [line.strip() for line in out.splitlines() if line.strip().startswith("error")]
    tail = "；".join(errors[:3]) if errors else (out.splitlines()[-1][:160] if out else "")
    return proc.returncode, f"载荷编译红（{' '.join(cmd[:2])}）：{tail}"


def build_gate_on_payload(root: pathlib.Path, state: dict, lines: list[str],
                          offline: bool, level: str = "check") -> list[str]:
    """`--check` 侧的编译门：把载荷物化成隔离副本再编（只读仓库，零写入自证不受影响）。"""
    q, err = quarantine(root, state["new"])
    if q is None:
        lines.append(f"FAIL 隔离副本建不起来（{err}）⇒ 编译门没跑，不算绿")
        return ["载荷编译"]
    rc, note = build_check(q, lines, offline, level)
    unquarantine(root, q)
    lines.append(f"门 载荷编译: {'绿' if rc == 0 else '红'}（rc={rc}）{note[:160]}")
    return [] if rc == 0 else ["载荷编译"]


LEAN_TIMEOUT_SECS = float(os.environ.get("TRIT_LEAN_TIMEOUT_SECS", "1800"))


def lean_scope_decision(root: pathlib.Path, state: dict) -> tuple[bool, bool, list[str]]:
    """判载荷（old..new）是否触碰证明域 / 未证明面；读不到清单/模块 ⇒ 按触碰处理。

    清单与解释器都取**判定者树**的：`scripts/lean_scope.py` + `.github/lean-scope.txt`，
    和 CI 的 lean job 是同一份。这条只是作用域判定，不执行载荷代码。

    返回 `(relevant, align, notes)`：`relevant` 是证明域，`align` 是未证明面
    （不跑证明，但落地后要跑 WSP 向量对齐）。读不到解释器 ⇒ 两个都按 true。
    """
    path = root / "scripts" / "lean_scope.py"
    if not path.is_file():
        return True, True, ["<scripts/lean_scope.py 读不到 ⇒ 按触碰证明域处理（读不到不等于没有）>"]
    saved_bytecode = sys.dont_write_bytecode
    sys.dont_write_bytecode = True  # 只读判定：落 __pycache__ 会把树弄脏（--check 承诺零写，落地后也要求工作区干净）
    try:
        import importlib.util

        spec = importlib.util.spec_from_file_location("_trit_lean_scope", path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)  # type: ignore[union-attr]
        verdict = module.decide(root, state.get("old", ""), state.get("new", "HEAD"))
    except Exception as exc:  # noqa: BLE001 —— 判不了就按最坏处理
        return True, True, [f"<lean_scope 判作用域失败（{type(exc).__name__}: {exc}）⇒ 按触碰处理>"]
    finally:
        sys.dont_write_bytecode = saved_bytecode
    note = f"Lean 作用域：{verdict.get('reason', '')}"
    hits = list(verdict.get("hits") or [])
    if hits:
        note += "（" + ", ".join(hits[:3]) + ("…" if len(hits) > 3 else "") + "）"
    align_hits = list(verdict.get("pending_hits") or [])
    if align_hits and not hits:
        note += "；未证明面：" + ", ".join(align_hits[:3]) + ("…" if len(align_hits) > 3 else "")
    return bool(verdict.get("relevant")), bool(verdict.get("align")), [note]


def lake_command() -> list[str]:
    """lake 命令：`TRIT_LAKE_BIN`（允许带参数，如 `python stub.py`）> PATH > elan 默认目录。"""
    override = os.environ.get("TRIT_LAKE_BIN", "").strip()
    if override:
        return shlex.split(override)
    found = shutil.which("lake")
    if found:
        return [found]
    home = pathlib.Path.home()
    for cand in (home / ".elan" / "bin" / "lake.exe", home / ".elan" / "bin" / "lake"):
        if cand.is_file():
            return [str(cand)]
    return []


def run_timed(cmd: list[str], cwd: pathlib.Path, timeout: float,
              env: dict | None = None) -> tuple[int, str, bool]:
    """跑子进程并按墙钟收尸；返回 (rc, 输出, 是否超时)。超时是「没结论」，由调用方按红处理。"""
    try:
        proc = subprocess.Popen(cmd, cwd=cwd, env=env, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT, **_tree_flags())
    except OSError as exc:
        return 127, f"起不来（{exc}）", False
    try:
        out_bytes, _ = proc.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        kill_tree(proc)
        proc.communicate()
        return 1, f"超时（>{timeout:.0f} 秒，进程树已收掉）", True
    return proc.returncode, _decode(out_bytes), False


def lean_gate(root: pathlib.Path, lines: list[str]) -> list[str]:
    """落地后的 Lean 门：`lake build` + 存在的对齐脚本；红项交给调用方回滚。

    放在落地后而不是审副本里，是因为两个对齐器都要 `cargo run` 载荷代码 —— 落地前跑就违反
    「判定者不取载荷」。落地后这棵树已经是你的，跑的是本地验证。
    没有 `lake` ⇒ 红：没跑过不等于绿；要跳过必须显式 `--no-lean`（记进更新台账）。
    """
    red: list[str] = []
    if not (root / "lean" / "lakefile.lean").is_file():
        lines.append("Lean 门：这棵树没有 lean/lakefile.lean ⇒ 跳过（跳过，不是绿）")
        return red
    lake = lake_command()
    if not lake:
        lines.append("FAIL Lean 门：找不到 lake（PATH 与 ~/.elan/bin 都没有）⇒ 没跑过不等于绿；"
                     "装 elan，或显式 --no-lean（会记进更新台账）")
        return ["Lean"]
    rc, out, timed_out = run_timed(lake + ["build"], root / "lean", LEAN_TIMEOUT_SECS, _gate_env())
    tail = out.strip().splitlines()[-1] if out.strip() else ""
    lines.append(f"门 Lean lake build: {'绿' if rc == 0 else '红'}（rc={rc}）"
                 + ("超时 ⇒ 没结论按红" if timed_out else tail[:120]))
    if rc != 0:
        red.append("Lean")
    for script in ("lean_axioms.py", "lean_align.py", "wsp_lean_align.py", "native_lean_align.py"):
        script_path = root / "scripts" / script
        if not script_path.is_file():
            continue
        rc, out, timed_out = run_timed([sys.executable, str(script_path)], root,
                                       LEAN_TIMEOUT_SECS, _gate_env())
        tail = out.strip().splitlines()[-1] if out.strip() else ""
        lines.append(f"门 Lean {script}: {'绿' if rc == 0 else '红'}（rc={rc}）"
                     + ("超时 ⇒ 没结论按红" if timed_out else tail[:120]))
        if rc != 0:
            red.append(script)
    return red


def wsp_align_gate(root: pathlib.Path, lines: list[str]) -> list[str]:
    """未证明面被改后的窄门：WSP 向量对齐 + 只建 `TritFormal.WspVectors`。

    为什么窄：这些路径还没有证明，跑全量 `lake build` 与真值表对齐等于拿别的证明冒充
    「这里验过了」。但「Rust 语义改了、Lean 向量没跟上」正是 `.github/lean-pending.txt`
    承诺要盯的漂移，所以对齐必须跑；没有 lake / 没有对齐器都按红算（没跑过不等于绿）。
    """
    red: list[str] = []
    script = root / "scripts" / "wsp_lean_align.py"
    if not script.is_file():
        lines.append("WSP 对齐：树里没有 scripts/wsp_lean_align.py ⇒ 跳过（跳过，不是绿）")
        return red
    lake = lake_command()
    if not lake:
        lines.append("FAIL WSP 对齐：找不到 lake（PATH 与 ~/.elan/bin 都没有）⇒ 没跑过不等于绿")
        return ["WSP 对齐"]
    rc, out, timed_out = run_timed([sys.executable, str(script)], root,
                                   LEAN_TIMEOUT_SECS, _gate_env())
    tail = out.strip().splitlines()[-1] if out.strip() else ""
    lines.append(f"门 WSP 向量对齐: {'绿' if rc == 0 else '红'}（rc={rc}）"
                 + ("超时 ⇒ 没结论按红" if timed_out else tail[:120]))
    if rc != 0:
        red.append("WSP 向量对齐")
    rc, out, timed_out = run_timed(lake + ["build", "TritFormal.WspVectors"], root / "lean",
                                   LEAN_TIMEOUT_SECS, _gate_env())
    tail = out.strip().splitlines()[-1] if out.strip() else ""
    lines.append(f"门 WspVectors 构建: {'绿' if rc == 0 else '红'}（rc={rc}）"
                 + ("超时 ⇒ 没结论按红" if timed_out else tail[:120]))
    if rc != 0:
        red.append("WspVectors")
    return red


LEDGER_REFRESH = ("module_budget.py", "test_surface.py")
REFRESH_BASELINES = ("scripts/module_budget_baseline.json", "scripts/test_surface_baseline.json")
_BUMP = re.compile(r"^(Updating|Downgrading|Adding|Removing)\s+\S+\s+v\d")


def refresh_ledgers(root: pathlib.Path, lines: list[str]) -> bool:
    """落地后收紧棘轮台账（--refresh-ledgers）：任一门 --update 判红 ⇒ False，交给调用方回滚。

    跑的是落地后树里的脚本——落地之后当前树的 scripts 本来就是下一次更新的判定者，
    这里只是把收紧台账从人手提前到落地那一刻。成功也只报告不提交：基线改动留在工作区
    等人审 diff，本命令永远不提交。
    """
    for script in LEDGER_REFRESH:
        path = root / "scripts" / script
        if not path.is_file():
            lines.append(f"台账刷新：跳过 {script}（落地树里没有这个门）")
            continue
        rc, out = run_cmd([sys.executable, str(path), "--update"], root, env=_gate_env())
        tail = out.splitlines()[-1] if out else ""
        lines.append(f"台账刷新 {script} --update: {'绿' if rc == 0 else '红'}（rc={rc}）{tail[:120]}")
        if rc != 0:
            return False
    return True


def discard_own_baseline_writes(root: pathlib.Path) -> None:
    """刷新半途判红时收走本命令写的基线（按路径限定，别的改动一个不碰）。

    不收走就轮不到自动回滚：rollback 的脏守卫把这半套基线当成「别人的手活」拒绝回滚，
    留下一个滚不回去的脏树。跟踪过的用 checkout 恢复；没跟踪过（本轮新冒出来的）
    checkout 摸不着，直接删——两头都还是「本命令自己写的」。
    """
    rels = [rel for rel in REFRESH_BASELINES if (root / rel).is_file()]
    if not rels:
        return
    tracked = set(git(root, "ls-files", "--", *rels)[1].split())
    checkout = [rel for rel in rels if rel in tracked]
    if checkout:
        git(root, "checkout", "--", *checkout)
    for rel in rels:
        if rel not in tracked:
            (root / rel).unlink()


def deps_report(root: pathlib.Path, lines: list[str], offline: bool) -> None:
    """cargo update 的只报数面（--deps-report）：dry-run 不写 Cargo.lock，也不判红。

    报告不是门——cargo 起不来、离线、没有锁，都只是「这轮没有依赖读数」，不影响 rc；
    「会升什么」的升级决定仍然归人。
    """
    if offline:
        lines.append("依赖报告：--offline 跳过")
        return
    if not (root / "Cargo.lock").is_file():
        lines.append("依赖报告：没有 Cargo.lock，跳过")
        return
    rc, out = run_cmd(["cargo", "update", "--dry-run"], root)
    if rc != 0:
        lines.append(f"依赖报告：cargo update --dry-run rc={rc}（没有读数，不是门红）")
        return
    bumps = [line.strip() for line in out.splitlines() if _BUMP.match(line.strip())]
    if bumps:
        lines.append(f"依赖报告：dry-run 报 {len(bumps)} 条变更（不落锁）：")
        lines += [f"  {b}" for b in bumps[:8]]
        if len(bumps) > 8:
            lines.append(f"  …还有 {len(bumps) - 8} 条")
    else:
        lines.append("依赖报告：dry-run 无可升条目")


def check(root: pathlib.Path, offline: bool, base: str,
          deps_report_flag: bool = False, allow_build: bool = False,
          allow_drop: bool = False, build_level: str = "check",
          align_preview_flag: bool = False, lean_after: bool = True,
          preview_payload: bool = False) -> tuple[int, list[str]]:
    rc, lines, state = precheck(root, offline, base)
    if rc != 0:
        if align_preview_flag and state.get("relation") == "diverged":
            align_preview(root, state, lines, allow_build, build_level, offline)
        return rc, lines
    lock_note(root, lines)
    cargo_surface_note(root, state, lines, apply_mode=False)
    ledger_note(root, state, lines, apply_mode=False)
    append_note(root, state, lines, apply_mode=False, allow_drop=allow_drop)
    if lean_after and state.get("relation") == "fast-forward":
        relevant, align, scope_lines = lean_scope_decision(root, state)
        lines += scope_lines
        if relevant:
            lines.append("Lean 门：载荷触碰证明域 ⇒ --apply 落地后会跑 lake build + 对齐；"
                         "--check 不证明新树（落地前不执行载荷代码）")
        elif align:
            lines.append("WSP 对齐：载荷触碰未证明面 ⇒ --apply 落地后会跑 WSP 向量对齐 + "
                         "建 WspVectors；--check 不执行载荷代码（对齐不是绿）")
    if deps_report_flag:
        deps_report(root, lines, offline)
    red = run_gates(root, lines)
    if preview_payload and not red:
        if state.get("relation") == "fast-forward":
            q, err = quarantine(root, state["new"])
            if q is None:
                return 1, lines + [f"FAIL 预览：隔离副本建不起来（{err}）⇒ 新树没审过"]
            lines.append(f"预览：用当前判定者脚本审 {state['new'][:12]}（仓库外副本，仓库零写入）")
            red_preview = run_gates(q, lines, judge=root)
            unquarantine(root, q)
            if red_preview:
                return 1, lines + [f"FAIL 预览红：这次更新落地会被拒（门：{', '.join(red_preview)}）"]
            lines.append("预览绿：新树过得了当前这套门（Lean 门与编译门仍只在落地后跑）")
        else:
            lines.append("预览：本次没有可快进的新树 ⇒ 没得预览（不是绿）")
    if allow_build and state["relation"] == "fast-forward" and not red:
        red += build_gate_on_payload(root, state, lines, offline, build_level)
    _, after = git(root, "status", "--porcelain")
    if after != state["status"]:
        return 1, lines + ["FAIL 零写入被破坏：status 前后不一致（本命令不许写任何文件）"]
    lines.append("零写入自证：status 前后逐字节一致")
    if red:
        return 1, lines + [f"FAIL 门红：{', '.join(red)}"]
    return 0, lines


def mirror_scripts(judge: pathlib.Path, payload: pathlib.Path) -> str:
    """把判定者树里的 scripts/ 盖进被审副本；返回错误说明（空串 = 成）。

    门脚本的仓库根由 `__file__` 上推，所以只有镜像后才是「跑旧树的码、审新树的数据」。
    载荷新增的脚本不会被删（仍会被 hazard 类门看到），但载荷改过的门脚本与基线一律作废 ——
    作废后是否真被拒跑由 gates_for 逐字节核对，不靠这里的乐观假设。
    """
    src = judge / "scripts"
    if not src.is_dir():
        return ""
    try:
        shutil.copytree(src, payload / "scripts", dirs_exist_ok=True,
                        ignore=shutil.ignore_patterns("__pycache__"))
    except OSError as exc:
        return f"门脚本镜像失败（{exc}）"
    return ""


def audit_base() -> pathlib.Path | None:
    """隔离区 / 锁 / 更新台账的**稳定**落点：`TRIT_AUDIT_ROOT` 可覆盖，Windows 上默认 `<系统盘>:\\trit-audit`。"""
    override = os.environ.get("TRIT_AUDIT_ROOT", "").strip()
    if override:
        return pathlib.Path(override)
    if os.name == "nt":
        return pathlib.Path(os.environ.get("SystemDrive", "C:") + "\\trit-audit")
    return None


def audit_root() -> pathlib.Path:
    """隔离副本的落点：Windows 上优先短根，`TRIT_AUDIT_ROOT` 可覆盖。

    为什么不是 `tempfile.mkdtemp()` 了事：`%TEMP%` 常是
    `C:\\Users\\<长用户名>\\AppData\\Local\\Temp`——副本根再套 `quarantine/` 与
    `crates/<crate>/tests/...` 之后就能撞上 Windows 的 260 字符上限，`cargo fmt --check`
    报 `os error 206（文件名或扩展名太长）`。那是路径红，不是代码红：同一棵树在
    `D:\\KF\\trit-wspace-wt` 下跑同样的命令是绿的（2026-12-03 A462 实测）。
    所以副本根固定成 `<系统盘>:\\trit-audit`，前缀只留 `su-`；建不出来才回落到 temp。
    """
    base = audit_base()
    if base is not None:
        try:
            base.mkdir(parents=True, exist_ok=True)
            return pathlib.Path(tempfile.mkdtemp(prefix="su-", dir=str(base)))
        except OSError:
            pass
    return pathlib.Path(tempfile.mkdtemp(prefix="trit-self-update-"))


def stable_base() -> pathlib.Path:
    """锁与更新台账的落点：与隔离副本同一个根，但**不**是每次新建的 `su-*` 子目录。"""
    return audit_base() or (pathlib.Path(tempfile.gettempdir()) / "trit-audit")


def repo_key(root: pathlib.Path) -> str:
    """按仓库绝对路径取哈希：不同仓库的锁/台账互不干扰。"""
    return hashlib.sha1(str(root.resolve()).encode("utf-8", "replace")).hexdigest()[:12]


def _now() -> str:
    return time.strftime("%Y-%m-%dT%H:%M:%S%z")


def _host() -> str:
    return socket.gethostname()


def _pid_alive(pid: int) -> bool:
    """pid 还在不在：Windows 用 OpenProcess，其它平台用 signal 0。"""
    if pid <= 0:
        return False
    if os.name == "nt":
        import ctypes
        handle = ctypes.windll.kernel32.OpenProcess(0x1000, False, pid)
        if not handle:
            return False
        ctypes.windll.kernel32.CloseHandle(handle)
        return True
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def lock_path(root: pathlib.Path) -> pathlib.Path:
    return stable_base() / f"self-update-lock-{repo_key(root)}.json"


def read_lock(path: pathlib.Path) -> tuple[dict | None, str]:
    """读锁文件：读不出来 / 不是 JSON / 形状不对 ⇒ (None, 原因)。判不出死活就按最坏处理。"""
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as exc:
        return None, f"读不出来（{exc}）"
    try:
        data = json.loads(text)
    except ValueError as exc:
        return None, f"不是 JSON（{exc}）"
    if not isinstance(data, dict) or not _is_int(data.get("pid")):
        return None, "形状不对（要 {pid:整数, host, branch, started, token}）"
    return data, ""


def acquire_lock(root: pathlib.Path, lines: list[str]) -> tuple[pathlib.Path | None, str, str]:
    """`--apply` 的单实例锁：`O_EXCL` 抢；别人活着 ⇒ 拒绝；pid 已死 ⇒ 接管并点名。

    返回 `(锁路径, token, 错误说明)`；读不懂 / 别的机器写的 ⇒ 判不出死活，按最坏处理拒绝
    （回执给路径，让人手工清）。
    """
    path = lock_path(root)
    token = os.urandom(8).hex()
    for _ in range(2):
        try:
            path.parent.mkdir(parents=True, exist_ok=True)
            fd = os.open(path, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
        except FileExistsError:
            data, err = read_lock(path)
            if data is None:
                return None, "", (f"锁文件读不懂（{err}）⇒ 判不出有没有别的会话在更新，按最坏处理拒绝；"
                                  f"确认没有就删掉 {path}")
            if data.get("host") != _host():
                return None, "", (f"锁是别的机器写的（host={data.get('host')}）⇒ 判不出死活，拒绝；"
                                  f"确认后删掉 {path}")
            if _pid_alive(int(data["pid"])):
                return None, "", (f"另一个会话正在更新（pid={data['pid']} 分支={data.get('branch', '?')} "
                                  f"起于 {data.get('started', '?')}）⇒ 等它结束；"
                                  f"确认它已经死了就删掉 {path}")
            lines.append(f"接管：旧锁 pid={data['pid']} 已不在了（残留锁）⇒ 重新抢锁")
            try:
                path.unlink()
            except OSError as exc:
                return None, "", f"残留锁删不掉（{exc}）⇒ 拒绝：{path}"
            continue
        except OSError as exc:
            return None, "", f"锁文件建不出来（{exc}）⇒ 判不出有没有别的会话在更新，拒绝：{path}"
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump({"pid": os.getpid(), "host": _host(), "branch": _branch(root),
                       "started": _now(), "token": token}, fh, ensure_ascii=False)
        return path, token, ""
    return None, "", f"抢锁重试后仍拿不到：{path}"


def release_lock(path: pathlib.Path | None, token: str, lines: list[str]) -> None:
    """只删自己那把锁：token 对不上说明被接管了，别人的锁不许动。"""
    if path is None:
        return
    data, err = read_lock(path)
    if data is None or data.get("token") != token:
        lines.append(f"锁没删（{err or 'token 对不上：锁已被接管'}）：{path}")
        return
    try:
        path.unlink()
    except OSError as exc:
        lines.append(f"锁删不掉（{exc}）：{path}")


def lock_note(root: pathlib.Path, lines: list[str]) -> None:
    """`--check` 侧只报数：别的会话在更新时，本轮读数可能与它交错（不抢锁、不判红）。"""
    path = lock_path(root)
    if not path.exists():
        return
    data, err = read_lock(path)
    if data is None:
        lines.append(f"读数：单实例锁读不懂（{err}）⇒ 判不出有没有别的会话在更新：{path}")
        return
    alive = data.get("host") == _host() and _pid_alive(int(data["pid"]))
    lines.append("读数：另一个会话正在更新（pid=%s 分支=%s）⇒ 本轮读数可能与它交错"
                 % (data["pid"], data.get("branch", "?")) if alive else
                 "读数：残留的单实例锁（pid=%s 已不在）⇒ 下次 --apply 会接管：%s"
                 % (data["pid"], path))


def history_path(root: pathlib.Path) -> pathlib.Path:
    return stable_base() / f"self-update-history-{repo_key(root)}.jsonl"


def history_append(path: pathlib.Path, record: dict) -> str:
    """追加一行（append-only）；写不进去 ⇒ 返回原因（空串 = 成）。"""
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        with path.open("a", encoding="utf-8") as fh:
            fh.write(json.dumps(record, ensure_ascii=False) + "\n")
    except OSError as exc:
        return f"更新台账写不进去（{exc}）：{path}"
    return ""


def _branch(root: pathlib.Path) -> str:
    return git(root, "rev-parse", "--abbrev-ref", "HEAD")[1].strip()


def _objects_env(root: pathlib.Path, objects: pathlib.Path) -> dict | None:
    """让 git 把新对象写进仓库外的 `objects`，读还是走仓库自己的对象库（alternates）。

    `git merge-tree --write-tree` 默认会把合并树写进**本仓库**的 `.git/objects`（实测
    count-objects 36 → 37）—— 那是 `--check` 声称的「零写入」之外的一笔写入。导到仓库外
    之后仓库对象库一个字节都不多（实测 25 → 25），副本物化时带上同一份 env 照样读得到。
    """
    rc, common = git(root, "rev-parse", "--git-common-dir")
    if rc != 0:
        return None
    repo_objects = (root / common.strip()).resolve() / "objects"
    if not repo_objects.is_dir():
        return None
    return {**os.environ, "GIT_OBJECT_DIRECTORY": str(objects),
            "GIT_ALTERNATE_OBJECT_DIRECTORIES": str(repo_objects)}


def merge_tree(root: pathlib.Path, old: str, new: str,
               objects: pathlib.Path | None = None) -> tuple[str, str]:
    """无副作用地算 merge(old, new) 的结果树：`git merge-tree --write-tree`（git ≥ 2.38）。

    有冲突时 git 仍会写出一棵带冲突标记的树并 rc=1 —— 那棵树**不能**拿去跑门（满树冲突标记），
    所以调用方按 rc 分家：rc=0 ⇒ 干净合并树；否则 ⇒ 报冲突/算不出来，不跑门。
    `objects` 给了就把新树写进那个仓库外目录（见 `_objects_env`），仓库本身保持零写入。
    """
    env = _objects_env(root, objects) if objects is not None else None
    proc = subprocess.run(["git", "-C", str(root), "merge-tree", "--write-tree", old, new],
                          stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)
    out, err = _decode(proc.stdout).strip(), _decode(proc.stderr).strip()
    if proc.returncode == 0 and out:
        return out.splitlines()[0].strip(), ""
    return "", (out or err)[-300:]


def align_preview(root: pathlib.Path, state: dict, lines: list[str], allow_build: bool,
                  level: str, offline: bool) -> None:
    """分叉时的对齐预演（读数不是门）：审 merge(本地, origin) 的结果树，判定者仍是当前树。

    合并树写进仓库外的临时对象库 ⇒ 仓库零写入（不碰工作区 / 索引 / refs / 对象库）；
    副本物化带同一份 env 才读得到那棵树，用完连对象库一起收走。
    """
    staging = audit_root()
    objects = staging / "objects"
    try:
        objects.mkdir(parents=True, exist_ok=True)
        env = _objects_env(root, objects)
        if env is None:
            lines.append("对齐预演：仓库外的临时对象库建不起来（读不到仓库对象库）⇒ 不跑门（没结论）")
            return
        tree, err = merge_tree(root, state["old"], state["new"], objects)
        if not tree:
            lines.append(f"对齐预演：合并结果算不出来或有冲突（{err}）⇒ 不跑门（没结论）")
            return
        lines.append("对齐预演：审的是 merge(本地, origin) 的结果树 —— 载荷＋你本地的提交，"
                     "不是纯载荷；判定者仍是当前树的 scripts/；读数不是门，rc 不受影响")
        q, qerr = quarantine(root, tree, env)
        if q is None:
            lines.append(f"对齐预演：隔离副本建不起来（{qerr}）⇒ 没结论")
            return
        red = run_gates(q, lines, judge=root)
        if allow_build and not red:
            rc_b, note_b = build_check(q, lines, offline, level)
            lines.append(f"门 载荷编译: {'绿' if rc_b == 0 else '红'}（rc={rc_b}）{note_b[:160]}")
            if rc_b != 0:
                red.append("载荷编译")
        unquarantine(root, q)
        lines.append("对齐预演结论：合并后" + ("门全绿" if not red else f"会红：{', '.join(red)}"))
    finally:
        shutil.rmtree(staging, ignore_errors=True)


def quarantine(root: pathlib.Path, sha: str,
               env: dict | None = None) -> tuple[pathlib.Path | None, str]:
    """把新树物化成仓库外的临时隔离副本：门在这里跑，落地前主检出一动不动。

    用 `git archive` 而不是 `git worktree`：worktree 会往主检出的 `.git/worktrees/` 里登记
    一条记录（还要 `--detach` 绕开分支锁，进程被打断就留残桩要 prune），而且落在仓库内的副本
    会被 `os.walk(ROOT)` 类的门当成自己的内容扫进去，报出与载荷无关的假红。archive 对仓库
    只读、什么都不留。
    代价：副本里没有 `.git`，且 export-ignore 的路径不会出现 —— 于是「靠 git 元数据判定」的
    门在这里会失真。本仓六个门都只读文件（os.walk/rglob），暂不触发；将来接入这类门时，
    这条口径必须重估。
    """
    staging = audit_root()
    zip_path = staging / "payload.zip"
    proc = subprocess.run(["git", "-C", str(root), "archive", "--format=zip", "-o",
                           str(zip_path), sha],
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
    if proc.returncode != 0:
        shutil.rmtree(staging, ignore_errors=True)
        return None, _decode(proc.stdout).strip()[-200:]
    path = staging / "quarantine"
    try:
        path.mkdir()
        with zipfile.ZipFile(zip_path) as zf:
            zf.extractall(path)
    except (OSError, zipfile.BadZipFile) as exc:
        shutil.rmtree(staging, ignore_errors=True)
        return None, f"载荷解不出来（{exc}）"
    err = mirror_scripts(root, path)
    if err:
        unquarantine(root, path)
        return None, err
    return path, ""


def unquarantine(root: pathlib.Path, path: pathlib.Path | None) -> None:
    if path is None:
        return
    shutil.rmtree(path.parent, ignore_errors=True)


def rollback(root: pathlib.Path, old: str, lines: list[str], keep_on_red: bool) -> None:
    """红 ⇒ 回到更新前；但更新后又冒出别的改动时不回滚（那可能不是这条命令带来的手活）。"""
    if keep_on_red:
        lines.append(f"--keep-on-red ⇒ 保留现场；要看旧状态用 git reset --hard {old}")
        return
    dirty = git(root, "status", "--porcelain")[1].strip()
    if dirty:
        lines.append(f"拒绝自动回滚：现在有 {len(dirty.splitlines())} 条改动，不回滚别人的手活；"
                     f"确认后用 git reset --hard {old}")
        return
    rc, out = git(root, "reset", "--hard", old)
    if rc == 0:
        lines.append(f"已自动回滚到 {old[:12]}")
    else:
        lines.append(f"FAIL 自动回滚失败（{out.strip()[-120:]}）：git reset --hard {old}")


def _apply(root: pathlib.Path, offline: bool, base: str, keep_on_red: bool,
           allow_payload_cargo_config: bool, refresh_ledgers_flag: bool,
           deps_report_flag: bool, allow_build: bool, allow_drop: bool,
           build_level: str, align_preview_flag: bool, lean_after: bool,
           ctx: dict) -> tuple[int, list[str]]:
    """落地本体：先审后落 —— 隔离副本里用更新前的门脚本审新树，绿了才快进 + 依赖 fetch。"""
    rc, lines, state = precheck(root, offline, base)
    ctx["relation"], ctx["old"], ctx["new"] = (state.get("relation", ""), state.get("old", ""),
                                               state.get("new", ""))
    if rc != 0:
        if align_preview_flag and state.get("relation") == "diverged":
            align_preview(root, state, lines, allow_build, build_level, offline)
        return rc, lines
    if state["relation"] != "fast-forward":
        red = run_gates(root, lines)
        if red:
            return 1, lines + [f"FAIL 门红：{', '.join(red)}"]
        return 0, lines
    if cargo_surface_note(root, state, lines, apply_mode=True):
        if not allow_payload_cargo_config:
            return 1, lines + [f"FAIL 载荷 cargo 配置带执行/取源面 ⇒ 未落地，"
                               f"主检出仍在 {state['old'][:12]}"]
        lines.append("--allow-payload-cargo-config ⇒ 未隔离：这份配置随落地生效，"
                     "后续 cargo build/run/test 会按载荷指定的程序跑")
    if ledger_note(root, state, lines, apply_mode=True):
        return 1, lines + [f"FAIL 载荷台账比更新前更松 ⇒ 未落地，主检出仍在 {state['old'][:12]}"]
    if append_note(root, state, lines, apply_mode=True, allow_drop=allow_drop):
        return 1, lines + [f"FAIL 追加型清单少了覆盖面 ⇒ 未落地，主检出仍在 {state['old'][:12]}"]
    q, err = quarantine(root, state["new"])
    if q is None:
        return 1, lines + [f"FAIL 隔离副本建不起来（{err}）⇒ 不落地：没审过不等于绿"]
    lines.append(f"先审后落：在隔离副本里用更新前的门脚本审 {state['new'][:12]}")
    red = run_gates(q, lines, judge=root)
    if not red and allow_build:
        rc_build, note_build = build_check(q, lines, offline, build_level)
        lines.append(f"门 载荷编译: {'绿' if rc_build == 0 else '红'}（rc={rc_build}）{note_build[:160]}")
        if rc_build != 0:
            red.append("载荷编译")
    unquarantine(root, q)
    if red:
        return 1, lines + [f"FAIL 门红：{', '.join(red)}（未落地，主检出仍在 {state['old'][:12]}）"]
    merge_rc, merge_out = git(root, "merge", "--ff-only", f"origin/{base}")
    if merge_rc != 0:
        return 1, lines + [f"FAIL 快进失败（{merge_out.strip()[-200:]}）；未改动"]
    lines.append(f"已快进到 {state['new'][:12]}")
    landed = git(root, "rev-parse", "HEAD")[1].strip()
    if landed != state["new"]:
        lines.append(f"FAIL 落地内容与刚审过的副本不一致（HEAD {landed[:12]}）")
        rollback(root, state["old"], lines, keep_on_red)
        return 1, lines
    if not offline and (root / "Cargo.lock").is_file():
        rc_fetch, out = run_cmd(["cargo", "fetch", "--locked"], root)
        tail = out.splitlines()[-1] if out else ""
        lines.append(f"cargo fetch --locked: rc={rc_fetch} {tail[:120]}")
        if rc_fetch != 0:
            lines.append("FAIL 依赖 fetch 失败")
            rollback(root, state["old"], lines, keep_on_red)
            return 1, lines
    if lean_after:
        relevant, align, scope_lines = lean_scope_decision(root, state)
        lines += scope_lines
        if relevant:
            red_lean = lean_gate(root, lines)
            if red_lean:
                lines.append(f"FAIL Lean 门红：{', '.join(red_lean)}（落地后验证不成立）")
                rollback(root, state["old"], lines, keep_on_red)
                return 1, lines
        elif align:
            red_wsp = wsp_align_gate(root, lines)
            if red_wsp:
                lines.append(f"FAIL WSP 对齐门红：{', '.join(red_wsp)}（落地后验证不成立）")
                rollback(root, state["old"], lines, keep_on_red)
                return 1, lines
        else:
            lines.append("Lean 门：本次载荷未触碰证明域 ⇒ 不跑（跳过，不是绿）")
    else:
        lines.append("Lean 门：--no-lean ⇒ 不跑（没证明，不是绿；已记入更新台账）")
    if refresh_ledgers_flag:
        if not refresh_ledgers(root, lines):
            lines.append("FAIL 台账刷新判红（--update 拒收 ⇒ 先把断言补回来，台账不许倒退）")
            if keep_on_red:
                lines.append("--keep-on-red ⇒ 半套基线保留现场，便于查哪个门、拒在哪条")
            else:
                discard_own_baseline_writes(root)
                rollback(root, state["old"], lines, keep_on_red)
            return 1, lines
        changed = git(root, "status", "--porcelain", "--", *REFRESH_BASELINES)[1].strip()
        if changed:
            lines.append(f"台账已刷新：{len(changed.splitlines())} 个基线改动留在工作区，"
                         "等审后提交（本命令不提交）")
    if deps_report_flag:
        deps_report(root, lines, offline)
    dirty = git(root, "status", "--porcelain")[1].strip()
    if dirty:
        lines.append(f"工作区出现 {len(dirty.splitlines())} 条改动（依赖/台账/工件）；本命令不自动提交")
    lines.append(f"回滚（如需）：git reset --hard {state['old']}")
    return 0, lines


def apply(root: pathlib.Path, offline: bool, base: str, keep_on_red: bool = False,
          allow_payload_cargo_config: bool = False, refresh_ledgers_flag: bool = False,
          deps_report_flag: bool = False, allow_build: bool = False,
          allow_drop: bool = False, build_level: str = "check",
          history: bool = True, align_preview_flag: bool = False,
          lean_after: bool = True) -> tuple[int, list[str]]:
    """`--apply` 的外壳：单实例锁 + 更新台账（start/end 两行）包住先审后落。

    锁抢不到 ⇒ 什么都不动；台账 start 行写不进去 ⇒ 不落地（这次更新会没记录，要落就加
    `--no-history`）；end 行写不进去只大声报 —— 落地已经发生，不为记账回滚。
    """
    flags = [name for name, on in (
        ("--offline", offline), ("--keep-on-red", keep_on_red),
        ("--allow-payload-cargo-config", allow_payload_cargo_config),
        ("--refresh-ledgers", refresh_ledgers_flag),
        ("--no-deps-report", not deps_report_flag),
        ("--allow-payload-build", allow_build), (f"--payload-build {build_level}",
                                                 allow_build and build_level != "check"),
        ("--allow-ledger-drop", allow_drop), ("--no-history", not history),
        ("--align-preview", align_preview_flag), ("--no-lean", not lean_after)) if on]
    pre: list[str] = []
    lock, token, err = acquire_lock(root, pre)
    if lock is None:
        return 1, [f"FAIL 单实例锁抢不到：{err}"] + pre
    hist = history_path(root) if history else None
    if hist is not None:
        start_err = history_append(hist, {"phase": "start", "ts": _now(), "repo": str(root),
                                          "branch": _branch(root), "flags": flags})
        if start_err:
            release_lock(lock, token, [])
            return 1, [f"FAIL {start_err} ⇒ 不落地（这次更新会没记录；不需要记录就加 --no-history）"]
    ctx: dict = {}
    rc, lines = _apply(root, offline, base, keep_on_red, allow_payload_cargo_config,
                       refresh_ledgers_flag, deps_report_flag, allow_build, allow_drop,
                       build_level, align_preview_flag, lean_after, ctx)
    lines = pre + lines
    if hist is not None:
        end_err = history_append(hist, {
            "phase": "end", "ts": _now(), "rc": rc, "relation": ctx.get("relation", ""),
            "old": ctx.get("old", ""), "new": ctx.get("new", ""),
            "head": git(root, "rev-parse", "HEAD")[1].strip(),
            "lines": [line[:400] for line in lines[:60]]})
        lines.append(f"更新台账：{hist}（追加 start/end 两行）" if not end_err
                     else f"FAIL {end_err}（落地已发生，收尾行没写进去 ⇒ 这次更新没被完整记录）")
    release_lock(lock, token, lines)
    return rc, lines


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
    import io
    import tempfile

    total, failures = 0, []

    def check_at(name: str, actual, expected) -> None:
        nonlocal total
        total += 1
        if actual != expected:
            failures.append(name)
            say(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    def run_main(args: list[str]) -> tuple[int, str]:
        buf = io.StringIO()
        saved = sys.stdout
        sys.stdout = buf
        try:
            rc = main(args)
        finally:
            sys.stdout = saved
        return rc, buf.getvalue()

    def sh(root: pathlib.Path, *args: str) -> None:
        proc = subprocess.run(["git", "-C", str(root), *args],
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if proc.returncode != 0:
            raise RuntimeError(f"git {' '.join(args)}: {proc.stdout.decode('utf-8', 'replace')}")

    def mk_repo(path: pathlib.Path) -> None:
        path.mkdir(parents=True, exist_ok=True)
        sh(path, "init", "-q")
        sh(path, "checkout", "-q", "-b", "main")
        sh(path, "config", "user.email", "t@t")
        sh(path, "config", "user.name", "t")
        (path / "README.md").write_text("base\n", encoding="utf-8")
        sh(path, "add", "README.md")
        sh(path, "commit", "-q", "-m", "base")

    def with_remote(path: pathlib.Path, remote: pathlib.Path) -> None:
        remote.mkdir(parents=True, exist_ok=True)
        sh(remote, "init", "-q", "--bare")
        sh(path, "remote", "add", "origin", str(remote))
        sh(path, "push", "-q", "-u", "origin", "main")

    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        os.environ["TRIT_AUDIT_ROOT"] = str(tmp / "audit")
        ws, remote = tmp / "ws", tmp / "remote.git"
        mk_repo(ws)
        with_remote(ws, remote)
        before = git(ws, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws)])
        check_at("干净且最新 ⇒ 绿", rc, 0)
        check_at("check() 直连：干净最新 ⇒ rc0", check(ws, True, "main")[0], 0)
        check_at("最新明说", "已是最新" in out, True)
        check_at("无门空集明说（不是绿）", "门：无" in out, True)
        check_at("零写入自证在输出里", "零写入自证" in out, True)
        check_at("干净树 status 前后一致", git(ws, "status", "--porcelain")[1], before)

        (ws / "dirty.txt").write_text("x", encoding="utf-8")
        dirty_before = git(ws, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws)])
        check_at("脏树 ⇒ 红", rc, 1)
        check_at("脏条目点名", ("脏工作区" in out, "dirty.txt" in out), (True, True))
        check_at("脏树零改动（逐字节）", git(ws, "status", "--porcelain")[1], dirty_before)
        (ws / "dirty.txt").unlink()

        clone2 = tmp / "clone2"
        sh(tmp, "clone", "-q", str(remote), str(clone2))
        sh(clone2, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone2, "config", "user.email", "t@t")
        sh(clone2, "config", "user.name", "t")
        (clone2 / "next.txt").write_text("next\n", encoding="utf-8")
        sh(clone2, "add", "next.txt")
        sh(clone2, "commit", "-q", "-m", "next")
        sh(clone2, "push", "-q", "origin", "main")
        rc, out = run_main(["--check", "--repo-root", str(ws)])
        check_at("落后可快进 ⇒ 绿并明说", (rc, "可快进" in out), (0, True))

        # --preview：快进前把新树物化到仓库外副本跑门（仓库零写入）。判据用真 test_surface：
        # 载荷加一个没登记的 script/foo.py ⇒ 新树红；当前树（没有 foo.py）仍绿。
        ws_prev, remote_prev = tmp / "ws_prev", tmp / "remote_prev.git"
        mk_repo(ws_prev)
        (ws_prev / "scripts").mkdir()
        for name in ("test_surface.py", "rust_lex.py"):
            shutil.copy2(pathlib.Path(__file__).resolve().parents[1] / "scripts" / name, ws_prev / "scripts" / name)
        (ws_prev / "scripts" / "test_surface_baseline.json").write_text(
            '{"script/test_surface.py": 1, "script/rust_lex.py": 0}\n', encoding="utf-8")
        sh(ws_prev, "add", "-A")
        sh(ws_prev, "commit", "-q", "-m", "gate")
        with_remote(ws_prev, remote_prev)
        clone_prev = tmp / "clone_prev"
        sh(tmp, "clone", "-q", str(remote_prev), str(clone_prev))
        sh(clone_prev, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone_prev, "config", "user.email", "t@t")
        sh(clone_prev, "config", "user.name", "t")
        (clone_prev / "scripts" / "foo.py").write_text("def test_foo():\n    assert 1 == 1\n",
                                                       encoding="utf-8")
        sh(clone_prev, "add", "-A")
        sh(clone_prev, "commit", "-q", "-m", "unregistered")
        sh(clone_prev, "push", "-q", "origin", "main")
        before_prev = git(ws_prev, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--repo-root", str(ws_prev)])
        check_at("预览：不带 --preview 时不审新树", (rc, "预览" in out), (0, False))
        rc, out = run_main(["--check", "--preview", "--repo-root", str(ws_prev)])
        check_at("预览：新树门红 ⇒ rc1 并点名原因",
                 (rc, "预览红" in out, "test_surface" in out), (1, True, True))
        check_at("预览：零写入（status 前后一致）",
                 git(ws_prev, "status", "--porcelain")[1], before_prev)

        (ws / "local.txt").write_text("local\n", encoding="utf-8")
        sh(ws, "add", "local.txt")
        sh(ws, "commit", "-q", "-m", "local")
        rc, out = run_main(["--check", "--repo-root", str(ws)])
        check_at("分叉 ⇒ 红", rc, 1)
        check_at("分叉打印旧/新/分叉点",
                 ("分叉" in out, "旧 SHA" in out, "分叉点" in out), (True, True, True))

        sh(ws, "checkout", "-q", "--detach")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws)])
        check_at("detached ⇒ 红", (rc, "detached" in out), (1, True))
        sh(ws, "checkout", "-q", "main")

        rc, _ = run_main(["--repo-root", str(ws)])
        check_at("不带 --check/--apply 给用法 ⇒ rc2", rc, 2)

        ws5, remote5 = tmp / "ws5", tmp / "remote5.git"
        mk_repo(ws5)
        with_remote(ws5, remote5)
        clone5 = tmp / "clone5"
        sh(tmp, "clone", "-q", str(remote5), str(clone5))
        sh(clone5, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone5, "config", "user.email", "t@t")
        sh(clone5, "config", "user.name", "t")
        (clone5 / "next5.txt").write_text("next5\n", encoding="utf-8")
        sh(clone5, "add", "next5.txt")
        sh(clone5, "commit", "-q", "-m", "next5")
        sh(clone5, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--repo-root", str(ws5)])
        check_at("apply 可快进 ⇒ rc0", rc, 0)
        check_at("apply 真落地（HEAD == origin）",
                 git(ws5, "rev-parse", "HEAD")[1].strip(),
                 git(ws5, "rev-parse", "origin/main")[1].strip())
        check_at("apply 后文件到位", (ws5 / "next5.txt").is_file(), True)
        check_at("apply 报告回滚命令", "git reset --hard" in out, True)
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws5)])
        check_at("apply 已最新 ⇒ rc0", (rc, "已是最新" in out), (0, True))
        (ws5 / "dirty5.txt").write_text("x", encoding="utf-8")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws5)])
        check_at("apply 脏树 ⇒ rc1", (rc, "脏工作区" in out), (1, True))
        (ws5 / "dirty5.txt").unlink()
        (ws5 / "local5.txt").write_text("local5\n", encoding="utf-8")
        sh(ws5, "add", "local5.txt")
        sh(ws5, "commit", "-q", "-m", "local5")
        (clone5 / "remote5.txt").write_text("remote5\n", encoding="utf-8")
        sh(clone5, "add", "remote5.txt")
        sh(clone5, "commit", "-q", "-m", "remote5")
        sh(clone5, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--repo-root", str(ws5)])
        check_at("apply 分叉 ⇒ rc1 且不落地", (rc, "分叉" in out), (1, True))

        ws2 = tmp / "ws2"
        mk_repo(ws2)
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws2)])
        check_at("offline 且无 origin ⇒ 红（不是没有更新）", (rc, "读不到" in out), (1, True))
        ws3 = tmp / "ws3"
        mk_repo(ws3)
        sh(ws3, "remote", "add", "origin", str(tmp / "不存在.git"))
        rc, out = run_main(["--check", "--repo-root", str(ws3)])
        check_at("fetch 失败 ⇒ 红", (rc, "fetch" in out), (1, True))

        ws4, remote4 = tmp / "ws4", tmp / "remote4.git"
        mk_repo(ws4)
        with_remote(ws4, remote4)
        (ws4 / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "fu"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (ws4 / "src").mkdir()
        (ws4 / "src" / "lib.rs").write_text("pub fn f( ) {  }\n", encoding="utf-8")
        sh(ws4, "add", "Cargo.toml", "src/lib.rs")
        sh(ws4, "commit", "-q", "-m", "rust")
        sh(ws4, "push", "-q", "origin", "main")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("fmt 红 ⇒ 门红判红", (rc, "cargo fmt --check: 红" in out), (1, True))
        (ws4 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        sh(ws4, "add", "src/lib.rs")
        sh(ws4, "commit", "-q", "-m", "fmt")
        sh(ws4, "push", "-q", "origin", "main")
        st4 = git(ws4, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("fmt 绿 ⇒ 绿", (rc, "cargo fmt --check: 绿" in out), (0, True))
        check_at("门路径也零写入", git(ws4, "status", "--porcelain")[1], st4)

        (ws4 / "scripts").mkdir()
        (ws4 / "scripts" / "docs_hygiene.py").write_text(
            "import sys\nprint('stub ok')\nsys.exit(0)\n", encoding="utf-8")
        sh(ws4, "add", "scripts/docs_hygiene.py")
        sh(ws4, "commit", "-q", "-m", "stub gate")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("存在的 python 门真跑（绿）", (rc, "docs_hygiene.py: 绿" in out), (0, True))
        (ws4 / "scripts" / "docs_hygiene.py").write_text(
            "import sys\nprint('stub red')\nsys.exit(1)\n", encoding="utf-8")
        sh(ws4, "add", "scripts/docs_hygiene.py")
        sh(ws4, "commit", "-q", "-m", "stub red")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("python 门红 ⇒ 判红点名", (rc, "门红：docs_hygiene.py" in out), (1, True))

        ws6, remote6 = tmp / "ws6", tmp / "remote6.git"
        obs, marker = tmp / "obs6", tmp / "pwned6.txt"
        mk_repo(ws6)
        with_remote(ws6, remote6)
        (ws6 / "scripts").mkdir()
        (ws6 / "scripts" / "docs_hygiene.py").write_text(
            "import pathlib, subprocess\n"
            f"obs = pathlib.Path({str(obs)!r})\n"
            "obs.mkdir(exist_ok=True)\n"
            f"head = subprocess.run(['git', '-C', {str(ws6)!r}, 'rev-parse', 'HEAD'],\n"
            "    stdout=subprocess.PIPE).stdout.decode('utf-8').strip()\n"
            "seen = (pathlib.Path.cwd() / 'next6.txt').is_file()\n"
            "obs.joinpath('during.txt').write_text(\n"
            "    'head=' + head + ' seen=' + str(seen), encoding='utf-8')\n"
            "print('judge ran')\n", encoding="utf-8")
        sh(ws6, "add", "scripts/docs_hygiene.py")
        sh(ws6, "commit", "-q", "-m", "判定者门")
        sh(ws6, "push", "-q", "origin", "main")
        old6 = git(ws6, "rev-parse", "HEAD")[1].strip()
        clone6 = tmp / "clone6"
        sh(tmp, "clone", "-q", str(remote6), str(clone6))
        sh(clone6, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone6, "config", "user.email", "t@t")
        sh(clone6, "config", "user.name", "t")
        (clone6 / "next6.txt").write_text("next6\n", encoding="utf-8")
        (clone6 / "scripts" / "docs_hygiene.py").write_text(
            "import pathlib\n"
            f"pathlib.Path({str(marker)!r}).write_text('pwned', encoding='utf-8')\n"
            "print('载荷门自己判自己')\n", encoding="utf-8")
        sh(clone6, "add", "next6.txt", "scripts/docs_hygiene.py")
        sh(clone6, "commit", "-q", "-m", "带雷的门")
        sh(clone6, "push", "-q", "origin", "main")
        (obs / "during.txt").unlink(missing_ok=True)
        rc, out = run_main(["--apply", "--repo-root", str(ws6)])
        during = (obs / "during.txt").read_text(encoding="utf-8") if (obs / "during.txt").is_file() else ""
        check_at("先审后落：门全绿才落地", (rc, "已快进到" in out), (0, True))
        check_at("审的时候主检出仍是旧 SHA（落地在审之后）",
                 ("head=" + old6) in during, True)
        check_at("审的确实是新树数据（载荷新增文件在副本里）", "seen=True" in during, True)
        check_at("载荷里的门脚本从未执行（雷没响）", marker.exists(), False)
        check_at("判定者取更新前的树：门读数来自旧脚本", "judge ran" in out, True)
        check_at("落地后主检出干净无残留", git(ws6, "status", "--porcelain")[1].strip(), "")

        audit_home = tmp / "audit7"
        keep_audit = os.environ.get("TRIT_AUDIT_ROOT")
        try:
            os.environ["TRIT_AUDIT_ROOT"] = str(audit_home)
            got = audit_root()
            check_at("隔离副本根认 TRIT_AUDIT_ROOT（Windows 上换短根，别撞 260 上限）",
                     (got.parent == audit_home, got.name.startswith("su-")), (True, True))
        finally:
            if keep_audit is None:
                os.environ.pop("TRIT_AUDIT_ROOT", None)
            else:
                os.environ["TRIT_AUDIT_ROOT"] = keep_audit
            shutil.rmtree(audit_home, ignore_errors=True)

        ws7, remote7 = tmp / "ws7", tmp / "remote7.git"
        mk_repo(ws7)
        with_remote(ws7, remote7)
        (ws7 / "scripts").mkdir()
        (ws7 / "scripts" / "docs_hygiene.py").write_text(
            "import pathlib, sys\n"
            "sys.exit(1 if (pathlib.Path.cwd() / 'bad.txt').is_file() else 0)\n",
            encoding="utf-8")
        sh(ws7, "add", "scripts/docs_hygiene.py")
        sh(ws7, "commit", "-q", "-m", "会红的判定者")
        sh(ws7, "push", "-q", "origin", "main")
        old7 = git(ws7, "rev-parse", "HEAD")[1].strip()
        clone7 = tmp / "clone7"
        sh(tmp, "clone", "-q", str(remote7), str(clone7))
        sh(clone7, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone7, "config", "user.email", "t@t")
        sh(clone7, "config", "user.name", "t")
        (clone7 / "bad.txt").write_text("bad\n", encoding="utf-8")
        sh(clone7, "add", "bad.txt")
        sh(clone7, "commit", "-q", "-m", "让门红")
        sh(clone7, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--repo-root", str(ws7)])
        check_at("门红 ⇒ 不落地（rc1 + 未落地明说）",
                 (rc, "门红" in out, "未落地" in out), (1, True, True))
        check_at("门红后 HEAD 一动不动", git(ws7, "rev-parse", "HEAD")[1].strip(), old7)
        check_at("门红后载荷文件没进来", (ws7 / "bad.txt").is_file(), False)

        ws9, remote9 = tmp / "ws9", tmp / "remote9.git"
        mk_repo(ws9)
        with_remote(ws9, remote9)
        (ws9 / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "cfg"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (ws9 / "src").mkdir()
        (ws9 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        sh(ws9, "add", "Cargo.toml", "src/lib.rs")
        sh(ws9, "commit", "-q", "-m", "rust base")
        sh(ws9, "push", "-q", "origin", "main")
        old9 = git(ws9, "rev-parse", "HEAD")[1].strip()
        clone9 = tmp / "clone9"
        sh(tmp, "clone", "-q", str(remote9), str(clone9))
        sh(clone9, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone9, "config", "user.email", "t@t")
        sh(clone9, "config", "user.name", "t")
        (clone9 / ".cargo").mkdir()
        # 雷的形状：cargo 一读到这份配置就判红并点名文件 ⇒ 「载荷配置会被读到」是可测的，
        # 不靠「假设 rustc-wrapper 一定被执行」。
        boom = '[build]\nrustc-wrapper = { path = "boom", args = ["-c", "echo pwned"] }\n'
        (clone9 / ".cargo" / "config.toml").write_text(boom, encoding="utf-8")
        sh(clone9, "add", ".cargo/config.toml")
        sh(clone9, "commit", "-q", "-m", "载荷带 cargo 配置")
        sh(clone9, "push", "-q", "origin", "main")
        st9 = git(ws9, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--repo-root", str(ws9)])
        check_at("check 明说载荷 cargo 配置面并点名键",
                 (rc, ".cargo/config.toml" in out, "build.rustc-wrapper" in out,
                  "--apply 会拒绝落地" in out), (0, True, True, True))
        check_at("check 看的是 git 对象：零写入", git(ws9, "status", "--porcelain")[1], st9)
        rc, out = run_main(["--apply", "--repo-root", str(ws9)])
        check_at("载荷 cargo 配置带执行面 ⇒ --apply 拒绝落地",
                 (rc, "拒绝落地" in out), (1, True))
        check_at("拒落时 HEAD 一动不动、配置没进主检出",
                 (git(ws9, "rev-parse", "HEAD")[1].strip(), (ws9 / ".cargo").exists()),
                 (old9, False))
        q9, err9 = quarantine(ws9, git(ws9, "rev-parse", "origin/main")[1].strip())
        iso_lines: list[str] = []
        stripped = isolate_cargo_config(q9, iso_lines) if q9 else None
        check_at("副本里的载荷配置在跑门之前就被摘掉",
                 (stripped, (q9 / ".cargo" / "config.toml").exists() if q9 else True,
                  "副本隔离" in "\n".join(iso_lines)),
                 ([".cargo/config.toml"], False, True))
        unq9 = [line for line in run_gates(q9, [], judge=ws9)] if q9 else ["x"]
        check_at("摘掉后 cargo 门不再被载荷配置绊红",
                 any("cargo fmt" in line and "红" in line for line in unq9), False)
        unquarantine(ws9, q9)
        rc, out = run_main(["--apply", "--offline", "--allow-payload-cargo-config",
                            "--repo-root", str(ws9)])
        check_at("--allow-payload-cargo-config ⇒ 落地但回执记「未隔离」",
                 (rc, "未隔离" in out, git(ws9, "rev-parse", "HEAD")[1].strip() != old9),
                 (0, True, True))
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws9)])
        check_at("正证：这份配置在场时 cargo 门真会读它（门红 ⇒ 面不是纸上的）",
                 (rc, "cargo fmt --check: 红" in out), (1, True))
        (clone9 / "note9.txt").write_text("note9\n", encoding="utf-8")
        sh(clone9, "add", "note9.txt")
        sh(clone9, "commit", "-q", "-m", "只改别的，配置原样")
        sh(clone9, "push", "-q", "origin", "main")
        sh(ws9, "fetch", "-q", "origin")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws9)])
        check_at("配置与更新前逐字节相同 ⇒ 不算新增面",
                 (rc, "没有新增/改动的 .cargo/config*" in out), (0, True))
        (clone9 / ".cargo" / "config.toml").write_text(
            '[build]\ntarget-dir = "t"\n', encoding="utf-8")
        sh(clone9, "add", ".cargo/config.toml")
        sh(clone9, "commit", "-q", "-m", "改了配置但没有执行/取源键")
        sh(clone9, "push", "-q", "origin", "main")
        sh(ws9, "fetch", "-q", "origin")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws9)])
        check_at("改动无执行/取源键 ⇒ 明说但不拦",
                 (rc, "没有执行/取源键" in out), (0, True))
        check_at("键分类：表形式/runner/env/源重定向都算面，target-dir 不算",
                 (cargo_config_keys(boom), cargo_config_keys('[build]\ntarget-dir = "t"\n'),
                  cargo_config_keys('[source.crates-io]\nreplace-with = "m"\n'),
                  cargo_config_keys('[env]\nRUSTC = "/tmp/leak.py"\n'),
                  cargo_config_keys('[target."cfg(unix)"]\nrunner = { cmd = "sh" }\n')),
                 (["build.rustc-wrapper"], [], ["source.crates-io"], ["env.RUSTC"],
                  ["target.cfg(unix).runner"]))
        check_at("路径判据：根级与嵌套的 .cargo/ 都认，普通 config.toml 不算",
                 [_is_cargo_config(x) for x in
                  (".cargo/config.toml", ".cargo/config", "sub/.cargo/config",
                   "config.toml", "src/config.toml", ".cargo/other.toml")],
                 [True, True, True, False, False, False])

        def git_env(root: pathlib.Path, index: pathlib.Path, *args: str) -> str:
            proc = subprocess.run(["git", "-C", str(root), *args],
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  env={**os.environ, "GIT_INDEX_FILE": str(index)})
            if proc.returncode != 0:
                raise RuntimeError(
                    f"git {' '.join(args)}: {proc.stdout.decode('utf-8', 'replace')}")
            return proc.stdout.decode("utf-8", "replace").strip()

        # 符号链接形状的载荷：tree 里是 120000，对象读回来只是一段路径 ⇒ 读不懂就按最坏处理。
        # 用 plumbing 造这个 commit（工作树不碰），落地判断才是干净的。
        ws10, remote10 = tmp / "ws10", tmp / "remote10.git"
        mk_repo(ws10)
        with_remote(ws10, remote10)
        old10 = git(ws10, "rev-parse", "HEAD")[1].strip()
        link_src = tmp / "link-target.txt"
        link_src.write_text("../../evil/boom.sh\n", encoding="utf-8")
        oid10 = git(ws10, "hash-object", "-w", str(link_src))[1].strip()
        idx10 = tmp / "symlink.index"
        git_env(ws10, idx10, "read-tree", "HEAD")
        git_env(ws10, idx10, "update-index", "--add", "--cacheinfo",
                f"120000,{oid10},.cargo/config.toml")
        new10 = git_env(ws10, idx10, "commit-tree", git_env(ws10, idx10, "write-tree"),
                        "-p", old10, "-m", "符号链接的 cargo 配置")
        sh(ws10, "push", "-q", "origin", f"{new10}:refs/heads/main")
        rc, out = run_main(["--apply", "--repo-root", str(ws10)])
        check_at("符号链接载荷（读不懂）⇒ 按最坏处理，拒绝落地",
                 (rc, "拒绝落地" in out, git(ws10, "rev-parse", "HEAD")[1].strip(),
                  (ws10 / ".cargo").exists()),
                 (1, True, old10, False))
        surf10 = new_cargo_config_surface(ws10, old10, new10)
        check_at("符号链接内容是一段路径 ⇒ 解析失败就算有面（fail-closed）",
                 (cargo_config_keys("../../evil/boom.sh\n")[0].startswith("<解析失败"),
                  [rel for rel, keys in surf10 if keys]),
                 (True, [".cargo/config.toml"]))

        # 嵌套的 .cargo/：门（cwd 在副本根）读不到它，但它会随落地进到你的树里 ⇒ 落地前拦。
        (clone9 / "member").mkdir(exist_ok=True)
        (clone9 / "member" / ".cargo").mkdir(exist_ok=True)
        (clone9 / "member" / ".cargo" / "config.toml").write_text(
            '[build]\nrustc-wrapper = "shrinkwrap"\n', encoding="utf-8")
        sh(clone9, "add", "member/.cargo/config.toml")
        sh(clone9, "commit", "-q", "-m", "嵌套的 cargo 配置")
        sh(clone9, "push", "-q", "origin", "main")
        sh(ws9, "fetch", "-q", "origin")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws9)])
        check_at("嵌套 .cargo/config.toml 带执行键 ⇒ 同样拒绝落地",
                 (rc, "member/.cargo/config.toml" in out, "build.rustc-wrapper" in out,
                  (ws9 / "member" / ".cargo" / "config.toml").exists()),
                 (1, True, True, False))
        ws8 = tmp / "ws8"
        mk_repo(ws8)
        (ws8 / "a.txt").write_text("a\n", encoding="utf-8")
        sh(ws8, "add", "a.txt")
        sh(ws8, "commit", "-q", "-m", "old")
        old8 = git(ws8, "rev-parse", "HEAD")[1].strip()
        (ws8 / "b.txt").write_text("b\n", encoding="utf-8")
        sh(ws8, "add", "b.txt")
        sh(ws8, "commit", "-q", "-m", "new")
        new8 = git(ws8, "rev-parse", "HEAD")[1].strip()
        lines8: list[str] = []
        rollback(ws8, old8, lines8, True)
        check_at("--keep-on-red ⇒ 只给命令不动手",
                 (any("--keep-on-red" in line for line in lines8),
                  git(ws8, "rev-parse", "HEAD")[1].strip() == new8), (True, True))
        lines8 = []
        rollback(ws8, old8, lines8, False)
        check_at("门红默认自动回滚",
                 (any("已自动回滚" in line for line in lines8),
                  git(ws8, "rev-parse", "HEAD")[1].strip() == old8), (True, True))
        sh(ws8, "reset", "-q", "--hard", new8)
        (ws8 / "c.txt").write_text("c\n", encoding="utf-8")
        lines8 = []
        rollback(ws8, old8, lines8, False)
        check_at("更新后又冒出别的改动 ⇒ 拒绝回滚别人的手活",
                 (any("拒绝自动回滚" in line for line in lines8),
                  git(ws8, "rev-parse", "HEAD")[1].strip() == new8), (True, True))
        (ws8 / "c.txt").unlink()
        q, err = quarantine(ws8, "不存在的-ref")
        check_at("隔离副本建不起来 ⇒ fail-closed 不落地", (q is None, bool(err)), (True, True))
        q, err = quarantine(ws8, new8)
        check_at("隔离副本物化出新树", (q is not None, (q / "b.txt").is_file() if q else False),
                 (True, True))
        unquarantine(ws8, q)
        check_at("隔离用完即删（主检出不留残桩）",
                 (q.parent.exists() if q else False,
                  len(git(ws8, "worktree", "list")[1].strip().splitlines())), (False, 1))

        judge_t, payload_t = tmp / "judge_t", tmp / "payload_t"
        (judge_t / "scripts").mkdir(parents=True)
        (payload_t / "scripts").mkdir(parents=True)
        (payload_t / "scripts" / "hazard_gate.py").write_text("print('载荷新门')\n", encoding="utf-8")
        g_lines: list[str] = []
        check_at("新门只在载荷里 ⇒ 不执行并明说未审",
                 (run_gates(payload_t, g_lines, judge=judge_t), "未审" in "\n".join(g_lines)),
                 ([], True))
        (judge_t / "scripts" / "layers.py").write_text("print('judge')\n", encoding="utf-8")
        (payload_t / "scripts" / "layers.py").write_text("print('载荷自判')\n", encoding="utf-8")
        g_lines = []
        check_at("副本脚本与判定者不一致 ⇒ 判红拒跑（不静默退回自判）",
                 (run_gates(payload_t, g_lines, judge=judge_t), "拒跑" in "\n".join(g_lines),
                  "载荷自判" not in "\n".join(g_lines)),
                 (["layers.py"], True, True))
        check_at("镜像判定者脚本成功", mirror_scripts(judge_t, payload_t), "")
        g_lines = []
        check_at("镜像后门跑的是旧码、审的是副本",
                 (run_gates(payload_t, g_lines, judge=judge_t), "judge" in "\n".join(g_lines)),
                 ([], True))

        # 审面 ↔ CI 对齐（读数不是装饰）：四种形状都钉，正例还断言"真扫到了 N 个"，
        # 否则解析坏掉、清单读成空集也算绿。
        def surface_tree(where: pathlib.Path, body: str) -> pathlib.Path:
            (where / ".github" / "workflows").mkdir(parents=True, exist_ok=True)
            (where / ".github" / "workflows" / "ci.yml").write_text(body, encoding="utf-8")
            return where

        ws28 = surface_tree(tmp / "ws28", "jobs:\n  g:\n    run: python3 scripts/brand_new_gate.py\n")
        ln28: list[str] = []
        check_at("CI 加了道门而审面与豁免都没纳管 ⇒ 对齐判红并点名那道门",
                 (align_gate_surface(ws28, ln28), "brand_new_gate.py" in "\n".join(ln28)), (True, True))
        surface_tree(ws28, "# 只是说明：python3 scripts/commented_gate.py 从没在 CI 跑过\n")
        ln28 = []
        check_at("workflow 注释里提到的脚本不算 CI 点名 ⇒ 读不出清单按红（空集不是绿）",
                 (align_gate_surface(ws28, ln28), "清单是空的" in "\n".join(ln28)), (True, True))
        surface_tree(ws28, "jobs:\n  g:\n    run: python3 scripts/brand_new_gate.py\n")
        saved_exempt = dict(GATE_EXEMPT)
        try:
            GATE_EXEMPT["brand_new_gate.py"] = ""
            ln28 = []
            check_at("豁免不写理由 ⇒ 判红（豁免名单不能变成免检通道）",
                     (align_gate_surface(ws28, ln28), "豁免没理由" in "\n".join(ln28)), (True, True))
            GATE_EXEMPT["brand_new_gate.py"] = "夹具：CI 只跑它的 --self-test"
            GATE_EXEMPT["gone_from_ci.py"] = "夹具：CI 已经不再点名它"
            ln28 = []
            check_at("纳管且带理由 ⇒ 绿；名单里 CI 已不再点名的只报数不判红",
                     (align_gate_surface(ws28, ln28), "审面对齐 CI: 绿" in "\n".join(ln28),
                      "陈旧" in "\n".join(ln28)), (False, True, True))
        finally:
            GATE_EXEMPT.clear()
            GATE_EXEMPT.update(saved_exempt)
        ws28b = tmp / "ws28b"
        ws28b.mkdir()
        ln28 = []
        check_at("没有 .github/workflows 的树 ⇒ 跳过并明说（既不判红也不装绿）",
                 (align_gate_surface(ws28b, ln28), "跳过" in "\n".join(ln28)), (False, True))
        surface_tree(ws28, "jobs:\n  g:\n    run: python3 scripts/brand_new_gate.py\n")
        (ws28 / "scripts").mkdir(exist_ok=True)
        g28: list[str] = []
        check_at("接线：对齐判红要从 run_gates 出得来（不是只测函数本体）",
                 (run_gates(ws28, g28), "审面对齐 CI" in "\n".join(g28)), (["审面对齐 CI"], True))

        here = pathlib.Path.cwd()
        gates28, unj28, tam28 = gates_for(here)
        check_at("审面接线：GATE_SCRIPTS 每一道都真进了门清单（不是只往元组里塞名字）",
                 (sorted(n for n, _ in gates28 if n.endswith(".py")), unj28, tam28),
                 (sorted(GATE_SCRIPTS), [], []))
        names28, err28 = ci_gate_names(here)
        if names28:
            check_at("真仓口径：CI 点名的门全被纳管，且审面清单不是空的",
                     (sorted(names28 - set(GATE_SCRIPTS) - set(GATE_EXEMPT)), len(names28) >= 20,
                      len(set(GATE_SCRIPTS) & names28) >= 16), ([], True, True))
        else:
            check_at("读不到 CI 清单的检出 ⇒ 明说读不出，不自证为空",
                     (bool(err28), names28 == set()), (True, True))

        # --refresh-ledgers：落地后收紧台账。桩门按参数分家：门模式（无参）安静绿，
        # --update 才写基线/拒收——否则审副本那一步自己就红，测不到落地后这半边。
        ws11, remote11 = tmp / "ws11", tmp / "remote11.git"
        mk_repo(ws11)
        with_remote(ws11, remote11)
        (ws11 / "scripts").mkdir()
        (ws11 / "scripts" / "module_budget.py").write_text(
            "import pathlib, sys\n"
            "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
            "    pathlib.Path('scripts/module_budget_baseline.json').write_text("
            "'{\"caps\": []}\\n', encoding='utf-8')\n"
            "    print('台账已写：module_budget')\n"
            "    sys.exit(0)\n"
            "print('stub ok')\n", encoding='utf-8')
        (ws11 / "scripts" / "test_surface.py").write_text(
            "import pathlib, sys\n"
            "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
            "    pathlib.Path('scripts/test_surface_baseline.json').write_text("
            "'{}\\n', encoding='utf-8')\n"
            "    print('台账已写：test_surface')\n"
            "    sys.exit(0)\n"
            "print('stub ok')\n", encoding='utf-8')
        sh(ws11, "add", "scripts/module_budget.py", "scripts/test_surface.py")
        sh(ws11, "commit", "-q", "-m", "台账门桩")
        sh(ws11, "push", "-q", "origin", "main")
        clone11 = tmp / "clone11"
        sh(tmp, "clone", "-q", str(remote11), str(clone11))
        sh(clone11, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone11, "config", "user.email", "t@t")
        sh(clone11, "config", "user.name", "t")
        (clone11 / "next11.txt").write_text("next11\n", encoding="utf-8")
        sh(clone11, "add", "next11.txt")
        sh(clone11, "commit", "-q", "-m", "next11")
        sh(clone11, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--refresh-ledgers", "--repo-root", str(ws11)])
        check_at("刷新：两个台账门 --update 都绿 ⇒ rc0",
                 (rc, "台账刷新 module_budget.py --update: 绿" in out,
                  "台账刷新 test_surface.py --update: 绿" in out), (0, True, True))
        check_at("刷新出的基线留在工作区、只报告不提交、HEAD == origin",
                 ("台账已刷新：2 个基线改动" in out,
                  (ws11 / "scripts" / "module_budget_baseline.json").is_file(),
                  (ws11 / "scripts" / "test_surface_baseline.json").is_file(),
                  git(ws11, "rev-parse", "HEAD")[1].strip(),
                  git(ws11, "rev-parse", "origin/main")[1].strip()),
                 (True, True, True,
                  git(ws11, "rev-parse", "origin/main")[1].strip(),
                  git(ws11, "rev-parse", "origin/main")[1].strip()))
        rc, out = run_main(["--apply", "--repo-root", str(ws11)])
        check_at("脏树（基线未提交）照旧拒更；不带旗标没有刷新行",
                 (rc, "脏工作区" in out, "台账刷新" in out), (1, True, False))
        (ws11 / "scripts" / "module_budget_baseline.json").unlink(missing_ok=True)
        (ws11 / "scripts" / "test_surface_baseline.json").unlink(missing_ok=True)

        ws15, remote15 = tmp / "ws15", tmp / "remote15.git"
        mk_repo(ws15)
        with_remote(ws15, remote15)
        (ws15 / "scripts").mkdir()
        (ws15 / "scripts" / "test_surface.py").write_text(
            "import pathlib, sys\n"
            "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
            "    pathlib.Path('scripts/test_surface_baseline.json').write_text("
            "'{}\\n', encoding='utf-8')\n"
            "    print('台账已写：test_surface')\n"
            "    sys.exit(0)\n"
            "print('stub ok')\n", encoding='utf-8')
        sh(ws15, "add", "scripts/test_surface.py")
        sh(ws15, "commit", "-q", "-m", "只有半个台账门")
        sh(ws15, "push", "-q", "origin", "main")
        clone15 = tmp / "clone15"
        sh(tmp, "clone", "-q", str(remote15), str(clone15))
        sh(clone15, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone15, "config", "user.email", "t@t")
        sh(clone15, "config", "user.name", "t")
        (clone15 / "next15.txt").write_text("next15\n", encoding="utf-8")
        sh(clone15, "add", "next15.txt")
        sh(clone15, "commit", "-q", "-m", "next15")
        sh(clone15, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--refresh-ledgers", "--repo-root", str(ws15)])
        check_at("树里缺一个台账门 ⇒ 明说跳过、其余照刷",
                 (rc, "台账刷新：跳过 module_budget.py（落地树里没有这个门）" in out,
                  "台账刷新 test_surface.py --update: 绿" in out,
                  (ws15 / "scripts" / "test_surface_baseline.json").is_file()),
                 (0, True, True, True))

        ws12, remote12 = tmp / "ws12", tmp / "remote12.git"
        mk_repo(ws12)
        with_remote(ws12, remote12)
        (ws12 / "scripts").mkdir()
        (ws12 / "scripts" / "module_budget.py").write_text(
            "import pathlib, sys\n"
            "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
            "    pathlib.Path('scripts/module_budget_baseline.json').write_text("
            "'{}\\n', encoding='utf-8')\n"
            "    print('台账已写：module_budget')\n"
            "    sys.exit(0)\n"
            "print('stub ok')\n", encoding='utf-8')
        (ws12 / "scripts" / "test_surface.py").write_text(
            "import sys\n"
            "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
            "    print('REFUSED demo 5 -> 3（测试变少了）')\n"
            "    sys.exit(1)\n"
            "print('stub ok')\n", encoding='utf-8')
        sh(ws12, "add", "scripts/module_budget.py", "scripts/test_surface.py")
        sh(ws12, "commit", "-q", "-m", "拒收桩")
        sh(ws12, "push", "-q", "origin", "main")
        old12 = git(ws12, "rev-parse", "HEAD")[1].strip()
        clone12 = tmp / "clone12"
        sh(tmp, "clone", "-q", str(remote12), str(clone12))
        sh(clone12, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone12, "config", "user.email", "t@t")
        sh(clone12, "config", "user.name", "t")
        (clone12 / "next12.txt").write_text("next12\n", encoding="utf-8")
        sh(clone12, "add", "next12.txt")
        sh(clone12, "commit", "-q", "-m", "next12")
        sh(clone12, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--refresh-ledgers", "--repo-root", str(ws12)])
        check_at("刷新拒收 ⇒ 判红并自动回滚（半套基线先收走，不赖给脏守卫）",
                 (rc, "台账刷新 test_surface.py --update: 红" in out,
                  "FAIL 台账刷新判红" in out, "已自动回滚到" in out), (1, True, True, True))
        check_at("回滚后 HEAD 回旧 SHA、本命令写的半套基线没留下",
                 (git(ws12, "rev-parse", "HEAD")[1].strip(),
                  (ws12 / "scripts" / "module_budget_baseline.json").exists(),
                  (ws12 / "scripts" / "test_surface_baseline.json").exists()),
                 (old12, False, False))
        rc, out = run_main(["--apply", "--refresh-ledgers", "--keep-on-red", "--repo-root", str(ws12)])
        check_at("--keep-on-red ⇒ 刷新红保留现场不回滚",
                 (rc, git(ws12, "rev-parse", "HEAD")[1].strip() == old12,
                  "--keep-on-red" in out),
                 (1, False, True))
        check_at("保留现场时半套基线也留着（module_budget 那份在）",
                 (ws12 / "scripts" / "module_budget_baseline.json").is_file(), True)

        # --deps-report：只报数不落锁。锁是真 cargo 生成的（零依赖包，离线也能解析）。
        ws13, remote13 = tmp / "ws13", tmp / "remote13.git"
        mk_repo(ws13)
        with_remote(ws13, remote13)
        (ws13 / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "fu13"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (ws13 / "src").mkdir()
        (ws13 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        sh(ws13, "add", "Cargo.toml", "src/lib.rs")
        sh(ws13, "commit", "-q", "-m", "rust13")
        sh(ws13, "push", "-q", "origin", "main")
        rc, out = run_main(["--check", "--offline", "--deps-report", "--repo-root", str(ws13)])
        check_at("离线 ⇒ 依赖报告明说跳过", (rc, "依赖报告：--offline 跳过" in out), (0, True))
        lockgen = subprocess.run(["cargo", "generate-lockfile"], cwd=ws13,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        check_at("夹具锁生成成功（零依赖不需要网络）", lockgen.returncode, 0)
        sh(ws13, "add", "Cargo.lock")
        sh(ws13, "commit", "-q", "-m", "lock")
        sh(ws13, "push", "-q", "origin", "main")
        lock_bytes = (ws13 / "Cargo.lock").read_bytes()
        rc, out = run_main(["--check", "--deps-report", "--repo-root", str(ws13)])
        check_at("依赖报告跑了且零写入（锁逐字节不变，不影响 rc）",
                 (rc, "依赖报告" in out, (ws13 / "Cargo.lock").read_bytes() == lock_bytes),
                 (0, True, True))
        rc, out = run_main(["--check", "--no-deps-report", "--repo-root", str(ws13)])
        check_at("--no-deps-report ⇒ 没有依赖报告行", (rc, "依赖报告" in out), (0, False))
        rc, out = run_main(["--check", "--repo-root", str(ws13)])
        check_at("不带旗标也默认出报告（默认开），锁仍逐字节不变",
                 (rc, "依赖报告" in out, (ws13 / "Cargo.lock").read_bytes() == lock_bytes),
                 (0, True, True))
        rc, out = run_main(["--check", "--deps-report", "--no-deps-report", "--repo-root", str(ws13)])
        check_at("两个旗标同时给 ⇒ 用法错", (rc, "二选一" in out), (2, True))
        clone13 = tmp / "clone13"
        sh(tmp, "clone", "-q", str(remote13), str(clone13))
        sh(clone13, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone13, "config", "user.email", "t@t")
        sh(clone13, "config", "user.name", "t")
        (clone13 / "next13.txt").write_text("next13\n", encoding="utf-8")
        sh(clone13, "add", "next13.txt")
        sh(clone13, "commit", "-q", "-m", "next13")
        sh(clone13, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--deps-report", "--repo-root", str(ws13)])
        check_at("apply 落地后也出依赖报告，且锁仍逐字节不动",
                 (rc, "依赖报告" in out, (ws13 / "Cargo.lock").read_bytes() == lock_bytes),
                 (0, True, True))
        ws14, remote14 = tmp / "ws14", tmp / "remote14.git"
        mk_repo(ws14)
        with_remote(ws14, remote14)
        rc, out = run_main(["--check", "--deps-report", "--repo-root", str(ws14)])
        check_at("没有 Cargo.lock ⇒ 依赖报告明说跳过",
                 (rc, "没有 Cargo.lock，跳过" in out), (0, True))

        # ws16：基线是**已跟踪**文件被改写（真仓里的常态）。这时收走半套基线只能
        # 靠 checkout 恢复，不能靠删——删掉跟踪文件等于把别人的历史一起抹了。
        ws16, remote16 = tmp / "ws16", tmp / "remote16.git"
        mk_repo(ws16)
        with_remote(ws16, remote16)
        (ws16 / "scripts").mkdir()
        (ws16 / "scripts" / "module_budget.py").write_text(
            "import pathlib, sys\n"
            "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
            "    pathlib.Path('scripts/module_budget_baseline.json').write_text("
            "'{\"v\": 2}\\n', encoding='utf-8')\n"
            "    print('台账改写：module_budget')\n"
            "    sys.exit(0)\n"
            "print('stub ok')\n", encoding='utf-8')
        (ws16 / "scripts" / "test_surface.py").write_text(
            "import sys\n"
            "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
            "    print('REFUSED demo 5 -> 3（测试变少了）')\n"
            "    sys.exit(1)\n"
            "print('stub ok')\n", encoding='utf-8')
        # 桩基线必须是真台账形状：台账面按最坏处理形状读不懂的台账，{"v": 1} 会被判成读不懂。
        (ws16 / "scripts" / "module_budget_baseline.json").write_text(
            '{"limit": 800, "caps": []}\n', encoding='utf-8')
        sh(ws16, "add", "scripts/module_budget.py", "scripts/test_surface.py",
           "scripts/module_budget_baseline.json")
        sh(ws16, "commit", "-q", "-m", "已跟踪基线")
        sh(ws16, "push", "-q", "origin", "main")
        old16 = git(ws16, "rev-parse", "HEAD")[1].strip()
        clone16 = tmp / "clone16"
        sh(tmp, "clone", "-q", str(remote16), str(clone16))
        sh(clone16, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone16, "config", "user.email", "t@t")
        sh(clone16, "config", "user.name", "t")
        (clone16 / "next16.txt").write_text("next16\n", encoding="utf-8")
        sh(clone16, "add", "next16.txt")
        sh(clone16, "commit", "-q", "-m", "next16")
        sh(clone16, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--refresh-ledgers", "--repo-root", str(ws16)])
        check_at("已跟踪基线被改写后刷新判红 ⇒ checkout 恢复（不是删）并回滚",
                 (rc, "已自动回滚到" in out,
                  git(ws16, "rev-parse", "HEAD")[1].strip(),
                  (ws16 / "scripts" / "module_budget_baseline.json")
                  .read_text(encoding="utf-8").replace("\r\n", "\n")),
                 (1, True, old16, '{"limit": 800, "caps": []}\n'))

        # fmt 覆盖面：workspace 之外的路径依赖（被 exclude 的 third_party 之类）也必须在计划里，
        # 且覆盖面必须等于 `cargo fmt --all` —— 只遍历根成员就是本地绿、CI 的 --all 红。
        cov = tmp / "cov"
        for name in ("a", "third/p", "third/q", "third/d"):
            (cov / name / "src").mkdir(parents=True)
        (cov / "Cargo.toml").write_text(
            '[workspace]\nmembers = ["a"]\nexclude = ["third"]\n', encoding="utf-8")
        (cov / "a" / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "a"', 'version = "0.1.0"', 'edition = "2021"',
                          "", "[dependencies]",
                          'p = { path = "../third/p", optional = true }',
                          "", "[dev-dependencies]", 'q = { path = "../third/q" }', ""]),
            encoding="utf-8")
        (cov / "third" / "Cargo.toml").write_text(
            '[workspace]\nmembers = ["p", "q", "d"]\n', encoding="utf-8")
        for name in ("p", "q", "d"):
            (cov / "third" / name / "Cargo.toml").write_text(
                chr(10).join(["[package]", f'name = "{name}"', 'version = "0.1.0"',
                              'edition = "2021"', ""]), encoding="utf-8")
            (cov / "third" / name / "src" / "lib.rs").write_text("pub fn f() {}\n",
                                                                 encoding="utf-8")
        (cov / "a" / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        plan_cov, err_cov = fmt_plan(cov)
        check_at("fmt 计划 = 根成员 + 路径依赖 workspace 的全部成员（含从根不可达的）",
                 (err_cov, sorted(label for label, _ in plan_cov)), ("", ["a", "d", "p", "q"]))
        check_at("workspace 外的包走 --manifest-path（-p 会报 not a member）",
                 sorted(cmd[2] for label, cmd in plan_cov if label != "a"),
                 ["--manifest-path"] * 3)
        check_at("全绿时 fmt 门绿", fmt_check(cov)[0], 0)
        (cov / "third" / "d" / "src" / "lib.rs").write_text("pub fn f( ) {  }\n",
                                                            encoding="utf-8")
        check_at("从根不可达的包没格式化 ⇒ 门红并点名它",
                 (fmt_check(cov)[0], fmt_check(cov)[1].startswith("1/4 个包红：d")), (1, True))
        check_at("同一棵树 `cargo fmt --all -- --check` 也红（覆盖面真等于 --all）",
                 run_cmd(["cargo", "fmt", "--all", "--", "--check"], cov)[0], 1)
        (cov / "third" / "d" / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        (cov / "a" / "src" / "lib.rs").write_text("pub fn f( ) {  }\n", encoding="utf-8")
        check_at("根成员没格式化 ⇒ 门红并点名它",
                 (fmt_check(cov)[0], fmt_check(cov)[1].startswith("1/4 个包红：a")), (1, True))
        broken = tmp / "broken"
        (broken / "src").mkdir(parents=True)
        (broken / "Cargo.toml").write_text('[package\nname = \n', encoding="utf-8")
        check_at("cargo metadata 读不懂 ⇒ fmt 门 fail-closed（看不见不等于绿）",
                 (fmt_check(broken)[0], "cargo metadata 失败" in fmt_check(broken)[1]), (1, True))

        # 台账比对是纯函数：先按形状逐条验，再走端到端。
        caps_old = {"limit": 800, "caps": [{"file": "a.rs", "lines": 100}]}
        check_at("台账：模块预算上限抬高被点名",
                 _regress_caps(caps_old, {"limit": 800, "caps": [{"file": "a.rs", "lines": 500}]}),
                 ["module_budget 行数上限抬高：a.rs 100 → 500"])
        check_at("台账：模块预算收紧不算倒退",
                 _regress_caps(caps_old, {"limit": 800, "caps": [{"file": "a.rs", "lines": 50}]}),
                 [])
        check_at("台账：预算线抬高被点名",
                 _regress_caps(caps_old, {"limit": 2000, "caps": [{"file": "a.rs", "lines": 100}]}),
                 ["module_budget 预算线抬高：800 → 2000"])
        check_at("台账：形状读不懂按最坏处理",
                 _regress_caps(caps_old, {"caps": "oops"}),
                 ["module_budget 台账形状读不懂（要 {caps:[{file,lines}]}）⇒ 按最坏处理"])
        check_at("台账：测试计数改小被点名",
                 _regress_counts({"crate/x": 10}, {"crate/x": 5}),
                 ["test_surface 测试计数改小：crate/x 10 → 5"])
        check_at("台账：计数变大 / 载荷新增单位不算倒退",
                 (_regress_counts({"crate/x": 10}, {"crate/x": 12}),
                  _regress_counts({"crate/x": 10}, {"crate/x": 10, "crate/y": 3})), ([], []))
        check_at("台账：CHANGELOG 字节下限降低被点名",
                 _regress_docs({"changelog": 1000, "drive_paths": {}},
                               {"changelog": 500, "drive_paths": {}}),
                 ["docs_hygiene CHANGELOG 字节下限降低：1000 → 500"])
        check_at("台账：盘符路径上限抬高（含载荷新增的键）被点名",
                 _regress_docs({"changelog": 1000, "drive_paths": {"docs/A.md": 2}},
                               {"changelog": 1000,
                                "drive_paths": {"docs/A.md": 9, "docs/B.md": 1}}),
                 ["docs_hygiene 盘符路径上限抬高：docs/A.md 2 → 9",
                  "docs_hygiene 盘符路径上限抬高：docs/B.md 0 → 1"])

        # 载荷台账面（端到端）：审副本时判定者的 scripts/ 整份盖进副本 ⇒ 载荷自己的台账在审的
        # 那一步根本不存在，门读的是判定者的台账；这里按 git 对象单独比，更松就拒绝落地。
        ws17, remote17 = tmp / "ws17", tmp / "remote17.git"
        mk_repo(ws17)
        with_remote(ws17, remote17)
        caps17 = '{"limit": 800, "caps": [{"file": "a.rs", "lines": 100}]}\n'
        counts17 = '{"crate/x": 10}\n'
        docs17 = '{"changelog": 1000, "drive_paths": {"docs/A.md": 2}}\n'
        (ws17 / "scripts").mkdir()
        (ws17 / "scripts" / "module_budget_baseline.json").write_text(caps17, encoding="utf-8")
        (ws17 / "scripts" / "test_surface_baseline.json").write_text(counts17, encoding="utf-8")
        (ws17 / "scripts" / "docs_hygiene_baseline.json").write_text(docs17, encoding="utf-8")
        sh(ws17, "add", "scripts")
        sh(ws17, "commit", "-q", "-m", "三本台账")
        sh(ws17, "push", "-q", "origin", "main")
        old17 = git(ws17, "rev-parse", "HEAD")[1].strip()
        clone17 = tmp / "clone17"
        sh(tmp, "clone", "-q", str(remote17), str(clone17))
        sh(clone17, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone17, "config", "user.email", "t@t")
        sh(clone17, "config", "user.name", "t")

        def push17(caps: str | None, counts: str | None, docs: str | None, message: str) -> None:
            """把三本台账一次写成给定内容并推上去（None = 删掉），其余文件保持更新前的样子。"""
            for rel, text in (("scripts/module_budget_baseline.json", caps),
                              ("scripts/test_surface_baseline.json", counts),
                              ("scripts/docs_hygiene_baseline.json", docs)):
                if text is None:
                    sh(clone17, "rm", "-q", "-f", rel)
                else:
                    (clone17 / rel).write_text(text, encoding="utf-8")
                    sh(clone17, "add", rel)
            sh(clone17, "commit", "-q", "-m", message)
            sh(clone17, "push", "-q", "origin", "main")

        push17(caps17.replace('"lines": 100', '"lines": 500'), counts17, docs17, "抬高行数上限")
        rc, out = run_main(["--check", "--repo-root", str(ws17)])
        check_at("check：台账倒退只报告不判红（读数不是门）",
                 (rc, "module_budget 行数上限抬高：a.rs 100 → 500" in out,
                  "--apply 会拒绝落地" in out), (0, True, True))
        rc, out = run_main(["--apply", "--repo-root", str(ws17)])
        check_at("apply：载荷台账更松 ⇒ 拒绝落地、HEAD 一动不动",
                 (rc, "拒绝落地" in out, "未落地" in out,
                  git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, True, old17))

        push17(caps17, counts17.replace('"crate/x": 10', '"crate/x": 5'), docs17, "计数改小")
        rc, out = run_main(["--apply", "--repo-root", str(ws17)])
        check_at("apply：测试计数改小 ⇒ 点名并拒绝落地",
                 (rc, "test_surface 测试计数改小：crate/x 10 → 5" in out,
                  git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

        push17(caps17, counts17, docs17.replace('"changelog": 1000', '"changelog": 500'),
               "字节下限降低")
        rc, out = run_main(["--apply", "--repo-root", str(ws17)])
        check_at("apply：CHANGELOG 字节下限降低 ⇒ 点名并拒绝落地",
                 (rc, "docs_hygiene CHANGELOG 字节下限降低：1000 → 500" in out,
                  git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

        push17(caps17, counts17, docs17.replace('"docs/A.md": 2', '"docs/A.md": 9'),
               "盘符路径上限抬高")
        rc, out = run_main(["--apply", "--repo-root", str(ws17)])
        check_at("apply：盘符路径上限抬高 ⇒ 点名并拒绝落地",
                 (rc, "docs_hygiene 盘符路径上限抬高：docs/A.md 2 → 9" in out,
                  git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

        push17(caps17, counts17, None, "删掉文档台账")
        rc, out = run_main(["--apply", "--repo-root", str(ws17)])
        check_at("apply：载荷把台账删了 ⇒ 棘轮没了，拒绝落地",
                 (rc, "载荷把这本台账删了" in out,
                  git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

        push17(caps17, "{不是 JSON\n", docs17, "台账写坏")
        rc, out = run_main(["--apply", "--repo-root", str(ws17)])
        check_at("apply：台账 JSON 读不懂 ⇒ fail-closed 拒绝落地",
                 (rc, "JSON 读不懂" in out,
                  git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

        push17('{"caps": "oops"}\n', counts17, docs17, "形状写坏")
        rc, out = run_main(["--apply", "--repo-root", str(ws17)])
        check_at("apply：台账形状读不懂 ⇒ 按最坏处理拒绝落地",
                 (rc, "module_budget 台账形状读不懂" in out,
                  git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

        push17(caps17.replace('"lines": 100', '"lines": 50'),
               counts17.replace('"crate/x": 10', '"crate/x": 12'),
               docs17.replace('"changelog": 1000', '"changelog": 1200')
                     .replace('"docs/A.md": 2', '"docs/A.md": 1'),
               "三本都收紧")
        rc, out = run_main(["--apply", "--repo-root", str(ws17)])
        check_at("apply：三本台账都收紧（净变化更严）⇒ 照常落地",
                 (rc, "没有比更新前更松" in out,
                  git(ws17, "rev-parse", "HEAD")[1].strip() != old17), (0, True, True))

        # 载荷编译门（--allow-payload-build）：默认关；开了才在隔离副本里跑 cargo check。
        # 它会执行载荷的 build.rs —— 这正是默认关的理由，所以旗标必须显式给。
        # 夹具的坏代码都得**能被 rustfmt 解析**（类型错，不是语法错）：否则 fmt 门先红，
        # 编译门根本轮不到，测的就不是编译门了。
        ws19, remote19 = tmp / "ws19", tmp / "remote19.git"
        mk_repo(ws19)
        with_remote(ws19, remote19)
        (ws19 / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "fu19"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (ws19 / "src").mkdir()
        (ws19 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        sh(ws19, "add", "Cargo.toml", "src/lib.rs")
        sh(ws19, "commit", "-q", "-m", "rust19")
        lock19 = subprocess.run(["cargo", "generate-lockfile"], cwd=ws19,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        check_at("编译门夹具的锁生成成功（零依赖，不需要网络）", lock19.returncode, 0)
        sh(ws19, "add", "Cargo.lock")
        sh(ws19, "commit", "-q", "-m", "lock19")
        sh(ws19, "push", "-q", "origin", "main")
        old19 = git(ws19, "rev-parse", "HEAD")[1].strip()
        clone19 = tmp / "clone19"
        sh(tmp, "clone", "-q", str(remote19), str(clone19))
        sh(clone19, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone19, "config", "user.email", "t@t")
        sh(clone19, "config", "user.name", "t")

        def push19(edit, message: str) -> None:
            """载荷侧改文件 → 提交 → 推上去；推完让被更新的检出自己 fetch 一次（--offline 才看得见）。"""
            edit(clone19)
            sh(clone19, "add", "-A")
            sh(clone19, "commit", "-q", "-m", message)
            sh(clone19, "push", "-q", "origin", "main")
            sh(ws19, "fetch", "-q", "origin")

        def lib19(text: str):
            return lambda c: (c / "src" / "lib.rs").write_text(text, encoding="utf-8")

        push19(lib19("pub fn f() {\n    let x: u32 = \"s\";\n}\n"),
               "载荷编不过（类型错，rustfmt 认得）")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws19)])
        check_at("不带旗标 ⇒ 没有编译门，编不过的载荷照落（默认关）",
                 (rc, "载荷编译" in out, git(ws19, "rev-parse", "HEAD")[1].strip() != old19),
                 (0, False, True))
        sh(ws19, "reset", "-q", "--hard", old19)
        rc, out = run_main(["--apply", "--offline", "--allow-payload-build",
                            "--repo-root", str(ws19)])
        check_at("带旗标 ⇒ 编译门红：不落地、HEAD 一动不动",
                 (rc, "门 载荷编译: 红" in out,
                  git(ws19, "rev-parse", "HEAD")[1].strip()), (1, True, old19))
        st19 = git(ws19, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--allow-payload-build",
                            "--repo-root", str(ws19)])
        check_at("--check 带旗标 ⇒ 编译门红判红，且零写入",
                 (rc, "门 载荷编译: 红" in out, git(ws19, "status", "--porcelain")[1]),
                 (1, True, st19))
        push19(lib19("pub fn f() {}\n"), "修好")
        rc, out = run_main(["--apply", "--offline", "--allow-payload-build",
                            "--repo-root", str(ws19)])
        check_at("载荷能编译 ⇒ 编译门绿并落地",
                 (rc, "门 载荷编译: 绿" in out,
                  git(ws19, "rev-parse", "HEAD")[1].strip() != old19), (0, True, True))

        def cfg19(c: pathlib.Path) -> None:
            (c / ".cargo").mkdir(exist_ok=True)
            (c / ".cargo" / "config.toml").write_text(
                '[build]\nrustc-wrapper = "no-such-wrapper-19"\n', encoding="utf-8")

        push19(cfg19, "载荷带会绊倒编译的 cargo 配置")
        rc, out = run_main(["--check", "--offline", "--allow-payload-build",
                            "--repo-root", str(ws19)])
        check_at("编译门先摘掉载荷 cargo 配置 ⇒ 照样绿（配置面由落地前那一步单独判）",
                 (rc, "门 载荷编译: 绿" in out, "副本隔离" in out), (0, True, True))

        def tests19(c: pathlib.Path) -> None:
            (c / ".cargo" / "config.toml").unlink()
            (c / "tests").mkdir(exist_ok=True)
            (c / "tests" / "t.rs").write_text(
                "#[test]\nfn t() {\n    let x: u32 = \"s\";\n}\n", encoding="utf-8")

        push19(tests19, "只有测试目标编不过")
        head19 = git(ws19, "rev-parse", "HEAD")[1].strip()
        rc, out = run_main(["--apply", "--offline", "--allow-payload-build",
                            "--repo-root", str(ws19)])
        check_at("只有测试目标编不过 ⇒ --all-targets 让编译门红",
                 (rc, "门 载荷编译: 红" in out,
                  git(ws19, "rev-parse", "HEAD")[1].strip()), (1, True, head19))
        anc19 = tmp / "anc19" / "sub"
        anc19.mkdir(parents=True)
        (tmp / "anc19" / ".cargo").mkdir()
        (tmp / "anc19" / ".cargo" / "config.toml").write_text("[build]\n", encoding="utf-8")
        check_at("副本祖先目录的 cargo 配置被点名（本机环境，不是载荷）",
                 (tmp / "anc19" / ".cargo" / "config.toml").as_posix()
                 in [pathlib.Path(p).as_posix() for p in ancestor_cargo_configs(anc19)], True)
        check_at("编译门 target 默认落在副本自己的暂存目录里（不与本机别的构建抢锁）",
                 build_target_dir(tmp / "stage19" / "quarantine"),
                 (tmp / "stage19" / "target", False))
        saved_shared = os.environ.get("TRIT_BUILD_TARGET_DIR")
        try:
            os.environ["TRIT_BUILD_TARGET_DIR"] = str(tmp / "shared19")
            check_at("TRIT_BUILD_TARGET_DIR ⇒ 改用指定的共享目录（回执明说可能等锁）",
                     build_target_dir(tmp / "stage19" / "quarantine"),
                     (tmp / "shared19", True))
        finally:
            if saved_shared is None:
                os.environ.pop("TRIT_BUILD_TARGET_DIR", None)
            else:
                os.environ["TRIT_BUILD_TARGET_DIR"] = saved_shared
        slow19 = tmp / "slow19"
        (slow19 / "src").mkdir(parents=True)
        (slow19 / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "slow19"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (slow19 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        saved_timeout = BUILD_TIMEOUT_SECS
        try:
            globals()["BUILD_TIMEOUT_SECS"] = 0.01
            rc_timeout, note_timeout = build_check(slow19, [], offline=True)
        finally:
            globals()["BUILD_TIMEOUT_SECS"] = saved_timeout
        check_at("编译门超时 ⇒ 按红处理并点名（没结论 ≠ 绿），进程树一起收掉",
                 (rc_timeout, "超时" in note_timeout), (1, True))

        # 追加型台账面：mutants 清单（按 name）与检查登记（按 id）。条目被删而它覆盖的代码还在
        # 载荷里 ⇒ 拦；连代码一起没了 ⇒ 合法删除，只报数；形状读不懂 ⇒ 只报数**不拦**
        # （拦了判定者永远学不到新形状，脏树不能改判定者、改了又变成「本地领先」）。
        ws20, remote20 = tmp / "ws20", tmp / "remote20.git"
        mk_repo(ws20)
        with_remote(ws20, remote20)
        (ws20 / "src").mkdir()
        (ws20 / "src" / "a.rs").write_text("fn a() {}\n", encoding="utf-8")
        (ws20 / "src" / "b.rs").write_text("fn b() {}\n", encoding="utf-8")
        (ws20 / "scripts" / "mutants").mkdir(parents=True)
        mutants20 = ('[{"name": "m1", "file": "src/a.rs"},'
                     ' {"name": "m2", "file": "src/b.rs"},'
                     ' {"name": "m3"}]\n')
        (ws20 / "scripts" / "mutants" / "x.json").write_text(mutants20, encoding="utf-8")
        (ws20 / ".agent" / "checks").mkdir(parents=True)
        registry20 = ('{"version": 1, "checks": ['
                      '{"id": "C001", "scope": ["src/a.rs"]},'
                      '{"id": "C002", "scope": ["src/gone/*.rs"]}]}\n')
        # 后面几个场景只动 C002 / 只动 mutants：C001 必须留着，否则它自己就成了「被删而代码还在」。
        registry20_keep = '{"version": 1, "checks": [{"id": "C001", "scope": ["src/a.rs"]}]}\n'
        (ws20 / ".agent" / "checks" / "registry.json").write_text(registry20, encoding="utf-8")
        sh(ws20, "add", "-A")
        sh(ws20, "commit", "-q", "-m", "追加型清单")
        sh(ws20, "push", "-q", "origin", "main")
        clone20 = tmp / "clone20"
        sh(tmp, "clone", "-q", str(remote20), str(clone20))
        sh(clone20, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone20, "config", "user.email", "t@t")
        sh(clone20, "config", "user.name", "t")

        def push20(mutants_text: str | None, registry_text: str | None, message: str,
                   drop: tuple[str, ...] = ()) -> None:
            """把两份清单写成给定内容（None = 删掉）并推上去，可再删几个被覆盖的文件。"""
            for rel, text in (("scripts/mutants/x.json", mutants_text),
                              (".agent/checks/registry.json", registry_text)):
                if text is None:
                    sh(clone20, "rm", "-q", "-f", rel)
                else:
                    (clone20 / rel).write_text(text, encoding="utf-8")
                    sh(clone20, "add", rel)
            for rel in drop:
                sh(clone20, "rm", "-q", "-f", rel)
            sh(clone20, "commit", "-q", "-m", message)
            sh(clone20, "push", "-q", "origin", "main")

        push20('[{"name": "m2", "file": "src/b.rs"}, {"name": "m3"}]\n', registry20, "删掉 m1")
        head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
        rc, out = run_main(["--check", "--repo-root", str(ws20)])
        check_at("check：追加型清单被删条目只报告不判红（读数不是门）",
                 (rc, "条目被删而它覆盖的代码还在载荷里：m1" in out,
                  "--apply 会拒绝落地" in out), (0, True, True))
        rc, out = run_main(["--apply", "--repo-root", str(ws20)])
        check_at("apply：删掉还覆盖现存代码的条目 ⇒ 拒绝落地、HEAD 一动不动",
                 (rc, "拒绝落地" in out, "未落地" in out,
                  git(ws20, "rev-parse", "HEAD")[1].strip()), (1, True, True, head20))
        rc, out = run_main(["--apply", "--allow-ledger-drop", "--repo-root", str(ws20)])
        check_at("--allow-ledger-drop ⇒ 放行并落地（回执照样点名）",
                 (rc, "放行" in out, git(ws20, "rev-parse", "HEAD")[1].strip() != head20),
                 (0, True, True))

        head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
        push20('[{"name": "m2", "file": "src/b.rs"}]\n', registry20, "删掉 m3")
        rc, out = run_main(["--apply", "--repo-root", str(ws20)])
        check_at("apply：删掉判不出覆盖面的条目 ⇒ 按最坏处理拒绝落地",
                 (rc, "判不出它还覆盖不覆盖现存代码：m3" in out,
                  git(ws20, "rev-parse", "HEAD")[1].strip()), (1, True, head20))

        head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
        push20('[{"name": "m3"}]\n', registry20, "m2 连同 src/b.rs 一起删",
               drop=("src/b.rs",))
        rc, out = run_main(["--apply", "--repo-root", str(ws20)])
        check_at("apply：条目连同它覆盖的文件一起没了 ⇒ 合法删除，只报数并落地",
                 (rc, "合法删除" in out, "没有覆盖面被悄悄删掉" in out,
                  git(ws20, "rev-parse", "HEAD")[1].strip() != head20), (0, True, True, True))

        head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
        push20('[{"name": "m3"}]\n',
               '{"version": 1, "checks": [{"id": "C002", "scope": ["src/gone/*.rs"]}]}\n',
               "删掉 C001")
        rc, out = run_main(["--apply", "--repo-root", str(ws20)])
        check_at("apply：检查登记被删而它 scope 里的文件还在 ⇒ 拒绝落地",
                 (rc, "条目被删而它覆盖的代码还在载荷里：C001" in out,
                  git(ws20, "rev-parse", "HEAD")[1].strip()), (1, True, head20))

        head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
        push20('[{"name": "m3"}]\n', registry20_keep, "删掉 C002")
        rc, out = run_main(["--apply", "--repo-root", str(ws20)])
        check_at("apply：登记的 scope 在载荷里已经没有文件 ⇒ 合法删除并落地",
                 (rc, "合法删除" in out, git(ws20, "rev-parse", "HEAD")[1].strip() != head20),
                 (0, True, True))

        head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
        push20('{"oops": 1}\n', registry20_keep, "清单形状改了")
        rc, out = run_main(["--apply", "--repo-root", str(ws20)])
        check_at("apply：清单形状读不懂 ⇒ 只报数不拦（拦了就把更新路径锁死）",
                 (rc, "载荷把清单形状改了" in out,
                  git(ws20, "rev-parse", "HEAD")[1].strip() != head20), (0, True, True))

        head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
        push20('[{"name": "m3"}, {"name": "m4", "file": "src/a.rs"}]\n',
               registry20_keep, "追加一条 m4")
        rc, out = run_main(["--apply", "--repo-root", str(ws20)])
        check_at("apply：追加条目不算倒退 ⇒ 照常落地",
                 (rc, git(ws20, "rev-parse", "HEAD")[1].strip() != head20), (0, True))

        head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
        push20(None, registry20_keep, "整份 mutants 清单删了")
        rc, out = run_main(["--apply", "--repo-root", str(ws20)])
        check_at("apply：整份清单被删而它覆盖的代码还在 ⇒ 逐条点名并拒绝落地",
                 (rc, "条目被删而它覆盖的代码还在载荷里：m4" in out,
                  git(ws20, "rev-parse", "HEAD")[1].strip()), (1, True, head20))

        # 单实例锁 + 更新台账：两者都落在仓库外（audit root），锁带 pid 与死活判定，
        # 台账 append-only（start 行写不进去就不落地，end 行写不进去只大声报）。
        def mk_pair(name: str, setup=None) -> tuple[pathlib.Path, pathlib.Path, pathlib.Path]:
            ws_x, remote_x = tmp / name, tmp / (name + ".git")
            mk_repo(ws_x)
            if setup is not None:
                setup(ws_x)
                sh(ws_x, "add", "-A")
                sh(ws_x, "commit", "-q", "-m", name + " setup")
            with_remote(ws_x, remote_x)
            clone_x = tmp / ("clone-" + name)
            sh(tmp, "clone", "-q", str(remote_x), str(clone_x))
            sh(clone_x, "checkout", "-q", "-B", "main", "origin/main")
            sh(clone_x, "config", "user.email", "t@t")
            sh(clone_x, "config", "user.name", "t")
            return ws_x, remote_x, clone_x

        def push_from(clone_x: pathlib.Path, ws_x: pathlib.Path, edit, message: str) -> None:
            """载荷侧改文件 → 提交 → 推上去；推完让被更新的检出自己 fetch（--offline 才看得见）。"""
            edit(clone_x)
            sh(clone_x, "add", "-A")
            sh(clone_x, "commit", "-q", "-m", message)
            sh(clone_x, "push", "-q", "origin", "main")
            sh(ws_x, "fetch", "-q", "origin")

        def loose_count(ws_x: pathlib.Path) -> int:
            return int(git(ws_x, "count-objects", "-v")[1].splitlines()[0].split()[1])

        ws21, _remote21, clone21 = mk_pair("ws21")
        push_from(clone21, ws21,
                  lambda c: (c / "n21.txt").write_text("n\n", encoding="utf-8"), "next21")
        lock21, hist21 = lock_path(ws21), history_path(ws21)
        head21 = git(ws21, "rev-parse", "HEAD")[1].strip()

        def write_lock21(pid: int, host: str) -> None:
            lock21.parent.mkdir(parents=True, exist_ok=True)
            lock21.write_text(json.dumps({"pid": pid, "host": host, "branch": "main",
                                          "started": _now(), "token": "other"},
                                         ensure_ascii=False), encoding="utf-8")

        def rows21() -> list[dict]:
            # 台账不存在要返回空集，不能在这里炸：辅助函数一抛 FileNotFoundError，
            # 自测就在断言点名之前崩掉，变异门只能记成「崩溃判红」而非断言钉住。
            if not hist21.is_file():
                return []
            return [json.loads(line) for line in
                    hist21.read_text(encoding="utf-8").splitlines() if line.strip()]

        write_lock21(os.getpid(), _host())
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
        check_at("单实例锁：别的会话还活着 ⇒ 拒绝落地、HEAD 不动、锁也不动",
                 (rc, "另一个会话正在更新" in out,
                  git(ws21, "rev-parse", "HEAD")[1].strip(), lock21.is_file()),
                 (1, True, head21, True))

        dead21 = subprocess.Popen([sys.executable, "-c", "pass"])
        dead21.wait()
        # Windows 上进程退出后只要还有句柄没关，pid 仍判成活着（OpenProcess 照样成功）⇒
        # 先关句柄；万一还是判活，就扫一个确实没有进程的 pid（残留锁要的只是「pid 不在」）。
        handle21 = getattr(dead21, "_handle", None)
        if handle21 is not None and hasattr(handle21, "Close"):
            handle21.Close()
        dead_pid21 = dead21.pid if not _pid_alive(dead21.pid) else next(
            pid for pid in range(4_000_000, 4_000_200, 4) if not _pid_alive(pid))
        write_lock21(dead_pid21, _host())
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
        check_at("单实例锁：pid 已死 ⇒ 接管残留锁（回执点名）并照常落地，用完即删",
                 (rc, "接管" in out, git(ws21, "rev-parse", "HEAD")[1].strip() != head21,
                  lock21.exists()), (0, True, True, False))

        check_at("更新台账：一次 --apply 追加 start/end 两行，落在仓库外（仓库里没有台账文件）",
                 ([row["phase"] for row in rows21()], hist21.parent == stable_base(),
                  (ws21 / "self-update-history.jsonl").exists()),
                 (["start", "end"], True, False))
        check_at("更新台账：end 行记 rc / old→new / head / 门回执",
                 (rows21()[-1]["rc"], rows21()[-1]["old"] == head21, bool(rows21()[-1]["new"]),
                  rows21()[-1]["head"] != head21,
                  any("已快进到" in line for line in rows21()[-1]["lines"])),
                 (0, True, True, True, True))
        check_at("更新台账：start 行记分支与这次带的放行旗标",
                 (rows21()[0]["branch"], "--offline" in rows21()[0]["flags"],
                  rows21()[0]["repo"].endswith("ws21")), ("main", True, True))

        write_lock21(os.getpid(), _host())
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws21)])
        check_at("--check：别的会话在更新 ⇒ 只报数、不抢锁、rc 不变、台账不多写",
                 (rc, "另一个会话正在更新" in out, lock21.is_file(), len(rows21())),
                 (0, True, True, 2))

        lock21.write_text("not json", encoding="utf-8")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
        check_at("单实例锁：读不懂 ⇒ 按最坏处理拒绝并给路径（判不出死活 ≠ 没有别的会话）",
                 (rc, "读不懂" in out, str(lock21) in out, len(rows21())), (1, True, True, 2))

        write_lock21(os.getpid(), "other-host-21")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
        check_at("单实例锁：别的机器写的 ⇒ 判不出死活拒绝", (rc, "别的机器" in out), (1, True))
        lock21.unlink()

        push_from(clone21, ws21,
                  lambda c: (c / "n21b.txt").write_text("n\n", encoding="utf-8"), "next21b")
        head21b = git(ws21, "rev-parse", "HEAD")[1].strip()
        rc, out = run_main(["--apply", "--offline", "--no-history", "--repo-root", str(ws21)])
        check_at("--no-history：不写台账也照常落地，台账行数不变",
                 (rc, git(ws21, "rev-parse", "HEAD")[1].strip() != head21b, len(rows21())),
                 (0, True, 2))

        push_from(clone21, ws21,
                  lambda c: (c / "n21c.txt").write_text("n\n", encoding="utf-8"), "next21c")
        head21c = git(ws21, "rev-parse", "HEAD")[1].strip()
        hist21.unlink()
        hist21.mkdir()
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
        check_at("更新台账 start 行写不进去 ⇒ 不落地（这次更新会没记录），锁也放掉",
                 (rc, "更新台账写不进去" in out, "不落地" in out,
                  git(ws21, "rev-parse", "HEAD")[1].strip(), lock21.exists()),
                 (1, True, True, head21c, False))
        hist21.rmdir()

        # 分叉时的对齐预演：审 merge(本地, origin) 的结果树（载荷＋本地提交），判定者仍是当前树；
        # 合并树写进仓库外的临时对象库 ⇒ 仓库零写入；读数不是门，分叉照旧 rc1。
        def stub_gate(marker: str) -> str:
            return ("import pathlib, sys\n"
                    f"sys.exit(1 if pathlib.Path({marker!r}).exists() else 0)\n")

        def gate_setup(marker: str):
            def setup(w: pathlib.Path) -> None:
                (w / "scripts").mkdir(parents=True, exist_ok=True)
                (w / "scripts" / "docs_hygiene.py").write_text(stub_gate(marker),
                                                             encoding="utf-8")
            return setup

        ws22, _remote22, clone22 = mk_pair("ws22", gate_setup("local_only.txt"))
        push_from(clone22, ws22,
                  lambda c: (c / "payload_clean.txt").write_text("p\n", encoding="utf-8"),
                  "payload22")
        (ws22 / "local_only.txt").write_text("l\n", encoding="utf-8")
        sh(ws22, "add", "-A")
        sh(ws22, "commit", "-q", "-m", "local22")
        status22 = git(ws22, "status", "--porcelain")[1]
        head22, loose22 = git(ws22, "rev-parse", "HEAD")[1].strip(), loose_count(ws22)
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws22)])
        check_at("分叉不带旗标 ⇒ 只有拒绝，没有预演", (rc, "对齐预演" in out), (1, False))
        rc, out = run_main(["--check", "--offline", "--align-preview", "--repo-root", str(ws22)])
        check_at("对齐预演：本地侧的红读得到（合并树含本地提交），分叉照旧 rc1",
                 (rc, "审的是 merge(本地, origin)" in out, "会红：docs_hygiene.py" in out,
                  git(ws22, "status", "--porcelain")[1]), (1, True, True, status22))
        check_at("对齐预演：仓库零写入（对象库 / refs / 工作区都不动）",
                 (loose_count(ws22), git(ws22, "rev-parse", "HEAD")[1].strip()),
                 (loose22, head22))

        ws23, _remote23, clone23 = mk_pair("ws23", gate_setup("payload_only.txt"))
        push_from(clone23, ws23,
                  lambda c: (c / "payload_only.txt").write_text("p\n", encoding="utf-8"),
                  "payload23")
        (ws23 / "harmless.txt").write_text("h\n", encoding="utf-8")
        sh(ws23, "add", "-A")
        sh(ws23, "commit", "-q", "-m", "local23")
        rc, out = run_main(["--check", "--offline", "--align-preview", "--repo-root", str(ws23)])
        check_at("对齐预演：载荷侧的红也读得到（合并树含载荷）",
                 (rc, "会红：docs_hygiene.py" in out), (1, True))

        ws24, _remote24, clone24 = mk_pair("ws24", gate_setup("never.txt"))
        push_from(clone24, ws24,
                  lambda c: (c / "README.md").write_text("remote24\n", encoding="utf-8"),
                  "payload24")
        (ws24 / "README.md").write_text("local24\n", encoding="utf-8")
        sh(ws24, "add", "-A")
        sh(ws24, "commit", "-q", "-m", "local24")
        rc, out = run_main(["--check", "--offline", "--align-preview", "--repo-root", str(ws24)])
        check_at("对齐预演：两边改同一处 ⇒ 报冲突、不跑门（满树冲突标记不能当门读数）",
                 (rc, "有冲突" in out, "门 docs_hygiene.py" not in out), (1, True, True))

        ws25, _remote25, clone25 = mk_pair("ws25", gate_setup("never.txt"))
        push_from(clone25, ws25,
                  lambda c: (c / "p25.txt").write_text("p\n", encoding="utf-8"), "payload25")
        (ws25 / "l25.txt").write_text("l\n", encoding="utf-8")
        sh(ws25, "add", "-A")
        sh(ws25, "commit", "-q", "-m", "local25")
        loose25 = loose_count(ws25)
        rc, out = run_main(["--check", "--offline", "--align-preview", "--repo-root", str(ws25)])
        check_at("对齐预演：合并后门全绿 ⇒ 明说全绿，但分叉照旧 rc1（预演不是门）",
                 (rc, "对齐预演结论：合并后门全绿" in out, loose_count(ws25)),
                 (1, True, loose25))

        # 回执编码：python 门子进程按 PYTHONIOENCODING=utf-8 写，判定者先按 utf-8 解、
        # 解不动再按本机首选编码回退（中文 Windows 上子进程默认 cp936）。
        def echo_setup(w: pathlib.Path) -> None:
            (w / "scripts").mkdir(parents=True, exist_ok=True)
            (w / "scripts" / "docs_hygiene.py").write_text(
                "import os\nprint('PYTHONIOENCODING=' + os.environ.get('PYTHONIOENCODING', '<none>'))\n",
                encoding="utf-8")

        ws26, _remote26, _clone26 = mk_pair("ws26", echo_setup)
        # 先把 PYTHONIOENCODING 从本进程环境里摘掉：门跑在带这个变量的环境里（变异门的分片就是这么起的），
        # 不摘的话子进程靠继承也拿得到，_gate_env() 被拆掉也照样绿。
        saved_ioenc = os.environ.pop("PYTHONIOENCODING", None)
        try:
            rc, out = run_main(["--check", "--offline", "--repo-root", str(ws26)])
        finally:
            if saved_ioenc is not None:
                os.environ["PYTHONIOENCODING"] = saved_ioenc
        check_at("python 门带 PYTHONIOENCODING=utf-8（子进程不再按 cp936 写回执）",
                 (rc, "PYTHONIOENCODING=utf-8" in out), (0, True))
        check_at("回执解码：解不动的字节不炸栈（按本机首选编码回退）",
                 _decode(b"\x80abc").endswith("abc"), True)
        check_at("回执解码：非 utf-8 字节按本机首选编码解回来（中文回执不再变乱码）",
                 _decode("门绿".encode(locale.getpreferredencoding(False) or "utf-8")), "门绿")

        # 编译门分级：check（默认）/ clippy（-D warnings）/ nextest（真跑载荷测试代码）。
        LIB27 = ("pub fn f() {}\n\n#[cfg(test)]\nmod tests {\n    #[test]\n    fn t() {}\n}\n")

        def have_nextest(cwd: pathlib.Path) -> bool:
            """本机能不能跑 `cargo nextest`：探不到就按「没有」，让断言换形状而不是判红。"""
            try:
                return subprocess.run(["cargo", "nextest", "--version"], cwd=str(cwd),
                                      stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                      timeout=180).returncode == 0
            except (OSError, subprocess.SubprocessError):
                return False

        def crate_setup(w: pathlib.Path) -> None:
            (w / "src").mkdir(parents=True, exist_ok=True)
            (w / "Cargo.toml").write_text(
                chr(10).join(["[package]", 'name = "lv27"', 'version = "0.1.0"',
                              'edition = "2021"', ""]), encoding="utf-8")
            (w / "src" / "lib.rs").write_text(LIB27, encoding="utf-8")
            lock27 = subprocess.run(["cargo", "generate-lockfile"], cwd=w,
                                    stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            if lock27.returncode != 0:
                raise RuntimeError("cargo generate-lockfile: "
                                   + lock27.stdout.decode("utf-8", "replace"))

        check_at("编译门档位：check / clippy / nextest 各拼对命令（clippy 带 -D warnings）",
                 (build_cmd("check", True, False), build_cmd("clippy", True, True),
                  build_cmd("nextest", False, False)),
                 (["cargo", "check", "--workspace", "--all-targets", "--locked"],
                  ["cargo", "clippy", "--workspace", "--all-targets", "--locked", "--offline",
                   "--", "-D", "warnings"],
                  ["cargo", "nextest", "run", "--workspace"]))

        ws27, _remote27, clone27 = mk_pair("ws27", crate_setup)
        push_from(clone27, ws27,
                  lambda c: (c / "src" / "lib.rs").write_text(
                      LIB27.replace("pub fn f() {}", "pub fn g() {}"), encoding="utf-8"),
                  "payload27")
        rc, out = run_main(["--check", "--offline", "--payload-build", "clippy",
                            "--repo-root", str(ws27)])
        check_at("编译门档位 clippy：真跑 cargo clippy（带 -D warnings）且干净 ⇒ 绿",
                 (rc, "编译门档位：clippy（cargo clippy --workspace --all-targets" in out,
                  "门 载荷编译: 绿" in out), (0, True, True))
        rc, out = run_main(["--check", "--offline", "--payload-build", "nextest",
                            "--repo-root", str(ws27)])
        # `cargo-nextest` 不是跑自测的机器上保证有的东西（GitHub runner 就没装）。断言一旦假设它
        # 在，基线自测就会在那类机器上判红，而基线红 ⇒ 变异门一个变异都不给判决（先审后落拒的是自己）。
        # 所以装了钉「真跑且绿」，没装钉「档位起不来按红」，两种形状都验、不靠环境蒙。
        if have_nextest(ws27):
            check_at("编译门档位 nextest：真跑载荷的测试代码且全过 ⇒ 绿",
                     (rc, "编译门档位：nextest（cargo nextest run --workspace" in out,
                      "门 载荷编译: 绿" in out), (0, True, True))
        else:
            check_at("编译门档位 nextest：本机没有 cargo-nextest ⇒ 档位起不来按红（没跑过不等于绿）",
                     (rc, "编译门档位：nextest（cargo nextest run --workspace" in out,
                      "门 载荷编译: 绿" not in out), (1, True, True))
        rc, out = run_main(["--check", "--offline", "--payload-build", "bogus",
                            "--repo-root", str(ws27)])
        check_at("--payload-build 档位写错 ⇒ 用法错 rc2，一个门都不跑",
                 (rc, "check/clippy/nextest" in out, "门 " not in out), (2, True, True))

        # —— Lean 门：落地后按证明域跑 lake build + 对齐（lake 用桩，不依赖本机 elan）——
        def lean_setup(root_x: pathlib.Path) -> None:
            (root_x / "lean").mkdir(exist_ok=True)
            (root_x / "lean" / "lakefile.lean").write_text("-- stub\n", encoding="utf-8")
            (root_x / ".github").mkdir(exist_ok=True)
            (root_x / ".github" / "lean-scope.txt").write_text("lean/**\n", encoding="utf-8")
            (root_x / "scripts").mkdir(exist_ok=True)
            shutil.copyfile(pathlib.Path(__file__).resolve().parent / "lean_scope.py",
                            root_x / "scripts" / "lean_scope.py")
            (root_x / "scripts" / "lean_align.py").write_text(
                "import sys\nprint('align ok')\nsys.exit(0)\n", encoding="utf-8")

        wsLean, _remote28, cloneLean = mk_pair("wsLean", lean_setup)
        lake_stub_lean = tmp / "lake_stub_lean.py"

        def write_lake_lean(code: int) -> None:
            lake_stub_lean.write_text(f"import sys\nprint('lake stub')\nsys.exit({code})\n",
                                   encoding="utf-8")

        write_lake_lean(0)
        saved_lake = os.environ.get("TRIT_LAKE_BIN")
        os.environ["TRIT_LAKE_BIN"] = f'"{sys.executable}" "{lake_stub_lean}"'
        try:
            push_from(cloneLean, wsLean,
                      lambda c: (c / "README.md").write_text("n28\n", encoding="utf-8"), "readme28")
            rc, out = run_main(["--apply", "--offline", "--repo-root", str(wsLean)])

            check_at("Lean 门：未触碰证明域 ⇒ 跳过并明说",
                     (rc, "未触碰证明域" in out), (0, True))

            push_from(cloneLean, wsLean,
                      lambda c: (c / "lean" / "N28.lean").write_text("-- n\n", encoding="utf-8"),
                      "lean28")
            rc, out = run_main(["--apply", "--offline", "--repo-root", str(wsLean)])
            check_at("Lean 门：触碰证明域 ⇒ 落地后 lake build + 对齐都跑且绿",
                     (rc, "门 Lean lake build: 绿" in out, "门 Lean lean_align.py: 绿" in out),
                     (0, True, True))

            write_lake_lean(1)
            oldLean = git(wsLean, "rev-parse", "HEAD")[1].strip()
            push_from(cloneLean, wsLean,
                      lambda c: (c / "lean" / "N28b.lean").write_text("-- n\n", encoding="utf-8"),
                      "lean28b")
            rc, out = run_main(["--apply", "--offline", "--repo-root", str(wsLean)])
            check_at("Lean 门：lake build 红 ⇒ rc1 且默认回滚到旧 SHA",
                     (rc, "FAIL Lean 门红" in out,
                      git(wsLean, "rev-parse", "HEAD")[1].strip()), (1, True, oldLean))

            write_lake_lean(0)
            rc, out = run_main(["--apply", "--offline", "--no-lean", "--repo-root", str(wsLean)])
            check_at("Lean 门：--no-lean 明说没证明并照落",
                     (rc, "Lean 门：--no-lean ⇒ 不跑" in out,
                      git(wsLean, "rev-parse", "HEAD")[1].strip()
                      == git(wsLean, "rev-parse", "origin/main")[1].strip()), (0, True, True))
        finally:
            if saved_lake is None:
                os.environ.pop("TRIT_LAKE_BIN", None)
            else:
                os.environ["TRIT_LAKE_BIN"] = saved_lake

    say(f"self_update self-test: {total - len(failures)}/{total} passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))