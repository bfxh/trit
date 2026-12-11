#!/usr/bin/env python3
"""`trit prove` 整数展开证书的 Lean 锚点：Rust 写出的证书，Lean 独立重算后逐字比对。

用法：`python3 scripts/prove_align.py`（仓库根执行；本机没有 `lake`/`lean` 时跳过并明说）。

被比对的两侧：

- Rust：`trit prove` 现写的 `kind=expansion` 证书 —— 证书里的 `certificate.lhs/rhs`
  是它算出的展开表（键是三个槽位的指数，值是整数系数）；
- Lean：`lake env lean --run scripts/prove_vectors.lean` —— **只从证书文本**解析，
  用自己的多项式引擎把 `statement.lhs/rhs` 重新展开，再与证书里的表逐项比对，
  打印同一组规范形。

两侧打印的行必须完全一致（路径、kind、左展开、右展开）。任何一行不同都判红：
这说明有一侧的解析或展开与另一侧漂移了。`--self-test` 只跑比对器的反例，不碰工具链。
"""

from __future__ import annotations

import argparse
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# 现写现比：覆盖双目、括号与优先级、三元展开、带系数常量、九项展开。
CASES: list[tuple[str, str]] = [
    ("(x+y)^2", "x^2+2*x*y+y^2"),
    ("(x+y)^3", "x^3+3*x^2*y+3*x*y^2+y^3"),
    ("(x+y+z)^2", "x^2+y^2+z^2+2*x*y+2*x*z+2*y*z"),
    ("(2*x+3)*(x+5)", "2*x^2+13*x+15"),
    ("(x+2)^2", "x^2+4*x+4"),
    ("(x*y+1)^2", "x^2*y^2+2*x*y+1"),
    ("(x+y)^2*(x+y)", "x^3+3*x^2*y+3*x*y^2+y^3"),
    ("(x+y)*(x+y)", "x^2+2*x*y+y^2"),
    ("((x+1)*(y+1))^2", "x^2*y^2+2*x^2*y+x^2+2*x*y^2+4*x*y+2*x+y^2+2*y+1"),
]


def run(cmd: list[str], cwd: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=cwd, text=True, encoding="utf-8", capture_output=True)


def canonical(table: dict[str, str]) -> str:
    """把证书里的展开表压成 Lean 的规范形：指数字典序升序，`0,2,0:1`，零系数删掉。"""
    items: list[tuple[tuple[int, ...], int]] = []
    for key, coeff in table.items():
        slots = key.split(",")
        if len(slots) != 3:
            raise ValueError(f"展开表的键不是三个槽位：{key!r}")
        exps = tuple(int(slot) for slot in slots)
        value = int(coeff)
        if value == 0:
            continue
        items.append((exps, value))
    items.sort(key=lambda item: item[0])
    return ";".join(
        ",".join(str(e) for e in exps) + ":" + str(value) for exps, value in items
    )


def generated_line(path: Path) -> str:
    """读一份 Rust 现写的证书，压成与 Lean 侧同形的一行。"""
    data = json.loads(path.read_text(encoding="utf-8"))
    cert = data["certificate"]
    kind = cert["kind"]
    if kind != "expansion":
        raise ValueError(f"{path.name} 的 kind 不是 expansion：{kind!r}")
    return "\t".join(
        [
            str(path),
            kind,
            canonical(cert["lhs"]),
            canonical(cert["rhs"]),
        ]
    )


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


def generate(out_dir: Path) -> list[Path] | None:
    """用真实的 `trit prove` 写出证书，返回路径；失败返回 None。"""
    made: list[Path] = []
    for index, (lhs, rhs) in enumerate(CASES, start=1):
        path = out_dir / f"prove-{index:02d}.json"
        proc = run(
            ["cargo", "run", "--quiet", "--locked", "-p", "trit-cli", "--",
             "prove", lhs, rhs, "--cert", str(path)],
            ROOT,
        )
        if proc.returncode != 0 or not path.is_file():
            sys.stderr.write(proc.stdout)
            sys.stderr.write(proc.stderr)
            sys.stderr.write(f"prove 锚点：现写证书失败（`{lhs}` ≡ `{rhs}`）\n")
            return None
        made.append(path)
    return made


def self_test() -> int:
    checks: list[tuple[str, bool]] = []

    def check(label: str, cond: bool) -> None:
        checks.append((label, cond))

    check("规范形", canonical({"0,2,0": "1", "1,1,0": "2", "2,0,0": "1"}) == "0,2,0:1;1,1,0:2;2,0,0:1")
    check("零系数删掉", canonical({"0,0,0": "0"}) == "")
    check("升序", canonical({"2,0,0": "1", "0,0,2": "1"}) == "0,0,2:1;2,0,0:1")
    check("空表", canonical({}) == "")
    check("三位槽检查", _raises(lambda: canonical({"0,2": "1"})))
    check("差异能看出来", bool(diff(["a"], ["b"])))
    check("相同则无差异", diff(["a"], ["a"]) == [])
    bad = [label for label, ok in checks if not ok]
    for label in bad:
        print(f"FAIL {label}")
    if bad:
        return 1
    print(f"prove 锚点：{len(checks)} 条比对器自测通过")
    return 0


def _raises(fn) -> bool:
    try:
        fn()
    except ValueError:
        return True
    return False


def main() -> int:
    parser = argparse.ArgumentParser(description="`trit prove` 整数展开证书的 Lean 锚点")
    parser.add_argument("--self-test", action="store_true", help="只跑比对器反例")
    args = parser.parse_args()
    if args.self_test:
        return self_test()

    with tempfile.TemporaryDirectory(prefix="trit-prove-align-") as tmp:
        generated = generate(Path(tmp))
        if generated is None:
            return 1
        try:
            expected = [generated_line(path) for path in generated]
        except (ValueError, KeyError, json.JSONDecodeError) as err:
            sys.stderr.write(f"prove 锚点：证书结构不对：{err}\n")
            return 1

        lake = shutil.which("lake")
        if lake is None:
            print("prove 锚点：本机没有 lake/lean，跳过 Lean 侧（CI 的 lean job 会跑）")
            return 0
        lean_dir = ROOT / "lean"
        build = run([lake, "build", "TritFormal.ProveCert"], lean_dir)
        if build.returncode != 0:
            sys.stderr.write(build.stdout)
            sys.stderr.write(build.stderr)
            sys.stderr.write("prove 锚点：lake build TritFormal.ProveCert 失败\n")
            return 1
        lean = run(
            [lake, "env", "lean", "--run", "scripts/prove_vectors.lean", *map(str, generated)],
            lean_dir,
        )
        if lean.returncode != 0:
            sys.stderr.write(lean.stdout)
            sys.stderr.write(lean.stderr)
            sys.stderr.write("prove 锚点：Lean 侧解析或重算失败\n")
            return 1

        problems = diff(expected, lines_of(lean))
        if problems:
            sys.stderr.write("\n".join(problems) + "\n")
            sys.stderr.write(f"prove 锚点：{len(generated)} 份证书里两侧输出不一致\n")
            return 1
    print(f"prove 锚点：{len(generated)} 份现写证书，Rust 与 Lean 逐字一致")
    return 0


if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

if __name__ == "__main__":
    raise SystemExit(main())
