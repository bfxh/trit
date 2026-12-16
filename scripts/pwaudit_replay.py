#!/usr/bin/env python3
"""台账复核：逐条重算 verdict 与 found_sha256（J2 的可执行版本）。

用法：
  python -X utf8 scripts/pwaudit_replay.py out/audit.jsonl --plain out/pw_corpus.plain.jsonl
  python -X utf8 scripts/pwaudit_replay.py out/audit.jsonl --plain pw.jsonl --targets targets.tsv

`found_sha256` 一律用明文对照重算（与算法无关）；给了 `--targets` 时，
慢哈希（bcrypt / scrypt / argon2 / pbkdf2）还会用**另一套实现**把口令重新跑一遍再比标签——
这才是 J9 想说的"可复算"，而不是"台账自己说自己对"。
缺库时明确记 SKIP，不假装通过。
"""
import argparse
import base64
import hashlib
import json
import sys


def load_jsonl(path):
    rows = {}
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            r = json.loads(line)
            if r.get("id"):
                rows[r["id"]] = r
    return rows


BCRYPT_ALPHABET = b"./ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"


CRYPT7_ALPHABET = "./0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"


def crypt7_num(chunk: str) -> int:
    """`$7$` 的定长数字字段：每字符 6 bit，低位先入。"""
    acc = 0
    for i, ch in enumerate(chunk):
        acc |= CRYPT7_ALPHABET.index(ch) << (6 * i)
    return acc


def crypt7_decode(text: str) -> bytes:
    """`$7$` 的 6 bit 小端打包（与 bcrypt 的 base64 同向，但字母表以 `.` 开头）。"""
    acc = 0
    bits = 0
    out = bytearray()
    for ch in text:
        acc |= CRYPT7_ALPHABET.index(ch) << bits
        bits += 6
        while bits >= 8:
            out.append(acc & 0xFF)
            acc >>= 8
            bits -= 8
    return bytes(out)


def bcrypt_b64_decode(text: str) -> bytes:
    acc = 0
    bits = 0
    out = bytearray()
    for ch in text.encode():
        acc = (acc << 6) | BCRYPT_ALPHABET.index(ch)
        bits += 6
        if bits >= 8:
            bits -= 8
            out.append((acc >> bits) & 0xFF)
    return bytes(out)


def ab64_decode(text: str) -> bytes:
    """passlib 的 adapted base64：`.` 就是 `+`，无填充。"""
    t = text.replace(".", "+")
    return base64.b64decode(t + "=" * (-len(t) % 4))


def load_targets(path: str) -> dict:
    """id → hash 列（TSV 或 JSONL，两种都认）。"""
    out = {}
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            if line.startswith("{"):
                row = json.loads(line)
                if row.get("id"):
                    out[row["id"]] = row.get("hash", "")
            else:
                parts = line.split("\t")
                if len(parts) >= 3:
                    out[parts[0]] = parts[2]
    return out


def verify_kdf(phc: str, password: str) -> str:
    """返回 ok / mismatch / skip:<原因>。phc 是目标串，password 是明文。"""
    pw = password.encode()
    if phc.startswith("$2"):
        try:
            import bcrypt as bcrypt_mod
        except ImportError:
            bcrypt_mod = None
        if bcrypt_mod is not None:
            return "ok" if bcrypt_mod.checkpw(pw, phc.encode()) else "mismatch"
        try:
            from Crypto.Protocol.KDF import bcrypt as pycrypto_bcrypt
        except ImportError:
            return "skip:没有 bcrypt 实现"
        _, _, cost_s, tail = phc.split("$", 3)
        salt = bcrypt_b64_decode(tail[:22])
        return "ok" if pycrypto_bcrypt(pw, int(cost_s), salt) == phc.encode() else "mismatch"
    if phc.startswith("$7$"):
        body = phc[3:].split("$")
        if len(body) != 2 or len(body[0]) <= 11:
            return "mismatch"
        head = body[0][:11]
        tag = crypt7_decode(body[1])
        got = hashlib.scrypt(
            pw,
            salt=body[0][11:].encode(),
            n=1 << crypt7_num(head[0]),
            r=crypt7_num(head[1:6]),
            p=crypt7_num(head[6:11]),
            dklen=len(tag),
            maxmem=(1 << 31) - 1,
        )
        return "ok" if got == tag else "mismatch"
    if phc.startswith("$scrypt$"):
        body = phc[len("$scrypt$"):].split("$")
        kv = dict(part.split("=") for part in body[0].split(","))
        n = int(kv.get("ln", "0")) and 1 << int(kv["ln"])
        if n == 0:
            n = int(kv.get("N") or kv.get("n"))
        tag = base64.b64decode(body[2] + "==")
        got = hashlib.scrypt(
            pw,
            salt=base64.b64decode(body[1] + "=="),
            n=n,
            r=int(kv.get("r", 8)),
            p=int(kv.get("p", 1)),
            dklen=len(tag),
            maxmem=(1 << 31) - 1,
        )
        return "ok" if got == tag else "mismatch"
    if phc.startswith("$pbkdf2"):
        body = phc.split("$")
        if len(body) != 5:
            return "mismatch"
        digest = {"pbkdf2": "sha1", "pbkdf2-sha256": "sha256", "pbkdf2-sha512": "sha512"}.get(body[1])
        if digest is None:
            return "mismatch"
        try:
            salt = ab64_decode(body[3])
            tag = ab64_decode(body[4])
            got = hashlib.pbkdf2_hmac(digest, pw, salt, int(body[2]), dklen=len(tag))
        except (ValueError, TypeError):
            return "mismatch"
        return "ok" if got == tag else "mismatch"
    if phc.startswith("pbkdf2_sha1$") or phc.startswith("pbkdf2_sha256$"):
        # Django：盐是 UTF-8 原文，标签是带填充的标准 base64。
        body = phc.split("$")
        if len(body) != 4:
            return "mismatch"
        digest = {"pbkdf2_sha1": "sha1", "pbkdf2_sha256": "sha256"}[body[0]]
        try:
            tag = base64.b64decode(body[3], validate=True)
            got = hashlib.pbkdf2_hmac(digest, pw, body[2].encode(), int(body[1]), dklen=len(tag))
        except (ValueError, TypeError):
            return "mismatch"
        return "ok" if got == tag else "mismatch"
    if phc.startswith("{PBKDF2"):
        # LDAP：`{PBKDF2-SHA256}1000$<ab64 盐>$<ab64 标签>`；`{PBKDF2}` 是 SHA-1。
        try:
            head, rest = phc.split("}", 1)
            digest = {
                "{PBKDF2": "sha1",
                "{PBKDF2-SHA1": "sha1",
                "{PBKDF2-SHA256": "sha256",
                "{PBKDF2-SHA512": "sha512",
            }[head]
            rounds_s, salt_s, tag_s = rest.split("$")
            salt = ab64_decode(salt_s)
            tag = ab64_decode(tag_s)
            got = hashlib.pbkdf2_hmac(digest, pw, salt, int(rounds_s), dklen=len(tag))
        except (ValueError, TypeError):
            return "mismatch"
        return "ok" if got == tag else "mismatch"
    if phc.startswith("$argon2"):
        try:
            from argon2 import PasswordHasher
        except ImportError:
            return "skip:没有 argon2 实现"
        try:
            return "ok" if PasswordHasher().verify(phc, password) else "mismatch"
        except Exception:  # 库把不匹配抛成异常
            return "mismatch"
    return "skip:不是慢哈希串"


def check_rows(audit: dict, plain: dict, targets: dict | None) -> tuple[int, int, list[str], list[str]]:
    """逐条复核，返回 `(bad, checked, skipped, 明细行)`；`targets is None` 表示没给 --targets。"""
    bad = 0
    checked = 0
    skipped: list[str] = []
    lines: list[str] = []

    for uid, row in audit.items():
        if "verdict" not in row:
            continue
        checked += 1
        verdict = row["verdict"]
        if verdict == "cracked":
            pw = plain.get(uid, {}).get("password")
            if pw is None:
                lines.append(f"[FAIL] {uid}: cracked 但明文对照里没有该 id")
                bad += 1
                continue
            got = hashlib.sha256(pw.encode("utf-8")).hexdigest()
            if got != row.get("found_sha256"):
                lines.append(f"[FAIL] {uid}: found_sha256 不匹配")
                bad += 1
            if len(pw) != row.get("length"):
                lines.append(f"[FAIL] {uid}: length 不匹配")
                bad += 1
            if targets is not None and row.get("kdf"):
                phc = targets.get(uid)
                if not phc:
                    lines.append(f"[FAIL] {uid}: 清单里找不到该 id，无法重算慢哈希")
                    bad += 1
                else:
                    verdict = verify_kdf(phc, pw)
                    if verdict == "mismatch":
                        lines.append(f"[FAIL] {uid}: 慢哈希重算不符（{row.get('family')}）")
                        bad += 1
                    elif verdict.startswith("skip:"):
                        skipped.append(f"{uid}（{verdict[5:]}）")
        elif verdict == "not_within_budget":
            pw = plain.get(uid, {}).get("password")
            if pw is not None and row.get("found_sha256"):
                lines.append(f"[WARN] {uid}: 未命中但台账写了 found_sha256")
                bad += 1
        elif verdict == "unknown":
            if not row.get("reason"):
                lines.append(f"[FAIL] {uid}: unknown 但没写 reason")
                bad += 1
        else:
            lines.append(f"[FAIL] {uid}: 非法 verdict {verdict!r}")
            bad += 1
    return bad, checked, skipped, lines


def self_test() -> int:
    """纯 Python 夹具：解码器与逐条判定各钉一条反证。"""
    checks: list[tuple[str, bool]] = []

    def check(label: str, cond: bool) -> None:
        checks.append((label, cond))

    # `$7$` 数字字段：首字符是 log2(N) 的 6 bit，其余是 r / p。
    check("crypt7_num 单位明文", crypt7_num(".") == 0)
    check("crypt7_num 字母位", crypt7_num("z") == 63)
    check("crypt7_num 小端低位先入", crypt7_num("z.") == 63)
    check("crypt7_num 次字符左移 6", crypt7_num(".z") == 63 << 6)
    check("crypt7_decode 不足 8 bit 不出字节", crypt7_decode("z") == b"")
    check("crypt7_decode 两位出 12 bit 只落 1 字节", crypt7_decode("zz") == b"\xff")
    check("crypt7_decode 三位落 2 字节", len(crypt7_decode("zzz")) == 2)
    check("bcrypt_b64 解 1 字节", bcrypt_b64_decode("Ze") == b"n")
    check("bcrypt_b64 跨 6 bit 边界", len(bcrypt_b64_decode("Zzzz")) == 3)
    # Django / LDAP 两种 PBKDF2 外壳：分支各钉正例与反例。
    dj = "pbkdf2_sha256$1000$somesalt$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4+ccfhepGWAY="
    check("verify_kdf Django sha256 命中", verify_kdf(dj, "password") == "ok")
    check("verify_kdf Django 错口令", verify_kdf(dj, "wrong") == "mismatch")
    ldap = "{PBKDF2-SHA256}1000$c29tZXNhbHQ$j4Aa14inUtOh7Sg/D7hH54ohymuHNQD4.ccfhepGWAY"
    check("verify_kdf LDAP sha256 命中", verify_kdf(ldap, "password") == "ok")
    check("verify_kdf LDAP 错口令", verify_kdf(ldap, "wrong") == "mismatch")
    ldap1 = "{PBKDF2}1000$c29tZXNhbHQ$nhpKdz3UCE/OUeC0aLwb8Rne5X8"
    check("verify_kdf LDAP sha1 {PBKDF2} 命中", verify_kdf(ldap1, "password") == "ok")

    import hashlib as _h

    pw = "hunter2"
    good_sha = _h.sha256(pw.encode()).hexdigest()
    base = {"id": "u1", "verdict": "cracked", "found_sha256": good_sha, "length": len(pw)}
    ok_plain = {"u1": {"password": pw}}
    bad, checked, skipped, _ = check_rows({"u1": base}, ok_plain, None)
    check("cracked 对得上 ⇒ bad 0", (bad, checked) == (0, 1))

    bad, _, skipped, _ = check_rows({"u1": {**base, "found_sha256": "0" * 64}}, ok_plain, None)
    check("found_sha256 不符 ⇒ bad 1", bad == 1)
    bad, _, _, _ = check_rows({"u1": {**base, "length": len(pw) + 1}}, ok_plain, None)
    check("length 不符 ⇒ bad 1", bad == 1)
    bad, _, _, _ = check_rows({"u1": base}, {}, None)
    check("cracked 缺明文对照 ⇒ bad 1", bad == 1)
    bad, _, _, _ = check_rows({"u1": {**base, "kdf": "bcrypt"}}, ok_plain, None)
    check("给了 kdf 却没给 --targets ⇒ bad 0", bad == 0)
    bad, _, _, _ = check_rows({"u1": {**base, "kdf": "bcrypt"}}, ok_plain, {"u1": ""})
    check("清单里找不到该 id ⇒ bad 1", bad == 1)
    bad, _, _, _ = check_rows({"u1": {"id": "u1", "verdict": "not_within_budget",
                                      "found_sha256": good_sha}}, ok_plain, None)
    check("未命中却写了 found_sha256 ⇒ bad 1", bad == 1)
    bad, _, _, _ = check_rows({"u1": {"id": "u1", "verdict": "unknown"}}, ok_plain, None)
    check("unknown 没写 reason ⇒ bad 1", bad == 1)
    bad, _, _, _ = check_rows({"u1": {"id": "u1", "verdict": "unknown", "reason": "无字典"}},
                              ok_plain, None)
    check("unknown 写了 reason ⇒ 放行", bad == 0)
    bad, _, _, _ = check_rows({"u1": {"id": "u1", "verdict": "weird"}}, ok_plain, None)
    check("非法 verdict ⇒ bad 1", bad == 1)
    bad, checked, _, _ = check_rows({"u1": {"id": "u1"}}, ok_plain, None)
    check("没 verdict 的行不算复核", (bad, checked) == (0, 0))

    failed = [label for label, ok in checks if not ok]
    for label in failed:
        print(f"  FAIL {label}")
    print(f"self-test: {len(checks) - len(failed)}/{len(checks)} passed")
    return 1 if failed else 0


def main() -> int:
    if "--self-test" in sys.argv[1:]:
        return self_test()
    ap = argparse.ArgumentParser()
    ap.add_argument("audit")
    ap.add_argument("--plain", required=True)
    ap.add_argument("--targets", default=None, help="清单原文件；给了才逐条重算慢哈希")
    args = ap.parse_args()

    audit = load_jsonl(args.audit)
    plain = load_jsonl(args.plain)
    targets = load_targets(args.targets) if args.targets else None
    bad, checked, skipped, lines = check_rows(audit, plain, targets)
    for line in lines:
        print(line)
    print(f"复核 {checked} 条，失败 {bad} 条")
    if skipped:
        print(f"跳过慢哈希重算 {len(skipped)} 条：{'、'.join(skipped)}（缺库，不算通过）")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
