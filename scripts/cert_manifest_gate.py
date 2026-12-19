#!/usr/bin/env python3
"""证书流水线的端到端复核：生成 → 写清单 → 按清单复核 → 篡改必须红。

用法：`python3 scripts/cert_manifest_gate.py`（仓库根执行，PATH 里要有 cargo）。

单份、批量、清单各自的判定已由 `crates/trit-cli/tests/cert_*_cmd.rs` 覆盖；
这里补的是换目录、真二进制、真文件这一层：

- 清单里的相对路径按清单所在目录解析，不看当前工作目录；
- 一份清单能同时复核 IR 证书与 prove 证书两类产物；prove 侧七类都上清单：
  整数展开、模 n 展开、整数证伪（`verdict=refuted`）、赋值反例（`kind=witness`）、
  规范形（`kind=rational-normal-form`）、判等等价与判等不等价（`kind=rational-equivalence`）；
- 篡改任一份，整批退出 1 —— 批量「全过才算过」不是口号；
- 重复条目、空清单被拒，清单自身的错误不被当成证书失败。
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

# Windows 的默认控制台编码是 cp1252，本脚本会打中文摘要；固定成 UTF-8 免得好消息也变成红。
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")


def fail(message: str) -> None:
    sys.stderr.write(f"证书清单门：{message}\n")
    raise SystemExit(1)


def build() -> Path:
    """构建 trit 并返回二进制路径（尊重 CARGO_TARGET_DIR）。"""
    proc = subprocess.run(
        ["cargo", "build", "--quiet", "--locked", "-p", "trit-cli"],
        cwd=ROOT,
        text=True,
        encoding="utf-8",
        capture_output=True,
    )
    if proc.returncode != 0:
        sys.stderr.write(proc.stdout)
        sys.stderr.write(proc.stderr)
        fail("cargo build -p trit-cli 失败")
    target = Path(os.environ.get("CARGO_TARGET_DIR") or ROOT / "target")
    if not target.is_absolute():
        target = ROOT / target
    exe = target / "debug" / ("trit.exe" if sys.platform == "win32" else "trit")
    if not exe.exists():
        fail(f"构建后仍找不到二进制：{exe}")
    return exe


def trit(exe: Path, args: list[str], cwd: Path) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(exe), *args],
        cwd=cwd,
        text=True,
        encoding="utf-8",
        capture_output=True,
    )


def expect(
    name: str,
    proc: subprocess.CompletedProcess[str],
    code: int | tuple[int, ...],
    *needles: str,
) -> str:
    out = proc.stdout + proc.stderr
    codes = (code,) if isinstance(code, int) else code
    if proc.returncode not in codes:
        want = " / ".join(str(item) for item in codes)
        fail(f"{name}：期望退出 {want}，实际 {proc.returncode}\n{out}")
    for needle in needles:
        if needle not in out:
            fail(f"{name}：输出里没有「{needle}」\n{out}")
    return proc.stdout


def tamper_truth(text: str) -> str:
    """翻掉证书最后一行真值串的最后一位。"""
    lines = text.rstrip("\n").split("\n")
    tail = lines[-1]
    lines[-1] = tail[:-1] + ("0" if tail[-1] != "0" else "1")
    return "\n".join(lines) + "\n"


def tamper_coefficient(text: str) -> str:
    """改掉 prove 证书里一个系数（只改第一次出现）。"""
    return text.replace('"1,1,0":"2"', '"1,1,0":"3"', 1)


def tamper_json(text: str, path: tuple[str, ...], value: object) -> str:
    """把证书里某一处字段改掉，其余原样（键序会按 JSON 重排，判定不看键序）。"""
    data = json.loads(text)
    slot = data
    for key in path[:-1]:
        slot = slot[key]
    slot[path[-1]] = value
    return json.dumps(data, ensure_ascii=False) + "\n"


def tamper_refuted(text: str) -> str:
    """改掉证伪证书点名的左系数：表没变、反例点变了 ⇒ 复核必须拒。"""
    return tamper_json(text, ("counterexample", "lhs"), "3")


def tamper_witness(text: str) -> str:
    """改掉反例证书的赋值点：值没跟着变 ⇒ 复核必须拒。"""
    return tamper_json(text, ("counterexample", "point", "x"), 2)


def tamper_normalize_table(text: str) -> str:
    """改掉规范形证书里的一项分子系数 ⇒ 复核必须拒。"""
    data = json.loads(text)
    key = sorted(data["certificate"]["numerator"])[0]
    data["certificate"]["numerator"][key] = str(int(data["certificate"]["numerator"][key]) + 1)
    return json.dumps(data, ensure_ascii=False) + "\n"


def ok_count(out: str) -> int:
    return out.count("OK   ")


def self_test() -> int:
    """纯 Python 的小夹具：篡改与计数本身要能判对，且只改该改的地方。"""
    checks: list[tuple[str, bool]] = []

    def check(label: str, cond: bool) -> None:
        checks.append((label, cond))

    flipped = tamper_truth("# c\ntruth 012\n")
    check("翻最后一位", flipped == "# c\ntruth 010\n")
    check("中间行不动", tamper_truth("truth 111\nroot 3\n").startswith("truth 111\n"))
    check("单行证书也能翻", tamper_truth("truth 2") == "truth 0\n")

    tampered = tamper_coefficient('{"1,1,0":"2","2,0,0":"1"}')
    check("改系数", '"1,1,0":"3"' in tampered)
    check("其余系数不动", '"2,0,0":"1"' in tampered)
    check("没有该系数时原样", tamper_coefficient('{"a":"1"}') == '{"a":"1"}')

    ref = tamper_refuted(
        '{"counterexample":{"kind":"coefficient-mismatch","lhs":"2","rhs":"0"}}'
    )
    check("改证伪系数", json.loads(ref)["counterexample"]["lhs"] == "3")
    check("证伪右系数不动", json.loads(ref)["counterexample"]["rhs"] == "0")
    wit = tamper_witness('{"counterexample":{"lhs":"4","point":{"x":1,"y":0,"z":0}}}')
    check("改反例赋值点", json.loads(wit)["counterexample"]["point"]["x"] == 2)
    check("反例记录值不动", json.loads(wit)["counterexample"]["lhs"] == "4")
    norm_tampered = tamper_normalize_table(
        '{"certificate":{"numerator":{"0,0,0":"1","1,0,0":"2"}}}'
    )
    check(
        "改规范形系数",
        json.loads(norm_tampered)["certificate"]["numerator"]["0,0,0"] == "2",
    )

    check("数 OK 行", ok_count("OK   a\nOK   b\nFAIL c\n") == 2)
    check("FAIL 不算 OK", ok_count("FAIL OK   x\n") == 1)

    bad = [label for label, ok in checks if not ok]
    for label in bad:
        print(f"  FAIL {label}")
    print(f"self-test: {len(checks) - len(bad)}/{len(checks)} passed")
    return 1 if bad else 0


def main() -> None:
    # 只跑自测就退出：变异门（以及任何想便宜地复核这个判定的人）不必先 cargo build。
    if "--self-test" in sys.argv[1:]:
        raise SystemExit(self_test())
    if self_test() != 0:
        raise SystemExit(1)
    exe = build()
    with tempfile.TemporaryDirectory(prefix="trit-cert-manifest-") as tmp:
        root = Path(tmp)
        (root / "certs" / "ir").mkdir(parents=True)
        (root / "certs" / "prove").mkdir(parents=True)

        # 三类 IR 证书：默认 kleene、lukasiewicz、bochvar，各自一份。
        for name, expr, algebra in [
            ("kleene.cert", "(a & b) | (a & c) | (b & c)", None),
            ("luka.cert", "(a | b) & !c", "lukasiewicz"),
            ("boch.cert", "!(a & b) | c", "bochvar"),
        ]:
            args = ["ir", "cert", expr, "-o", f"certs/ir/{name}"]
            if algebra:
                args += ["-a", algebra]
            expect(f"生成 {name}", trit(exe, args, root), 0, "写入")

        # 两类 prove 证书：整数恒等与模 7 展开。
        expect(
            "生成整数证书",
            trit(
                exe,
                [
                    "prove",
                    "(x+y)^2",
                    "(x^2+2*x*y+y^2)",
                    "--cert",
                    "certs/prove/expansion.json",
                ],
                root,
            ),
            0,
            "可复核",
        )
        expect(
            "生成模 7 证书",
            trit(
                exe,
                [
                    "prove",
                    "(x+y)^3",
                    "(x^3+3*x^2*y+3*x*y^2+y^3)",
                    "--mod-n",
                    "7",
                    "--cert",
                    "certs/prove/mod7.json",
                ],
                root,
            ),
            0,
            "可复核",
        )
        # 证伪也照样落证书（退出 2）：整数证伪带两张表 + 点名的项，赋值反例带整数点。
        # 这两类此前没上过清单，`--check` 的证伪分支只在单份测试里跑过。
        expect(
            "生成整数证伪证书",
            trit(
                exe,
                [
                    "prove",
                    "--int",
                    "(x+1)^2",
                    "x^2+1",
                    "--cert",
                    "certs/prove/refuted.json",
                ],
                root,
            ),
            (0, 2),
            "可复核",
        )
        expect(
            "生成赋值反例证书",
            trit(
                exe,
                [
                    "prove",
                    "(x+1)^2",
                    "x^2+1",
                    "--cert",
                    "certs/prove/witness.json",
                ],
                root,
            ),
            (0, 2),
            "反例",
        )
        expect(
            "生成规范形证书",
            trit(
                exe,
                [
                    "prove",
                    "--normalize",
                    "(x^2-1)/(x-1)",
                    "--cert",
                    "certs/prove/normalize.json",
                ],
                root,
            ),
            0,
        )
        expect(
            "生成判等等价证书",
            trit(
                exe,
                [
                    "prove",
                    "--normalize",
                    "(x^2-y^2)/(x-y)",
                    "x+y",
                    "--cert",
                    "certs/prove/equiv-eq.json",
                ],
                root,
            ),
            0,
        )
        expect(
            "生成判等不等价证书",
            trit(
                exe,
                [
                    "prove",
                    "--normalize",
                    "x+1",
                    "x+2",
                    "--cert",
                    "certs/prove/equiv-diff.json",
                ],
                root,
            ),
            2,
        )

        ir_list = root / "ir.list"
        ir_list.write_text(
            "# IR 证书：路径相对本清单所在目录\n"
            "certs/ir/kleene.cert\n"
            "\n"
            "certs/ir/luka.cert\n"
            "certs/ir/boch.cert\n",
            encoding="utf-8",
        )
        prove_list = root / "prove.list"
        prove_list.write_text(
            "# prove 证书：展开 / 模 n / 整数证伪 / 赋值反例 / 规范形 / 判等\n"
            "certs/prove/expansion.json\n"
            "certs/prove/mod7.json\n"
            "certs/prove/refuted.json\n"
            "certs/prove/witness.json\n"
            "certs/prove/normalize.json\n"
            "certs/prove/equiv-eq.json\n"
            "certs/prove/equiv-diff.json\n",
            encoding="utf-8",
        )

        # 工作目录故意设成仓库根：清单必须自己解析出证书，不靠 cwd。
        out = expect(
            "ir 清单复核",
            trit(exe, ["ir", "check", "--manifest", str(ir_list)], ROOT),
            0,
            "3 份：3 通过，0 失败",
        )
        if ok_count(out) != 3:
            fail(f"ir 清单复核：期望 3 行 OK\n{out}")

        raw = expect(
            "ir 清单 JSON",
            trit(exe, ["ir", "check", "--manifest", str(ir_list), "--json"], ROOT),
            0,
            '"manifest"',
        )
        value = json.loads(raw)
        if value.get("passed") != 3 or value.get("ok") is not True:
            fail(f"ir 清单 JSON：字段不对\n{raw}")
        if Path(value["manifest"]).resolve() != ir_list.resolve():
            fail(f"ir 清单 JSON：manifest 字段不是清单路径\n{raw}")

        out = expect(
            "prove 清单复核",
            trit(exe, ["prove", "--manifest", str(prove_list)], ROOT),
            0,
            "7 份：7 通过，0 失败",
        )
        if ok_count(out) != 7:
            fail(f"prove 清单复核：期望 7 行 OK\n{out}")

        # 篡改一份 IR 证书的最后一位真值：整批必须失败并点名这一份。
        victim = root / "certs" / "ir" / "kleene.cert"
        original = victim.read_text(encoding="utf-8")
        victim.write_text(tamper_truth(original), encoding="utf-8")
        out = expect(
            "篡改 IR 证书",
            trit(exe, ["ir", "check", "--manifest", str(ir_list)], ROOT),
            1,
            "2 通过，1 失败",
        )
        if out.count("FAIL ") != 1:
            fail(f"篡改 IR 证书：期望 2 行 FAIL\n{out}")
        victim.write_text(original, encoding="utf-8")

        # 篡改 prove 七类里的六类：展开系数、证伪系数、赋值点、规范形系数、
# 判等项表、判等反例值。每次只改一份，整批仍要退 1，且只点名这一份。
        for label, name, tamper in [
            ("展开系数", "expansion.json", tamper_coefficient),
            ("证伪系数", "refuted.json", tamper_refuted),
            ("赋值点", "witness.json", tamper_witness),
            ("规范形系数", "normalize.json", tamper_normalize_table),
            (
                "判等项表",
                "equiv-eq.json",
                lambda text: tamper_json(text, ("certificate", "right_numerator", "1,0,0"), "9"),
            ),
            (
                "判等反例值",
                "equiv-diff.json",
                lambda text: tamper_json(text, ("counterexample", "lhs"), "999"),
            ),
        ]:
            prove_victim = root / "certs" / "prove" / name
            original = prove_victim.read_text(encoding="utf-8")
            prove_victim.write_text(tamper(original), encoding="utf-8")
            out = expect(
                f"篡改{label}",
                trit(exe, ["prove", "--manifest", str(prove_list)], ROOT),
                1,
                "6 通过，1 失败",
            )
            if out.count("FAIL ") != 1 or name not in out:
                fail(f"篡改{label}：期望只点名 {name}\n{out}")
            prove_victim.write_text(original, encoding="utf-8")

        # 清单自身的错误：重复条目、空清单，都必须被拒而不是算成证书失败。
        dup = root / "dup.list"
        dup.write_text("certs/ir/kleene.cert\ncerts/ir/kleene.cert\n", encoding="utf-8")
        expect(
            "重复条目",
            trit(exe, ["ir", "check", "--manifest", str(dup)], ROOT),
            1,
            "重复",
        )
        empty = root / "empty.list"
        empty.write_text("# 只有注释\n\n", encoding="utf-8")
        expect(
            "空清单",
            trit(exe, ["prove", "--manifest", str(empty)], ROOT),
            1,
            "没有证书",
        )

    print(
        "证书清单门：3 份 IR + 7 份 prove（展开/模 n/整数证伪/赋值反例/规范形/等价/不等价）全过；"
        "六类篡改各退 1；重复与空清单被拒"
    )


if __name__ == "__main__":
    main()
