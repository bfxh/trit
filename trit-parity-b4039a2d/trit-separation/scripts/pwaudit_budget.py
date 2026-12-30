#!/usr/bin/env python3
"""同一份台账，两种预算口径：每目标一份 vs 全体共一份。

`--budget-tries` 是每个目标的上限，所以 400 目标各 200 万 = 8 亿次猜测。
真实场景通常只有一份总预算，摊到 N 个目标就是 B/N。这个脚本把两者都算出来。

用法：python3 scripts/pwaudit_budget.py --ledger cov400-off/ledger-2000000.jsonl [--ledger ...]
"""
import argparse
import json


def load(path):
    rows = [json.loads(l) for l in open(path, encoding="utf-8") if l.strip()]
    targets = [r for r in rows if r.get("kind") is None]
    tries = sorted(r["tries"] for r in targets if r.get("verdict") == "cracked")
    return targets, tries


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ledger", action="append", required=True)
    ap.add_argument("--budgets", default="2000000,18000000,800000000")
    a = ap.parse_args()
    budgets = [int(x) for x in a.budgets.split(",")]
    for path in a.ledger:
        targets, tries = load(path)
        n = len(targets)
        print(f"{path}: {n} 目标，命中 {len(tries)}（{len(tries)/n*100:.1f}%）")
        print("  每目标一份预算：")
        for b in (1000, 2500, 5000, 10000, 20000, 50000):
            c = sum(1 for x in tries if x <= b)
            print(f"    {b:>7} 次/目标 -> {c/n*100:5.1f}%")
        if tries:
            half = tries[len(tries) // 2]
            print(f"  全体共用一份预算（摊到 {n} 目标）：")
            for b in budgets:
                per = b // n
                c = sum(1 for x in tries if x <= per)
                print(f"    总计 {b:>12,}（{per:>6}/目标）-> {c/n*100:5.1f}%")
            print(f"  目标的中位 tries = {half:,}（只算命中的）；全体共用时覆盖一半要每目标 ≥ 最大命中 tries {tries[-1]:,}，总预算 ≈ {tries[-1]*n:,}")


if __name__ == "__main__":
    main()
