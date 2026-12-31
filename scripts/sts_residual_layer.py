#!/usr/bin/env python3
"""基线保持的残差多层编辑（§25）：单层 Q0 后接零初始化残差层。

`residual_zero` 构造全零残差层：`y = sign(x + 0·x) = x`，因此基线逐对
等于单层 layer 0；随后延续 §23 的一轮逐层坐标下降，分别编辑 layer 0 与
残差层，用完整多层前向评估（STS16，探索性，10 seeds）。

用法：
  python3 scripts/sts_residual_layer.py run --model l6 --method block
  python3 scripts/sts_residual_layer.py summarize --model l6 --method block
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import statistics
import subprocess
from pathlib import Path

from sts_external_prereg import METHODS, SEEDS
from sts_untouched_external import GRID, MODELS, QUERY, RULES_EXT, aggregate_extended

ROOT = Path(__file__).resolve().parents[1]


def _prefix(model: str) -> str:
    return f"{model}_resid"


def _run_one(out_dir: Path, args: argparse.Namespace, seed: int) -> str:
    prefix = _prefix(args.model)
    out = out_dir / f"sts16_{prefix}_{args.method}_s{seed}.json"
    if out.is_file():
        return f"skip existing {out}"
    spec = MODELS[args.model]
    pairs = args.data_dir / "untouched_sts16" / f"{args.model}_sts16_embeddings.json"
    train = args.data_dir / "untouched_sts16" / f"{args.model}_sts_train_embeddings.json"
    safetensors = args.data_dir / spec["safetensors"]
    cmd = [
        str(args.binary),
        "--pairs",
        str(pairs),
        "--safetensors",
        str(safetensors),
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
        "--eval-thresholds",
        ",".join(f"{x:.2f}" for x in GRID),
        "--out",
        str(out),
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    return f"ran residual {args.model}/{args.method}/seed={seed}: {out}"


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


def _compare(seed_evaluations: list, reference: list) -> dict:
    t_items = [entry["final"]["fixed_0.5"] for entry in seed_evaluations]
    r_items = [entry["final"]["fixed_0.5"] for entry in reference]
    wrong_diff = [t["wrong"] - r["wrong"] for t, r in zip(t_items, r_items)]
    bal_diff = [
        t["balanced_accuracy"] - r["balanced_accuracy"]
        for t, r in zip(t_items, r_items)
    ]
    return {
        "final_wrong_mean": statistics.mean(x["wrong"] for x in t_items),
        "reference_final_wrong_mean": statistics.mean(x["wrong"] for x in r_items),
        "wrong_diff_mean": statistics.mean(wrong_diff),
        "wrong_better_seeds": sum(x < 0 for x in wrong_diff),
        "final_balanced_accuracy_mean": statistics.mean(
            x["balanced_accuracy"] for x in t_items
        ),
        "reference_final_balanced_accuracy_mean": statistics.mean(
            x["balanced_accuracy"] for x in r_items
        ),
        "balanced_diff_mean": statistics.mean(bal_diff),
        "balanced_better_seeds": sum(x > 0 for x in bal_diff),
    }


def summarize(args: argparse.Namespace) -> None:
    prefix = _prefix(args.model)
    data = aggregate_extended(args.out_dir, "sts16", args.method, model_prefix=prefix)
    base = json.loads(args.base_summary.read_text(encoding="utf-8"))
    reference = base["models"][args.model][args.method]
    reports = [
        json.loads(
            (args.out_dir / f"sts16_{prefix}_{args.method}_s{seed}.json").read_text(
                encoding="utf-8"
            )
        )
        for seed in SEEDS
    ]
    changed = []
    for layer in range(2):
        values = []
        for report in reports:
            layers = report.get("multi_layer", {}).get("layers", [])
            if layer < len(layers):
                values.append(layers[layer].get("changed_trits"))
        if values:
            changed.append(float(statistics.mean(values)))
    ref_base = reference["baseline_wrong_mean"] if "baseline_wrong_mean" in reference else statistics.mean(
        item["baseline"]["fixed_0.5"]["wrong"] for item in reference["seed_evaluations"]
    )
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
    out = {
        "protocol": {
            "dataset": "mteb/sts16-sts:test",
            "model": args.model,
            "method": args.method,
            "query": f"{QUERY},residual_zero",
            "baseline_layer": "layer 0 query + zero residual tail",
            "grid": list(GRID),
            "seeds": list(SEEDS),
            "rules": list(RULES_EXT),
            "note": "baseline-preserving residual multi-layer coordinate edit; exploratory STS16",
        },
        "residual": {
            "pairs": data["pairs"],
            "baseline_exact_matches_single_layer0": abs(
                data["rules"]["fixed_0.5"]["baseline_wrong_mean"] - ref_base
            )
            < 1e-9,
            "single_layer0_baseline_wrong_mean": ref_base,
            "rules": rules,
            "changed_trits_per_layer_mean": changed,
            "vs_single_layer0": _compare(data["seed_evaluations"], reference["seed_evaluations"]),
        },
    }
    dest = args.out_dir / f"summary_{prefix}_{args.method}.json"
    dest.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    for rule in ("fixed_0.5", "train_balanced", "platt_train"):
        item = out["residual"]["rules"][rule]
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
    parser.add_argument("--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts")
    parser.add_argument(
        "--out-dir",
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
    if args.mode == "run":
        run(args)
    else:
        summarize(args)


if __name__ == "__main__":
    main()
