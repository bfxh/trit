#!/usr/bin/env python3
"""多 seed 评测：每个 seed 生成一份合成语料，按指定顺序各跑一遍，汇总 tries 并逐条比对命中结果。

用法（在仓库根目录）：

    python -X utf8 scripts/pwaudit_seeds.py --seeds 1-10 --n 300 --orders class,rank --jobs 8

只做两件事：生成语料、跑 pwaudit、读台账求和。判据 J7 的口径是「候选集合不变」，
这里额外核对每个 seed 下不同顺序的 `id / verdict / found_sha256 / length` 是否逐条一致。
"""

import argparse
import json
import os
import statistics
import subprocess
import sys
from pathlib import Path


def parse_seeds(text: str):
    out = []
    for part in text.split(","):
        part = part.strip()
        if not part:
            continue
        if "-" in part:
            a, b = part.split("-", 1)
            out.extend(range(int(a), int(b) + 1))
        else:
            out.append(int(part))
    if not out:
        raise SystemExit("--seeds 为空")
    return out


def gen_corpus(seed: int, n: int, profile: str, outdir: Path, dict_path: Path):
    hashes = outdir / f"seed{seed}.hashes.jsonl"
    plain = outdir / f"seed{seed}.plain.jsonl"
    cmd = [
        sys.executable, "-X", "utf8", "scripts/pwaudit_corpus.py",
        "--profile", profile, "--n", str(n), "--seed", str(seed),
        "--out", str(hashes), "--plain", str(plain),
    ]
    if not dict_path.exists():
        cmd += ["--dict-out", str(dict_path)]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    return hashes, plain


def run_order(binary: str, hashes: Path, dict_path: Path, preset: str, order: str,
              ledger: Path, jobs: int, auth: str, score: str = "", freq: str = ""):
    cmd = [
        binary, "--targets", str(hashes), "--dict", str(dict_path),
        "--out", str(ledger), "--preset", preset, "--order", order,
        "--jobs", str(jobs), "--budget-tries", "5000000",
        "--i-own-this", auth,
    ]
    if order == "score":
        if not score:
            raise SystemExit("--order score 需要 --score 权重文件")
        cmd += ["--score", score]
        if freq:
            cmd += ["--freq", freq]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    rows = [json.loads(line) for line in ledger.read_text(encoding="utf-8").splitlines() if line.strip()]
    targets = [r for r in rows if "id" in r]
    tries = sum(r["tries"] for r in targets)
    cracked = sum(1 for r in targets if r["verdict"] == "cracked")
    return tries, cracked, targets


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seeds", default="1-10", help="如 1-10 或 1,2,5")
    ap.add_argument("--n", type=int, default=300)
    ap.add_argument("--profile", default="wide", choices=["classic", "wide"])
    ap.add_argument("--preset", default="wide", choices=["dict", "basic", "full", "wide"])
    ap.add_argument("--orders", default="class,rank")
    ap.add_argument("--jobs", type=int, default=4)
    ap.add_argument("--bin", default=str(Path("target/release/pwaudit.exe" if os.name == "nt" else "target/release/pwaudit")))
    ap.add_argument("--outdir", default="out/seeds")
    ap.add_argument("--auth", default="自建合成语料多 seed 评测")
    ap.add_argument("--score", default="", help="--order score 的块权重文件")
    ap.add_argument("--freq", default="", help="--order score 的词频文件（可选）")
    args = ap.parse_args()

    outdir = Path(args.outdir)
    outdir.mkdir(parents=True, exist_ok=True)
    dict_path = outdir / "wide.dict"
    seeds = parse_seeds(args.seeds)
    orders = [o.strip() for o in args.orders.split(",") if o.strip()]
    if not Path(args.bin).exists():
        raise SystemExit(f"找不到 {args.bin}，先 cargo build --release")

    print(f"{'seed':>5}  {'order':<6}  {'tries':>12}  {'cracked':>7}  {'vs ' + orders[0]:>9}")
    totals = {o: [] for o in orders}
    records = {}
    for seed in seeds:
        hashes, plain = gen_corpus(seed, args.n, args.profile, outdir, dict_path)
        for order in orders:
            ledger = outdir / f"seed{seed}.{order}.jsonl"
            tries, cracked, targets = run_order(
                args.bin, hashes, dict_path, args.preset, order, ledger, args.jobs,
                args.auth, args.score, args.freq
            )
            totals[order].append(tries)
            records[(seed, order)] = targets
            ratio = ""
            if order != orders[0] and totals[orders[0]]:
                ratio = f"{totals[orders[0]][-1] / tries:.2f}x"
            print(f"{seed:>5}  {order:<6}  {tries:>12,}  {cracked:>4}/{len(targets):<2}  {ratio:>9}", flush=True)

    base = orders[0]
    print("\n汇总：")
    for order in orders:
        if order == base:
            continue
        ratios = [a / b for a, b in zip(totals[base], totals[order]) if b]
        print(f"  {base} -> {order}: median {statistics.median(ratios):.2f}x  "
              f"min {min(ratios):.2f}x  max {max(ratios):.2f}x  "
              f"tries 中位数 {int(statistics.median(totals[order])):,}")

    # J7 逐条核对：同一 seed 下各顺序的命中结果必须一致（via 允许不同）。
    mismatches = 0
    for seed in seeds:
        ref = records[(seed, base)]
        for order in orders[1:]:
            cur = records[(seed, order)]
            for a, b in zip(ref, cur):
                for key in ("id", "verdict", "found_sha256", "length"):
                    if a.get(key) != b.get(key):
                        mismatches += 1
    print(f"\nJ7 命中结果比对：{'一致' if mismatches == 0 else f'{mismatches} 条差异'}（"
          f"{len(seeds)} seeds × {len(orders)} 顺序）")
    if mismatches:
        sys.exit(1)


if __name__ == "__main__":
    main()
