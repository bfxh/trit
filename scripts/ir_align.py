#!/usr/bin/env python3
"""IR 证书的 Lean 锚点：同一份证书文本，Rust 与 Lean 各算一遍，逐字比对。

用法：`python3 scripts/ir_align.py`（仓库根执行；本机没有 `lake`/`lean` 时跳过并明说）。

被比对的两侧：

- Rust：`cargo run -p trit-ir --example ir_vectors` —— 先用 `cert::check` 复核，
  再打印证书里写明的代数与真值串；
- Lean：`lake env lean --run scripts/ir_vectors.lean` —— **只从证书文本**解析，
  独立重算 `3^n` 个赋值，打印同一组字段，并核对与证书自带真值串一致。

两侧打印的行必须完全一致（路径、代数、真值串）。任何一行不同都判红：这说明有一侧的
解析或求值与另一侧漂移了。`--self-test` 只跑比对器的反例，不碰工具链。
"""

from __future__ import annotations

import argparse
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CORPUS = ROOT / "crates" / "trit-ir" / "examples" / "ir-vectors"


def run(cmd: list[str], cwd: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=cwd, text=True, encoding="utf-8", capture_output=True)


def lines_of(proc: subprocess.CompletedProcess[str]) -> list[str]:
    return [line.rstrip("\r") for line in proc.stdout.splitlines() if line.strip()]


def diff(expected: list[str], actual: list[str]) -> list[str]:
    """逐行比对，返回人类可读的差异（最多前 5 条）。"""
    out: list[str] = []
    for index in range(max(len(expected), len(actual))):
        want = expected[index] if index < len(expected) else "<缺行>"
        got = actual[index] if index < len(actual) else "<缺行>"
        if want != got:
            out.append(f"第 {index + 1} 行\n  期望 {want}\n  实际 {got}")
            if len(out) >= 5:
                break
    return out


def self_test() -> int:
    checks: list[tuple[str, bool]] = []

    def check(label: str, cond: bool) -> None:
        checks.append((label, cond))

    good = ["a.cert\tk3\t012", "b.cert\tl3\t210"]
    check("完全一致无差异", diff(good, list(good)) == [])
    check("改一位就报差异", len(diff(good, ["a.cert\tk3\t011", "b.cert\tl3\t210"])) == 1)
    check("少一行也报", len(diff(good, ["a.cert\tk3\t012"])) == 1)
    check("多一行也报", len(diff(good, good + ["c.cert\tb3\t0"])) == 1)
    check("差异带行号", "第 1 行" in diff(good, ["x\tk3\t012", "b.cert\tl3\t210"])[0])
    check("最多五条", len(diff([str(i) for i in range(9)], ["x"] * 9)) == 5)

    bad = [label for label, ok in checks if not ok]
    for label in bad:
        print(f"FAIL {label}")
    print(f"self-test: {len(checks) - len(bad)}/{len(checks)} passed")
    return 1 if bad else 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true", help="只跑比对器自测")
    args = parser.parse_args()
    if args.self_test:
        return self_test()

    certs = sorted(CORPUS.glob("*.cert"))
    if not certs:
        sys.stderr.write(f"IR 锚点：{CORPUS} 里没有 .cert 语料\n")
        return 1
    paths = [str(path) for path in certs]

    rust = run(
        ["cargo", "run", "--quiet", "--locked", "-p", "trit-ir", "--example", "ir_vectors", "--", *paths],
        ROOT,
    )
    if rust.returncode != 0:
        sys.stderr.write(rust.stdout)
        sys.stderr.write(rust.stderr)
        sys.stderr.write("IR 锚点：Rust 侧向量生成失败\n")
        return 1

    lake = shutil.which("lake")
    if lake is None:
        print("IR 锚点：本机没有 lake/lean，跳过 Lean 侧（CI 的 lean job 会跑）")
        return 0
    lean_dir = ROOT / "lean"
    build = run([lake, "build", "TritFormal.IrCert"], lean_dir)
    if build.returncode != 0:
        sys.stderr.write(build.stdout)
        sys.stderr.write(build.stderr)
        sys.stderr.write("IR 锚点：lake build TritFormal.IrCert 失败\n")
        return 1
    # Lean 侧的路径参数用绝对路径：两侧打印的路径必须是同一串。
    lean = run(
        [lake, "env", "lean", "--run", "scripts/ir_vectors.lean", *paths],
        lean_dir,
    )
    if lean.returncode != 0:
        sys.stderr.write(lean.stdout)
        sys.stderr.write(lean.stderr)
        sys.stderr.write("IR 锚点：Lean 侧解析或重算失败\n")
        return 1

    problems = diff(lines_of(rust), lines_of(lean))
    if problems:
        sys.stderr.write("\n".join(problems) + "\n")
        sys.stderr.write(f"IR 锚点：{len(paths)} 份证书里两侧输出不一致\n")
        return 1
    print(f"IR 锚点：{len(paths)} 份证书，Rust 与 Lean 逐字一致")
    return 0




if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

if __name__ == "__main__":
    raise SystemExit(main())
