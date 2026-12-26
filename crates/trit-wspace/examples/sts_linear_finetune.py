#!/usr/bin/env python3
"""STS-B 非三值线性微调基线：在同一三值句向量输入上连续微调 384×384 query 层。

与 `sts_beam_loop` 共用同一份 pairs JSON、safetensors query 张量、三值化公式与
`split_indices` 随机切分。输出 JSON 报告，包含三值基线读数与连续线性微调读数。
"""

import argparse
import json
import struct
import time
from pathlib import Path

import torch
import torch.nn.functional as F

MASK64 = (1 << 64) - 1


class Rng:
    """与 `sts_beam_loop/policy.rs` 相同的 xorshift64 确定性 RNG。"""

    def __init__(self, seed: int):
        self.state = ((seed + 0x9E3779B97F4A7C15) & MASK64) | 1

    def next(self) -> int:
        x = self.state
        x ^= (x << 13) & MASK64
        x ^= x >> 7
        x ^= (x << 17) & MASK64
        self.state = x & MASK64
        return self.state


def split_indices(n: int, train_ratio: int, seed: int):
    order = list(range(n))
    rng = Rng(seed)
    for i in range(n - 1, 0, -1):
        j = rng.next() % (i + 1)
        order[i], order[j] = order[j], order[i]
    cut = n * train_ratio // 10
    return order[:cut], order[cut:]


def read_f32_tensor(path: str, name: str) -> torch.Tensor:
    with open(path, "rb") as handle:
        header_len = struct.unpack("<Q", handle.read(8))[0]
        header = json.loads(handle.read(header_len))
        info = header[name]
        if info["dtype"] != "F32":
            raise ValueError(f"expected F32 tensor, got {info['dtype']}")
        start, end = info["data_offsets"]
        handle.seek(8 + header_len + start)
        raw = handle.read(end - start)
    return torch.frombuffer(bytearray(raw), dtype=torch.float32).reshape(info["shape"])


def tritize_rows(rows: torch.Tensor):
    """行 absmean 三值化：q = trunc(w/scale + sign(w)*0.5).clamp(-1,1)。"""
    scale = rows.abs().mean(dim=-1, keepdim=True)
    safe = scale.clamp_min(torch.finfo(torch.float32).tiny)
    shifted = rows / safe + torch.where(
        rows >= 0.0, torch.tensor(0.5, dtype=torch.float32), torch.tensor(-0.5, dtype=torch.float32)
    )
    q = torch.trunc(shifted).clamp(-1.0, 1.0)
    q = torch.where(scale > 0.0, q, torch.zeros_like(q))
    return q.to(torch.int8), scale


def labels_for(pairs, xa_trit: torch.Tensor, xb_trit: torch.Tensor, threshold: float):
    threshold_sq = float(threshold) ** 2
    labels = []
    for index, item in enumerate(pairs):
        label = item.get("label")
        if label == "positive":
            labels.append(True)
        elif label == "negative":
            labels.append(False)
        else:
            a = xa_trit[index].to(torch.int64)
            b = xb_trit[index].to(torch.int64)
            dot = int((a * b).sum())
            na = int((a * a).sum())
            nb = int((b * b).sum())
            labels.append(bool(dot > 0 and dot * dot >= threshold_sq * na * nb))
    return torch.tensor(labels, dtype=torch.bool)


def ternary_predictions(w_trit: torch.Tensor, xa_trit: torch.Tensor, xb_trit: torch.Tensor, threshold: float):
    xa = xa_trit.to(torch.float32)
    xb = xb_trit.to(torch.float32)
    w = w_trit.to(torch.float32)
    outa = torch.sign(xa @ w.T)
    outb = torch.sign(xb @ w.T)
    dot = (outa * outb).sum(dim=1)
    na = (outa * outa).sum(dim=1)
    nb = (outb * outb).sum(dim=1)
    positive = (dot > 0) & (dot * dot >= (threshold * threshold) * na * nb)
    return positive


def wrong_count(pred: torch.Tensor, want: torch.Tensor, indices) -> int:
    idx = torch.tensor(indices, dtype=torch.long)
    return int((pred[idx] != want[idx]).sum())


def continuous_predictions(w: torch.Tensor, b: torch.Tensor, xa: torch.Tensor, xb: torch.Tensor, threshold: float):
    outa = xa @ w.T + b
    outb = xb @ w.T + b
    denom = outa.norm(dim=1) * outb.norm(dim=1)
    cos = (outa * outb).sum(dim=1) / denom.clamp_min(1e-12)
    return cos >= threshold, cos


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--pairs", required=True)
    parser.add_argument("--safetensors", required=True)
    parser.add_argument("--query", default="encoder.layer.0.attention.self.query.weight")
    parser.add_argument("--train-ratio", type=int, default=4)
    parser.add_argument("--seed", type=int, default=7)
    parser.add_argument("--threshold", type=float, default=0.5)
    parser.add_argument("--steps", type=int, default=500)
    parser.add_argument("--lr", type=float, default=0.01)
    parser.add_argument("--weight-decay", type=float, default=0.0)
    parser.add_argument("--init", choices=["orig", "deq"], default="orig")
    parser.add_argument("--threads", type=int, default=4)
    parser.add_argument("--out")
    args = parser.parse_args()

    torch.set_num_threads(args.threads)
    torch.manual_seed(0)
    started = time.time()
    payload = json.loads(Path(args.pairs).read_text())
    pairs = payload["pairs"]
    weight = read_f32_tensor(args.safetensors, args.query)
    if weight.ndim != 2 or weight.shape[0] != weight.shape[1]:
        raise ValueError("query weight must be a square matrix")
    w_trit, w_scale = tritize_rows(weight)

    xa_rows, xb_rows = [], []
    for item in pairs:
        a = torch.tensor(item["a"], dtype=torch.float32)
        b = torch.tensor(item["b"], dtype=torch.float32)
        ta, _ = tritize_rows(a)
        tb, _ = tritize_rows(b)
        xa_rows.append(ta.reshape(-1))
        xb_rows.append(tb.reshape(-1))
    xa_trit = torch.stack(xa_rows)
    xb_trit = torch.stack(xb_rows)
    xa = xa_trit.to(torch.float32)
    xb = xb_trit.to(torch.float32)
    want = labels_for(pairs, xa_trit, xb_trit, args.threshold)
    n = len(pairs)
    all_idx = list(range(n))
    train, test = split_indices(n, args.train_ratio, args.seed)

    pred = ternary_predictions(w_trit, xa_trit, xb_trit, args.threshold)
    baseline = {
        "all": {"pairs": n, "wrong": wrong_count(pred, want, all_idx)},
        "train": {"pairs": len(train), "wrong": wrong_count(pred, want, train)},
        "test": {"pairs": len(test), "wrong": wrong_count(pred, want, test)},
    }

    if args.init == "orig":
        w = weight.clone().detach().requires_grad_(True)
    else:
        w = (w_trit.to(torch.float32) * w_scale).detach().requires_grad_(True)
    bias = torch.zeros(weight.shape[0], dtype=torch.float32, requires_grad=True)
    opt = torch.optim.AdamW([w, bias], lr=args.lr, weight_decay=args.weight_decay)
    train_idx = torch.tensor(train, dtype=torch.long)
    xa_train = xa[train_idx]
    xb_train = xb[train_idx]
    y_train = want[train_idx].to(torch.float32)
    loss_value = 0.0
    for _ in range(args.steps):
        opt.zero_grad()
        outa = xa_train @ w.T + bias
        outb = xb_train @ w.T + bias
        cos = (outa * outb).sum(dim=1) / (outa.norm(dim=1) * outb.norm(dim=1)).clamp_min(1e-8)
        logits = (cos - args.threshold) * 20.0
        loss = F.binary_cross_entropy_with_logits(logits, y_train)
        loss.backward()
        opt.step()
        loss_value = float(loss.detach())
    with torch.no_grad():
        final_pred, final_cos = continuous_predictions(w.detach(), bias.detach(), xa, xb, args.threshold)
    linear = {
        "config": {
            "init": args.init,
            "steps": args.steps,
            "lr": args.lr,
            "weight_decay": args.weight_decay,
            "loss": "BCEWithLogits((cos - threshold) * 20)",
            "output": "continuous cosine >= threshold",
            "trainable_parameters": int(w.numel() + bias.numel()),
        },
        "final_loss": loss_value,
        "all": {"pairs": n, "wrong": wrong_count(final_pred, want, all_idx)},
        "train": {"pairs": len(train), "wrong": wrong_count(final_pred, want, train)},
        "test": {"pairs": len(test), "wrong": wrong_count(final_pred, want, test)},
        "final_cos_mean": float(final_cos.mean()),
    }
    report = {
        "pairs_file": args.pairs,
        "model": args.safetensors,
        "query": args.query,
        "threshold": args.threshold,
        "seed": args.seed,
        "train_ratio": args.train_ratio,
        "split": {"train": len(train), "test": len(test)},
        "baseline_ternary": baseline,
        "linear_finetune": linear,
        "elapsed_ms": (time.time() - started) * 1000.0,
    }
    text = json.dumps(report, indent=2, ensure_ascii=False)
    if args.out:
        Path(args.out).write_text(text + "\n")
    print(text)


if __name__ == "__main__":
    main()
