#!/usr/bin/env python3
"""Lean 证明域作用域：哪些改动必须跑 Lean 验证。

清单在 `.github/lean-scope.txt`（git 风格 glob）。CI 的 `lean.yml` 与
`scripts/self_update.py` 的落地后 Lean 门都读这一份 —— **清单只有一处**，
加覆盖面时不要在 workflow 或脚本里再抄一份路径。

用法：
  python3 scripts/lean_scope.py --base FETCH_HEAD --github-output   # 判 FETCH_HEAD..HEAD
  python3 scripts/lean_scope.py --base origin/main --json           # 机器读数
  python3 scripts/lean_scope.py --files lean/TritFormal/Trit.lean   # 直接判给定路径（调试）
  python3 scripts/lean_scope.py                                     # 没有 base ⇒ 全跑
  python3 scripts/lean_scope.py --self-test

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


def load_patterns(root: pathlib.Path) -> list[str]:
    """读清单；不存在 / 空文件 ⇒ 空列表（调用方按「全跑」处理）。"""
    path = root / SCOPE_FILE
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return []
    return [line.strip() for line in text.splitlines()
            if line.strip() and not line.strip().startswith("#")]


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
    return path.replace("\\", "/").lstrip("./")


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


def decide(root: pathlib.Path, old: str = "", new: str = "HEAD") -> dict:
    """判 old..new 是否触碰证明域。返回 relevant / hits / reason / changed。"""
    patterns = load_patterns(root)
    verdict = {"relevant": True, "hits": [], "reason": "", "changed": 0, "patterns": len(patterns)}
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
    hits = [(path, match(path, patterns)) for path in changed]
    verdict["hits"] = [path for path, hit in hits if hit]
    verdict["relevant"] = bool(verdict["hits"])
    if verdict["relevant"]:
        verdict["reason"] = f"{len(verdict['hits'])}/{len(changed)} 个改动文件在证明域内"
    else:
        verdict["reason"] = f"{len(changed)} 个改动文件都不在证明域内"
    return verdict


def emit(verdict: dict) -> None:
    print(f"relevant={'true' if verdict['relevant'] else 'false'}")
    print(f"reason={verdict['reason']}")
    for path in verdict["hits"][:20]:
        print(f"hit={path}")
    if len(verdict["hits"]) > 20:
        print(f"hit=…还有 {len(verdict['hits']) - 20} 个")


def github_output(verdict: dict) -> None:
    lines = [f"relevant={'true' if verdict['relevant'] else 'false'}",
             f"hits={len(verdict['hits'])}"]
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
