#!/usr/bin/env python3
"""外部未触碰 STS 预注册评估：导出 STS12/STS13 嵌入、运行冻结配置并汇总。

协议冻结于 `docs/research/WSP-REAL-STS-TASK-LOOP.md` 第 12 节；本脚本只实现该协议，
不根据外部结果调整数据集、超参、种子或统计口径。

用法：
  python3 scripts/sts_external_prereg.py export --data-dir /path/to/miniLM-sts
  python3 scripts/sts_external_prereg.py run --data-dir /path/to/miniLM-sts \
      --out-dir /path/to/exp_external_prereg --binary target/release/examples/sts_beam_loop
  python3 scripts/sts_external_prereg.py summarize --out-dir /path/to/exp_external_prereg
"""

from __future__ import annotations

import argparse
import json
import math
import random
import statistics
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXPORTER = ROOT / "crates/trit-wspace/examples/export_sts_embeddings.py"
MODEL = "sentence-transformers/all-MiniLM-L6-v2"
DATASETS = {
    "sts12": ("mteb/sts12-sts", "test", "primary"),
    "sts13": ("mteb/sts13-sts", "test", "replication"),
}
METHODS = {
    "block": [
        "--edit-space",
        "block",
        "--block-count",
        "4",
        "--block-rank",
        "8",
        "--block-steps",
        "100",
        "--block-lr",
        "0.01",
        "--block-weight-decay",
        "1.0",
    ],
    "lowrank": [
        "--edit-space",
        "lowrank",
        "--lowrank-rank",
        "64",
        "--lowrank-steps",
        "100",
        "--lowrank-lr",
        "0.01",
        "--lowrank-weight-decay",
        "1.0",
    ],
}
SEEDS = (7, 11, 23, 37, 53, 71, 89, 101, 131, 151)
BOOTSTRAP_ITERS = 10_000


def export(data_dir: Path, datasets: list[str]) -> None:
    out_dir = data_dir / "external_prereg"
    out_dir.mkdir(parents=True, exist_ok=True)
    for name in datasets:
        dataset, split, _ = DATASETS[name]
        out = out_dir / f"{name}_embeddings.json"
        cmd = [
            sys.executable,
            str(EXPORTER),
            "--out",
            str(out),
            "--model",
            MODEL,
            "--dataset",
            dataset,
            "--split",
            split,
            "--threshold",
            "4.0",
        ]
        subprocess.run(cmd, check=True)
        print(f"exported {name}: {out}")


def run(
    data_dir: Path,
    out_dir: Path,
    binary: Path,
    datasets: list[str],
    methods: list[str],
    seeds: tuple[int, ...],
) -> None:
    if not binary.is_file():
        raise SystemExit(f"missing release binary: {binary}")
    train = data_dir / "sts_train_embeddings.json"
    safetensors = data_dir / "all-MiniLM-L6-v2.safetensors"
    if not train.is_file() or not safetensors.is_file():
        raise SystemExit("missing official STS-B train embeddings or safetensors")
    out_dir.mkdir(parents=True, exist_ok=True)
    for name in datasets:
        external = data_dir / "external_prereg" / f"{name}_embeddings.json"
        if not external.is_file():
            raise SystemExit(f"missing external embeddings: {external}")
        for method in methods:
            for seed in seeds:
                out = out_dir / f"{name}_{method}_s{seed}.json"
                if out.is_file():
                    print(f"skip existing {out}")
                    continue
                cmd = [
                    str(binary),
                    "--pairs",
                    str(external),
                    "--safetensors",
                    str(safetensors),
                    "--extra-train-pairs",
                    str(train),
                    "--all-test",
                    "--guard-keep",
                    "off",
                    "--seed",
                    str(seed),
                    "--policy-seed",
                    str(seed),
                    *METHODS[method],
                    "--out",
                    str(out),
                ]
                subprocess.run(cmd, check=True)
                print(f"ran {name}/{method}/seed={seed}: {out}")


def sign_test_p(deltas: list[int]) -> float:
    pos = sum(delta > 0 for delta in deltas)
    neg = sum(delta < 0 for delta in deltas)
    n = pos + neg
    if n == 0:
        return 1.0
    k = min(pos, neg)
    tail = sum(math.comb(n, i) for i in range(k + 1)) / (2**n)
    return min(1.0, 2.0 * tail)


def bootstrap_seed_ci(deltas: list[float], seed: int = 0xE17E4A) -> list[float]:
    rng = random.Random(seed)
    means = []
    for _ in range(BOOTSTRAP_ITERS):
        sample = [deltas[rng.randrange(len(deltas))] for _ in deltas]
        means.append(sum(sample) / len(sample))
    means.sort()
    return [means[250], means[9750]]


def summarize_one(out_dir: Path, dataset: str, method: str) -> dict:
    reports = []
    for seed in SEEDS:
        path = out_dir / f"{dataset}_{method}_s{seed}.json"
        if not path.is_file():
            raise SystemExit(f"missing report: {path}")
        reports.append(json.loads(path.read_text(encoding="utf-8")))
    baseline = [int(r["baseline"]["test"]["wrong"]) for r in reports]
    final = [int(r["final"]["test"]["wrong"]) for r in reports]
    improvements = [b - f for b, f in zip(baseline, final)]
    fixed = [int(r["significance"]["test"]["fixed"]) for r in reports]
    regressed = [int(r["significance"]["test"]["regressed"]) for r in reports]
    mcnemar = [float(r["significance"]["test"]["mcnemar_exact_p"]) for r in reports]
    changed = [
        int((r.get("block") or r.get("lowrank") or {}).get("changed_trits", 0))
        for r in reports
    ]
    # lowrank.rs 的摘要没有 params 字段；按冻结配置补算：2 * 384 * 64 = 49,152。
    if method == "lowrank":
        params = [2 * 384 * 64] * len(reports)
    else:
        params = [
            int((r.get("block") or {}).get("params", 0))
            for r in reports
        ]
    elapsed = [float(r.get("elapsed_ms", 0.0)) for r in reports]
    seeds_json = []
    for seed, b, f, imp, fx, rg, p, ch in zip(
        SEEDS, baseline, final, improvements, fixed, regressed, mcnemar, changed
    ):
        seeds_json.append(
            {
                "seed": seed,
                "baseline_wrong": b,
                "final_wrong": f,
                "improvement": imp,
                "fixed": fx,
                "regressed": rg,
                "mcnemar_exact_p": p,
                "changed_trits": ch,
            }
        )
    return {
        "dataset": dataset,
        "method": method,
        "seeds": seeds_json,
        "pairs": int(reports[0]["baseline"]["test"]["pairs"]),
        "params": params[0],
        "baseline_wrong_mean": statistics.mean(baseline),
        "final_wrong_mean": statistics.mean(final),
        "final_wrong_sd": statistics.stdev(final),
        "improvement_mean": statistics.mean(improvements),
        "improvement_sd": statistics.stdev(improvements),
        "bootstrap_ci95_seed": bootstrap_seed_ci(improvements),
        "sign_test_p": sign_test_p(improvements),
        "improved_seeds": sum(x > 0 for x in improvements),
        "flat_seeds": sum(x == 0 for x in improvements),
        "regressed_seeds": sum(x < 0 for x in improvements),
        "fixed_total": sum(fixed),
        "regressed_total": sum(regressed),
        "changed_trits_mean": statistics.mean(changed),
        "elapsed_ms_mean": statistics.mean(elapsed),
    }


def summarize(out_dir: Path, datasets: list[str], methods: list[str]) -> None:
    summaries = {}
    for dataset in datasets:
        for method in methods:
            key = f"{dataset}/{method}"
            summaries[key] = summarize_one(out_dir, dataset, method)
    dest = out_dir / "summary.json"
    dest.write_text(json.dumps(summaries, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(summaries, ensure_ascii=False, indent=2))


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["export", "run", "summarize"])
    parser.add_argument("--data-dir", type=Path, default=Path("/home/user/trit-data/miniLM-sts"))
    parser.add_argument("--out-dir", type=Path, default=Path("/home/user/trit-data/miniLM-sts/exp_external_prereg"))
    parser.add_argument("--binary", type=Path, default=ROOT / "target/release/examples/sts_beam_loop")
    parser.add_argument("--datasets", default=",".join(DATASETS))
    parser.add_argument("--methods", default=",".join(METHODS))
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    datasets = [name for name in args.datasets.split(",") if name]
    methods = [name for name in args.methods.split(",") if name]
    for name in datasets:
        if name not in DATASETS:
            raise SystemExit(f"unknown dataset: {name}")
    for name in methods:
        if name not in METHODS:
            raise SystemExit(f"unknown method: {name}")
    if args.mode == "export":
        export(args.data_dir, datasets)
    elif args.mode == "run":
        run(args.data_dir, args.out_dir, args.binary, datasets, methods, SEEDS)
    else:
        summarize(args.out_dir, datasets, methods)


if __name__ == "__main__":
    main()