#!/usr/bin/env python3
"""跨模型家族复验：BAAI/bge-small-en-v1.5（CLS pooling）在 STS14/STS15 上的冻结评估（§17）。

协议冻结于 `docs/research/WSP-REAL-STS-TASK-LOOP.md` 第 17.1 节；本脚本只实现
该协议：先用官方 CLS pooling 导出 STS14/STS15 test 与官方 STS-B train 的句向量，
再运行冻结的 block/lowrank 结构编辑，最后复用 `sts_prior_robust.py` 的五条阈值
规则汇总。

用法：
  python3 scripts/sts_cross_family.py export --data-dir /path/to/miniLM-sts
  python3 scripts/sts_cross_family.py run --data-dir /path/to/miniLM-sts \
      --out-dir /path/to/exp_cross_family_bge --binary target/release/examples/sts_beam_loop
  python3 scripts/sts_cross_family.py summarize --out-dir /path/to/exp_cross_family_bge
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import subprocess
import sys
from pathlib import Path

from sts_external_prereg import METHODS, SEEDS
from sts_prior_robust import GRID, RULES, aggregate

ROOT = Path(__file__).resolve().parents[1]
EXPORTER = ROOT / "crates/trit-wspace/examples/export_sts_cls_embeddings.py"
MODEL = "BAAI/bge-small-en-v1.5"
SAFETENSORS_NAME = "bge-small-en-v1.5.safetensors"
QUERY = "encoder.layer.0.attention.self.query.weight"
DATASETS = {
    "sts14": ("mteb/sts14-sts", "test", "primary"),
    "sts15": ("mteb/sts15-sts", "test", "replication"),
}
TRAIN = ("mteb/stsbenchmark-sts", "train")


def _export_one(dest: Path, dataset: str, split: str) -> None:
    cmd = [
        sys.executable,
        str(EXPORTER),
        "--out",
        str(dest),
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
    print(f"exported {dest}", flush=True)


def export(data_dir: Path, datasets: list[str]) -> None:
    out_dir = data_dir / "cross_family_bge"
    out_dir.mkdir(parents=True, exist_ok=True)
    for name in datasets:
        dataset, split, _ = DATASETS[name]
        _export_one(out_dir / f"{name}_embeddings.json", dataset, split)
    train_path = out_dir / "sts_train_embeddings.json"
    if not train_path.is_file():
        _export_one(train_path, *TRAIN)


def _run_one(out_dir: Path, args: argparse.Namespace, dataset: str, method: str, seed: int) -> str:
    out = out_dir / f"{dataset}_{method}_s{seed}.json"
    if out.is_file():
        return f"skip existing {out}"
    external = args.data_dir / "cross_family_bge" / f"{dataset}_embeddings.json"
    train = args.data_dir / "cross_family_bge" / "sts_train_embeddings.json"
    safetensors = args.data_dir / SAFETENSORS_NAME
    cmd = [
        str(args.binary),
        "--pairs",
        str(external),
        "--safetensors",
        str(safetensors),
        "--query",
        QUERY,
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
        "--eval-thresholds",
        ",".join(f"{x:.2f}" for x in GRID),
        "--out",
        str(out),
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    return f"ran {dataset}/{method}/seed={seed}: {out}"


def run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    if not (args.data_dir / SAFETENSORS_NAME).is_file():
        raise SystemExit(f"missing backbone safetensors: {args.data_dir / SAFETENSORS_NAME}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    jobs = [
        (dataset, method, seed)
        for dataset in args.datasets
        for method in args.methods
        for seed in SEEDS
    ]
    if args.workers <= 1:
        for dataset, method, seed in jobs:
            print(_run_one(args.out_dir, args, dataset, method, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [
            pool.submit(_run_one, args.out_dir, args, dataset, method, seed)
            for dataset, method, seed in jobs
        ]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def summarize(out_dir: Path, datasets: list[str], methods: list[str]) -> None:
    summary: dict[str, object] = {
        "protocol": {
            "model": MODEL,
            "pooling": "cls",
            "query": QUERY,
            "grid": list(GRID),
            "seeds": list(SEEDS),
            "rules": list(RULES),
        },
        "datasets": {},
    }
    datasets_out: dict[str, object] = {}
    for dataset in datasets:
        datasets_out[dataset] = {}
        for method in methods:
            datasets_out[dataset][method] = aggregate(out_dir, dataset, method)
    summary["datasets"] = datasets_out
    dest = out_dir / "summary.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for dataset in datasets:
        for method in methods:
            data = datasets_out[dataset][method]
            print(f"== {dataset}/{method} pairs={data['pairs']} pos_test={data['positive_test']} ==")
            for rule in RULES:
                item = data["rules"][rule]
                print(
                    f"  {rule:15s} baseline={item['baseline_wrong_mean']:.1f} "
                    f"final={item['final_wrong_mean']:.1f} "
                    f"delta={item['improvement_mean']:+.1f} "
                    f"wins={item['improved_seeds']}/10 "
                    f"base_bal={item['baseline_balanced_accuracy_mean']:.4f} "
                    f"final_bal={item['final_balanced_accuracy_mean']:.4f}"
                )


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["export", "run", "summarize"])
    parser.add_argument("--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_cross_family_bge",
    )
    parser.add_argument("--binary", type=Path, default=ROOT / "target/release/examples/sts_beam_loop")
    parser.add_argument("--datasets", default=",".join(DATASETS))
    parser.add_argument("--methods", default=",".join(METHODS))
    parser.add_argument("--workers", type=int, default=1)
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    args.datasets = [name for name in args.datasets.split(",") if name]
    args.methods = [name for name in args.methods.split(",") if name]
    for name in args.datasets:
        if name not in DATASETS:
            raise SystemExit(f"unknown dataset: {name}")
    for name in args.methods:
        if name not in METHODS:
            raise SystemExit(f"unknown method: {name}")
    if args.mode == "export":
        export(args.data_dir, args.datasets)
    elif args.mode == "run":
        run(args)
    else:
        summarize(args.out_dir, args.datasets, args.methods)


if __name__ == "__main__":
    main()