#!/usr/bin/env python3
"""类别加权结构编辑探索（§21）：positive 配对权重 = n_neg/n_pos。

§18 的 block/lowrank 训练对全部 train 配对使用等权对称 margin loss，而 STS-B
train 的 positive 比例只有 24.5%。本脚本在完全相同的模型、方法、seed、网格与
超参下，仅把 positive 配对损失权重设为 `n_neg/n_pos = 4343/1406`（两类总权重
相等），检验编辑后 fixed 0.5 的 balanced accuracy 偏斜是否来自损失类别不均衡。
STS16 已暴露且 seed 7 单点试点此前查看过，所以本实验是探索性复核，不是新的
未触碰确认。

用法：
  python3 scripts/sts_class_balanced.py run --out-dir /path/to/exp_class_balanced_sts16
  python3 scripts/sts_class_balanced.py summarize --out-dir ... --base-summary ...
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import statistics
import subprocess
from pathlib import Path

from sts_external_prereg import METHODS, SEEDS, bootstrap_seed_ci, sign_test_p
from sts_untouched_external import (
    GRID,
    MODELS,
    QUERY,
    RULES_EXT,
    aggregate_extended,
)

ROOT = Path(__file__).resolve().parents[1]
POSITIVE_WEIGHT = 4343.0 / 1406.0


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
        "--positive-weight",
        f"{POSITIVE_WEIGHT:.6f}",
        "--eval-thresholds",
        ",".join(f"{x:.2f}" for x in GRID),
        "--out",
        str(out),
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL)
    return f"ran balanced sts16/{model}/{method}/seed={seed}: {out}"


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


def _comparison(
    weighted: dict, unweighted: dict, rule: str
) -> dict:
    w_items = [entry["final"][rule] for entry in weighted["seed_evaluations"]]
    u_items = [entry["final"][rule] for entry in unweighted["seed_evaluations"]]
    wrong_diff = [u["wrong"] - w["wrong"] for u, w in zip(u_items, w_items)]
    bal_diff = [
        w["balanced_accuracy"] - u["balanced_accuracy"]
        for u, w in zip(u_items, w_items)
    ]
    pos_diff = [
        w["positive_rate"] - u["positive_rate"]
        for u, w in zip(u_items, w_items)
    ]
    return {
        "weighted_final_wrong_mean": statistics.mean(x["wrong"] for x in w_items),
        "unweighted_final_wrong_mean": statistics.mean(x["wrong"] for x in u_items),
        "wrong_diff_unweighted_minus_weighted_mean": statistics.mean(wrong_diff),
        "wrong_diff_ci95": bootstrap_seed_ci(wrong_diff),
        "wrong_diff_sign_test_p": sign_test_p(wrong_diff),
        "wrong_diff_improved_seeds": sum(x > 0 for x in wrong_diff),
        "wrong_diff_final_ties": sum(x == 0 for x in wrong_diff),
        "weighted_final_balanced_accuracy_mean": statistics.mean(
            x["balanced_accuracy"] for x in w_items
        ),
        "unweighted_final_balanced_accuracy_mean": statistics.mean(
            x["balanced_accuracy"] for x in u_items
        ),
        "bal_diff_weighted_minus_unweighted_mean": statistics.mean(bal_diff),
        "bal_diff_ci95": bootstrap_seed_ci(bal_diff),
        "bal_diff_sign_test_p": sign_test_p(bal_diff),
        "bal_diff_improved_seeds": sum(x > 0 for x in bal_diff),
        "bal_diff_final_ties": sum(x == 0 for x in bal_diff),
        "weighted_final_positive_rate_mean": statistics.mean(
            x["positive_rate"] for x in w_items
        ),
        "unweighted_final_positive_rate_mean": statistics.mean(
            x["positive_rate"] for x in u_items
        ),
        "pos_diff_weighted_minus_unweighted_mean": statistics.mean(pos_diff),
    }


def summarize(out_dir: Path, base_summary: Path, models: list[str]) -> None:
    base = json.loads(base_summary.read_text(encoding="utf-8"))
    summary: dict[str, object] = {
        "protocol": {
            "dataset": "mteb/sts16-sts:test",
            "positive_weight": POSITIVE_WEIGHT,
            "pairs_weight_derivation": "4343 negative / 1406 positive train pairs",
            "grid": list(GRID),
            "seeds": list(SEEDS),
            "rules": list(RULES_EXT),
            "models": {key: MODELS[key] for key in models},
        },
        "models": {},
    }
    models_out: dict[str, object] = {}
    for model in models:
        models_out[model] = {}
        for method in ["block", "lowrank"]:
            data = aggregate_extended(out_dir, "sts16", method, model_prefix=model)
            comparison = {
                rule: _comparison(
                    data, base["models"][model][method], rule
                )
                for rule in RULES_EXT
            }
            data["comparison"] = comparison
            models_out[model][method] = data
            print(f"== weighted sts16/{model}/{method} ==")
            for rule in ("fixed_0.5", "train_balanced", "platt_train"):
                item = data["rules"][rule]
                cmp = comparison[rule]
                print(
                    f"  {rule:14s} final_wrong {cmp['unweighted_final_wrong_mean']:.1f}"
                    f"->{cmp['weighted_final_wrong_mean']:.1f}"
                    f" diff={cmp['wrong_diff_unweighted_minus_weighted_mean']:+.1f}"
                    f" wins={cmp['wrong_diff_improved_seeds']}/10"
                    f" bal {cmp['unweighted_final_balanced_accuracy_mean']:.4f}"
                    f"->{cmp['weighted_final_balanced_accuracy_mean']:.4f}"
                    f" diff={cmp['bal_diff_weighted_minus_unweighted_mean']:+.4f}"
                    f" balwins={cmp['bal_diff_improved_seeds']}/10"
                    f" pos {cmp['unweighted_final_positive_rate_mean']:.3f}"
                    f"->{cmp['weighted_final_positive_rate_mean']:.3f}"
                )
    summary["models"] = models_out
    dest = out_dir / "summary.json"
    dest.write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["run", "summarize"])
    parser.add_argument(
        "--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts"
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_class_balanced_sts16",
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
    if args.mode == "run":
        run(args)
    else:
        summarize(args.out_dir, args.base_summary, args.models)


if __name__ == "__main__":
    main()
