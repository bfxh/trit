#!/usr/bin/env python3
"""真正未触碰的 MTEB Pair Classification 三集上的全模型三值化零样本口径（§35，L6，预注册，探索性）。

§32.1 的全模型 row-absmean 三值化零样本口径（36 个 encoder Linear，f32 / attn /
ffn / all 四组态，阈值冻结 f32 0.87 / attn 0.89 / ffn 0.90 / all 0.93）此前只在
STS 分数回归任务（STS16/14/15 与 §33 的 STS17/22/BIOSSES）上测过，且阈值下的
wrong 受工作点主导。本节把它搬到三个项目从未用过的 MTEB Pair Classification
二分类数据集，用阈值无关的 AP / ROC-AUC 检验「all 三值化存在一致排序损失」是否
跨任务族复现：

  - 主集 tse2015：mteb/twittersemeval2015-pairclassification test（16,777 对，3,790 正）
  - 重复集 urlcorpus：mteb/twitterurlcorpus-pairclassification test（51,534 对，12,988 正）
  - 探索集 sprint：mteb/sprintduplicatequestions-pairclassification test（101,000 对，1,000 正）

用法：
  python3 scripts/sts_real_pairclass_zeroshot.py export
  python3 scripts/sts_real_pairclass_zeroshot.py evaluate
  python3 scripts/sts_real_pairclass_zeroshot.py summarize
"""

from __future__ import annotations

import argparse
import gzip
import json
import shutil
from pathlib import Path

import numpy as np
import torch
from huggingface_hub import hf_hub_download

import sts_real_joint_qkvo as prev
import sts_real_untouched_zeroshot as zs
from sts_real_transformer import GRID_REAL

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = Path.home() / "trit-data/miniLM-sts"
OUT_DIR = DATA_DIR / "exp_real_pairclass_zeroshot"
RAW_DIR = OUT_DIR / "raw"
MODEL = prev.base.MODEL
VARIANTS = ("f32", "attn", "ffn", "all")
THRESHOLDS = {"f32": 0.87, "attn": 0.89, "ffn": 0.90, "all": 0.93}
BASELINE = "f32"
DATASETS = {
    "tse2015": {
        "repo": "mteb/twittersemeval2015-pairclassification",
        "file": "test.json.gz",
        "role": "primary",
        "pairs": 16777,
        "positive": 3790,
        "uniq": 17600,
    },
    "urlcorpus": {
        "repo": "mteb/twitterurlcorpus-pairclassification",
        "file": "test.json.gz",
        "role": "replication",
        "pairs": 51534,
        "positive": 12988,
        "uniq": 45371,
    },
    "sprint": {
        "repo": "mteb/sprintduplicatequestions-pairclassification",
        "file": "test.json.gz",
        "role": "exploratory",
        "pairs": 101000,
        "positive": 1000,
        "uniq": 8931,
    },
}
BOOTSTRAP_DRAWS = 20000
BOOTSTRAP_DRAWS_SMALL = 2000
BOOTSTRAP_SEED = 1912


def _protocol_spec() -> dict:
    return {
        "section": 35,
        "model": MODEL,
        "variants": list(VARIANTS),
        "thresholds": dict(THRESHOLDS),
        "threshold_source": "§32.1 exp_real_fullmodel_e2e/full_summary.json (STS-B train min-wrong grid, frozen; descriptive accuracy/F1 only)",
        "datasets": {name: dict(spec) for name, spec in DATASETS.items()},
        "positive_rule": "labels == 1",
        "max_length": prev.base.MAX_LENGTH,
        "forward": "full 6-layer encoder forward, length-sorted dynamic-padding batches of 128, mask mean pooling, L2 normalize",
        "metrics": "AP = (1/P) sum_{k:y_k=1} P@k over score-descending rank; ROC-AUC; frozen-threshold accuracy/F1; 0.50-0.95 grid oracle best (descriptive)",
        "primary_endpoint": "tse2015: dAP = AP(f32) - AP(all), 20000-draw Poisson(1) weighted pair bootstrap CI, seed 1912",
        "secondary_endpoints": "tse2015 attn/ffn (20000 draws); urlcorpus and sprint all/attn/ffn (2000 draws); ROC-AUC diff point; frozen accuracy/F1",
        "note": "pre-registered before any evaluation inference on the three untouched MTEB PairClassification datasets",
    }


def _load_raw(name: str) -> dict:
    spec = DATASETS[name]
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    dest = RAW_DIR / f"{name}.json.gz"
    if not dest.is_file():
        path = hf_hub_download(repo_id=spec["repo"], filename=spec["file"], repo_type="dataset")
        shutil.copyfile(path, dest)
    with gzip.open(dest, "rt", encoding="utf-8") as handle:
        return json.load(handle)


def _export(args: argparse.Namespace) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol_path = args.out_dir / "protocol.json"
    if not protocol_path.is_file():
        protocol_path.write_text(
            json.dumps(_protocol_spec(), ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
    for name in [x for x in args.datasets.split(",") if x]:
        dest = args.out_dir / f"pairclass_{name}.pt"
        if dest.is_file():
            print(f"skip existing {dest}", flush=True)
            continue
        data = _load_raw(name)
        s1, s2, labels = data["sent1"], data["sent2"], data["labels"]
        index: dict[str, int] = {}
        sentences: list[str] = []
        for text in list(s1) + list(s2):
            if text not in index:
                index[text] = len(sentences)
                sentences.append(text)
        pairs = [{"a": index[a], "b": index[b], "label": int(y)} for a, b, y in zip(s1, s2, labels)]
        positive = sum(p["label"] for p in pairs)
        spec = DATASETS[name]
        got = (len(pairs), positive, len(sentences))
        want = (spec["pairs"], spec["positive"], spec["uniq"])
        if got != want:
            raise SystemExit(f"dataset drift for {name}: pairs/positive/uniq={got} != {want}")
        torch.save({"sentences": sentences, "pairs": pairs}, dest)
        print(
            f"{name}: pairs={len(pairs)} positive={positive} uniq={len(sentences)} -> {dest}",
            flush=True,
        )


def _average_precision(scores: np.ndarray, labels: np.ndarray) -> float:
    order = np.argsort(-scores, kind="mergesort")
    ys = (labels[order] > 0).astype(np.float64)
    pos = ys.sum()
    if pos <= 0:
        return 0.0
    tp = np.cumsum(ys)
    precision = tp / np.arange(1, len(ys) + 1)
    return float((ys * precision).sum() / pos)


def _roc_auc(scores: np.ndarray, labels: np.ndarray) -> float:
    pos = labels.astype(bool)
    n_pos = int(pos.sum())
    n_neg = int(len(labels) - n_pos)
    if n_pos == 0 or n_neg == 0:
        return 0.0
    ranks = prev.base._rankdata(scores.astype(np.float64))
    return float((ranks[pos].sum() - n_pos * (n_pos + 1) / 2.0) / (n_pos * n_neg))


def _hard_metrics(scores: np.ndarray, labels: np.ndarray, threshold: float) -> dict:
    pred = scores >= threshold
    pos = labels.astype(bool)
    tp = int((pred & pos).sum())
    fp = int((pred & ~pos).sum())
    fn = int((~pred & pos).sum())
    tn = int((~pred & ~pos).sum())
    denom = 2 * tp + fp + fn
    return {
        "threshold": float(threshold),
        "accuracy": (tp + tn) / len(labels),
        "f1": (2 * tp / denom) if denom else 0.0,
        "precision": tp / (tp + fp) if (tp + fp) else 0.0,
        "recall": tp / (tp + fn) if (tp + fn) else 0.0,
        "positive_rate": float(pred.mean()),
    }


def _grid_items(scores: np.ndarray, labels: np.ndarray) -> list[dict]:
    rows = []
    for threshold in GRID_REAL:
        item = _hard_metrics(scores, labels, threshold)
        rows.append({"threshold": threshold, "accuracy": item["accuracy"], "f1": item["f1"]})
    return rows


@torch.no_grad()
def _embed_sorted(model, tokenizer, sentences: list[str], batch_size: int = 128) -> torch.Tensor:
    order = sorted(range(len(sentences)), key=lambda i: (len(sentences[i]), i))
    out = None
    for start in range(0, len(order), batch_size):
        idx = order[start : start + batch_size]
        encoded = tokenizer(
            [sentences[i] for i in idx],
            padding=True,
            truncation=True,
            max_length=prev.base.MAX_LENGTH,
            return_tensors="pt",
        )
        pooled = prev.base._pool(model(**encoded).last_hidden_state, encoded["attention_mask"])
        if out is None:
            out = torch.empty(len(sentences), pooled.shape[1], dtype=torch.float32)
        out[torch.tensor(idx, dtype=torch.long)] = pooled
    return out


def _evaluate(args: argparse.Namespace) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol = json.loads((args.out_dir / "protocol.json").read_text(encoding="utf-8"))
    if protocol["thresholds"] != THRESHOLDS:
        raise SystemExit("protocol thresholds drift")
    zs._check_frozen(zs.E2E_DIR / "full_summary.json")
    tokenizer, model, state = prev._load_model(args.safetensors)
    names = [x for x in args.datasets.split(",") if x]
    payloads = {}
    for name in names:
        payload = torch.load(
            args.out_dir / f"pairclass_{name}.pt", map_location="cpu", weights_only=False
        )
        labels = np.asarray([p["label"] for p in payload["pairs"]], dtype=np.int64)
        spec = DATASETS[name]
        if len(payload["pairs"]) != spec["pairs"] or int(labels.sum()) != spec["positive"]:
            raise SystemExit(f"dataset drift for {name}")
        payloads[name] = (payload["sentences"], payload["pairs"], labels)
    for variant in VARIANTS:
        zs._apply_variant(model, state, variant)
        threshold = float(THRESHOLDS[variant])
        for name in names:
            sentences, pairs, labels = payloads[name]
            embed = _embed_sorted(model, tokenizer, sentences)
            a = torch.tensor([p["a"] for p in pairs], dtype=torch.long)
            b = torch.tensor([p["b"] for p in pairs], dtype=torch.long)
            cos = (embed[a] * embed[b]).sum(dim=1).numpy().astype(np.float64)
            np.save(args.out_dir / f"pairclass_cos_{variant}_{name}.npy", cos)
            hard = _hard_metrics(cos, labels, threshold)
            grid = _grid_items(cos, labels)
            best_acc = max(grid, key=lambda r: (r["accuracy"], -abs(r["threshold"] - 0.80), -r["threshold"]))
            best_f1 = max(grid, key=lambda r: (r["f1"], -abs(r["threshold"] - 0.80), -r["threshold"]))
            item = {
                "variant": variant,
                "dataset": name,
                "threshold": threshold,
                "pairs": int(len(labels)),
                "positive": int(labels.sum()),
                "average_precision": _average_precision(cos, labels),
                "roc_auc": _roc_auc(cos, labels),
                "hard": hard,
                "oracle_best_accuracy": best_acc,
                "oracle_best_f1": best_f1,
                "cos_mean": float(np.mean(cos)),
                "cos_median": float(np.median(cos)),
                "grid": grid,
            }
            (args.out_dir / f"pairclass_eval_{variant}_{name}.json").write_text(
                json.dumps(item, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
            )
            print(
                f"pc {variant}/{name}: AP={item['average_precision']:.4f} AUC={item['roc_auc']:.4f} "
                f"acc@{threshold:.2f}={hard['accuracy']:.4f} f1={hard['f1']:.4f}",
                flush=True,
            )


def _weighted_ap(ws: np.ndarray, ys: np.ndarray) -> np.ndarray:
    ws = ws.astype(np.float64)
    wy = ws * ys[None, :]
    cw = np.cumsum(ws, axis=1)
    ctp = np.cumsum(wy, axis=1)
    with np.errstate(divide="ignore", invalid="ignore"):
        prec = ctp / cw
    denom = wy.sum(axis=1)
    num = np.nan_to_num(wy * prec).sum(axis=1)
    with np.errstate(divide="ignore", invalid="ignore"):
        return np.where(denom > 0, num / denom, np.nan)


def _bootstrap_delta_ap(
    base_scores: np.ndarray, var_scores: np.ndarray, labels: np.ndarray, draws: int
) -> list[float]:
    n = len(labels)
    y = (labels > 0).astype(np.float64)
    order_b = np.argsort(-base_scores, kind="mergesort")
    order_v = np.argsort(-var_scores, kind="mergesort")
    ys_b, ys_v = y[order_b], y[order_v]
    rng = np.random.default_rng(BOOTSTRAP_SEED)
    batch = max(8, min(100, 5_000_000 // n))
    out = []
    remaining = draws
    while remaining > 0:
        size = min(batch, remaining)
        weights = rng.poisson(1.0, size=(size, n)).astype(np.float32)
        out.append(_weighted_ap(weights[:, order_b], ys_b) - _weighted_ap(weights[:, order_v], ys_v))
        remaining -= size
    arr = np.concatenate(out)
    arr = arr[np.isfinite(arr)]
    return [float(np.percentile(arr, 2.5)), float(np.percentile(arr, 97.5))]


def _summarize(args: argparse.Namespace) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol = json.loads((args.out_dir / "protocol.json").read_text(encoding="utf-8"))
    summary = {"protocol": protocol, "datasets": {}}
    for name in [x for x in args.datasets.split(",") if x]:
        payload = torch.load(
            args.out_dir / f"pairclass_{name}.pt", map_location="cpu", weights_only=False
        )
        labels = np.asarray([p["label"] for p in payload["pairs"]], dtype=np.int64)
        items = {}
        for variant in VARIANTS:
            item = json.loads(
                (args.out_dir / f"pairclass_eval_{variant}_{name}.json").read_text(encoding="utf-8")
            )
            cos = np.load(args.out_dir / f"pairclass_cos_{variant}_{name}.npy")
            items[variant] = (item, cos)
        base_item, base_cos = items[BASELINE]
        ds_out = {
            "role": DATASETS[name]["role"],
            "pairs": int(len(labels)),
            "positive": int(labels.sum()),
            "variants": {},
            "vs_f32": {},
        }
        for variant in VARIANTS:
            item, _cos = items[variant]
            ds_out["variants"][variant] = {
                key: item[key]
                for key in (
                    "threshold",
                    "average_precision",
                    "roc_auc",
                    "hard",
                    "oracle_best_accuracy",
                    "oracle_best_f1",
                    "cos_mean",
                    "cos_median",
                )
            }
        for variant in VARIANTS:
            if variant == BASELINE:
                continue
            item, cos = items[variant]
            draws = BOOTSTRAP_DRAWS if name == "tse2015" else BOOTSTRAP_DRAWS_SMALL
            entry = {
                "delta_ap": base_item["average_precision"] - item["average_precision"],
                "delta_ap_ci95": _bootstrap_delta_ap(base_cos, cos, labels, draws),
                "delta_roc_auc": base_item["roc_auc"] - item["roc_auc"],
                "delta_hard_accuracy": base_item["hard"]["accuracy"] - item["hard"]["accuracy"],
                "delta_hard_f1": base_item["hard"]["f1"] - item["hard"]["f1"],
                "delta_oracle_best_accuracy": base_item["oracle_best_accuracy"]["accuracy"]
                - item["oracle_best_accuracy"]["accuracy"],
            }
            ds_out["vs_f32"][variant] = entry
        summary["datasets"][name] = ds_out
        main = ds_out["vs_f32"]["all"]
        print(
            f"{name}: AP f32={base_item['average_precision']:.4f} all={items['all'][0]['average_precision']:.4f} "
            f"d={main['delta_ap']:+.4f} CI={main['delta_ap_ci95']} | dAUC={main['delta_roc_auc']:+.4f}",
            flush=True,
        )
    dest = args.out_dir / "summary_pairclass_zeroshot.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {dest}", flush=True)


def self_test() -> int:
    scores = np.array([0.1, 0.5, 0.4, 0.9, 0.2])
    labels = np.array([0, 1, 1, 0, 0])
    expected = (0.5 + 2.0 / 3.0) / 2.0
    assert abs(_average_precision(scores, labels) - expected) < 1e-12
    assert abs(_roc_auc(np.array([0.9, 0.8, 0.1]), np.array([1, 1, 0])) - 1.0) < 1e-12
    rng = np.random.default_rng(0)
    s = rng.normal(size=50)
    y = (rng.random(50) < 0.3).astype(np.int64)
    order = np.argsort(-s, kind="mergesort")
    weighted = _weighted_ap(np.ones((1, 50)), y[order].astype(np.float64))[0]
    assert abs(weighted - _average_precision(s, y)) < 1e-12
    hard = _hard_metrics(np.array([0.9, 0.1]), np.array([1, 0]), 0.5)
    assert hard["accuracy"] == 1.0 and hard["f1"] == 1.0
    assert len(GRID_REAL) == 46
    print("sts_real_pairclass_zeroshot self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["export", "evaluate", "summarize", "self-test"])
    parser.add_argument("--out-dir", type=Path, default=OUT_DIR)
    parser.add_argument("--safetensors", type=Path, default=DATA_DIR / "all-MiniLM-L6-v2.safetensors")
    parser.add_argument("--datasets", default="tse2015,urlcorpus,sprint")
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
