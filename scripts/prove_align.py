#!/usr/bin/env python3
"""`trit prove` 整数展开证书的 Lean 锚点：Rust 写出的证书，Lean 独立重算后逐字比对。

用法：`python3 scripts/prove_align.py`（仓库根执行；本机没有 `lake`/`lean` 时跳过并明说）。

被比对的两侧：

- Rust：`trit prove` 现写的六类证书 —— `kind=expansion` 的 `certificate.lhs/rhs`
  是整数或有理展开表（键是三个槽位的指数，值是整数系数）；`kind=modn-expansion` 的
  `certificate.lhs` 是 `[[指数...], "系数"]` 数组（系数 base64url 6 bit 编码）；
  `kind=modn-multi` 是 `certificate.moduli` 一列 + 同长的 `lhs` 表数组；
  `kind=witness` 是反例证书：`counterexample.point` 与记录的两个整数值；
  `kind=rational-normal-form` 是规范化证书：`certificate.numerator/denominator`
  两张稀疏项表 + `statement.lhs/rhs`；
  `kind=rational-equivalence` 是双表达式判等证书：`certificate` 与顶层的
  `left_*`/`right_*` 规范形字段，`different` 时另带 `counterexample` 非负整数点；
  `verdict=refuted` 也是证书：`certificate` 里两张展开表 + `counterexample` 的
  `term`/`lhs`/`rhs`（`--int` 证伪时落这一种，`--check` 先复算表再认反例）。
  含除法的语句在整数/模 n 证书里是交叉相乘后的展开表，不再是分母形式；
- Lean（在 `lean/` 下执行）：`lake env lean --run scripts/prove_vectors.lean` /
  `lake env lean --run scripts/modn_vectors.lean` —— **只从证书文本**解析，用自己的多项式引擎把
  `statement.lhs/rhs` 重新展开（模 n 时系数降到 `[0, n)`），再与证书里的表逐项比对；
  `lake env lean --run scripts/normalize_vectors.lean` 复核 `rational-normal-form` 证书，检查证书分子/分母
  与两侧表达式交叉相乘恒等；`lake env lean --run scripts/equiv_vectors.lean` 复核 `rational-equivalence`
  证书，检查两侧规范形等式，并在 `different` 时用反例点代入重算。四者都打印同一组规范形。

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
    ("z+1", "z+1"),
    ("y*z+1", "z*y+1"),
]

# 整数证伪证书：`trit prove --int` 对不等的语句落 verdict=refuted，
# 两张展开表 + 点名的项与两侧系数；顺序按指数向量字典序取第一个不同的项。
INT_REFUTED_CASES: list[tuple[str, str]] = [
    ("(x+1)^2", "x^2+1"),
    ("(x-y)^2", "x^2+y^2"),
    ("1/x", "1/(x+1)"),
    ("(x+y)^2", "x^2+y^2"),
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
    ("z+1", "1+z", 7),
]

# 模 n 证伪证书：`--mod-n` 判不等时也落两张表（`verdict=refuted`），
# 反例点名第一个系数不同的项与两侧系数（都已取过模，落在 `[0, n)`）。
MOD_REFUTED_CASES: list[tuple[str, str, int]] = [
    ("(x+1)^3", "x^3+1", 7),
    ("(x-y)^2", "x^2+y^2", 5),
    ("1/x", "1/(x+1)", 7),
    ("(x+y)^2", "x^2+y^2", 11),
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

# 规范形证书：单表达式，证书落互素的 `numerator`/`denominator` 两张稀疏项表；
# 覆盖单变量约分、多变量约分、整数内容、互素保持与高次展开。
NORMALIZE_CASES: list[str] = [
    "(x^2-1)/(x-1)",
    "(x^2-y^2)/(x-y)",
    "(2*x+2)/(4*x+4)",
    "(x+1)/(x+2)",
    "(x^2*y-y)/(x*y-y)",
    "(x^3-1)/(x-1)",
    "z+1",
    "(z^2-y^2)/(z-y)",
]

# 双表达式判等证书：覆盖等价（约分、整数内容、稀疏变量、可约分）与不等价
# （稀疏变量、反例点需要搜索的表达式、多变量）；不等价证书另带非负整数反例点。
EQUIV_CASES: list[tuple[str, str]] = [
    ("(x^2-1)/(x-1)", "x+1"),
    ("(x^2-y^2)/(x-y)", "x+y"),
    ("(2*x+2)/(4*x+4)", "1/2"),
    ("x/y", "x*y/y^2"),
    ("z+1", "1+z"),
    ("x*z+1", "1+z*x"),
    ("(z^2-y^2)/(z-y)", "z+y"),
    ("x+1", "x+2"),
    ("y+1", "y+2"),
    ("z+1", "y+1"),
    ("x/(y+1)", "x/(y+2)"),
    ("(x+y)^2", "x^2+y^2"),
    ("x*(x-1)*(x-2)", "0"),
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
    if data.get("verdict") == "refuted" and "term" in data.get("counterexample", {}):
        if kind == "expansion":
            return [int_refuted_line(path, data)]
        if kind == "modn-expansion":
            return [modn_refuted_line(path, data)]
    if kind == "expansion":
        return [
            "\t".join([str(path), kind, canonical(cert["lhs"]), canonical(cert["rhs"])])
        ]
    if kind == "rational-equivalence":
        return [equivalence_line(path, data)]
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
    if kind == "rational-normal-form":
        return [normalize_line(path, data)]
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


def normalize_line(path: Path, data: dict) -> str:
    """规范形证书压成一行：路径、kind、分子项表、分母项表。"""
    if data.get("backend") != "normalize":
        raise ValueError(f"{path.name} 的 backend 不是 normalize：{data.get('backend')!r}")
    cert = data["certificate"]
    if cert.get("kind") != "rational-normal-form":
        raise ValueError(f"{path.name} 的证书种类不是 rational-normal-form：{cert.get('kind')!r}")
    return "\t".join(
        [str(path), "normalize", canonical(cert["numerator"]), canonical(cert["denominator"])]
    )


def equivalence_line(path: Path, data: dict) -> str:
    """判等证书压成一行：路径、kind、verdict、左右规范形项表（不等价再带反例）。"""
    if data.get("backend", "") != "normalize":
        raise ValueError(f"{path.name} 的 backend 不是 normalize：{data.get('backend')!r}")
    cert = data["certificate"]
    if cert.get("kind") != "rational-equivalence":
        raise ValueError(f"{path.name} 的证书种类不是 rational-equivalence：{cert.get('kind')!r}")
    verdict = data.get("verdict")
    if verdict not in ("equivalent", "different"):
        raise ValueError(f"{path.name} 的 verdict 不是 equivalent/different：{verdict!r}")
    if bool(cert.get("equal")) != (verdict == "equivalent"):
        raise ValueError(f"{path.name} 的 certificate.equal 与 verdict 矛盾：{verdict!r}")
    row = [
        str(path),
        "equivalence",
        str(verdict),
        canonical(cert["left_numerator"]),
        canonical(cert["left_denominator"]),
        canonical(cert["right_numerator"]),
        canonical(cert["right_denominator"]),
    ]
    if verdict == "equivalent":
        if data.get("counterexample") is not None:
            raise ValueError(f"{path.name} 的 equivalent 证书不应带 counterexample")
        return "\t".join(row)
    cex = data["counterexample"]
    point = cex["point"]
    row.extend(
        [
            ",".join(str(point[axis]) for axis in ("x", "y", "z")),
            str(cex["lhs"]),
            str(cex["rhs"]),
        ]
    )
    return "\t".join(row)


def padded_term(path: Path, raw: list[int]) -> list[int]:
    """把证书里的指数向量补到 3 槽；超过 3 槽时只允许尾部全零。"""
    term = [int(slot) for slot in raw]
    if len(term) < 3:
        term = term + [0] * (3 - len(term))
    if len(term) > 3:
        if any(slot != 0 for slot in term[3:]):
            raise ValueError(f"{path.name} 的反例项超过 3 个槽位：{term!r}")
        term = term[:3]
    return term


def int_refuted_line(path: Path, data: dict) -> str:
    """证伪证书压成一行：路径、verdict、项（3 槽）、左右系数。"""
    cex = data["counterexample"]
    term = padded_term(path, cex["term"])
    return "\t".join(
        [
            str(path),
            "refuted",
            ",".join(str(slot) for slot in term),
            str(cex["lhs"]),
            str(cex["rhs"]),
        ]
    )


def modn_refuted_line(path: Path, data: dict) -> str:
    """模 n 证伪压成一行：路径、verdict、模数、项（3 槽）、左右系数。"""
    cex = data["counterexample"]
    term = padded_term(path, cex["term"])
    return "\t".join(
        [
            str(path),
            "refuted",
            str(int(data["certificate"]["modulus"])),
            ",".join(str(slot) for slot in term),
            str(cex["lhs"]),
            str(cex["rhs"]),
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
    out_dir: Path,
    name: str,
    lhs: str,
    rhs: str,
    mod_n: int | list[int] | None,
    int_backend: bool = False,
) -> Path | None:
    path = out_dir / name
    cmd = ["cargo", "run", "--quiet", "--locked", "-p", "trit-cli", "--", "prove"]
    if int_backend:
        cmd.append("--int")
    cmd.extend([lhs, rhs, "--cert", str(path)])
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


def write_normalize_cert(out_dir: Path, name: str, expr: str) -> Path | None:
    """用 `trit prove --normalize` 写一份规范形证书。"""
    path = out_dir / name
    cmd = [
        "cargo",
        "run",
        "--quiet",
        "--locked",
        "-p",
        "trit-cli",
        "--",
        "prove",
        "--normalize",
        expr,
        "--cert",
        str(path),
    ]
    proc = run(cmd, ROOT)
    if not cert_ok(proc.returncode, path.is_file()):
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        sys.stderr.write(f"prove 锚点：现写规范形证书失败（`{expr}`）\n")
        return None
    return path


def write_equivalence_cert(
    out_dir: Path, name: str, lhs: str, rhs: str
) -> Path | None:
    """用 `trit prove --normalize LHS RHS` 写一份判等证书（退出 0 或 2 都算成功）。"""
    path = out_dir / name
    cmd = [
        "cargo",
        "run",
        "--quiet",
        "--locked",
        "-p",
        "trit-cli",
        "--",
        "prove",
        "--normalize",
        lhs,
        rhs,
        "--cert",
        str(path),
    ]
    proc = run(cmd, ROOT)
    if not cert_ok(proc.returncode, path.is_file()):
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        sys.stderr.write(f"prove 锚点：现写判等证书失败（`{lhs}` ≟ `{rhs}`）\n")
        return None
    return path


def generate(out_dir: Path) -> tuple[list[Path], ...] | None:
    """用真实的 `trit prove` 写出八类证书；失败返回 None。"""
    poly: list[Path] = []
    for index, (lhs, rhs) in enumerate(CASES, start=1):
        made = write_cert(out_dir, f"prove-{index:02d}.json", lhs, rhs, None)
        if made is None:
            return None
        poly.append(made)
    int_refuted: list[Path] = []
    for index, (lhs, rhs) in enumerate(INT_REFUTED_CASES, start=1):
        made = write_cert(
            out_dir, f"int-refuted-{index:02d}.json", lhs, rhs, None, int_backend=True
        )
        if made is None:
            return None
        int_refuted.append(made)
    modn: list[Path] = []
    for index, (lhs, rhs, mod_n) in enumerate(MOD_CASES, start=1):
        made = write_cert(out_dir, f"modn-{index:02d}.json", lhs, rhs, mod_n)
        if made is None:
            return None
        modn.append(made)
    modn_refuted: list[Path] = []
    for index, (lhs, rhs, mod_n) in enumerate(MOD_REFUTED_CASES, start=1):
        made = write_cert(out_dir, f"modn-refuted-{index:02d}.json", lhs, rhs, mod_n)
        if made is None:
            return None
        modn_refuted.append(made)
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
    normalize: list[Path] = []
    for index, expr in enumerate(NORMALIZE_CASES, start=1):
        made = write_normalize_cert(out_dir, f"normalize-{index:02d}.json", expr)
        if made is None:
            return None
        normalize.append(made)
    equiv: list[Path] = []
    for index, (lhs, rhs) in enumerate(EQUIV_CASES, start=1):
        made = write_equivalence_cert(out_dir, f"equiv-{index:02d}.json", lhs, rhs)
        if made is None:
            return None
        equiv.append(made)
    return poly, int_refuted, modn, modn_refuted, multi, witness, normalize, equiv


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
    sample_ref = {
        "verdict": "refuted",
        "counterexample": {
            "term": [1, 0, 0, 0, 0, 0, 0, 0],
            "lhs": "-2",
            "rhs": "0",
        },
    }
    check(
        "证伪一行",
        int_refuted_line(Path("r.json"), sample_ref) == "r.json\trefuted\t1,0,0\t-2\t0",
    )
    check(
        "证伪项超宽",
        _raises(
            lambda: int_refuted_line(
                Path("r.json"),
                {"verdict": "refuted", "counterexample": {"term": [0, 0, 0, 1], "lhs": "1", "rhs": "0"}},
            )
        ),
    )
    check(
        "证伪退 2 也认",
        cert_ok(2, True),
    )
    norm_sample = {
        "backend": "normalize",
        "certificate": {
            "kind": "rational-normal-form",
            "numerator": {"1,0,0": "1", "0,0,0": "1"},
            "denominator": {"0,0,0": "1"},
        },
    }
    check(
        "规范形一行",
        normalize_line(Path("n.json"), norm_sample)
        == "n.json\tnormalize\t0,0,0:1;1,0,0:1\t0,0,0:1",
    )
    check(
        "规范形 backend 校验",
        _raises(lambda: normalize_line(Path("n.json"), {**norm_sample, "backend": "expansion"})),
    )
    check(
        "规范形 kind 校验",
        _raises(
            lambda: normalize_line(
                Path("n.json"),
                {
                    "backend": "normalize",
                    "certificate": {**norm_sample["certificate"], "kind": "expansion"},
                },
            )
        ),
    )
    check("没写盘不认", cert_ok(0, False) is False)
    equiv_sample = {
        "backend": "normalize",
        "verdict": "equivalent",
        "certificate": {
            "kind": "rational-equivalence",
            "equal": True,
            "left_numerator": {"1,0,0": "1"},
            "left_denominator": {"0,0,0": "1"},
            "right_numerator": {"0,0,1": "1"},
            "right_denominator": {"0,0,0": "1"},
        },
    }
    check(
        "判等等价一行",
        equivalence_line(Path("e.json"), equiv_sample)
        == "e.json\tequivalence\tequivalent\t1,0,0:1\t0,0,0:1\t0,0,1:1\t0,0,0:1",
    )
    equiv_different = {
        **equiv_sample,
        "verdict": "different",
        "certificate": {**equiv_sample["certificate"], "equal": False},
        "counterexample": {
            "point": {"x": 3, "y": 0, "z": 1},
            "lhs": "6",
            "rhs": "0",
        },
    }
    check(
        "判等不等价一行",
        equivalence_line(Path("d.json"), equiv_different)
        == "d.json\tequivalence\tdifferent\t1,0,0:1\t0,0,0:1\t0,0,1:1\t0,0,0:1\t3,0,1\t6\t0",
    )
    check(
        "判等 backend 校验",
        _raises(lambda: equivalence_line(Path("e.json"), {**equiv_sample, "backend": "z"})),
    )
    check(
        "判等 kind 校验",
        _raises(
            lambda: equivalence_line(
                Path("e.json"),
                {
                    **equiv_sample,
                    "certificate": {**equiv_sample["certificate"], "kind": "rational-normal-form"},
                },
            )
        ),
    )
    check(
        "判等 equal 与 verdict 对账",
        _raises(
            lambda: equivalence_line(
                Path("e.json"),
                {
                    **equiv_different,
                    "certificate": {**equiv_different["certificate"], "equal": True},
                },
            )
        ),
    )
    check(
        "判等等价证书拒反例",
        _raises(lambda: equivalence_line(Path("e.json"), {**equiv_sample, "counterexample": {}})),
    )
    sample_mod_ref = {
        "verdict": "refuted",
        "certificate": {"kind": "modn-expansion", "modulus": 7},
        "counterexample": {"term": [1, 0, 0, 0, 0, 0, 0, 0], "lhs": 3, "rhs": 0},
    }
    check(
        "模证伪一行",
        modn_refuted_line(Path("m.json"), sample_mod_ref) == "m.json\trefuted\t7\t1,0,0\t3\t0",
    )
    check(
        "模证伪项补槽",
        modn_refuted_line(
            Path("m.json"),
            {
                "verdict": "refuted",
                "certificate": {"kind": "modn-expansion", "modulus": 5},
                "counterexample": {"term": [0, 1], "lhs": 2, "rhs": 0},
            },
        )
        == "m.json\trefuted\t5\t0,1,0\t2\t0",
    )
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
        poly, int_refuted, modn, modn_refuted, multi, witness, normalize, equiv = made
        try:
            expected: list[str] = []
            for path in (
                poly + int_refuted + modn + modn_refuted + multi + witness + normalize + equiv
            ):
                expected.extend(generated_lines(path))
        except (ValueError, KeyError, json.JSONDecodeError) as err:
            sys.stderr.write(f"prove 锚点：证书结构不对：{err}\n")
            return 1

        # 反向证明：篡改规范形、判等与稀疏变量槽位的证书都必须被 Lean 侧拒绝。
        tampered = json.loads(normalize[0].read_text(encoding="utf-8"))
        key = sorted(tampered["certificate"]["numerator"])[0]
        tampered["certificate"]["numerator"][key] = str(
            int(tampered["certificate"]["numerator"][key]) + 1
        )
        bad_table = Path(tmp) / "bad-normalize-table.json"
        bad_table.write_text(json.dumps(tampered, ensure_ascii=False), encoding="utf-8")
        bad_rhs_data = json.loads(normalize[0].read_text(encoding="utf-8"))
        bad_rhs_data["statement"]["rhs"] = "x + 999"
        bad_rhs = Path(tmp) / "bad-normalize-rhs.json"
        bad_rhs.write_text(json.dumps(bad_rhs_data, ensure_ascii=False), encoding="utf-8")
        sparse_path = next(
            path
            for path in normalize
            if json.loads(path.read_text(encoding="utf-8")).get("vars") == ["z"]
        )
        sparse_data = json.loads(sparse_path.read_text(encoding="utf-8"))
        sparse_num = dict(sparse_data["certificate"]["numerator"])
        sparse_num["0,1,0"] = sparse_num.pop("0,0,1")
        sparse_data["certificate"]["numerator"] = sparse_num
        sparse_data["numerator"] = sparse_num
        bad_sparse = Path(tmp) / "bad-normalize-sparse-slot.json"
        bad_sparse.write_text(json.dumps(sparse_data, ensure_ascii=False), encoding="utf-8")

        equiv_equal = next(
            path
            for path in equiv
            if json.loads(path.read_text(encoding="utf-8"))["verdict"] == "equivalent"
        )
        equiv_diff = next(
            path
            for path in equiv
            if json.loads(path.read_text(encoding="utf-8"))["verdict"] == "different"
        )
        bad_eq_table_data = json.loads(equiv_equal.read_text(encoding="utf-8"))
        right_key = sorted(bad_eq_table_data["certificate"]["right_numerator"])[0]
        bumped = str(
            int(bad_eq_table_data["certificate"]["right_numerator"][right_key]) + 1
        )
        bad_eq_table_data["certificate"]["right_numerator"][right_key] = bumped
        bad_eq_table_data["right_numerator"][right_key] = bumped
        bad_eq_table = Path(tmp) / "bad-equiv-table.json"
        bad_eq_table.write_text(
            json.dumps(bad_eq_table_data, ensure_ascii=False), encoding="utf-8"
        )
        bad_eq_cex_data = json.loads(equiv_diff.read_text(encoding="utf-8"))
        bad_eq_cex_data["counterexample"]["lhs"] = "999"
        bad_eq_cex = Path(tmp) / "bad-equiv-cex.json"
        bad_eq_cex.write_text(
            json.dumps(bad_eq_cex_data, ensure_ascii=False), encoding="utf-8"
        )
        bad_eq_verdict_data = json.loads(equiv_equal.read_text(encoding="utf-8"))
        bad_eq_verdict_data["verdict"] = "different"
        bad_eq_verdict_data["certificate"]["equal"] = False
        bad_eq_verdict = Path(tmp) / "bad-equiv-verdict.json"
        bad_eq_verdict.write_text(
            json.dumps(bad_eq_verdict_data, ensure_ascii=False), encoding="utf-8"
        )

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
                "TritFormal.EquivCert",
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
            ("scripts/prove_vectors.lean", poly + int_refuted),
            ("scripts/modn_vectors.lean", modn + modn_refuted + multi),
            ("scripts/witness_vectors.lean", witness),
            ("scripts/normalize_vectors.lean", normalize),
            ("scripts/equiv_vectors.lean", equiv),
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

        bad_cases = (
            ("规范形项表被改", bad_table, "scripts/normalize_vectors.lean"),
            ("规范形右侧原文被改", bad_rhs, "scripts/normalize_vectors.lean"),
            ("稀疏变量槽位被挪", bad_sparse, "scripts/normalize_vectors.lean"),
            ("判等项表被改", bad_eq_table, "scripts/equiv_vectors.lean"),
            ("判等反例值被改", bad_eq_cex, "scripts/equiv_vectors.lean"),
            ("判等语义被改", bad_eq_verdict, "scripts/equiv_vectors.lean"),
        )
        for label, bad, script in bad_cases:
            rejected = run(
                [lake, "env", "lean", "--run", script, str(bad)],
                lean_dir,
            )
            if rejected.returncode == 0:
                sys.stderr.write(f"prove 锚点：反向用例未被杀：{label}\n")
                return 1

        problems = diff(expected, actual)
        if problems:
            sys.stderr.write("\n".join(problems) + "\n")
            total = sum(
                len(items)
                for items in (
                    poly, int_refuted, modn, modn_refuted, multi, witness, normalize, equiv
                )
            )
            sys.stderr.write(f"prove 锚点：{total} 份证书里两侧输出不一致\n")
            return 1
    print(
        f"prove 锚点：{len(poly)} 份整数/有理展开 + {len(int_refuted)} 份整数证伪 + "
        f"{len(modn)} 份模 n + {len(modn_refuted)} 份模 n 证伪 + {len(multi)} 份多模 + "
        f"{len(witness)} 份反例 + {len(normalize)} 份规范形 + {len(equiv)} 份判等证书，"
        "Rust 与 Lean 逐字一致"
    )
    return 0


if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

if __name__ == "__main__":
    raise SystemExit(main())
