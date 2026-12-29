#!/usr/bin/env python3
"""残差多层编辑的硬改动预算（§26）：限制残差尾层最多改动 10% 权重。

在 §25 的 `[Q0, residual_zero]` 协议上，仅对残差层加硬预算：先完成原有
absmean 三值化，再按量化幅度保留 top-k 个 trit 改动（k = floor(0.10·384²)
= 14745），其余候选回退为原值。layer 0 编辑与 §25 完全一致。STS16 已暴露，
10 seeds，探索性预注册复验。

用法：
  python3 scripts/sts_residual_budget.py run --model l6 --method block
  python3 scripts/sts_residual_budget.py summarize --model l6 --method block
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import statistics
import subprocess
from pathlib import Path

from sts_external_prereg import METHODS, SEEDS
from sts_residual_layer import _compare
from sts_untouched_external import GRID, MODELS, QUERY, RULES_EXT, aggregate_extended

ROOT = Path(__file__).resolve().parents[1]
BUDGET_FRAC = 0.10


def _prefix(model: str, frac: float) -> str:
    return f"{model}_resid_budget{round(frac * 100):02d}"


def _run_one(out_dir: Path, args: argparse.Namespace, seed: int) -> str:
    prefix = _prefix(args.model, args.budget_frac)
    out = out_dir / f"sts16_{prefix}_{args.method}_s{seed}.json"
    if out.is_file():
        return f"skip existing {out}"
    spec = MODELS[args.model]
    pairs = args.data_dir / "untouched_sts16" / f"{args.model}_sts16_embeddings.json"
    train = args.data_dir / "untouched_sts16" / f"{args.model}_sts_train_embeddings.json"
    cmd = [
        str(args.binary),
        "--pairs",
        str(pairs),
        "--safetensors",
        str(args.data_dir / spec["safetensors"]),
        "--query",
        f"{QUERY},residual_zero",
        "--extra-train-pairs",
        str(train),
        "--all-test",
        "--guard-keep",
        "off",
        "--seed",
        str(seed),
        "--policy-seed",
        str(seed),
        *METHODS[args.method],
        "--residual-edit-budget",
        f"{args.budget_frac:.4f}",
        "--eval-thresholds",
        ",".join(f"{x:.2f}" for x in GRID),
        "--out",
        str(out),
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    return f"ran residual budget {args.model}/{args.method}/seed={seed}: {out}"


def run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    if args.workers <= 1:
        for seed in SEEDS:
            print(_run_one(args.out_dir, args, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [pool.submit(_run_one, args.out_dir, args, seed) for seed in SEEDS]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def _raw_reports(out_dir: Path, prefix: str, method: str) -> list[dict]:
    return [
        json.loads(
            (out_dir / f"sts16_{prefix}_{method}_s{seed}.json").read_text(
                encoding="utf-8"
            )
        )
        for seed in SEEDS
    ]


def summarize(args: argparse.Namespace) -> None:
    prefix = _prefix(args.model, args.budget_frac)
    data = aggregate_extended(args.out_dir, "sts16", args.method, model_prefix=prefix)
    base = json.loads(args.base_summary.read_text(encoding="utf-8"))
    reference = base["models"][args.model][args.method]
    uncontrolled_prefix = f"{args.model}_resid"
    uncontrolled = aggregate_extended(
        args.uncontrolled_dir, "sts16", args.method, model_prefix=uncontrolled_prefix
    )
    reports = _raw_reports(args.out_dir, prefix, args.method)
    changed_per_layer = []
    before_per_layer = [None, []]
    for layer in range(2):
        values, befores, droppeds = [], [], []
        for report in reports:
            layers = report.get("multi_layer", {}).get("layers", [])
            if layer < len(layers):
                item = layers[layer]
                values.append(item.get("changed_trits"))
                befores.append(item.get("changed_trits_before_budget"))
                droppeds.append(item.get("budget_dropped"))
        if values:
            changed_per_layer.append(float(statistics.mean(values)))
        if layer == 1:
            before_per_layer[1] = [
                float(statistics.mean(befores)),
                float(statistics.mean(droppeds)),
            ]
    rules = {}
    for rule in RULES_EXT:
        item = data["rules"][rule]
        rules[rule] = {
            key: item[key]
            for key in (
                "baseline_wrong_mean",
                "final_wrong_mean",
                "improvement_mean",
                "improvement_ci95",
                "sign_test_p",
                "improved_seeds",
                "flat_seeds",
                "regressed_seeds",
                "baseline_balanced_accuracy_mean",
                "final_balanced_accuracy_mean",
                "final_positive_rate_mean",
            )
        }
    train_wrong = [report["final"]["train"]["wrong"] for report in reports]
    all_wrong = [report["final"]["all"]["wrong"] for report in reports]
    base_train_wrong = [report["baseline"]["train"]["wrong"] for report in reports]
    entries = int(round(args.model_dim * args.model_dim * args.budget_frac))
    out = {
        "protocol": {
            "dataset": "mteb/sts16-sts:test",
            "model": args.model,
            "method": args.method,
            "query": f"{QUERY},residual_zero",
            "baseline_layer": "layer 0 query + zero residual tail",
            "residual_edit_budget_fraction": args.budget_frac,
            "residual_edit_budget_entries": entries,
            "budget_selection": "top-k |quantized_delta| after row-absmean quantization; layer0 unconstrained",
            "grid": list(GRID),
            "seeds": list(SEEDS),
            "rules": list(RULES_EXT),
            "note": "pre-registered residual-tail hard edit budget (10%); exploratory STS16",
        },
        "residual_budget": {
            "pairs": data["pairs"],
            "baseline_exact_matches_single_layer0": abs(
                data["rules"]["fixed_0.5"]["baseline_wrong_mean"]
                - (
                    reference["baseline_wrong_mean"]
                    if "baseline_wrong_mean" in reference
                    else statistics.mean(
                        item["baseline"]["fixed_0.5"]["wrong"]
                        for item in reference["seed_evaluations"]
                    )
                )
            )
            < 1e-9,
            "rules": rules,
            "changed_trits_per_layer_mean": changed_per_layer,
            "residual_before_budget_and_dropped_mean": before_per_layer[1],
            "train_final_wrong_mean": statistics.mean(train_wrong),
            "test_final_wrong_mean": statistics.mean(all_wrong),
            "train_baseline_wrong_mean": statistics.mean(base_train_wrong),
            "vs_single_layer0": _compare(data["seed_evaluations"], reference["seed_evaluations"]),
            "vs_unconstrained_residual": _compare(
                data["seed_evaluations"], uncontrolled["seed_evaluations"]
            ),
        },
    }
    dest = args.out_dir / f"summary_{prefix}_{args.method}.json"
    dest.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for rule in ("fixed_0.5", "train_balanced", "platt_train"):
        item = out["residual_budget"]["rules"][rule]
        print(
            f"{rule:14s} base {item['baseline_wrong_mean']:.1f}"
            f" -> {item['final_wrong_mean']:.1f}"
            f" d {item['improvement_mean']:+.1f}"
            f" wins {item['improved_seeds']}/{item['flat_seeds']}/{item['regressed_seeds']}"
            f" bal {item['baseline_balanced_accuracy_mean']:.4f}"
            f"->{item['final_balanced_accuracy_mean']:.4f}"
        )
    print(f"wrote {dest}")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["run", "summarize"])
    parser.add_argument("--model", default="l6")
    parser.add_argument("--method", default="block")
    parser.add_argument("--budget-frac", type=float, default=BUDGET_FRAC)
    parser.add_argument("--model-dim", type=int, default=384)
    parser.add_argument("--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_residual_budget_sts16",
    )
    parser.add_argument(
        "--uncontrolled-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_residual_sts16",
    )
    parser.add_argument(
        "--base-summary",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_untouched_sts16/summary.json",
    )
    parser.add_argument(
        "--binary",
        type=Path,
        default=ROOT / "target/release/examples/sts_beam_loop",
    )
    parser.add_argument("--workers", type=int, default=1)
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    if args.model not in MODELS:
        raise SystemExit(f"unknown model: {args.model}")
    if args.method not in METHODS:
        raise SystemExit(f"unknown method: {args.method}")
    if not (0.0 < args.budget_frac <= 1.0):
        raise SystemExit("--budget-frac must be in (0, 1]")
    if args.mode == "run":
        run(args)
    else:
        summarize(args)


if __name__ == "__main__":
    main()