#!/usr/bin/env python3
"""学习式行 scale 修补全模型三值化零样本损失（§36，L6，预注册，探索性）。

§32.1/§34/§35 显示全模型 row-absmean 三值化 `all` 组态在未触碰 STS 与 MTEB
Pair Classification 上都有显著零样本损失，且 oracle 网格下 f32 仍最优；三处边界
均写明「未训练 row scale」。本节只把 §32.1 `all` 组态的 36 个 encoder Linear 的
20,736 个行 scale 从固定行 absmean 改为可训练（符号与零位仍固定为 §32.1 `all`
的 trit 矩阵，其余权重 f32 不动）：

    W_k = T_k * s0_k * exp(theta_k),  theta_k 初始 0

在 STS-B train（5,749 对 / 10,566 句，与 §32 同一份 payload）上以
MSE(cos, score/5)（sentence-transformers CosineSimilarityLoss 口径）训练 100 步、
batch 128 对、10 seeds；全 6 层真实前向从 token 开始（max_length=128）+
mask mean pooling + L2 normalize。theta=0 即 §32.1 零样本 `all`（已核对
STS-B train wrong@0.93 = 1159 与 §32.1 一致）。零样本评估 §35 的 Pair
Classification 三集（AP / ROC-AUC）与 §34 的 STS17/STS22/BIOSSES
（Pearson / Spearman / wrong）。

用法：
  python3 scripts/sts_real_rowscale_learned.py train --workers 2
  python3 scripts/sts_real_rowscale_learned.py evaluate --workers 2
  python3 scripts/sts_real_rowscale_learned.py summarize
  python3 scripts/sts_real_rowscale_learned.py self-test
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
import sts_real_pairclass_zeroshot as pc
import sts_real_untouched_zeroshot as zs
from sts_external_prereg import SEEDS, bootstrap_seed_ci, sign_test_p
from sts_real_transformer import GRID_REAL, REAL_THRESHOLD_CENTER, _wrong_for_threshold

ROOT = Path(__file__).resolve().parents[1]
DATA_DIR = Path.home() / "trit-data/miniLM-sts"
OUT_DIR = DATA_DIR / "exp_real_rowscale_learned"
TRAIN_TOKENS = prev.OUT_DIR / "layer3_tokens_sts_train.pt"
MODEL = prev.base.MODEL
THRESHOLD_ALL = 0.93
THRESHOLD_F32 = 0.87
STS_SETS = ("sts17", "sts22", "biosses")
PC_SETS = ("tse2015", "urlcorpus", "sprint")
STEPS = 100
BATCH_PAIRS = 128
MICRO_PAIRS = 8
LR = 0.01
WEIGHT_DECAY = 0.0
SIGN_SEED = 0x51A7BEEF
PARAM_TOTAL = 20736


def _protocol_spec() -> dict:
    return {
        "section": 36,
        "model": MODEL,
        "parameterization": "36 encoder Linear rows: W = T * s0 * exp(theta); T fixed to §32.1 all trits; "
        "s0 = original row absmean; theta init 0; 20736 scalars",
        "train_data": "STS-B train exp_real_joint_qkvo/layer3_tokens_sts_train.pt (10566 sentences, 5749 pairs)",
        "objective": "MSE(cos, score/5)",
        "optimizer": {
            "name": "AdamW",
            "lr": LR,
            "weight_decay": WEIGHT_DECAY,
            "steps": STEPS,
            "batch_pairs": BATCH_PAIRS,
            "micro_pairs": MICRO_PAIRS,
        },
        "seeds": list(SEEDS),
        "forward": "full 6-layer encoder forward from token ids (max_length 128), mask mean pooling, L2 normalize",
        "eval_pairclass": {name: dict(pc.DATASETS[name]) for name in PC_SETS},
        "eval_sts": {name: dict(zs.DATASETS[name]) for name in STS_SETS},
        "frozen_threshold_all": THRESHOLD_ALL,
        "frozen_threshold_f32": THRESHOLD_F32,
        "primary_endpoint": "tse2015: mean over 10 seeds of dAP_rec = AP(all + learned row scale) - AP(all zero-shot); "
        "seed-level bootstrap 95% CI and exact sign test; success iff mean > 0 and CI lower > 0",
        "secondary_endpoints": "urlcorpus/sprint dAP_rec; ROC-AUC diffs; gap to f32 and gap_closed fraction; "
        "STS17/STS22/BIOSSES Pearson/Spearman/wrong; learned scale stats",
        "note": "pre-registered before any training run and before any evaluation inference of learned row scales",
    }


def _sign_scales(model, state) -> dict[str, tuple[torch.Tensor, torch.Tensor]]:
    mats = {}
    for name, _module in zs._all_linears(model):
        w = state[name + ".weight"].float()
        trit = zs._trit_torch(w)
        s0 = w.abs().mean(dim=1)
        safe = torch.where(s0 == 0, torch.ones_like(s0), s0)
        mats[name] = (trit / safe[:, None], s0)
    return mats


def _set_scales(model, mats, thetas) -> None:
    for name, module in zs._all_linears(model):
        sign, s0 = mats[name]
        scale = s0 * torch.exp(thetas[name])
        module._parameters["weight"] = sign * scale[:, None]


def _make_batch(ids_list, pairs, batch_ids) -> tuple[torch.Tensor, torch.Tensor]:
    flat = []
    for i in batch_ids:
        pair = pairs[int(i)]
        flat.append(pair["a"])
        flat.append(pair["b"])
    width = max(len(ids_list[x]) for x in flat)
    inp = torch.zeros(len(flat), width, dtype=torch.long)
    msk = torch.zeros(len(flat), width, dtype=torch.long)
    for row, x in enumerate(flat):
        n = len(ids_list[x])
        inp[row, :n] = torch.tensor(ids_list[x], dtype=torch.long)
        msk[row, :n] = 1
    return inp, msk


def _train_one(args, seed: int) -> str:
    out_dir = args.out_dir
    dest = out_dir / f"rowscale_all_s{seed}.npz"
    rep_path = out_dir / f"rowscale_train_s{seed}.json"
    if dest.is_file() and rep_path.is_file():
        return f"skip existing {dest}"
    torch.set_num_threads(1)
    tokenizer, model, state = prev._load_model(args.safetensors)
    mats = _sign_scales(model, state)
    names = [name for name, _module in zs._all_linears(model)]
    thetas = {name: torch.zeros_like(mats[name][1], requires_grad=True) for name in names}
    payload = torch.load(TRAIN_TOKENS, map_location="cpu", weights_only=False)
    sentences, pairs = payload["sentences"], payload["pairs"]
    ids_list = tokenizer(
        list(sentences), padding=False, truncation=True, max_length=prev.base.MAX_LENGTH
    )["input_ids"]
    targets = torch.tensor([p["score"] / 5.0 for p in pairs], dtype=torch.float32)
    opt = torch.optim.AdamW(list(thetas.values()), lr=LR, weight_decay=WEIGHT_DECAY, betas=(0.9, 0.999), eps=1e-8)
    rng = np.random.default_rng(seed ^ SIGN_SEED)
    order = rng.permutation(len(pairs))
    cursor = 0
    losses = []
    started = time.time()
    for _step in range(STEPS):
        if cursor + BATCH_PAIRS > len(order):
            order = rng.permutation(len(pairs))
            cursor = 0
        bid = order[cursor : cursor + BATCH_PAIRS]
        cursor += BATCH_PAIRS
        opt.zero_grad(set_to_none=True)
        total = 0.0
        for start in range(0, BATCH_PAIRS, MICRO_PAIRS):
            mb = bid[start : start + MICRO_PAIRS]
            inp, msk = _make_batch(ids_list, pairs, mb)
            _set_scales(model, mats, thetas)
            hidden = model(input_ids=inp, attention_mask=msk).last_hidden_state
            pooled = prev.base._pool(hidden, msk)
            cos = (pooled[0::2] * pooled[1::2]).sum(dim=1)
            loss = F.mse_loss(cos, targets[torch.as_tensor(mb)]) * (len(mb) / BATCH_PAIRS)
            loss.backward()
            total += float(loss.item())
        opt.step()
        losses.append(total)
    flat = np.concatenate([thetas[name].detach().numpy().astype(np.float32) for name in names])
    sizes = np.asarray([thetas[name].numel() for name in names], dtype=np.int64)
    np.savez(dest, names=np.array(names), sizes=sizes, theta=flat)
    report = {
        "seed": seed, "steps": STEPS, "batch_pairs": BATCH_PAIRS, "micro_pairs": MICRO_PAIRS,
        "lr": LR, "weight_decay": WEIGHT_DECAY, "params": int(flat.size),
        "initial_loss": statistics.mean(losses[:5]), "final_loss": statistics.mean(losses[-5:]),
        "theta_abs_mean": float(np.abs(flat).mean()), "theta_abs_max": float(np.abs(flat).max()),
        "scale_ratio_min": float(np.exp(flat.min())), "scale_ratio_max": float(np.exp(flat.max())),
        "elapsed_sec": time.time() - started,
    }
    rep_path.write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return (
        f"rowscale s{seed}: loss={report['initial_loss']:.4f}->{report['final_loss']:.4f} "
        f"|theta|={report['theta_abs_mean']:.4f} max={report['theta_abs_max']:.3f} "
        f"ratio=[{report['scale_ratio_min']:.3f},{report['scale_ratio_max']:.3f}] elapsed={report['elapsed_sec']:.0f}s"
    )


def _load_theta(out_dir: Path, seed: int, mats) -> dict[str, torch.Tensor]:
    data = np.load(out_dir / f"rowscale_all_s{seed}.npz", allow_pickle=False)
    names = [str(x) for x in data["names"]]
    sizes = [int(x) for x in data["sizes"]]
    theta = data["theta"]
    out = {}
    offset = 0
    for name, size in zip(names, sizes):
        out[name] = torch.from_numpy(theta[offset : offset + size].copy())
        offset += size
    if offset != int(theta.size) or list(out.keys()) != list(mats.keys()):
        raise SystemExit(f"theta layout mismatch for seed {seed}")
    return out


def _select_threshold(cos: np.ndarray, labels: np.ndarray) -> dict:
    rows = [(float(t), _wrong_for_threshold(cos, labels, t)) for t in GRID_REAL]
    best = min(rows, key=lambda item: (item[1], abs(item[0] - REAL_THRESHOLD_CENTER), item[0]))
    return {"threshold": best[0], "train_wrong": best[1], "rows": [{"threshold": t, "wrong": w} for t, w in rows]}


def _evaluate_one(args, seed: int) -> str:
    out_dir = args.out_dir
    if (out_dir / f"rowscale_pc_sprint_s{seed}.json").is_file() and (out_dir / f"rowscale_eval_sts17_s{seed}.json").is_file():
        return f"skip existing seed {seed}"
    torch.set_num_threads(1)
    tokenizer, model, state = prev._load_model(args.safetensors)
    mats = _sign_scales(model, state)
    thetas = _load_theta(out_dir, seed, mats)
    with torch.no_grad():
        _set_scales(model, mats, thetas)
        payload = torch.load(TRAIN_TOKENS, map_location="cpu", weights_only=False)
        emb = pc._embed_sorted(model, tokenizer, payload["sentences"])
        a, b, labels, _scores = prev.base._pair_arrays(payload["pairs"])
        cos_train = (emb[a] * emb[b]).sum(dim=1).numpy().astype(np.float64)
    sel = _select_threshold(cos_train, labels)
    threshold = float(sel["threshold"])
    (out_dir / f"rowscale_train_calib_s{seed}.json").write_text(
        json.dumps({"seed": seed, **sel}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"calib s{seed}: train_threshold={threshold:.2f} train_wrong={sel['train_wrong']}", flush=True)
    for name in STS_SETS:
        payload = torch.load(zs.SRC_DIR / f"layer3_tokens_{name}.pt", map_location="cpu", weights_only=False)
        with torch.no_grad():
            emb = pc._embed_sorted(model, tokenizer, payload["sentences"])
        pair_idx = prev.base._pair_arrays(payload["pairs"])
        item = prev.base._evaluate_embedding(emb, pair_idx[:2], threshold, pair_idx[2], pair_idx[3])
        cos = (emb[pair_idx[0]] * emb[pair_idx[1]]).sum(dim=1).numpy()
        merged = {"dataset": name, "seed": seed, "threshold": threshold, "cos": [float(x) for x in cos], **item}
        (out_dir / f"rowscale_eval_{name}_s{seed}.json").write_text(
            json.dumps(merged, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
    for name in PC_SETS:
        payload = torch.load(pc.OUT_DIR / f"pairclass_{name}.pt", map_location="cpu", weights_only=False)
        sentences, pairs = payload["sentences"], payload["pairs"]
        labels = np.asarray([p["label"] for p in pairs], dtype=np.int64)
        with torch.no_grad():
            emb = pc._embed_sorted(model, tokenizer, sentences)
        a = torch.tensor([p["a"] for p in pairs], dtype=torch.long)
        b = torch.tensor([p["b"] for p in pairs], dtype=torch.long)
        cos = (emb[a] * emb[b]).sum(dim=1).numpy().astype(np.float64)
        np.save(out_dir / f"rowscale_cos_{name}_s{seed}.npy", cos)
        grid = pc._grid_items(cos, labels)
        best_acc = max(grid, key=lambda r: (r["accuracy"], -abs(r["threshold"] - 0.80), -r["threshold"]))
        best_f1 = max(grid, key=lambda r: (r["f1"], -abs(r["threshold"] - 0.80), -r["threshold"]))
        item = {
            "dataset": name, "seed": seed, "pairs": int(len(labels)), "positive": int(labels.sum()),
            "average_precision": pc._average_precision(cos, labels), "roc_auc": pc._roc_auc(cos, labels),
            "hard": pc._hard_metrics(cos, labels, THRESHOLD_ALL),
            "oracle_best_accuracy": best_acc, "oracle_best_f1": best_f1,
            "cos_mean": float(np.mean(cos)), "cos_median": float(np.median(cos)), "grid": grid,
        }
        (out_dir / f"rowscale_pc_{name}_s{seed}.json").write_text(
            json.dumps(item, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
        )
        print(
            f"pc s{seed}/{name}: AP={item['average_precision']:.4f} AUC={item['roc_auc']:.4f} "
            f"acc@0.93={item['hard']['accuracy']:.4f} f1={item['hard']['f1']:.4f}",
            flush=True,
        )
    return f"evaluated seed {seed}: threshold={threshold:.2f}"


def _map_workers(func, args, seeds: list[int], workers: int) -> None:
    if workers <= 1:
        for seed in seeds:
            print(func(args, seed), flush=True)
        return
    with concurrent.futures.ThreadPoolExecutor(max_workers=workers) as pool:
        futures = [pool.submit(func, args, seed) for seed in seeds]
        for future in concurrent.futures.as_completed(futures):
            print(future.result(), flush=True)


def _summarize(args: argparse.Namespace) -> None:
    out_dir = args.out_dir
    protocol = json.loads((out_dir / "protocol.json").read_text(encoding="utf-8"))
    summary = {"protocol": protocol, "pairclass": {}, "sts": {}}
    for name in PC_SETS:
        zs_all = json.loads((pc.OUT_DIR / f"pairclass_eval_all_{name}.json").read_text(encoding="utf-8"))
        f32 = json.loads((pc.OUT_DIR / f"pairclass_eval_f32_{name}.json").read_text(encoding="utf-8"))
        seeds = [json.loads((out_dir / f"rowscale_pc_{name}_s{s}.json").read_text(encoding="utf-8")) for s in SEEDS]
        aps = [x["average_precision"] for x in seeds]
        aucs = [x["roc_auc"] for x in seeds]
        daps = [x - zs_all["average_precision"] for x in aps]
        daucs = [x - zs_all["roc_auc"] for x in aucs]
        gap0 = f32["average_precision"] - zs_all["average_precision"]
        entry = {
            "zero_shot_all": {k: zs_all[k] for k in ("average_precision", "roc_auc", "hard", "oracle_best_accuracy", "oracle_best_f1")},
            "f32": {k: f32[k] for k in ("average_precision", "roc_auc", "hard", "oracle_best_accuracy", "oracle_best_f1")},
            "learned": {
                "ap_mean": statistics.mean(aps), "ap_sd": statistics.stdev(aps), "ap_min": min(aps), "ap_max": max(aps),
                "auc_mean": statistics.mean(aucs), "auc_sd": statistics.stdev(aucs),
                "hard_accuracy_mean": statistics.mean(x["hard"]["accuracy"] for x in seeds),
                "hard_f1_mean": statistics.mean(x["hard"]["f1"] for x in seeds),
                "cos_mean": statistics.mean(x["cos_mean"] for x in seeds),
                "oracle_best_accuracy_mean": statistics.mean(x["oracle_best_accuracy"]["accuracy"] for x in seeds),
                "oracle_best_f1_mean": statistics.mean(x["oracle_best_f1"]["f1"] for x in seeds),
            },
            "delta_ap_vs_zero_shot_all": {
                "mean": statistics.mean(daps), "ci95": bootstrap_seed_ci(daps), "sign_test_p": sign_test_p(daps),
                "improved_seeds": sum(x > 0 for x in daps), "regressed_seeds": sum(x < 0 for x in daps),
                "per_seed": daps,
            },
            "delta_ap_vs_f32": f32["average_precision"] - statistics.mean(aps),
            "gap_closed_fraction": statistics.mean(daps) / gap0 if gap0 else None,
            "delta_auc_vs_zero_shot_all": {"mean": statistics.mean(daucs), "ci95": bootstrap_seed_ci(daucs)},
            "delta_auc_vs_f32": f32["roc_auc"] - statistics.mean(aucs),
            "per_seed": [{"seed": s, **{k: x[k] for k in ("average_precision", "roc_auc", "hard")}} for s, x in zip(SEEDS, seeds)],
        }
        summary["pairclass"][name] = entry
        m = entry["delta_ap_vs_zero_shot_all"]
        print(
            f"pc {name}: AP zs_all={zs_all['average_precision']:.4f} learned={entry['learned']['ap_mean']:.4f} "
            f"f32={f32['average_precision']:.4f} dAP={m['mean']:+.4f} CI={m['ci95']} p={m['sign_test_p']:.4f} "
            f"gap_closed={entry['gap_closed_fraction']:.2f}",
            flush=True,
        )
    for name in STS_SETS:
        zs_all = json.loads((zs.OUT_DIR / f"zs_eval_all_{name}.json").read_text(encoding="utf-8"))
        f32 = json.loads((zs.OUT_DIR / f"zs_eval_f32_{name}.json").read_text(encoding="utf-8"))
        seeds = [json.loads((out_dir / f"rowscale_eval_{name}_s{s}.json").read_text(encoding="utf-8")) for s in SEEDS]
        calibs = [json.loads((out_dir / f"rowscale_train_calib_s{s}.json").read_text(encoding="utf-8")) for s in SEEDS]
        pears = [x["correlations"]["pearson"] for x in seeds]
        spears = [x["correlations"]["spearman"] for x in seeds]
        wrongs = [x["metrics"]["train_threshold"]["wrong"] for x in seeds]
        bals = [x["metrics"]["train_threshold"]["balanced_accuracy"] for x in seeds]

        def _wrong_at(item: dict, t: float) -> int:
            return next(row["wrong"] for row in item["grid"] if abs(row["threshold"] - t) < 1e-9)

        dpears = [zs_all["correlations"]["pearson"] - x for x in pears]
        dsp = [zs_all["correlations"]["spearman"] - x for x in spears]
        entry = {
            "zero_shot_all": {
                "threshold": zs_all["threshold"],
                "wrong": zs_all["metrics"]["train_threshold"]["wrong"],
                "balanced_accuracy": zs_all["metrics"]["train_threshold"]["balanced_accuracy"],
                "pearson": zs_all["correlations"]["pearson"], "spearman": zs_all["correlations"]["spearman"],
            },
            "f32": {
                "threshold": f32["threshold"],
                "wrong": f32["metrics"]["train_threshold"]["wrong"],
                "balanced_accuracy": f32["metrics"]["train_threshold"]["balanced_accuracy"],
                "pearson": f32["correlations"]["pearson"], "spearman": f32["correlations"]["spearman"],
            },
            "learned": {
                "pearson_mean": statistics.mean(pears), "pearson_sd": statistics.stdev(pears),
                "spearman_mean": statistics.mean(spears), "spearman_sd": statistics.stdev(spears),
                "train_threshold_mean": statistics.mean(c["threshold"] for c in calibs),
                "wrong_mean": statistics.mean(wrongs), "balanced_accuracy_mean": statistics.mean(bals),
                "wrong_at_0.93_mean": statistics.mean(_wrong_at(x, THRESHOLD_ALL) for x in seeds),
                "balanced_at_0.93_mean": statistics.mean(
                    next(row["balanced_accuracy"] for row in x["grid"] if abs(row["threshold"] - THRESHOLD_ALL) < 1e-9)
                    for x in seeds
                ),
            },
            "pearson_all_minus_learned": {"mean": statistics.mean(dpears), "ci95": bootstrap_seed_ci(dpears), "sign_test_p": sign_test_p(dpears)},
            "spearman_all_minus_learned": {"mean": statistics.mean(dsp), "ci95": bootstrap_seed_ci(dsp)},
            "per_seed": [{"seed": s, "threshold": c["threshold"], "wrong": w, "pearson": p, "spearman": q}
                         for s, c, w, p, q in zip(SEEDS, calibs, wrongs, pears, spears)],
        }
        summary["sts"][name] = entry
        lr = entry["learned"]
        print(
            f"sts {name}: pearson zs_all={zs_all['correlations']['pearson']:.4f} learned={lr['pearson_mean']:.4f} "
            f"f32={f32['correlations']['pearson']:.4f} | wrong zs_all={zs_all['metrics']['train_threshold']['wrong']} "
            f"learned={lr['wrong_mean']:.1f}@{lr['train_threshold_mean']:.2f} f32={f32['metrics']['train_threshold']['wrong']}",
            flush=True,
        )
    dest = out_dir / "summary_rowscale_learned.json"
    dest.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"wrote {dest}", flush=True)


def self_test() -> int:
    assert PARAM_TOTAL == 20736
    w = torch.tensor([[1.0, -2.0, 0.5, -0.4], [0.0, 0.0, 0.0, 0.0], [-0.03, 0.02, 0.01, -0.04]])
    trit = zs._trit_torch(w)
    s0 = w.abs().mean(dim=1)
    safe = torch.where(s0 == 0, torch.ones_like(s0), s0)
    sign = trit / safe[:, None]
    assert set(sign.unique().tolist()).issubset({-1.0, 0.0, 1.0})
    assert torch.allclose(sign * s0[:, None], trit)
    assert torch.allclose(sign * (s0 * torch.exp(torch.zeros_like(s0)))[:, None], trit)
    cos = np.array([0.9, 0.8, 0.2, 0.4, 0.5, 0.95])
    labels = np.array([True, True, False, False, True, True])
    sel = _select_threshold(cos, labels)
    assert 0.50 <= sel["threshold"] <= 0.95 and len(sel["rows"]) == 46
    assert _wrong_for_threshold(cos, labels, 0.93) == int(((cos >= 0.93) != labels).sum())
    print("sts_real_rowscale_learned self-test ok")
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
        _map_workers(_train_one, args, list(SEEDS), args.workers)
    elif args.mode == "evaluate":
        _map_workers(_evaluate_one, args, list(SEEDS), args.workers)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
