#!/usr/bin/env python3
"""BGE-small-en-v1.5 同模型 mean vs CLS pooling 消融（§20）。

协议冻结于 `docs/research/WSP-REAL-STS-TASK-LOOP.md` 第 20 节。复用既有
`export_sts_embeddings.py`（mean pooling + L2 normalize）重新导出 STS14/STS15
test 与官方 STS-B train 的 BGE 嵌入，运行与 §17 完全相同的 40 个 block/lowrank
run；汇总时与 §17 已冻结的 CLS summary 按 seed 配对比较。

用法：
  python3 scripts/sts_pooling_ablation.py export --data-dir /path/to/miniLM-sts
  python3 scripts/sts_pooling_ablation.py run --data-dir /path/to/miniLM-sts \
      --out-dir /path/to/exp_cross_family_bge_mean --binary target/release/examples/sts_beam_loop
  python3 scripts/sts_pooling_ablation.py summarize --out-dir /path/to/exp_cross_family_bge_mean
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import statistics
import subprocess
import sys
from pathlib import Path

from sts_external_prereg import METHODS, SEEDS, bootstrap_seed_ci
from sts_prior_robust import GRID, RULES, aggregate

ROOT = Path(__file__).resolve().parents[1]
EXPORTER = ROOT / "crates/trit-wspace/examples/export_sts_embeddings.py"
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
    out_dir = data_dir / "cross_family_bge_mean"
    out_dir.mkdir(parents=True, exist_ok=True)
    for name in datasets:
        dataset, split, _ = DATASETS[name]
        _export_one(out_dir / f"{name}_embeddings.json", dataset, split)
    train_path = out_dir / "sts_train_embeddings.json"
    if not train_path.is_file():
        _export_one(train_path, *TRAIN)


def _run_one(
    out_dir: Path, args: argparse.Namespace, dataset: str, method: str, seed: int
) -> str:
    out = out_dir / f"{dataset}_{method}_s{seed}.json"
    if out.is_file():
        return f"skip existing {out}"
    external = args.data_dir / "cross_family_bge_mean" / f"{dataset}_embeddings.json"
    train = args.data_dir / "cross_family_bge_mean" / "sts_train_embeddings.json"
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
        raise SystemExit(
            f"missing backbone safetensors: {args.data_dir / SAFETENSORS_NAME}"
        )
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


def _seed_improvements(group: dict, rule: str) -> dict[int, int]:
    out: dict[int, int] = {}
    for entry in group["seed_evaluations"]:
        baseline = entry["baseline"][rule]["wrong"]
        final = entry["final"][rule]["wrong"]
        out[int(entry["seed"])] = int(baseline - final)
    return out


def exact_sign_flip_p(diffs: list[int | float]) -> float:
    values = [float(value) for value in diffs]
    observed = abs(sum(values))
    if not values:
        return 1.0
    count = 0
    for mask in range(1 << len(values)):
        total = 0.0
        for index, value in enumerate(values):
            total += value if (mask >> index) & 1 else -value
        if abs(total) >= observed - 1e-9:
            count += 1
    return count / (1 << len(values))


def _adjust(p_values: list[float]) -> tuple[list[float], list[float]]:
    n = len(p_values)
    order = sorted(range(n), key=lambda i: p_values[i])
    holm = [1.0] * n
    running = 0.0
    for rank, index in enumerate(order):
        value = min(1.0, (n - rank) * p_values[index])
        running = max(running, value)
        holm[index] = running
    bh = [1.0] * n
    running = 1.0
    for rank in range(n - 1, -1, -1):
        index = order[rank]
        value = min(1.0, n * p_values[index] / (rank + 1))
        running = min(running, value)
        bh[index] = running
    return holm, bh


def summarize(
    out_dir: Path, cls_summary_path: Path, datasets: list[str], methods: list[str]
) -> None:
    cls_summary = json.loads(cls_summary_path.read_text(encoding="utf-8"))
    summary: dict[str, object] = {
        "protocol": {
            "model": MODEL,
            "mean_exporter": str(EXPORTER.relative_to(ROOT)),
            "pooling": {"mean": "attention-mask weighted mean + L2", "cls": "official CLS + L2"},
            "query": QUERY,
            "grid": list(GRID),
            "seeds": list(SEEDS),
            "rules": list(RULES),
            "cls_summary": str(cls_summary_path),
        },
        "datasets": {},
    }
    fixed_items = []
    for dataset in datasets:
        summary["datasets"][dataset] = {}
        for method in methods:
            mean_group = aggregate(out_dir, dataset, method)
            cls_group = cls_summary["datasets"][dataset][method]
            comparison = {}
            for rule in RULES:
                cls_deltas = _seed_improvements(cls_group, rule)
                mean_deltas = _seed_improvements(mean_group, rule)
                seeds = [seed for seed in SEEDS if seed in cls_deltas and seed in mean_deltas]
                diffs = [cls_deltas[seed] - mean_deltas[seed] for seed in seeds]
                comparison[rule] = {
                    "cls_improvement_mean": statistics.mean(cls_deltas[s] for s in seeds),
                    "mean_improvement_mean": statistics.mean(mean_deltas[s] for s in seeds),
                    "diff_cls_minus_mean_mean": statistics.mean(diffs),
                    "diff_ci95": bootstrap_seed_ci(diffs),
                    "diff_positive_seeds": sum(x > 0 for x in diffs),
                    "diff_negative_seeds": sum(x < 0 for x in diffs),
                    "diff_zero_seeds": sum(x == 0 for x in diffs),
                    "paired_sign_flip_p": exact_sign_flip_p(diffs),
                    "seed_diffs": diffs,
                }
                if rule == "fixed_0.5":
                    fixed_items.append((dataset, method, diffs))
            summary["datasets"][dataset][method] = {
                "cls": cls_group,
                "mean": mean_group,
                "comparison": comparison,
            }
            fixed = comparison["fixed_0.5"]
            print(
                f"== {dataset}/{method} fixed_0.5 cls={cls_group['rules']['fixed_0.5']['improvement_mean']:+.1f} "
                f"mean={mean_group['rules']['fixed_0.5']['improvement_mean']:+.1f} "
                f"diff={fixed['diff_cls_minus_mean_mean']:+.1f} "
                f"p={fixed['paired_sign_flip_p']:.4f} "
                f"bal cls {cls_group['rules']['fixed_0.5']['final_balanced_accuracy_mean']:.4f} "
                f"vs mean {mean_group['rules']['fixed_0.5']['final_balanced_accuracy_mean']:.4f}"
            )
    fixed_p = [item[2] for item in fixed_items]
    # 用 paired_sign_flip_p 做 Holm/BH：先重新计算与上面一致的 p 值。
    p_values = []
    for dataset, method, diffs in fixed_items:
        p_values.append(exact_sign_flip_p(diffs))
    holm, bh = _adjust(p_values)
    summary["fixed_0_5_fwer"] = {
        "labels": [f"{d}/{m}" for d, m, _ in fixed_items],
        "p": p_values,
        "holm": holm,
        "bh": bh,
    }
    dest = out_dir / "summary.json"
    dest.write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print("fixed_0.5 FWER:", list(zip(summary["fixed_0_5_fwer"]["labels"], [round(x, 4) for x in p_values], [round(x, 4) for x in holm], [round(x, 4) for x in bh])))


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["export", "run", "summarize"])
    parser.add_argument(
        "--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts"
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_cross_family_bge_mean",
    )
    parser.add_argument(
        "--cls-summary",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_cross_family_bge/summary.json",
    )
    parser.add_argument(
        "--binary",
        type=Path,
        default=ROOT / "target/release/examples/sts_beam_loop",
    )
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
        summarize(args.out_dir, args.cls_summary, args.datasets, args.methods)


if __name__ == "__main__":
    main()