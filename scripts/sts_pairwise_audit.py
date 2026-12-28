#!/usr/bin/env python3
"""STS14/STS15 已有冻结 run 的逐对显著性与多重比较闭环审计（§19）。

协议冻结于 `docs/research/WSP-REAL-STS-TASK-LOOP.md` 第 19 节。只读取 3 个模型
× STS14/STS15 × block/lowrank × 10 seeds 的既有报告与 summary，不新增训练。
对每个 model×dataset×method×rule：

- 以 pair 为单位的 10-seed 平均 wrong 改善做符号翻转置换检验（20,000 次，
  seed 1901）与 pair cluster bootstrap 95% CI（20,000 次，seed 1902）；
- 每个 seed 做精确 McNemar 检验，并给出合并 discordant 计数的描述性 p；
- 对 fixed_0.5 的 12 个主检验做 Holm/BH，对全部 5 规则×12 的 60 个次检验做
  Holm/BH；
- 在同数据集、同方法、同 seed 下比较 3 个模型对的 fixed_0.5 改善差，做精确
  配对符号翻转（2^10 符号）并做 12 个比较的 Holm 校正。

用法：
  python3 scripts/sts_pairwise_audit.py --out /path/to/pairwise_audit/audit.json
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import numpy as np

from sts_external_prereg import SEEDS
from sts_prior_robust import RULES

ROOT = Path(__file__).resolve().parents[1]
DATA_ROOT = Path.home() / "trit-data/miniLM-sts"
EXPERIMENTS = {
    "l6": DATA_ROOT / "exp_prior_robust",
    "l12": DATA_ROOT / "exp_cross_backbone",
    "bge": DATA_ROOT / "exp_cross_family_bge",
}
DATASETS = ("sts14", "sts15")
METHODS = ("block", "lowrank")
PERMUTATION_DRAWS = 20000
PERMUTATION_SEED = 1901
BOOTSTRAP_DRAWS = 20000
BOOTSTRAP_SEED = 1902


def parse_score(text: str) -> tuple[int, int, int]:
    dot, na2, nb2 = text.split(",")
    return int(dot), int(na2), int(nb2)


def pred_exact(records: list[tuple[int, int, int]], threshold: float) -> np.ndarray:
    arr = np.asarray(records, dtype=np.int64)
    dot = arr[:, 0].astype(np.float64)
    na2 = arr[:, 1].astype(np.float64)
    nb2 = arr[:, 2].astype(np.float64)
    return (dot > 0) & (
        dot * dot >= (float(threshold) * float(threshold) * na2) * nb2
    )


def exact_mcnemar_p(b: int, c: int) -> float:
    n = b + c
    if n == 0:
        return 1.0
    k = min(b, c)
    log_terms = [
        math.lgamma(n + 1)
        - math.lgamma(i + 1)
        - math.lgamma(n - i + 1)
        - n * math.log(2.0)
        for i in range(k + 1)
    ]
    peak = max(log_terms)
    tail = math.exp(peak) * sum(math.exp(value - peak) for value in log_terms)
    return min(1.0, 2.0 * tail)


def sign_flip_p(values: np.ndarray, draws: int, seed: int) -> float:
    values = np.asarray(values, dtype=np.float32)
    observed = abs(float(values.sum()))
    rng = np.random.default_rng(seed)
    count = 0
    batch = 500
    remaining = draws
    while remaining > 0:
        size = min(batch, remaining)
        signs = rng.integers(0, 2, size=(size, len(values)), dtype=np.int8) * 2 - 1
        totals = signs.astype(np.float32) @ values
        count += int(np.sum(np.abs(totals) >= observed - 1e-6))
        remaining -= size
    return (count + 1) / (draws + 1)


def cluster_bootstrap_ci(values: np.ndarray, draws: int, seed: int) -> list[float]:
    values = np.asarray(values, dtype=np.float32)
    n = len(values)
    rng = np.random.default_rng(seed)
    means = []
    batch = 500
    remaining = draws
    while remaining > 0:
        size = min(batch, remaining)
        indices = rng.integers(0, n, size=(size, n), dtype=np.int32)
        means.append(values[indices].mean(axis=1))
        remaining -= size
    all_means = np.concatenate(means)
    return [
        float(np.percentile(all_means, 2.5)),
        float(np.percentile(all_means, 97.5)),
    ]


def exact_paired_sign_flip(diffs: list[int | float]) -> float:
    values = [float(value) for value in diffs]
    observed = abs(sum(values))
    count = 0
    for mask in range(1 << len(values)):
        total = 0.0
        for index, value in enumerate(values):
            total += value if (mask >> index) & 1 else -value
        if abs(total) >= observed - 1e-9:
            count += 1
    return count / (1 << len(values))


def adjust(p_values: list[float]) -> tuple[list[float], list[float]]:
    n = len(p_values)
    order = sorted(range(n), key=lambda i: p_values[i])
    holm = [1.0] * n
    running = 0.0
    for rank, index in enumerate(order):
        value = min(1.0, (n - rank) * p_values[index])
        running = max(running, value)
        holm[index] = running
    bh = [1.0] * n
    running = 1.0
    for rank in range(n - 1, -1, -1):
        index = order[rank]
        value = min(1.0, n * p_values[index] / (rank + 1))
        running = min(running, value)
        bh[index] = running
    return holm, bh


def audit_group(
    summary: dict, report_dir: Path, dataset: str, method: str, rule: str
) -> dict:
    seed_entries = {
        int(entry["seed"]): entry
        for entry in summary["datasets"][dataset][method]["seed_evaluations"]
    }
    pair_improvements = None
    base_wrong_acc = None
    final_wrong_acc = None
    mcnemar_ps = []
    pooled_b = pooled_c = 0
    for seed in SEEDS:
        entry = seed_entries[seed]
        base_threshold = entry["baseline"][rule]["threshold"]
        final_threshold = entry["final"][rule]["threshold"]
        if base_threshold is None or final_threshold is None:
            raise SystemExit(f"missing threshold for {dataset}/{method}/{rule}/s{seed}")
        report_path = report_dir / f"{dataset}_{method}_s{seed}.json"
        report = json.loads(report_path.read_text(encoding="utf-8"))
        dump = report["threshold_sweep"]["pair_scores"]
        base_count = int(dump["base_count"])
        labels = np.asarray([bool(x) for x in dump["labels"][:base_count]])
        base_records = [parse_score(text) for text in dump["baseline"][:base_count]]
        final_records = [parse_score(text) for text in dump["final"][:base_count]]
        base_wrong = pred_exact(base_records, base_threshold) != labels
        final_wrong = pred_exact(final_records, final_threshold) != labels
        improvement = base_wrong.astype(np.int8) - final_wrong.astype(np.int8)
        if pair_improvements is None:
            pair_improvements = improvement.astype(np.float64)
            base_wrong_acc = base_wrong.astype(np.float64)
            final_wrong_acc = final_wrong.astype(np.float64)
        else:
            pair_improvements += improvement
            base_wrong_acc += base_wrong
            final_wrong_acc += final_wrong
        b = int(np.sum(base_wrong & ~final_wrong))
        c = int(np.sum(~base_wrong & final_wrong))
        pooled_b += b
        pooled_c += c
        mcnemar_ps.append(exact_mcnemar_p(b, c))
    pair_mean = pair_improvements / len(SEEDS)
    p = sign_flip_p(pair_mean, PERMUTATION_DRAWS, PERMUTATION_SEED)
    ci = cluster_bootstrap_ci(pair_mean, BOOTSTRAP_DRAWS, BOOTSTRAP_SEED)
    seed_deltas = []
    for seed in SEEDS:
        entry = seed_entries[seed]
        seed_deltas.append(
            int(entry["baseline"][rule]["wrong"])
            - int(entry["final"][rule]["wrong"])
        )
    return {
        "n_pairs": int(len(pair_mean)),
        "pair_mean_improvement": float(pair_mean.mean()),
        "improved_pairs": int(np.sum(pair_mean > 0)),
        "regressed_pairs": int(np.sum(pair_mean < 0)),
        "flat_pairs": int(np.sum(pair_mean == 0)),
        "pair_sign_flip_p": p,
        "pair_cluster_ci95": ci,
        "mcnemar_min_p": min(mcnemar_ps),
        "mcnemar_median_p": float(np.median(mcnemar_ps)),
        "mcnemar_max_p": max(mcnemar_ps),
        "mcnemar_seeds_p_lt_0_05": sum(value < 0.05 for value in mcnemar_ps),
        "pooled_discordant_b": pooled_b,
        "pooled_discordant_c": pooled_c,
        "pooled_mcnemar_p": exact_mcnemar_p(pooled_b, pooled_c),
        "seed_deltas": seed_deltas,
        "baseline_wrong_mean": float(base_wrong_acc.mean() / len(SEEDS)),
        "final_wrong_mean": float(final_wrong_acc.mean() / len(SEEDS)),
        "seed_mcnemar_p": mcnemar_ps,
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--out",
        type=Path,
        default=DATA_ROOT / "pairwise_audit/audit.json",
    )
    args = parser.parse_args()
    summaries = {
        model: json.loads((path / "summary.json").read_text(encoding="utf-8"))
        for model, path in EXPERIMENTS.items()
    }
    groups: dict[str, dict] = {}
    for model in EXPERIMENTS:
        groups[model] = {}
        for dataset in DATASETS:
            groups[model][dataset] = {}
            for method in METHODS:
                groups[model][dataset][method] = {}
                for rule in RULES:
                    groups[model][dataset][method][rule] = audit_group(
                        summaries[model],
                        EXPERIMENTS[model],
                        dataset,
                        method,
                        rule,
                    )
    primary_entries = []
    secondary_entries = []
    for model in EXPERIMENTS:
        for dataset in DATASETS:
            for method in METHODS:
                for rule in RULES:
                    item = groups[model][dataset][method][rule]
                    label = f"{model}/{dataset}/{method}/{rule}"
                    secondary_entries.append((label, item["pair_sign_flip_p"]))
                    if rule == "fixed_0.5":
                        primary_entries.append((label, item["pair_sign_flip_p"]))
    primary_p = [item[1] for item in primary_entries]
    primary_holm, primary_bh = adjust(primary_p)
    primary_fwer = [
        {
            "label": label,
            "p": p,
            "holm": holm,
            "bh": bh,
        }
        for (label, p), holm, bh in zip(primary_entries, primary_holm, primary_bh)
    ]
    secondary_p = [item[1] for item in secondary_entries]
    secondary_holm, secondary_bh = adjust(secondary_p)
    secondary_fwer = [
        {"label": label, "p": p, "holm": holm, "bh": bh}
        for (label, p), holm, bh in zip(
            secondary_entries, secondary_holm, secondary_bh
        )
    ]
    model_pairs = [("l6", "l12"), ("l6", "bge"), ("l12", "bge")]
    cross_entries = []
    for model_a, model_b in model_pairs:
        for dataset in DATASETS:
            for method in METHODS:
                deltas_a = groups[model_a][dataset][method]["fixed_0.5"]["seed_deltas"]
                deltas_b = groups[model_b][dataset][method]["fixed_0.5"]["seed_deltas"]
                diffs = [a - b for a, b in zip(deltas_a, deltas_b)]
                cross_entries.append(
                    {
                        "label": f"{model_a}-{model_b}/{dataset}/{method}/fixed_0.5",
                        "diff_mean": float(sum(diffs) / len(diffs)),
                        "diffs": diffs,
                        "exact_sign_flip_p": exact_paired_sign_flip(diffs),
                    }
                )
    cross_p = [item["exact_sign_flip_p"] for item in cross_entries]
    cross_holm, _ = adjust(cross_p)
    for item, holm in zip(cross_entries, cross_holm):
        item["holm"] = holm
    output = {
        "protocol": {
            "experiments": {key: str(value) for key, value in EXPERIMENTS.items()},
            "datasets": list(DATASETS),
            "methods": list(METHODS),
            "rules": list(RULES),
            "seeds": list(SEEDS),
            "permutation_draws": PERMUTATION_DRAWS,
            "permutation_seed": PERMUTATION_SEED,
            "bootstrap_draws": BOOTSTRAP_DRAWS,
            "bootstrap_seed": BOOTSTRAP_SEED,
        },
        "groups": groups,
        "primary_fixed_0_5_fwer": primary_fwer,
        "secondary_all_rules_fwer": secondary_fwer,
        "cross_model_fixed_0_5": cross_entries,
    }
    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_text(
        json.dumps(output, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print("== primary fixed_0.5 pair-level permutation + Holm ==")
    for item in primary_fwer:
        print(
            f"  {item['label']:28s} p={item['p']:.5f} holm={item['holm']:.5f} bh={item['bh']:.5f}"
        )
    print(
        "secondary 60 tests: Holm sig=",
        sum(item["holm"] < 0.05 for item in secondary_fwer),
        "BH sig=",
        sum(item["bh"] < 0.05 for item in secondary_fwer),
    )
    print("== cross-model paired fixed_0.5 ==")
    for item in cross_entries:
        print(
            f"  {item['label']:38s} diff={item['diff_mean']:+.1f} p={item['exact_sign_flip_p']:.4f} holm={item['holm']:.4f}"
        )


if __name__ == "__main__":
    main()