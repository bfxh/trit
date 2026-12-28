#!/usr/bin/env python3
"""STS16 层源扫描（§22）：把编辑矩阵从 layer 0 换到同模型其他 layer 的 query 权重。

只改变 `--query` 指向的 384×384 矩阵，不改变数据、方法、seed、超参或阈值网格；
用来检验 §18–§20 的 layer 0 结论是否只是因为 layer 0 特殊，为后续多层联合编辑
提供层源先验。STS16 已暴露，本节是探索性扫描，不是未触碰确认。

用法：
  python3 scripts/sts_layer_scan.py run --model l6 --layers 1,2,3,4,5 --method block
  python3 scripts/sts_layer_scan.py summarize --model l6 --layers 1,2,3,4,5 --method block
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import subprocess
from pathlib import Path

from sts_external_prereg import METHODS, SEEDS
from sts_untouched_external import (
    GRID,
    MODELS,
    RULES_EXT,
    aggregate_extended,
)

ROOT = Path(__file__).resolve().parents[1]


def _run_one(
    out_dir: Path, args: argparse.Namespace, layer: int, seed: int
) -> str:
    out = out_dir / f"sts16_{args.model}_layer{layer}_{args.method}_s{seed}.json"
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
        f"encoder.layer.{layer}.attention.self.query.weight",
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
    return f"ran layer{layer}/{args.model}/{args.method}/seed={seed}: {out}"


def run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    jobs = [(layer, seed) for layer in args.layers for seed in SEEDS]
    if args.workers <= 1:
        for layer, seed in jobs:
            print(_run_one(args.out_dir, args, layer, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [
            pool.submit(_run_one, args.out_dir, args, layer, seed)
            for layer, seed in jobs
        ]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def summarize(args: argparse.Namespace) -> None:
    base = json.loads(args.base_summary.read_text(encoding="utf-8"))
    out: dict[str, object] = {
        "protocol": {
            "dataset": "mteb/sts16-sts:test",
            "model": args.model,
            "method": args.method,
            "layers": args.layers,
            "grid": list(GRID),
            "seeds": list(SEEDS),
            "rules": list(RULES_EXT),
        },
        "layers": {},
    }
    for layer in [0, *args.layers]:
        if layer == 0:
            data = base["models"][args.model][args.method]
        else:
            data = aggregate_extended(
                args.out_dir,
                "sts16",
                args.method,
                model_prefix=f"{args.model}_layer{layer}",
            )
        item = data["rules"]["fixed_0.5"]
        out["layers"][str(layer)] = {
            "pairs": data["pairs"],
            "fixed_0.5": item,
            "all_rules": {
                rule: {
                    key: data["rules"][rule][key]
                    for key in (
                        "improvement_mean",
                        "improvement_ci95",
                        "sign_test_p",
                        "improved_seeds",
                        "flat_seeds",
                        "regressed_seeds",
                        "final_balanced_accuracy_mean",
                        "final_positive_rate_mean",
                    )
                }
                for rule in RULES_EXT
            },
        }
        print(
            f"layer {layer}: wrong {item['baseline_wrong_mean']:.1f}"
            f"->{item['final_wrong_mean']:.1f} d={item['improvement_mean']:+.1f}"
            f" wins={item['improved_seeds']}/{item['flat_seeds']}/{item['regressed_seeds']}"
            f" bal {item['baseline_balanced_accuracy_mean']:.4f}"
            f"->{item['final_balanced_accuracy_mean']:.4f}"
            f" pos {item['final_positive_rate_mean']:.3f}"
        )
    dest = args.out_dir / f"summary_{args.model}_{args.method}.json"
    dest.write_text(
        json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"wrote {dest}")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["run", "summarize"])
    parser.add_argument("--model", default="l6")
    parser.add_argument("--layers", default="1,2,3,4,5")
    parser.add_argument("--method", default="block")
    parser.add_argument(
        "--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts"
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_layer_scan_sts16",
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
    if args.mode == "run":
        run(args)
    else:
        summarize(args)


if __name__ == "__main__":
    main()
