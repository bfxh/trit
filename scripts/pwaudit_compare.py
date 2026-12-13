"""对照两份台账：三值计数、命中率、规则归因差异。

用法：python -X utf8 scripts/pwaudit_compare.py out/audit.dict.jsonl out/audit.1k.jsonl
只读台账，不读明文；用于记录「纯字典 vs 字典+规则」的负结果对照。
"""

import argparse
import json
import sys
from collections import Counter


def load(path):
    rows = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            d = json.loads(line)
            if d.get("kind") == "meta":
                continue
            rows.append(d)
    return rows


def hit_rate(rows):
    return sum(1 for r in rows if r["verdict"] == "cracked") / len(rows)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("baseline")
    ap.add_argument("candidate")
    args = ap.parse_args()

    a = load(args.baseline)
    b = load(args.candidate)
    if not a or not b:
        print("台账为空，无法对照", file=sys.stderr)
        return 2

    ca = Counter(r["verdict"] for r in a)
    cb = Counter(r["verdict"] for r in b)
    va = Counter(r.get("via") for r in a if r["verdict"] == "cracked")
    vb = Counter(r.get("via") for r in b if r["verdict"] == "cracked")

    ha, hb = hit_rate(a), hit_rate(b)
    print(f"基线 {args.baseline}：{len(a)} 条  {dict(ca)}  命中率 {ha:.1%}")
    print(f"对照 {args.candidate}：{len(b)} 条  {dict(cb)}  命中率 {hb:.1%}")
    print(f"命中率差 {hb - ha:+.1%}")
    print(f"基线归因 {dict(va)}")
    print(f"对照归因 {dict(vb)}")

    hit_a = {r["id"] for r in a if r["verdict"] == "cracked"}
    hit_b = {r["id"] for r in b if r["verdict"] == "cracked"}
    only_b = sorted(hit_b - hit_a)
    only_a = sorted(hit_a - hit_b)
    print(f"仅对照命中 {len(only_b)} 条" + (f"，样例 {only_b[:3]}" if only_b else ""))
    print(f"仅基线命中 {len(only_a)} 条" + (f"，样例 {only_a[:3]}" if only_a else ""))
    return 0


if __name__ == "__main__":
    sys.exit(main())
