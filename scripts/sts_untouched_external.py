#!/usr/bin/env python3
"""未触碰外部 STS16 预注册评估与先验稳健阈值规则（§18）。

协议冻结于 `docs/research/WSP-REAL-STS-TASK-LOOP.md` 第 18 节；本脚本实现该协议：
对已冻结的三个模型（L6 / L12 mean pooling，BGE CLS pooling）导出 STS16 test
与官方 STS-B train 句向量，运行冻结的 block/lowrank 10-seed 实验，并评估五条
原规则与两条新增的 train-only 先验稳健规则（`platt_quantile` 与
`bootstrap_balanced`）。目标标签只用于最后读数，不参与任何阈值或先验估计。

用法：
  python3 scripts/sts_untouched_external.py export --data-dir /path/to/miniLM-sts
  python3 scripts/sts_untouched_external.py run --data-dir /path/to/miniLM-sts \
      --out-dir /path/to/exp_untouched_sts16 --binary target/release/examples/sts_beam_loop
  python3 scripts/sts_untouched_external.py summarize --out-dir /path/to/exp_untouched_sts16
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import math
import random
import statistics
import subprocess
import sys
from pathlib import Path

import numpy as np

from sts_external_prereg import METHODS, SEEDS, bootstrap_seed_ci, sign_test_p
from sts_prior_robust import (
    _calibration,
    _cosine,
    _em_prior_adapt,
    _fit_platt,
    _mean_optional,
    _metrics,
    _pick_grid_threshold,
    _sigmoid,
)

ROOT = Path(__file__).resolve().parents[1]
MODELS = {
    "l6": {
        "model": "sentence-transformers/all-MiniLM-L6-v2",
        "safetensors": "all-MiniLM-L6-v2.safetensors",
        "pooling": "mean",
        "exporter": "export_sts_embeddings.py",
    },
    "l12": {
        "model": "sentence-transformers/all-MiniLM-L12-v2",
        "safetensors": "all-MiniLM-L12-v2.safetensors",
        "pooling": "mean",
        "exporter": "export_sts_embeddings.py",
    },
    "bge": {
        "model": "BAAI/bge-small-en-v1.5",
        "safetensors": "bge-small-en-v1.5.safetensors",
        "pooling": "cls",
        "exporter": "export_sts_cls_embeddings.py",
    },
}
QUERY = "encoder.layer.0.attention.self.query.weight"
STS16 = ("mteb/sts16-sts", "test")
TRAIN = ("mteb/stsbenchmark-sts", "train")
GRID = tuple(round(0.20 + 0.01 * i, 2) for i in range(61))
BOOTSTRAP_ROUNDS = 200
BOOTSTRAP_SEED = 1401
RULES_EXT = (
    "fixed_0.5",
    "train_wrong",
    "train_balanced",
    "platt_train",
    "platt_em_prior",
    "platt_quantile",
    "bootstrap_balanced",
)


def _export_one(dest: Path, spec: dict, dataset: str, split: str) -> None:
    exporter = ROOT / "crates/trit-wspace/examples" / spec["exporter"]
    cmd = [
        sys.executable,
        str(exporter),
        "--out",
        str(dest),
        "--model",
        spec["model"],
        "--dataset",
        dataset,
        "--split",
        split,
        "--threshold",
        "4.0",
    ]
    subprocess.run(cmd, check=True)
    print(f"exported {dest}", flush=True)


def export(data_dir: Path, models: list[str]) -> None:
    out_dir = data_dir / "untouched_sts16"
    out_dir.mkdir(parents=True, exist_ok=True)
    for key in models:
        spec = MODELS[key]
        _export_one(out_dir / f"{key}_sts16_embeddings.json", spec, *STS16)
        train_path = out_dir / f"{key}_sts_train_embeddings.json"
        if not train_path.is_file():
            _export_one(train_path, spec, *TRAIN)


def _run_one(
    out_dir: Path, args: argparse.Namespace, model: str, method: str, seed: int
) -> str:
    out = out_dir / f"sts16_{model}_{method}_s{seed}.json"
    if out.is_file():
        return f"skip existing {out}"
    spec = MODELS[model]
    pairs = args.data_dir / "untouched_sts16" / f"{model}_sts16_embeddings.json"
    train = args.data_dir / "untouched_sts16" / f"{model}_sts_train_embeddings.json"
    safetensors = args.data_dir / spec["safetensors"]
    cmd = [
        str(args.binary),
        "--pairs",
        str(pairs),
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
    return f"ran sts16/{model}/{method}/seed={seed}: {out}"


def run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    jobs = [
        (model, method, seed)
        for model in args.models
        for method in args.methods
        for seed in SEEDS
    ]
    if args.workers <= 1:
        for model, method, seed in jobs:
            print(_run_one(args.out_dir, args, model, method, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [
            pool.submit(_run_one, args.out_dir, args, model, method, seed)
            for model, method, seed in jobs
        ]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def parse_score(text: str) -> tuple[int, int, int]:
    dot, na2, nb2 = text.split(",")
    return int(dot), int(na2), int(nb2)


def _threshold_bins(
    records: list[tuple[int, int, int]], grid: tuple[float, ...]
) -> np.ndarray:
    arr = np.asarray(records, dtype=np.int64)
    dot = arr[:, 0].astype(np.float64)
    na2 = arr[:, 1].astype(np.float64)
    nb2 = arr[:, 2].astype(np.float64)
    thresholds = np.asarray(grid, dtype=np.float64)
    left = dot[:, None] * dot[:, None]
    right = (thresholds[None, :] ** 2 * na2[:, None]) * nb2[:, None]
    pred = (dot[:, None] > 0) & (left >= right)
    return pred.sum(axis=1).astype(np.int64)


def _pick_bins(
    pos_bins: np.ndarray,
    neg_bins: np.ndarray,
    pos_total: int,
    neg_total: int,
    mode: str,
    grid: tuple[float, ...],
) -> float:
    pos_le = np.cumsum(pos_bins)[:-1]
    neg_gt = neg_total - np.cumsum(neg_bins)[:-1]
    if mode == "wrong":
        cost = neg_gt + pos_le
    else:
        cost = neg_gt * pos_total + pos_le * neg_total
    best = None
    best_threshold = grid[0]
    for index, threshold in enumerate(grid):
        key = (int(cost[index]), abs(threshold - 0.5), threshold)
        if best is None or key < best:
            best = key
            best_threshold = threshold
    return best_threshold


def _bootstrap_balanced_threshold(
    records: list[tuple[int, int, int]],
    labels: list[bool],
    rounds: int = BOOTSTRAP_ROUNDS,
    seed: int = BOOTSTRAP_SEED,
) -> float:
    bins = _threshold_bins(records, GRID)
    y = np.asarray(labels, dtype=bool)
    rng = np.random.default_rng(seed)
    n = len(labels)
    thresholds = []
    for _ in range(rounds):
        sample = rng.integers(0, n, size=n)
        sampled_bins = bins[sample]
        sampled_labels = y[sample]
        pos_bins = np.bincount(sampled_bins[sampled_labels], minlength=len(GRID) + 1)
        neg_bins = np.bincount(sampled_bins[~sampled_labels], minlength=len(GRID) + 1)
        pos_total = int(sampled_labels.sum())
        neg_total = n - pos_total
        thresholds.append(
            _pick_bins(pos_bins, neg_bins, pos_total, neg_total, "balanced", GRID)
        )
    return statistics.median(thresholds)


def _pred_exact(records: list[tuple[int, int, int]], threshold: float) -> list[bool]:
    threshold_sq = float(threshold) * float(threshold)
    return [
        dot > 0 and float(dot) * float(dot) >= threshold_sq * float(na2) * float(nb2)
        for dot, na2, nb2 in records
    ]


def _platt_quantile(
    target_scores: list[float],
    target_labels: list[bool],
    a: float,
    b: float,
    prior_train: float,
) -> dict:
    probs = [_sigmoid(a * score + b) for score in target_scores]
    ordered = sorted(probs, reverse=True)
    count = int(round(prior_train * len(ordered)))
    count = max(1, min(len(ordered), count))
    prob_threshold = ordered[count - 1]
    pred = [p >= prob_threshold for p in probs]
    item = _metrics(pred, target_labels)
    brier, ece = _calibration(probs, target_labels)
    cosine_threshold = None
    if a > 1e-12 and 0.0 < prob_threshold < 1.0:
        logit = math.log(prob_threshold / (1.0 - prob_threshold))
        cosine_threshold = (logit - b) / a
    item.update(
        {
            "threshold": cosine_threshold,
            "prob_threshold": prob_threshold,
            "brier": brier,
            "ece": ece,
            "estimated_prior": None,
        }
    )
    return item


def _evaluate_model(
    records: list[tuple[int, int, int]], labels: list[bool], base_count: int
) -> dict:
    train_records = records[base_count:]
    test_records = records[:base_count]
    train_labels = labels[base_count:]
    test_labels = labels[:base_count]
    train_scores = [_cosine(record) for record in train_records]
    test_scores = [_cosine(record) for record in test_records]
    prior_train = sum(train_labels) / len(train_labels)
    out: dict[str, dict] = {}
    for rule in ("fixed_0.5", "train_wrong", "train_balanced"):
        if rule == "fixed_0.5":
            threshold = 0.5
        else:
            mode = "wrong" if rule == "train_wrong" else "balanced"
            threshold = _pick_grid_threshold(train_records, train_labels, mode)
        pred = _pred_exact(test_records, threshold)
        item = _metrics(pred, test_labels)
        item.update(
            {
                "threshold": threshold,
                "brier": None,
                "ece": None,
                "estimated_prior": None,
            }
        )
        out[rule] = item
    a, b = _fit_platt(train_scores, train_labels)
    probs = [_sigmoid(a * score + b) for score in test_scores]
    pred = [p >= 0.5 for p in probs]
    brier, ece = _calibration(probs, test_labels)
    item = _metrics(pred, test_labels)
    item.update(
        {
            "threshold": (-b / a) if abs(a) > 1e-12 else None,
            "brier": brier,
            "ece": ece,
            "estimated_prior": None,
        }
    )
    out["platt_train"] = item
    prior_hat, posterior, threshold = _em_prior_adapt(
        test_scores, a, b, prior_train
    )
    pred = [p >= 0.5 for p in posterior]
    brier, ece = _calibration(posterior, test_labels)
    item = _metrics(pred, test_labels)
    item.update(
        {
            "threshold": threshold,
            "brier": brier,
            "ece": ece,
            "estimated_prior": prior_hat,
        }
    )
    out["platt_em_prior"] = item
    item = _platt_quantile(
        test_scores,
        test_labels,
        a,
        b,
        prior_train,
    )
    out["platt_quantile"] = item
    threshold = _bootstrap_balanced_threshold(train_records, train_labels)
    pred = _pred_exact(test_records, threshold)
    item = _metrics(pred, test_labels)
    item.update(
        {
            "threshold": threshold,
            "brier": None,
            "ece": None,
            "estimated_prior": None,
        }
    )
    out["bootstrap_balanced"] = item
    return out


def evaluate_report(report: dict) -> dict:
    sweep = report["threshold_sweep"]
    dump = sweep.get("pair_scores")
    if not dump:
        raise SystemExit("report missing threshold_sweep.pair_scores")
    labels = [bool(x) for x in dump["labels"]]
    base_count = int(dump["base_count"])
    baseline = [parse_score(text) for text in dump["baseline"]]
    final = [parse_score(text) for text in dump["final"]]
    return {
        "baseline": _evaluate_model(baseline, labels, base_count),
        "final": _evaluate_model(final, labels, base_count),
    }


def aggregate_extended(
    out_dir: Path, dataset: str, method: str, model_prefix: str
) -> dict:
    seed_evaluations = []
    for seed in SEEDS:
        path = out_dir / f"{dataset}_{model_prefix}_{method}_s{seed}.json"
        if not path.is_file():
            raise SystemExit(f"missing report: {path}")
        report = json.loads(path.read_text(encoding="utf-8"))
        evaluated = evaluate_report(report)
        seed_evaluations.append({"seed": seed, **evaluated})
    first_report = json.loads(
        (
            out_dir
            / f"{dataset}_{model_prefix}_{method}_s{SEEDS[0]}.json"
        ).read_text(encoding="utf-8")
    )
    labels = [
        bool(x)
        for x in first_report["threshold_sweep"]["pair_scores"]["labels"]
    ]
    base_count = int(
        first_report["threshold_sweep"]["pair_scores"]["base_count"]
    )
    train_labels = labels[base_count:]
    test_labels = labels[:base_count]
    rules: dict[str, dict] = {}
    for rule in RULES_EXT:
        base_items = [entry["baseline"][rule] for entry in seed_evaluations]
        final_items = [entry["final"][rule] for entry in seed_evaluations]
        base_wrong = [item["wrong"] for item in base_items]
        final_wrong = [item["wrong"] for item in final_items]
        improvements = [b - f for b, f in zip(base_wrong, final_wrong)]
        rules[rule] = {
            "baseline_wrong_mean": statistics.mean(base_wrong),
            "final_wrong_mean": statistics.mean(final_wrong),
            "improvement_mean": statistics.mean(improvements),
            "improvement_ci95": bootstrap_seed_ci(improvements),
            "sign_test_p": sign_test_p(improvements),
            "improved_seeds": sum(x > 0 for x in improvements),
            "flat_seeds": sum(x == 0 for x in improvements),
            "regressed_seeds": sum(x < 0 for x in improvements),
            "baseline_balanced_accuracy_mean": statistics.mean(
                item["balanced_accuracy"] for item in base_items
            ),
            "final_balanced_accuracy_mean": statistics.mean(
                item["balanced_accuracy"] for item in final_items
            ),
            "baseline_positive_rate_mean": statistics.mean(
                item["positive_rate"] for item in base_items
            ),
            "final_positive_rate_mean": statistics.mean(
                item["positive_rate"] for item in final_items
            ),
            "baseline_ece_mean": _mean_optional(
                [item["ece"] for item in base_items]
            ),
            "final_ece_mean": _mean_optional(
                [item["ece"] for item in final_items]
            ),
            "baseline_brier_mean": _mean_optional(
                [item["brier"] for item in base_items]
            ),
            "final_brier_mean": _mean_optional(
                [item["brier"] for item in final_items]
            ),
            "baseline_threshold_mean": _mean_optional(
                [item["threshold"] for item in base_items]
            ),
            "final_threshold_mean": _mean_optional(
                [item["threshold"] for item in final_items]
            ),
            "baseline_estimated_prior_mean": _mean_optional(
                [item["estimated_prior"] for item in base_items]
            ),
            "final_estimated_prior_mean": _mean_optional(
                [item["estimated_prior"] for item in final_items]
            ),
        }
    return {
        "pairs": base_count,
        "train_pairs": len(train_labels),
        "positive_test": sum(test_labels),
        "positive_train": sum(train_labels),
        "rules": rules,
        "seed_evaluations": seed_evaluations,
    }


def summarize(out_dir: Path, models: list[str], methods: list[str]) -> None:
    summary: dict[str, object] = {
        "protocol": {
            "dataset": "mteb/sts16-sts:test",
            "grid": list(GRID),
            "seeds": list(SEEDS),
            "rules": list(RULES_EXT),
            "models": {key: MODELS[key] for key in models},
            "bootstrap_rounds": BOOTSTRAP_ROUNDS,
            "bootstrap_seed": BOOTSTRAP_SEED,
        },
        "models": {},
    }
    models_out: dict[str, object] = {}
    for model in models:
        models_out[model] = {}
        for method in methods:
            data = aggregate_extended(out_dir, "sts16", method, model_prefix=model)
            models_out[model][method] = data
            print(f"== sts16/{model}/{method} pairs={data['pairs']} pos_test={data['positive_test']} ==")
            for rule in RULES_EXT:
                item = data["rules"][rule]
                print(
                    f"  {rule:19s} baseline={item['baseline_wrong_mean']:.1f} "
                    f"final={item['final_wrong_mean']:.1f} "
                    f"delta={item['improvement_mean']:+.1f} "
                    f"wins={item['improved_seeds']}/10 "
                    f"base_bal={item['baseline_balanced_accuracy_mean']:.4f} "
                    f"final_bal={item['final_balanced_accuracy_mean']:.4f} "
                    f"pos={item['baseline_positive_rate_mean']:.3f}"
                    f"->{item['final_positive_rate_mean']:.3f}"
                )
    summary["models"] = models_out
    dest = out_dir / "summary.json"
    dest.write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["export", "run", "summarize"])
    parser.add_argument(
        "--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts"
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_untouched_sts16",
    )
    parser.add_argument(
        "--binary",
        type=Path,
        default=ROOT / "target/release/examples/sts_beam_loop",
    )
    parser.add_argument("--models", default=",".join(MODELS))
    parser.add_argument("--methods", default=",".join(METHODS))
    parser.add_argument("--workers", type=int, default=1)
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    args.models = [name for name in args.models.split(",") if name]
    args.methods = [name for name in args.methods.split(",") if name]
    for name in args.models:
        if name not in MODELS:
            raise SystemExit(f"unknown model: {name}")
    for name in args.methods:
        if name not in METHODS:
            raise SystemExit(f"unknown method: {name}")
    if args.mode == "export":
        export(args.data_dir, args.models)
    elif args.mode == "run":
        run(args)
    else:
        summarize(args.out_dir, args.models, args.methods)


if __name__ == "__main__":
    main()