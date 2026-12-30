#!/usr/bin/env python3
"""未触碰 STS17/STS22 上的每模型 train 阈值校准预注册复验（§33，L6，探索性预注册）。

§32 的 post-hoc 分析发现：在 STS-B train 上为每个最终 seed 模型各自按
「0.50–0.95 步长 0.01 网格最小 train wrong，平手取最接近 0.80 再取低」重选
阈值后，layer 3 Q/K/V/O 端到端 lowrank 编辑在已暴露的 STS16/STS14/STS15 上
10/10 改善。该规则从未在未触碰数据集上验证。本节在运行任何新数据集推理
之前先写入协议（文档 §33），再在三个项目从未使用过的数据集上复验：

  - 主集 sts17：mteb/sts17-crosslingual-sts en-en test（250 对，41 正）
  - 重复集 sts22：mteb/sts22-crosslingual-sts en test（197 对，73 正）
  - 探索集 biosses：mteb/biosses-sts test（100 对，5 正，仅描述性）

冻结模型为 §32 的 20 个三值矩阵与 20 个 train 校准阈值，不重训、不重选。

用法：
  python3 scripts/sts_real_untouched_calib.py export
  python3 scripts/sts_real_untouched_calib.py evaluate
  python3 scripts/sts_real_untouched_calib.py summarize
"""

from __future__ import annotations

import argparse
import json
import statistics
from pathlib import Path

import numpy as np
import torch
from datasets import load_dataset

import sts_real_joint_qkvo as prev
from sts_external_prereg import SEEDS

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = Path.home() / "trit-data/miniLM-sts"
OUT_DIR = DATA_DIR / "exp_real_untouched_calib"
E2E_DIR = DATA_DIR / "exp_real_fullmodel_e2e"
MODEL = prev.base.MODEL
METHODS = ("block", "lowrank")
THRESHOLD_BASELINE = 0.89
DATASETS = {
    "sts17": {
        "hub": "mteb/sts17-crosslingual-sts",
        "config": "en-en",
        "split": "test",
        "role": "primary",
        "pairs": 250,
        "positive": 41,
    },
    "sts22": {
        "hub": "mteb/sts22-crosslingual-sts",
        "config": "en",
        "split": "test",
        "role": "replication",
        "pairs": 197,
        "positive": 73,
    },
    "biosses": {
        "hub": "mteb/biosses-sts",
        "config": None,
        "split": "test",
        "role": "exploratory",
        "pairs": 100,
        "positive": 5,
    },
}


def _protocol_spec() -> dict:
    thresholds = {}
    for method in METHODS:
        thresholds[method] = {}
        for seed in SEEDS:
            path = E2E_DIR / f"e2e_train_calib_{method}_s{seed}.json"
            calib = json.loads(path.read_text(encoding="utf-8"))
            thresholds[method][str(seed)] = float(calib["threshold"])
    return {
        "section": 33,
        "model": MODEL,
        "layer": 3,
        "datasets": {
            name: {
                "hub": spec["hub"],
                "config": spec["config"],
                "split": spec["split"],
                "role": spec["role"],
                "pairs": spec["pairs"],
                "positive": spec["positive"],
            }
            for name, spec in DATASETS.items()
        },
        "positive_rule": "score >= 4.0",
        "threshold_baseline": THRESHOLD_BASELINE,
        "calibrated_thresholds": thresholds,
        "calibration_rule": "per-model argmin of STS-B train wrong over 0.50-0.95 step 0.01 grid; tie closest to 0.80 then lower",
        "frozen_trits": "exp_real_fullmodel_e2e/e2e_qkvo_{method}_s{seed}.trits (4x384x384 int8, layer 3 Q/K/V/O)",
        "primary_endpoint": "sts17 lowrank: wrong(baseline@0.89) - wrong(final@T(seed))",
        "note": "pre-registered before any inference on the three untouched datasets; exploratory external replication of the §32 post-hoc train-threshold calibration",
    }


def _load_rows(name: str) -> list[dict]:
    spec = DATASETS[name]
    if spec["config"]:
        dataset = load_dataset(spec["hub"], spec["config"], split=spec["split"])
    else:
        dataset = load_dataset(spec["hub"], split=spec["split"])
    return [
        {"sentence1": row["sentence1"], "sentence2": row["sentence2"], "score": row["score"]}
        for row in dataset
    ]


def _export(args: argparse.Namespace) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol_path = args.out_dir / "protocol.json"
    if not protocol_path.is_file():
        protocol_path.write_text(
            json.dumps(_protocol_spec(), ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
    tokenizer, model = prev.base._load_model(
        argparse.Namespace(snapshot=None, safetensors=args.safetensors)
    )
    for name in [x for x in args.datasets.split(",") if x]:
        dest = args.out_dir / f"layer3_tokens_{name}.pt"
        if dest.is_file():
            print(f"skip existing {dest}", flush=True)
            continue
        rows = _load_rows(name)
        uniq, pairs, _vectors, _final, states = prev.base._collect_split(
            model, tokenizer, rows, keep_tokens=True, collect_final=False
        )
        positive = sum(1 for pair in pairs if pair["label"] == "positive")
        spec = DATASETS[name]
        if len(pairs) != spec["pairs"] or positive != spec["positive"]:
            raise SystemExit(
                f"dataset drift for {name}: pairs={len(pairs)} positive={positive} "
                f"(expected {spec['pairs']}/{spec['positive']})"
            )
        torch.save({"states": states, "pairs": pairs, "sentences": uniq}, dest)
        print(
            f"{name}: sentences={len(uniq)} pairs={len(pairs)} positive={positive} -> {dest}",
            flush=True,
        )


def _check_thresholds(protocol: dict) -> dict:
    thresholds = protocol["calibrated_thresholds"]
    for method in METHODS:
        for seed in SEEDS:
            path = E2E_DIR / f"e2e_train_calib_{method}_s{seed}.json"
            current = float(json.loads(path.read_text(encoding="utf-8"))["threshold"])
            if abs(current - float(thresholds[method][str(seed)])) > 1e-9:
                raise SystemExit(f"calibrated threshold drift {method}/s{seed}: {current}")
    return thresholds


def _evaluate(args: argparse.Namespace) -> None:
    protocol = json.loads((args.out_dir / "protocol.json").read_text(encoding="utf-8"))
    threshold = float(protocol["threshold_baseline"])
    thresholds = _check_thresholds(protocol)
    tokenizer, model, state = prev._load_model(args.safetensors)
    del tokenizer
    base_trits, scales = prev._baseline_mats(state)
    original = {key: state[name].numpy().astype(np.float32) for key, name in prev.MATRICES}
    for name in [x for x in args.datasets.split(",") if x]:
        payload = torch.load(
            args.out_dir / f"layer3_tokens_{name}.pt", map_location="cpu", weights_only=False
        )
        states = [item.float() for item in payload["states"]]
        pair_idx = prev.base._pair_arrays(payload["pairs"])
        indices = list(range(len(states)))
        with torch.no_grad():
            prev._patch(model, None, None, weights=original)
            ref = prev.base._evaluate_embedding(
                prev._embed_subset(model, states, indices, last_layer=5),
                pair_idx[:2],
                threshold,
                pair_idx[2],
                pair_idx[3],
            )
            prev._patch(model, base_trits, scales)
            baseline = prev.base._evaluate_embedding(
                prev._embed_subset(model, states, indices, last_layer=5),
                pair_idx[:2],
                threshold,
                pair_idx[2],
                pair_idx[3],
            )
        meta = {"dataset": name, "pairs": len(payload["pairs"]), "positive": int(pair_idx[2].sum())}
        (args.out_dir / f"calib_reference_{name}.json").write_text(
            json.dumps({**meta, **ref}, indent=2) + "\n", encoding="utf-8"
        )
        (args.out_dir / f"calib_baseline_{name}.json").write_text(
            json.dumps({**meta, **baseline}, indent=2) + "\n", encoding="utf-8"
        )
        print(
            f"{name} baseline T={threshold:.2f} wrong={baseline['metrics']['train_threshold']['wrong']} "
            f"bal={baseline['metrics']['train_threshold']['balanced_accuracy']:.4f} "
            f"f32_wrong={ref['metrics']['train_threshold']['wrong']}",
            flush=True,
        )
        for method in METHODS:
            for seed in SEEDS:
                stack = np.fromfile(
                    E2E_DIR / f"e2e_qkvo_{method}_s{seed}.trits", dtype=np.int8
                ).reshape(4, 384, 384)
                weights = {
                    key: stack[i].astype(np.float32) * scales[key][:, None]
                    for i, (key, _name) in enumerate(prev.MATRICES)
                }
                with torch.no_grad():
                    prev._patch(model, None, None, weights=weights)
                    item = prev.base._evaluate_embedding(
                        prev._embed_subset(model, states, indices, last_layer=5),
                        pair_idx[:2],
                        threshold,
                        pair_idx[2],
                        pair_idx[3],
                    )
                changed = {
                    key: int(np.count_nonzero(stack[i] != base_trits[key]))
                    for i, (key, _name) in enumerate(prev.MATRICES)
                }
                merged = {
                    **meta,
                    "method": method,
                    "seed": seed,
                    "threshold_calibrated": float(thresholds[method][str(seed)]),
                    "changed_trits": changed,
                    "changed_total": sum(changed.values()),
                    **item,
                }
                (args.out_dir / f"calib_eval_{name}_{method}_s{seed}.json").write_text(
                    json.dumps(merged, indent=2) + "\n", encoding="utf-8"
                )
                print(
                    f"{name} {method}/s{seed}: wrong@0.89 {baseline['metrics']['train_threshold']['wrong']}"
                    f"->{item['metrics']['train_threshold']['wrong']}",
                    flush=True,
                )


def _grid_row(item: dict, threshold: float) -> dict:
    target = round((threshold - 0.50) / 0.01)
    grid = item["grid"]
    if not 0 <= target < len(grid) or abs(grid[target]["threshold"] - threshold) > 1e-6:
        raise SystemExit(f"grid threshold mismatch: {threshold}")
    return grid[target]


def _summarize(args: argparse.Namespace) -> None:
    protocol = json.loads((args.out_dir / "protocol.json").read_text(encoding="utf-8"))
    baseline_threshold = float(protocol["threshold_baseline"])
    summary = {"protocol": protocol, "datasets": {}}
    for name in [x for x in args.datasets.split(",") if x]:
        baseline = json.loads(
            (args.out_dir / f"calib_baseline_{name}.json").read_text(encoding="utf-8")
        )
        reference = json.loads(
            (args.out_dir / f"calib_reference_{name}.json").read_text(encoding="utf-8")
        )
        base_t = baseline["metrics"]["train_threshold"]
        base_05 = baseline["metrics"]["fixed_0.5"]
        base_grid = baseline["grid"]
        ds_out = {
            "role": DATASETS[name]["role"],
            "pairs": baseline["pairs"],
            "positive": baseline["positive"],
            "baseline_threshold": baseline_threshold,
            "baseline_metrics": baseline["metrics"],
            "baseline_correlations": baseline["correlations"],
            "reference_f32": {
                "metrics": reference["metrics"],
                "correlations": reference["correlations"],
            },
            "methods": {},
        }
        for method in METHODS:
            items = []
            for seed in SEEDS:
                item = json.loads(
                    (args.out_dir / f"calib_eval_{name}_{method}_s{seed}.json").read_text(
                        encoding="utf-8"
                    )
                )
                items.append((seed, item))
            final_at_t, base_at_t = [], []
            final_frozen, base_frozen = [], []
            final_05, base_05_rows = [], []
            grid_means = []
            for seed, item in items:
                t_seed = float(item["threshold_calibrated"])
                final_at_t.append(_grid_row(item, t_seed))
                base_at_t.append(_grid_row(baseline, t_seed))
                final_frozen.append(item["metrics"]["train_threshold"])
                base_frozen.append(base_t)
                final_05.append(item["metrics"]["fixed_0.5"])
                base_05_rows.append(base_05)
            for index in range(len(base_grid)):
                grid_means.append(
                    {
                        "threshold": base_grid[index]["threshold"],
                        "baseline_wrong": base_grid[index]["wrong"],
                        "final_wrong_mean": statistics.mean(
                            item["grid"][index]["wrong"] for _seed, item in items
                        ),
                    }
                )
            calibrated = prev._stats(
                [base_t["wrong"]] * len(items),
                [row["wrong"] for row in final_at_t],
                [base_t["balanced_accuracy"]] * len(items),
                [row["balanced_accuracy"] for row in final_at_t],
                [base_t["positive_rate"]] * len(items),
                [row["positive_rate"] for row in final_at_t],
            )
            same_threshold = prev._stats(
                [row["wrong"] for row in base_at_t],
                [row["wrong"] for row in final_at_t],
                [row["balanced_accuracy"] for row in base_at_t],
                [row["balanced_accuracy"] for row in final_at_t],
                [row["positive_rate"] for row in base_at_t],
                [row["positive_rate"] for row in final_at_t],
            )
            frozen = prev._stats(
                [row["wrong"] for row in base_frozen],
                [row["wrong"] for row in final_frozen],
                [row["balanced_accuracy"] for row in base_frozen],
                [row["balanced_accuracy"] for row in final_frozen],
                [row["positive_rate"] for row in base_frozen],
                [row["positive_rate"] for row in final_frozen],
            )
            fixed_05 = prev._stats(
                [row["wrong"] for row in base_05_rows],
                [row["wrong"] for row in final_05],
                [row["balanced_accuracy"] for row in base_05_rows],
                [row["balanced_accuracy"] for row in final_05],
                [row["positive_rate"] for row in base_05_rows],
                [row["positive_rate"] for row in final_05],
            )
            seeds_json = [
                {
                    "seed": seed,
                    "threshold_calibrated": float(item["threshold_calibrated"]),
                    "changed_total": item["changed_total"],
                    "frozen_wrong": item["metrics"]["train_threshold"]["wrong"],
                    "calibrated_wrong": final_at_t[i]["wrong"],
                    "baseline_at_calibrated_wrong": base_at_t[i]["wrong"],
                    "calibrated_improvement": base_t["wrong"] - final_at_t[i]["wrong"],
                    "same_threshold_improvement": base_at_t[i]["wrong"] - final_at_t[i]["wrong"],
                    "calibrated_balanced_accuracy": final_at_t[i]["balanced_accuracy"],
                    "calibrated_positive_rate": final_at_t[i]["positive_rate"],
                    "pearson": item["correlations"]["pearson"],
                    "spearman": item["correlations"]["spearman"],
                }
                for i, (seed, item) in enumerate(items)
            ]
            entry = {
                "calibrated": calibrated,
                "same_threshold": same_threshold,
                "frozen_threshold": frozen,
                "fixed_0.5": fixed_05,
                "thresholds_mean": statistics.mean(
                    float(item["threshold_calibrated"]) for _seed, item in items
                ),
                "correlations_mean": {
                    "pearson": statistics.mean(
                        item["correlations"]["pearson"] for _seed, item in items
                    ),
                    "spearman": statistics.mean(
                        item["correlations"]["spearman"] for _seed, item in items
                    ),
                },
                "seeds": seeds_json,
                "grid_means": grid_means,
            }
            ds_out["methods"][method] = entry
            print(
                f"{name}/{method}: calibrated {calibrated['baseline_wrong_mean']:.1f}->"
                f"{calibrated['final_wrong_mean']:.1f} d={calibrated['improvement_mean']:+.1f} "
                f"w/t/l={calibrated['improved_seeds']}/{calibrated['flat_seeds']}/"
                f"{calibrated['regressed_seeds']} p={calibrated['sign_test_p']:.4f} | "
                f"same_threshold d={same_threshold['improvement_mean']:+.1f} "
                f"w/t/l={same_threshold['improved_seeds']}/{same_threshold['flat_seeds']}/"
                f"{same_threshold['regressed_seeds']} p={same_threshold['sign_test_p']:.4f} | "
                f"frozen d={frozen['improvement_mean']:+.1f}",
                flush=True,
            )
        summary["datasets"][name] = ds_out
    dest = args.out_dir / "summary_untouched_calib.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {dest}", flush=True)


def self_test() -> int:
    assert THRESHOLD_BASELINE == 0.89
    item = {"grid": [{"threshold": round(0.50 + 0.01 * i, 2), "wrong": i} for i in range(46)]}
    assert _grid_row(item, 0.89)["wrong"] == 39
    try:
        _grid_row(item, 0.505)
    except SystemExit:
        pass
    else:
        raise AssertionError("grid threshold mismatch not detected")
    print("sts_real_untouched_calib self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["export", "evaluate", "summarize", "self-test"])
    parser.add_argument("--out-dir", type=Path, default=OUT_DIR)
    parser.add_argument("--safetensors", type=Path, default=DATA_DIR / "all-MiniLM-L6-v2.safetensors")
    parser.add_argument("--datasets", default="sts17,sts22,biosses")
    return parser.parse_args()


def main() -> None:
    args = _parse_args()
    if args.mode == "self-test":
        raise SystemExit(self_test())
    if args.mode == "export":
        _export(args)
    elif args.mode == "evaluate":
        _evaluate(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()