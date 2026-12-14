#!/usr/bin/env python3
"""密码原语门：只许 PQC 面，不许经典非对称原语回流。

为什么要（用户口径，2026-12-14）：库里有密码，量子威胁已经落到日程上（Grover 砍对称
密钥一半强度、Shor 击穿 RSA/ECDSA/裸 X25519），所以 trit 的密码面统一走
X25519MLKEM768 混合组 + ML-DSA-65，任何“临时用一下 RSA/ECDSA/裸 X25519”的口子都
要在 CI 上断掉，而不是靠评审记忆。

判据：
1. `crates/**/Cargo.toml` 不得直接依赖经典非对称原语 crate（rsa / p256 / p384 / p521
   / k256 / secp256k1 / x25519-dalek / ed25519-dalek / curve25519-dalek / ecdsa / ring）；
2. `crates/**/*.rs` 不得 `use <上述 crate>::`（防止绕过 Cargo.toml 的路径引入）；
3. 正向断言：`trit-immune` 的 TLS provider 必须首选 `X25519MLKEM768`，归档签名必须
   仍是 `ml-dsa-65` —— 防线被拆掉时是红的，不是绿着退化。

扫描面：`crates/`（`third_party/` 是 vendored 第三方，不算我们的依赖面，跳过）。

用法：
  python scripts/crypto_scan.py              # 判定（命中即退出 1）
  python scripts/crypto_scan.py --self-test   # 正例 + 反例
  python scripts/crypto_scan.py --json
"""

from __future__ import annotations

import argparse
import json
import pathlib
import re
import shutil
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCAN_ROOT = ROOT / "crates"

# crate 名 → 为什么禁（写进报错，省得有人翻文档）。
BANNED = {
    "rsa": "RSA 被 Shor 击穿，换 ML-KEM/ML-DSA",
    "p224": "NIST P 曲线被 Shor 击穿",
    "p256": "NIST P 曲线被 Shor 击穿，换 X25519MLKEM768",
    "p384": "NIST P 曲线被 Shor 击穿，换 X25519MLKEM768",
    "p521": "NIST P 曲线被 Shor 击穿，换 X25519MLKEM768",
    "k256": "secp256k1 被 Shor 击穿",
    "secp256k1": "secp256k1 被 Shor 击穿",
    "x25519-dalek": "裸 X25519 不抗量子，必须混合组 X25519MLKEM768",
    "ed25519-dalek": "Ed25519 是经典签名，换 ML-DSA-65",
    "curve25519-dalek": "Curve25519 家族不抗量子",
    "ecdsa": "ECDSA 被 Shor 击穿，换 ML-DSA-65",
    "ring": "ring 不含 ML-KEM/ML-DSA；TLS 面走 rustls-pq-rustcrypto",
}

# 同一个 crate 在源码里的模块名（连字符换下划线）。
MODULES = {name.replace("-", "_"): name for name in BANNED}

MANIFEST_LINE = re.compile(r"^\s*([A-Za-z0-9_-]+)\s*=")
USE_LINE = re.compile(r"^\s*(?:pub\s+)?use\s+([A-Za-z0-9_]+)\s*::")

# 正向断言：(相对路径, 必须出现的字面串, 说明)。少一个就是防线被拆。
REQUIRED = [
    (
        "crates/trit-immune/src/tls/provider.rs",
        "X25519MLKEM768",
        "TLS 首选混合组被改成别的组了",
    ),
    (
        "crates/trit-immune/src/attest/pq.rs",
        "ml-dsa-65",
        "归档签名算法不再是 ML-DSA-65",
    ),
]


def scan_manifest(rel: str, text: str) -> list[dict]:
    """抓 Cargo.toml 里的直接依赖行。"""
    hits = []
    for no, line in enumerate(text.splitlines(), 1):
        body = line.split("#", 1)[0]
        m = MANIFEST_LINE.match(body)
        if not m:
            continue
        name = m.group(1)
        why = BANNED.get(name, "")
        if not why:
            continue
        hits.append(
            {
                "file": rel,
                "line": no,
                "kind": "dep",
                "what": name,
                "why": why,
            }
        )
    return hits


def scan_source(rel: str, text: str) -> list[dict]:
    """抓 `use rsa::...` 这类路径引入。"""
    hits = []
    for no, line in enumerate(text.splitlines(), 1):
        body = line.split("//", 1)[0]
        m = USE_LINE.match(body)
        if not m:
            continue
        module = m.group(1)
        crate = MODULES.get(module, "")
        if not crate:
            continue
        hits.append(
            {
                "file": rel,
                "line": no,
                "kind": "use",
                "what": crate,
                "why": BANNED.get(crate, ""),
            }
        )
    return hits


def scan_tree(root: pathlib.Path, base: pathlib.Path) -> list[dict]:
    hits: list[dict] = []
    if not root.exists():
        return [
            {
                "file": str(root),
                "line": 0,
                "kind": "missing",
                "what": "crates/",
                "why": "扫描面不存在（工作树不完整？）",
            }
        ]
    for path in sorted(root.rglob("*")):
        if not path.is_file():
            continue
        if "target" in path.parts:
            continue
        rel = path.relative_to(base).as_posix()
        if path.name == "Cargo.toml":
            hits.extend(scan_manifest(rel, path.read_text(encoding="utf-8", errors="replace")))
        elif path.suffix == ".rs":
            hits.extend(scan_source(rel, path.read_text(encoding="utf-8", errors="replace")))
    return hits


def check_required(root: pathlib.Path) -> list[dict]:
    hits: list[dict] = []
    for rel, needle, why in REQUIRED:
        path = root / rel
        if not path.exists():
            hits.append({"file": rel, "line": 0, "kind": "missing", "what": needle, "why": why})
            continue
        if needle not in path.read_text(encoding="utf-8", errors="replace"):
            hits.append({"file": rel, "line": 0, "kind": "absent", "what": needle, "why": why})
    return hits


def run(root: pathlib.Path) -> list[dict]:
    return scan_tree(root / "crates", root) + check_required(root)


def _fixture(present: bool) -> pathlib.Path:
    """临时树：crates/ 空目录 + 两个必须有字面串的文件。present=False 时少一个串。"""
    tmp = pathlib.Path(tempfile.mkdtemp(prefix="crypto-scan-"))
    (tmp / "crates").mkdir()
    for index, (rel, needle, _why) in enumerate(REQUIRED):
        path = tmp / rel
        path.parent.mkdir(parents=True, exist_ok=True)
        body = f"// {needle}\n" if present or index else "// 别的东西\n"
        path.write_text(body, encoding="utf-8")
    return tmp


def self_test() -> int:
    bad = 0
    cases = [
        ("dep 正面", "x/Cargo.toml", "[dependencies]\nrsa = \"0.9\"\n", True),
        ("dep 规则表", "x/Cargo.toml", "[dependencies]\nx25519-dalek = \"2\"\n", True),
        ("dep 反例", "x/Cargo.toml", "[dependencies]\nsha2 = \"0.11\"\n", False),
        ("注释不算", "x/Cargo.toml", "# rsa = \"0.9\"\n[dependencies]\nml-dsa = \"0.1\"\n", False),
        ("use 正面", "x/src/lib.rs", "use p256::ecdsa::SigningKey;\n", True),
        ("use 反例", "x/src/lib.rs", "use sha2::Sha256;\n", False),
    ]
    for label, rel, text, expect in cases:
        if rel.endswith(".toml"):
            got = bool(scan_manifest(rel, text))
        else:
            got = bool(scan_source(rel, text))
        ok = got == expect
        print(f"{'OK ' if ok else 'FAIL'} {label}")
        if not ok:
            bad += 1

    for label, present, expect in [
        ("正向断言在位（不误报）", True, False),
        ("正向断言被拆（要报）", False, True),
    ]:
        tmp = _fixture(present)
        try:
            got = bool(run(tmp))
        finally:
            shutil.rmtree(tmp, ignore_errors=True)
        ok = got == expect
        print(f"{'OK ' if ok else 'FAIL'} {label}")
        if not ok:
            bad += 1

    hits = run(ROOT)
    ok = not hits
    print(f"{'OK ' if ok else 'FAIL'} 仓内扫描（当前命中 {len(hits)} 条）")
    if not ok:
        bad += 1
    for h in hits:
        print(f"  {h['file']}:{h['line']} {h['kind']} {h['what']}")
    total = len(cases) + 3
    print(f"self-test: {total - bad}/{total}")
    return 0 if bad == 0 else 1


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--self-test", action="store_true")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args(argv)

    if args.self_test:
        return self_test()

    hits = run(ROOT)
    if args.json:
        print(json.dumps({"hits": hits}, ensure_ascii=False, indent=2))
    elif hits:
        print(f"FAIL 密码原语门：{len(hits)} 条命中")
        for h in hits:
            print(f"  {h['file']}:{h['line']} [{h['kind']}] {h['what']} —— {h['why']}")
        print("修法：换成 PQC 面（ML-KEM / ML-DSA），或把理由写进评审，别开新口子。")
    else:
        print(f"OK 密码原语门：{len(BANNED)} 个经典 crate 零命中，混合组与 ML-DSA-65 在位")
    return 0 if not hits else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
