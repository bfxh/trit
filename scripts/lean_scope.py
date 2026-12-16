#!/usr/bin/env python3
"""Lean 证明域作用域：哪些改动必须跑 Lean 验证。

清单在 `.github/lean-scope.txt`（git 风格 glob）。CI 的 `lean.yml` 与
`scripts/self_update.py` 的落地后 Lean 门都读这一份 —— **清单只有一处**，
加覆盖面时不要在 workflow 或脚本里再抄一份路径。

用法：
  python3 scripts/lean_scope.py --base FETCH_HEAD --github-output   # 判 FETCH_HEAD..HEAD
  python3 scripts/lean_scope.py --base origin/main --json           # 机器读数
  python3 scripts/lean_scope.py --files lean/TritFormal/Trit.lean   # 直接判给定路径（调试）
  python3 scripts/lean_scope.py --verify                            # 两张清单自检（CI 每轮跑）
  python3 scripts/lean_scope.py                                     # 没有 base ⇒ 全跑
  python3 scripts/lean_scope.py --self-test

三张清单：

- `.github/lean-scope.txt`：**有证明**的路径，改动 ⇒ 跑 Lean 验证（`relevant`）；
- `.github/lean-pending.txt`：**已知未证明**的路径，改动 ⇒ 不跑证明，但必须跑
  WSP 向量对齐（`align`）——Rust 语义改了、Lean 向量没跟上，是这张清单自己
  承诺要盯的漂移。没跑证明不是绿，跑了对齐也不是绿。
- `.github/lean-crates.txt`：每个 crate 的形式化义务表态（`proven` / `pending` /
  `none`）。前两张清单只说「哪些路径被管」，没说的路径默认「不需要」——那正是
  静默归零的入口：新 crate、清单被悄悄删一条，都没人问。这张表把「默认不需要」
  改成「必须表态」，且状态与两张清单必须一致（`--verify` 每轮对）。

三种「按全跑处理」的情形（读不到不等于没有）：
  清单不存在 / 清单里一条有效路径都没有 / git diff 失败。
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCOPE_FILE = pathlib.Path(".github") / "lean-scope.txt"
PENDING_FILE = pathlib.Path(".github") / "lean-pending.txt"
CRATES_FILE = pathlib.Path(".github") / "lean-crates.txt"
LIB_BASELINE = pathlib.Path("scripts") / "lean_lib_baseline.json"
CRATE_STATES = ("proven", "pending", "none")


def load_patterns(root: pathlib.Path) -> list[str]:
    """读证明域清单；不存在 / 空文件 ⇒ 空列表（调用方按「全跑」处理）。"""
    path = root / SCOPE_FILE
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return []
    return [line.strip() for line in text.splitlines()
            if line.strip() and not line.strip().startswith("#")]


def load_pending(root: pathlib.Path) -> list[str]:
    """读未证明面清单；不存在 ⇒ 空列表（`pending_audit` 单独判「清单没了」）。"""
    path = root / PENDING_FILE
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return []
    rows = [line.strip() for line in text.splitlines()]
    return [row for row in rows if row and not row.startswith("#")]


def crate_dirs(root: pathlib.Path) -> tuple[list[str] | None, str]:
    """`crates/<name>/Cargo.toml` 的 crate 名；git 读不到返回 (None, 说明)。"""
    files, err = tracked_files(root)
    if files is None:
        return None, err
    names = sorted({rel.split("/")[1] for rel in files
                    if rel.startswith("crates/") and rel.count("/") == 2
                    and rel.endswith("/Cargo.toml")})
    return names, ""


def load_crates(root: pathlib.Path) -> tuple[dict[str, str], list[str]]:
    """读 crate 义务表态；返回 `(crate → 状态, 坏行)`。文件不存在 ⇒ 空表。"""
    path = root / CRATES_FILE
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return {}, []
    states: dict[str, str] = {}
    problems: list[str] = []
    for lineno, line in enumerate(text.splitlines(), 1):
        row = line.strip()
        if not row or row.startswith("#"):
            continue
        parts = row.split()
        if len(parts) != 2:
            problems.append(f"crate-bad-line={lineno}: {row}")
            continue
        name, state = parts
        if state not in CRATE_STATES:
            problems.append(f"crate-bad-state={name}: {state}（只认 {'/'.join(CRATE_STATES)}）")
            continue
        if name in states:
            problems.append(f"crate-duplicate={name}")
            continue
        states[name] = state
    return states, problems


def crate_audit(root: pathlib.Path) -> list[str]:
    """审 crate 义务表态：漏表态 / 死条目 / 与两张清单漂移，三种都判红。

    为什么要这张表：scope 与 pending 只说「哪些路径被管」，**没说的路径默认不需要** ——
    新 crate 落地时没人问一句它有没有形式化义务，删掉一条 pattern 也没人发现那个
    crate 的覆盖面归零。表态表把默认值从「不需要」改成「必须说」，并且让状态必须
    与清单一致：删清单 ⇒ 状态漂移 ⇒ 红。
    """
    path = root / CRATES_FILE
    if not path.is_file():
        return [f"{CRATES_FILE.as_posix()} 读不到 ⇒ 每个 crate 的形式化义务没人表态"
                "（删掉表态表不等于都没有义务）"]
    dirs, err = crate_dirs(root)
    if dirs is None:
        return [f"git ls-files 失败（{err}）⇒ 判不出 crate 面"]
    files, _ = tracked_files(root)
    states, failures = load_crates(root)
    scope = load_patterns(root)
    pending = load_pending(root)
    for crate in dirs:
        if crate not in states:
            failures.append(f"crate-undeclared={crate}（新 crate 必须表态："
                            f"{'/'.join(CRATE_STATES)}）")
    for name, state in sorted(states.items()):
        if name not in dirs:
            failures.append(f"crate-stale={name}（crates/ 下没有这个 crate）")
            continue
        owned = [rel for rel in files if rel.startswith(f"crates/{name}/")]
        proven = any(match(rel, scope) for rel in owned)
        pend = any(match(rel, pending) for rel in owned)
        expect = "proven" if proven else ("pending" if pend else "none")
        if state != expect:
            failures.append(f"crate-drift={name}: 登记 {state}，两张清单看是 {expect}")
    return failures


def governed_libs(root: pathlib.Path, files: list[str],
                  scope: list[str], pending: list[str]) -> list[str]:
    """被清单命中过文件的 crate，其 `lib.rs` / `main.rs` 也算审计根。

    `submodule_audit` 只从被命中的文件往下看 `mod`。可 crate 的入口是 `lib.rs`，
    它不在清单里 —— 于是「往 lib.rs 加一行 `mod 新的语义面;`」既不跑证明也不跑对齐，
    两个人都看不见。这里把入口也当审计根：新模块要么被清单认领，要么红。
    """
    governed = {rel.split("/")[1] for rel in files
                if rel.startswith("crates/") and (match(rel, scope) or match(rel, pending))}
    out: list[str] = []
    for crate in sorted(governed):
        for cand in (f"crates/{crate}/src/lib.rs", f"crates/{crate}/src/main.rs"):
            if cand in files:
                out.append(cand)
    return out


def glob_regex(pattern: str) -> re.Pattern[str]:
    """git 风格 glob → 正则：`**/` 可跨目录（含零段），`*` 不跨 `/`，`?` 单字符。"""
    out: list[str] = []
    i = 0
    while i < len(pattern):
        char = pattern[i]
        if char == "*" and pattern[i:i + 2] == "**":
            if pattern[i:i + 3] == "**/":
                out.append("(?:.*/)?")
                i += 3
            else:
                out.append(".*")
                i += 2
        elif char == "*":
            out.append("[^/]*")
            i += 1
        elif char == "?":
            out.append("[^/]")
            i += 1
        else:
            out.append(re.escape(char))
            i += 1
    return re.compile("^" + "".join(out) + "$")


def normalize(path: str) -> str:
    rel = path.replace("\\", "/")
    return rel[2:] if rel.startswith("./") else rel


def match(path: str, patterns: list[str]) -> str:
    """返回命中的那条 glob（空串 = 没命中）。"""
    rel = normalize(path)
    for pattern in patterns:
        if glob_regex(normalize(pattern)).match(rel):
            return pattern
    return ""


def changed_between(root: pathlib.Path, old: str, new: str) -> tuple[int, list[str], str]:
    """git diff --name-only old new；失败返回 (rc, [], 说明)。"""
    proc = subprocess.run(
        ["git", "-C", str(root), "diff", "--name-only", old, new],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    )
    text = proc.stdout.decode("utf-8", "replace")
    if proc.returncode != 0:
        return proc.returncode, [], text.strip()[-200:]
    return 0, [line.strip() for line in text.splitlines() if line.strip()], ""


def tracked_files(root: pathlib.Path) -> tuple[list[str] | None, str]:
    """`git ls-files -z` 取 tracked 路径；失败返回 (None, 说明)。"""
    proc = subprocess.run(
        ["git", "-C", str(root), "ls-files", "-z"],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    )
    text = proc.stdout.decode("utf-8", "replace")
    if proc.returncode != 0:
        return None, text.strip()[-200:]
    return [path for path in text.split("\0") if path], ""


def dead_patterns(root: pathlib.Path, patterns: list[str]) -> tuple[list[str], str]:
    """清单里一条 tracked 文件都没命中的 pattern（拼错 / 目录搬走 / 文件已删）。

    为什么要有这一条：清单少一条不会让任何门变红 —— 覆盖面貌似完整，实际静默归零。
    实测踩过：`scripts/wsp_lean_align.py` 与 `crates/trit-wspace/examples/lean_vectors.rs`
    在清单里躺了很久，两个文件都不存在。
    """
    files, err = tracked_files(root)
    if files is None:
        return [], err
    return [pattern for pattern in patterns
            if not any(glob_regex(normalize(pattern)).match(normalize(path)) for path in files)], ""


def rust_submodules(root: pathlib.Path, rel: str) -> list[str]:
    """列出 `rel` 里 `mod name;` 对应的候选路径（不展开 `#[path]` 特例）。

    这是补「拆文件把子模块拆出清单」的洞：`edit.rs` 还在 pending，但
    `edit/ops.rs` 是新文件，原清单不会命中它，改它既不跑证明也不跑对齐。
    """
    path = root / rel
    try:
        text = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return []
    lines = text.splitlines()
    out: list[str] = []
    for index, line in enumerate(lines):
        stripped = line.strip()
        if not stripped or stripped.startswith("//"):
            continue
        if stripped.startswith("#[path"):
            continue
        # 上一行是 `#[path = ...]` 时，模块文件不在默认位置，交给人工清单。
        if index > 0 and lines[index - 1].strip().startswith("#[path"):
            continue
        match_mod = re.match(
            r"^(?:pub(?:\([^)]*\))?\s+)?mod\s+([A-Za-z_][A-Za-z0-9_]*)\s*;",
            stripped,
        )
        if not match_mod:
            continue
        name = match_mod.group(1)
        if name == "tests":
            continue  # 测试模块不改变证明口径
        source = pathlib.Path(rel)
        # `mod.rs` 与 crate 入口（`lib.rs` / `main.rs`）的子模块就在同目录：
        # 之前只认 `mod.rs`，于是把 `lib.rs` 当审计根时会算出 `src/lib/keep.rs`，
        # 一个都不存在 ⇒ 审计静默变空（自测的「crate 入口新加模块」那条抓到的）。
        base = source.parent if source.name in ("mod.rs", "lib.rs", "main.rs") else source.with_suffix("")
        out.extend([
            (base / f"{name}.rs").as_posix(),
            (base / name / "mod.rs").as_posix(),
        ])
    return out


def submodule_audit(root: pathlib.Path) -> list[str]:
    """清单命中的 Rust 文件，其 `mod` 子模块也必须被两张清单之一命中。"""
    files, _ = tracked_files(root)
    if files is None:
        return []
    tracked = set(files)
    scope = load_patterns(root)
    pending = load_pending(root)
    roots = [rel for rel in files
             if rel.endswith(".rs") and (match(rel, scope) or match(rel, pending))]
    problems: list[str] = []
    for rel in roots:
        for child in rust_submodules(root, rel):
            if child not in tracked:
                continue
            if match(child, scope) or match(child, pending):
                continue
            problems.append(f"uncovered-submodule={rel} -> {child}")
    return problems


def uncovered_modules(root: pathlib.Path) -> tuple[dict[str, list[str]] | None, str]:
    """被清单命中的 crate 入口（`lib.rs` / `main.rs`）里，两张清单都不认的 `mod`。

    为什么入口要单独审：`submodule_audit` 只从「被命中的文件」往下看，而 crate 的
    入口不在清单里 —— 往 `lib.rs` 加一行 `mod 新的语义面;`，既不跑证明也不跑对齐，
    两道门都看不见。今天已有 50 个这样的模块（纯 CLI / IO / 编解码），它们不是新债，
    但「以后又长出一个」必须被人看见，所以拿一张基线钉住，只许变少。
    """
    files, err = tracked_files(root)
    if files is None:
        return None, err
    tracked = set(files)
    scope = load_patterns(root)
    pending = load_pending(root)
    out: dict[str, list[str]] = {}
    for lib in governed_libs(root, files, scope, pending):
        misses = []
        for child in rust_submodules(root, lib):
            if child not in tracked:
                continue
            if match(child, scope) or match(child, pending):
                continue
            misses.append(child)
        if misses:
            out[lib] = sorted(set(misses))
    return out, ""


def load_lib_baseline(root: pathlib.Path) -> tuple[dict[str, list[str]], list[str]]:
    """读 `mod` 基线；形状不对 ⇒ `(空表, 判红理由)`，文件不存在 ⇒ `(空表, [])`。"""
    path = root / LIB_BASELINE
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return {}, []
    try:
        data = json.loads(text)
    except json.JSONDecodeError as exc:
        return {}, [f"{LIB_BASELINE.as_posix()} 不是 JSON（{exc}）⇒ 读不出已经认过的模块"]
    if not isinstance(data, dict):
        return {}, [f"{LIB_BASELINE.as_posix()} 顶层不是对象（{type(data).__name__}）"
                    "⇒ 读不出已经认过的模块"]
    out: dict[str, list[str]] = {}
    problems: list[str] = []
    for lib, children in data.items():
        if not isinstance(children, list) or any(not isinstance(c, str) for c in children):
            problems.append(f"{LIB_BASELINE.as_posix()} 里 {lib} 不是字符串数组 ⇒ 判不出它认了谁")
            continue
        out[lib] = sorted(set(children))
    return out, problems


def lib_audit(root: pathlib.Path) -> tuple[list[str], list[str]]:
    """crate 入口新长的模块必须表态：不在基线 ⇒ 红；基线里的模块没了 ⇒ 提示收紧。"""
    path = root / LIB_BASELINE
    if not path.is_file():
        return [f"{LIB_BASELINE.as_posix()} 读不到 ⇒ crate 入口的 `mod` 没人认（删基线不等于都没义务）"], []
    now, err = uncovered_modules(root)
    if now is None:
        return [f"git ls-files 失败（{err}）⇒ 判不出 crate 入口的模块面"], []
    base, failures = load_lib_baseline(root)
    failures = list(failures)
    for lib, children in sorted(now.items()):
        known = set(base.get(lib, []))
        for child in children:
            if child not in known:
                failures.append(f"uncovered-new={lib} -> {child}（crate 入口新模块："
                                "加进 lean-scope/pending，或确认无形式化义务后 --update）")
    notes: list[str] = []
    for lib, children in sorted(base.items()):
        gone = [child for child in children if child not in set(now.get(lib, []))]
        for child in gone:
            notes.append(f"uncovered-stale={lib} -> {child}（模块没了或已进清单，--update 收紧）")
    return failures, notes


def not_in_baseline(now: dict[str, list[str]], base: dict[str, list[str]]) -> list[str]:
    """`now` 里基线没认过的模块（`lib -> child`）—— 基线只许缩小，这些就是「长大」。"""
    out: list[str] = []
    for lib, children in sorted(now.items()):
        accepted = set(base.get(lib, []))
        for child in children:
            if child not in accepted:
                out.append(f"{lib} -> {child}")
    return out


def pending_audit(root: pathlib.Path) -> tuple[list[str], list[str]]:
    """审未证明面清单，返回 `(判红, 说明)`。

    三条都踩过或都能踩：

    - 清单读不到 ⇒ 红。它是「已知缺口」的显式声明，删掉文件等于宣称缺口已补；
    - 死条目：一条 tracked 文件都命中不到 ⇒ 缺口早就不在，却还挂着当挡箭牌；
    - 与证明域重叠：同一路径既说「已证」又说「没证」⇒ 两边都是假读数，先分清再跑。
    """
    path = root / PENDING_FILE
    if not path.is_file():
        return [f"{PENDING_FILE.as_posix()} 读不到 ⇒ 未证明面清单没了（删清单不等于补证明）"], []
    pending = load_pending(root)
    scope = load_patterns(root)
    files, err = tracked_files(root)
    if files is None:
        return [], [f"git ls-files 失败（{err}）⇒ 判不出未证明面的死条目"]
    failures: list[str] = []
    dead = [pattern for pattern in pending
            if not any(glob_regex(normalize(pattern)).match(normalize(f)) for f in files)]
    failures += [f"pending-dead={pattern}" for pattern in dead]
    overlaps: list[tuple[str, str]] = []
    for rel in (normalize(f) for f in files):
        if not match(rel, pending):
            continue
        claimed = match(rel, scope)
        if claimed:
            overlaps.append((rel, claimed))
    failures += [f"pending-overlap={rel}（已由 {claimed} 认领）"
                 for rel, claimed in overlaps[:10]]
    if len(overlaps) > 10:
        failures.append(f"pending-overlap=…还有 {len(overlaps) - 10} 条")
    notes = [f"{len(pending)} 条未证明面，{len(pending) - len(dead)} 条命中 tracked 文件"]
    return failures, notes


def decide(root: pathlib.Path, old: str = "", new: str = "HEAD") -> dict:
    """判 old..new：是否触碰证明域（relevant）与未证明面（align）。"""
    patterns = load_patterns(root)
    pending = load_pending(root)
    verdict = {"relevant": True, "align": False, "hits": [], "pending_hits": [],
               "reason": "", "changed": 0, "patterns": len(patterns), "pending": len(pending)}
    if not patterns:
        verdict["reason"] = (f"清单 {SCOPE_FILE.as_posix()} 读不到或为空 ⇒ 按全跑处理"
                             "（读不到不等于没有）")
        return verdict
    if not old:
        verdict["reason"] = "没有 base（push / schedule / dispatch）⇒ 按全跑处理"
        return verdict
    rc, changed, err = changed_between(root, old, new)
    verdict["changed"] = len(changed)
    if rc != 0:
        verdict["reason"] = f"git diff {old}..{new} 失败（{err}）⇒ 按全跑处理"
        return verdict
    verdict["hits"] = [path for path in changed if match(path, patterns)]
    verdict["pending_hits"] = [path for path in changed if match(path, pending)]
    verdict["relevant"] = bool(verdict["hits"])
    verdict["align"] = bool(verdict["pending_hits"])
    if verdict["relevant"]:
        verdict["reason"] = f"{len(verdict['hits'])}/{len(changed)} 个改动文件在证明域内"
    elif verdict["align"]:
        verdict["reason"] = (f"{len(verdict['pending_hits'])}/{len(changed)} 个改动文件在未证明面"
                             " ⇒ 只跑 WSP 向量对齐，不跑证明（对齐不是绿）")
    else:
        verdict["reason"] = f"{len(changed)} 个改动文件都不在证明域内"
    return verdict


def emit(verdict: dict) -> None:
    print(f"relevant={'true' if verdict['relevant'] else 'false'}")
    print(f"align={'true' if verdict['align'] else 'false'}")
    print(f"reason={verdict['reason']}")
    for path in verdict["hits"][:20]:
        print(f"hit={path}")
    if len(verdict["hits"]) > 20:
        print(f"hit=…还有 {len(verdict['hits']) - 20} 个")
    for path in verdict["pending_hits"][:20]:
        print(f"pending={path}")
    if len(verdict["pending_hits"]) > 20:
        print(f"pending=…还有 {len(verdict['pending_hits']) - 20} 个")


def github_output(verdict: dict) -> None:
    lines = [f"relevant={'true' if verdict['relevant'] else 'false'}",
             f"align={'true' if verdict['align'] else 'false'}",
             f"hits={len(verdict['hits'])}",
             f"pending={len(verdict['pending_hits'])}"]
    out = os.environ.get("GITHUB_OUTPUT", "").strip()
    if not out:
        print("\n".join(lines))
        return
    with open(out, "a", encoding="utf-8") as fh:
        fh.write("\n".join(lines) + "\n")


def self_test() -> int:
    failures: list[str] = []
    total = [0]

    def check(name: str, actual, expected) -> None:
        total[0] += 1
        if actual != expected:
            failures.append(name)
            print(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    def quiet(fn, *args):
        with contextlib.redirect_stdout(io.StringIO()):
            return fn(*args)

    check("** 命中根下文件", bool(glob_regex("lean/**").match("lean/Trit.lean")), True)
    check("** 命中两层", bool(glob_regex("lean/**").match("lean/TritFormal/Trit.lean")), True)
    check("** 不跨出前缀", bool(glob_regex("lean/**").match("leanx/Trit.lean")), False)
    check("单星不跨目录", bool(glob_regex("crates/*/src/lib.rs").match("crates/a/src/lib.rs")), True)
    check("单星不跨两层", bool(glob_regex("crates/*/src/lib.rs").match("crates/a/b/src/lib.rs")), False)
    check("**/ 可匹配零段", bool(glob_regex("**/lean-scope.txt").match("lean-scope.txt")), True)
    check("精确路径命中", match("crates/trit-core/src/algebra.rs",
                              ["crates/trit-core/src/algebra.rs"]), "crates/trit-core/src/algebra.rs")
    check("反斜杠归一", match(r"lean\TritFormal\Trit.lean", ["lean/**"]), "lean/**")
    check("点目录前缀不被吃掉（.github 不是 github）",
          normalize(".github/lean-scope.txt"), ".github/lean-scope.txt")
    check("只有 ./ 前缀被剥掉", normalize("./lean/Trit.lean"), "lean/Trit.lean")
    check("未命中返回空", match("README.md", ["lean/**"]), "")

    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        check("清单缺失 ⇒ 按全跑", decide(root)["relevant"], True)
        (root / ".github").mkdir()
        (root / ".github" / "lean-scope.txt").write_text("# 注释\nlean/**\n\n", encoding="utf-8")
        check("读清单跳过注释与空行", load_patterns(root), ["lean/**"])
        check("没有 base ⇒ 按全跑", decide(root)["relevant"], True)

        # 真 git 夹具：判 old..new 的改动面（--no-verify 跳过全局钩子）
        repo = root / "repo"
        repo.mkdir()

        def g(*args: str) -> None:
            subprocess.run(["git", "-C", str(repo), "-c", "user.email=t@t", "-c", "user.name=t",
                            *args], check=True, stdout=subprocess.DEVNULL,
                           stderr=subprocess.DEVNULL)

        g("init", "-q")
        (repo / "README.md").write_text("a\n", encoding="utf-8")
        g("add", "-A"); g("commit", "-q", "--no-verify", "-m", "a")
        (repo / "lean").mkdir()
        (repo / "lean" / "X.lean").write_text("-- x\n", encoding="utf-8")
        (repo / ".github").mkdir()
        (repo / ".github" / "lean-scope.txt").write_text("lean/**\n", encoding="utf-8")
        g("add", "-A"); g("commit", "-q", "--no-verify", "-m", "lean")
        check("改 lean 文件 ⇒ 触碰", decide(repo, "HEAD~1", "HEAD")["relevant"], True)
        check("同一提交 ⇒ 不触碰", decide(repo, "HEAD", "HEAD")["relevant"], False)
        (repo / "README.md").write_text("b\n", encoding="utf-8")
        g("add", "-A"); g("commit", "-q", "--no-verify", "-m", "readme")
        check("只改清单外文件 ⇒ 不触碰", decide(repo, "HEAD~1", "HEAD")["relevant"], False)
        check("死条目自检：全命中 ⇒ 没有 dead",
              dead_patterns(repo, ["lean/**", ".github/lean-scope.txt"])[0], [])
        check("死条目自检：拼错的 pattern 被点名",
              dead_patterns(repo, ["lean/**", "leanx/**"])[0], ["leanx/**"])
        check("死条目自检：没有 git ⇒ 明说判不出（不静默当绿）",
              dead_patterns(root, ["lean/**"])[1] != "", True)

        # 未证明面清单：缺失 / 死条目 / 与证明域重叠，三种都要判红
        pending = repo / ".github" / "lean-pending.txt"
        check("未证明面清单缺失 ⇒ 红", pending_audit(repo)[0] != [], True)
        (repo / "crates").mkdir()
        (repo / "crates" / "w.rs").write_text("// w\n", encoding="utf-8")
        g("add", "-A"); g("commit", "-q", "--no-verify", "-m", "w")
        pending.write_text("# 注释\ncrates/w.rs\n", encoding="utf-8")
        check("未证明面命中 tracked ⇒ 绿", pending_audit(repo)[0], [])
        g("add", "-A"); g("commit", "-q", "--no-verify", "-m", "pending")
        (repo / "crates" / "w.rs").write_text("// w2\n", encoding="utf-8")
        g("add", "-A"); g("commit", "-q", "--no-verify", "-m", "w2")
        verdict = decide(repo, "HEAD~1", "HEAD")
        check("改未证明面 ⇒ align 但不算证明域",
              (verdict["relevant"], verdict["align"]), (False, True))
        pending.write_text("crates/gone.rs\n", encoding="utf-8")
        check("未证明面死条目 ⇒ 红", pending_audit(repo)[0], ["pending-dead=crates/gone.rs"])
        pending.write_text("lean/**\n", encoding="utf-8")
        check("未证明面与证明域重叠 ⇒ 红", pending_audit(repo)[0] != [], True)

        # 拆文件：父模块在 pending，子模块必须也被清单命中
        (repo / "src").mkdir()
        (repo / "src" / "a.rs").write_text("mod b;\n", encoding="utf-8")
        (repo / "src" / "a").mkdir()
        (repo / "src" / "a" / "b.rs").write_text("// b\n", encoding="utf-8")
        g("add", "-A"); g("commit", "-q", "--no-verify", "-m", "split")
        pending.write_text("src/a.rs\n", encoding="utf-8")
        check("子模块没被清单命中 ⇒ 红",
              submodule_audit(repo), ["uncovered-submodule=src/a.rs -> src/a/b.rs"])
        pending.write_text("src/a.rs\nsrc/a/**\n", encoding="utf-8")
        check("子模块被清单命中 ⇒ 绿", submodule_audit(repo), [])

        # crate 义务表态：漏表态 / 死条目 / 漂移 / 坏状态词，四种都得红
        kc = repo / "crates" / "kc"
        (kc / "src").mkdir(parents=True)
        (kc / "Cargo.toml").write_text("[package]\nname = \"kc\"\n", encoding="utf-8")
        (kc / "src" / "lib.rs").write_text("mod keep;\n", encoding="utf-8")
        (kc / "src" / "keep.rs").write_text("// keep\n", encoding="utf-8")
        g("add", "-A"); g("commit", "-q", "--no-verify", "-m", "kc")
        ledger = repo / ".github" / "lean-crates.txt"
        check("表态表缺失 ⇒ 红", crate_audit(repo)[0] != "", True)
        ledger.write_text("# 表态：每个 crate 一行\nkc none\n", encoding="utf-8")
        check("没被清单命中的 crate 写 none ⇒ 绿", crate_audit(repo), [])
        ledger.write_text("# 空表态\n", encoding="utf-8")
        check("新 crate 没表态 ⇒ 红（点名）", crate_audit(repo),
              ["crate-undeclared=kc（新 crate 必须表态：proven/pending/none）"])
        ledger.write_text("kc none\nghost none\n", encoding="utf-8")
        check("表态表里的死条目 ⇒ 红", crate_audit(repo),
              ["crate-stale=ghost（crates/ 下没有这个 crate）"])
        ledger.write_text("kc maybe\n", encoding="utf-8")
        check("状态词写错 ⇒ 红", crate_audit(repo),
              ["crate-bad-state=kc: maybe（只认 proven/pending/none）",
               "crate-undeclared=kc（新 crate 必须表态：proven/pending/none）"])
        ledger.write_text("kc none\n", encoding="utf-8")
        pending.write_text("src/a.rs\nsrc/a/**\ncrates/kc/src/keep.rs\n", encoding="utf-8")
        check("crate 状态与清单漂移 ⇒ 红", crate_audit(repo),
              ["crate-drift=kc: 登记 none，两张清单看是 pending"])
        (kc / "src" / "lib.rs").write_text("mod keep;\nmod extra;\n", encoding="utf-8")
        (kc / "src" / "extra.rs").write_text("// extra\n", encoding="utf-8")
        g("add", "-A"); g("commit", "-q", "--no-verify", "-m", "extra")
        (repo / "scripts").mkdir(exist_ok=True)
        lib = repo / "scripts" / "lean_lib_baseline.json"
        check("crate 入口新模块的基线缺失 ⇒ 红（不许静默）", lib_audit(repo)[0] != [], True)
        lib.write_text("{}\n", encoding="utf-8")
        check("入口新模块不在基线 ⇒ 红且点名", lib_audit(repo)[0],
              ["uncovered-new=crates/kc/src/lib.rs -> crates/kc/src/extra.rs"
               "（crate 入口新模块：加进 lean-scope/pending，或确认无形式化义务后 --update）"])
        check("有未表态新模块时 --update 拒写", quiet(main, ["--update", "--root", str(repo)]), 1)
        base = {"crates/kc/src/lib.rs": ["crates/kc/src/extra.rs"]}
        lib.write_text(json.dumps(base) + "\n", encoding="utf-8")
        check("基线里认过 ⇒ 绿", lib_audit(repo), ([], []))
        base["crates/kc/src/lib.rs"] = ["crates/kc/src/extra.rs", "crates/kc/src/keep.rs"]
        lib.write_text(json.dumps(base) + "\n", encoding="utf-8")
        check("基线里的模块已经进清单 ⇒ 只提示收紧，不判红", lib_audit(repo)[0], [])
        check("基线多出来的那条被提示", lib_audit(repo)[1],
              [f"uncovered-stale=crates/kc/src/lib.rs -> crates/kc/src/keep.rs"
               "（模块没了或已进清单，--update 收紧）"])
        base["crates/kc/src/lib.rs"] = ["crates/kc/src/extra.rs"]
        lib.write_text(json.dumps(base) + "\n", encoding="utf-8")
        check("--update 收紧后变绿", quiet(main, ["--update", "--root", str(repo)]), 0)
        check("收紧后基线仍认得那个模块", lib_audit(repo)[0], [])

    if failures:
        print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
        return 1
    print(f"self-test: {total[0]}/{total[0]} passed")
    return 0


def main(argv: list[str]) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()

    def value(flag: str, default: str = "") -> str:
        return argv[argv.index(flag) + 1] if flag in argv and argv.index(flag) + 1 < len(argv) else default

    root = pathlib.Path(value("--root")) if "--root" in argv else ROOT
    if "--update" in argv and "--verify" not in argv:
        now, err = uncovered_modules(root)
        if now is None:
            print(f"FAIL git ls-files 失败（{err}）⇒ 判不出 crate 入口的模块面")
            return 1
        base, problems = load_lib_baseline(root)
        if problems:
            for problem in problems:
                print(f"FAIL {problem}")
            return 1
        grew = not_in_baseline(now, base)
        seeding = not (root / LIB_BASELINE).is_file()
        if grew and not seeding:
            for row in grew:
                print(f"FAIL 新模块不许直接写进基线：{row}"
                      "（先加进 lean-scope/pending，或说明它为什么没有形式化义务）")
            return 1
        text = json.dumps(now, ensure_ascii=False, indent=2, sort_keys=True) + "\n"
        (root / LIB_BASELINE).write_text(text, encoding="utf-8", newline="\n")
        print(f"基线已{'播种' if seeding else '收紧'}："
              f"{sum(len(v) for v in now.values())} 个模块 / {len(now)} 个 crate 入口")
        return 0
    if "--verify" in argv:
        patterns = load_patterns(root)
        if not patterns:
            print(f"FAIL 清单 {SCOPE_FILE.as_posix()} 读不到或为空 ⇒ 没得验证")
            return 1
        dead, err = dead_patterns(root, patterns)
        if err:
            print(f"FAIL git ls-files 失败（{err}）⇒ 判不出清单死条目")
            return 1
        for pattern in dead:
            print(f"dead={pattern}")
        print(f"{len(patterns)} 条 pattern，命中 tracked 文件的 {len(patterns) - len(dead)} 条")
        pending_failures, pending_notes = pending_audit(root)
        for note in pending_notes:
            print(note)
        for failure in pending_failures:
            print(f"FAIL {failure}")
        submodule_failures = submodule_audit(root)
        for failure in submodule_failures:
            print(f"FAIL {failure}")
        crate_failures = crate_audit(root)
        for failure in crate_failures:
            print(f"FAIL {failure}")
        lib_failures, lib_notes = lib_audit(root)
        for note in lib_notes:
            print(note)
        for failure in lib_failures:
            print(f"FAIL {failure}")
        return 1 if (dead or pending_failures or submodule_failures
                     or crate_failures or lib_failures) else 0
    if "--files" in argv:
        patterns = load_patterns(root)
        hits = [path for path in argv[argv.index("--files") + 1:] if match(path, patterns)]
        print(json.dumps({"relevant": bool(hits), "hits": hits, "patterns": len(patterns)},
                         ensure_ascii=False))
        return 0
    verdict = decide(root, value("--base"), value("--new", "HEAD"))
    if "--json" in argv:
        print(json.dumps(verdict, ensure_ascii=False))
    elif "--github-output" in argv:
        github_output(verdict)
    else:
        emit(verdict)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
