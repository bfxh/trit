#!/usr/bin/env python3
"""多层 query 坐标下降编辑（§23）：顺序联合编辑多个 layer 的 query 层。

`--query` 接受逗号分隔的 tensor 名；`sts_beam_loop` 会按顺序构造多层三值
学生网络。训练对每一层做一轮坐标下降：先用当前网络计算该层输入激活，再在
该层训练 block/lowrank 增量并量化写回，随后进入下一层；最终用完整多层前向
评估。不是端到端同时反传，也不是 Transformer 真实逐层权重。

用法：
  python3 scripts/sts_multi_layer.py run --model l6 --layers 0,3 --method block
  python3 scripts/sts_multi_layer.py summarize --model l6 --layers 0,3 --method block
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import statistics
import subprocess
from pathlib import Path

from sts_external_prereg import METHODS, SEEDS
from sts_untouched_external import GRID, MODELS, RULES_EXT, aggregate_extended

ROOT = Path(__file__).resolve().parents[1]


def _prefix(model: str, layers: list[int]) -> str:
    return f"{model}_ml{''.join(str(x) for x in layers)}"


def _run_one(out_dir: Path, args: argparse.Namespace, seed: int) -> str:
    prefix = _prefix(args.model, args.layers)
    out = out_dir / f"sts16_{prefix}_{args.method}_s{seed}.json"
    if out.is_file():
        return f"skip existing {out}"
    spec = MODELS[args.model]
    pairs = args.data_dir / "untouched_sts16" / f"{args.model}_sts16_embeddings.json"
    train = args.data_dir / "untouched_sts16" / f"{args.model}_sts_train_embeddings.json"
    safetensors = args.data_dir / spec["safetensors"]
    query = ",".join(
        f"encoder.layer.{layer}.attention.self.query.weight" for layer in args.layers
    )
    cmd = [
        str(args.binary),
        "--pairs",
        str(pairs),
        "--safetensors",
        str(safetensors),
        "--query",
        query,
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
    return f"ran multi-layer {args.model}/{args.layers}/{args.method}/seed={seed}: {out}"


def run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    jobs = list(SEEDS)
    if args.workers <= 1:
        for seed in jobs:
            print(_run_one(args.out_dir, args, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [pool.submit(_run_one, args.out_dir, args, seed) for seed in jobs]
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
    prefix = _prefix(args.model, args.layers)
    data = aggregate_extended(args.out_dir, "sts16", args.method, model_prefix=prefix)
    base = json.loads(args.base_summary.read_text(encoding="utf-8"))
    reference = base["models"][args.model][args.method]
    layer_reports = [
        json.loads(
            (args.out_dir / f"sts16_{prefix}_{args.method}_s{seed}.json").read_text(
                encoding="utf-8"
            )
        )
        for seed in SEEDS
    ]
    changed_per_layer = []
    for layer in range(len(args.layers)):
        values = []
        for report in layer_reports:
            multi = report.get("multi_layer", {})
            layers = multi.get("layers", [])
            if layer < len(layers):
                values.append(layers[layer].get("changed_trits"))
        if values:
            changed_per_layer.append(float(statistics.mean(values)))
    out = {
        "protocol": {
            "dataset": "mteb/sts16-sts:test",
            "model": args.model,
            "layers": args.layers,
            "method": args.method,
            "grid": list(GRID),
            "seeds": list(SEEDS),
            "rules": list(RULES_EXT),
            "note": "coordinate-descent multi-layer edit, one pass; exploratory STS16",
        },
        "multi_layer": {
            "pairs": data["pairs"],
            "rules": {
                rule: {
                    key: data["rules"][rule][key]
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
                for rule in RULES_EXT
            },
            "changed_trits_per_layer_mean": changed_per_layer,
            "vs_single_layer0": _compare(data["seed_evaluations"], reference["seed_evaluations"]),
        },
    }
    dest = args.out_dir / f"summary_{prefix}_{args.method}.json"
    dest.write_text(
        json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    for rule in ("fixed_0.5", "train_balanced", "platt_train"):
        item = out["multi_layer"]["rules"][rule]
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
    parser.add_argument("--layers", default="0,3")
    parser.add_argument("--method", default="block")
    parser.add_argument(
        "--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts"
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_multi_layer_sts16",
    )
    parser.add_argument(
        "--base-summary",
        type=Path,
        default=Path.home()
        / "trit-data/miniLM-sts/exp_untouched_sts16/summary.json",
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
    args.layers = [int(x) for x in args.layers.split(",") if x]
    if args.model not in MODELS:
        raise SystemExit(f"unknown model: {args.model}")
    if args.method not in METHODS:
        raise SystemExit(f"unknown method: {args.method}")
    if len(args.layers) < 2:
        raise SystemExit("--layers 至少需要两层")
    if args.mode == "run":
        run(args)
    else:
        summarize(args)


if __name__ == "__main__":
    main()
