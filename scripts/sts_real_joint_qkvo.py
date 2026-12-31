#!/usr/bin/env python3
"""真实 attention 内 Q/K/V/O 联合三值结构编辑（§31，L6 layer 3，探索性）。

与 §27-§30 的单层 query 不同，这里把 layer 3 的 query/key/value/output.dense
四个 384×384 矩阵一起做三值结构编辑：基线为四矩阵各自 row-absmean 三值化
（bias 与其余权重保持 f32），在真实 layer 3..5 前向上用连续松弛 ΔW=U V^T
（block G=4,r=8 仅对角块；lowrank r=64）训练 100 步，再按行 absmean 重新
三值化写回，评估 STS16/STS14/STS15。训练使用 STS-B train 的 128 对 minibatch
（新联合协议，非冻结单 query 学生协议；见 docs §31）。

用法：
  python3 scripts/sts_real_joint_qkvo.py prepare
  python3 scripts/sts_real_joint_qkvo.py train --methods block,lowrank --workers 2
  python3 scripts/sts_real_joint_qkvo.py evaluate --methods block,lowrank
  python3 scripts/sts_real_joint_qkvo.py summarize --methods block,lowrank
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import math
import statistics
import time
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F
from datasets import load_dataset
from safetensors.torch import load_file
from transformers import AutoConfig, AutoModel, AutoTokenizer

import sts_real_transformer as base
from sts_external_prereg import SEEDS, sign_test_p, bootstrap_seed_ci

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = Path.home() / "trit-data/miniLM-sts"
OUT_DIR = DATA_DIR / "exp_real_joint_qkvo"
LAYER = 3
POOLING = "mean"
TRAIN = base.TRAIN
MATRICES = (
    ("q", f"encoder.layer.{LAYER}.attention.self.query.weight"),
    ("k", f"encoder.layer.{LAYER}.attention.self.key.weight"),
    ("v", f"encoder.layer.{LAYER}.attention.self.value.weight"),
    ("o", f"encoder.layer.{LAYER}.attention.output.dense.weight"),
)
TOKEN_FILES = {
    "sts16": DATA_DIR / "exp_real_forward_sts16/layer3_tokens_sts16.pt",
    "sts14": DATA_DIR / "exp_real_forward_external/layer3_tokens_sts14.pt",
    "sts15": DATA_DIR / "exp_real_forward_external/layer3_tokens_sts15.pt",
}
GRID_REAL = base.GRID_REAL
STUDENT_THRESHOLD = 0.5
MARGIN_BUFFER = 0.05
LOSS_SCALE = 20.0
STEPS = 100
LR = 0.01
WEIGHT_DECAY = 1.0
BATCH_PAIRS = 128
BLOCKS = 4
BLOCK_RANK = 8
LOWRANK = 64
INIT_U = 0.05
INIT_V = 0.5
TEMP = 10.0
STEPS = 100
TRAIN_LAST_LAYER = LAYER


def _snapshot() -> Path:
    pattern = str(Path.home() / ".cache/huggingface/hub/models--sentence-transformers--all-MiniLM-L6-v2/snapshots/*")
    import glob
    for candidate in sorted(glob.glob(pattern)):
        path = Path(candidate)
        if (path / "config.json").exists() and (path / "tokenizer.json").exists():
            return path
    raise SystemExit("missing local MiniLM snapshot")


def _load_model(safetensors: Path):
    snap = _snapshot()
    tokenizer = AutoTokenizer.from_pretrained(str(snap), local_files_only=True)
    config = AutoConfig.from_pretrained(str(snap), local_files_only=True)
    model = AutoModel.from_config(config)
    state = load_file(str(safetensors))
    missing, _ = model.load_state_dict(state, strict=False)
    if missing:
        raise SystemExit(f"missing weights: {missing[:5]}")
    model.eval()
    for param in model.parameters():
        param.requires_grad_(False)
    return tokenizer, model, state


def _modules(model):
    attn = model.encoder.layer[LAYER].attention
    return (
        attn.self.query,
        attn.self.key,
        attn.self.value,
        attn.output.dense,
    )


def _baseline_mats(state) -> tuple[dict[str, np.ndarray], dict[str, np.ndarray]]:
    trits, scales = {}, {}
    for key, name in MATRICES:
        w = state[name].numpy().astype(np.float32)
        t, s = base._trit_rows(w)
        trits[key] = t
        scales[key] = s
    return trits, scales


def _patch(model, trits: dict[str, np.ndarray] | None, scales: dict[str, np.ndarray] | None, weights: dict[str, np.ndarray] | None = None) -> None:
    with torch.no_grad():
        for module, (key, _name) in zip(_modules(model), MATRICES):
            if weights is not None:
                matrix = weights[key]
            else:
                matrix = trits[key].astype(np.float32) * scales[key][:, None]
            module.weight.copy_(torch.from_numpy(np.ascontiguousarray(matrix, dtype=np.float32)))


def _mask_triples() -> dict[str, torch.Tensor]:
    mask = torch.zeros(384, 384, dtype=torch.float32)
    block = 384 // BLOCKS
    for g in range(BLOCKS):
        mask[g * block : (g + 1) * block, g * block : (g + 1) * block] = 1.0
    return {key: mask for key, _ in MATRICES}


def _deltas(params: dict[str, tuple[torch.Tensor, torch.Tensor]], method: str, mask: torch.Tensor | None = None):
    out = {}
    for key, _ in MATRICES:
        u, v = params[key]
        delta = u @ v.T
        if method == "block":
            delta = delta * mask
        out[key] = delta
    return out


def _make_params(method: str, seed: int) -> dict[str, tuple[torch.Tensor, torch.Tensor]]:
    rank = BLOCK_RANK if method == "block" else LOWRANK
    out = {}
    for index, (key, _name) in enumerate(MATRICES):
        gen = torch.Generator().manual_seed(seed ^ (0x9E3779B1 + 97 * index) & 0x7FFFFFFF)
        u = (torch.randn(384, rank, generator=gen) * INIT_U).requires_grad_(True)
        v = (torch.randn(384, rank, generator=gen) * INIT_V).requires_grad_(True)
        out[key] = (u, v)
    return out


def _quant_matrix(base_trits: np.ndarray, delta: np.ndarray) -> np.ndarray:
    eff = base_trits.astype(np.float32) + delta.astype(np.float32)
    absmean = np.abs(eff).mean(axis=1, dtype=np.float32)
    absmean = np.where(absmean == 0.0, np.float32(np.finfo(np.float32).tiny), absmean)
    raw = eff / absmean[:, None] + np.where(eff >= 0.0, np.float32(0.5), np.float32(-0.5))
    return np.clip(raw, -1.0, 1.0).astype(np.int8)


def _embed_subset(model, states: list[torch.Tensor], indices: list[int], last_layer: int = 5) -> torch.Tensor:
    outputs = []
    for start in range(0, len(indices), base.BATCH_SIZE):
        chunk = indices[start : start + base.BATCH_SIZE]
        batch = [states[i] for i in chunk]
        lengths = torch.tensor([len(x) for x in batch], dtype=torch.long)
        seq = int(lengths.max())
        hidden = torch.zeros(len(batch), seq, 384, dtype=torch.float32)
        mask = torch.zeros(len(batch), seq, dtype=torch.bool)
        for i, state in enumerate(batch):
            n = len(state)
            hidden[i, :n] = state
            mask[i, :n] = True
        mask4 = mask[:, None, None, :]
        cur = hidden
        for block in model.encoder.layer[LAYER : last_layer + 1]:
            result = block(cur, attention_mask=mask4)
            cur = result[0] if isinstance(result, tuple) else result
        scaled = mask.unsqueeze(-1).float()
        pooled = (cur * scaled).sum(dim=1) / scaled.sum(dim=1).clamp(min=1e-9)
        outputs.append(F.normalize(pooled, p=2, dim=1))
    return torch.cat(outputs, dim=0)


def _train_one(args, method: str, seed: int) -> str:
    out_dir = args.out_dir
    trit_path = out_dir / f"joint_qkvo_{method}_s{seed}.trits"
    out_path = out_dir / f"joint_qkvo_{method}_s{seed}.json"
    if out_path.is_file() and trit_path.is_file():
        return f"skip existing {out_path}"
    torch.set_num_threads(1)
    tokenizer, model, state = _load_model(args.safetensors)
    del tokenizer
    payload = torch.load(args.out_dir / "layer3_tokens_sts_train.pt", map_location="cpu", weights_only=False)
    states = [item.float() for item in payload["states"]]
    pairs = payload["pairs"]
    base_trits, scales = _baseline_mats(state)
    mask = next(iter(_mask_triples().values()))
    params = _make_params(method, seed)
    flat = [p for pair in params.values() for p in pair]
    optimizer = torch.optim.AdamW(flat, lr=LR, weight_decay=WEIGHT_DECAY, betas=(0.9, 0.999), eps=1e-8)
    rng = np.random.default_rng(seed ^ 0x51A7BEEF)
    order = rng.permutation(len(pairs))
    cursor = 0
    orig = [m.weight for m in _modules(model)]
    # optimize only the inserted vars; model weights are replaced with Parameter tensors.
    modules = _modules(model)
    losses = []
    started = time.time()
    try:
        for step in range(STEPS):
            if cursor + BATCH_PAIRS > len(order):
                order = rng.permutation(len(pairs))
                cursor = 0
            batch_ids = order[cursor : cursor + BATCH_PAIRS]
            cursor += BATCH_PAIRS
            deltas = _deltas(params, method, mask)
            for module, (key, _name) in zip(modules, MATRICES):
                weight = (torch.from_numpy(base_trits[key].astype(np.float32)) + deltas[key]) * torch.from_numpy(scales[key][:, None])
                module._parameters["weight"] = weight
            # gather unique sentences for this batch
            needed: list[int] = []
            remap: dict[int, int] = {}
            for pidx in batch_ids:
                pair = pairs[int(pidx)]
                for side in ("a", "b"):
                    src = int(pair[side])
                    if src not in remap:
                        remap[src] = len(needed)
                        needed.append(src)
            embed = _embed_subset(model, states, needed, last_layer=TRAIN_LAST_LAYER)
            a = torch.tensor([remap[int(pairs[int(i)]["a"])] for i in batch_ids], dtype=torch.long)
            b = torch.tensor([remap[int(pairs[int(i)]["b"])] for i in batch_ids], dtype=torch.long)
            labels = torch.tensor([1.0 if pairs[int(i)]["label"] == "positive" else -1.0 for i in batch_ids], dtype=torch.float32)
            cos = (embed[a] * embed[b]).sum(dim=1)
            margin = labels * (cos - STUDENT_THRESHOLD)
            loss = F.softplus((MARGIN_BUFFER - margin) * LOSS_SCALE).mean()
            optimizer.zero_grad(set_to_none=True)
            loss.backward()
            optimizer.step()
            losses.append(float(loss.item()))
    finally:
        for module, weight in zip(modules, orig):
            module._parameters["weight"] = weight
    deltas = _deltas({k: (v[0].detach(), v[1].detach()) for k, v in params.items()}, method, mask)
    all_trits = []
    changed = {}
    for key, _name in MATRICES:
        delta = deltas[key].numpy()
        final = _quant_matrix(base_trits[key], delta)
        changed[key] = int(np.count_nonzero(final != base_trits[key]))
        all_trits.append(final)
    stack = np.stack(all_trits, axis=0).astype(np.int8)
    stack.tofile(trit_path)
    report = {
        "method": method, "seed": seed, "steps": STEPS, "batch_pairs": BATCH_PAIRS,
        "lr": LR, "weight_decay": WEIGHT_DECAY, "threshold": STUDENT_THRESHOLD, "train_last_layer": TRAIN_LAST_LAYER,
        "margin_buffer": MARGIN_BUFFER, "loss_scale": LOSS_SCALE,
        "changed_trits": changed, "changed_total": sum(changed.values()),
        "initial_loss": statistics.mean(losses[:5]), "final_loss": statistics.mean(losses[-5:]),
        "elapsed_sec": time.time() - started,
    }
    out_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return f"ran joint {method}/s{seed}: changed={changed} loss={report['initial_loss']:.3f}->{report['final_loss']:.3f} elapsed={report['elapsed_sec']:.0f}s"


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


def _prepare(args) -> None:
    out_dir = args.out_dir
    out_dir.mkdir(parents=True, exist_ok=True)
    train_path = out_dir / "layer3_tokens_sts_train.pt"
    tokenizer, model, state = _load_model(args.safetensors)
    if not train_path.is_file():
        rows = load_dataset(TRAIN[0], split=TRAIN[1])
        uniq, pairs, _vectors, _final, states = base._collect_split(
            model, tokenizer, rows, keep_tokens=True, collect_final=False
        )
        torch.save({"states": states, "pairs": pairs, "sentences": uniq}, train_path)
        print(json.dumps({"train_unique": len(uniq), "train_pairs": len(pairs)}), flush=True)
    del tokenizer
    base_trits, scales = _baseline_mats(state)
    payload = torch.load(train_path, map_location="cpu", weights_only=False)
    states = [item.float() for item in payload["states"]]
    pairs = payload["pairs"]
    _patch(model, base_trits, scales)
    embed = _embed_subset(model, states, list(range(len(states))))
    final_vectors = embed.tolist()
    threshold_sel = base._select_real_threshold(final_vectors, pairs)
    _patch(model, None, None, weights={key: state[name].numpy().astype(np.float32) for key, name in MATRICES})
    protocol = {
        "model": base.MODEL, "layer": LAYER, "pooling": POOLING,
        "matrices": [name for _key, name in MATRICES],
        "baseline": "row-absmean tritized Q/K/V/O of layer 3; bias and other weights f32",
        "real_forward": "patch layer 3 Q/K/V/O weights with tritized matrices * row scale; run layers 3..5",
        "threshold_rule": "min STS-B train wrong on 0.50-0.95 46-point grid; tie closest to 0.80, then lower",
        "threshold": threshold_sel["threshold"], "threshold_selection": threshold_sel,
        "student_training": "PyTorch continuous relaxation ΔW=U V^T in trit units on baseline trits; training forward layer 3 block output (mean pooling) only, eval forward layers 3..5; AdamW 100 steps, batch 128 pairs, lr 0.01, wd 1.0, margin loss threshold 0.5 buffer 0.05 scale 20; final row-absmean retrit",
        "methods": {"block": {"blocks": BLOCKS, "rank": BLOCK_RANK}, "lowrank": {"rank": LOWRANK}},
        "seeds": list(SEEDS), "real_grid": list(GRID_REAL),
        "note": "exploratory joint QKVO protocol; not the frozen single-query student protocol; STS16/STS14/STS15 already exposed",
    }
    (out_dir / "protocol.json").write_text(json.dumps(protocol, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"threshold": threshold_sel["threshold"], "baseline_train_wrong": threshold_sel["baseline_train_wrong"]}), flush=True)


def _evaluate(args) -> None:
    out_dir = args.out_dir
    protocol = json.loads((out_dir / "protocol.json").read_text(encoding="utf-8"))
    threshold = float(protocol["threshold"])
    tokenizer, model, state = _load_model(args.safetensors)
    del tokenizer
    base_trits, scales = _baseline_mats(state)
    original = {key: state[name].numpy().astype(np.float32) for key, name in MATRICES}
    methods = [x for x in args.methods.split(",") if x]
    for name in [x for x in args.datasets.split(",") if x]:
        payload = torch.load(TOKEN_FILES[name], map_location="cpu", weights_only=False)
        states = [item.float() for item in payload["states"]]
        pair_idx = base._pair_arrays(payload["pairs"])
        indices = list(range(len(states)))
        _patch(model, None, None, weights=original)
        ref = base._evaluate_embedding(_embed_subset(model, states, indices), pair_idx[:2], threshold, pair_idx[2], pair_idx[3])
        (out_dir / f"real_reference_{name}.json").write_text(json.dumps({"dataset": name, **ref}, indent=2) + "\n", encoding="utf-8")
        _patch(model, base_trits, scales)
        baseline = base._evaluate_embedding(_embed_subset(model, states, indices), pair_idx[:2], threshold, pair_idx[2], pair_idx[3])
        (out_dir / f"real_baseline_{name}.json").write_text(json.dumps({"dataset": name, **baseline}, indent=2) + "\n", encoding="utf-8")
        print(f"{name} baseline T={threshold:.2f} wrong={baseline['metrics']['train_threshold']['wrong']} bal={baseline['metrics']['train_threshold']['balanced_accuracy']:.4f}", flush=True)
        for method in methods:
            for seed in SEEDS:
                path = out_dir / f"joint_qkvo_{method}_s{seed}.trits"
                stack = np.fromfile(path, dtype=np.int8).reshape(4, 384, 384)
                weights = {key: stack[i].astype(np.float32) * scales[key][:, None] for i, (key, _name) in enumerate(MATRICES)}
                _patch(model, None, None, weights=weights)
                item = base._evaluate_embedding(_embed_subset(model, states, indices), pair_idx[:2], threshold, pair_idx[2], pair_idx[3])
                changed = {key: int(np.count_nonzero(stack[i] != base_trits[key])) for i, (key, _name) in enumerate(MATRICES)}
                merged = {"dataset": name, "method": method, "seed": seed, "changed_trits": changed, "changed_total": sum(changed.values()), **item}
                (out_dir / f"real_eval_{name}_{method}_s{seed}.json").write_text(json.dumps(merged, indent=2) + "\n", encoding="utf-8")
                print(f"{name} {method}/s{seed}: {baseline['metrics']['train_threshold']['wrong']}->{item['metrics']['train_threshold']['wrong']}", flush=True)


def _stats(base_wrong, final_wrong, base_bal, final_bal, base_pos, final_pos) -> dict:
    improvements = [b - f for b, f in zip(base_wrong, final_wrong)]
    return {
        "baseline_wrong_mean": statistics.mean(base_wrong), "final_wrong_mean": statistics.mean(final_wrong),
        "improvement_mean": statistics.mean(improvements), "improvement_ci95": bootstrap_seed_ci(improvements),
        "sign_test_p": sign_test_p(improvements), "improved_seeds": sum(x > 0 for x in improvements),
        "flat_seeds": sum(x == 0 for x in improvements), "regressed_seeds": sum(x < 0 for x in improvements),
        "baseline_balanced_accuracy_mean": statistics.mean(base_bal), "final_balanced_accuracy_mean": statistics.mean(final_bal),
        "baseline_positive_rate_mean": statistics.mean(base_pos), "final_positive_rate_mean": statistics.mean(final_pos),
    }


def _summarize(args) -> None:
    out_dir = args.out_dir
    protocol = json.loads((out_dir / "protocol.json").read_text(encoding="utf-8"))
    methods = [x for x in args.methods.split(",") if x]
    summary = {"protocol": protocol, "datasets": {}}
    for name in [x for x in args.datasets.split(",") if x]:
        baseline = json.loads((out_dir / f"real_baseline_{name}.json").read_text(encoding="utf-8"))
        reference = json.loads((out_dir / f"real_reference_{name}.json").read_text(encoding="utf-8"))
        base_t = baseline["metrics"]["train_threshold"]
        base_05 = baseline["metrics"]["fixed_0.5"]
        ds_out = {"baseline_metrics": baseline["metrics"], "baseline_correlations": baseline["correlations"],
                  "reference_f32": {"metrics": reference["metrics"], "correlations": reference["correlations"]}, "methods": {}}
        for method in methods:
            items = []
            for seed in SEEDS:
                items.append((seed, json.loads((out_dir / f"real_eval_{name}_{method}_s{seed}.json").read_text(encoding="utf-8"))))
            real_t = _stats([base_t["wrong"]] * 10, [it[1]["metrics"]["train_threshold"]["wrong"] for it in items],
                            [base_t["balanced_accuracy"]] * 10, [it[1]["metrics"]["train_threshold"]["balanced_accuracy"] for it in items],
                            [base_t["positive_rate"]] * 10, [it[1]["metrics"]["train_threshold"]["positive_rate"] for it in items])
            real_05 = _stats([base_05["wrong"]] * 10, [it[1]["metrics"]["fixed_0.5"]["wrong"] for it in items],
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
            entry = {"rules": {"train_threshold": real_t, "fixed_0.5": real_05}, "grid_means": grid_rows,
                     "correlations_mean": {"pearson": statistics.mean(it[1]["correlations"]["pearson"] for it in items),
                                            "spearman": statistics.mean(it[1]["correlations"]["spearman"] for it in items)},
                     "seeds": seeds_json}
            ds_out["methods"][method] = entry
            print(f"{name}/{method}: wrong {real_t['baseline_wrong_mean']:.1f}->{real_t['final_wrong_mean']:.1f} d={real_t['improvement_mean']:+.1f} "
                  f"wins={real_t['improved_seeds']}/{real_t['flat_seeds']}/{real_t['regressed_seeds']} p={real_t['sign_test_p']:.4f} "
                  f"bal={real_t['baseline_balanced_accuracy_mean']:.4f}->{real_t['final_balanced_accuracy_mean']:.4f} fixed0.5={real_05['improvement_mean']:+.1f}", flush=True)
        summary["datasets"][name] = ds_out
    dest = out_dir / "summary_real_joint_qkvo.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {dest}")


def self_test() -> int:
    assert len(MATRICES) == 4
    t = np.array([[1, -1, 0], [0, 1, 1]], dtype=np.int8)
    assert _quant_matrix(t, np.zeros_like(t)).shape == t.shape
    assert _quant_matrix(t, np.zeros_like(t)).dtype == np.int8
    d = _mask_triples()["q"]
    assert float(d[0, 0]) == 1.0 and float(d[0, 96]) == 0.0
    print("sts_real_joint_qkvo self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["prepare", "train", "evaluate", "summarize", "self-test"])
    parser.add_argument("--out-dir", type=Path, default=OUT_DIR)
    parser.add_argument("--safetensors", type=Path, default=DATA_DIR / "all-MiniLM-L6-v2.safetensors")
    parser.add_argument("--methods", default="block,lowrank")
    parser.add_argument("--datasets", default="sts16,sts14,sts15")
    parser.add_argument("--workers", type=int, default=1)
    return parser.parse_args()


def main() -> None:
    args = _parse_args()
    if args.mode == "self-test":
        raise SystemExit(self_test())
    if args.mode == "prepare":
        _prepare(args)
    elif args.mode == "train":
        _train(args)
    elif args.mode == "evaluate":
        _evaluate(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
