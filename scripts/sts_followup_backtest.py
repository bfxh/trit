#!/usr/bin/env python3
"""STS14/STS15 探索性回测：layer 3 block 与类别加权 lowrank。

复用 STS16 §21/§22 已冻结的方法参数、seed 与 61 点阈值网格：
- layer3：把单层学生 query 从 layer 0 换到 layer 3（block，10 seeds）；
- weighted：layer 0 lowrank 使用 positive_weight = 4343/1406。
STS14/STS15 标签此前已暴露，本脚本只做探索性复核，不是新的未触碰确认。

用法：
  python3 scripts/sts_followup_backtest.py run --dataset sts14 --model l6 --kind layer3
  python3 scripts/sts_followup_backtest.py summarize --models l6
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
POSITIVE_WEIGHT = 4343.0 / 1406.0
EMB_DIR = {
    "l6": "prior_robust",
    "l12": "cross_backbone",
    "bge": "cross_family_bge",
}
OLD_SUMMARY = {
    "l6": "exp_prior_robust",
    "l12": "exp_cross_backbone",
    "bge": "exp_cross_family_bge",
}
QUERY = "encoder.layer.{layer}.attention.self.query.weight"
KINDS = ("layer3", "weighted")


def _prefix(model: str, kind: str) -> str:
    return f"{model}_layer3" if kind == "layer3" else f"{model}_weighted"


def _run_one(
    out_dir: Path, args: argparse.Namespace, dataset: str, seed: int
) -> str:
    prefix = _prefix(args.model, args.kind)
    method = "lowrank" if args.kind == "weighted" else "block"
    out = out_dir / f"{dataset}_{prefix}_{method}_s{seed}.json"
    if out.is_file():
        return f"skip existing {out}"
    spec = MODELS[args.model]
    pairs = (
        args.data_dir
        / EMB_DIR[args.model]
        / f"{dataset}_embeddings.json"
    )
    train = (
        args.data_dir
        / "untouched_sts16"
        / f"{args.model}_sts_train_embeddings.json"
    )
    safetensors = args.data_dir / spec["safetensors"]
    layer = 3 if args.kind == "layer3" else 0
    cmd = [
        str(args.binary),
        "--pairs",
        str(pairs),
        "--safetensors",
        str(safetensors),
        "--query",
        QUERY.format(layer=layer),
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
    if args.kind == "weighted":
        cmd += ["--positive-weight", f"{POSITIVE_WEIGHT:.6f}"]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    return f"ran {args.kind} {dataset}/{args.model}/seed={seed}: {out}"


def run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    datasets = args.datasets
    jobs = [(dataset, seed) for dataset in datasets for seed in SEEDS]
    if args.workers <= 1:
        for dataset, seed in jobs:
            print(_run_one(args.out_dir, args, dataset, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [
            pool.submit(_run_one, args.out_dir, args, dataset, seed)
            for dataset, seed in jobs
        ]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def _stats(data: dict) -> dict:
    rules = {}
    for rule in RULES_EXT:
        if rule not in data["rules"]:
            continue
        item = data["rules"][rule]
        rules[rule] = {
            key: item.get(key)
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
                "final_ece_mean",
                "final_brier_mean",
            )
        }
    return {
        "pairs": data["pairs"],
        "positive_test": data["positive_test"],
        "rules": rules,
    }


def _pair_compare(treat: dict, ref: dict) -> dict:
    t_items = [entry["final"]["fixed_0.5"] for entry in treat["seed_evaluations"]]
    r_items = [entry["final"]["fixed_0.5"] for entry in ref["seed_evaluations"]]
    wrong_diff = [t["wrong"] - r["wrong"] for t, r in zip(t_items, r_items)]
    bal_diff = [
        t["balanced_accuracy"] - r["balanced_accuracy"]
        for t, r in zip(t_items, r_items)
    ]
    return {
        "treat_final_wrong_mean": statistics.mean(x["wrong"] for x in t_items),
        "ref_final_wrong_mean": statistics.mean(x["wrong"] for x in r_items),
        "wrong_diff_treat_minus_ref_mean": statistics.mean(wrong_diff),
        "treat_better_wrong_seeds": sum(x < 0 for x in wrong_diff),
        "treat_final_balanced_accuracy_mean": statistics.mean(
            x["balanced_accuracy"] for x in t_items
        ),
        "ref_final_balanced_accuracy_mean": statistics.mean(
            x["balanced_accuracy"] for x in r_items
        ),
        "bal_diff_treat_minus_ref_mean": statistics.mean(bal_diff),
        "treat_better_bal_seeds": sum(x > 0 for x in bal_diff),
    }


def summarize(args: argparse.Namespace) -> None:
    out: dict[str, object] = {
        "protocol": {
            "datasets": args.datasets,
            "models": args.models,
            "seeds": list(SEEDS),
            "grid": list(GRID),
            "rules": list(RULES_EXT),
            "positive_weight": POSITIVE_WEIGHT,
            "note": "exploratory backtest: STS14/STS15 labels already exposed",
        },
        "results": {},
    }
    for dataset in args.datasets:
        out["results"][dataset] = {}
        for model in args.models:
            old = json.loads(
                (args.data_dir / OLD_SUMMARY[model] / "summary.json").read_text(
                    encoding="utf-8"
                )
            )["datasets"][dataset]
            entry: dict[str, object] = {}
            l3 = aggregate_extended(
                args.out_dir, dataset, "block", model_prefix=f"{model}_layer3"
            )
            entry["layer3_block"] = {
                **_stats(l3),
                "vs_layer0_block": _pair_compare(l3, old["block"]),
            }
            wl = aggregate_extended(
                args.out_dir, dataset, "lowrank", model_prefix=f"{model}_weighted"
            )
            entry["weighted_lowrank"] = {
                **_stats(wl),
                "vs_unweighted_lowrank": _pair_compare(wl, old["lowrank"]),
            }
            entry["reference_layer0_block"] = _stats(old["block"])
            entry["reference_unweighted_lowrank"] = _stats(old["lowrank"])
            out["results"][dataset][model] = entry
            l3f = entry["layer3_block"]["rules"]["fixed_0.5"]
            wlf = entry["weighted_lowrank"]["rules"]["fixed_0.5"]
            print(f"== {dataset}/{model} fixed_0.5 ==")
            for label, r in (("layer3 block", l3f), ("weighted lowrank", wlf)):
                print(
                    f"  {label}: base {r['baseline_wrong_mean']:.1f} -> final {r['final_wrong_mean']:.1f}"
                    f" d {r['improvement_mean']:+.1f}"
                    f" wins {r['improved_seeds']}/{r['flat_seeds']}/{r['regressed_seeds']}"
                    f" bal {r['baseline_balanced_accuracy_mean']:.4f}"
                    f"->{r['final_balanced_accuracy_mean']:.4f}"
                )
    dest = args.out_dir / "summary.json"
    dest.write_text(
        json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"wrote {dest}")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["run", "summarize"])
    parser.add_argument("--kind", choices=KINDS, default="layer3")
    parser.add_argument("--datasets", default="sts14,sts15")
    parser.add_argument(
        "--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts"
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_followup_backtest",
    )
    parser.add_argument(
        "--binary",
        type=Path,
        default=ROOT / "target/release/examples/sts_beam_loop",
    )
    parser.add_argument("--model", default="l6")
    parser.add_argument("--models", default="l6")
    parser.add_argument("--workers", type=int, default=1)
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    args.datasets = [x for x in args.datasets.split(",") if x]
    args.models = [x for x in args.models.split(",") if x]
    if args.model not in MODELS:
        raise SystemExit(f"unknown model: {args.model}")
    for name in args.models:
        if name not in MODELS:
            raise SystemExit(f"unknown model: {name}")
    if args.mode == "run":
        run(args)
    else:
        summarize(args)


if __name__ == "__main__":
    main()
