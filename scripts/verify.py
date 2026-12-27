#!/usr/bin/env python3
"""统一验证入口：Verus 规格证明 + 与主库实现的对拍。

用法：
    python scripts/verify.py              # 检查工具链 → cargo-verus verify → cargo test
    python scripts/verify.py --install    # 下载并校验固定版本 Verus / Z3 到 ~/tools
    python scripts/verify.py --json       # 机器可读报告（CI / 下游复用）
    python scripts/verify.py --only verify|bridge

环境变量：
    TRIT_VERUS_DIR          Verus 解压目录（默认 ~/tools/verus-x86-linux 或 verus-x86-win）
    TRIT_Z3_DIR             Z3 解压目录（默认 ~/tools/z3-4.16.0-x64-glibc-2.39 / win）
    TRIT_VERUS_TOOLCHAIN    rustup toolchain（默认 1.100.0-<host>）

平台说明：
    Linux 走官方 x86-linux release；Windows release 需要 MSVC linker
    （Visual Studio Build Tools）。没有 MSVC 时请在 WSL 里运行本脚本。
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import platform
import shutil
import subprocess
import sys
import time
import urllib.request
import zipfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERUS_DIR = ROOT / "verus"

VERUS_VERSION = "0.2026.11.22.1ce6a59"
VERUS_SHA256 = {
    "linux": "c955d5958877f4f907cce80aa996d4239a481984829d82e325938c7bf242b0db",
    "windows": "3e7d238871baf6fe90d4fa978ee2fdf99f2f4589b198e3eeb1f2ddc7038f08a5",
}
VERUS_ASSET = {
    "linux": f"verus-{VERUS_VERSION}-x86-linux.zip",
    "windows": f"verus-{VERUS_VERSION}-x86-win.zip",
}
Z3_VERSION = "4.16.0"
Z3_SHA256 = {
    "linux": "7288c49a5bd6dbafd7b0b0d1f65956b91672da24b08f09242919af159be3418e",
    "windows": "de4d813e47202394a093547dbdb5699ee076529aa853463e007539775cd7e836",
}
Z3_ASSET = {
    "linux": "z3-4.16.0-x64-glibc-2.39.zip",
    "windows": "z3-4.16.0-x64-win.zip",
}
RELEASE_BASE = "https://github.com/verus-lang/verus/releases/download"
Z3_BASE = "https://github.com/Z3Prover/z3/releases/download/z3-4.16.0"

# Kani harness：`crates/trit-core/kani/proofs.rs`、`crates/trit-ops/kani/proofs.rs`
# 与 `crates/trit-ir/kani/proofs.rs` 里逐条 `#[kani::proof]`。每项是
# `(package, harness, extra_args)`。trit-ir 的两条锚点覆盖 `Ir::eval` 的节点分派与
# `passes::eval_op` 的常量折叠算子分派；使用固定符号化节点表并关闭 Kani 默认自动
# 检查（内存/溢出等）以压住无分支路径开销，显式 `assert!` 全部保留。
# trit-ops 的 `--no-overflow-checks` 让 Kani 按 IEEE-754 语义验证 NaN/Inf 特殊值
# 路径（否则 CBMC 把 NaN 当作 UB 检查失败）；断言仍全部保留。
KANI_HARNESSES = (
    ("trit-core", "not_involution", ()),
    ("trit-core", "and_commutes", ()),
    ("trit-core", "de_morgan", ()),
    ("trit-ops", "mask_lut_matches_bits", ("--lib", "--features", "bench-tools", "--no-overflow-checks")),
    ("trit-ops", "hsum_concrete_lane_order", ("--lib", "--features", "bench-tools", "--no-overflow-checks")),
    ("trit-ops", "row_dot_mask_empty_and_zero", ("--lib", "--features", "bench-tools", "--no-overflow-checks")),
    ("trit-ops", "row_dot_f32_tail_lengths", ("--lib", "--features", "bench-tools", "--no-overflow-checks")),
    ("trit-ops", "row_dot_f32_special_tail", ("--lib", "--features", "bench-tools", "--no-overflow-checks")),
    ("trit-ops", "quantize_rejects_nonfinite_all_bits", ("--lib", "--features", "bench-tools", "--no-overflow-checks")),
    ("trit-ops", "quantize_rejects_unaligned", ("--lib", "--features", "bench-tools", "--no-overflow-checks")),
    ("trit-ir", "ir_eval_matches_lean_model", ("--lib", "--default-unwind", "14", "--no-default-checks")),
    ("trit-ir", "eval_op_matches_lean_model", ("--lib", "--default-unwind", "8", "--no-default-checks")),
)

# proptest：`crates/trit-core/tests/proptest_algebra.rs` 的三个模块名，也是测试过滤词。
PROPTEST_TARGETS = ("kleene", "lukasiewicz", "bochvar")


def host_os() -> str:
    system = platform.system().lower()
    if system == "windows":
        return "windows"
    if system == "linux":
        return "linux"
    raise SystemExit(f"verify: 暂不支持 {platform.system()}；请在 Linux / WSL 运行")


def host_toolchain() -> str:
    explicit = os.environ.get("TRIT_VERUS_TOOLCHAIN")
    if explicit:
        return explicit
    host = "x86_64-pc-windows-msvc" if host_os() == "windows" else "x86_64-unknown-linux-gnu"
    return f"1.100.0-{host}"


def default_verus_dir() -> Path:
    if os.environ.get("TRIT_VERUS_DIR"):
        return Path(os.environ["TRIT_VERUS_DIR"])
    name = "verus-x86-win" if host_os() == "windows" else "verus-x86-linux"
    return Path.home() / "tools" / name


def default_z3_dir() -> Path:
    if os.environ.get("TRIT_Z3_DIR"):
        return Path(os.environ["TRIT_Z3_DIR"])
    suffix = "win" if host_os() == "windows" else "glibc-2.39"
    return Path.home() / "tools" / f"z3-{Z3_VERSION}-x64-{suffix}"


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def download(url: str, dest: Path) -> None:
    print(f"verify: 下载 {url}")
    with urllib.request.urlopen(url) as response, dest.open("wb") as handle:
        shutil.copyfileobj(response, handle)


def install() -> None:
    """下载固定版本 Verus / Z3，校验 SHA-256 后解压到 ~/tools。"""
    os_name = host_os()
    tools = Path.home() / "tools"
    tools.mkdir(parents=True, exist_ok=True)

    targets = [
        (
            f"{RELEASE_BASE}/release%2F{VERUS_VERSION}/{VERUS_ASSET[os_name]}",
            VERUS_SHA256[os_name],
            tools / VERUS_ASSET[os_name],
            tools,
        ),
        (
            f"{Z3_BASE}/{Z3_ASSET[os_name]}",
            Z3_SHA256[os_name],
            tools / Z3_ASSET[os_name],
            tools,
        ),
    ]
    for url, expected, archive, out_dir in targets:
        if not archive.exists():
            download(url, archive)
        actual = sha256(archive)
        if actual != expected:
            raise SystemExit(f"verify: {archive.name} SHA-256 不匹配\n  期望 {expected}\n  实际 {actual}")
        print(f"verify: {archive.name} SHA-256 校验通过")
        with zipfile.ZipFile(archive) as bundle:
            bundle.extractall(out_dir)
        # zipfile 不保留 Unix 执行位；不补的话 shutil.which 会认为 verus/z3 不可执行。
        for name in ("verus", "cargo-verus", "rust_verify", "z3"):
            for binary in out_dir.rglob(name):
                binary.chmod(binary.stat().st_mode | 0o111)
    print("verify: 安装完成；再跑一次 python scripts/verify.py 执行验证")


def tool_env() -> dict[str, str]:
    env = os.environ.copy()
    verus_dir = default_verus_dir()
    z3_dir = default_z3_dir()
    z3_bin = z3_dir / "bin"
    paths = [str(verus_dir), str(z3_bin), str(Path.home() / ".cargo" / "bin")]
    env["PATH"] = os.pathsep.join(paths + [env.get("PATH", "")])
    env.setdefault("RUSTUP_HOME", str(Path.home() / ".rustup"))
    env.setdefault("CARGO_HOME", str(Path.home() / ".cargo"))
    # 本机 Windows 的 ~/.cargo/config.toml 可能配置 sccache；WSL 里不可执行。
    # 空字符串按 cargo 语义表示“禁用 wrapper”。
    env.setdefault("RUSTC_WRAPPER", "")
    env["RUSTUP_TOOLCHAIN"] = host_toolchain()
    env.setdefault("CARGO_TERM_COLOR", "never")
    return env


def find_tool(name: str) -> str:
    # 以 tool_env 的 PATH 为准：CI 里 verus/z3 刚解压到 ~/tools，当前进程 PATH 还没有它们。
    candidate = shutil.which(name, path=tool_env()["PATH"])
    if candidate:
        return candidate
    raise SystemExit(f"verify: 找不到 {name}；先跑 python scripts/verify.py --install")


def run(cmd: list[str], env: dict[str, str], cwd: Path) -> subprocess.CompletedProcess[str]:
    print("verify: $", " ".join(cmd))
    return subprocess.run(cmd, cwd=cwd, env=env, text=True, capture_output=True)


def check_toolchain(env: dict[str, str]) -> str:
    verus = find_tool("verus.exe" if host_os() == "windows" else "verus")
    result = run([verus, "--version"], env, ROOT)
    if result.returncode != 0:
        sys.stderr.write(result.stdout + result.stderr)
        raise SystemExit("verify: verus --version 失败；检查 TRIT_VERUS_TOOLCHAIN 与 rustup")
    version = next(
        (line.strip() for line in result.stdout.splitlines() if "Version:" in line),
        result.stdout.strip().splitlines()[0] if result.stdout.strip() else "unknown",
    )
    rustup = find_tool("rustup")
    installed = run([rustup, "toolchain", "list"], env, ROOT)
    if host_toolchain() not in installed.stdout:
        raise SystemExit(
            f"verify: 缺少 rustup toolchain {host_toolchain()}；"
            f"运行 rustup toolchain install {host_toolchain()} --profile minimal"
        )
    return version


def now_utc() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def entry(
    name: str,
    kind: str,
    required: bool,
    status: str,
    seconds: float,
    summary: str = "",
    reason: str = "",
    metrics: dict[str, object] | None = None,
    tool_version: str = "",
) -> dict[str, object]:
    """报告里的一项；`status` 只有 pass / skip / fail 三种。"""
    item: dict[str, object] = {
        "name": name,
        "kind": kind,
        "required": required,
        "status": status,
        "seconds": round(seconds, 2),
    }
    if summary:
        item["summary"] = summary
    if reason:
        item["reason"] = reason
    if metrics:
        item["metrics"] = metrics
    if tool_version:
        item["tool_version"] = tool_version
    return item


def counts(report: dict[str, object]) -> dict[str, int]:
    out = {"pass": 0, "skip": 0, "fail": 0}
    for item in report["engines"]:  # type: ignore[index]
        out[item["status"]] = out.get(item["status"], 0) + 1
    return out


def report_ok(report: dict[str, object]) -> bool:
    """required 项必须 pass；任何 fail 都判红；skip 不贡献绿。"""
    for item in report["engines"]:  # type: ignore[index]
        if item["status"] == "fail":
            return False
        if item["required"] and item["status"] != "pass":
            return False
    return True


def emit(report: dict[str, object], args: argparse.Namespace) -> int:
    report["ok"] = report_ok(report)
    text = json.dumps(report, ensure_ascii=False, indent=2)
    if args.report:
        path = Path(args.report)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text + "\n", encoding="utf-8")
    if args.json:
        print(text)
    else:
        tally = counts(report)
        print(
            f"verify 报告：{len(report['engines'])} 项，"  # type: ignore[arg-type]
            f"pass {tally['pass']} / skip {tally['skip']} / fail {tally['fail']}"
        )
        print("verify: OK" if report["ok"] else "verify: FAILED")
    return 0 if report["ok"] else 1


def last_line(output: str) -> str:
    lines = [line.strip() for line in output.splitlines() if line.strip()]
    return lines[-1] if lines else ""


def find_line(output: str, needle: str) -> str:
    return next((line.strip() for line in output.splitlines() if needle in line), "")


def verified_count(summary: str) -> int | None:
    """从 `verification results:: 188 verified, 0 errors` 里取条数。"""
    marker = " verified"
    if marker not in summary:
        return None
    try:
        return int(summary.split(marker)[0].rsplit(" ", 1)[-1])
    except ValueError:
        return None


def kani_version(env: dict[str, str]) -> tuple[str, str]:
    """返回 `(版本行, 失败理由)`；`cargo kani` 不可用时版本为空、理由非空。"""
    cargo = find_tool("cargo")
    result = run([cargo, "kani", "--version"], env, ROOT)
    output = (result.stdout + result.stderr).strip()
    if result.returncode != 0:
        reason = (
            find_line(output, "no such command")
            or find_line(output, "error")
            or last_line(output)
        )
        return "", reason or "cargo kani 不可用"
    return find_line(output, "Kani Rust Verifier") or last_line(output), ""


def run_kani(report: dict[str, object], env: dict[str, str], args: argparse.Namespace) -> None:
    """逐条跑 trit-core / trit-ops / trit-ir 的 Kani harness；缺工具链记一条 skip。"""
    version, error = kani_version(env)
    if error:
        report["engines"].append(  # type: ignore[union-attr]
            entry(
                "kani.toolchain",
                "kani",
                True,
                "skip",
                0.0,
                reason=f"{error}（Kani 只支持 Linux / macOS；CI 的 ubuntu job 必跑）",
            )
        )
        return
    cargo = find_tool("cargo")
    for package, harness, extra_args in KANI_HARNESSES:
        started = time.monotonic()
        result = run(
            [cargo, "kani", "-p", package, *extra_args, "--harness", harness], env, ROOT
        )
        output = result.stdout + result.stderr
        if not args.json:
            sys.stdout.write(output)
        successful = output.count("VERIFICATION:- SUCCESSFUL")
        failed = output.count("VERIFICATION:- FAILED") + output.count(
            "VERIFICATION:- FAILURE"
        )
        ok = result.returncode == 0 and successful == 1 and failed == 0
        report["engines"].append(  # type: ignore[union-attr]
            entry(
                f"kani.{harness}",
                "kani",
                True,
                "pass" if ok else "fail",
                time.monotonic() - started,
                summary=find_line(output, "VERIFICATION:-") or last_line(output),
                reason="" if ok else last_line(output),
                metrics={"successful": successful, "failed": failed},
                tool_version=version,
            )
        )
        if not ok:
            return


def test_passed(output: str) -> int | None:
    """从 cargo test 的 `test result: ok. N passed` 里取条数。"""
    marker = "test result: ok. "
    for line in output.splitlines():
        if marker in line:
            try:
                return int(line.split(marker, 1)[1].split(" passed", 1)[0])
            except ValueError:
                return None
    return None


def run_proptest(report: dict[str, object], env: dict[str, str], args: argparse.Namespace) -> None:
    """按三个代数模块跑 `tests/proptest_algebra.rs`，每个模块一条报告。"""
    cargo = find_tool("cargo")
    # 本引擎沿用 Verus 的固定工具链（1.100.0，低于 workspace MSRV 1.101）跑；它只验代数律，
    # 不是 MSRV 门（MSRV 由 CI 的 `MSRV (1.101)` job 用 1.101.0 守）。显式让 cargo 忽略
    # rust-version 下限，否则 cargo 以「trit-core requires rustc 1.101」直接拒绝编译。
    # Verus 的 Windows release 要 MSVC；本机开发默认是 GNU 工具链（无 VS 时 MSVC 不能链接）。
    # proptest 不碰 Verus，Windows 上改用已装的 GNU 工具链，别把 MSVC 的缺链接器带进来。
    if host_os() == "windows":
        env = dict(env)
        env["RUSTUP_TOOLCHAIN"] = "1.100.0-x86_64-pc-windows-gnu"
    for target in PROPTEST_TARGETS:
        started = time.monotonic()
        result = run(
            [
                cargo,
                "test",
                "--ignore-rust-version",
                "-p",
                "trit-core",
                "--test",
                "proptest_algebra",
                target,
            ],
            env,
            ROOT,
        )
        output = result.stdout + result.stderr
        if not args.json:
            sys.stdout.write(output)
        passed = test_passed(output)
        ok = result.returncode == 0 and passed is not None and passed > 0
        report["engines"].append(  # type: ignore[union-attr]
            entry(
                f"proptest.{target}",
                "proptest",
                True,
                "pass" if ok else "fail",
                time.monotonic() - started,
                summary=find_line(output, "test result:") or last_line(output),
                reason="" if ok else last_line(output),
                metrics={"tests": passed or 0},
            )
        )
        if not ok:
            return


def main() -> int:
    parser = argparse.ArgumentParser(
        description="统一验证入口（M4：schema v1 报告；引擎 Verus / Kani / proptest）"
    )
    parser.add_argument("--install", action="store_true", help="下载并校验 Verus / Z3")
    parser.add_argument("--json", action="store_true", help="把报告打到 stdout")
    parser.add_argument("--report", help="把 schema v1 报告写到这个路径")
    parser.add_argument(
        "--only", choices=["sync", "verify", "bridge"], help="只跑 verus 的其中一步（兼容旧用法）"
    )
    parser.add_argument(
        "--engine",
        choices=["verus", "kani", "proptest", "all"],
        help="跑哪类引擎（verus / kani / proptest / all；默认 verus）",
    )
    args = parser.parse_args()
    if args.only and args.engine:
        parser.error("--only 与 --engine 不能同时给")

    if args.install:
        install()
        return 0

    env = tool_env()
    report: dict[str, object] = {
        "schema": 1,
        "ok": False,
        "started_at": now_utc(),
        "host": host_os(),
        "verus_version": VERUS_VERSION,
        "toolchain": host_toolchain(),
        "engines": [],
    }
    steps = {"sync", "proofs", "bridge"}
    want_verus = args.engine in (None, "verus", "all")
    want_kani = args.engine in ("kani", "all")
    want_proptest = args.engine in ("proptest", "all")
    if not want_verus:
        if want_kani:
            run_kani(report, env, args)
        if want_proptest:
            run_proptest(report, env, args)
        return emit(report, args)
    if args.only == "sync":
        steps = {"sync"}
    elif args.only == "verify":
        steps = {"proofs"}
    elif args.only == "bridge":
        steps = {"bridge"}

    # 同步门：verus/src/k3_impl.rs 的函数体必须与主库 value.rs 的 K3 实现一致。
    if "sync" in steps:
        started = time.monotonic()
        result = run([sys.executable, "scripts/check_k3_impl.py"], env, ROOT)
        output = result.stdout + result.stderr
        if not args.json:
            sys.stdout.write(output)
        report["engines"].append(  # type: ignore[union-attr]
            entry(
                "verus.sync",
                "verus",
                True,
                "pass" if result.returncode == 0 else "fail",
                time.monotonic() - started,
                summary=last_line(output),
                reason="" if result.returncode == 0 else last_line(output),
            )
        )
        if result.returncode != 0:
            return emit(report, args)

    if args.only == "sync":
        return emit(report, args)

    try:
        version = check_toolchain(env)
    except SystemExit as exc:
        message = str(exc) or "Verus 工具链不可用"
        report["engines"].append(  # type: ignore[union-attr]
            entry("verus.toolchain", "verus", True, "skip", 0.0, reason=message)
        )
        return emit(report, args)
    report["verus_cli"] = version

    if "proofs" in steps:
        started = time.monotonic()
        cargo_verus = find_tool("cargo-verus.exe" if host_os() == "windows" else "cargo-verus")
        result = run([cargo_verus, "verify"], env, VERUS_DIR)
        output = result.stdout + result.stderr
        if not args.json:
            sys.stdout.write(output)
        summary = find_line(output, "verification results::")
        metrics = {}
        verified = verified_count(summary)
        if verified is not None:
            metrics["verified"] = verified
        report["engines"].append(  # type: ignore[union-attr]
            entry(
                "verus.proofs",
                "verus",
                True,
                "pass" if result.returncode == 0 else "fail",
                time.monotonic() - started,
                summary=summary,
                reason="" if result.returncode == 0 else last_line(output),
                metrics=metrics,
                tool_version=version,
            )
        )
        if result.returncode != 0:
            return emit(report, args)

    if "bridge" in steps:
        started = time.monotonic()
        cargo = find_tool("cargo")
        # bridge 是 Rust 表对齐测试（不是证明），跟着 Verus 固定工具链 1.100.0 跑；
        # workspace MSRV 已抬到 1.101，用 --ignore-rust-version 越过 cargo 的版本闸。
        result = run([cargo, "test", "--ignore-rust-version"], env, VERUS_DIR)
        output = result.stdout + result.stderr
        if not args.json:
            sys.stdout.write(output)
        report["engines"].append(  # type: ignore[union-attr]
            entry(
                "verus.bridge",
                "verus",
                True,
                "pass" if result.returncode == 0 else "fail",
                time.monotonic() - started,
                summary=find_line(output, "test result:"),
                reason="" if result.returncode == 0 else last_line(output),
                tool_version=version,
            )
        )
        if result.returncode != 0:
            return emit(report, args)

    if want_kani:
        run_kani(report, env, args)
    if want_proptest:
        run_proptest(report, env, args)

    return emit(report, args)


if __name__ == "__main__":
    raise SystemExit(main())
