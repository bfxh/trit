#!/usr/bin/env python3
"""结构编辑阈值敏感性评估（探索性，不重训）。

在固定训练配置（原预注册配置不变）上，对每个 run 的 baseline 与最终网络在多个
阈值上重新判定（精确整数点积 + 平方阈值，不重新训练），并汇总：

- 每个阈值上配对比较 baseline / final（避免把收益误读为阈值变化）；
- 只在官方 STS-B train pairs 上选阈值，再在外部 test 上评估；
- 仅供诊断的 test-oracle 阈值上界（不能作为有效模型选择）。

用法：
  python3 scripts/sts_threshold_sweep.py run --data-dir /path/to/miniLM-sts \
      --out-dir /path/to/exp_external_prereg_sweep --binary target/release/examples/sts_beam_loop
  python3 scripts/sts_threshold_sweep.py summarize --out-dir /path/to/exp_external_prereg_sweep
"""

from __future__ import annotations

import argparse
import json
import statistics
import subprocess
import sys
from pathlib import Path

from sts_external_prereg import (
    DATASETS,
    METHODS,
    SEEDS,
    bootstrap_seed_ci,
    sign_test_p,
)

GRID = (0.20, 0.25, 0.30, 0.35, 0.40, 0.45, 0.50, 0.55, 0.60, 0.65, 0.70, 0.75, 0.80)


def run_one(out_dir: Path, args: argparse.Namespace, dataset: str, method: str, seed: int) -> None:
    out = out_dir / f"{dataset}_{method}_s{seed}.json"
    if out.is_file():
        print(f"skip existing {out}")
        return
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
        ",".join(str(x) for x in GRID),
        "--out",
        str(out),
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    print(f"ran {dataset}/{method}/seed={seed}: {out}")


def run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    for dataset in DATASETS:
        for method in METHODS:
            for seed in SEEDS:
                run_one(args.out_dir, args, dataset, method, seed)


def load_reports(out_dir: Path, dataset: str, method: str) -> list[dict]:
    reports = []
    for seed in SEEDS:
        path = out_dir / f"{dataset}_{method}_s{seed}.json"
        if not path.is_file():
            raise SystemExit(f"missing report: {path}")
        report = json.loads(path.read_text(encoding="utf-8"))
        if "threshold_sweep" not in report:
            raise SystemExit(f"report missing threshold_sweep (rerun with --eval-thresholds): {path}")
        reports.append(report)
    return reports


def mean_sd(values: list[float]) -> tuple[float, float]:
    return statistics.mean(values), statistics.stdev(values)


def grid_rows(reports: list[dict]) -> list[dict]:
    rows = []
    for threshold in GRID:
        base, final, improvements = [], [], []
        for report in reports:
            sweep = report["threshold_sweep"]
            row = min(sweep["rows"], key=lambda item: abs(float(item["threshold"]) - threshold))
            if abs(float(row["threshold"]) - threshold) > 1e-4:
                raise SystemExit(f"missing threshold {threshold} in {report['pairs_file']}")
            base.append(int(row["baseline"]["test_wrong"]))
            final.append(int(row["final"]["test_wrong"]))
            improvements.append(base[-1] - final[-1])
        mean_imp, sd_imp = mean_sd(improvements)
        rows.append(
            {
                "threshold": threshold,
                "baseline_test_wrong_mean": statistics.mean(base),
                "final_test_wrong_mean": statistics.mean(final),
                "improvement_mean": mean_imp,
                "improvement_sd": sd_imp,
                "improvement_ci95_seed": bootstrap_seed_ci(improvements),
                "sign_test_p": sign_test_p(improvements),
                "improved_seeds": sum(x > 0 for x in improvements),
                "flat_seeds": sum(x == 0 for x in improvements),
                "regressed_seeds": sum(x < 0 for x in improvements),
            }
        )
    return rows


def selected(reports: list[dict], side: str) -> tuple[list[float], list[int]]:
    thresholds = [
        round(float(report["threshold_sweep"]["train_selected"][side]["threshold"]), 4)
        for report in reports
    ]
    wrong = [int(report["threshold_sweep"]["train_selected"][side]["test_wrong"]) for report in reports]
    return thresholds, wrong


def train_selected_block(reports: list[dict]) -> dict:
    base_t, base_wrong = selected(reports, "baseline")
    final_t, final_wrong = selected(reports, "final")
    improvements = [b - f for b, f in zip(base_wrong, final_wrong)]
    return {
        "policy": "per-seed threshold minimizing official STS-B train wrong; ties break to closest 0.5 then lower",
        "baseline_thresholds": base_t,
        "final_thresholds": final_t,
        "baseline_threshold_mean": statistics.mean(base_t),
        "final_threshold_mean": statistics.mean(final_t),
        "baseline_test_wrong_mean": statistics.mean(base_wrong),
        "final_test_wrong_mean": statistics.mean(final_wrong),
        "improvement_mean": statistics.mean(improvements),
        "improvement_ci95_seed": bootstrap_seed_ci(improvements),
        "sign_test_p": sign_test_p(improvements),
        "improved_seeds": sum(x > 0 for x in improvements),
        "flat_seeds": sum(x == 0 for x in improvements),
        "regressed_seeds": sum(x < 0 for x in improvements),
    }


def oracle_block(reports: list[dict]) -> dict:
    base_best, base_t, final_best, final_t = [], [], [], []
    for report in reports:
        rows = report["threshold_sweep"]["rows"]
        base_row = min(rows, key=lambda item: (int(item["baseline"]["test_wrong"]), float(item["threshold"])))
        final_row = min(rows, key=lambda item: (int(item["final"]["test_wrong"]), float(item["threshold"])))
        base_best.append(int(base_row["baseline"]["test_wrong"]))
        base_t.append(round(float(base_row["threshold"]), 4))
        final_best.append(int(final_row["final"]["test_wrong"]))
        final_t.append(round(float(final_row["threshold"]), 4))
    fixed_base = [int(report["baseline"]["test"]["wrong"]) for report in reports]
    fixed_final = [int(report["final"]["test"]["wrong"]) for report in reports]
    fixed_vs_base_oracle = [b - f for b, f in zip(base_best, fixed_final)]
    return {
        "note": "diagnostic only: chooses the best threshold on external test labels, which is oracle leakage if used for selection",
        "baseline_oracle_test_wrong_mean": statistics.mean(base_best),
        "baseline_oracle_thresholds": base_t,
        "final_oracle_test_wrong_mean": statistics.mean(final_best),
        "final_oracle_thresholds": final_t,
        "fixed_final_minus_baseline_oracle_mean": statistics.mean(fixed_vs_base_oracle),
        "seeds_fixed_final_beats_oracle_baseline": sum(x > 0 for x in fixed_vs_base_oracle),
        "fixed_baseline_mean": statistics.mean(fixed_base),
    }


def summarize_one(out_dir: Path, dataset: str, method: str) -> dict:
    reports = load_reports(out_dir, dataset, method)
    base = [int(r["baseline"]["test"]["wrong"]) for r in reports]
    final = [int(r["final"]["test"]["wrong"]) for r in reports]
    fixed_imp = [b - f for b, f in zip(base, final)]
    return {
        "dataset": dataset,
        "method": method,
        "pairs": int(reports[0]["baseline"]["test"]["pairs"]),
        "fixed_0_5": {
            "baseline_wrong_mean": statistics.mean(base),
            "final_wrong_mean": statistics.mean(final),
            "final_wrong_sd": statistics.stdev(final),
            "improvement_mean": statistics.mean(fixed_imp),
            "improvement_sd": statistics.stdev(fixed_imp),
            "improvement_ci95_seed": bootstrap_seed_ci(fixed_imp),
            "sign_test_p": sign_test_p(fixed_imp),
            "improved_seeds": sum(x > 0 for x in fixed_imp),
        },
        "rows": grid_rows(reports),
        "train_selected": train_selected_block(reports),
        "oracle_test_diagnostic": oracle_block(reports),
    }


def summarize(out_dir: Path) -> None:
    summary = {}
    for dataset in DATASETS:
        for method in METHODS:
            summary[f"{dataset}/{method}"] = summarize_one(out_dir, dataset, method)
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
        default=Path.home() / "trit-data/miniLM-sts/exp_external_prereg_sweep",
    )
    parser.add_argument("--binary", type=Path, default=Path("target/release/examples/sts_beam_loop"))
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    if args.mode == "run":
        run(args)
    else:
        summarize(args.out_dir)


if __name__ == "__main__":
    main()