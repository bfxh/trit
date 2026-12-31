#!/usr/bin/env python3
"""全模型三值化基线与真实端到端反传结构编辑（§32，L6 layer 3 QKVO，探索性）。

两部分：
1. 全模型三值化零样本评估：把 all-MiniLM-L6-v2 6 层 encoder 的全部 36 个
   Linear 权重按 row-absmean 三值化（attention Q/K/V/O 与 FFN intermediate/
   output.dense），比较 f32 / attn / ffn / all 四种权重组态，在 STS-B train
   上按 0.50-0.95 网格最小化 wrong 选阈值，评估 STS16/STS14/STS15。
2. 真实端到端反传：沿用 §31 layer 3 Q/K/V/O 联合三值 baseline 与连续松弛
   block/lowrank，但训练前向从缓存 layer 3 输入状态一直跑真实 layers 3..5 +
   mean pooling + L2 normalize，以最终句向量的 pair margin logistic loss
   反传（不是 §31 的 layer 3 block 局部目标），训练后重新三值化并评估。

用法：
  python3 scripts/sts_real_fullmodel_e2e.py prepare
  python3 scripts/sts_real_fullmodel_e2e.py full-eval
  python3 scripts/sts_real_fullmodel_e2e.py train --methods block,lowrank --workers 2
  python3 scripts/sts_real_fullmodel_e2e.py evaluate --methods block,lowrank
  python3 scripts/sts_real_fullmodel_e2e.py summarize --methods block,lowrank
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import statistics
import time
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F

import sts_real_joint_qkvo as prev
from sts_external_prereg import SEEDS
from sts_real_transformer import GRID_REAL, REAL_THRESHOLD_CENTER, _pool, _wrong_for_threshold

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = Path.home() / "trit-data/miniLM-sts"
OUT_DIR = DATA_DIR / "exp_real_fullmodel_e2e"
TOKEN_FILES = prev.TOKEN_FILES
TRAIN_TOKENS = prev.OUT_DIR / "layer3_tokens_sts_train.pt"
MODEL = prev.base.MODEL
VARIANTS = ("f32", "attn", "ffn", "all")
DATASETS = ("sts16", "sts14", "sts15")


def _snapshot_path() -> Path:
    return prev._snapshot()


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


def _apply_full_variant(model, state, variant: str) -> None:
    linears = _all_linears(model)
    with torch.no_grad():
        for name, module in linears:
            original = state[name + ".weight"]
            selected = (
                variant == "all"
                or (variant == "attn" and ".attention." in name)
                or (variant == "ffn" and ".attention." not in name)
            )
            value = _trit_torch(original) if selected else original
            module.weight.copy_(value)


def _encode_sentences(tokenizer, sentences: list[str]) -> dict[str, torch.Tensor]:
    encoded = tokenizer(
        sentences,
        padding=True,
        truncation=True,
        max_length=prev.base.MAX_LENGTH,
        return_tensors="pt",
    )
    return encoded


@torch.no_grad()
def _full_embed(model, encoded: dict[str, torch.Tensor], batch_size: int = 128) -> torch.Tensor:
    outputs = []
    total = encoded["input_ids"].shape[0]
    for start in range(0, total, batch_size):
        chunk = {key: value[start : start + batch_size] for key, value in encoded.items()}
        hidden = model(**chunk).last_hidden_state
        outputs.append(_pool(hidden, chunk["attention_mask"]))
    return torch.cat(outputs, dim=0)


def _select_threshold_scores(cos: np.ndarray, labels: np.ndarray) -> dict:
    rows = [(float(threshold), _wrong_for_threshold(cos, labels, threshold)) for threshold in GRID_REAL]
    best = min(rows, key=lambda item: (item[1], abs(item[0] - REAL_THRESHOLD_CENTER), item[0]))
    return {
        "threshold": best[0],
        "baseline_train_wrong": best[1],
        "pairs": int(len(labels)),
        "rows": [{"threshold": t, "wrong": w} for t, w in rows],
    }


def _full_eval(args) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    tokenizer, model, state = prev._load_model(args.safetensors)
    payloads = {"train": torch.load(TRAIN_TOKENS, map_location="cpu", weights_only=False)}
    for name in DATASETS:
        payloads[name] = torch.load(TOKEN_FILES[name], map_location="cpu", weights_only=False)
    encoded = {name: _encode_sentences(tokenizer, payload["sentences"]) for name, payload in payloads.items()}
    pair_data = {name: prev.base._pair_arrays(payload["pairs"]) for name, payload in payloads.items()}
    summary = {"protocol": {"variants": list(VARIANTS), "datasets": list(DATASETS),
                            "threshold_rule": "min STS-B train wrong on 0.50-0.95 46-point grid; tie closest to 0.80, then lower",
                            "model": MODEL, "max_length": prev.base.MAX_LENGTH,
                            "note": "exploratory zero-shot full-model row-absmean ternarization; STS16/STS14/STS15 already exposed"},
               "variants": {}}
    for variant in VARIANTS:
        _apply_full_variant(model, state, variant)
        train_embed = _full_embed(model, encoded["train"])
        a, b, labels, scores = pair_data["train"]
        cos_train = (train_embed[a] * train_embed[b]).sum(dim=1).numpy()
        threshold_sel = _select_threshold_scores(cos_train, labels)
        threshold = float(threshold_sel["threshold"])
        entry = {"threshold_selection": threshold_sel, "datasets": {}}
        for name in DATASETS:
            embed = _full_embed(model, encoded[name])
            a, b, labels, scores = pair_data[name]
            item = prev.base._evaluate_embedding(embed, (a, b), threshold, labels, scores)
            entry["datasets"][name] = item
            (args.out_dir / f"full_eval_{variant}_{name}.json").write_text(
                json.dumps({"variant": variant, "dataset": name, **item}, ensure_ascii=False, indent=2) + "\n",
                encoding="utf-8",
            )
            metric = item["metrics"]["train_threshold"]
            print(f"full {variant}/{name}: T={threshold:.2f} wrong={metric['wrong']} "
                  f"bal={metric['balanced_accuracy']:.4f} pearson={item['correlations']['pearson']:.4f}", flush=True)
        summary["variants"][variant] = entry
    (args.out_dir / "full_summary.json").write_text(
        json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"wrote {args.out_dir / 'full_summary.json'}", flush=True)


def _prepare(args) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    train_payload = torch.load(TRAIN_TOKENS, map_location="cpu", weights_only=False)
    states = [item.float() for item in train_payload["states"]]
    pairs = train_payload["pairs"]
    tokenizer, model, state = prev._load_model(args.safetensors)
    del tokenizer
    base_trits, scales = prev._baseline_mats(state)
    prev._patch(model, base_trits, scales)
    with torch.no_grad():
        embed = prev._embed_subset(model, states, list(range(len(states))), last_layer=5)
    a, b, labels, scores = prev.base._pair_arrays(pairs)
    cos = (embed[a] * embed[b]).sum(dim=1).numpy()
    threshold_sel = _select_threshold_scores(cos, labels)
    protocol = {
        "model": MODEL, "layer": prev.LAYER, "pooling": prev.POOLING,
        "edit_matrices": [name for _key, name in prev.MATRICES],
        "baseline": "layer 3 Q/K/V/O row-absmean trits * row scale; other weights f32",
        "real_forward": "from cached layer 3 input token states run real layers 3..5 + mask mean pooling + L2 normalize",
        "threshold": threshold_sel["threshold"], "threshold_selection": threshold_sel,
        "objective": "real end-to-end tail output: pair margin logistic on final normalized sentence embeddings (not layer 3 block)",
        "training": {
            "steps": prev.STEPS, "batch_pairs": prev.BATCH_PAIRS, "lr": prev.LR,
            "weight_decay": prev.WEIGHT_DECAY, "margin_threshold": prev.STUDENT_THRESHOLD,
            "margin_buffer": prev.MARGIN_BUFFER, "loss_scale": prev.LOSS_SCALE,
            "block": {"blocks": prev.BLOCKS, "rank": prev.BLOCK_RANK},
            "lowrank": {"rank": prev.LOWRANK}, "seeds": list(SEEDS),
        },
        "note": "exploratory end-to-end objective test on §31 layer-3 QKVO baseline; STS16/STS14/STS15 already exposed",
    }
    (args.out_dir / "protocol.json").write_text(json.dumps(protocol, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"threshold": threshold_sel["threshold"], "baseline_train_wrong": threshold_sel["baseline_train_wrong"]}), flush=True)


def _train_one(args, method: str, seed: int) -> str:
    out_dir = args.out_dir
    trit_path = out_dir / f"e2e_qkvo_{method}_s{seed}.trits"
    out_path = out_dir / f"e2e_qkvo_{method}_s{seed}.json"
    if out_path.is_file() and trit_path.is_file():
        return f"skip existing {out_path}"
    torch.set_num_threads(getattr(args, "threads", 1))
    tokenizer, model, state = prev._load_model(args.safetensors)
    del tokenizer
    payload = torch.load(TRAIN_TOKENS, map_location="cpu", weights_only=False)
    states = [item.float() for item in payload["states"]]
    pairs = payload["pairs"]
    base_trits, scales = prev._baseline_mats(state)
    mask = next(iter(prev._mask_triples().values()))
    params = prev._make_params(method, seed)
    flat = [p for pair in params.values() for p in pair]
    optimizer = torch.optim.AdamW(flat, lr=prev.LR, weight_decay=prev.WEIGHT_DECAY, betas=(0.9, 0.999), eps=1e-8)
    rng = np.random.default_rng(seed ^ 0x51A7BEEF)
    order = rng.permutation(len(pairs))
    cursor = 0
    modules = prev._modules(model)
    orig = [m.weight for m in modules]
    losses = []
    started = time.time()
    try:
        for _step in range(prev.STEPS):
            if cursor + prev.BATCH_PAIRS > len(order):
                order = rng.permutation(len(pairs))
                cursor = 0
            batch_ids = order[cursor : cursor + prev.BATCH_PAIRS]
            cursor += prev.BATCH_PAIRS
            deltas = prev._deltas(params, method, mask)
            for module, (key, _name) in zip(modules, prev.MATRICES):
                weight = (torch.from_numpy(base_trits[key].astype(np.float32)) + deltas[key]) * torch.from_numpy(scales[key][:, None])
                module._parameters["weight"] = weight
            needed: list[int] = []
            remap: dict[int, int] = {}
            for pidx in batch_ids:
                pair = pairs[int(pidx)]
                for side in ("a", "b"):
                    src = int(pair[side])
                    if src not in remap:
                        remap[src] = len(needed)
                        needed.append(src)
            # real end-to-end tail: layers 3..5 -> mean pooling -> L2 normalize
            embed = prev._embed_subset(model, states, needed, last_layer=5)
            a = torch.tensor([remap[int(pairs[int(i)]["a"])] for i in batch_ids], dtype=torch.long)
            b = torch.tensor([remap[int(pairs[int(i)]["b"])] for i in batch_ids], dtype=torch.long)
            labels = torch.tensor([1.0 if pairs[int(i)]["label"] == "positive" else -1.0 for i in batch_ids], dtype=torch.float32)
            cos = (embed[a] * embed[b]).sum(dim=1)
            margin = labels * (cos - prev.STUDENT_THRESHOLD)
            loss = F.softplus((prev.MARGIN_BUFFER - margin) * prev.LOSS_SCALE).mean()
            optimizer.zero_grad(set_to_none=True)
            loss.backward()
            optimizer.step()
            losses.append(float(loss.item()))
    finally:
        for module, weight in zip(modules, orig):
            module._parameters["weight"] = weight
    deltas = prev._deltas({k: (v[0].detach(), v[1].detach()) for k, v in params.items()}, method, mask)
    all_trits = []
    changed = {}
    for key, _name in prev.MATRICES:
        final = prev._quant_matrix(base_trits[key], deltas[key].numpy())
        changed[key] = int(np.count_nonzero(final != base_trits[key]))
        all_trits.append(final)
    stack = np.stack(all_trits, axis=0).astype(np.int8)
    stack.tofile(trit_path)
    report = {
        "method": method, "seed": seed, "objective": "real layers 3..5 final embedding pair margin",
        "steps": prev.STEPS, "batch_pairs": prev.BATCH_PAIRS, "lr": prev.LR,
        "weight_decay": prev.WEIGHT_DECAY, "threshold": prev.STUDENT_THRESHOLD,
        "margin_buffer": prev.MARGIN_BUFFER, "loss_scale": prev.LOSS_SCALE,
        "changed_trits": changed, "changed_total": sum(changed.values()),
        "initial_loss": statistics.mean(losses[:5]), "final_loss": statistics.mean(losses[-5:]),
        "elapsed_sec": time.time() - started,
    }
    out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return f"ran e2e {method}/s{seed}: changed={changed} loss={report['initial_loss']:.3f}->{report['final_loss']:.3f} elapsed={report['elapsed_sec']:.0f}s"


def _train(args) -> None:
    methods = [x for x in args.methods.split(",") if x]
    jobs = [(method, seed) for method in methods for seed in SEEDS]
    if args.workers <= 1:
        for method, seed in jobs:
            print(_train_one(args, method, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as pool:
        futures = [pool.submit(_train_one, args, method, seed) for method, seed in jobs]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def _calibrate(args) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    tokenizer, model, state = prev._load_model(args.safetensors)
    del tokenizer
    base_trits, scales = prev._baseline_mats(state)
    payload = torch.load(TRAIN_TOKENS, map_location="cpu", weights_only=False)
    states = [item.float() for item in payload["states"]]
    pair_idx = prev.base._pair_arrays(payload["pairs"])
    indices = list(range(len(states)))
    methods = [x for x in args.methods.split(",") if x]
    for method in methods:
        for seed in SEEDS:
            out_path = args.out_dir / f"e2e_train_calib_{method}_s{seed}.json"
            if out_path.is_file():
                continue
            stack = np.fromfile(args.out_dir / f"e2e_qkvo_{method}_s{seed}.trits", dtype=np.int8).reshape(4, 384, 384)
            weights = {key: stack[i].astype(np.float32) * scales[key][:, None] for i, (key, _name) in enumerate(prev.MATRICES)}
            with torch.no_grad():
                prev._patch(model, None, None, weights=weights)
                embed = prev._embed_subset(model, states, indices, last_layer=5)
            cos = (embed[pair_idx[0]] * embed[pair_idx[1]]).sum(dim=1).numpy()
            sel = _select_threshold_scores(cos, pair_idx[2])
            out_path.write_text(json.dumps({"method": method, "seed": seed, **sel}, indent=2) + "\n", encoding="utf-8")
            print(f"calibrated {method}/s{seed}: T={sel['threshold']:.2f} train_wrong={sel['baseline_train_wrong']}", flush=True)


def _evaluate(args) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol = json.loads((args.out_dir / "protocol.json").read_text(encoding="utf-8"))
    threshold = float(protocol["threshold"])
    tokenizer, model, state = prev._load_model(args.safetensors)
    del tokenizer
    base_trits, scales = prev._baseline_mats(state)
    original = {key: state[name].numpy().astype(np.float32) for key, name in prev.MATRICES}
    methods = [x for x in args.methods.split(",") if x]
    for name in [x for x in args.datasets.split(",") if x]:
        payload = torch.load(TOKEN_FILES[name], map_location="cpu", weights_only=False)
        states = [item.float() for item in payload["states"]]
        pair_idx = prev.base._pair_arrays(payload["pairs"])
        indices = list(range(len(states)))
        with torch.no_grad():
            prev._patch(model, None, None, weights=original)
            ref = prev.base._evaluate_embedding(prev._embed_subset(model, states, indices, last_layer=5), pair_idx[:2], threshold, pair_idx[2], pair_idx[3])
            (args.out_dir / f"e2e_reference_{name}.json").write_text(json.dumps({"dataset": name, **ref}, indent=2) + "\n", encoding="utf-8")
            prev._patch(model, base_trits, scales)
            baseline = prev.base._evaluate_embedding(prev._embed_subset(model, states, indices, last_layer=5), pair_idx[:2], threshold, pair_idx[2], pair_idx[3])
        (args.out_dir / f"e2e_baseline_{name}.json").write_text(json.dumps({"dataset": name, **baseline}, indent=2) + "\n", encoding="utf-8")
        print(f"{name} baseline T={threshold:.2f} wrong={baseline['metrics']['train_threshold']['wrong']} bal={baseline['metrics']['train_threshold']['balanced_accuracy']:.4f}", flush=True)
        for method in methods:
            for seed in SEEDS:
                path = args.out_dir / f"e2e_qkvo_{method}_s{seed}.trits"
                stack = np.fromfile(path, dtype=np.int8).reshape(4, 384, 384)
                weights = {key: stack[i].astype(np.float32) * scales[key][:, None] for i, (key, _name) in enumerate(prev.MATRICES)}
                with torch.no_grad():
                    prev._patch(model, None, None, weights=weights)
                    item = prev.base._evaluate_embedding(prev._embed_subset(model, states, indices, last_layer=5), pair_idx[:2], threshold, pair_idx[2], pair_idx[3])
                changed = {key: int(np.count_nonzero(stack[i] != base_trits[key])) for i, (key, _name) in enumerate(prev.MATRICES)}
                merged = {"dataset": name, "method": method, "seed": seed, "changed_trits": changed, "changed_total": sum(changed.values()), **item}
                (args.out_dir / f"e2e_eval_{name}_{method}_s{seed}.json").write_text(json.dumps(merged, indent=2) + "\n", encoding="utf-8")
                print(f"{name} {method}/s{seed}: {baseline['metrics']['train_threshold']['wrong']}->{item['metrics']['train_threshold']['wrong']}", flush=True)


def _summarize(args) -> None:
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol = json.loads((args.out_dir / "protocol.json").read_text(encoding="utf-8"))
    methods = [x for x in args.methods.split(",") if x]
    summary = {"protocol": protocol, "e2e": {"datasets": {}}}
    for name in [x for x in args.datasets.split(",") if x]:
        baseline = json.loads((args.out_dir / f"e2e_baseline_{name}.json").read_text(encoding="utf-8"))
        reference = json.loads((args.out_dir / f"e2e_reference_{name}.json").read_text(encoding="utf-8"))
        base_t = baseline["metrics"]["train_threshold"]
        base_05 = baseline["metrics"]["fixed_0.5"]
        ds_out = {"baseline_metrics": baseline["metrics"], "baseline_correlations": baseline["correlations"],
                  "reference_f32": {"metrics": reference["metrics"], "correlations": reference["correlations"]}, "methods": {}}
        for method in methods:
            items = []
            for seed in SEEDS:
                items.append((seed, json.loads((args.out_dir / f"e2e_eval_{name}_{method}_s{seed}.json").read_text(encoding="utf-8"))))
            t_stats = prev._stats([base_t["wrong"]] * 10, [it[1]["metrics"]["train_threshold"]["wrong"] for it in items],
                                  [base_t["balanced_accuracy"]] * 10, [it[1]["metrics"]["train_threshold"]["balanced_accuracy"] for it in items],
                                  [base_t["positive_rate"]] * 10, [it[1]["metrics"]["train_threshold"]["positive_rate"] for it in items])
            f_stats = prev._stats([base_05["wrong"]] * 10, [it[1]["metrics"]["fixed_0.5"]["wrong"] for it in items],
                                  [base_05["balanced_accuracy"]] * 10, [it[1]["metrics"]["fixed_0.5"]["balanced_accuracy"] for it in items],
                                  [base_05["positive_rate"]] * 10, [it[1]["metrics"]["fixed_0.5"]["positive_rate"] for it in items])
            seeds_json = [{"seed": seed, "changed_trits": it["changed_trits"], "changed_total": it["changed_total"],
                           "baseline_wrong": base_t["wrong"], "final_wrong": it["metrics"]["train_threshold"]["wrong"],
                           "improvement": base_t["wrong"] - it["metrics"]["train_threshold"]["wrong"],
                           "final_balanced_accuracy": it["metrics"]["train_threshold"]["balanced_accuracy"],
                           "final_positive_rate": it["metrics"]["train_threshold"]["positive_rate"],
                           "fixed_0.5_final_wrong": it["metrics"]["fixed_0.5"]["wrong"],
                           "pearson": it["correlations"]["pearson"], "spearman": it["correlations"]["spearman"]} for seed, it in items]
            grid_rows = [{"threshold": row["threshold"], "baseline_wrong": row["wrong"],
                          "final_wrong_mean": statistics.mean(it[1]["grid"][i]["wrong"] for it in items)}
                         for i, row in enumerate(baseline["grid"])]
            entry = {"rules": {"train_threshold": t_stats, "fixed_0.5": f_stats}, "grid_means": grid_rows,
                     "correlations_mean": {"pearson": statistics.mean(it[1]["correlations"]["pearson"] for it in items),
                                            "spearman": statistics.mean(it[1]["correlations"]["spearman"] for it in items)},
                     "seeds": seeds_json}
            calib_rows = []
            for seed, it in items:
                cpath = args.out_dir / f"e2e_train_calib_{method}_s{seed}.json"
                if not cpath.is_file():
                    continue
                calib = json.loads(cpath.read_text(encoding="utf-8"))
                target = round((float(calib["threshold"]) - 0.50) / 0.01)
                if not 0 <= target < len(it["grid"]) or abs(it["grid"][target]["threshold"] - calib["threshold"]) > 1e-6:
                    raise SystemExit(f"grid threshold mismatch {method}/s{seed}")
                mrow = it["grid"][target]
                calib_rows.append({"seed": seed, "threshold": calib["threshold"], "train_wrong": calib["baseline_train_wrong"],
                                   "wrong": mrow["wrong"], "balanced_accuracy": mrow["balanced_accuracy"],
                                   "positive_rate": mrow["positive_rate"], "improvement": base_t["wrong"] - mrow["wrong"]})
            if len(calib_rows) == len(SEEDS):
                improvements = [row["improvement"] for row in calib_rows]
                entry["train_calibrated"] = {
                    "baseline_threshold": protocol["threshold"], "baseline_wrong": base_t["wrong"],
                    "baseline_balanced_accuracy": base_t["balanced_accuracy"],
                    "final_wrong_mean": statistics.mean(row["wrong"] for row in calib_rows),
                    "improvement_mean": statistics.mean(improvements),
                    "improvement_ci95": prev.bootstrap_seed_ci(improvements),
                    "sign_test_p": prev.sign_test_p(improvements),
                    "improved_seeds": sum(x > 0 for x in improvements),
                    "flat_seeds": sum(x == 0 for x in improvements),
                    "regressed_seeds": sum(x < 0 for x in improvements),
                    "final_balanced_accuracy_mean": statistics.mean(row["balanced_accuracy"] for row in calib_rows),
                    "final_positive_rate_mean": statistics.mean(row["positive_rate"] for row in calib_rows),
                    "seeds": calib_rows,
                }
                ct = entry["train_calibrated"]
                print(f"e2e-calib {name}/{method}: thresholds={statistics.mean(r['threshold'] for r in calib_rows):.3f} "
                      f"wrong {base_t['wrong']}->{ct['final_wrong_mean']:.1f} d={ct['improvement_mean']:+.1f} "
                      f"w/t/l={ct['improved_seeds']}/{ct['flat_seeds']}/{ct['regressed_seeds']} p={ct['sign_test_p']:.4f} "
                      f"bal={ct['final_balanced_accuracy_mean']:.4f}", flush=True)
            ds_out["methods"][method] = entry
            print(f"e2e {name}/{method}: wrong {t_stats['baseline_wrong_mean']:.1f}->{t_stats['final_wrong_mean']:.1f} d={t_stats['improvement_mean']:+.1f} "
                  f"wins={t_stats['improved_seeds']}/{t_stats['flat_seeds']}/{t_stats['regressed_seeds']} p={t_stats['sign_test_p']:.4f} "
                  f"bal={t_stats['baseline_balanced_accuracy_mean']:.4f}->{t_stats['final_balanced_accuracy_mean']:.4f} fixed0.5={f_stats['improvement_mean']:+.1f}", flush=True)
        summary["e2e"]["datasets"][name] = ds_out
    full_path = args.out_dir / "full_summary.json"
    if full_path.is_file():
        summary["full_model_ternary"] = json.loads(full_path.read_text(encoding="utf-8"))
    dest = args.out_dir / "summary_fullmodel_e2e.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {dest}", flush=True)


def self_test() -> int:
    w = torch.tensor([[1.0, -2.0, 0.5], [0.0, 0.0, 0.0]], dtype=torch.float32)
    q = _trit_torch(w)
    assert q.shape == w.shape
    assert q[1].abs().sum().item() == 0.0
    scale = w[0].abs().mean()
    assert set((q[0] / scale).round().tolist()).issubset({-1.0, 0.0, 1.0})
    payload = prev.base._pair_arrays([{"a": 0, "b": 1, "label": "positive", "score": 5.0}])
    assert payload[2].tolist() == [True]
    print("sts_real_fullmodel_e2e self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["prepare", "full-eval", "train", "calibrate", "evaluate", "summarize", "self-test"])
    parser.add_argument("--out-dir", type=Path, default=OUT_DIR)
    parser.add_argument("--safetensors", type=Path, default=DATA_DIR / "all-MiniLM-L6-v2.safetensors")
    parser.add_argument("--methods", default="block,lowrank")
    parser.add_argument("--datasets", default="sts16,sts14,sts15")
    parser.add_argument("--workers", type=int, default=1)
    parser.add_argument("--threads", type=int, default=1)
    return parser.parse_args()


def main() -> None:
    args = _parse_args()
    if args.mode == "self-test":
        raise SystemExit(self_test())
    if args.mode == "prepare":
        _prepare(args)
    elif args.mode == "full-eval":
        _full_eval(args)
    elif args.mode == "train":
        _train(args)
    elif args.mode == "calibrate":
        _calibrate(args)
    elif args.mode == "evaluate":
        _evaluate(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
