"""输出写点棘轮：新出现的裸 `fs::write(` / `File::create(` 一律判红。

为什么要这道门：`#981`…`#1137` 这一串「输出路径可跟随链接写穿包外文件」的修复，
每次都是人眼巡检发现的；同类漏洞在 12 个 issue 之后还又冒出三批。裸写本身不是错，
但它必须是**显式选择**——要么走 `trit_fsguard::save::write` / `output_guard::write_bytes`，
要么在台账里登记一行并说明为什么可以裸写。

判红规则（与 `module_budget.py` 同款棘轮）：
- 现有行按「文件 + 归一化后的行」计数存台账；
- 出现台账里没有的行 → `NEW`；同一行计数变多 → `GREW`；
- 行变少 → 只提示，可 `--update` 收紧（收紧永远允许）；
- `--update` **不**登记新行；确有必要新增裸写时用 `--allow-new`，它会把将要放行的
  行打印出来，逼人看一眼。

扫描范围：`crates/**/src/**/*.rs`（测试文件一并扫——它们在 `src` 里也会写盘，
但要靠台账显式放行）。
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BASELINE = ROOT / "scripts" / "output_write_baseline.json"
PATTERN = re.compile(r"(std::)?fs::write\(|\bFile::create\(")
SKIP_DIRS = {"target", ".git"}


def scan(root: Path) -> dict[str, int]:
    """返回 {"<相对路径>\t<归一化行>": 次数}。"""
    sizes: dict[str, int] = {}
    for path in sorted(root.rglob("*.rs")):
        rel = path.relative_to(root)
        parts = set(rel.parts)
        if parts & SKIP_DIRS or "src" not in rel.parts or rel.parts[0] != "crates":
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        rel = rel.as_posix()
        for line in text.splitlines():
            if not PATTERN.search(line):
                continue
            key = rel + "\t" + " ".join(line.split())
            sizes[key] = sizes.get(key, 0) + 1
    return sizes


def load(path: Path) -> dict[str, int]:
    if not path.exists():
        return {}
    data = json.loads(path.read_text(encoding="utf-8"))
    return {str(k): int(v) for k, v in data.get("sites", {}).items()}


def save(path: Path, sites: dict[str, int]) -> None:
    payload = {
        "note": (
            "裸 fs::write / File::create 台账。--update 只收紧，**不**登记新行；"
            "新增裸写必须 trit_fsguard::save::write / output_guard::write_bytes，"
            "确需裸写时用 --allow-new 并接受评审。"
        ),
        "sites": {k: sites[k] for k in sorted(sites)},
    }
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="\n") as handle:
        handle.write(json.dumps(payload, ensure_ascii=False, indent=2) + "\n")


def check(root: Path, baseline_path: Path) -> tuple[list[str], list[str]]:
    sites = scan(root)
    caps = load(baseline_path)
    failures: list[str] = []
    notices: list[str] = []
    for key, count in sorted(sites.items()):
        file, line = key.split("\t", 1)
        cap = caps.get(key)
        if cap is None:
            failures.append(f"NEW: {file}: {line} —— 走闸门（trit_fsguard::save::write / output_guard::write_bytes），或在台账里显式放行")
        elif count > cap:
            failures.append(f"GREW: {file}: {line} ×{count} > 台账 {cap}")
        elif count < cap:
            notices.append(f"STALE: {file}: {line} 已降到 ×{count}（台账 {cap}）")
    for key in sorted(caps):
        if key not in sites:
            failures.append(f"GONE: 台账里的行已不存在 → {key}")
    return failures, notices


def update(root: Path, baseline_path: Path, allow_new: bool) -> int:
    sites = scan(root)
    caps = load(baseline_path)
    fresh = {k: v for k, v in sites.items() if k not in caps}
    if fresh and not allow_new:
        print("REFUSED: 台账只收紧，不登记新的裸写：")
        for key in sorted(fresh):
            file, line = key.split("\t", 1)
            print(f"  NEW {file}: {line}")
        print("要么改走闸门，要么加 --allow-new（会在下面逐行列出你放行了什么）。")
        return 1
    merged: dict[str, int] = {}
    for key, count in sites.items():
        merged[key] = min(caps.get(key, count), count)
    save(baseline_path, merged)
    print(f"baseline updated: {len(merged)} sites, {len(fresh)} newly allowed")
    for key in sorted(fresh):
        file, line = key.split("\t", 1)
        print(f"  ALLOWED {file}: {line}")
    return 0


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


def self_test() -> int:
    """反证必须真红：新裸写判红、走闸门不判红、计数变多判红、行消失判红。"""
    failures: list[str] = []
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        base = root / "scripts" / "baseline.json"
        _write(root / "crates/a/src/ok.rs", "pub fn f(){ trit_fsguard::save::write(p, b, \"x\"); }\n")
        _write(root / "crates/a/src/raw.rs", "fn g(){ std::fs::write(p, b); }\n")

        def run(*flags: str) -> int:
            if flags and flags[0] == "check":
                return 1 if check(root, base)[0] else 0
            return update(root, base, allow_new="--allow-new" in flags)

        if run("update") == 0:
            failures.append("update without baseline must refuse a new raw write")
        if run("update", "--allow-new") != 0:
            failures.append("--allow-new should register")
        if run("check") != 0:
            failures.append("green after allow-new")
        _write(
            root / "crates/a/src/raw.rs",
            "fn g(){ std::fs::write(p, b); }\nfn g(){ std::fs::write(p, b); }\n",
        )
        red, _ = check(root, base)
        if not any("GREW" in f for f in red):
            failures.append(f"expected GREW, got {red}")
        _write(root / "crates/a/src/new.rs", "fn i(){ std::fs::write(r, d); }\n")
        red, _ = check(root, base)
        if not any("NEW" in f for f in red):
            failures.append(f"expected NEW, got {red}")
        (root / "crates/a/src/new.rs").unlink()
        _write(root / "crates/a/src/raw.rs", "fn g(){ let _ = 3; }\n")
        red, _ = check(root, base)
        if not any("GONE" in f for f in red):
            failures.append(f"expected GONE, got {red}")
        (root / "crates/a/src/raw.rs").unlink()
        if run("update") != 0:
            failures.append("tightening (no new sites) must be allowed")
        if run("check") != 0:
            failures.append("green after tightening")

    print(f"self-test: {'FAIL' if failures else 'ok'}")
    for failure in failures:
        print("  FAIL " + failure)
    return 1 if failures else 0


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--update", action="store_true", help="收紧台账（不登记新行）")
    parser.add_argument("--allow-new", action="store_true", help="显式放行新裸写")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--root", type=Path, default=ROOT)
    parser.add_argument("--baseline", type=Path, default=BASELINE)
    args = parser.parse_args(argv)

    if args.self_test:
        return self_test()
    if args.update:
        return update(args.root, args.baseline, args.allow_new)

    failures, notices = check(args.root, args.baseline)
    for notice in notices:
        print("NOTE " + notice)
    for failure in failures:
        print("FAIL " + failure)
    if failures:
        return 1
    print("OK 没有新的裸输出写点（台账 %d 条）" % len(load(args.baseline)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
