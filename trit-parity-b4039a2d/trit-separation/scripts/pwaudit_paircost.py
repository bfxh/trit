#!/usr/bin/env python3
"""两词拼接的可负担性：把留出片里能拆成两个词表词的条目找出来，
按 max(rank) 排序，算 K x K 交叉在不同 K 下的召回。

用法：python3 scripts/pwaudit_paircost.py --passwords <语料> --words <词表> [--skip 5000]
"""
import argparse


def ranks(path):
    out = {}
    for i, w in enumerate(open(path, encoding="utf-8").read().split()):
        out.setdefault(w.lower(), i)
    return out


def need(p, rank):
    best = None
    for i in range(3, len(p) - 2):
        a, b = p[:i], p[i:]
        ra, rb = rank.get(a), rank.get(b)
        if ra is None or rb is None:
            continue
        m = max(ra, rb)
        if best is None or m < best:
            best = m
    return best


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--passwords", required=True)
    ap.add_argument("--words", required=True)
    ap.add_argument("--skip", type=int, default=5000)
    a = ap.parse_args()
    rank = ranks(a.words)
    lines = [l.split("\t")[0].split()[0] for l in open(a.passwords, encoding="utf-8", errors="replace") if l.strip()]
    held = [p.lower() for p in lines[a.skip:]]
    ms = sorted(m for m in (need(p, rank) for p in held) if m is not None)
    print(f"留出片 {len(held)} 条，可拆成两词 {len(ms)} 条（{len(ms)/len(held)*100:.1f}%）")
    for q in (10, 25, 50, 75, 90):
        print(f"  p{q} max-rank = {ms[len(ms)*q//100]}")
    for k in (100, 300, 500, 1000, 1414, 3000):
        c = sum(1 for m in ms if m < k)
        print(f"  K={k:<5} 空间 {k*k:>11,} 命中 {c:5d} = 两词的 {c/len(ms)*100:4.1f}%，留出片 {c/len(held)*100:.2f}pp")


if __name__ == "__main__":
    main()
