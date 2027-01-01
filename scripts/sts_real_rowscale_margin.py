#!/usr/bin/env python3
"""学习式行 scale 的目标函数检验：pair margin logistic（§37，L6，预注册，探索性）。

§36 用 MSE(cos, score/5) 训练 §32.1 `all` 组态的 20,736 个行 scale，零样本在
urlcorpus / sprint 与 STS17/STS22/BIOSSES 上显著改善，但预注册主终点 tse2015 AP
未达（−0.0036，9/10 seed 退化）。本节做单变量检验：参数化、训练数据、batch 顺序
（同一 rng 种子）、优化器、10 seeds、评估口径与 §36 完全一致，唯一变化是训练目标
换成 §31/§32.2 的 pair margin logistic：

    y ∈ {+1, -1}（STS-B train label，positive = score >= 4.0，1406/5749）
    margin = y * (cos - 0.5);  loss = softplus((0.05 - margin) * 20)

用法：
  python3 scripts/sts_real_rowscale_margin.py train --workers 2
  python3 scripts/sts_real_rowscale_margin.py evaluate --workers 2
  python3 scripts/sts_real_rowscale_margin.py summarize
  python3 scripts/sts_real_rowscale_margin.py self-test
"""

from __future__ import annotations

import argparse
import json
import statistics
import time
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F

import sts_real_joint_qkvo as prev
import sts_real_rowscale_learned as rs
import sts_real_untouched_zeroshot as zs
from sts_external_prereg import SEEDS

DATA_DIR = rs.DATA_DIR
OUT_DIR = DATA_DIR / "exp_real_rowscale_margin"
MARGIN_THRESHOLD = prev.STUDENT_THRESHOLD
MARGIN_BUFFER = prev.MARGIN_BUFFER
LOSS_SCALE = prev.LOSS_SCALE
PARAM_TOTAL = rs.PARAM_TOTAL


def _protocol_spec() -> dict:
    return {
        "section": 37,
        "model": rs.MODEL,
        "parameterization": "same as §36: 36 encoder Linear rows W = T * s0 * exp(theta); T fixed to §32.1 all trits; "
        "s0 = original row absmean; theta init 0; 20736 scalars",
        "train_data": "STS-B train exp_real_joint_qkvo/layer3_tokens_sts_train.pt (10566 sentences, 5749 pairs; "
        "positive = score >= 4.0: 1406, negative: 4343)",
        "objective": "pair margin logistic: y in {+1,-1}; margin = y * (cos - 0.5); loss = softplus((0.05 - margin) * 20).mean()",
        "optimizer": {
            "name": "AdamW", "lr": rs.LR, "weight_decay": rs.WEIGHT_DECAY, "steps": rs.STEPS,
            "batch_pairs": rs.BATCH_PAIRS, "micro_pairs": rs.MICRO_PAIRS, "rng": "seed ^ 0x51A7BEEF (same batch order as §36)",
        },
        "seeds": list(SEEDS),
        "forward": "full 6-layer encoder forward from token ids (max_length 128), mask mean pooling, L2 normalize",
        "eval_pairclass": {name: dict(rs.pc.DATASETS[name]) for name in rs.PC_SETS},
        "eval_sts": {name: dict(rs.zs.DATASETS[name]) for name in rs.STS_SETS},
        "frozen_threshold_all": rs.THRESHOLD_ALL,
        "frozen_threshold_f32": rs.THRESHOLD_F32,
        "primary_endpoint": "tse2015: mean over 10 seeds of dAP_rec = AP(all + learned row scale) - AP(all zero-shot); "
        "seed-level bootstrap 95% CI and exact sign test; success iff mean > 0 and CI lower > 0",
        "secondary_endpoints": "urlcorpus/sprint dAP_rec; ROC-AUC diffs; gap to f32 and gap_closed fraction; "
        "STS17/STS22/BIOSSES Pearson/Spearman/wrong; descriptive margin-arm minus §36 MSE-arm per set; learned scale stats",
        "note": "pre-registered before any §37 training run and before any evaluation inference of §37 row scales; "
        "only change vs §36 is the training objective",
    }


def _margin_loss(cos: torch.Tensor, labels: torch.Tensor) -> torch.Tensor:
    margin = labels * (cos - MARGIN_THRESHOLD)
    return F.softplus((MARGIN_BUFFER - margin) * LOSS_SCALE).mean()


def _train_one(args, seed: int) -> str:
    out_dir = args.out_dir
    dest = out_dir / f"rowscale_all_s{seed}.npz"
    rep_path = out_dir / f"rowscale_train_s{seed}.json"
    if dest.is_file() and rep_path.is_file():
        return f"skip existing {dest}"
    torch.set_num_threads(1)
    tokenizer, model, state = prev._load_model(args.safetensors)
    mats = rs._sign_scales(model, state)
    names = [name for name, _module in zs._all_linears(model)]
    thetas = {name: torch.zeros_like(mats[name][1], requires_grad=True) for name in names}
    payload = torch.load(rs.TRAIN_TOKENS, map_location="cpu", weights_only=False)
    sentences, pairs = payload["sentences"], payload["pairs"]
    ids_list = tokenizer(
        list(sentences), padding=False, truncation=True, max_length=prev.base.MAX_LENGTH
    )["input_ids"]
    labels = torch.tensor([1.0 if p["label"] == "positive" else -1.0 for p in pairs], dtype=torch.float32)
    opt = torch.optim.AdamW(list(thetas.values()), lr=rs.LR, weight_decay=rs.WEIGHT_DECAY, betas=(0.9, 0.999), eps=1e-8)
    rng = np.random.default_rng(seed ^ rs.SIGN_SEED)
    order = rng.permutation(len(pairs))
    cursor = 0
    losses = []
    started = time.time()
    for _step in range(rs.STEPS):
        if cursor + rs.BATCH_PAIRS > len(order):
            order = rng.permutation(len(pairs))
            cursor = 0
        bid = order[cursor : cursor + rs.BATCH_PAIRS]
        cursor += rs.BATCH_PAIRS
        opt.zero_grad(set_to_none=True)
        total = 0.0
        for start in range(0, rs.BATCH_PAIRS, rs.MICRO_PAIRS):
            mb = bid[start : start + rs.MICRO_PAIRS]
            inp, msk = rs._make_batch(ids_list, pairs, mb)
            rs._set_scales(model, mats, thetas)
            hidden = model(input_ids=inp, attention_mask=msk).last_hidden_state
            pooled = prev.base._pool(hidden, msk)
            cos = (pooled[0::2] * pooled[1::2]).sum(dim=1)
            loss = _margin_loss(cos, labels[torch.as_tensor(mb)]) * (len(mb) / rs.BATCH_PAIRS)
            loss.backward()
            total += float(loss.item())
        opt.step()
        losses.append(total)
    flat = np.concatenate([thetas[name].detach().numpy().astype(np.float32) for name in names])
    sizes = np.asarray([thetas[name].numel() for name in names], dtype=np.int64)
    np.savez(dest, names=np.array(names), sizes=sizes, theta=flat)
    report = {
        "seed": seed, "steps": rs.STEPS, "batch_pairs": rs.BATCH_PAIRS, "micro_pairs": rs.MICRO_PAIRS,
        "lr": rs.LR, "weight_decay": rs.WEIGHT_DECAY, "params": int(flat.size),
        "objective": "pair_margin_logistic", "margin_threshold": MARGIN_THRESHOLD,
        "margin_buffer": MARGIN_BUFFER, "loss_scale": LOSS_SCALE,
        "initial_loss": statistics.mean(losses[:5]), "final_loss": statistics.mean(losses[-5:]),
        "theta_abs_mean": float(np.abs(flat).mean()), "theta_abs_max": float(np.abs(flat).max()),
        "scale_ratio_min": float(np.exp(flat.min())), "scale_ratio_max": float(np.exp(flat.max())),
        "elapsed_sec": time.time() - started,
    }
    rep_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return (
        f"rowscale-margin s{seed}: loss={report['initial_loss']:.4f}->{report['final_loss']:.4f} "
        f"|theta|={report['theta_abs_mean']:.4f} max={report['theta_abs_max']:.3f} "
        f"ratio=[{report['scale_ratio_min']:.3f},{report['scale_ratio_max']:.3f}] elapsed={report['elapsed_sec']:.0f}s"
    )


def _summarize(args) -> None:
    rs._summarize(args)
    src = args.out_dir / "summary_rowscale_learned.json"
    dest = args.out_dir / "summary_rowscale_margin.json"
    src.replace(dest)
    print(f"wrote {dest}", flush=True)


def self_test() -> int:
    assert PARAM_TOTAL == 20736
    assert (MARGIN_THRESHOLD, MARGIN_BUFFER, LOSS_SCALE) == (0.5, 0.05, 20.0)
    cos = torch.tensor([0.55, 0.85, 0.20, 0.60], dtype=torch.float32)
    labels = torch.tensor([1.0, 1.0, -1.0, -1.0], dtype=torch.float32)
    manual = F.softplus((MARGIN_BUFFER - labels * (cos - MARGIN_THRESHOLD)) * LOSS_SCALE).mean()
    assert torch.allclose(_margin_loss(cos, labels), manual)
    good = _margin_loss(torch.tensor([0.85, 0.20]), torch.tensor([1.0, -1.0]))
    bad = _margin_loss(torch.tensor([0.20, 0.85]), torch.tensor([1.0, -1.0]))
    assert float(good) < 0.01 and float(bad) > 3.0
    boundary = _margin_loss(torch.tensor([0.55, 0.45]), torch.tensor([1.0, -1.0]))
    assert abs(float(boundary) - float(F.softplus(torch.tensor(0.0)))) < 1e-6
    assert OUT_DIR.name == "exp_real_rowscale_margin" and _protocol_spec()["section"] == 37
    print("sts_real_rowscale_margin self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=["train", "evaluate", "summarize", "self-test"])
    parser.add_argument("--out-dir", type=Path, default=OUT_DIR)
    parser.add_argument("--safetensors", type=Path, default=DATA_DIR / "all-MiniLM-L6-v2.safetensors")
    parser.add_argument("--workers", type=int, default=1)
    return parser.parse_args()


def main() -> None:
    args = _parse_args()
    if args.mode == "self-test":
        raise SystemExit(self_test())
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol_path = args.out_dir / "protocol.json"
    if args.mode in ("train", "evaluate") and not protocol_path.is_file():
        protocol_path.write_text(json.dumps(_protocol_spec(), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    if args.mode == "train":
        rs._map_workers(_train_one, args, list(SEEDS), args.workers)
    elif args.mode == "evaluate":
        rs._map_workers(rs._evaluate_one, args, list(SEEDS), args.workers)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
