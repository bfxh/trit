#!/usr/bin/env python3
"""发版体积门：记录三平台产物的未压缩/压缩后体积与构建耗时，超基线即判失败。

用法：
  python scripts/release_size.py check \
      --target x86_64-unknown-linux-gnu \
      --binary target/x86_64-unknown-linux-gnu/dist/trit \
      --archive dist/trit-linux-x86_64.tar.gz \
      --build-seconds 42 --out artifacts/release-size.json
  python scripts/release_size.py record --target ... --binary ... --archive ...
  python scripts/release_size.py validate
  python scripts/release_size.py --self-test

口径：
  - binary_bytes 是硬上限：超过基线 rc=1，防止依赖链无意变大；
  - archive_bytes 同样是上限，但允许 4 KiB 压缩/元数据抖动（超基线先告警，超基线+容差才判失败）；
  - build_seconds 只告警（超过基线 1.5 倍），不因 runner 抖动误判红；
  - 基线缺 target、文件缺失、归档名与基线不一致都 fail-closed；
  - check 即使失败也写 --out，CI 仍能留下实际读数。
"""
from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime, timezone
from pathlib import Path

for _stream in (sys.stdout, sys.stderr):
    if hasattr(_stream, "reconfigure"):
        _stream.reconfigure(encoding="utf-8", errors="replace")

DEFAULT_BASELINE = Path(__file__).resolve().parent / "release_size_baseline.json"
SCHEMA = 1
PROFILE = "dist"
BUILD_WARN_FACTOR = 1.5
ARCHIVE_JITTER_BYTES = 4096
EXPECTED_PLATFORMS = {
    "x86_64-unknown-linux-gnu": ("trit-linux-x86_64", "trit-linux-x86_64.tar.gz"),
    "x86_64-pc-windows-msvc": ("trit-windows-x86_64", "trit-windows-x86_64.zip"),
    "aarch64-apple-darwin": ("trit-macos-aarch64", "trit-macos-aarch64.tar.gz"),
}


def human_bytes(value: int) -> str:
    return f"{value:,} B"


def delta_text(actual: int, limit: int) -> str:
    diff = actual - limit
    pct = diff * 100.0 / limit if limit else 0.0
    return f"{diff:+,} B（{pct:+.1f}%）"


def file_bytes(path: Path) -> int:
    if not path.is_file():
        raise ValueError(f"文件不存在：{path}")
    size = path.stat().st_size
    if size <= 0:
        raise ValueError(f"文件为空：{path}")
    return size


def load_baseline(path: Path) -> dict:
    if not path.is_file():
        raise ValueError(f"基线不存在：{path}")
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        raise ValueError(f"基线读不了：{path}（{exc}）") from exc
    if not isinstance(data, dict) or data.get("schema") != SCHEMA:
        raise ValueError(f"基线 schema 必须是 {SCHEMA}：{path}")
    if not isinstance(data.get("platforms"), dict):
        raise ValueError(f"基线缺 platforms 对象：{path}")
    return data


def validate_baseline(data: dict) -> list[str]:
    errors: list[str] = []
    if data.get("profile") != PROFILE:
        errors.append(f"基线 profile 必须是 {PROFILE!r}（实际 {data.get('profile')!r}）")
    platforms = data.get("platforms")
    if not isinstance(platforms, dict):
        return errors + ["基线缺 platforms 对象"]
    for target, (asset, archive) in EXPECTED_PLATFORMS.items():
        entry = platforms.get(target)
        if not isinstance(entry, dict):
            errors.append(f"基线缺少平台：{target}")
            continue
        if entry.get("asset") != asset or entry.get("archive") != archive:
            errors.append(f"基线 {target} 的 asset/archive 应为 {asset}/{archive}")
        for key in ("binary_bytes", "archive_bytes"):
            value = entry.get(key)
            if not isinstance(value, int) or isinstance(value, bool) or value <= 0:
                errors.append(f"基线 {target}.{key} 必须是正整数（实际 {value!r}）")
        seconds = entry.get("build_seconds")
        if not isinstance(seconds, (int, float)) or isinstance(seconds, bool) or seconds <= 0:
            errors.append(f"基线 {target}.build_seconds 必须是正数（实际 {seconds!r}）")
    extra = sorted(set(platforms) - set(EXPECTED_PLATFORMS))
    if extra:
        errors.append(f"基线含未登记平台：{', '.join(extra)}")
    return errors


def build_report(
    target: str,
    binary: Path,
    archive: Path,
    build_seconds: float | None,
    baseline: dict,
) -> dict:
    now = datetime.now(timezone.utc).isoformat()
    report: dict = {
        "schema": SCHEMA,
        "target": target,
        "profile": baseline.get("profile"),
        "binary": str(binary),
        "archive": str(archive),
        "binary_bytes": None,
        "archive_bytes": None,
        "build_seconds": build_seconds,
        "baseline": None,
        "ok": False,
        "violations": [],
        "warnings": [],
        "checked_at": now,
    }
    entry = baseline.get("platforms", {}).get(target)
    if not isinstance(entry, dict):
        report["violations"].append(f"基线没有 target {target}（先 record 登记或补基线）")
        return report
    try:
        binary_bytes = file_bytes(binary)
        archive_bytes = file_bytes(archive)
    except ValueError as exc:
        report["violations"].append(str(exc))
        return report
    report["binary_bytes"] = binary_bytes
    report["archive_bytes"] = archive_bytes
    report["baseline"] = {
        "asset": entry.get("asset"),
        "archive": entry.get("archive"),
        "binary_bytes": entry.get("binary_bytes"),
        "archive_bytes": entry.get("archive_bytes"),
        "build_seconds": entry.get("build_seconds"),
    }
    expected_archive = entry.get("archive")
    archive_name = archive.name
    if archive_name != expected_archive:
        report["violations"].append(
            f"归档名不匹配：实际 {archive_name}，基线 {expected_archive}（检查错平台产物）"
        )
    limit_binary = entry.get("binary_bytes")
    limit_archive = entry.get("archive_bytes")
    if not isinstance(limit_binary, int) or limit_binary <= 0:
        report["violations"].append(f"基线 binary_bytes 非法：{limit_binary!r}")
    elif binary_bytes > limit_binary:
        report["violations"].append(
            f"binary {human_bytes(binary_bytes)} > 上限 {human_bytes(limit_binary)}"
            f"（{delta_text(binary_bytes, limit_binary)}）"
        )
    if not isinstance(limit_archive, int) or limit_archive <= 0:
        report["violations"].append(f"基线 archive_bytes 非法：{limit_archive!r}")
    elif archive_bytes > limit_archive + ARCHIVE_JITTER_BYTES:
        report["violations"].append(
            f"archive {human_bytes(archive_bytes)} > 基线 {human_bytes(limit_archive)}"
            f" + 容差 {ARCHIVE_JITTER_BYTES} B（{delta_text(archive_bytes, limit_archive)}）"
        )
    elif archive_bytes > limit_archive:
        report["warnings"].append(
            f"archive {human_bytes(archive_bytes)} 超基线 {human_bytes(limit_archive)}"
            f"（{delta_text(archive_bytes, limit_archive)}），在 {ARCHIVE_JITTER_BYTES} B 压缩抖动容差内"
        )
    baseline_build = entry.get("build_seconds")
    if (
        isinstance(baseline_build, (int, float))
        and not isinstance(baseline_build, bool)
        and build_seconds is not None
    ):
        if build_seconds > baseline_build * BUILD_WARN_FACTOR:
            report["warnings"].append(
                f"build {build_seconds:.1f}s > 基线 {baseline_build:.1f}s 的 "
                f"{BUILD_WARN_FACTOR:.1f} 倍（runner 抖动只提示，不判失败）"
            )
    report["ok"] = not report["violations"]
    return report


def write_report(report: dict, out: str | None) -> None:
    if not out:
        return
    path = Path(out)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\n")


def print_report(report: dict) -> None:
    base = report.get("baseline") or {}
    if report.get("binary_bytes") is not None and base.get("binary_bytes"):
        summary = (
            f"{report['target']}: binary {human_bytes(report['binary_bytes'])} / "
            f"{human_bytes(base['binary_bytes'])}；archive {human_bytes(report['archive_bytes'])} / "
            f"{human_bytes(base['archive_bytes'])}"
        )
        if report.get("build_seconds") is not None:
            summary += f"；build {report['build_seconds']:.1f}s / {base.get('build_seconds', 0):.1f}s"
        print(("OK " if report["ok"] else "FAIL ") + summary)
    for violation in report["violations"]:
        print(f"FAIL {violation}")
    for warning in report["warnings"]:
        print(f"WARN {warning}")


def run_check(args: argparse.Namespace) -> int:
    baseline_path = Path(args.baseline)
    try:
        baseline = load_baseline(baseline_path)
    except ValueError as exc:
        report = {
            "schema": SCHEMA,
            "target": args.target,
            "binary": args.binary,
            "archive": args.archive,
            "ok": False,
            "violations": [str(exc)],
            "warnings": [],
            "checked_at": datetime.now(timezone.utc).isoformat(),
        }
    else:
        report = build_report(
            args.target,
            Path(args.binary),
            Path(args.archive),
            args.build_seconds,
            baseline,
        )
    write_report(report, args.out)
    print_report(report)
    return 0 if report["ok"] else 1


def run_record(args: argparse.Namespace) -> int:
    baseline_path = Path(args.baseline)
    try:
        baseline = load_baseline(baseline_path)
        binary_bytes = file_bytes(Path(args.binary))
        archive_bytes = file_bytes(Path(args.archive))
    except ValueError as exc:
        print(f"FAIL {exc}")
        return 1
    entry = baseline["platforms"].get(args.target)
    if entry is None:
        if not args.asset:
            print(f"FAIL 基线没有 target {args.target}；新增平台请带 --asset")
            return 1
        entry = {"asset": args.asset, "archive": Path(args.archive).name}
        baseline["platforms"][args.target] = entry
    old_binary, old_archive = entry.get("binary_bytes"), entry.get("archive_bytes")
    entry.update({
        "asset": entry.get("asset"),
        "archive": Path(args.archive).name,
        "binary_bytes": binary_bytes,
        "archive_bytes": archive_bytes,
        "build_seconds": args.build_seconds,
        "measured_at": datetime.now(timezone.utc).isoformat(),
    })
    baseline_path.write_text(
        json.dumps(baseline, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    print(
        f"OK record {args.target}: binary {old_binary} -> {binary_bytes}，"
        f"archive {old_archive} -> {archive_bytes}，build_seconds -> {args.build_seconds}"
    )
    return 0


def run_validate(args: argparse.Namespace) -> int:
    try:
        baseline = load_baseline(Path(args.baseline))
    except ValueError as exc:
        print(f"FAIL {exc}")
        return 1
    errors = validate_baseline(baseline)
    if errors:
        print("\n".join(f"FAIL {item}" for item in errors))
        return 1
    print(f"OK {Path(args.baseline).name}: {len(baseline['platforms'])} 个平台基线有效")
    return 0


def self_test() -> int:
    import tempfile

    failures: list[str] = []

    def check(name: str, actual, expected) -> None:
        if actual != expected:
            failures.append(f"{name}: 期望 {expected!r}，实际 {actual!r}")

    with tempfile.TemporaryDirectory(prefix="trit-size-") as tmp:
        root = Path(tmp)
        binary = root / "trit"
        archive = root / "trit-t.tar.gz"
        binary.write_bytes(b"x" * 100)
        archive.write_bytes(b"y" * 60)
        baseline = {
            "schema": SCHEMA,
            "profile": PROFILE,
            "platforms": {
                "t": {
                    "asset": "trit-t",
                    "archive": "trit-t.tar.gz",
                    "binary_bytes": 100,
                    "archive_bytes": 60,
                    "build_seconds": 10.0,
                }
            },
        }
        baseline_path = root / "baseline.json"
        baseline_path.write_text(json.dumps(baseline), encoding="utf-8")

        ok = build_report("t", binary, archive, 10.0, baseline)
        check("持平应通过", ok["ok"], True)
        check("持平无违规", ok["violations"], [])

        binary.write_bytes(b"x" * 101)
        over_binary = build_report("t", binary, archive, 10.0, baseline)
        check("二进制超上限失败", over_binary["ok"], False)
        check("点名 binary 违规", any("binary" in row for row in over_binary["violations"]), True)
        binary.write_bytes(b"x" * 100)

        archive.write_bytes(b"y" * 61)
        jitter = build_report("t", binary, archive, 10.0, baseline)
        check("归档抖动容差内不失败", jitter["ok"], True)
        check("归档超基线给 warning", any("压缩抖动容差" in row for row in jitter["warnings"]), True)
        archive.write_bytes(b"y" * (60 + ARCHIVE_JITTER_BYTES + 1))
        over_archive = build_report("t", binary, archive, 10.0, baseline)
        check("归档超容差失败", over_archive["ok"], False)
        check("点名 archive 违规", any("archive" in row for row in over_archive["violations"]), True)
        archive.write_bytes(b"y" * 60)

        missing_target = build_report("other", binary, archive, 10.0, baseline)
        check("未知 target 失败", missing_target["ok"], False)
        check("未知 target 点名", any("基线没有 target" in row for row in missing_target["violations"]), True)

        wrong_archive = root / "trit-other.tar.gz"
        wrong_archive.write_bytes(b"y" * 10)
        mismatched = build_report("t", binary, wrong_archive, 10.0, baseline)
        check("归档名不匹配失败", mismatched["ok"], False)
        check("归档名点名", any("归档名不匹配" in row for row in mismatched["violations"]), True)

        missing_binary = build_report("t", root / "nope", archive, 10.0, baseline)
        check("缺二进制失败", missing_binary["ok"], False)

        slow = build_report("t", binary, archive, 20.0, baseline)
        check("耗时超基线只告警不失败", slow["ok"], True)
        check("耗时超基线产生 warning", any("build" in row for row in slow["warnings"]), True)
        fast = build_report("t", binary, archive, 14.0, baseline)
        check("耗时未超 1.5 倍不告警", fast["warnings"], [])

        out = root / "nested" / "report.json"
        args = argparse.Namespace(
            target="t", binary=str(binary), archive=str(archive),
            build_seconds=10.0, baseline=str(baseline_path), out=str(out),
        )
        check("check 通过 rc=0", run_check(args), 0)
        check("check 写 report", json.loads(out.read_text(encoding="utf-8"))["ok"], True)

        binary.write_bytes(b"x" * 101)
        check("check 超上限 rc=1", run_check(args), 1)
        check("失败也写 report", json.loads(out.read_text(encoding="utf-8"))["ok"], False)
        binary.write_bytes(b"x" * 100)

        record_args = argparse.Namespace(
            target="t", binary=str(binary), archive=str(archive),
            build_seconds=12.0, baseline=str(baseline_path), asset=None,
        )
        check("record rc=0", run_record(record_args), 0)
        saved = json.loads(baseline_path.read_text(encoding="utf-8"))["platforms"]["t"]
        check("record 更新 build_seconds", saved["build_seconds"], 12.0)
        check("record 保留 asset", saved["asset"], "trit-t")

        valid = run_validate(argparse.Namespace(baseline=str(baseline_path)))
        check("单平台夹具 validate 失败（缺三平台）", valid, 1)

    if failures:
        print("\n".join(f"FAIL {item}" for item in failures))
        return 1
    print("OK release_size self-test")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="trit 发版体积门")
    parser.add_argument("--self-test", action="store_true", help="跑自测")
    sub = parser.add_subparsers(dest="cmd")
    for name in ("check", "record"):
        proc = sub.add_parser(name)
        proc.add_argument("--target", required=True)
        proc.add_argument("--binary", required=True)
        proc.add_argument("--archive", required=True)
        proc.add_argument("--build-seconds", type=float, required=True)
        proc.add_argument("--baseline", default=str(DEFAULT_BASELINE))
        if name == "check":
            proc.add_argument("--out")
        else:
            proc.add_argument("--asset")
    validate = sub.add_parser("validate")
    validate.add_argument("--baseline", default=str(DEFAULT_BASELINE))
    args = parser.parse_args()

    if args.self_test:
        return self_test()
    if args.cmd == "check":
        return run_check(args)
    if args.cmd == "record":
        return run_record(args)
    if args.cmd == "validate":
        return run_validate(args)
    parser.print_help()
    return 2


if __name__ == "__main__":
    raise SystemExit(main())