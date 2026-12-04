#!/usr/bin/env python3
"""一键更新：--check 预检 + 门读数（零写入）；--apply 先审后落 + 门红默认自动回滚。

用法：
  python scripts/self_update.py --check [--offline] [--base main] [--repo-root <路径>]
                        [--deps-report|--no-deps-report]
  python scripts/self_update.py --apply [--offline] [--base main] [--keep-on-red]
                        [--allow-payload-cargo-config] [--refresh-ledgers]
                        [--deps-report|--no-deps-report]
  python scripts/self_update.py --self-test

口径（docs/engineering/AUTO-UPDATE.md §2/§4）：
  - 预检：非 detached HEAD；工作区干净（脏 ⇒ rc1，点名脏条目）；
  - fetch origin <base>（--offline 跳过）；fetch 失败 ⇒ rc1（看不见不等于没有）；
  - 分类：已最新 / 可快进 / 本地领先 / 分叉（分叉 ⇒ rc1，打印旧 SHA、新 SHA、分叉点）；
  - 门读数：只读门逐条跑（cargo fmt --check + 存在的 python 门），红 ⇒ rc1；
  - 载荷 cargo 配置面：新树里被跟踪的 `.cargo/config{,.toml}` 与更新前逐字节不同 ⇒ 点名文件与
    「由载荷决定跑什么程序 / 从哪取源」的键并**拒绝落地**（`--allow-payload-cargo-config` 才落，
    落地回执记一行「未隔离」）；审副本时那份配置在跑任何门之前就被摘除，门永远读不到载荷的 cargo 配置；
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

import json
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

try:
    import tomllib
except ImportError:
    tomllib = None  # type: ignore[assignment]

GATE_SCRIPTS = ("module_budget.py", "test_surface.py", "docs_hygiene.py",
                "doc_pointers.py", "hazard_gate.py", "layers.py")
CARGO_CONFIG_NAMES = ("config", "config.toml")
_EXEC_PARTS = ("runner", "rustc-wrapper", "rustdoc-wrapper", "rustflags")
_REDIRECT_HEADS = ("source", "sources", "registries", "registry", "patch")
_RISKY_ENV = re.compile(r"^(RUSTC|CARGO_|LD_|DYLD_|PATH$)")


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


def run_cmd(cmd: list[str], cwd: pathlib.Path) -> tuple[int, str]:
    """跑一条外部命令；程序起不来也算红（没跑过不等于绿），但不炸栈。"""
    try:
        proc = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    except OSError as exc:
        return 127, f"未执行（起不来：{exc}）"
    return proc.returncode, proc.stdout.decode("utf-8", "replace").strip()


def fmt_check(root: pathlib.Path) -> tuple[int, str]:
    """逐包跑 `cargo fmt --check`，返回 (rc, 末行读数)。

    为什么不是 `cargo fmt --all -- --check`：`--all` 会把所有包（含 `third_party` 的
    路径依赖）的文件拼进 cargo-fmt 的调用，在 Windows 的隔离副本里会撞
    `os error 206（文件名或扩展名太长）`。实测同一棵树：`rustfmt` 单文件与
    `cargo fmt -p <包>` 逐包都绿，`--all` 在长根下必红（A468）。逐包跑保住覆盖面
    （每个包都过一遍），又把每次调用的路径集合压小。
    """
    rc, out = run_cmd(["cargo", "metadata", "--no-deps", "--format-version", "1"], root)
    if rc != 0:
        tail = out.splitlines()[-1][:160] if out else ""
        return rc, f"cargo metadata 失败：{tail}"
    try:
        names = [str(pkg.get("name", "")) for pkg in json.loads(out).get("packages", [])]
    except json.JSONDecodeError as exc:
        return 1, f"cargo metadata 输出解不开（{exc}）"
    names = [name for name in names if name]
    if not names:
        return 1, "workspace 里没有包（空集不是绿）"
    red: list[str] = []
    detail = ""
    for name in names:
        rc_pkg, out_pkg = run_cmd(["cargo", "fmt", "-p", name, "--", "--check"], root)
        if rc_pkg != 0:
            red.append(name)
            if not detail:
                detail = out_pkg.splitlines()[-1][:120] if out_pkg else ""
    if red:
        return 1, f"{len(red)}/{len(names)} 个包红：{', '.join(red[:5])}；{detail}"
    return 0, f"{len(names)} 个包全绿"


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
            rc, out = run_cmd(cmd, payload)
        tail = out.splitlines()[-1] if out else ""
        lines.append(f"门 {name}: {'绿' if rc == 0 else '红'}（rc={rc}）{tail[:120]}")
        if rc != 0:
            red.append(name)
    for name in unjudged:
        lines.append(f"门 {name}: 未审（脚本只在被审树里 ⇒ 判定者不取载荷，本次不执行）")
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
        rc, out = run_cmd([sys.executable, str(path), "--update"], root)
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
          deps_report_flag: bool = False) -> tuple[int, list[str]]:
    rc, lines, state = precheck(root, offline, base)
    if rc != 0:
        return rc, lines
    cargo_surface_note(root, state, lines, apply_mode=False)
    if deps_report_flag:
        deps_report(root, lines, offline)
    red = run_gates(root, lines)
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


def audit_root() -> pathlib.Path:
    """隔离副本的落点：Windows 上优先短根，`TRIT_AUDIT_ROOT` 可覆盖。

    为什么不是 `tempfile.mkdtemp()` 了事：`%TEMP%` 常是
    `C:\\Users\\<长用户名>\\AppData\\Local\\Temp`——副本根再套 `quarantine/` 与
    `crates/<crate>/tests/...` 之后就能撞上 Windows 的 260 字符上限，`cargo fmt --check`
    报 `os error 206（文件名或扩展名太长）`。那是路径红，不是代码红：同一棵树在
    `D:\\KF\\trit-wspace-wt` 下跑同样的命令是绿的（2026-12-03 A462 实测）。
    所以副本根固定成 `<系统盘>:\\trit-audit`，前缀只留 `su-`；建不出来才回落到 temp。
    """
    override = os.environ.get("TRIT_AUDIT_ROOT", "").strip()
    base: pathlib.Path | None = pathlib.Path(override) if override else None
    if base is None and os.name == "nt":
        base = pathlib.Path(os.environ.get("SystemDrive", "C:") + "\\trit-audit")
    if base is None:
        return pathlib.Path(tempfile.mkdtemp(prefix="trit-self-update-"))
    try:
        base.mkdir(parents=True, exist_ok=True)
        return pathlib.Path(tempfile.mkdtemp(prefix="su-", dir=str(base)))
    except OSError:
        return pathlib.Path(tempfile.mkdtemp(prefix="trit-self-update-"))


def quarantine(root: pathlib.Path, sha: str) -> tuple[pathlib.Path | None, str]:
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
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if proc.returncode != 0:
        shutil.rmtree(staging, ignore_errors=True)
        return None, proc.stdout.decode("utf-8", "replace").strip()[-200:]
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


def apply(root: pathlib.Path, offline: bool, base: str, keep_on_red: bool = False,
          allow_payload_cargo_config: bool = False, refresh_ledgers_flag: bool = False,
          deps_report_flag: bool = False) -> tuple[int, list[str]]:
    """落地：先审后落 —— 隔离副本里用更新前的门脚本审新树，绿了才快进 + 依赖 fetch。"""
    rc, lines, state = precheck(root, offline, base)
    if rc != 0:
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
    q, err = quarantine(root, state["new"])
    if q is None:
        return 1, lines + [f"FAIL 隔离副本建不起来（{err}）⇒ 不落地：没审过不等于绿"]
    lines.append(f"先审后落：在隔离副本里用更新前的门脚本审 {state['new'][:12]}")
    red = run_gates(q, lines, judge=root)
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
            "[--deps-report|--no-deps-report] [--repo-root <路径>]")
        return 2
    if apply_mode and "--keep-on-red" in argv:
        say("提示：--keep-on-red ⇒ 门红/落地后失败时保留新树，只打印回滚命令")
    if apply_mode and "--allow-payload-cargo-config" in argv:
        say("提示：--allow-payload-cargo-config ⇒ 载荷的 cargo 配置照落，回执记「未隔离」")
    if apply_mode and "--refresh-ledgers" in argv:
        say("提示：--refresh-ledgers ⇒ 落地后收紧 module_budget/test_surface 台账；"
            "刷新红按路径收走基线后默认回滚，基线改动只报告不提交")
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
    if apply_mode:
        rc, lines = apply(root.resolve(), offline, base, "--keep-on-red" in argv,
                          "--allow-payload-cargo-config" in argv,
                          "--refresh-ledgers" in argv, depsr)
    else:
        rc, lines = check(root.resolve(), offline, base, depsr)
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
        (ws16 / "scripts" / "module_budget_baseline.json").write_text(
            '{"v": 1}\n', encoding='utf-8')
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
                 (1, True, old16, '{"v": 1}\n'))

    say(f"self_update self-test: {total - len(failures)}/{total} passed")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))