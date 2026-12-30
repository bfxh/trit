#!/usr/bin/env python3
"""跨 backbone 真实 Transformer 前向验证（§30，L12/BGE 末层 query，探索性）。

复用 §27 冻结学生协议，对 all-MiniLM-L12-v2（mean pooling）与 BGE-small
（CLS pooling）的 layer 11 query 训练 block/lowrank，并放回真实 layer 11..11
前向评估 STS16/STS14/STS15。
用法：
  python3 scripts/sts_real_cross_backbone.py export --model l12
  python3 scripts/sts_real_cross_backbone.py run --model l12 --workers 2
  python3 scripts/sts_real_cross_backbone.py export-external --model l12 --datasets sts14,sts15
  python3 scripts/sts_real_cross_backbone.py evaluate --model l12 --datasets sts16,sts14,sts15
  python3 scripts/sts_real_cross_backbone.py summarize --model l12 --datasets sts16,sts14,sts15
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import os
import statistics
import subprocess
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F

from datasets import load_dataset
from safetensors.torch import load_file
from transformers import AutoConfig, AutoModel, AutoTokenizer

import sts_real_transformer as base
from sts_external_prereg import SEEDS, bootstrap_seed_ci, sign_test_p

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = Path.home() / "trit-data/miniLM-sts"
LAYER = 11
TRAIN = base.TRAIN
DATASETS = {
    "sts16": ("mteb/sts16-sts", "test"),
    "sts14": ("mteb/sts14-sts", "test"),
    "sts15": ("mteb/sts15-sts", "test"),
}
MODELS = {
    "l12": {
        "model_id": "sentence-transformers/all-MiniLM-L12-v2",
        "safetensors": "all-MiniLM-L12-v2.safetensors",
        "pooling": "mean",
    },
    "bge": {
        "model_id": "BAAI/bge-small-en-v1.5",
        "safetensors": "bge-small-en-v1.5.safetensors",
        "pooling": "cls",
    },
}


def _query(layer: int = LAYER) -> str:
    return f"encoder.layer.{layer}.attention.self.query.weight"


def _model_dir(args: argparse.Namespace) -> Path:
    return args.out_dir / args.model


def _load_model(spec: dict, safetensors: Path):
    tokenizer = AutoTokenizer.from_pretrained(spec["model_id"])
    config = AutoConfig.from_pretrained(spec["model_id"])
    model = AutoModel.from_config(config)
    state = load_file(str(safetensors))
    missing, _ = model.load_state_dict(state, strict=False)
    if missing:
        raise SystemExit(f"missing weights for {spec['model_id']}: {missing[:5]}")
    model.eval()
    return tokenizer, model


def _pool(hidden: torch.Tensor, mask: torch.Tensor, pooling: str) -> torch.Tensor:
    if pooling == "cls":
        return F.normalize(hidden[:, 0], p=2, dim=1)
    scaled = mask.unsqueeze(-1).float()
    pooled = (hidden * scaled).sum(dim=1) / scaled.sum(dim=1).clamp(min=1e-9)
    return F.normalize(pooled, p=2, dim=1)


def _write_embeddings(dest: Path, spec: dict, source: str, pairs: list[dict], uniq: list[str], vectors: list) -> None:
    out = []
    for pair in pairs:
        out.append(
            {
                "sentence1": uniq[pair["a"]],
                "sentence2": uniq[pair["b"]],
                "a": vectors[pair["a"]],
                "b": vectors[pair["b"]],
                "score": pair["score"],
                "label": pair["label"],
            }
        )
    positive = sum(item["label"] == "positive" for item in out)
    payload = {
        "source": source,
        "model": spec["model_id"],
        "dim": 384,
        "score_threshold": 4.0,
        "pairs_count": len(out),
        "positive": positive,
        "negative": len(out) - positive,
        "pairs": out,
    }
    dest.write_text(json.dumps(payload, ensure_ascii=False) + "\n", encoding="utf-8")


def _collect_split(model, tokenizer, rows, spec: dict, keep_tokens: bool, collect_final: bool):
    pooling = spec["pooling"]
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
            {"a": index[left], "b": index[right], "score": score, "label": "positive" if score >= 4.0 else "negative"}
        )
    captured = []
    handle = model.encoder.layer[LAYER].attention.self.query.register_forward_hook(
        lambda _m, inputs, _out: captured.append(inputs[0].detach())
    )
    vectors, final_vectors, states = [], [], []
    try:
        with torch.no_grad():
            for start in range(0, len(uniq), base.BATCH_SIZE):
                batch = uniq[start : start + base.BATCH_SIZE]
                encoded = tokenizer(
                    batch,
                    padding=True,
                    truncation=True,
                    max_length=base.MAX_LENGTH,
                    return_tensors="pt",
                )
                captured.clear()
                output = model(**encoded)
                query_input = captured[0]
                mask = encoded["attention_mask"]
                vectors.extend(_pool(query_input, mask, pooling).tolist())
                if collect_final:
                    final_vectors.extend(_pool(output.last_hidden_state, mask, pooling).tolist())
                if keep_tokens:
                    lengths = mask.sum(dim=1).tolist()
                    for item, length in enumerate(lengths):
                        states.append(query_input[item, : int(length)].clone().cpu())
    finally:
        handle.remove()
    return uniq, pairs, vectors, final_vectors, states


def _patch_query(model, weight: np.ndarray) -> None:
    module = model.encoder.layer[LAYER].attention.self.query
    with torch.no_grad():
        module.weight.copy_(torch.from_numpy(np.ascontiguousarray(weight, dtype=np.float32)))


@torch.no_grad()
def _tail_embed(model, states: list[torch.Tensor], pooling: str) -> torch.Tensor:
    outputs = []
    for start in range(0, len(states), base.BATCH_SIZE):
        batch = states[start : start + base.BATCH_SIZE]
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
        outputs.append(_pool(current, mask, pooling))
    return torch.cat(outputs, dim=0)


def _verify_tail(model, tokenizer, spec: dict) -> float:
    texts = ["the cat sat on the mat", "a dog ran through the park"]
    encoded = tokenizer(texts, padding=True, truncation=True, max_length=base.MAX_LENGTH, return_tensors="pt")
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


def _export_student(args: argparse.Namespace) -> None:
    spec = dict(MODELS[args.model])
    if args.safetensors is not None:
        args.safetensors = Path(args.safetensors)
    out_dir = _model_dir(args)
    out_dir.mkdir(parents=True, exist_ok=True)
    tokenizer, model = _load_model(spec, args.safetensors)
    rows16 = load_dataset(DATASETS["sts16"][0], split=DATASETS["sts16"][1])
    uniq16, pairs16, vectors16, _, states16 = _collect_split(
        model, tokenizer, rows16, spec, keep_tokens=True, collect_final=False
    )
    _write_embeddings(
        out_dir / f"{args.model}_layer{LAYER}_sts16_embeddings.json",
        spec,
        ":".join(DATASETS["sts16"]),
        pairs16,
        uniq16,
        vectors16,
    )
    torch.save(
        {"states": states16, "pairs": pairs16, "sentences": uniq16},
        out_dir / f"layer{LAYER}_tokens_sts16.pt",
    )
    query = _query()
    state = load_file(str(args.safetensors))
    original_query = state[query].numpy().astype(np.float32)
    baseline_trits, row_scale = base._trit_rows(original_query)
    _patch_query(model, baseline_trits.astype(np.float32) * row_scale[:, None])
    tail_diff = _verify_tail(model, tokenizer, spec)
    rows_tr = load_dataset(TRAIN[0], split=TRAIN[1])
    uniq_tr, pairs_tr, vectors_tr, final_tr, _ = _collect_split(
        model, tokenizer, rows_tr, spec, keep_tokens=False, collect_final=True
    )
    _write_embeddings(
        out_dir / f"{args.model}_layer{LAYER}_sts_train_embeddings.json",
        spec,
        ":".join(TRAIN),
        pairs_tr,
        uniq_tr,
        vectors_tr,
    )
    threshold_sel = base._select_real_threshold(final_tr, pairs_tr)
    protocol = {
        "model_key": args.model,
        "model": spec["model_id"],
        "layer": LAYER,
        "query": query,
        "pooling": spec["pooling"],
        "student_input": f"layer {LAYER} query input hidden states with {spec['pooling']} pooling + L2 normalize",
        "real_forward": f"replace layer {LAYER} query weight with 384x384 trits * row absmean scale; keep f32 bias; run layer {LAYER} block with {spec['pooling']} pooling",
        "tail_vs_full_max_abs_diff": tail_diff,
        "student_training_threshold": base.LEGACY_THRESHOLD,
        "student_eval_grid": list(base.GRID_SIGN),
        "real_threshold": threshold_sel["threshold"],
        "real_grid": list(base.GRID_REAL),
        "real_threshold_rule": "min STS-B train wrong; tie closest to 0.80, then lower",
        "real_threshold_selection": threshold_sel,
        "note": "STS16/STS14/STS15 already exposed; exploratory cross-backbone last-layer check; no hyperparameter retuning",
    }
    (out_dir / "protocol.json").write_text(json.dumps(protocol, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(
        json.dumps(
            {
                "model": args.model,
                "layer": LAYER,
                "pooling": spec["pooling"],
                "sts16_pairs": len(pairs16),
                "train_pairs": len(pairs_tr),
                "real_threshold": threshold_sel["threshold"],
                "baseline_train_wrong": threshold_sel["baseline_train_wrong"],
                "tail_vs_full_max_abs_diff": tail_diff,
            },
            ensure_ascii=False,
        ),
        flush=True,
    )


def _export_external(args: argparse.Namespace) -> None:
    spec = dict(MODELS[args.model])
    if args.safetensors is not None:
        args.safetensors = Path(args.safetensors)
    out_dir = _model_dir(args)
    out_dir.mkdir(parents=True, exist_ok=True)
    tokenizer, model = _load_model(spec, args.safetensors)
    for name in [x for x in args.datasets.split(",") if x]:
        if name not in DATASETS or name == "sts16":
            continue
        dataset, split = DATASETS[name]
        rows = load_dataset(dataset, split=split)
        uniq, pairs, _, _, states = _collect_split(model, tokenizer, rows, spec, keep_tokens=True, collect_final=False)
        dest = out_dir / f"layer{LAYER}_tokens_{name}.pt"
        torch.save({"states": states, "pairs": pairs, "sentences": uniq}, dest)
        print(
            json.dumps(
                {"model": args.model, "dataset": name, "pairs": len(pairs), "unique": len(uniq), "path": str(dest)},
                ensure_ascii=False,
            ),
            flush=True,
        )


def _run_one(args: argparse.Namespace, method: str, seed: int) -> str:
    out_dir = _model_dir(args)
    out = out_dir / f"sts16_{args.model}_layer{LAYER}_{method}_s{seed}.json"
    trits = out_dir / f"sts16_{args.model}_layer{LAYER}_{method}_s{seed}.trits"
    if out.is_file() and trits.is_file():
        return f"skip existing {out}"
    cmd = [
        str(args.binary),
        "--pairs",
        str(out_dir / f"{args.model}_layer{LAYER}_sts16_embeddings.json"),
        "--safetensors",
        str(args.safetensors),
        "--query",
        _query(),
        "--extra-train-pairs",
        str(out_dir / f"{args.model}_layer{LAYER}_sts_train_embeddings.json"),
        "--all-test",
        "--guard-keep",
        "off",
        "--seed",
        str(seed),
        "--policy-seed",
        str(seed),
        *base.METHODS[method],
        "--eval-thresholds",
        ",".join(f"{x:.2f}" for x in base.GRID_SIGN),
        "--out",
        str(out),
    ]
    env = os.environ.copy()
    env["TRIT_DUMP_TRITS"] = str(trits)
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, env=env)
    return f"ran {args.model} {method}/seed={seed}"


def _run(args: argparse.Namespace) -> None:
    if not args.binary.is_file():
        raise SystemExit(f"missing release binary: {args.binary}")
    out_dir = _model_dir(args)
    out_dir.mkdir(parents=True, exist_ok=True)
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


def _evaluate(args: argparse.Namespace) -> None:
    spec = dict(MODELS[args.model])
    out_dir = _model_dir(args)
    protocol = json.loads((out_dir / "protocol.json").read_text(encoding="utf-8"))
    threshold = float(protocol["real_threshold"])
    tokenizer, model = _load_model(spec, args.safetensors)
    del tokenizer
    state = load_file(str(args.safetensors))
    query = _query()
    original_query = state[query].numpy().astype(np.float32)
    baseline_trits, row_scale = base._trit_rows(original_query)
    baseline_weight = baseline_trits.astype(np.float32) * row_scale[:, None]
    methods = [x for x in args.methods.split(",") if x]
    for name in [x for x in args.datasets.split(",") if x]:
        payload = torch.load(out_dir / f"layer{LAYER}_tokens_{name}.pt", map_location="cpu", weights_only=False)
        states = [item.float() for item in payload["states"]]
        pairs = payload["pairs"]
        pair_idx = base._pair_arrays(pairs)
        labels, scores = pair_idx[2], pair_idx[3]
        _patch_query(model, original_query)
        reference = base._evaluate_embedding(_tail_embed(model, states, spec["pooling"]), pair_idx[:2], threshold, labels, scores)
        (out_dir / f"real_reference_{name}.json").write_text(
            json.dumps(
                {"dataset": name, "model": spec["model_id"], "layer": LAYER, "reference": f"original f32 layer {LAYER} query", **reference},
                ensure_ascii=False,
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
        _patch_query(model, baseline_weight)
        baseline = base._evaluate_embedding(_tail_embed(model, states, spec["pooling"]), pair_idx[:2], threshold, labels, scores)
        (out_dir / f"real_baseline_{name}.json").write_text(
            json.dumps(
                {"dataset": name, "model": spec["model_id"], "layer": LAYER, "baseline": f"row-absmean tritized layer {LAYER} query", **baseline},
                ensure_ascii=False,
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
        print(
            f"{args.model} {name} baseline T={threshold:.2f}: wrong={baseline['metrics']['train_threshold']['wrong']} "
            f"bal={baseline['metrics']['train_threshold']['balanced_accuracy']:.4f} pos={baseline['metrics']['train_threshold']['positive_rate']:.4f}",
            flush=True,
        )
        for method in methods:
            for seed in SEEDS:
                trit_path = out_dir / f"sts16_{args.model}_layer{LAYER}_{method}_s{seed}.trits"
                if not trit_path.is_file():
                    raise SystemExit(f"missing {trit_path}")
                trits = np.fromfile(trit_path, dtype=np.int8)
                if trits.size != 384 * 384 or not np.isin(trits, [-1, 0, 1]).all():
                    raise SystemExit(f"bad trits {trit_path}")
                trits = trits.reshape(384, 384)
                changed = int(np.count_nonzero(trits != baseline_trits))
                _patch_query(model, trits.astype(np.float32) * row_scale[:, None])
                item = base._evaluate_embedding(_tail_embed(model, states, spec["pooling"]), pair_idx[:2], threshold, labels, scores)
                merged = {"dataset": name, "model": spec["model_id"], "layer": LAYER, "method": method, "seed": seed, "changed_trits": changed, **item}
                (out_dir / f"real_eval_{name}_{method}_s{seed}.json").write_text(
                    json.dumps(merged, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
                )
                print(
                    f"{args.model} {name} {method}/s{seed}: wrong {baseline['metrics']['train_threshold']['wrong']}->{item['metrics']['train_threshold']['wrong']}",
                    flush=True,
                )


def _stats(base_wrong, final_wrong, base_bal, final_bal, base_pos, final_pos) -> dict:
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
    out_dir = _model_dir(args)
    protocol = json.loads((out_dir / "protocol.json").read_text(encoding="utf-8"))
    threshold = float(protocol["real_threshold"])
    methods = [x for x in args.methods.split(",") if x]
    summary = {"protocol": protocol, "datasets": {}}
    for name in [x for x in args.datasets.split(",") if x]:
        baseline = json.loads((out_dir / f"real_baseline_{name}.json").read_text(encoding="utf-8"))
        reference = json.loads((out_dir / f"real_reference_{name}.json").read_text(encoding="utf-8"))
        base_t = baseline["metrics"]["train_threshold"]
        base_05 = baseline["metrics"]["fixed_0.5"]
        ds_out = {
            "baseline_metrics": baseline["metrics"],
            "baseline_correlations": baseline["correlations"],
            "reference_f32": {"metrics": reference["metrics"], "correlations": reference["correlations"]},
            "methods": {},
        }
        for method in methods:
            items = []
            for seed in SEEDS:
                path = out_dir / f"real_eval_{name}_{method}_s{seed}.json"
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
            grid_rows = [
                {
                    "threshold": row["threshold"],
                    "baseline_wrong": row["wrong"],
                    "final_wrong_mean": statistics.mean(item[1]["grid"][index]["wrong"] for item in items),
                }
                for index, row in enumerate(baseline["grid"])
            ]
            entry = {
                "rules": {"train_threshold": real_t, "fixed_0.5": real_05},
                "grid_means": grid_rows,
                "correlations_mean": {
                    "pearson": statistics.mean(item[1]["correlations"]["pearson"] for item in items),
                    "spearman": statistics.mean(item[1]["correlations"]["spearman"] for item in items),
                },
                "seeds": seeds_json,
            }
            if name == "sts16":
                reports = []
                for seed, _ in items:
                    report_path = out_dir / f"sts16_{args.model}_layer{LAYER}_{method}_s{seed}.json"
                    reports.append(json.loads(report_path.read_text(encoding="utf-8")))
                student_b = [r["baseline"]["test"]["wrong"] for r in reports]
                student_f = [r["final"]["test"]["wrong"] for r in reports]
                student_imp = [b - f for b, f in zip(student_b, student_f)]
                entry["student_fixed_0.5"] = {
                    "baseline_wrong_mean": statistics.mean(student_b),
                    "final_wrong_mean": statistics.mean(student_f),
                    "improvement_mean": statistics.mean(student_imp),
                    "improvement_ci95": bootstrap_seed_ci(student_imp),
                    "sign_test_p": sign_test_p(student_imp),
                    "improved_seeds": sum(x > 0 for x in student_imp),
                    "flat_seeds": sum(x == 0 for x in student_imp),
                    "regressed_seeds": sum(x < 0 for x in student_imp),
                }
            ds_out["methods"][method] = entry
            msg = (
                f"{args.model} {name}/{method}: T={threshold:.2f} wrong {real_t['baseline_wrong_mean']:.1f}->"
                f"{real_t['final_wrong_mean']:.1f} d={real_t['improvement_mean']:+.1f} "
                f"wins={real_t['improved_seeds']}/{real_t['flat_seeds']}/{real_t['regressed_seeds']} "
                f"p={real_t['sign_test_p']:.4f} bal {real_t['baseline_balanced_accuracy_mean']:.4f}->"
                f"{real_t['final_balanced_accuracy_mean']:.4f} fixed0.5 d={real_05['improvement_mean']:+.1f}"
            )
            if name == "sts16":
                msg += f" student d={entry['student_fixed_0.5']['improvement_mean']:+.1f}"
            print(msg, flush=True)
        summary["datasets"][name] = ds_out
    dest = out_dir / "summary_real_forward.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {dest}")


def self_test() -> int:
    assert _query() == "encoder.layer.11.attention.self.query.weight"
    assert MODELS["l12"]["pooling"] == "mean" and MODELS["bge"]["pooling"] == "cls"
    hidden = torch.tensor([[[1.0, 0.0], [3.0, 0.0]], [[0.0, 2.0], [0.0, 4.0]]])
    mask = torch.tensor([[1, 1], [1, 0]])
    assert torch.allclose(_pool(hidden, mask, "mean")[0], torch.tensor([1.0, 0.0]))
    assert torch.allclose(_pool(hidden, mask, "cls")[1], torch.tensor([0.0, 1.0]))
    stats = _stats([10, 10], [8, 10], [0.5, 0.5], [0.55, 0.5], [0.2, 0.2], [0.21, 0.2])
    assert stats["improvement_mean"] == 1.0 and stats["improved_seeds"] == 1
    print("sts_real_cross_backbone self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["export", "run", "export-external", "evaluate", "summarize"])
    parser.add_argument("--model", choices=sorted(MODELS), required=True)
    parser.add_argument("--out-dir", type=Path, default=DATA_DIR / "exp_real_forward_cross")
    parser.add_argument("--data-dir", type=Path, default=DATA_DIR)
    parser.add_argument("--safetensors", type=Path, default=None)
    parser.add_argument("--binary", type=Path, default=ROOT / "target/release/examples/sts_beam_loop")
    parser.add_argument("--methods", default="block,lowrank")
    parser.add_argument("--datasets", default="sts16,sts14,sts15")
    parser.add_argument("--workers", type=int, default=1)
    args = parser.parse_args()
    if args.safetensors is None:
        args.safetensors = args.data_dir / MODELS[args.model]["safetensors"]
    return args


def main() -> None:
    args = _parse_args()
    if args.mode == "export":
        _export_student(args)
    elif args.mode == "export-external":
        _export_external(args)
    elif args.mode == "run":
        _run(args)
    elif args.mode == "evaluate":
        _evaluate(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
