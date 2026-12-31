#!/usr/bin/env python3
"""self_update 策略面：审面门清单、载荷 cargo 配置判据、只读门与 fmt 计划。"""

from __future__ import annotations

import json
import locale
import os
import pathlib
import re
import subprocess
import sys

try:
    import tomllib
except ImportError:
    tomllib = None  # type: ignore[assignment]

from self_update_common import git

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
                "stale_refs.py", "god_object_surface_nonrust.py", "wgsl_lean_align.py", "ternary_bias_audit.py", "other_languages_gate.py", "docs_translation_gate.py", "trit_parity_proof_gate.py")
GATE_EXEMPT = {
    "semantics_drift.py": "CI 传 --bin target/release/trit 才有读数；审面零参数无法构建/运行",
    "mcp_smoke.py": "CI 先 cargo build 再真起 mcp 子进程才有读数；审面零参数既不能构建也不能起进程",
    # —— CI 只跑它的自测参数（工具自测），它本身不是判定门 ⇒ 没有门读数可对齐 ——
    "autoflow.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
    "deps.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
    "dev.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
    "gitflow.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
    "green_audit.py": "CI 只跑 --self\u002dtest，且判它要 PR 号（审面只会零参数调用）",
    "merge_forensics.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
    "oops.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
    "release.py": "CI 只跑 --self\u002dtest；真跑会写 tag/CHANGELOG ⇒ 判定者不许写盘",
    "release_preflight.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
    "release_size.py": "CI 的 fast 层只跑 --self\u002dtest 与 validate（基线格式校验）；真体积门要构建产物路径，只在 release.yml 三平台 build 里有读数",
    "release_verify.py": "CI 在 guard 只跑 --self\u002dtest；真校验要 GitHub API / 发布资产目录（tag 签名与 SHA256SUMS），不在审面里",
    "snapshot.py": "CI 只跑 --self\u002dtest；真跑会建快照目录 ⇒ 判定者不许写盘",
    "sync_handoff_snapshot.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
    "vendor.py": "CI 只跑 --self\u002dtest；真跑会往仓里落 vendor/ ⇒ 判定者不许写盘",
    "worktree_guard.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
    "wt_target.py": "CI 只跑 --self\u002dtest，工具自测不是判定门",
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
                            "CI 每轮跑 --self\u002dtest 与主检查（lean.yml），落地后由 Lean 门在同一棵树上补证",
    "proof_touch_guard.py": "依赖仓库 git 历史（base 快照）、触碰者身份与本地审计日志；零参数形态不是判定门。"
                             "CI 每轮跑 --self\u002dtest / --verify，PR 上用 FETCH_HEAD 跑主判定"
                             "（lean.yml / verus.yml / kani.yml 各跑本域），落地后由对应证明门在同一棵树上补证",
    "lean_choice_free.py": "要 `lake env lean` 对已编译的目标模块跑 #print axioms，"
                           "审面里既没有 Lean 工具链也不构建载荷；CI 在 lean.yml 的 Build Lean proofs 之后常驻跑",
    "lean_engine_matrix.py": "只读校验矩阵、文档同步与载荷自己的棘轮基线"
                             "（scripts/lean_engine_matrix_baseline.json）；审副本里 scripts/ 会被判定者整份盖掉，"
                             "拿判定者基线判载荷会误杀。CI 每轮跑 --self\u002dtest 与 --verify（lean.yml）",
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
