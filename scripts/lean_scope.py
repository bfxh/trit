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

两张清单：

- `.github/lean-scope.txt`：**有证明**的路径，改动 ⇒ 跑 Lean 验证（`relevant`）；
- `.github/lean-pending.txt`：**已知未证明**的路径，改动 ⇒ 不跑证明，但必须跑
  WSP 向量对齐（`align`）——Rust 语义改了、Lean 向量没跟上，是这张清单自己
  承诺要盯的漂移。没跑证明不是绿，跑了对齐也不是绿。

三种「按全跑处理」的情形（读不到不等于没有）：
  清单不存在 / 清单里一条有效路径都没有 / git diff 失败。
"""

from __future__ import annotations

import json
import os
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCOPE_FILE = pathlib.Path(".github") / "lean-scope.txt"
PENDING_FILE = pathlib.Path(".github") / "lean-pending.txt"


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
        base = source.parent if source.name == "mod.rs" else source.with_suffix("")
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
    problems: list[str] = []
    for rel in files:
        if not rel.endswith(".rs"):
            continue
        if not (match(rel, scope) or match(rel, pending)):
            continue
        for child in rust_submodules(root, rel):
            if child not in tracked:
                continue
            if match(child, scope) or match(child, pending):
                continue
            problems.append(f"uncovered-submodule={rel} -> {child}")
    return problems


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
        return 1 if dead or pending_failures or submodule_failures else 0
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
