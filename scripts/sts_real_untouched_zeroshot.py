#!/usr/bin/env python3
"""未触碰 STS17/STS22/BIOSSES 上的全模型三值化零样本口径复验（§34，L6，预注册，探索性）。

§32.1 在已暴露的 STS16/STS14/STS15 上测了全模型 row-absmean 三值化的零样本代价：
36 个 encoder Linear 行 absmean 三值化，f32 / attn / ffn / all 四组态，每组态在
STS-B train 0.50–0.95 46 点网格按最小 train wrong 选阈值（平手取最接近 0.80 再取
低），选得 f32 0.87 / attn 0.89 / ffn 0.90 / all 0.93。本节把该口径原样搬到 §33
引入的三个数据集，阈值冻结为 §32.1 的选值，不重选阈值、不重训：

  - 主集 sts17：mteb/sts17-crosslingual-sts en-en test（250 对，41 正）
  - 重复集 sts22：mteb/sts22-crosslingual-sts en test（197 对，73 正）
  - 探索集 biosses：mteb/biosses-sts test（100 对，5 正，仅描述性）

输入句对复用 §33 缓存的 layer3_tokens_{dataset}.pt（sentences / pairs），
评估为全 6 层真实前向 + mask mean pooling + L2 normalize；分词 max_length=128。

用法：
  python3 scripts/sts_real_untouched_zeroshot.py evaluate
  python3 scripts/sts_real_untouched_zeroshot.py summarize
"""

from __future__ import annotations

import argparse
import json
import math
from pathlib import Path

import numpy as np
import torch

import sts_real_joint_qkvo as prev
from sts_real_transformer import GRID_REAL

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = Path.home() / "trit-data/miniLM-sts"
OUT_DIR = DATA_DIR / "exp_real_untouched_zeroshot"
SRC_DIR = DATA_DIR / "exp_real_untouched_calib"
E2E_DIR = DATA_DIR / "exp_real_fullmodel_e2e"
MODEL = prev.base.MODEL
VARIANTS = ("f32", "attn", "ffn", "all")
THRESHOLDS = {"f32": 0.87, "attn": 0.89, "ffn": 0.90, "all": 0.93}
BASELINE = "f32"
DATASETS = {
    "sts17": {"role": "primary", "pairs": 250, "positive": 41},
    "sts22": {"role": "replication", "pairs": 197, "positive": 73},
    "biosses": {"role": "exploratory", "pairs": 100, "positive": 5},
}
BOOTSTRAP_DRAWS = 20000
BOOTSTRAP_SEED_WRONG = 1902
BOOTSTRAP_SEED_CORR = 1903


def _protocol_spec() -> dict:
    return {
        "section": 34,
        "model": MODEL,
        "variants": list(VARIANTS),
        "thresholds": dict(THRESHOLDS),
        "threshold_source": "§32.1 exp_real_fullmodel_e2e/full_summary.json (STS-B train min-wrong grid, frozen)",
        "datasets": {name: dict(spec) for name, spec in DATASETS.items()},
        "positive_rule": "score >= 4.0",
        "max_length": prev.base.MAX_LENGTH,
        "inputs": "reuse §33 exp_real_untouched_calib/layer3_tokens_{dataset}.pt sentences/pairs",
        "forward": "full 6-layer encoder forward + mask mean pooling + L2 normalize",
        "primary_endpoint": "sts17: wrong(all@0.93) - wrong(f32@0.87)",
        "stats": {
            "bootstrap_draws": BOOTSTRAP_DRAWS,
            "bootstrap_seed_wrong": BOOTSTRAP_SEED_WRONG,
            "bootstrap_seed_corr": BOOTSTRAP_SEED_CORR,
            "test": "exact McNemar on discordant pairs",
        },
        "note": "pre-registered before any inference of the §32.1 zero-shot full-model variants on sts17/sts22/biosses; thresholds frozen, no re-selection",
    }


def _check_frozen(summary_path: Path) -> dict:
    full = json.loads(summary_path.read_text(encoding="utf-8"))
    frozen = {}
    for variant in VARIANTS:
        value = float(full["variants"][variant]["threshold_selection"]["threshold"])
        frozen[variant] = value
        if abs(value - THRESHOLDS[variant]) > 1e-9:
            raise SystemExit(
                f"§32.1 threshold drift for {variant}: {value} != {THRESHOLDS[variant]}"
            )
    return frozen


def _all_linears(model) -> list[tuple[str, torch.nn.Linear]]:
    return [
        (name, module)
        for name, module in model.named_modules()
        if isinstance(module, torch.nn.Linear) and name.startswith("encoder.layer.")
    ]


def _trit_torch(weight: torch.Tensor) -> torch.Tensor:
    scale = weight.abs().mean(dim=1)
    safe = torch.where(scale == 0, torch.ones_like(scale), scale)[:, None]
    raw = weight / safe + torch.where(weight >= 0, 0.5, -0.5)
    return torch.clamp(raw, -1.0, 1.0).trunc() * safe


def _apply_variant(model, state, variant: str) -> None:
    with torch.no_grad():
        for name, module in _all_linears(model):
            original = state[name + ".weight"]
            selected = (
                variant == "all"
                or (variant == "attn" and ".attention." in name)
                or (variant == "ffn" and ".attention." not in name)
            )
            value = _trit_torch(original) if selected else original
            module.weight.copy_(value)


def _encode(tokenizer, sentences: list[str]) -> dict[str, torch.Tensor]:
    return tokenizer(
        sentences,
        padding=True,
        truncation=True,
        max_length=prev.base.MAX_LENGTH,
        return_tensors="pt",
    )


@torch.no_grad()
def _full_embed(model, encoded: dict[str, torch.Tensor], batch_size: int = 128) -> torch.Tensor:
    outputs = []
    total = encoded["input_ids"].shape[0]
    for start in range(0, total, batch_size):
        chunk = {key: value[start : start + batch_size] for key, value in encoded.items()}
        hidden = model(**chunk).last_hidden_state
        outputs.append(prev.base._pool(hidden, chunk["attention_mask"]))
    return torch.cat(outputs, dim=0)


def _exact_mcnemar_p(b: int, c: int) -> float:
    n = b + c
    if n == 0:
        return 1.0
    k = min(b, c)
    log_terms = [
        math.lgamma(n + 1) - math.lgamma(i + 1) - math.lgamma(n - i + 1) - n * math.log(2.0)
        for i in range(k + 1)
    ]
    peak = max(log_terms)
    tail = math.exp(peak) * sum(math.exp(value - peak) for value in log_terms)
    return min(1.0, 2.0 * tail)


def _bootstrap_ci(
    values: np.ndarray, draws: int = BOOTSTRAP_DRAWS, seed: int = BOOTSTRAP_SEED_WRONG
) -> list[float]:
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
    return [float(np.percentile(all_means, 2.5)), float(np.percentile(all_means, 97.5))]


def _rank_rows(values: np.ndarray) -> np.ndarray:
    order = np.argsort(values, axis=1, kind="mergesort")
    ranks = np.empty(order.shape, dtype=np.float64)
    rows = np.arange(values.shape[0])[:, None]
    ranks[rows, order] = np.arange(values.shape[1])[None, :] + 1.0
    return ranks


def _row_pearson(x: np.ndarray, y: np.ndarray) -> np.ndarray:
    xc = x - x.mean(axis=1, keepdims=True)
    yc = y - y.mean(axis=1, keepdims=True)
    denom = np.sqrt((xc * xc).sum(axis=1) * (yc * yc).sum(axis=1))
    with np.errstate(divide="ignore", invalid="ignore"):
        return (xc * yc).sum(axis=1) / denom


def _corr_diff_ci(
    base_cos: np.ndarray,
    var_cos: np.ndarray,
    scores: np.ndarray,
    spearman: bool,
    draws: int = BOOTSTRAP_DRAWS,
    seed: int = BOOTSTRAP_SEED_CORR,
) -> list[float]:
    """配对 bootstrap 的 r(f32) − r(variant) 95% CI（按 pair 重采样）。"""
    n = len(scores)
    rng = np.random.default_rng(seed)
    diffs = []
    batch = 500
    remaining = draws
    while remaining > 0:
        size = min(batch, remaining)
        indices = rng.integers(0, n, size=(size, n), dtype=np.int32)
        b = base_cos[indices]
        v = var_cos[indices]
        s = scores[indices]
        if spearman:
            b, v, s = _rank_rows(b), _rank_rows(v), _rank_rows(s)
        with np.errstate(divide="ignore", invalid="ignore"):
            diffs.append(_row_pearson(b, s) - _row_pearson(v, s))
        remaining -= size
    all_diffs = np.concatenate(diffs)
    all_diffs = all_diffs[np.isfinite(all_diffs)]
    return [float(np.percentile(all_diffs, 2.5)), float(np.percentile(all_diffs, 97.5))]


def _evaluate(args: argparse.Namespace) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol_path = args.out_dir / "protocol.json"
    if not protocol_path.is_file():
        protocol_path.write_text(
            json.dumps(_protocol_spec(), ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
    protocol = json.loads(protocol_path.read_text(encoding="utf-8"))
    if protocol["thresholds"] != THRESHOLDS:
        raise SystemExit("protocol thresholds drift")
    _check_frozen(E2E_DIR / "full_summary.json")
    tokenizer, model, state = prev._load_model(args.safetensors)
    names = [x for x in args.datasets.split(",") if x]
    encoded = {}
    pair_data = {}
    for name in names:
        payload = torch.load(
            SRC_DIR / f"layer3_tokens_{name}.pt", map_location="cpu", weights_only=False
        )
        spec = DATASETS[name]
        pair_idx = prev.base._pair_arrays(payload["pairs"])
        if len(payload["pairs"]) != spec["pairs"] or int(pair_idx[2].sum()) != spec["positive"]:
            raise SystemExit(
                f"dataset drift for {name}: pairs={len(payload['pairs'])} "
                f"positive={int(pair_idx[2].sum())} (expected {spec['pairs']}/{spec['positive']})"
            )
        encoded[name] = _encode(tokenizer, payload["sentences"])
        pair_data[name] = pair_idx
    for variant in VARIANTS:
        _apply_variant(model, state, variant)
        threshold = float(THRESHOLDS[variant])
        for name in names:
            embed = _full_embed(model, encoded[name])
            a, b, labels, scores = pair_data[name]
            item = prev.base._evaluate_embedding(embed, (a, b), threshold, labels, scores)
            cos = (embed[a] * embed[b]).sum(dim=1).numpy()
            merged = {
                "variant": variant,
                "dataset": name,
                "threshold": threshold,
                "cos": [float(x) for x in cos],
                **item,
            }
            (args.out_dir / f"zs_eval_{variant}_{name}.json").write_text(
                json.dumps(merged, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
            )
            metric = item["metrics"]["train_threshold"]
            print(
                f"zs {variant}/{name}: T={threshold:.2f} wrong={metric['wrong']} "
                f"bal={metric['balanced_accuracy']:.4f} "
                f"pearson={item['correlations']['pearson']:.4f} "
                f"spearman={item['correlations']['spearman']:.4f}",
                flush=True,
            )


def _summarize(args: argparse.Namespace) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol = json.loads((args.out_dir / "protocol.json").read_text(encoding="utf-8"))
    summary = {"protocol": protocol, "datasets": {}}
    for name in [x for x in args.datasets.split(",") if x]:
        payload = torch.load(
            SRC_DIR / f"layer3_tokens_{name}.pt", map_location="cpu", weights_only=False
        )
        pair_idx = prev.base._pair_arrays(payload["pairs"])
        labels, scores = pair_idx[2], pair_idx[3]
        items = {
            variant: json.loads(
                (args.out_dir / f"zs_eval_{variant}_{name}.json").read_text(encoding="utf-8")
            )
            for variant in VARIANTS
        }
        base = items[BASELINE]
        base_cos = np.asarray(base["cos"], dtype=np.float64)
        base_metric = base["metrics"]["train_threshold"]
        ds_out = {
            "role": DATASETS[name]["role"],
            "pairs": int(len(labels)),
            "positive": int(labels.sum()),
            "variants": {},
            "vs_f32": {},
        }
        for variant in VARIANTS:
            item = items[variant]
            metric = item["metrics"]["train_threshold"]
            grid = item["grid"]
            best = min(grid, key=lambda row: (row["wrong"], abs(row["threshold"] - 0.80), row["threshold"]))
            ds_out["variants"][variant] = {
                "threshold": item["threshold"],
                "wrong": metric["wrong"],
                "balanced_accuracy": metric["balanced_accuracy"],
                "positive_rate": metric["positive_rate"],
                "true_positive_rate": metric["true_positive_rate"],
                "true_negative_rate": metric["true_negative_rate"],
                "pearson": item["correlations"]["pearson"],
                "spearman": item["correlations"]["spearman"],
                "fixed_0.5_wrong": item["metrics"]["fixed_0.5"]["wrong"],
                "fixed_0.5_balanced_accuracy": item["metrics"]["fixed_0.5"]["balanced_accuracy"],
                "cos_mean": item["cos_mean"],
                "cos_median": item["cos_median"],
                "oracle_wrong": best["wrong"],
                "oracle_threshold": best["threshold"],
            }
        row_089 = [row for row in base["grid"] if abs(row["threshold"] - 0.89) < 1e-9][0]
        ref_path = SRC_DIR / f"calib_reference_{name}.json"
        ref_wrong = json.loads(ref_path.read_text(encoding="utf-8"))["metrics"]["train_threshold"]["wrong"]
        ds_out["f32_at_0.89"] = {
            "wrong": row_089["wrong"],
            "section33_reference_wrong": ref_wrong,
            "matches_section33": bool(row_089["wrong"] == ref_wrong),
        }
        base_wrong = (base_cos >= base["threshold"]) != labels
        base_r = base["correlations"]["pearson"]
        base_s = base["correlations"]["spearman"]
        for variant in VARIANTS:
            if variant == BASELINE:
                continue
            item = items[variant]
            cos = np.asarray(item["cos"], dtype=np.float64)
            metric = item["metrics"]["train_threshold"]
            var_wrong = (cos >= item["threshold"]) != labels
            b = int((~base_wrong & var_wrong).sum())
            c = int((base_wrong & ~var_wrong).sum())
            diff = var_wrong.astype(np.float32) - base_wrong.astype(np.float32)
            ds_out["vs_f32"][variant] = {
                "delta_wrong": int(var_wrong.sum()) - int(base_wrong.sum()),
                "delta_wrong_ci95": [x * len(labels) for x in _bootstrap_ci(diff)],
                "mcnemar_b_f32_right_variant_wrong": b,
                "mcnemar_c_f32_wrong_variant_right": c,
                "mcnemar_p": _exact_mcnemar_p(b, c),
                "delta_balanced_accuracy": metric["balanced_accuracy"]
                - base_metric["balanced_accuracy"],
                "delta_positive_rate": metric["positive_rate"] - base_metric["positive_rate"],
                "pearson_f32_minus_variant": base_r - item["correlations"]["pearson"],
                "pearson_diff_ci95": _corr_diff_ci(base_cos, cos, scores, spearman=False),
                "spearman_f32_minus_variant": base_s - item["correlations"]["spearman"],
                "spearman_diff_ci95": _corr_diff_ci(base_cos, cos, scores, spearman=True),
            }
        summary["datasets"][name] = ds_out
        main = ds_out["vs_f32"]["all"]
        print(
            f"{name}: f32 wrong={base_metric['wrong']} | all wrong={ds_out['variants']['all']['wrong']} "
            f"d={main['delta_wrong']:+d} CI={main['delta_wrong_ci95']} p={main['mcnemar_p']:.4f} | "
            f"pearson f32={base_r:.4f} all={ds_out['variants']['all']['pearson']:.4f} "
            f"diff_ci={main['pearson_diff_ci95']}",
            flush=True,
        )
    dest = args.out_dir / "summary_untouched_zeroshot.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {dest}", flush=True)


def self_test() -> int:
    assert THRESHOLDS == {"f32": 0.87, "attn": 0.89, "ffn": 0.90, "all": 0.93}
    assert abs(_exact_mcnemar_p(0, 10) - 2.0 / 1024.0) < 1e-12
    assert _exact_mcnemar_p(0, 0) == 1.0
    assert _exact_mcnemar_p(5, 5) == 1.0
    assert len(GRID_REAL) == 46
    ci = _bootstrap_ci(np.ones(16, dtype=np.float32))
    assert abs(ci[0] - 1.0) < 1e-6 and abs(ci[1] - 1.0) < 1e-6
    rng = np.random.default_rng(7)
    x = rng.normal(size=(4, 32))
    assert np.allclose(_rank_rows(x), np.argsort(np.argsort(x, axis=1), axis=1) + 1.0)
    print("sts_real_untouched_zeroshot self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["evaluate", "summarize", "self-test"])
    parser.add_argument("--out-dir", type=Path, default=OUT_DIR)
    parser.add_argument("--safetensors", type=Path, default=DATA_DIR / "all-MiniLM-L6-v2.safetensors")
    parser.add_argument("--datasets", default="sts17,sts22,biosses")
    return parser.parse_args()


def main() -> None:
    args = _parse_args()
    if args.mode == "self-test":
        raise SystemExit(self_test())
    if args.mode == "evaluate":
        _evaluate(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
