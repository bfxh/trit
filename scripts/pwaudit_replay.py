#!/usr/bin/env python3
"""台账复核：逐条重算 verdict 与 found_sha256（J2 的可执行版本）。

用法：
  python -X utf8 scripts/pwaudit_replay.py out/audit.jsonl --plain out/pw_corpus.plain.jsonl
"""
import argparse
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


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("audit")
    ap.add_argument("--plain", required=True)
    args = ap.parse_args()

    audit = load_jsonl(args.audit)
    plain = load_jsonl(args.plain)
    bad = 0
    checked = 0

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
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
