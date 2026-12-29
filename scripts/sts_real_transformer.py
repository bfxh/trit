#!/usr/bin/env python3
"""真实 Transformer 中间隐藏态前向（§27，探索性）。

把 `all-MiniLM-L6-v2` layer 3 的真实 query 输入隐藏态作为学生输入，运行冻结的
block/lowrank 结构编辑；再把编辑后的 384×384 三值 query 矩阵放回真实 Transformer
前向（只替换 layer 3 `attention.self.query.weight`，其余权重保持 f32；从 layer 3
真实输入隐藏态跑 layer 3..5，与完整 6 层逐位等价），评估 STS16 二值判别。

用法：
  python3 scripts/sts_real_transformer.py export --data-dir /path/to/miniLM-sts
  python3 scripts/sts_real_transformer.py run --methods block,lowrank --workers 2
  python3 scripts/sts_real_transformer.py evaluate --methods block,lowrank
  python3 scripts/sts_real_transformer.py summarize --methods block,lowrank
"""
from __future__ import annotations
import argparse
import concurrent.futures
import glob
import json
import math
import os
import statistics
import subprocess
import sys
from pathlib import Path
import numpy as np
import torch
import torch.nn.functional as F
from datasets import load_dataset
from safetensors.torch import load_file
from transformers import AutoConfig, AutoModel, AutoTokenizer
from sts_external_prereg import METHODS, SEEDS, bootstrap_seed_ci, sign_test_p
from sts_untouched_external import aggregate_extended
ROOT = Path(__file__).resolve().parents[1]
MODEL = "sentence-transformers/all-MiniLM-L6-v2"
MODEL_KEY = "l6"
LAYER = 3
QUERY = f"encoder.layer.{LAYER}.attention.self.query.weight"
STS16 = ("mteb/sts16-sts", "test")
TRAIN = ("mteb/stsbenchmark-sts", "train")
GRID_SIGN = tuple(round(0.20 + 0.01 * i, 2) for i in range(61))
GRID_REAL = tuple(round(0.50 + 0.01 * i, 2) for i in range(46))
LEGACY_THRESHOLD = 0.5
REAL_THRESHOLD_CENTER = 0.80
MAX_LENGTH = 128
BATCH_SIZE = 64
def _snapshot(args: argparse.Namespace) -> Path:
    if args.snapshot:
        return Path(args.snapshot)
    pattern = str(
        Path.home()
        / ".cache/huggingface/hub/models--sentence-transformers--all-MiniLM-L6-v2/snapshots/*"
    )
    for candidate in sorted(glob.glob(pattern)):
        path = Path(candidate)
        if (path / "config.json").exists() and (path / "tokenizer.json").exists():
            return path
    raise SystemExit("missing local MiniLM snapshot; pass --snapshot")
def _load_model(args: argparse.Namespace):
    snap = _snapshot(args)
    tokenizer = AutoTokenizer.from_pretrained(str(snap), local_files_only=True)
    config = AutoConfig.from_pretrained(str(snap), local_files_only=True)
    model = AutoModel.from_config(config)
    state = load_file(str(args.safetensors))
    missing, _ = model.load_state_dict(state, strict=False)
    if missing:
        raise SystemExit(f"missing weights: {missing[:5]}")
    model.eval()
    return tokenizer, model
def _row_scale(weight: np.ndarray) -> np.ndarray:
    return np.abs(weight.astype(np.float32)).mean(axis=1, dtype=np.float32)
def _trit_rows(weight: np.ndarray):
    w = np.asarray(weight, dtype=np.float32)
    scale = _row_scale(w)
    safe = np.where(scale == 0.0, np.float32(1.0), scale)[:, None]
    ratio = w / safe
    raw = ratio + np.where(w >= 0.0, np.float32(0.5), np.float32(-0.5))
    trits = np.clip(raw, -1.0, 1.0).astype(np.int8)
    scale = np.where(scale == 0.0, np.float32(1.0), scale).astype(np.float32)
    return trits, scale
def _patch_query(model: torch.nn.Module, weight: np.ndarray) -> None:
    module = model.encoder.layer[LAYER].attention.self.query
    with torch.no_grad():
        module.weight.copy_(torch.from_numpy(np.ascontiguousarray(weight, dtype=np.float32)))
def _pool(hidden: torch.Tensor, mask: torch.Tensor) -> torch.Tensor:
    scaled = mask.unsqueeze(-1).float()
    pooled = (hidden * scaled).sum(dim=1) / scaled.sum(dim=1).clamp(min=1e-9)
    return F.normalize(pooled, p=2, dim=1)
def _write_embeddings(dest: Path, source: str, pairs: list[dict], uniq: list[str], vectors: list) -> None:
    out = []
    for pair in pairs:
        a, b = pair["a"], pair["b"]
        out.append(
            {
                "sentence1": uniq[a],
                "sentence2": uniq[b],
                "a": vectors[a],
                "b": vectors[b],
                "score": pair["score"],
                "label": pair["label"],
            }
        )
    positive = sum(item["label"] == "positive" for item in out)
    payload = {
        "source": source,
        "model": MODEL,
        "dim": 384,
        "score_threshold": 4.0,
        "pairs_count": len(out),
        "positive": positive,
        "negative": len(out) - positive,
        "pairs": out,
    }
    dest.write_text(json.dumps(payload, ensure_ascii=False) + "\n", encoding="utf-8")
def _collect_split(model, tokenizer, rows, keep_tokens: bool, collect_final: bool):
    uniq: list[str] = []
    index: dict[str, int] = {}
    pairs = []
    for row in rows:
        left, right, score = row["sentence1"], row["sentence2"], float(row["score"])
        for text in (left, right):
            if text not in index:
                index[text] = len(uniq)
                uniq.append(text)
        pairs.append(
            {
                "a": index[left],
                "b": index[right],
                "score": score,
                "label": "positive" if score >= 4.0 else "negative",
            }
        )
    captured = []
    handle = model.encoder.layer[LAYER].attention.self.query.register_forward_hook(
        lambda _m, inputs, _out: captured.append(inputs[0].detach())
    )
    vectors, final_vectors, states = [], [], []
    try:
        with torch.no_grad():
            for start in range(0, len(uniq), BATCH_SIZE):
                batch = uniq[start : start + BATCH_SIZE]
                encoded = tokenizer(
                    batch,
                    padding=True,
                    truncation=True,
                    max_length=MAX_LENGTH,
                    return_tensors="pt",
                )
                captured.clear()
                output = model(**encoded)
                query_input = captured[0]
                mask = encoded["attention_mask"]
                vectors.extend(_pool(query_input, mask).tolist())
                if collect_final:
                    final_vectors.extend(_pool(output.last_hidden_state, mask).tolist())
                if keep_tokens:
                    lengths = mask.sum(dim=1).tolist()
                    for item, length in enumerate(lengths):
                        states.append(query_input[item, : int(length)].clone().cpu())
    finally:
        handle.remove()
    return uniq, pairs, vectors, final_vectors, states


def _wrong_for_threshold(score: np.ndarray, labels: np.ndarray, threshold: float) -> int:
    return int(((score >= threshold) != labels).sum())


def _select_real_threshold(final_vectors: list, pairs: list[dict]) -> dict:
    arr = np.asarray(final_vectors, dtype=np.float32)
    a = np.asarray([arr[p["a"]] for p in pairs])
    b = np.asarray([arr[p["b"]] for p in pairs])
    score = (a * b).sum(axis=1)
    labels = np.asarray([p["label"] == "positive" for p in pairs])
    rows = []
    for threshold in GRID_REAL:
        rows.append((float(threshold), _wrong_for_threshold(score, labels, threshold)))
    best = min(
        rows,
        key=lambda item: (
            item[1],
            abs(item[0] - REAL_THRESHOLD_CENTER),
            item[0],
        ),
    )
    return {
        "threshold": best[0],
        "baseline_train_wrong": best[1],
        "pairs": len(pairs),
        "rows": [{"threshold": t, "wrong": w} for t, w in rows],
    }


def _verify_tail(model, tokenizer) -> float:
    texts = ["the cat sat on the mat", "a dog ran through the park"]
    encoded = tokenizer(texts, padding=True, truncation=True, max_length=MAX_LENGTH, return_tensors="pt")
    captured = []
    handle = model.encoder.layer[LAYER].attention.self.query.register_forward_hook(
        lambda _m, inputs, _out: captured.append(inputs[0].detach())
    )
    try:
        with torch.no_grad():
            full = model(**encoded).last_hidden_state
            states = captured[0]
            mask = encoded["attention_mask"][:, None, None, :].bool()
            hidden = states
            for block in model.encoder.layer[LAYER:]:
                result = block(hidden, attention_mask=mask)
                hidden = result[0] if isinstance(result, tuple) else result
            diff = float((hidden - full).abs().max().item())
    finally:
        handle.remove()
    return diff


def _export(args: argparse.Namespace) -> None:
    tokenizer, model = _load_model(args)
    args.out_dir.mkdir(parents=True, exist_ok=True)
    dataset16 = load_dataset(STS16[0], split=STS16[1])
    uniq16, pairs16, vectors16, _, states16 = _collect_split(
        model, tokenizer, dataset16, keep_tokens=True, collect_final=False
    )
    _write_embeddings(
        args.out_dir / f"{MODEL_KEY}_layer{LAYER}_sts16_embeddings.json",
        ":".join(STS16),
        pairs16,
        uniq16,
        vectors16,
    )
    torch.save(
        {"states": states16, "pairs": pairs16, "sentences": uniq16},
        args.out_dir / f"layer{LAYER}_tokens_sts16.pt",
    )

    state = load_file(str(args.safetensors))
    original_query = state[QUERY].numpy().astype(np.float32)
    baseline_trits, row_scale = _trit_rows(original_query)
    _patch_query(model, baseline_trits.astype(np.float32) * row_scale[:, None])
    tail_diff = _verify_tail(model, tokenizer)
    dataset_train = load_dataset(TRAIN[0], split=TRAIN[1])
    uniq_tr, pairs_tr, vectors_tr, final_tr, _ = _collect_split(
        model, tokenizer, dataset_train, keep_tokens=False, collect_final=True
    )
    _write_embeddings(
        args.out_dir / f"{MODEL_KEY}_layer{LAYER}_sts_train_embeddings.json",
        ":".join(TRAIN),
        pairs_tr,
        uniq_tr,
        vectors_tr,
    )
    threshold_sel = _select_real_threshold(final_tr, pairs_tr)
    protocol = {
        "model": MODEL,
        "layer": LAYER,
        "query": QUERY,
        "student_input": "mean-pooled layer 3 query input hidden states (mask mean) + L2 normalize",
        "real_forward": "replace layer 3 query weight with 384x384 trits * row absmean scale; keep f32 bias; run layers 3..5",
        "tail_vs_full_max_abs_diff": tail_diff,
        "student_training_threshold": LEGACY_THRESHOLD,
        "student_eval_grid": list(GRID_SIGN),
        "real_threshold": threshold_sel["threshold"],
        "real_grid": list(GRID_REAL),
        "real_threshold_rule": "min STS-B train wrong; tie closest to 0.80, then lower",
        "real_threshold_selection": threshold_sel,
        "note": "STS16 already exposed; exploratory; no hyperparameter retuning",
    }
    (args.out_dir / "protocol.json").write_text(
        json.dumps(protocol, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(
        json.dumps(
            {
                "sts16_pairs": len(pairs16),
                "sts16_unique": len(uniq16),
                "train_pairs": len(pairs_tr),
                "train_unique": len(uniq_tr),
                "real_threshold": threshold_sel["threshold"],
                "baseline_train_wrong": threshold_sel["baseline_train_wrong"],
                "tail_vs_full_max_abs_diff": tail_diff,
            },
            ensure_ascii=False,
        )
    )


def _run_one(args: argparse.Namespace, method: str, seed: int) -> str:
    out = args.out_dir / f"sts16_{MODEL_KEY}_layer{LAYER}_{method}_s{seed}.json"
    trits = args.out_dir / f"sts16_{MODEL_KEY}_layer{LAYER}_{method}_s{seed}.trits"
    if out.is_file() and trits.is_file():
        return f"skip existing {out}"
    cmd = [
        str(args.binary),
        "--pairs",
        str(args.out_dir / f"{MODEL_KEY}_layer{LAYER}_sts16_embeddings.json"),
        "--safetensors",
        str(args.data_dir / "all-MiniLM-L6-v2.safetensors"),
        "--query",
        QUERY,
        "--extra-train-pairs",
        str(args.out_dir / f"{MODEL_KEY}_layer{LAYER}_sts_train_embeddings.json"),
        "--all-test",
        "--guard-keep",
        "off",
        "--seed",
        str(seed),
        "--policy-seed",
        str(seed),
        *METHODS[method],
        "--eval-thresholds",
        ",".join(f"{x:.2f}" for x in GRID_SIGN),
        "--out",
        str(out),
    ]
    env = os.environ.copy()
    env["TRIT_DUMP_TRITS"] = str(trits)
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, env=env)
    return f"ran {method}/seed={seed}: {out}"


def _run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    args.out_dir.mkdir(parents=True, exist_ok=True)
    methods = [x for x in args.methods.split(",") if x]
    jobs = [(method, seed) for method in methods for seed in SEEDS]
    if args.workers <= 1:
        for method, seed in jobs:
            print(_run_one(args, method, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [pool.submit(_run_one, args, method, seed) for method, seed in jobs]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def _pair_arrays(pairs: list[dict]):
    a = torch.tensor([p["a"] for p in pairs], dtype=torch.long)
    b = torch.tensor([p["b"] for p in pairs], dtype=torch.long)
    labels = np.asarray([p["label"] == "positive" for p in pairs])
    scores = np.asarray([p["score"] for p in pairs], dtype=np.float64)
    return a, b, labels, scores


@torch.no_grad()
def _tail_embed(model, states: list[torch.Tensor]) -> torch.Tensor:
    outputs = []
    for start in range(0, len(states), BATCH_SIZE):
        batch = states[start : start + BATCH_SIZE]
        lengths = torch.tensor([len(item) for item in batch], dtype=torch.long)
        seq = int(lengths.max().item())
        hidden = torch.zeros(len(batch), seq, 384, dtype=torch.float32)
        mask = torch.zeros(len(batch), seq, dtype=torch.bool)
        for item, state in enumerate(batch):
            length = len(state)
            hidden[item, :length] = state
            mask[item, :length] = True
        mask4 = mask[:, None, None, :]
        current = hidden
        for block in model.encoder.layer[LAYER:]:
            result = block(current, attention_mask=mask4)
            current = result[0] if isinstance(result, tuple) else result
        outputs.append(_pool(current, mask))
    return torch.cat(outputs, dim=0)


def _rankdata(values: np.ndarray) -> np.ndarray:
    order = np.argsort(values, kind="mergesort")
    ranks = np.empty(len(values), dtype=np.float64)
    sorted_vals = values[order]
    i = 0
    while i < len(values):
        j = i + 1
        while j < len(values) and sorted_vals[j] == sorted_vals[i]:
            j += 1
        ranks[order[i:j]] = 0.5 * (i + j - 1) + 1
        i = j
    return ranks


def _correlations(cos: np.ndarray, scores: np.ndarray) -> dict:
    pearson = float(np.corrcoef(cos, scores)[0, 1]) if np.std(cos) > 0 else 0.0
    spearman = float(np.corrcoef(_rankdata(cos), _rankdata(scores))[0, 1]) if np.std(cos) > 0 else 0.0
    return {"pearson": pearson, "spearman": spearman}


def _metrics(cos: np.ndarray, labels: np.ndarray, threshold: float) -> dict:
    pred = cos >= threshold
    positive = labels.astype(bool)
    negative = ~positive
    tp = int((pred & positive).sum())
    tn = int((~pred & negative).sum())
    tpr = tp / max(int(positive.sum()), 1)
    tnr = tn / max(int(negative.sum()), 1)
    return {
        "threshold": float(threshold),
        "wrong": int((pred != positive).sum()),
        "balanced_accuracy": 0.5 * (tpr + tnr),
        "positive_rate": float(pred.mean()),
        "true_positive_rate": tpr,
        "true_negative_rate": tnr,
    }


def _evaluate_embedding(embed: torch.Tensor, pairs, threshold: float, labels, scores) -> dict:
    cos = (embed[pairs[0]] * embed[pairs[1]]).sum(dim=1).numpy()
    grid = [_metrics(cos, labels, t) for t in GRID_REAL]
    result = {
        "threshold": threshold,
        "metrics": {
            "train_threshold": _metrics(cos, labels, threshold),
            "fixed_0.5": _metrics(cos, labels, LEGACY_THRESHOLD),
        },
        "correlations": _correlations(cos, scores),
        "cos_median": float(np.median(cos)),
        "cos_mean": float(np.mean(cos)),
        "grid": grid,
    }
    return result


def _evaluate(args: argparse.Namespace) -> None:
    protocol = json.loads((args.out_dir / "protocol.json").read_text(encoding="utf-8"))
    threshold = float(protocol["real_threshold"])
    tokenizer, model = _load_model(args)
    payload = torch.load(
        args.out_dir / f"layer{LAYER}_tokens_sts16.pt", map_location="cpu", weights_only=False
    )
    states = [item.float() for item in payload["states"]]
    pairs = payload["pairs"]
    pair_idx = _pair_arrays(pairs)
    labels, scores = pair_idx[2], pair_idx[3]
    state = load_file(str(args.safetensors))
    original_query = state[QUERY].numpy().astype(np.float32)
    baseline_trits, row_scale = _trit_rows(original_query)

    _patch_query(model, original_query)
    reference_embed = _tail_embed(model, states)
    reference = _evaluate_embedding(reference_embed, pair_idx[:2], threshold, labels, scores)
    (args.out_dir / "real_reference.json").write_text(
        json.dumps({"model": MODEL, "layer": LAYER, "reference": "original f32 layer 3 query", **reference}, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )

    _patch_query(model, baseline_trits.astype(np.float32) * row_scale[:, None])
    baseline_embed = _tail_embed(model, states)
    baseline = _evaluate_embedding(baseline_embed, pair_idx[:2], threshold, labels, scores)
    (args.out_dir / "real_baseline.json").write_text(
        json.dumps(
            {"model": MODEL, "layer": LAYER, "baseline": "row-absmean tritized layer 3 query", **baseline},
            ensure_ascii=False,
            indent=2,
        )
        + "\n",
        encoding="utf-8",
    )

    methods = [x for x in args.methods.split(",") if x]
    for method in methods:
        for seed in SEEDS:
            trit_path = args.out_dir / f"sts16_{MODEL_KEY}_layer{LAYER}_{method}_s{seed}.trits"
            if not trit_path.is_file():
                print(f"skip missing trits {trit_path}", flush=True)
                continue
            trits = np.fromfile(trit_path, dtype=np.int8)
            if trits.size != 384 * 384:
                raise SystemExit(f"bad trits shape in {trit_path}: {trits.size}")
            trits = trits.reshape(384, 384)
            if not np.isin(trits, [-1, 0, 1]).all():
                raise SystemExit(f"bad trit values in {trit_path}")
            changed = int(np.count_nonzero(trits != baseline_trits))
            _patch_query(model, trits.astype(np.float32) * row_scale[:, None])
            embed = _tail_embed(model, states)
            item = _evaluate_embedding(embed, pair_idx[:2], threshold, labels, scores)
            merged = {
                "model": MODEL,
                "layer": LAYER,
                "method": method,
                "seed": seed,
                "changed_trits": changed,
                **item,
            }
            dest = args.out_dir / f"real_eval_{method}_s{seed}.json"
            dest.write_text(json.dumps(merged, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
            print(
                f"evaluated {method}/seed={seed} changed={changed} "
                f"wrong {baseline['metrics']['train_threshold']['wrong']}->"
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
    protocol = json.loads((args.out_dir / "protocol.json").read_text(encoding="utf-8"))
    baseline = json.loads((args.out_dir / "real_baseline.json").read_text(encoding="utf-8"))
    reference = json.loads((args.out_dir / "real_reference.json").read_text(encoding="utf-8"))
    methods = [x for x in args.methods.split(",") if x]
    for method in methods:
        reports = []
        for seed in SEEDS:
            path = args.out_dir / f"real_eval_{method}_s{seed}.json"
            rust_path = args.out_dir / f"sts16_{MODEL_KEY}_layer{LAYER}_{method}_s{seed}.json"
            if not path.is_file() or not rust_path.is_file():
                raise SystemExit(f"missing real eval or Rust report for {method}/seed={seed}")
            reports.append(
                (
                    seed,
                    json.loads(path.read_text(encoding="utf-8")),
                    json.loads(rust_path.read_text(encoding="utf-8")),
                )
            )
        changed_from_rust = []
        for seed, item, rust in reports:
            summary = rust.get("block") or rust.get("lowrank") or {}
            changed_from_rust.append(int(summary.get("changed_trits", -1)))
            if int(summary.get("changed_trits", -1)) != int(item["changed_trits"]):
                raise SystemExit(
                    f"dump mismatch {method}/seed={seed}: rust={summary.get('changed_trits')} dump={item['changed_trits']}"
                )
        base_t = baseline["metrics"]["train_threshold"]
        base_05 = baseline["metrics"]["fixed_0.5"]
        real_t = _stats(
            [base_t["wrong"]] * len(reports),
            [item[1]["metrics"]["train_threshold"]["wrong"] for item in reports],
            [base_t["balanced_accuracy"]] * len(reports),
            [item[1]["metrics"]["train_threshold"]["balanced_accuracy"] for item in reports],
            [base_t["positive_rate"]] * len(reports),
            [item[1]["metrics"]["train_threshold"]["positive_rate"] for item in reports],
        )
        real_05 = _stats(
            [base_05["wrong"]] * len(reports),
            [item[1]["metrics"]["fixed_0.5"]["wrong"] for item in reports],
            [base_05["balanced_accuracy"]] * len(reports),
            [item[1]["metrics"]["fixed_0.5"]["balanced_accuracy"] for item in reports],
            [base_05["positive_rate"]] * len(reports),
            [item[1]["metrics"]["fixed_0.5"]["positive_rate"] for item in reports],
        )
        rust_data = aggregate_extended(args.out_dir, "sts16", method, model_prefix=f"l6_layer{LAYER}")
        rust_fixed = rust_data["rules"]["fixed_0.5"]
        grid_means = []
        for index, row in enumerate(baseline["grid"]):
            grid_means.append(
                {
                    "threshold": row["threshold"],
                    "baseline_wrong": row["wrong"],
                    "final_wrong_mean": statistics.mean(
                        item[1]["grid"][index]["wrong"] for item in reports
                    ),
                }
            )
        seeds_json = []
        for seed, item, _rust in reports:
            seeds_json.append(
                {
                    "seed": seed,
                    "changed_trits": item["changed_trits"],
                    "final_wrong": item["metrics"]["train_threshold"]["wrong"],
                    "baseline_wrong": base_t["wrong"],
                    "improvement": base_t["wrong"] - item["metrics"]["train_threshold"]["wrong"],
                    "final_balanced_accuracy": item["metrics"]["train_threshold"]["balanced_accuracy"],
                    "final_positive_rate": item["metrics"]["train_threshold"]["positive_rate"],
                    "fixed_0.5_final_wrong": item["metrics"]["fixed_0.5"]["wrong"],
                    "pearson": item["correlations"]["pearson"],
                    "spearman": item["correlations"]["spearman"],
                }
            )
        out = {
            "protocol": protocol,
            "method": method,
            "reference_f32": {
                "threshold": protocol["real_threshold"],
                "metrics": reference["metrics"],
                "correlations": reference["correlations"],
            },
            "real_forward": {
                "baseline_metrics": baseline["metrics"],
                "baseline_correlations": baseline["correlations"],
                "rules": {
                    "train_threshold": real_t,
                    "fixed_0.5": real_05,
                },
                "grid_means": grid_means,
                "changed_trits_mean": statistics.mean(changed_from_rust),
                "seeds": seeds_json,
            },
            "rust_student": {
                "rules": {
                    "fixed_0.5": {
                        key: rust_fixed[key]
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
                },
                "changed_trits_mean": statistics.mean(changed_from_rust),
            },
        }
        dest = args.out_dir / f"summary_real_forward_{method}.json"
        dest.write_text(json.dumps(out, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(
            f"{method}: real T={protocol['real_threshold']:.2f} wrong "
            f"{real_t['baseline_wrong_mean']:.1f}->{real_t['final_wrong_mean']:.1f} "
            f"d={real_t['improvement_mean']:+.1f} "
            f"wins={real_t['improved_seeds']}/{real_t['flat_seeds']}/{real_t['regressed_seeds']} "
            f"bal {real_t['baseline_balanced_accuracy_mean']:.4f}->{real_t['final_balanced_accuracy_mean']:.4f}; "
            f"student fixed0.5 {rust_fixed['baseline_wrong_mean']:.1f}->{rust_fixed['final_wrong_mean']:.1f}"
        )
        print(f"wrote {dest}")


def self_test() -> int:
    weight = np.asarray([[1.0, -1.0, 0.0], [0.2, 0.0, -0.2], [0.0, 0.0, 0.0]], dtype=np.float32)
    trits, scale = _trit_rows(weight)
    assert trits.shape == weight.shape and set(np.unique(trits)).issubset({-1, 0, 1})
    assert trits[2].tolist() == [0, 0, 0] and float(scale[2]) == 1.0
    cos = np.asarray([0.9, 0.4, 0.8])
    labels = np.asarray([True, False, True])
    assert _metrics(cos, labels, 0.5)["wrong"] == 0
    assert _wrong_for_threshold(cos, labels, 0.9) == 1
    print("sts_real_transformer self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["export", "run", "evaluate", "summarize"])
    parser.add_argument("--data-dir", type=Path, default=Path.home() / "trit-data/miniLM-sts")
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=Path.home() / "trit-data/miniLM-sts/exp_real_forward_sts16",
    )
    parser.add_argument("--safetensors", type=Path, default=None)
    parser.add_argument("--snapshot", type=Path, default=None)
    parser.add_argument("--binary", type=Path, default=ROOT / "target/release/examples/sts_beam_loop")
    parser.add_argument("--methods", default="block,lowrank")
    parser.add_argument("--method", default="block")
    parser.add_argument("--workers", type=int, default=1)
    args = parser.parse_args()
    if args.safetensors is None:
        args.safetensors = args.data_dir / "all-MiniLM-L6-v2.safetensors"
    return args


def main() -> None:
    args = _parse_args()
    if args.mode == "export":
        _export(args)
    elif args.mode == "run":
        if args.method not in METHODS:
            raise SystemExit(f"unknown method: {args.method}")
        _run(args)
    elif args.mode == "evaluate":
        _evaluate(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
