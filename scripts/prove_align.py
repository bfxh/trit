#!/usr/bin/env python3
"""`trit prove` 整数展开证书的 Lean 锚点：Rust 写出的证书，Lean 独立重算后逐字比对。

用法：`python3 scripts/prove_align.py`（仓库根执行；本机没有 `lake`/`lean` 时跳过并明说）。

被比对的两侧：

- Rust：`trit prove` 现写的四类证书 —— `kind=expansion` 的 `certificate.lhs/rhs`
  是整数或有理展开表（键是三个槽位的指数，值是整数系数）；`kind=modn-expansion` 的
  `certificate.lhs` 是 `[[指数...], "系数"]` 数组（系数 base64url 6 bit 编码）；
  `kind=modn-multi` 是 `certificate.moduli` 一列 + 同长的 `lhs` 表数组；
  `kind=witness` 是反例证书：`counterexample.point` 与记录的两个整数值。
  含除法的语句在整数/模 n 证书里是交叉相乘后的展开表，不再是分母形式；
- Lean：`lake env lean --run scripts/prove_vectors.lean` /
  `scripts/modn_vectors.lean` —— **只从证书文本**解析，用自己的多项式引擎把
  `statement.lhs/rhs` 重新展开（模 n 时系数降到 `[0, n)`），再与证书里的表逐项比对，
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
# 末尾三条含除法：`trit prove` 会把 `a/b ≡ c/d` 归约成 `a*d ≡ c*b`，
# 证书里两张表都是交叉相乘后的展开，Lean 侧走同一套有理式语义。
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
    ("1/x+1/y", "(x+y)/(x*y)"),
    ("(x^2-1)/(x-1)", "x+1"),
    ("(x+1)/(x-1)", "(x^2+2*x+1)/(x^2-1)"),
    ("(x-y)^2", "x^2-2*x*y+y^2"),
    ("x/y/z", "x/(y*z)"),
]

# 模 n 证书：证书只落左侧一张表（两侧相等），系数是 6 bit 编码；模数不小于 5，
# 覆盖「模下相等但不是整数恒等」的典型例子（(x+1)^p ≡ x^p+1）。
MOD_CASES: list[tuple[str, str, int]] = [
    ("(x+1)^7", "x^7+1", 7),
    ("(x+y)^2", "x^2+2*x*y+y^2", 5),
    ("(x+y+z)^3", "x^3+y^3+z^3+3*x^2*y+3*x^2*z+3*x*y^2+3*x*z^2+3*y^2*z+3*y*z^2+6*x*y*z", 11),
    ("(2*x+3)*(x+5)", "2*x^2+13*x+15", 13),
    ("(x+y)^3", "x^3+3*x^2*y+3*x*y^2+y^3", 7),
    ("1/x+1/y", "(x+y)/(x*y)", 7),
    ("(x^2-1)/(x-1)", "x+1", 11),
    ("(x-y)^2", "x^2-2*x*y+y^2", 7),
]

# 多模证书：`--mod-n 5,7` 会落 kind=modn-multi，一张表按模数排成数组。
MULTI_CASES: list[tuple[str, str, list[int]]] = [
    ("(x+y)^3", "x^3+3*x^2*y+3*x*y^2+y^3", [5, 7]),
    ("(x+y+z)^3", "x^3+y^3+z^3+3*x^2*y+3*x^2*z+3*x*y^2+3*x*z^2+3*y^2*z+3*y*z^2+6*x*y*z", [7, 11]),
    ("(2*x+3)*(x+5)", "2*x^2+13*x+15", [5, 13]),
    ("1/x+1/y", "(x+y)/(x*y)", [5, 7]),
]

# 反例证书：`trit prove` 证伪时落 kind=witness（退出码 2，不是 1）。
# 末尾两条是分数值：点仍是整数格点，值按最简分数记录。
WITNESS_CASES: list[tuple[str, str]] = [
    ("(x+1)^2", "x^2+1"),
    ("(x+y)^2", "x^2+y^2"),
    ("(2*x+1)^2", "4*x^2+1"),
    ("(x+2)^3", "x^3+8"),
    ("1/x", "1/(x+1)"),
    ("1/(x-2)", "1/(x-1)"),
]

ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"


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


def decode_coeff(text: str) -> int:
    """证书系数：base64url 6 bit 变长编码（大端），旧证书也接受十进制整数。"""
    if text.isdigit():
        return int(text)
    value = 0
    for ch in text:
        index = ALPHABET.find(ch)
        if index < 0:
            raise ValueError(f"系数编码含字母表之外的字符：{ch!r}")
        value = value * 64 + index
    return value


def canonical_rows(rows: list) -> str:
    """模 n 项表压成同一规范形：指数补 3 槽位、升序、零系数删掉。"""
    items: list[tuple[tuple[int, ...], int]] = []
    for row in rows:
        if not isinstance(row, list) or len(row) != 2:
            raise ValueError(f"项表元素不是二元组：{row!r}")
        exps = [int(e) for e in row[0]]
        if len(exps) > 3:
            raise ValueError(f"指数超过 3 个槽位：{exps!r}")
        exps = exps + [0] * (3 - len(exps))
        value = decode_coeff(str(row[1]))
        if value == 0:
            continue
        items.append((tuple(exps), value))
    items.sort(key=lambda item: item[0])
    return ";".join(
        ",".join(str(e) for e in exps) + ":" + str(value) for exps, value in items
    )


def generated_lines(path: Path) -> list[str]:
    """读一份 Rust 现写的证书，压成与 Lean 侧同形的行（多模每个模数一行）。"""
    data = json.loads(path.read_text(encoding="utf-8"))
    cert = data["certificate"]
    kind = cert["kind"]
    if kind == "expansion":
        return [
            "\t".join([str(path), kind, canonical(cert["lhs"]), canonical(cert["rhs"])])
        ]
    if kind == "modn-expansion":
        return [
            "\t".join(
                [str(path), kind, str(int(cert["modulus"])), canonical_rows(cert["lhs"])]
            )
        ]
    if kind == "modn-multi":
        moduli = [int(m) for m in cert["moduli"]]
        tables = cert["lhs"]
        if len(moduli) != len(tables):
            raise ValueError(f"{path.name} 的表数与模数个数对不上")
        return [
            "\t".join([str(path), kind, str(modulus), canonical_rows(table)])
            for modulus, table in zip(moduli, tables)
        ]
    if kind == "witness":
        return [witness_line(path, data)]
    raise ValueError(f"{path.name} 的 kind 不是锚点认识的种类：{kind!r}")


def witness_line(path: Path, data: dict) -> str:
    """反例证书压成一行：路径、kind、左右记录值、点。"""
    cex = data["counterexample"]
    point = cex["point"]
    return "\t".join(
        [
            str(path),
            "witness",
            str(cex["lhs"]),
            str(cex["rhs"]),
            f"{point['x']},{point['y']},{point['z']}",
        ]
    )


def cert_ok(returncode: int, exists: bool) -> bool:
    """证伪时 `trit prove` 退 2 并照样落证书；生成阶段 0/2 都算成功。"""
    return returncode in (0, 2) and exists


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


def write_cert(
    out_dir: Path, name: str, lhs: str, rhs: str, mod_n: int | list[int] | None
) -> Path | None:
    path = out_dir / name
    cmd = ["cargo", "run", "--quiet", "--locked", "-p", "trit-cli", "--",
           "prove", lhs, rhs, "--cert", str(path)]
    if isinstance(mod_n, list):
        cmd.extend(["--mod-n", ",".join(str(m) for m in mod_n)])
    elif mod_n is not None:
        cmd.extend(["--mod-n", str(mod_n)])
    proc = run(cmd, ROOT)
    if not cert_ok(proc.returncode, path.is_file()):
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        sys.stderr.write(f"prove 锚点：现写证书失败（`{lhs}` ≡ `{rhs}`）\n")
        return None
    return path


def generate(out_dir: Path) -> tuple[list[Path], list[Path], list[Path], list[Path]] | None:
    """用真实的 `trit prove` 写出四类证书；失败返回 None。"""
    poly: list[Path] = []
    for index, (lhs, rhs) in enumerate(CASES, start=1):
        made = write_cert(out_dir, f"prove-{index:02d}.json", lhs, rhs, None)
        if made is None:
            return None
        poly.append(made)
    modn: list[Path] = []
    for index, (lhs, rhs, mod_n) in enumerate(MOD_CASES, start=1):
        made = write_cert(out_dir, f"modn-{index:02d}.json", lhs, rhs, mod_n)
        if made is None:
            return None
        modn.append(made)
    multi: list[Path] = []
    for index, (lhs, rhs, moduli) in enumerate(MULTI_CASES, start=1):
        made = write_cert(out_dir, f"multi-{index:02d}.json", lhs, rhs, moduli)
        if made is None:
            return None
        multi.append(made)
    witness: list[Path] = []
    for index, (lhs, rhs) in enumerate(WITNESS_CASES, start=1):
        made = write_cert(out_dir, f"witness-{index:02d}.json", lhs, rhs, None)
        if made is None:
            return None
        witness.append(made)
    return poly, modn, multi, witness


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
    check("系数 B=1", decode_coeff("B") == 1)
    check("系数 D=3", decode_coeff("D") == 3)
    check("系数两字符", decode_coeff("BB") == 65)
    check("系数旧十进制", decode_coeff("13") == 13)
    check("项表补零", canonical_rows([[["0", "2"], "B"], [[], "C"]]) == "0,0,0:2;0,2,0:1")
    check("项表零系数删掉", canonical_rows([[["0"], "A"]]) == "")
    check("项表槽位上限", _raises(lambda: canonical_rows([[["0", "0", "0", "0"], "B"]])))
    check("两块表各自规范", canonical_rows([[["1"], "B"]]) + "|" + canonical_rows([[["2"], "C"]])
          == "1,0,0:1|2,0,0:2")
    sample = {
        "counterexample": {
            "lhs": "4",
            "rhs": "2",
            "point": {"x": 1, "y": 0, "z": 0},
        }
    }
    check("反例一行", witness_line(Path("w.json"), sample) == "w.json\twitness\t4\t2\t1,0,0")
    check("证伪退 2 也认", cert_ok(2, True))
    check("没写盘不认", cert_ok(0, False) is False)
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
        made = generate(Path(tmp))
        if made is None:
            return 1
        poly, modn, multi, witness = made
        try:
            expected: list[str] = []
            for path in poly + modn + multi + witness:
                expected.extend(generated_lines(path))
        except (ValueError, KeyError, json.JSONDecodeError) as err:
            sys.stderr.write(f"prove 锚点：证书结构不对：{err}\n")
            return 1

        lake = shutil.which("lake")
        if lake is None:
            print("prove 锚点：本机没有 lake/lean，跳过 Lean 侧（CI 的 lean job 会跑）")
            return 0
        lean_dir = ROOT / "lean"
        build = run(
            [
                lake,
                "build",
                "TritFormal.ProveCert",
                "TritFormal.ModNCert",
                "TritFormal.WitnessCert",
            ],
            lean_dir,
        )
        if build.returncode != 0:
            sys.stderr.write(build.stdout)
            sys.stderr.write(build.stderr)
            sys.stderr.write("prove 锚点：lake build 失败\n")
            return 1
        actual: list[str] = []
        for script, paths in (
            ("scripts/prove_vectors.lean", poly),
            ("scripts/modn_vectors.lean", modn + multi),
            ("scripts/witness_vectors.lean", witness),
        ):
            lean = run(
                [lake, "env", "lean", "--run", script, *map(str, paths)],
                lean_dir,
            )
            if lean.returncode != 0:
                sys.stderr.write(lean.stdout)
                sys.stderr.write(lean.stderr)
                sys.stderr.write(f"prove 锚点：Lean 侧（{script}）解析或重算失败\n")
                return 1
            actual.extend(lines_of(lean))

        problems = diff(expected, actual)
        if problems:
            sys.stderr.write("\n".join(problems) + "\n")
            sys.stderr.write(
                f"prove 锚点：{len(poly) + len(modn) + len(multi) + len(witness)} "
                "份证书里两侧输出不一致\n"
            )
            return 1
    print(
        f"prove 锚点：{len(poly)} 份整数/有理展开 + {len(modn)} 份模 n + "
        f"{len(multi)} 份多模 + {len(witness)} 份反例证书，Rust 与 Lean 逐字一致"
    )
    return 0


if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

if __name__ == "__main__":
    raise SystemExit(main())
