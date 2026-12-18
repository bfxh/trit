#!/usr/bin/env python3
"""本地开发快车道：按改动范围跑 fmt / clippy / nextest，并保留全量 Rust 门模式。

用法：
  python3 scripts/dev.py fast [--base <rev>] [--dry-run]
  python3 scripts/dev.py ci [--dry-run]
  python3 scripts/dev.py scope [--base <rev>] [--json]
  python3 scripts/dev.py --self-test

口径：
  - fast：用 scripts/ci_scope.py 同一套依赖图与反向闭包算受影响 crate；改动文件包含
    `base...HEAD` 的已提交差异，也包含暂存、未暂存与未跟踪文件。未指定 --base 时自动取
    `HEAD` 与 `origin/main`（找不到则 `main`）的 merge-base；拿不到 base 时只看工作区改动，
    没有改动就保守全量。
  - 先跑逐包 `cargo fmt -p <pkg> -- --check`（与 ci.yml 同口径，避开 Windows 上
    `cargo fmt --all` 的 CreateProcess 命令行上限），再对受影响 crate 跑
    `cargo clippy ... --all-targets --locked -- -D warnings`，最后
    `cargo nextest run ... --locked`；只改文档/脚本时跳过 Rust 门，但仍会在最前面跑
    对应的轻量 Python 门：文档改动跑 docs_hygiene / doc_gate / doc_pointers，脚本改动跑
    test_surface，`.github/workflows/**` 改动跑 ci_integrity（Rust + 非 Rust 混合改动时
    Python 门也先跑）。
  - ci：无视作用域，对全工作区跑同一套 fmt / clippy / nextest，并补 nextest 不覆盖的
    doctest（不含 Python 门）。它只是本地 Rust 编译/测试快照，不替代 CI 的 prove / mutation /
    docs 等门。
  - 不写 .cargo/config.toml、不注册 cargo alias；命令由本脚本直接按参数列表执行。

exit：0 全绿或按范围跳过；1 任一门失败；2 用法/--base 无效。
"""

from __future__ import annotations

import argparse
import pathlib
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]

# 带 required-features 的工具 bin：作用域含对应 crate（或全量）时显式开启，避免 clippy/nextest 丢掉 bin 内单测。
TOOL_FEATURES = {
    "trit-parts": "trit-parts/verify-tools,trit-parts/train-tools",
    "trit-ops": "trit-ops/bench-tools",
    "trit-train": "trit-train/bench-tools",
    "trit-codec": "trit-codec/verify-tools",
    "trit-texture": "trit-texture/gguf-tools",
}
ALL_TOOL_FEATURES = ",".join(TOOL_FEATURES.values())


def _tool_feature_args(args: list[str]) -> list[str]:
    selected = [feat for pkg, feat in TOOL_FEATURES.items() if pkg in args]
    return ["--features", ",".join(selected)] if selected else []

# Windows 的 stdout 默认 cp1252，中文标签会 UnicodeEncodeError；统一 UTF-8。
for _stream in (sys.stdout, sys.stderr):
    if hasattr(_stream, "reconfigure"):
        _stream.reconfigure(encoding="utf-8", errors="replace")

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import ci_scope  # noqa: E402


def run_git(root: pathlib.Path, *args: str) -> tuple[int, str]:
    try:
        proc = subprocess.run(
            ["git", "-C", str(root), *args],
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
    except OSError as exc:
        return 127, str(exc)
    return proc.returncode, proc.stdout.decode("utf-8", "replace")


def rev_ok(root: pathlib.Path, rev: str) -> bool:
    rc, _ = run_git(root, "rev-parse", "--verify", "--quiet", f"{rev}^{{commit}}")
    return rc == 0


def resolve_default_base(root: pathlib.Path) -> str | None:
    """当前分支相对 origin/main（或 main）的 merge-base；拿不到返回 None。"""
    for ref in ("origin/main", "main"):
        rc, out = run_git(root, "merge-base", "HEAD", ref)
        if rc == 0 and out.strip():
            return out.splitlines()[0].strip()
    return None


def local_changed_files(root: pathlib.Path, base: str | None, head: str = "HEAD") -> list[str]:
    """已提交差异 + 暂存 + 未暂存 + 未跟踪文件（仓库相对路径，去重排序）。"""
    files: set[str] = set()

    def add_diff(args: list[str]) -> None:
        rc, out = run_git(root, "diff", "--name-only", *args)
        if rc == 0:
            files.update(line.strip() for line in out.splitlines() if line.strip())

    if base:
        add_diff([f"{base}...{head}"])
    add_diff([])
    add_diff(["--cached"])
    rc, out = run_git(root, "ls-files", "--others", "--exclude-standard")
    if rc == 0:
        files.update(line.strip() for line in out.splitlines() if line.strip())
    return sorted(files)


def compute_scope(root: pathlib.Path, files: list[str]) -> tuple[dict, list[str] | None]:
    """加载依赖图并复用 ci_scope.decide；返回 (决策, 包名列表)；读不到图为 (全量, None)。"""
    try:
        pkg_dirs, dependents = ci_scope.load_graph(root)
    except (subprocess.SubprocessError, OSError, ValueError, KeyError) as exc:
        return ci_scope.blank_decision(f"依赖图读取失败（{type(exc).__name__}）=> 全量"), None
    packages = sorted(pkg_dirs)
    try:
        reads = ci_scope.rust_reads(root, pkg_dirs.values())
    except OSError as exc:
        reads = {
            prefix: [f"扫描失败（{type(exc).__name__}）"] for prefix in ci_scope.NEUTRAL_DIRS
        }
    for prefix, where in sorted(reads.items()):
        print(
            f"dev.py: crate 引用了 {prefix}（{', '.join(where[:3])}）=> 改它不再略过",
            file=sys.stderr,
        )
    neutral = tuple(prefix for prefix in ci_scope.NEUTRAL_DIRS if prefix not in reads)
    return ci_scope.decide(files, pkg_dirs, dependents, neutral), packages


def workspace_packages(root: pathlib.Path) -> list[str] | None:
    """ci 模式需要全工作区包名做逐包 fmt；读不到返回 None（fmt 门不能空跑）。"""
    try:
        pkg_dirs, _ = ci_scope.load_graph(root)
    except (subprocess.SubprocessError, OSError, ValueError, KeyError) as exc:
        print(
            f"dev.py: 无法读取 workspace 包列表（{type(exc).__name__}）=> fmt 门不能空跑",
            file=sys.stderr,
        )
        return None
    return sorted(pkg_dirs)


def _scope_args(scope: dict) -> list[str]:
    return [token for token in scope.get("args", "").split() if token]


def python_steps(files: list[str]) -> list[tuple[str, list[list[str]]]]:
    """非 Rust 改动的轻量 Python 门：文档门、测试面体检与 workflow 完整性，按改动面触发。"""
    docs_touched = any(ci_scope.is_docs(path) for path in files)
    scripts_touched = any(path.replace("\\", "/").startswith("scripts/") for path in files)
    workflows_touched = any(
        path.replace("\\", "/").startswith(".github/workflows/") for path in files
    )
    steps: list[tuple[str, list[list[str]]]] = []
    if docs_touched:
        steps.append(
            (
                "docs-gates",
                [
                    [sys.executable, "scripts/docs_hygiene.py"],
                    [sys.executable, "scripts/doc_gate.py"],
                    [sys.executable, "scripts/doc_pointers.py"],
                ],
            )
        )
    if scripts_touched:
        steps.append(("test-surface", [[sys.executable, "scripts/test_surface.py"]]))
    if workflows_touched:
        steps.append(("workflow-gates", [[sys.executable, "scripts/ci_integrity.py"]]))
    return steps


def build_steps(
    scope: dict,
    mode: str,
    packages: list[str],
    files: list[str] | None = None,
) -> list[tuple[str, list[list[str]]]]:
    """把作用域决策编译成顺序门；每门可含多条命令（fmt 逐包，避开 Windows 命令行上限）。"""
    if mode not in ("fast", "ci"):
        raise ValueError(f"未知模式：{mode}")
    nonrust = python_steps(files or []) if mode == "fast" else []
    if mode == "fast":
        if scope.get("only_docs") and not scope.get("full"):
            return nonrust
        full = bool(scope.get("full")) or not _scope_args(scope)
    else:
        full = True

    if not packages:
        raise ValueError("packages 不能为空：fmt 门不能空跑")
    fmt_commands = [["cargo", "fmt", "-p", pkg, "--", "--check"] for pkg in packages]
    if full:
        clippy = ["cargo", "clippy", "--workspace", "--features", ALL_TOOL_FEATURES,
                  "--all-targets", "--locked", "--", "-D", "warnings"]
        nextest = [
            "cargo",
            "nextest",
            "run",
            "--workspace",
            "--features",
            ALL_TOOL_FEATURES,
            "--locked",
        ]
    else:
        args = _scope_args(scope)
        tool_features = _tool_feature_args(args)
        clippy = [
            "cargo",
            "clippy",
            *args,
            *tool_features,
            "--all-targets",
            "--locked",
            "--",
            "-D",
            "warnings",
        ]
        nextest = ["cargo", "nextest", "run", *args, *tool_features, "--locked"]

    steps: list[tuple[str, list[list[str]]]] = [
        *nonrust,
        ("fmt", fmt_commands),
        ("clippy", [clippy]),
        ("nextest", [nextest]),
    ]
    if mode == "ci":
        steps.append(("doctest", [["cargo", "test", "--workspace", "--locked", "--doc"]]))
    return steps


def default_invoke(argv: list[str], root: pathlib.Path) -> int:
    try:
        return int(subprocess.run(argv, cwd=str(root)).returncode)
    except OSError as exc:
        print(f"dev.py: 无法执行 {argv[0]}：{exc}", file=sys.stderr)
        return 127


def run_steps(
    steps: list[tuple[str, list[list[str]]]],
    root: pathlib.Path,
    dry_run: bool = False,
    invoke=None,
    verbose: bool = True,
) -> int:
    """按顺序执行各门（门内命令也按序），第一条失败即停；返回首失败的非零退出码。"""
    invoke = invoke or default_invoke
    total = len(steps)
    for index, (label, commands) in enumerate(steps, 1):
        if verbose:
            print(f"\n[{index}/{total}] {label}:", flush=True)
            if dry_run:
                for argv in commands:
                    print(f"  {' '.join(argv)}", flush=True)
                print("  (dry-run，未执行)", flush=True)
            elif len(commands) == 1:
                print(f"  {' '.join(commands[0])}", flush=True)
            else:
                print(f"  （{len(commands)} 个包）", flush=True)
        if dry_run:
            continue
        started = time.monotonic()
        for argv in commands:
            rc = int(invoke(argv, root))
            if rc != 0:
                if verbose:
                    print(
                        f"  {label} 失败：rc={rc}（{' '.join(argv)}，{time.monotonic() - started:.1f}s）",
                        flush=True,
                    )
                return rc if rc > 0 else 1
        if verbose:
            suffix = f"（{len(commands)} 个包）" if len(commands) > 1 else ""
            print(f"  {label} 通过（{time.monotonic() - started:.1f}s）{suffix}", flush=True)
    return 0


def describe_scope(scope: dict) -> str:
    if scope.get("only_docs") and not scope.get("full"):
        return "只改文档/脚本/工作流（跳过 Rust 门）"
    if scope.get("full"):
        return f"全量（{scope.get('reason', '')}）"
    return f"窄化：{scope.get('crates', '')}（{scope.get('reason', '')}）"


def self_test() -> int:
    checks: list[tuple[str, bool]] = []

    def check(label: str, cond: bool) -> None:
        checks.append((label, bool(cond)))

    narrow = {
        "full": False,
        "only_docs": False,
        "args": "-p trit-core -p trit-cli",
        "crates": "trit-cli trit-core",
    }
    full = {"full": True, "only_docs": False, "args": ""}
    docs = {"full": False, "only_docs": True, "args": ""}

    packages = ["trit-cli", "trit-core"]
    steps = build_steps(narrow, "fast", packages)
    check("fast 顺序固定为 fmt -> clippy -> nextest", [label for label, _ in steps] == ["fmt", "clippy", "nextest"])
    check(
        "fmt 逐包检查（避开 Windows 命令行上限）",
        steps[0][1]
        == [
            ["cargo", "fmt", "-p", "trit-cli", "--", "--check"],
            ["cargo", "fmt", "-p", "trit-core", "--", "--check"],
        ],
    )
    check(
        "窄化 clippy 只带受影响 crate",
        steps[1][1]
        == [[
            "cargo",
            "clippy",
            "-p",
            "trit-core",
            "-p",
            "trit-cli",
            "--all-targets",
            "--locked",
            "--",
            "-D",
            "warnings",
        ]],
    )
    check(
        "窄化 nextest 只跑受影响 crate",
        steps[2][1]
        == [["cargo", "nextest", "run", "-p", "trit-core", "-p", "trit-cli", "--locked"]],
    )

    full_steps = build_steps(full, "fast", packages)
    full_features = ["--features", "trit-parts/verify-tools,trit-parts/train-tools,trit-ops/bench-tools,trit-train/bench-tools,trit-codec/verify-tools,trit-texture/gguf-tools"]
    check(
        "全量 clippy 用 --workspace 并启用工具 bin features",
        full_steps[1][1]
        == [[
            "cargo",
            "clippy",
            "--workspace",
            *full_features,
            "--all-targets",
            "--locked",
            "--",
            "-D",
            "warnings",
        ]],
    )
    check(
        "全量 nextest 用 --workspace 并启用工具 bin features",
        full_steps[2][1]
        == [["cargo", "nextest", "run", "--workspace", *full_features, "--locked"]],
    )

    parts_scope = {
        "full": False,
        "only_docs": False,
        "args": "-p trit-parts -p trit-core",
        "crates": "trit-core trit-parts",
    }
    parts_steps = build_steps(parts_scope, "fast", packages)
    parts_clippy = ",".join(parts_steps[1][1][0])
    parts_nextest = ",".join(parts_steps[2][1][0])
    check(
        "窄化含 trit-parts 时 clippy/nextest 启用 verify-tools/train-tools 且不带 bench-tools",
        "trit-parts/verify-tools" in parts_clippy
        and "trit-parts/train-tools" in parts_clippy
        and "trit-ops/bench-tools" not in parts_clippy
        and "trit-parts/verify-tools" in parts_nextest
        and "trit-parts/train-tools" in parts_nextest
        and "trit-ops/bench-tools" not in parts_nextest,
    )

    ops_scope = {
        "full": False,
        "only_docs": False,
        "args": "-p trit-ops -p trit-core",
        "crates": "trit-core trit-ops",
    }
    ops_steps = build_steps(ops_scope, "fast", packages)
    check(
        "窄化含 trit-ops 时 clippy/nextest 启用 bench-tools 且不带 verify-tools",
        ops_steps[1][1][0].count("trit-ops/bench-tools") == 1
        and ops_steps[1][1][0].count("verify-tools") == 0
        and ops_steps[2][1][0].count("trit-ops/bench-tools") == 1
        and ops_steps[2][1][0].count("verify-tools") == 0,
    )

    both_scope = {
        "full": False,
        "only_docs": False,
        "args": "-p trit-ops -p trit-parts",
        "crates": "trit-ops trit-parts",
    }
    both_steps = build_steps(both_scope, "fast", packages)
    both_clippy = ",".join(both_steps[1][1][0])
    check(
        "窄化同时含 trit-ops 与 trit-parts 时两个工具 feature 都启用",
        "trit-parts/verify-tools" in both_clippy
        and "trit-ops/bench-tools" in both_clippy
        and both_steps[2][1][0] == [
            "cargo",
            "nextest",
            "run",
            "-p",
            "trit-ops",
            "-p",
            "trit-parts",
            "--features",
            "trit-parts/verify-tools,trit-parts/train-tools,trit-ops/bench-tools",
            "--locked",
        ],
    )

    ci_steps = build_steps(narrow, "ci", packages)
    check(
        "ci 模式固定全量且补 doctest",
        [label for label, _ in ci_steps] == ["fmt", "clippy", "nextest", "doctest"]
        and ci_steps[1][1]
        == [[
            "cargo",
            "clippy",
            "--workspace",
            *full_features,
            "--all-targets",
            "--locked",
            "--",
            "-D",
            "warnings",
        ]]
        and ci_steps[3][1] == [["cargo", "test", "--workspace", "--locked", "--doc"]],
    )
    docs_steps = build_steps(docs, "fast", packages, ["docs/08.md"])
    check(
        "只改文档时 fast 跳过 Rust 门但跑文档 Python 门",
        [label for label, _ in docs_steps] == ["docs-gates"]
        and docs_steps[0][1]
        == [
            [sys.executable, "scripts/docs_hygiene.py"],
            [sys.executable, "scripts/doc_gate.py"],
            [sys.executable, "scripts/doc_pointers.py"],
        ],
    )
    script_steps = build_steps(docs, "fast", packages, ["scripts/dev.py"])
    check(
        "只改脚本时 fast 跑 test_surface",
        [label for label, _ in script_steps] == ["test-surface"]
        and script_steps[0][1] == [[sys.executable, "scripts/test_surface.py"]],
    )
    workflow_steps = build_steps(docs, "fast", packages, [".github/workflows/ci.yml"])
    check(
        "只改 workflow 时 fast 跑 ci_integrity",
        [label for label, _ in workflow_steps] == ["workflow-gates"]
        and workflow_steps[0][1] == [[sys.executable, "scripts/ci_integrity.py"]],
    )
    mixed_steps = build_steps(
        narrow,
        "fast",
        packages,
        [
            "crates/trit-core/src/lib.rs",
            "docs/08.md",
            "scripts/dev.py",
            ".github/workflows/ci.yml",
        ],
    )
    check(
        "Rust + 文档/脚本/工作流改动：Python 门先跑，再跑 fmt/clippy/nextest",
        [label for label, _ in mixed_steps]
        == ["docs-gates", "test-surface", "workflow-gates", "fmt", "clippy", "nextest"],
    )
    check(
        "没有改动文件时不凭 only_docs 空跑 Python 门",
        build_steps(docs, "fast", packages) == [],
    )
    check(
        "非全量但没有 -p 参数时兜底全量",
        build_steps({"full": False, "only_docs": False, "args": ""}, "fast", packages)[1][1][0][2]
        == "--workspace",
    )

    with tempfile.TemporaryDirectory() as tmp:
        box = pathlib.Path(tmp)
        run_git(box, "init", "-q")
        run_git(box, "config", "core.hooksPath", str(box / "hooks-disabled"))
        run_git(box, "config", "commit.gpgsign", "false")
        run_git(box, "config", "user.email", "dev@example.test")
        run_git(box, "config", "user.name", "dev")
        (box / "tracked.txt").write_text("v1\n", encoding="utf-8")
        run_git(box, "add", "tracked.txt")
        run_git(box, "commit", "-q", "-m", "base")
        _, out = run_git(box, "rev-parse", "HEAD")
        base = out.strip()
        run_git(box, "update-ref", "refs/remotes/origin/main", base)

        (box / "committed.txt").write_text("c\n", encoding="utf-8")
        run_git(box, "add", "committed.txt")
        run_git(box, "commit", "-q", "-m", "feature")
        check("未指定 base 时取 origin/main 的 merge-base", resolve_default_base(box) == base)

        (box / "tracked.txt").write_text("v2\n", encoding="utf-8")
        (box / "staged.txt").write_text("s\n", encoding="utf-8")
        run_git(box, "add", "staged.txt")
        (box / "untracked.txt").write_text("u\n", encoding="utf-8")
        files = local_changed_files(box, base, "HEAD")
        check(
            "改动集合包含已提交 + 暂存 + 未暂存 + 未跟踪文件",
            {"committed.txt", "tracked.txt", "staged.txt", "untracked.txt"} <= set(files),
        )
        check("无效 rev 被识破", not rev_ok(box, "no-such-rev") and rev_ok(box, base))

    ran: list[str] = []

    def fail_second(argv: list[str], _root: pathlib.Path) -> int:
        ran.append(argv[-1])
        return 1 if len(ran) == 2 else 0

    three = [
        ("one", [["cmd", "one"]]),
        ("two", [["cmd", "two"]]),
        ("three", [["cmd", "three"]]),
    ]
    rc = run_steps(three, pathlib.Path("."), invoke=fail_second, verbose=False)
    check("任一步失败立即停止并返回非零", rc == 1 and ran == ["one", "two"])

    ran.clear()

    def fail_first_package(argv: list[str], _root: pathlib.Path) -> int:
        ran.append(argv[-1])
        return 1

    rc = run_steps(
        [
            ("fmt", [["cargo", "fmt", "-p", "a"], ["cargo", "fmt", "-p", "b"]]),
            ("clippy", [["cmd", "clippy"]]),
        ],
        pathlib.Path("."),
        invoke=fail_first_package,
        verbose=False,
    )
    check("同一门内的逐包命令失败也立即停止", rc == 1 and ran == ["a"])

    ran.clear()

    def all_ok(argv: list[str], _root: pathlib.Path) -> int:
        ran.append(argv[-1])
        return 0

    rc = run_steps(three, pathlib.Path("."), invoke=all_ok, verbose=False)
    check("全部成功按顺序跑完并返回 0", rc == 0 and ran == ["one", "two", "three"])

    failed = [label for label, ok in checks if not ok]
    for label, ok in checks:
        print(f"  {'FAILED' if not ok else 'ok    '} {label}")
    print(f"self-test: {len(checks) - len(failed)}/{len(checks)} passed")
    return 1 if failed else 0


def main(argv: list[str]) -> int:
    if "--self-test" in argv:
        return self_test()

    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sub = ap.add_subparsers(dest="command", required=True)

    p_fast = sub.add_parser("fast", help="按改动范围跑 fmt / clippy / nextest")
    p_fast.add_argument("--base", help="比对基线；默认取 HEAD 与 origin/main 的 merge-base")
    p_fast.add_argument("--head", default="HEAD", help="与 base 比较的提交（默认 HEAD）")
    p_fast.add_argument("--dry-run", action="store_true", help="只打印将要执行的命令")

    p_ci = sub.add_parser("ci", help="全量工作区 fmt / clippy / nextest / doctest")
    p_ci.add_argument("--dry-run", action="store_true", help="只打印将要执行的命令")

    p_scope = sub.add_parser("scope", help="只显示作用域决策，不跑 cargo")
    p_scope.add_argument("--base", help="比对基线；默认取 HEAD 与 origin/main 的 merge-base")
    p_scope.add_argument("--head", default="HEAD", help="与 base 比较的提交（默认 HEAD）")
    p_scope.add_argument("--json", action="store_true")

    args = ap.parse_args(argv)
    root = ROOT

    if args.command == "ci":
        print("dev.py ci：全量工作区 Rust 门（fmt / clippy / nextest / doctest）", flush=True)
        packages = workspace_packages(root)
        if packages is None:
            return 2
        return run_steps(build_steps({}, "ci", packages), root, dry_run=args.dry_run)

    if args.command in ("fast", "scope") and args.base is not None and not rev_ok(root, args.base):
        print(f"dev.py: --base 不是有效提交：{args.base}", file=sys.stderr)
        return 2

    base = args.base
    if base is None:
        base = resolve_default_base(root)
        if base is None:
            print("dev.py: 未找到 origin/main 或 main 的 merge-base，按工作区改动确定范围", file=sys.stderr)
    files = local_changed_files(root, base, args.head)
    scope, packages = compute_scope(root, files)

    if args.command == "scope":
        scope["base"] = base or ""
        scope["files"] = files
        ci_scope.emit(scope, "json" if args.json else "plain", sys.stdout)
        return 0

    print(
        f"dev.py fast：base={base[:12] if base else '工作区'}，改动 {len(files)} 个文件，"
        f"范围={describe_scope(scope)}",
        flush=True,
    )
    if packages is None:
        print("dev.py: 无法读取 workspace 包列表 => fmt 门不能空跑", file=sys.stderr)
        return 2
    steps = build_steps(scope, "fast", packages, files)
    if not steps:
        print(
            "dev.py fast：没有受影响的 Rust crate，也没有需要跑的轻量 Python 门；"
            "全量检查用 `python scripts/dev.py ci`。",
            flush=True,
        )
        return 0
    return run_steps(steps, root, dry_run=args.dry_run)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))