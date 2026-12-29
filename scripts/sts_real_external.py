#!/usr/bin/env python3
"""真实 Transformer 前向的 STS14/STS15 外部回测（§28，探索性）。

复用 §27 冻结的 layer 3 query 三值矩阵与阈值，不重新训练或选阈值。
用法：
  python3 scripts/sts_real_external.py export --out-dir /path/to/exp_real_forward_external
  python3 scripts/sts_real_external.py evaluate --out-dir /path/to/exp_real_forward_external
  python3 scripts/sts_real_external.py summarize --out-dir /path/to/exp_real_forward_external
"""

from __future__ import annotations

import argparse
import json
import statistics
from pathlib import Path

import numpy as np
import torch

from datasets import load_dataset
from safetensors.torch import load_file

import sts_real_transformer as base
from sts_external_prereg import SEEDS, bootstrap_seed_ci, sign_test_p

ROOT = Path(__file__).resolve().parents[1]
MODEL_KEY = base.MODEL_KEY
LAYER = base.LAYER
QUERY = base.QUERY
DATASETS = {
    "sts14": ("mteb/sts14-sts", "test", "primary"),
    "sts15": ("mteb/sts15-sts", "test", "replication"),
}
DEFAULT_TRIT_DIR = Path.home() / "trit-data/miniLM-sts/exp_real_forward_sts16"


def _export(args: argparse.Namespace) -> None:
    tokenizer, model = base._load_model(args)
    args.out_dir.mkdir(parents=True, exist_ok=True)
    for name in [x for x in args.datasets.split(",") if x]:
        dataset, split, _ = DATASETS[name]
        rows = load_dataset(dataset, split=split)
        uniq, pairs, _vectors, _final, states = base._collect_split(
            model, tokenizer, rows, keep_tokens=True, collect_final=False
        )
        dest = args.out_dir / f"layer{LAYER}_tokens_{name}.pt"
        torch.save({"states": states, "pairs": pairs, "sentences": uniq}, dest)
        print(
            json.dumps(
                {"dataset": name, "pairs": len(pairs), "unique": len(uniq), "path": str(dest)},
                ensure_ascii=False,
            ),
            flush=True,
        )


def _load_tokens(out_dir: Path, name: str):
    payload = torch.load(
        out_dir / f"layer{LAYER}_tokens_{name}.pt", map_location="cpu", weights_only=False
    )
    return [item.float() for item in payload["states"]], payload["pairs"]


def _evaluate_one(model, states, pairs, threshold: float, weight: np.ndarray, row_scale: np.ndarray):
    base._patch_query(model, weight)
    embed = base._tail_embed(model, states)
    pair_idx = base._pair_arrays(pairs)
    return base._evaluate_embedding(embed, pair_idx[:2], threshold, pair_idx[2], pair_idx[3])


def _evaluate(args: argparse.Namespace) -> None:
    protocol = json.loads((args.trit_dir / "protocol.json").read_text(encoding="utf-8"))
    threshold = float(protocol["real_threshold"])
    tokenizer, model = base._load_model(args)
    del tokenizer
    state = load_file(str(args.safetensors))
    original_query = state[QUERY].numpy().astype(np.float32)
    baseline_trits, row_scale = base._trit_rows(original_query)
    baseline_weight = baseline_trits.astype(np.float32) * row_scale[:, None]
    methods = [x for x in args.methods.split(",") if x]
    for name in [x for x in args.datasets.split(",") if x]:
        states, pairs = _load_tokens(args.out_dir, name)
        reference = _evaluate_one(model, states, pairs, threshold, original_query, row_scale)
        (args.out_dir / f"{name}_real_reference.json").write_text(
            json.dumps(
                {"dataset": name, "layer": LAYER, "reference": "original f32 layer 3 query", **reference},
                ensure_ascii=False,
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
        baseline = _evaluate_one(model, states, pairs, threshold, baseline_weight, row_scale)
        (args.out_dir / f"{name}_real_baseline.json").write_text(
            json.dumps(
                {"dataset": name, "layer": LAYER, "baseline": "row-absmean tritized layer 3 query", **baseline},
                ensure_ascii=False,
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
        print(
            f"{name} baseline T={threshold:.2f}: wrong={baseline['metrics']['train_threshold']['wrong']} "
            f"bal={baseline['metrics']['train_threshold']['balanced_accuracy']:.4f} "
            f"pos={baseline['metrics']['train_threshold']['positive_rate']:.4f}",
            flush=True,
        )
        for method in methods:
            for seed in SEEDS:
                trit_path = args.trit_dir / f"sts16_{MODEL_KEY}_layer{LAYER}_{method}_s{seed}.trits"
                trits = np.fromfile(trit_path, dtype=np.int8)
                if trits.size != 384 * 384:
                    raise SystemExit(f"bad trits shape: {trit_path}")
                trits = trits.reshape(384, 384)
                if not np.isin(trits, [-1, 0, 1]).all():
                    raise SystemExit(f"bad trit values: {trit_path}")
                changed = int(np.count_nonzero(trits != baseline_trits))
                weight = trits.astype(np.float32) * row_scale[:, None]
                item = _evaluate_one(model, states, pairs, threshold, weight, row_scale)
                merged = {
                    "dataset": name,
                    "layer": LAYER,
                    "method": method,
                    "seed": seed,
                    "changed_trits": changed,
                    **item,
                }
                dest = args.out_dir / f"{name}_real_eval_{method}_s{seed}.json"
                dest.write_text(json.dumps(merged, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
                print(
                    f"{name} {method}/s{seed}: wrong {baseline['metrics']['train_threshold']['wrong']}->"
                    f"{item['metrics']['train_threshold']['wrong']}",
                    flush=True,
                )


def _stats(base_wrong: list[int], final_wrong: list[int], base_bal: list[float], final_bal: list[float], base_pos: list[float], final_pos: list[float]) -> dict:
    improvements = [b - f for b, f in zip(base_wrong, final_wrong)]
    return {
        "baseline_wrong_mean": statistics.mean(base_wrong),
        "final_wrong_mean": statistics.mean(final_wrong),
        "improvement_mean": statistics.mean(improvements),
        "improvement_ci95": bootstrap_seed_ci(improvements),
        "sign_test_p": sign_test_p(improvements),
        "improved_seeds": sum(x > 0 for x in improvements),
        "flat_seeds": sum(x == 0 for x in improvements),
        "regressed_seeds": sum(x < 0 for x in improvements),
        "baseline_balanced_accuracy_mean": statistics.mean(base_bal),
        "final_balanced_accuracy_mean": statistics.mean(final_bal),
        "baseline_positive_rate_mean": statistics.mean(base_pos),
        "final_positive_rate_mean": statistics.mean(final_pos),
    }


def _summarize(args: argparse.Namespace) -> None:
    protocol = json.loads((args.trit_dir / "protocol.json").read_text(encoding="utf-8"))
    threshold = float(protocol["real_threshold"])
    methods = [x for x in args.methods.split(",") if x]
    summary = {"protocol": protocol, "datasets": {}, "sources": {"trit_dir": str(args.trit_dir)}}
    for name in [x for x in args.datasets.split(",") if x]:
        baseline = json.loads((args.out_dir / f"{name}_real_baseline.json").read_text(encoding="utf-8"))
        reference = json.loads((args.out_dir / f"{name}_real_reference.json").read_text(encoding="utf-8"))
        base_t = baseline["metrics"]["train_threshold"]
        base_05 = baseline["metrics"]["fixed_0.5"]
        ds_out = {
            "baseline_metrics": baseline["metrics"],
            "baseline_correlations": baseline["correlations"],
            "reference_f32": {
                "metrics": reference["metrics"],
                "correlations": reference["correlations"],
            },
            "methods": {},
        }
        for method in methods:
            items = []
            for seed in SEEDS:
                path = args.out_dir / f"{name}_real_eval_{method}_s{seed}.json"
                if not path.is_file():
                    raise SystemExit(f"missing {path}")
                items.append((seed, json.loads(path.read_text(encoding="utf-8"))))
            real_t = _stats(
                [base_t["wrong"]] * len(items),
                [item[1]["metrics"]["train_threshold"]["wrong"] for item in items],
                [base_t["balanced_accuracy"]] * len(items),
                [item[1]["metrics"]["train_threshold"]["balanced_accuracy"] for item in items],
                [base_t["positive_rate"]] * len(items),
                [item[1]["metrics"]["train_threshold"]["positive_rate"] for item in items],
            )
            real_05 = _stats(
                [base_05["wrong"]] * len(items),
                [item[1]["metrics"]["fixed_0.5"]["wrong"] for item in items],
                [base_05["balanced_accuracy"]] * len(items),
                [item[1]["metrics"]["fixed_0.5"]["balanced_accuracy"] for item in items],
                [base_05["positive_rate"]] * len(items),
                [item[1]["metrics"]["fixed_0.5"]["positive_rate"] for item in items],
            )
            seeds_json = [
                {
                    "seed": seed,
                    "changed_trits": item["changed_trits"],
                    "baseline_wrong": base_t["wrong"],
                    "final_wrong": item["metrics"]["train_threshold"]["wrong"],
                    "improvement": base_t["wrong"] - item["metrics"]["train_threshold"]["wrong"],
                    "final_balanced_accuracy": item["metrics"]["train_threshold"]["balanced_accuracy"],
                    "final_positive_rate": item["metrics"]["train_threshold"]["positive_rate"],
                    "fixed_0.5_final_wrong": item["metrics"]["fixed_0.5"]["wrong"],
                    "pearson": item["correlations"]["pearson"],
                    "spearman": item["correlations"]["spearman"],
                }
                for seed, item in items
            ]
            grid_rows = []
            for index, row in enumerate(baseline["grid"]):
                grid_rows.append(
                    {
                        "threshold": row["threshold"],
                        "baseline_wrong": row["wrong"],
                        "final_wrong_mean": statistics.mean(
                            item[1]["grid"][index]["wrong"] for item in items
                        ),
                    }
                )
            ds_out["methods"][method] = {
                "rules": {"train_threshold": real_t, "fixed_0.5": real_05},
                "grid_means": grid_rows,
                "correlations_mean": {
                    "pearson": statistics.mean(item[1]["correlations"]["pearson"] for item in items),
                    "spearman": statistics.mean(item[1]["correlations"]["spearman"] for item in items),
                },
                "seeds": seeds_json,
            }
            print(
                f"{name}/{method}: T={threshold:.2f} wrong {real_t['baseline_wrong_mean']:.1f}->"
                f"{real_t['final_wrong_mean']:.1f} d={real_t['improvement_mean']:+.1f} "
                f"wins={real_t['improved_seeds']}/{real_t['flat_seeds']}/{real_t['regressed_seeds']} "
                f"p={real_t['sign_test_p']:.4f} bal {real_t['baseline_balanced_accuracy_mean']:.4f}->"
                f"{real_t['final_balanced_accuracy_mean']:.4f}; "
                f"fixed0.5 d={real_05['improvement_mean']:+.1f} "
                f"wins={real_05['improved_seeds']}/{real_05['flat_seeds']}/{real_05['regressed_seeds']}"
            )
        summary["datasets"][name] = ds_out
    dest = args.out_dir / "summary_real_forward_external.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {dest}")


def self_test() -> int:
    scores = np.asarray([0.9, 0.4, 0.8])
    labels = np.asarray([True, False, True])
    assert base._metrics(scores, labels, 0.5)["wrong"] == 0
    assert base._wrong_for_threshold(scores, labels, 0.9) == 1
    print("sts_real_external self-test ok")
    return 0


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["export", "evaluate", "summarize"])
    parser.add_argument("--out-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts/exp_real_forward_external")
    parser.add_argument("--trit-dir", type=Path, default=DEFAULT_TRIT_DIR)
    parser.add_argument("--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts")
    parser.add_argument("--safetensors", type=Path, default=None)
    parser.add_argument("--snapshot", type=Path, default=None)
    parser.add_argument("--datasets", default="sts14,sts15")
    parser.add_argument("--methods", default="block,lowrank")
    args = parser.parse_args()
    if args.safetensors is None:
        args.safetensors = args.data_dir / "all-MiniLM-L6-v2.safetensors"
    if args.mode == "export":
        _export(args)
    elif args.mode == "evaluate":
        _evaluate(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
