#!/usr/bin/env python3
"""STS-B train 上的嵌套交叉验证阈值校准审计（探索性）。

外层 5 折、内层 3 折、3 个固定 seed。外层/内层都只使用官方 STS-B train
（5,749 对）并按标签分层；每个外折先在内折上重训块/低秩模型，用内折验证
wrong 选阈值，再在完整 outer-train 上重训并在 outer-val 上评估，阈值选择
与模型拟合都不接触 outer-val。baseline 与 final 的阈值分别按各自内折验证
wrong 选择。阈值网格固定为 0.20–0.80、步长 0.01。

用法：
  python3 scripts/sts_nested_cv.py run --data-dir /path/to/miniLM-sts \
      --out-dir /path/to/exp_nested_cv --binary target/release/examples/sts_beam_loop
  python3 scripts/sts_nested_cv.py summarize --out-dir /path/to/exp_nested_cv
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import random
import statistics
import subprocess
from pathlib import Path

from sts_external_prereg import METHODS

SEEDS = (7, 11, 23)
OUTER_FOLDS = 5
INNER_FOLDS = 3
SPLIT_SEED = 20261228
GRID = tuple(round(0.20 + 0.01 * i, 2) for i in range(61))


def make_folds(data_dir: Path, out_dir: Path) -> list[dict]:
    payload = json.loads((data_dir / "sts_train_embeddings.json").read_text(encoding="utf-8"))
    items = payload["pairs"]
    by_label: dict[str, list[int]] = {"positive": [], "negative": []}
    for index, item in enumerate(items):
        by_label[item["label"]].append(index)
    outer: list[list[int]] = [[] for _ in range(OUTER_FOLDS)]
    for label, indices in by_label.items():
        order = list(indices)
        random.Random(SPLIT_SEED).shuffle(order)
        for pos, index in enumerate(order):
            outer[pos % OUTER_FOLDS].append(index)
    outer_sets = [set(fold) for fold in outer]
    folds_dir = out_dir / "folds"
    folds_dir.mkdir(parents=True, exist_ok=True)

    def write_pairs(path: Path, indices: list[int]) -> None:
        if path.is_file():
            return
        pairs = [
            {"a": items[i]["a"], "b": items[i]["b"], "label": items[i]["label"]}
            for i in indices
        ]
        path.write_text(json.dumps({"pairs": pairs}, separators=(",", ":")), encoding="utf-8")

    meta = []
    for fold in range(OUTER_FOLDS):
        train = sorted(i for i in range(len(items)) if i not in outer_sets[fold])
        val = sorted(outer[fold])
        write_pairs(folds_dir / f"outer{fold}_train.json", train)
        write_pairs(folds_dir / f"outer{fold}_val.json", val)
        inner_buckets: list[list[int]] = [[] for _ in range(INNER_FOLDS)]
        for label in ("positive", "negative"):
            group = [i for i in train if items[i]["label"] == label]
            random.Random(SPLIT_SEED + 1000 + fold).shuffle(group)
            for pos, index in enumerate(group):
                inner_buckets[pos % INNER_FOLDS].append(index)
        inner_val_sets = [set(bucket) for bucket in inner_buckets]
        for inner in range(INNER_FOLDS):
            inner_train = sorted(i for i in train if i not in inner_val_sets[inner])
            inner_val = sorted(inner_buckets[inner])
            write_pairs(folds_dir / f"outer{fold}_inner{inner}_train.json", inner_train)
            write_pairs(folds_dir / f"outer{fold}_inner{inner}_val.json", inner_val)
        meta.append(
            {
                "outer": fold,
                "outer_train": len(train),
                "outer_val": len(val),
                "inner_train": sorted(len(train) - len(inner_buckets[g]) for g in range(INNER_FOLDS)),
                "inner_val": sorted(len(bucket) for bucket in inner_buckets),
            }
        )
    (out_dir / "folds_meta.json").write_text(
        json.dumps(
            {
                "split_seed": SPLIT_SEED,
                "outer_folds": OUTER_FOLDS,
                "inner_folds": INNER_FOLDS,
                "folds": meta,
            },
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )
    return meta


def _run_cmd(
    args: argparse.Namespace,
    train_path: Path,
    val_path: Path,
    out_path: Path,
    method: str,
    seed: int,
) -> str:
    if out_path.is_file():
        return f"skip existing {out_path}"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        str(args.binary),
        "--pairs",
        str(val_path),
        "--safetensors",
        str(args.data_dir / "all-MiniLM-L6-v2.safetensors"),
        "--extra-train-pairs",
        str(train_path),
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
        str(out_path),
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    return f"ran {out_path}"


def run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    make_folds(args.data_dir, args.out_dir)
    folds_dir = args.out_dir / "folds"
    jobs = []
    for method in METHODS:
        for seed in SEEDS:
            for fold in range(OUTER_FOLDS):
                base = args.out_dir / "runs" / method / f"s{seed}" / f"outer{fold}"
                jobs.append(
                    (
                        folds_dir / f"outer{fold}_train.json",
                        folds_dir / f"outer{fold}_val.json",
                        base / "outer.json",
                        method,
                        seed,
                    )
                )
                for inner in range(INNER_FOLDS):
                    jobs.append(
                        (
                            folds_dir / f"outer{fold}_inner{inner}_train.json",
                            folds_dir / f"outer{fold}_inner{inner}_val.json",
                            base / f"inner{inner}.json",
                            method,
                            seed,
                        )
                    )
    if args.workers <= 1:
        for job in jobs:
            print(_run_cmd(args, *job), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [pool.submit(_run_cmd, args, *job) for job in jobs]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def _rows_by_threshold(rows: list[dict]) -> dict[int, dict]:
    mapped: dict[int, dict] = {}
    for row in rows:
        value = float(row["threshold"])
        index = min(range(len(GRID)), key=lambda i: abs(GRID[i] - value))
        if abs(GRID[index] - value) > 1e-4:
            raise SystemExit(f"threshold {value} not on fixed grid")
        mapped[index] = row
    if len(mapped) != len(GRID):
        raise SystemExit(f"expected {len(GRID)} thresholds, got {len(mapped)}")
    return mapped


def _select_threshold(inner_reports: list[dict], side: str) -> tuple[float, int]:
    total_wrong = [0] * len(GRID)
    for report in inner_reports:
        rows = _rows_by_threshold(report["threshold_sweep"]["rows"])
        for index in range(len(GRID)):
            total_wrong[index] += int(rows[index][side]["test_wrong"])
    best = min(
        range(len(GRID)),
        key=lambda i: (total_wrong[i], abs(GRID[i] - 0.5), GRID[i]),
    )
    return GRID[best], total_wrong[best]


def _row_at(report: dict, threshold: float) -> dict:
    rows = _rows_by_threshold(report["threshold_sweep"]["rows"])
    index = min(range(len(GRID)), key=lambda i: abs(GRID[i] - threshold))
    if abs(GRID[index] - threshold) > 1e-4:
        raise SystemExit(f"selected threshold {threshold} not present in outer report")
    return rows[index]


def summarize_seed(out_dir: Path, method: str, seed: int) -> dict:
    fold_records = []
    for fold in range(OUTER_FOLDS):
        base = out_dir / "runs" / method / f"s{seed}" / f"outer{fold}"
        inner_reports = [
            json.loads((base / f"inner{inner}.json").read_text(encoding="utf-8"))
            for inner in range(INNER_FOLDS)
        ]
        outer_report = json.loads((base / "outer.json").read_text(encoding="utf-8"))
        base_threshold, base_inner_wrong = _select_threshold(inner_reports, "baseline")
        final_threshold, final_inner_wrong = _select_threshold(inner_reports, "final")
        base_row = _row_at(outer_report, base_threshold)
        final_row = _row_at(outer_report, final_threshold)
        fold_records.append(
            {
                "outer": fold,
                "pairs": int(outer_report["baseline"]["test"]["pairs"]),
                "baseline_threshold": base_threshold,
                "final_threshold": final_threshold,
                "baseline_inner_wrong": base_inner_wrong,
                "final_inner_wrong": final_inner_wrong,
                "baseline_fixed_0_5": int(outer_report["baseline"]["test"]["wrong"]),
                "final_fixed_0_5": int(outer_report["final"]["test"]["wrong"]),
                "baseline_nested_selected": int(base_row["baseline"]["test_wrong"]),
                "final_nested_selected": int(final_row["final"]["test_wrong"]),
            }
        )
    keys = (
        "baseline_fixed_0_5",
        "final_fixed_0_5",
        "baseline_nested_selected",
        "final_nested_selected",
    )
    totals = {key: sum(fold[key] for fold in fold_records) for key in keys}
    fixed_improvement = totals["baseline_fixed_0_5"] - totals["final_fixed_0_5"]
    nested_improvement = totals["baseline_nested_selected"] - totals["final_nested_selected"]
    return {
        "method": method,
        "seed": seed,
        "pairs": sum(fold["pairs"] for fold in fold_records),
        "folds": fold_records,
        "oof_totals": totals,
        "fixed_improvement": fixed_improvement,
        "nested_improvement": nested_improvement,
        "baseline_calibration_gain": totals["baseline_fixed_0_5"] - totals["baseline_nested_selected"],
        "final_calibration_gain": totals["final_fixed_0_5"] - totals["final_nested_selected"],
    }


def _frequency(values: list[float]) -> dict[str, int]:
    counts: dict[str, int] = {}
    for value in values:
        key = f"{value:.2f}"
        counts[key] = counts.get(key, 0) + 1
    return dict(sorted(counts.items()))


def summarize(out_dir: Path) -> None:
    summary = {}
    for method in METHODS:
        per_seed = [summarize_seed(out_dir, method, seed) for seed in SEEDS]
        folds = [fold for seed in per_seed for fold in seed["folds"]]
        summary[method] = {
            "seeds": per_seed,
            "mean_across_seeds": {
                "baseline_fixed_0_5": statistics.mean(s["oof_totals"]["baseline_fixed_0_5"] for s in per_seed),
                "final_fixed_0_5": statistics.mean(s["oof_totals"]["final_fixed_0_5"] for s in per_seed),
                "baseline_nested_selected": statistics.mean(s["oof_totals"]["baseline_nested_selected"] for s in per_seed),
                "final_nested_selected": statistics.mean(s["oof_totals"]["final_nested_selected"] for s in per_seed),
                "fixed_improvement": statistics.mean(s["fixed_improvement"] for s in per_seed),
                "nested_improvement": statistics.mean(s["nested_improvement"] for s in per_seed),
                "baseline_calibration_gain": statistics.mean(s["baseline_calibration_gain"] for s in per_seed),
                "final_calibration_gain": statistics.mean(s["final_calibration_gain"] for s in per_seed),
            },
            "fold_wins": {
                "final_fixed_beats_baseline": sum(f["final_fixed_0_5"] < f["baseline_fixed_0_5"] for f in folds),
                "final_nested_beats_baseline": sum(f["final_nested_selected"] < f["baseline_nested_selected"] for f in folds),
                "final_nested_beats_final_fixed": sum(f["final_nested_selected"] < f["final_fixed_0_5"] for f in folds),
                "baseline_nested_beats_baseline_fixed": sum(f["baseline_nested_selected"] < f["baseline_fixed_0_5"] for f in folds),
                "total_folds": len(folds),
            },
            "selected_thresholds": {
                "baseline": _frequency([f["baseline_threshold"] for f in folds]),
                "final": _frequency([f["final_threshold"] for f in folds]),
            },
        }
    dest = out_dir / "summary.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps(summary, ensure_ascii=False, indent=2))


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["run", "summarize"])
    parser.add_argument("--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_nested_cv",
    )
    parser.add_argument("--binary", type=Path, default=Path("target/release/examples/sts_beam_loop"))
    parser.add_argument("--workers", type=int, default=1)
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    if args.mode == "run":
        run(args)
    else:
        summarize(args.out_dir)


if __name__ == "__main__":
    main()