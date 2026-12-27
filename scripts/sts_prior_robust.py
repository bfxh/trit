#!/usr/bin/env python3
"""未触碰 STS14/STS15 上的先验稳健阈值校准评估（§15 探索性协议）。

对冻结的 block/lowrank 结构编辑 run，读取 threshold_sweep.pair_scores 中的
精确 int 分数 (dot, na2, nb2)，比较五条只用 train 或目标未标注分数的阈值规则：

  fixed_0.5, train_wrong, train_balanced, platt_train, platt_em_prior

其中 platt_em_prior 使用 Saerens–Latinne–Decaestecker EM 在目标未标注分数上
估计先验并调整后验；不读取目标标签。报告每条规则的 test wrong / balanced
accuracy、Platt 概率的 Brier/ECE，以及 final 相对 baseline 的配对统计。

用法：
  python3 scripts/sts_prior_robust.py export --data-dir /path/to/miniLM-sts
  python3 scripts/sts_prior_robust.py run --data-dir /path/to/miniLM-sts \
      --out-dir /path/to/exp_prior_robust --binary target/release/examples/sts_beam_loop
  python3 scripts/sts_prior_robust.py summarize --out-dir /path/to/exp_prior_robust
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import math
import statistics
import subprocess
import sys
from pathlib import Path

from sts_external_prereg import METHODS, SEEDS, bootstrap_seed_ci, sign_test_p

ROOT = Path(__file__).resolve().parents[1]
EXPORTER = ROOT / "crates/trit-wspace/examples/export_sts_embeddings.py"
MODEL = "sentence-transformers/all-MiniLM-L6-v2"
DATASETS = {
    "sts14": ("mteb/sts14-sts", "test", "primary"),
    "sts15": ("mteb/sts15-sts", "test", "replication"),
}
RULES = ("fixed_0.5", "train_wrong", "train_balanced", "platt_train", "platt_em_prior")
GRID = tuple(round(0.20 + 0.01 * i, 2) for i in range(61))


def export(data_dir: Path, datasets: list[str]) -> None:
    out_dir = data_dir / "prior_robust"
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


def _run_one(out_dir: Path, args: argparse.Namespace, dataset: str, method: str, seed: int) -> str:
    out = out_dir / f"{dataset}_{method}_s{seed}.json"
    if out.is_file():
        return f"skip existing {out}"
    external = args.data_dir / "prior_robust" / f"{dataset}_embeddings.json"
    train = args.data_dir / "sts_train_embeddings.json"
    safetensors = args.data_dir / "all-MiniLM-L6-v2.safetensors"
    cmd = [
        str(args.binary),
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


def parse_score(text: str) -> tuple[int, int, int]:
    dot, na2, nb2 = text.split(",")
    return int(dot), int(na2), int(nb2)


def _cosine(record: tuple[int, int, int]) -> float:
    dot, na2, nb2 = record
    denom = math.sqrt(float(na2) * float(nb2))
    return float(dot) / denom if denom > 0 else 0.0


def _pred_exact(records: list[tuple[int, int, int]], threshold: float) -> list[bool]:
    threshold_sq = float(threshold) * float(threshold)
    return [
        dot > 0 and float(dot) * float(dot) >= threshold_sq * float(na2) * float(nb2)
        for dot, na2, nb2 in records
    ]


def _sigmoid(value: float) -> float:
    if value >= 0:
        return 1.0 / (1.0 + math.exp(-value))
    exp_value = math.exp(value)
    return exp_value / (1.0 + exp_value)


def _fit_platt(scores: list[float], labels: list[bool]) -> tuple[float, float]:
    """Unregularized 1D logistic MLE; returns (a, b) with p = sigmoid(a*s + b)."""
    a, b = 4.0, -2.0
    for _ in range(100):
        g0 = g1 = h00 = h01 = h11 = 0.0
        for score, label in zip(scores, labels):
            p = _sigmoid(a * score + b)
            residual = p - (1.0 if label else 0.0)
            weight = p * (1.0 - p)
            g0 += residual * score
            g1 += residual
            h00 += weight * score * score
            h01 += weight * score
            h11 += weight
        h00 += 1e-9
        h11 += 1e-9
        det = h00 * h11 - h01 * h01
        if abs(det) < 1e-12:
            break
        da = (h11 * g0 - h01 * g1) / det
        db = (-h01 * g0 + h00 * g1) / det
        da = max(-5.0, min(5.0, da))
        db = max(-5.0, min(5.0, db))
        a -= da
        b -= db
        if abs(da) + abs(db) < 1e-10:
            break
    return a, b


def _em_prior_adapt(
    scores: list[float], a: float, b: float, prior_train: float
) -> tuple[float, list[float], float | None]:
    """Saerens EM on unlabeled target scores; returns (prior_hat, posteriors, threshold)."""
    p0 = [min(1.0 - 1e-12, max(1e-12, _sigmoid(a * score + b))) for score in scores]
    prior = prior_train
    for _ in range(1000):
        pos_factor = prior / prior_train
        neg_factor = (1.0 - prior) / (1.0 - prior_train)
        posterior = [
            pos_factor * p / (pos_factor * p + neg_factor * (1.0 - p)) for p in p0
        ]
        new_prior = sum(posterior) / len(posterior)
        new_prior = min(1.0 - 1e-9, max(1e-9, new_prior))
        if abs(new_prior - prior) < 1e-10:
            prior = new_prior
            break
        prior = new_prior
    pos_factor = prior / prior_train
    neg_factor = (1.0 - prior) / (1.0 - prior_train)
    posterior = [pos_factor * p / (pos_factor * p + neg_factor * (1.0 - p)) for p in p0]
    threshold = None
    if abs(a) > 1e-12:
        target_logit = math.log(((1.0 - prior) * prior_train) / (prior * (1.0 - prior_train)))
        threshold = (target_logit - b) / a
    return prior, posterior, threshold


def _metrics(pred: list[bool], labels: list[bool]) -> dict:
    tp = sum(1 for p, y in zip(pred, labels) if p and y)
    fp = sum(1 for p, y in zip(pred, labels) if p and not y)
    fn = sum(1 for p, y in zip(pred, labels) if not p and y)
    tn = sum(1 for p, y in zip(pred, labels) if not p and not y)
    total = tp + fp + fn + tn
    pos = tp + fn
    neg = tn + fp
    balanced = 0.0
    if pos:
        balanced += 0.5 * tp / pos
    if neg:
        balanced += 0.5 * tn / neg
    return {
        "wrong": fp + fn,
        "accuracy": (tp + tn) / total if total else 0.0,
        "balanced_accuracy": balanced,
        "positive_rate": (tp + fp) / total if total else 0.0,
    }


def _calibration(probs: list[float], labels: list[bool], bins: int = 10) -> tuple[float, float]:
    total = len(probs)
    brier = sum((p - (1.0 if y else 0.0)) ** 2 for p, y in zip(probs, labels)) / total
    buckets: list[list[tuple[float, bool]]] = [[] for _ in range(bins)]
    for p, y in zip(probs, labels):
        index = min(bins - 1, max(0, int(p * bins)))
        buckets[index].append((p, y))
    ece = 0.0
    for bucket in buckets:
        if not bucket:
            continue
        mean_p = sum(p for p, _ in bucket) / len(bucket)
        mean_y = sum(1 for _, y in bucket if y) / len(bucket)
        ece += len(bucket) / total * abs(mean_y - mean_p)
    return brier, ece


def _pick_grid_threshold(
    records: list[tuple[int, int, int]], labels: list[bool], mode: str
) -> float:
    pos = sum(labels)
    neg = len(labels) - pos
    best_key = None
    best_threshold = GRID[0]
    for threshold in GRID:
        pred = _pred_exact(records, threshold)
        fp = sum(1 for p, y in zip(pred, labels) if p and not y)
        fn = sum(1 for p, y in zip(pred, labels) if not p and y)
        if mode == "wrong":
            metric = fp + fn
        else:
            metric = fp * pos + fn * neg
        key = (metric, abs(threshold - 0.5), threshold)
        if best_key is None or key < best_key:
            best_key = key
            best_threshold = threshold
    return best_threshold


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
        item.update({"threshold": threshold, "brier": None, "ece": None, "estimated_prior": None})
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
    prior_hat, posterior, threshold = _em_prior_adapt(test_scores, a, b, prior_train)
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


def _mean_optional(values: list[float | None]) -> float | None:
    present = [value for value in values if value is not None]
    return statistics.mean(present) if present else None


def aggregate(out_dir: Path, dataset: str, method: str) -> dict:
    seed_evaluations = []
    for seed in SEEDS:
        path = out_dir / f"{dataset}_{method}_s{seed}.json"
        if not path.is_file():
            raise SystemExit(f"missing report: {path}")
        report = json.loads(path.read_text(encoding="utf-8"))
        evaluated = evaluate_report(report)
        seed_evaluations.append({"seed": seed, **evaluated})
    first_report = json.loads(
        (out_dir / f"{dataset}_{method}_s{SEEDS[0]}.json").read_text(encoding="utf-8")
    )
    labels = [bool(x) for x in first_report["threshold_sweep"]["pair_scores"]["labels"]]
    base_count = int(first_report["threshold_sweep"]["pair_scores"]["base_count"])
    train_labels = labels[base_count:]
    test_labels = labels[:base_count]
    rules: dict[str, dict] = {}
    for rule in RULES:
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
            "baseline_ece_mean": _mean_optional([item["ece"] for item in base_items]),
            "final_ece_mean": _mean_optional([item["ece"] for item in final_items]),
            "baseline_brier_mean": _mean_optional([item["brier"] for item in base_items]),
            "final_brier_mean": _mean_optional([item["brier"] for item in final_items]),
            "baseline_threshold_mean": _mean_optional([item["threshold"] for item in base_items]),
            "final_threshold_mean": _mean_optional([item["threshold"] for item in final_items]),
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


def summarize(out_dir: Path, datasets: list[str], methods: list[str]) -> None:
    summary: dict[str, dict] = {"protocol": {"grid": list(GRID), "seeds": list(SEEDS), "rules": list(RULES)}, "datasets": {}}
    for dataset in datasets:
        summary["datasets"][dataset] = {}
        for method in methods:
            summary["datasets"][dataset][method] = aggregate(out_dir, dataset, method)
    dest = out_dir / "summary.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for dataset in datasets:
        for method in methods:
            data = summary["datasets"][dataset][method]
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
    parser.add_argument("--out-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts/exp_prior_robust")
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