#!/usr/bin/env python3
"""细网格阈值敏感性与多重比较校正（探索性，复用冻结的 40 个预注册 run）。

网格固定为 0.20–0.80、步长 0.01（61 点，不超过 CLI 的 64 点上限）。对每个
dataset×method 的 10-seed 配对改善，除 seed 级 bootstrap CI 与双侧符号检验外，
额外报告网格内的 Holm、Benjamini–Hochberg 以及精确学生化符号翻转
Westfall–Young maxT 多重比较校正（2^10 = 1024 种符号模式；同时给出 61 点
组内与 4×61 = 244 端点全局 FWER 校正），控制整组多重搜索的族错误率。

用法：
  python3 scripts/sts_threshold_fine.py run --data-dir /path/to/miniLM-sts \
      --out-dir /path/to/exp_external_prereg_sweep_fine --binary target/release/examples/sts_beam_loop
  python3 scripts/sts_threshold_fine.py summarize --out-dir /path/to/exp_external_prereg_sweep_fine
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import math
import statistics
import subprocess
from pathlib import Path

from sts_external_prereg import (
    DATASETS,
    METHODS,
    SEEDS,
    bootstrap_seed_ci,
    sign_test_p,
)

GRID = tuple(round(0.20 + 0.01 * i, 2) for i in range(61))


def run_one(out_dir: Path, args: argparse.Namespace, dataset: str, method: str, seed: int) -> str:
    out = out_dir / f"{dataset}_{method}_s{seed}.json"
    if out.is_file():
        return f"skip existing {out}"
    external = args.data_dir / "external_prereg" / f"{dataset}_embeddings.json"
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
        for dataset in DATASETS
        for method in METHODS
        for seed in SEEDS
    ]
    if args.workers <= 1:
        for dataset, method, seed in jobs:
            print(run_one(args.out_dir, args, dataset, method, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [
            pool.submit(run_one, args.out_dir, args, dataset, method, seed)
            for dataset, method, seed in jobs
        ]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def load_reports(out_dir: Path, dataset: str, method: str) -> list[dict]:
    reports = []
    for seed in SEEDS:
        path = out_dir / f"{dataset}_{method}_s{seed}.json"
        if not path.is_file():
            raise SystemExit(f"missing report: {path}")
        report = json.loads(path.read_text(encoding="utf-8"))
        if "threshold_sweep" not in report:
            raise SystemExit(f"report missing threshold_sweep: {path}")
        reports.append(report)
    return reports


def holm_adjust(p_values: list[float]) -> list[float]:
    m = len(p_values)
    order = sorted(range(m), key=lambda i: p_values[i])
    adjusted = [0.0] * m
    running = 0.0
    for rank, index in enumerate(order):
        running = max(running, min(1.0, (m - rank) * p_values[index]))
        adjusted[index] = running
    return adjusted


def bh_adjust(p_values: list[float]) -> list[float]:
    m = len(p_values)
    order = sorted(range(m), key=lambda i: p_values[i])
    adjusted = [0.0] * m
    running = 1.0
    for rank in range(m - 1, -1, -1):
        index = order[rank]
        running = min(running, min(1.0, p_values[index] * m / (rank + 1)))
        adjusted[index] = running
    return adjusted


def _abs_t(values: list[float]) -> float:
    n = len(values)
    mean = sum(values) / n
    variance = sum((value - mean) ** 2 for value in values) / (n - 1)
    if variance <= 1e-18:
        return float("inf") if abs(mean) > 1e-12 else 0.0
    return abs(mean) / math.sqrt(variance / n)


def _sign_flip_peaks(improvements: list[list[list[int]]]) -> list[float]:
    n_seeds = len(improvements[0][0])
    null_max = []
    for mask in range(1 << n_seeds):
        signs = [1 if ((mask >> bit) & 1) == 0 else -1 for bit in range(n_seeds)]
        peak = 0.0
        for matrix in improvements:
            for column in matrix:
                value = _abs_t([signs[i] * column[i] for i in range(n_seeds)])
                peak = max(peak, value)
        null_max.append(peak)
    return null_max


def sign_flip_max_t(improvements: list[list[int]]) -> list[float]:
    """Exact studentized Westfall-Young maxT over thresholds (2^n seed sign flips)."""
    null_max = _sign_flip_peaks([improvements])
    return [
        sum(peak >= _abs_t(column) - 1e-12 for peak in null_max) / len(null_max)
        for column in improvements
    ]


def global_max_t(improvements_by_key: dict[str, list[list[int]]]) -> dict[str, list[float]]:
    """Family = all 4 dataset×method × 61 thresholds (244 endpoints), shared seed flips."""
    matrices = [improvements_by_key[key] for key in improvements_by_key]
    null_max = _sign_flip_peaks(matrices)
    adjusted = {}
    for key, matrix in improvements_by_key.items():
        adjusted[key] = [
            sum(peak >= _abs_t(column) - 1e-12 for peak in null_max) / len(null_max)
            for column in matrix
        ]
    return adjusted


def grid_rows(reports: list[dict], global_adj: list[float] | None = None) -> list[dict]:
    matrix: list[list[int]] = []
    arrays: list[tuple[list[int], list[int]]] = []
    for threshold in GRID:
        base, final, improvements = [], [], []
        for report in reports:
            rows = report["threshold_sweep"]["rows"]
            row = min(rows, key=lambda item: abs(float(item["threshold"]) - threshold))
            if abs(float(row["threshold"]) - threshold) > 1e-4:
                raise SystemExit(f"missing threshold {threshold} in {report['pairs_file']}")
            base.append(int(row["baseline"]["test_wrong"]))
            final.append(int(row["final"]["test_wrong"]))
            improvements.append(base[-1] - final[-1])
        matrix.append(improvements)
        arrays.append((base, final))
    raw_ps = [sign_test_p(column) for column in matrix]
    holm = holm_adjust(raw_ps)
    bh = bh_adjust(raw_ps)
    max_t = sign_flip_max_t(matrix)
    rows = []
    for i, threshold in enumerate(GRID):
        base, final = arrays[i]
        improvements = matrix[i]
        rows.append(
            {
                "threshold": threshold,
                "baseline_test_wrong_mean": statistics.mean(base),
                "final_test_wrong_mean": statistics.mean(final),
                "improvement_mean": statistics.mean(improvements),
                "improvement_sd": statistics.stdev(improvements),
                "improvement_ci95_seed": bootstrap_seed_ci(improvements),
                "sign_test_p": raw_ps[i],
                "holm_p": holm[i],
                "bh_q": bh[i],
                "max_t_fwer_p": max_t[i],
                "global_max_t_fwer_p": global_adj[i] if global_adj is not None else None,
                "improved_seeds": sum(x > 0 for x in improvements),
                "flat_seeds": sum(x == 0 for x in improvements),
                "regressed_seeds": sum(x < 0 for x in improvements),
            }
        )
    return rows


def peak_and_regions(rows: list[dict]) -> dict:
    peak = max(rows, key=lambda row: (row["improvement_mean"], -row["threshold"]))
    contiguous = []
    start = None
    for row in rows:
        full = row["improved_seeds"] == len(SEEDS)
        if full and start is None:
            start = row["threshold"]
        if not full and start is not None:
            contiguous.append([start, prev])
            start = None
        prev = row["threshold"]
    if start is not None:
        contiguous.append([start, rows[-1]["threshold"]])
    return {
        "peak": peak,
        "thresholds_with_10_of_10_improved": contiguous,
        "thresholds_raw_p_lt_0_05": sum(row["sign_test_p"] < 0.05 for row in rows),
        "thresholds_raw_p_lt_0_05_positive": sum(
            row["sign_test_p"] < 0.05 and row["improvement_mean"] > 0 for row in rows
        ),
        "thresholds_holm_p_lt_0_05": sum(row["holm_p"] < 0.05 for row in rows),
        "thresholds_bh_q_lt_0_05": sum(row["bh_q"] < 0.05 for row in rows),
        "thresholds_bh_q_lt_0_05_positive": sum(
            row["bh_q"] < 0.05 and row["improvement_mean"] > 0 for row in rows
        ),
        "thresholds_max_t_fwer_p_lt_0_05": sum(row["max_t_fwer_p"] < 0.05 for row in rows),
        "thresholds_max_t_fwer_p_lt_0_05_positive": sum(
            row["max_t_fwer_p"] < 0.05 and row["improvement_mean"] > 0 for row in rows
        ),
        "thresholds_global_max_t_fwer_p_lt_0_05": sum(
            (row["global_max_t_fwer_p"] or 1.0) < 0.05 for row in rows
        ),
        "thresholds_global_max_t_fwer_p_lt_0_05_positive": sum(
            (row["global_max_t_fwer_p"] or 1.0) < 0.05 and row["improvement_mean"] > 0
            for row in rows
        ),
    }


def _matrix_for(out_dir: Path, dataset: str, method: str) -> list[list[int]]:
    reports = load_reports(out_dir, dataset, method)
    matrix = []
    for threshold in GRID:
        improvements = []
        for report in reports:
            rows = report["threshold_sweep"]["rows"]
            row = min(rows, key=lambda item: abs(float(item["threshold"]) - threshold))
            if abs(float(row["threshold"]) - threshold) > 1e-4:
                raise SystemExit(f"missing threshold {threshold} in {report['pairs_file']}")
            improvements.append(
                int(row["baseline"]["test_wrong"]) - int(row["final"]["test_wrong"])
            )
        matrix.append(improvements)
    return matrix


def _train_selected_summary(reports: list[dict]) -> dict:
    base_thresholds, final_thresholds, base_wrong, final_wrong = [], [], [], []
    for report in reports:
        selected = report["threshold_sweep"]["train_selected"]
        base_thresholds.append(round(float(selected["baseline"]["threshold"]), 2))
        final_thresholds.append(round(float(selected["final"]["threshold"]), 2))
        base_wrong.append(int(selected["baseline"]["test_wrong"]))
        final_wrong.append(int(selected["final"]["test_wrong"]))
    improvements = [b - f for b, f in zip(base_wrong, final_wrong)]
    return {
        "baseline_thresholds": base_thresholds,
        "final_thresholds": final_thresholds,
        "baseline_threshold_mean": statistics.mean(base_thresholds),
        "final_threshold_mean": statistics.mean(final_thresholds),
        "baseline_test_wrong_mean": statistics.mean(base_wrong),
        "final_test_wrong_mean": statistics.mean(final_wrong),
        "improvement_mean": statistics.mean(improvements),
        "improvement_ci95_seed": bootstrap_seed_ci(improvements),
        "improved_seeds": sum(x > 0 for x in improvements),
    }


def summarize_one(
    out_dir: Path, dataset: str, method: str, global_adj: list[float] | None = None
) -> dict:
    reports = load_reports(out_dir, dataset, method)
    base = [int(r["baseline"]["test"]["wrong"]) for r in reports]
    final = [int(r["final"]["test"]["wrong"]) for r in reports]
    fixed_imp = [b - f for b, f in zip(base, final)]
    rows = grid_rows(reports, global_adj)
    return {
        "dataset": dataset,
        "method": method,
        "pairs": int(reports[0]["baseline"]["test"]["pairs"]),
        "grid": list(GRID),
        "fixed_0_5": {
            "baseline_wrong_mean": statistics.mean(base),
            "final_wrong_mean": statistics.mean(final),
            "improvement_mean": statistics.mean(fixed_imp),
            "improvement_ci95_seed": bootstrap_seed_ci(fixed_imp),
            "sign_test_p": sign_test_p(fixed_imp),
            "improved_seeds": sum(x > 0 for x in fixed_imp),
        },
        "train_selected_fine_grid": _train_selected_summary(reports),
        "rows": rows,
        "peak_and_regions": peak_and_regions(rows),
    }


def summarize(out_dir: Path) -> None:
    matrices = {
        f"{dataset}/{method}": _matrix_for(out_dir, dataset, method)
        for dataset in DATASETS
        for method in METHODS
    }
    global_adjs = global_max_t(matrices)
    summary = {}
    for dataset in DATASETS:
        for method in METHODS:
            key = f"{dataset}/{method}"
            summary[key] = summarize_one(out_dir, dataset, method, global_adjs[key])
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
        default=Path.home() / "trit-data/miniLM-sts/exp_external_prereg_sweep_fine",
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