#!/usr/bin/env python3
"""台账复核：逐条重算 verdict 与 found_sha256（J2 的可执行版本）。

用法：
  python -X utf8 scripts/pwaudit_replay.py out/audit.jsonl --plain out/pw_corpus.plain.jsonl
  python -X utf8 scripts/pwaudit_replay.py out/audit.jsonl --plain pw.jsonl --targets targets.tsv

`found_sha256` 一律用明文对照重算（与算法无关）；给了 `--targets` 时，
慢哈希（bcrypt / scrypt / argon2）还会用**另一套实现**把口令重新跑一遍再比标签——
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


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("audit")
    ap.add_argument("--plain", required=True)
    ap.add_argument("--targets", default=None, help="清单原文件；给了才逐条重算慢哈希")
    args = ap.parse_args()

    audit = load_jsonl(args.audit)
    plain = load_jsonl(args.plain)
    targets = load_targets(args.targets) if args.targets else {}
    bad = 0
    checked = 0
    skipped = []

    for uid, row in audit.items():
        if "verdict" not in row:
            continue
        checked += 1
        verdict = row["verdict"]
        if verdict == "cracked":
            pw = plain.get(uid, {}).get("password")
            if pw is None:
                print(f"[FAIL] {uid}: cracked 但明文对照里没有该 id")
                bad += 1
                continue
            got = hashlib.sha256(pw.encode("utf-8")).hexdigest()
            if got != row.get("found_sha256"):
                print(f"[FAIL] {uid}: found_sha256 不匹配")
                bad += 1
            if len(pw) != row.get("length"):
                print(f"[FAIL] {uid}: length 不匹配")
                bad += 1
            if args.targets and row.get("kdf"):
                phc = targets.get(uid)
                if not phc:
                    print(f"[FAIL] {uid}: 清单里找不到该 id，无法重算慢哈希")
                    bad += 1
                else:
                    verdict = verify_kdf(phc, pw)
                    if verdict == "mismatch":
                        print(f"[FAIL] {uid}: 慢哈希重算不符（{row.get('family')}）")
                        bad += 1
                    elif verdict.startswith("skip:"):
                        skipped.append(f"{uid}（{verdict[5:]}）")
        elif verdict == "not_within_budget":
            pw = plain.get(uid, {}).get("password")
            if pw is not None and row.get("found_sha256"):
                print(f"[WARN] {uid}: 未命中但台账写了 found_sha256")
                bad += 1
        elif verdict == "unknown":
            if not row.get("reason"):
                print(f"[FAIL] {uid}: unknown 但没写 reason")
                bad += 1
        else:
            print(f"[FAIL] {uid}: 非法 verdict {verdict!r}")
            bad += 1

    print(f"复核 {checked} 条，失败 {bad} 条")
    if skipped:
        print(f"跳过慢哈希重算 {len(skipped)} 条：{'、'.join(skipped)}（缺库，不算通过）")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
