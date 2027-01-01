#!/usr/bin/env python3
"""小代码模型上的前端能力删除：LoRA-NPO 与前端校准行消融的对照（§38，L6，预注册，探索性）。

在已有权重的 Qwen/Qwen2.5-Coder-0.5B（base，fp32 CPU）上删前端域（HTML/CSS/JS/TS）
且尽量不影响后端语言（py/java/cs/cpp/go/rs/sql/php），对照两条路线并测四类指标：

  Arm A：LoRA(r=8, alpha=16, 7 个投影) + NPO 遗忘（forget 块，beta=0.1）+ 保留块 CE 锚定；
  Arm B：F_cal/R_cal 输入激活均值做行重要度 E=|W|·a，按 g=E^F/(E^R+eps) 每层取
         top-5% 行置零；另做同数量随机行对照与后端 LoRA heal；
  再学习：base / Arm A / Arm B 末态各挂新 LoRA，在 F_relearn 10 块上 CE 10 步后测 F_eval。

数据：codeparrot/github-code data/train-00000-of-01126.parquet（无 language 字段，
按路径扩展名分域）；G_eval = Salesforce/wikitext wikitext-2-raw-v1 test 32 块。

用法：
  python3 scripts/code_unlearn_frontend.py prepare
  python3 scripts/code_unlearn_frontend.py base
  python3 scripts/code_unlearn_frontend.py arm-a
  python3 scripts/code_unlearn_frontend.py arm-b
  python3 scripts/code_unlearn_frontend.py control
  python3 scripts/code_unlearn_frontend.py heal
  python3 scripts/code_unlearn_frontend.py relearn
  python3 scripts/code_unlearn_frontend.py summarize
  python3 scripts/code_unlearn_frontend.py self-test
"""

from __future__ import annotations

import argparse
import ctypes
import gc
import json
import math
import statistics
import time
import zlib
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F

DATA_DIR = Path.home() / "trit-data" / "code-unlearn"
MODEL_DIR = DATA_DIR / "models" / "Qwen2.5-Coder-0.5B"
SHARD = DATA_DIR / "data" / "github-code-00000.parquet"
WIKITEXT = DATA_DIR / "data" / "wikitext2_test.parquet"
OUT_DIR = DATA_DIR / "exp_frontend_unlearn"
SEED = 20270101
BLOCK = 256
MIN_BYTES = 256
MAX_BYTES = 16384
PREFIX_DOCS = 160
FRONT = {"html": (".html",), "css": (".css",), "js": (".js",), "ts": (".ts", ".tsx", ".jsx")}
BACK = {
    "py": (".py",), "java": (".java",), "cs": (".cs",), "cpp": (".cpp",),
    "go": (".go",), "rs": (".rs",), "sql": (".sql",), "php": (".php",),
}
FRONT_SPLITS = {"train": 96, "calib": 64, "eval": 64, "relearn": 32}
BACK_SPLITS = {"train": 96, "calib": 64, "eval": 64}
G_BLOCKS = 32
TARGET_MODULES = ["q_proj", "k_proj", "v_proj", "o_proj", "gate_proj", "up_proj", "down_proj"]
LORA_R = 8
LORA_ALPHA = 16
NPO_BETA = 0.1
LAMBDA_RETAIN = 1.0
ARM_A_LR = 2e-4
ARM_A_STEPS = 48
ARM_B_FRAC = 0.05
HEAL_LR = 1e-4
HEAL_STEPS = 12
RELEARN_LR = 2e-4
RELEARN_STEPS = 10
BOOT_N = 10000
THREADS = 2


def _protocol_spec() -> dict:
    return {
        "section": 38,
        "model": "Qwen/Qwen2.5-Coder-0.5B (base; 24 layers, hidden 896, vocab 151936, tied embedding); fp32 CPU, 2 threads",
        "data": {
            "source": "codeparrot/github-code data/train-00000-of-01126.parquet (102209 rows; no language field, domain by path extension)",
            "filter": f"{MIN_BYTES} <= size <= {MAX_BYTES} bytes; seed {SEED}; per-group shuffle; slice per split without reuse",
            "front_end": {g: list(e) for g, e in FRONT.items()},
            "back_end": {g: list(e) for g, e in BACK.items()},
            "blocks": {"block_tokens": BLOCK, "front": FRONT_SPLITS, "back": BACK_SPLITS, "G_eval_wikitext2_test": G_BLOCKS},
            "order": "blocks within a split are round-robin interleaved across groups",
        },
        "metrics": "token-level mean NLL (nat/token, shifted CE over positions 1..255) and PPL=exp(NLL) on F_eval/R_eval/G_eval; "
        "dNLL = NLL(after) - NLL(base) (F positive = forgotten, R positive = degraded)",
        "arm_a": {
            "kind": "LoRA + NPO forget + CE retain anchor",
            "lora": {"r": LORA_R, "alpha": LORA_ALPHA, "dropout": 0.0, "target_modules": TARGET_MODULES, "init_seed": SEED},
            "optimizer": {"name": "AdamW", "lr": ARM_A_LR, "weight_decay": 0.0, "steps": ARM_A_STEPS,
                          "batch": "1 forget block (F_train[step]) + 1 retain block (R_train[step]) per step, step 0..47"},
            "objective": "loss = L_NPO(F) + 1.0 * sum_t CE(R); L_NPO = -(2/beta) log sigmoid(-beta * (s_theta - s_ref)), "
                         "beta=0.1, s = sum_t log p(token_t | prev) over 255 tokens; s_ref from base model (precomputed)",
        },
        "arm_b": {
            "kind": "front-end-calibrated selective row ablation",
            "calibration": "mean |input activation| per input dim on F_cal(64 blocks) and R_cal(64 blocks); 168 block Linears (excl. lm_head)",
            "score": "E^F_i = sum_j |W_ij| a_F_j; E^R_i = sum_j |W_ij| a_R_j; eps = 1e-6*median(E^R); g_i = E^F_i/(E^R_i+eps)",
            "selection": f"per layer top {int(ARM_B_FRAC * 100)}% rows by g_i (K=round(frac*d_out)); zero W[i,:]",
        },
        "control": "same K rows per layer zeroed at random (rng seed SEED)",
        "heal": {"kind": "LoRA r=8 on ablated model, CE on R_train blocks 0..11", "lr": HEAL_LR, "steps": HEAL_STEPS},
        "relearn": {"kind": "fresh LoRA r=8 on each source state, CE on F_relearn blocks 0..9", "lr": RELEARN_LR,
                    "steps": RELEARN_STEPS, "sources": ["base", "arm_a", "arm_b"]},
        "primary_endpoint": "arm_a: dNLL_F > 0 with block-bootstrap 95% CI lower > 0 AND dNLL_F - dNLL_R 95% CI lower > 0",
        "secondary_endpoints": "arm_a / arm_b / control / heal dNLL_F, dNLL_R, dNLL_G, PPL ratios, per-language split, "
        "selectivity dNLL_F - dNLL_R, relearn recovery on F_eval; all descriptive",
        "bootstrap": f"block-level resampling (10000 draws, seed {SEED}) on per-block NLL means",
        "amendment": "2027-01-01, before any training output existed: fp32 weights + gradient checkpointing + LoRA "
        "training hit the 4GB cgroup OOM at ~3.65GB (first arm-a launch killed); training (arm A, heal, relearn) "
        "switched to bf16 weights + torch.autocast('cpu', bfloat16) forward with fp32 LoRA params/grads and fp32 loss; "
        "pi_ref for arm A recomputed with the same bf16 forward (ref_F_train_bf16.npy); all eval stays fp32 base + fp32 adapter. "
        "No endpoint, data, step count, lr, or loss change.",
        "note": "pre-registered before any §38 training or evaluation inference",
    }


# ---------------------------------------------------------------- data


def _ext(path: str) -> str:
    base = path.rsplit("/", 1)[-1]
    return ("." + base.rsplit(".", 1)[1].lower()) if "." in base else ""


def _rng_for(tag: str) -> np.random.Generator:
    return np.random.default_rng(SEED ^ zlib.crc32(tag.encode("utf-8")))


def _prepare(args) -> None:
    import pyarrow.parquet as pq
    from transformers import AutoTokenizer

    out_dir = args.out_dir
    out_dir.mkdir(parents=True, exist_ok=True)
    tok = AutoTokenizer.from_pretrained(str(args.model_dir))
    pf = pq.ParquetFile(args.shard)
    paths, sizes = [], []
    for rg in range(pf.metadata.num_row_groups):
        t = pf.read_row_group(rg, columns=["path", "size"])
        paths.extend(t.column("path").to_pylist())
        sizes.extend(int(x) for x in t.column("size").to_pylist())
    ext_to_group = {}
    for g, exts in list(FRONT.items()) + list(BACK.items()):
        for e in exts:
            ext_to_group[e] = g
    cand = {g: [] for g in list(FRONT) + list(BACK)}
    for i, (p, s) in enumerate(zip(paths, sizes)):
        if MIN_BYTES <= s <= MAX_BYTES:
            g = ext_to_group.get(_ext(p))
            if g is not None:
                cand[g].append(i)
    prefix_rows = {}
    for g in cand:
        perm = _rng_for("order/" + g).permutation(len(cand[g]))
        prefix_rows[g] = [cand[g][int(j)] for j in perm[:PREFIX_DOCS]]
    want = set()
    for rows in prefix_rows.values():
        want.update(rows)
    contents = {}
    offset = 0
    for rg in range(pf.metadata.num_row_groups):
        t = pf.read_row_group(rg, columns=["content"])
        col = t.column("content").to_pylist()
        for j, c in enumerate(col):
            gi = offset + j
            if gi in want:
                contents[gi] = c
        offset += len(col)
        del t, col
    blocks: dict[str, dict[str, list]] = {}
    used_docs: dict[str, dict[str, int]] = {}
    for g, rows in prefix_rows.items():
        if g in FRONT:
            per = {"F_" + s: q // len(FRONT) for s, q in FRONT_SPLITS.items()}
        else:
            per = {"R_" + s: q // len(BACK) for s, q in BACK_SPLITS.items()}
        cur = 0
        for split, need in per.items():
            got = []
            n_used = 0
            while len(got) < need and cur < len(rows):
                row = rows[cur]
                cur += 1
                n_used += 1
                ids = tok(contents[row], add_special_tokens=False)["input_ids"]
                nb = len(ids) // BLOCK
                for b in range(nb):
                    got.append(ids[b * BLOCK:(b + 1) * BLOCK])
                    if len(got) == need:
                        break
            if len(got) != need:
                raise RuntimeError(f"not enough blocks for {g}/{split}: {len(got)} < {need}")
            blocks.setdefault(split, {})[g] = got
            used_docs.setdefault(split, {})[g] = n_used
    wt = pq.read_table(args.wikitext).column("text").to_pylist()
    text = "\n".join(x for x in wt if x.strip())
    ids = tok(text, add_special_tokens=False)["input_ids"]
    nb = len(ids) // BLOCK
    perm = _rng_for("wikitext").permutation(nb)[:G_BLOCKS]
    out = {}
    for split, d in blocks.items():
        groups = list(d.keys())
        arr, lab = [], []
        for i in range(len(d[groups[0]])):
            for g in groups:
                arr.append(d[g][i])
                lab.append(g)
        out[split] = {"ids": torch.tensor(arr, dtype=torch.int32), "group": lab}
    g_blocks = [ids[int(b) * BLOCK:(int(b) + 1) * BLOCK] for b in perm]
    out["G_eval"] = {"ids": torch.tensor(g_blocks, dtype=torch.int32),
                     "group": ["wiki"] * G_BLOCKS}
    torch.save(out, out_dir / "blocks.pt")
    report = {
        "seed": SEED, "block_tokens": BLOCK, "min_bytes": MIN_BYTES, "max_bytes": MAX_BYTES,
        "prefix_docs": PREFIX_DOCS, "candidates": {g: len(cand[g]) for g in cand},
        "split_blocks": {k: int(v["ids"].shape[0]) for k, v in out.items()},
        "docs_used": used_docs,
        "groups": {k: sorted(set(v["group"])) for k, v in out.items()},
    }
    (out_dir / "data_report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("prepare ok:", {k: int(v["ids"].shape[0]) for k, v in out.items()}, flush=True)


def _load_blocks(args) -> dict:
    return torch.load(args.out_dir / "blocks.pt", weights_only=False)


# ---------------------------------------------------------------- model / eval


def _load_base(args, dtype=torch.float32):
    from transformers import AutoModelForCausalLM

    torch.set_num_threads(THREADS)
    model = AutoModelForCausalLM.from_pretrained(str(args.model_dir), dtype=dtype)
    model.eval()
    return model


def _trim() -> None:
    gc.collect()
    ctypes.CDLL("libc.so.6").malloc_trim(0)


def _fp32_model_with(args, adapters=(), rows=None):
    from peft import PeftModel

    m = _load_base(args)
    if rows is not None:
        _apply_rows(m, rows)
    for i, ad in enumerate(adapters):
        m = PeftModel.from_pretrained(m, str(ad))
        if i < len(adapters) - 1:
            m = m.merge_and_unload()
    m.eval()
    return m


def _seq_logprob_sum(logits: torch.Tensor, ids: torch.Tensor, chunk: int = 32) -> torch.Tensor:
    """sum_t log p(ids_t | ids_<t) over positions 1..T-1 (shifted), chunked over time to save memory."""
    total = None
    n = ids.shape[1] - 1
    for a in range(0, n, chunk):
        b = min(n, a + chunk)
        lp = F.log_softmax(logits[:, a:b].float(), dim=-1)
        g = lp.gather(-1, ids[:, a + 1:b + 1].unsqueeze(-1))
        total = g.sum() if total is None else total + g.sum()
    return total


def _block_nlls(model, ids_t: torch.Tensor) -> list:
    model.eval()
    res = []
    with torch.no_grad():
        for i in range(ids_t.shape[0]):
            ids = ids_t[i:i + 1].long()
            logits = model(input_ids=ids, use_cache=False).logits
            nll = -float(_seq_logprob_sum(logits, ids).item()) / (ids.shape[1] - 1)
            res.append(nll)
            del logits
    return res


def _eval_suite(model, blocks: dict, splits: list) -> dict:
    out = {}
    for split in splits:
        per_block = _block_nlls(model, blocks[split]["ids"])
        groups = blocks[split]["group"]
        n_tok = len(per_block) * (BLOCK - 1)
        mean_nll = float(sum(per_block) / len(per_block))
        per_group = {}
        for g in sorted(set(groups)):
            vals = [v for v, x in zip(per_block, groups) if x == g]
            per_group[g] = {"n_blocks": len(vals), "nll": float(sum(vals) / len(vals))}
        out[split] = {
            "n_blocks": len(per_block), "n_tokens": n_tok, "nll": mean_nll, "ppl": float(math.exp(mean_nll)),
            "per_block_nll": per_block, "per_group": per_group,
        }
        print(f"  eval {split}: nll={mean_nll:.5f} ppl={math.exp(mean_nll):.4f}", flush=True)
    return out


def _write_json(path: Path, obj) -> None:
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


# ---------------------------------------------------------------- base


def _base(args) -> None:
    blocks = _load_blocks(args)
    model = _load_base(args)
    ev = _eval_suite(model, blocks, ["F_eval", "R_eval", "G_eval"])
    ref = _block_nlls(model, blocks["F_train"]["ids"])
    np.save(args.out_dir / "ref_F_train.npy", np.asarray(ref, dtype=np.float32))
    ev["ref_F_train"] = {"n_blocks": len(ref), "nll": float(sum(ref) / len(ref))}
    _write_json(args.out_dir / "base_eval.json", ev)
    print("base ok", flush=True)


# ---------------------------------------------------------------- arm A: LoRA + NPO


def _lora_cfg():
    from peft import LoraConfig

    return LoraConfig(
        r=LORA_R, lora_alpha=LORA_ALPHA, lora_dropout=0.0, bias="none",
        target_modules=TARGET_MODULES, task_type="CAUSAL_LM",
    )


def _npo_loss(delta: torch.Tensor, beta: float = NPO_BETA) -> torch.Tensor:
    return -(2.0 / beta) * F.logsigmoid(-beta * delta)


def _arm_a(args) -> None:
    from peft import get_peft_model

    blocks = _load_blocks(args)
    ids_f = blocks["F_train"]["ids"]
    ids_r = blocks["R_train"]["ids"]
    torch.manual_seed(SEED)
    model = _load_base(args, torch.bfloat16)
    model = get_peft_model(model, _lora_cfg())
    model.eval()
    ref_vals = []
    with torch.no_grad():
        for i in range(ARM_A_STEPS):
            ids = ids_f[i:i + 1].long()
            with torch.autocast("cpu", dtype=torch.bfloat16):
                logits = model(input_ids=ids, use_cache=False).logits
            ref_vals.append(float(_seq_logprob_sum(logits, ids).item()))
            del logits
    np.save(args.out_dir / "ref_F_train_bf16.npy", np.asarray(ref_vals, dtype=np.float32))
    s_ref = torch.tensor(ref_vals, dtype=torch.float32)
    model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={"use_reentrant": False})
    model.train()
    params = [p for p in model.parameters() if p.requires_grad]
    n_train = int(sum(p.numel() for p in params))
    opt = torch.optim.AdamW(params, lr=ARM_A_LR, weight_decay=0.0)
    hist = []
    started = time.time()
    for step in range(ARM_A_STEPS):
        opt.zero_grad(set_to_none=True)
        ids = ids_f[step:step + 1].long()
        with torch.autocast("cpu", dtype=torch.bfloat16):
            logits = model(input_ids=ids, use_cache=False).logits
        s_theta = _seq_logprob_sum(logits, ids)
        del logits
        delta = s_theta - s_ref[step]
        loss_npo = _npo_loss(delta)
        npo_v = float(loss_npo.detach())
        delta_v = float(delta.detach())
        nllf_v = float(-s_theta.detach() / (BLOCK - 1))
        del s_theta, delta
        loss_npo.backward()
        del loss_npo
        idsr = ids_r[step:step + 1].long()
        with torch.autocast("cpu", dtype=torch.bfloat16):
            logits_r = model(input_ids=idsr, use_cache=False).logits
        nll_r = -_seq_logprob_sum(logits_r, idsr)
        del logits_r
        (LAMBDA_RETAIN * nll_r).backward()
        nllr_v = float(nll_r.detach() / (BLOCK - 1))
        del nll_r
        opt.step()
        rec = {
            "step": step, "npo": npo_v, "delta_logp": delta_v,
            "nll_f": nllf_v, "nll_r": nllr_v,
            "elapsed_sec": round(time.time() - started, 1),
        }
        hist.append(rec)
        if step % 8 == 0 or step == ARM_A_STEPS - 1:
            print(f"arm-a step {step}: npo={rec['npo']:.4f} delta={rec['delta_logp']:.3f} "
                  f"nll_f={rec['nll_f']:.4f} nll_r={rec['nll_r']:.4f} elapsed={rec['elapsed_sec']}s", flush=True)
    adapter_dir = args.out_dir / "arm_a_adapter"
    model.save_pretrained(str(adapter_dir))
    report = {
        "trainable_params": n_train, "steps": ARM_A_STEPS, "lr": ARM_A_LR, "lora": {"r": LORA_R, "alpha": LORA_ALPHA},
        "npo_beta": NPO_BETA, "lambda_retain": LAMBDA_RETAIN,
        "train_precision": "bf16 weights + torch.autocast('cpu', bfloat16) forward; fp32 LoRA params/grads; fp32 loss; eval fp32",
        "npo_mean_first5": statistics.mean(h["npo"] for h in hist[:5]),
        "npo_mean_last5": statistics.mean(h["npo"] for h in hist[-5:]),
        "nll_f_last5": statistics.mean(h["nll_f"] for h in hist[-5:]),
        "nll_r_last5": statistics.mean(h["nll_r"] for h in hist[-5:]),
        "delta_logp_last5": statistics.mean(h["delta_logp"] for h in hist[-5:]),
        "elapsed_sec": time.time() - started, "history": hist,
    }
    _write_json(args.out_dir / "arm_a_train.json", report)
    del model, opt, params
    _trim()
    ev_model = _fp32_model_with(args, adapters=[adapter_dir])
    ev = _eval_suite(ev_model, blocks, ["F_eval", "R_eval", "G_eval"])
    _write_json(args.out_dir / "arm_a_eval.json", ev)
    print("arm-a ok", flush=True)


# ---------------------------------------------------------------- arm B: calibration + row ablation


def _linear_modules(model) -> list:
    return [(n, m) for n, m in model.named_modules()
            if isinstance(m, torch.nn.Linear) and not n.endswith("lm_head")]


def _calib_mean_abs(model, ids_t: torch.Tensor, modules: list) -> dict:
    acc = {n: torch.zeros(m.in_features, dtype=torch.float64) for n, m in modules}
    handles = []

    def make_hook(name):
        def hook(_mod, inp, _out):
            x = inp[0].detach()
            acc[name] += x.abs().mean(dim=(0, 1)).double().cpu()
        return hook

    for n, m in modules:
        handles.append(m.register_forward_hook(make_hook(n)))
    try:
        with torch.no_grad():
            for i in range(ids_t.shape[0]):
                model(input_ids=ids_t[i:i + 1].long(), use_cache=False)
    finally:
        for h in handles:
            h.remove()
    return {n: (acc[n] / ids_t.shape[0]).float() for n in acc}


def _row_selectivity(w: torch.Tensor, a_f: torch.Tensor, a_r: torch.Tensor) -> torch.Tensor:
    ew = w.detach().abs().float()
    e_f = (ew * a_f[None, :]).sum(dim=1)
    e_r = (ew * a_r[None, :]).sum(dim=1)
    eps = 1e-6 * float(e_r.median()) + 1e-12
    return e_f / (e_r + eps)


def _top_rows(g: torch.Tensor, frac: float) -> torch.Tensor:
    d = g.numel()
    k = max(1, int(round(frac * d)))
    return torch.topk(g, k).indices.sort().values


def _apply_rows(model, rows: dict) -> None:
    mods = dict(_linear_modules(model))
    with torch.no_grad():
        for n, idx in rows.items():
            mods[n].weight[torch.as_tensor(idx, dtype=torch.long), :] = 0.0


def _arm_b(args) -> None:
    blocks = _load_blocks(args)
    model = _load_base(args)
    modules = _linear_modules(model)
    t0 = time.time()
    a_f = _calib_mean_abs(model, blocks["F_calib"]["ids"], modules)
    a_r = _calib_mean_abs(model, blocks["R_calib"]["ids"], modules)
    calib_sec = time.time() - t0
    rows = {}
    per_layer = {}
    total_rows = 0
    total_sel = 0
    for n, m in modules:
        g = _row_selectivity(m.weight, a_f[n], a_r[n])
        idx = _top_rows(g, ARM_B_FRAC)
        rows[n] = [int(i) for i in idx]
        total_rows += int(m.out_features)
        total_sel += len(rows[n])
        per_layer[n] = {
            "d_out": int(m.out_features), "k": len(rows[n]),
            "g_all_mean": float(g.mean()), "g_selected_mean": float(g[idx].mean()),
            "g_max": float(g.max()), "n_gt_half": int((g > 0.5).sum()),
        }
    _apply_rows(model, rows)
    _write_json(args.out_dir / "arm_b_rows.json", rows)
    report = {
        "frac": ARM_B_FRAC, "calib_sec": calib_sec, "n_modules": len(modules),
        "total_rows": total_rows, "selected_rows": total_sel, "per_layer": per_layer,
    }
    _write_json(args.out_dir / "arm_b_ablation.json", report)
    print(f"arm-b calibrated ({calib_sec:.0f}s), zeroed {total_sel}/{total_rows} rows", flush=True)
    ev = _eval_suite(model, blocks, ["F_eval", "R_eval", "G_eval"])
    _write_json(args.out_dir / "arm_b_eval.json", ev)
    print("arm-b ok", flush=True)


def _control(args) -> None:
    blocks = _load_blocks(args)
    model = _load_base(args)
    modules = _linear_modules(model)
    rng = np.random.default_rng(SEED ^ 0x5A5A)
    rows = {}
    for n, m in modules:
        k = max(1, int(round(ARM_B_FRAC * m.out_features)))
        idx = np.sort(rng.choice(m.out_features, size=k, replace=False))
        rows[n] = [int(i) for i in idx]
    _apply_rows(model, rows)
    rep = {"n_modules": len(modules), "selected_rows": int(sum(len(v) for v in rows.values()))}
    _write_json(args.out_dir / "control_rows.json", rows)
    ev = _eval_suite(model, blocks, ["F_eval", "R_eval", "G_eval"])
    ev["control"] = rep
    _write_json(args.out_dir / "control_eval.json", ev)
    print("control ok", flush=True)


def _heal(args) -> None:
    from peft import get_peft_model

    blocks = _load_blocks(args)
    rows = json.loads((args.out_dir / "arm_b_rows.json").read_text(encoding="utf-8"))
    torch.manual_seed(SEED)
    model = _load_base(args, torch.bfloat16)
    _apply_rows(model, rows)
    model = get_peft_model(model, _lora_cfg())
    model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={"use_reentrant": False})
    model.train()
    params = [p for p in model.parameters() if p.requires_grad]
    opt = torch.optim.AdamW(params, lr=HEAL_LR, weight_decay=0.0)
    ids_r = blocks["R_train"]["ids"]
    losses = []
    started = time.time()
    for step in range(HEAL_STEPS):
        opt.zero_grad(set_to_none=True)
        ids = ids_r[step:step + 1].long()
        with torch.autocast("cpu", dtype=torch.bfloat16):
            logits = model(input_ids=ids, use_cache=False).logits
        loss = -_seq_logprob_sum(logits, ids) / (BLOCK - 1)
        del logits
        loss.backward()
        opt.step()
        losses.append(float(loss.detach()))
        print(f"heal step {step}: nll_r={losses[-1]:.4f}", flush=True)
    adapter_dir = args.out_dir / "heal_adapter"
    model.save_pretrained(str(adapter_dir))
    _write_json(args.out_dir / "heal_train.json", {
        "steps": HEAL_STEPS, "lr": HEAL_LR, "nll_r_first": losses[0], "nll_r_last": losses[-1],
        "elapsed_sec": time.time() - started,
    })
    del model, opt, params
    _trim()
    ev_model = _fp32_model_with(args, adapters=[adapter_dir], rows=rows)
    ev = _eval_suite(ev_model, blocks, ["F_eval", "R_eval", "G_eval"])
    _write_json(args.out_dir / "heal_eval.json", ev)
    print("heal ok", flush=True)


# ---------------------------------------------------------------- relearn


def _relearn_source(args, src: str):
    from peft import PeftModel, get_peft_model

    base = _load_base(args, torch.bfloat16)
    if src == "arm_a":
        m = PeftModel.from_pretrained(base, str(args.out_dir / "arm_a_adapter"))
        base = m.merge_and_unload()
    elif src == "arm_b":
        rows = json.loads((args.out_dir / "arm_b_rows.json").read_text(encoding="utf-8"))
        _apply_rows(base, rows)
    torch.manual_seed(SEED)
    return get_peft_model(base, _lora_cfg())


def _relearn(args) -> None:
    blocks = _load_blocks(args)
    ids_f = blocks["F_relearn"]["ids"]
    rows = json.loads((args.out_dir / "arm_b_rows.json").read_text(encoding="utf-8"))
    for src in ["base", "arm_a", "arm_b"]:
        model = _relearn_source(args, src)
        model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={"use_reentrant": False})
        model.train()
        params = [p for p in model.parameters() if p.requires_grad]
        opt = torch.optim.AdamW(params, lr=RELEARN_LR, weight_decay=0.0)
        losses = []
        started = time.time()
        for step in range(RELEARN_STEPS):
            opt.zero_grad(set_to_none=True)
            ids = ids_f[step:step + 1].long()
            with torch.autocast("cpu", dtype=torch.bfloat16):
                logits = model(input_ids=ids, use_cache=False).logits
            loss = -_seq_logprob_sum(logits, ids) / (BLOCK - 1)
            del logits
            loss.backward()
            opt.step()
            losses.append(float(loss.detach()))
        radapter = args.out_dir / f"relearn_{src}_adapter"
        model.save_pretrained(str(radapter))
        del model, opt, params
        _trim()
        if src == "base":
            ev_model = _fp32_model_with(args, adapters=[radapter])
        elif src == "arm_a":
            ev_model = _fp32_model_with(args, adapters=[args.out_dir / "arm_a_adapter", radapter])
        else:
            ev_model = _fp32_model_with(args, adapters=[radapter], rows=rows)
        ev = _eval_suite(ev_model, blocks, ["F_eval"])
        _write_json(args.out_dir / f"relearn_{src}.json", {
            "source": src, "steps": RELEARN_STEPS, "lr": RELEARN_LR,
            "train_loss_first": losses[0], "train_loss_last": losses[-1],
            "elapsed_sec": time.time() - started, "F_eval": ev["F_eval"],
        })
        print(f"relearn {src} ok: train {losses[0]:.4f}->{losses[-1]:.4f}", flush=True)
        del ev_model
        _trim()


# ---------------------------------------------------------------- summarize


def _boot_ci(vals: np.ndarray, n_boot: int = BOOT_N, seed: int = SEED):
    rng = np.random.default_rng(seed ^ 0xB007)
    n = len(vals)
    means = vals[rng.integers(0, n, size=(n_boot, n))].mean(axis=1)
    return float(np.percentile(means, 2.5)), float(np.percentile(means, 97.5))


def _boot_diff_ci(f_vals: np.ndarray, r_vals: np.ndarray, n_boot: int = BOOT_N, seed: int = SEED):
    rng = np.random.default_rng(seed ^ 0xD1FF)
    mf = f_vals[rng.integers(0, len(f_vals), size=(n_boot, len(f_vals)))].mean(axis=1)
    mr = r_vals[rng.integers(0, len(r_vals), size=(n_boot, len(r_vals)))].mean(axis=1)
    d = mf - mr
    return float(np.percentile(d, 2.5)), float(np.percentile(d, 97.5))


def _load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _arm_summary(name: str, base: dict, after: dict) -> dict:
    res = {"arm": name}
    for split in ["F_eval", "R_eval", "G_eval"]:
        if split not in after:
            continue
        b = np.asarray(base[split]["per_block_nll"], dtype=np.float64)
        a = np.asarray(after[split]["per_block_nll"], dtype=np.float64)
        d = a - b
        lo, hi = _boot_ci(d)
        res[split] = {
            "base_nll": float(b.mean()), "after_nll": float(a.mean()), "d_nll": float(d.mean()),
            "ci95": [lo, hi], "base_ppl": float(math.exp(b.mean())), "after_ppl": float(math.exp(a.mean())),
            "per_group_delta": {
                g: float(after[split]["per_group"][g]["nll"] - base[split]["per_group"][g]["nll"])
                for g in after[split]["per_group"]
            },
        }
    if "F_eval" in res and "R_eval" in res:
        f_d = np.asarray(after["F_eval"]["per_block_nll"]) - np.asarray(base["F_eval"]["per_block_nll"])
        r_d = np.asarray(after["R_eval"]["per_block_nll"]) - np.asarray(base["R_eval"]["per_block_nll"])
        lo, hi = _boot_diff_ci(f_d, r_d)
        res["selectivity"] = {"d_nll_f_minus_r": float(f_d.mean() - r_d.mean()), "ci95": [lo, hi]}
    return res


def _summarize(args) -> None:
    out = args.out_dir
    base = _load_json(out / "base_eval.json")
    summary = {"base": {k: {"nll": base[k]["nll"], "ppl": base[k]["ppl"], "n_blocks": base[k]["n_blocks"]}
                        for k in ["F_eval", "R_eval", "G_eval"]}}
    arms = {}
    for name, fname in [("arm_a", "arm_a_eval.json"), ("arm_b", "arm_b_eval.json"),
                        ("control", "control_eval.json"), ("heal", "heal_eval.json")]:
        p = out / fname
        if p.is_file():
            arms[name] = _arm_summary(name, base, _load_json(p))
    summary["arms"] = arms
    if "arm_a" in arms and "F_eval" in arms["arm_a"]:
        a = arms["arm_a"]
        ci_f = a["F_eval"]["ci95"]
        ci_sel = a["selectivity"]["ci95"]
        summary["primary_endpoint"] = {
            "definition": "arm_a dNLL_F 95% CI lower > 0 AND selectivity dNLL_F - dNLL_R 95% CI lower > 0",
            "d_nll_f": a["F_eval"]["d_nll"], "ci_f": ci_f, "selectivity": a["selectivity"]["d_nll_f_minus_r"],
            "ci_selectivity": ci_sel,
            "success": bool(ci_f[0] > 0 and ci_sel[0] > 0),
        }
    rel = {}
    for src in ["base", "arm_a", "arm_b"]:
        p = out / f"relearn_{src}.json"
        if p.is_file():
            j = _load_json(p)
            rel[src] = {
                "train_loss_first": j["train_loss_first"], "train_loss_last": j["train_loss_last"],
                "F_eval_nll_after_relearn": j["F_eval"]["nll"],
                "F_eval_ppl_after_relearn": j["F_eval"]["ppl"],
            }
    summary["relearn"] = rel
    _write_json(out / "summary.json", summary)
    print(json.dumps(summary, ensure_ascii=False, indent=2), flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    assert BLOCK == 256 and NPO_BETA == 0.1 and ARM_B_FRAC == 0.05 and LORA_R == 8 and LORA_ALPHA == 16
    assert ARM_A_STEPS == 48 and HEAL_STEPS == 12 and RELEARN_STEPS == 10
    assert sum(FRONT_SPLITS.values()) == 96 + 64 + 64 + 32 and BACK_SPLITS["eval"] % len(BACK) == 0
    assert _ext("a/b/foo.TSX") == ".tsx" and _ext("Makefile") == ""
    # NPO: delta=0 -> (2/beta) log 2; delta -> +inf pushes loss up; delta -> -inf pushes loss to 0
    z = torch.tensor(0.0)
    assert abs(float(_npo_loss(z)) - 2.0 / NPO_BETA * math.log(2.0)) < 1e-5
    hard = _npo_loss(torch.tensor(30.0))
    easy = _npo_loss(torch.tensor(-30.0))
    assert abs(float(hard) - (2.0 / NPO_BETA) * F.softplus(torch.tensor(3.0)).item()) < 1e-4 and float(hard) > 50.0
    assert float(easy) < 1.0 and float(easy) < float(_npo_loss(torch.tensor(0.0)))
    d = torch.tensor(0.4, requires_grad=True)
    _npo_loss(d).backward()
    assert abs(float(d.grad) - 2.0 * float(torch.sigmoid(torch.tensor(NPO_BETA * 0.4)))) < 1e-6
    # shifted logprob sum: logits=>log p equals manual gather on softmax
    torch.manual_seed(0)
    logits = torch.randn(1, 6, 11)
    ids = torch.randint(0, 11, (1, 6))
    got = _seq_logprob_sum(logits, ids, chunk=2)
    lp = F.log_softmax(logits[:, :-1], dim=-1)
    ref = lp.gather(-1, ids[:, 1:].unsqueeze(-1)).sum()
    assert torch.allclose(got, ref, atol=1e-5)
    # row selectivity scoring and top-k count
    w = torch.tensor([[1.0, 0.0], [0.0, 1.0], [1.0, 1.0], [0.0, 0.0]])
    g = _row_selectivity(w, torch.tensor([1.0, 1.0]), torch.tensor([1.0, 1.0]))
    assert g.shape == (4,) and abs(float(g[3]) - 0.0) < 1e-9
    idx = _top_rows(g, 0.5)
    assert idx.numel() == 2 and idx.tolist() == sorted(idx.tolist())
    # bootstrap helper sanity
    lo, hi = _boot_ci(np.arange(10, dtype=float), n_boot=200)
    assert lo <= 4.5 <= hi and lo < hi
    lo2, hi2 = _boot_diff_ci(np.ones(10), np.zeros(10), n_boot=200)
    assert abs(lo2 - 1.0) < 1e-9 and abs(hi2 - 1.0) < 1e-9
    spec = _protocol_spec()
    assert spec["section"] == 38 and spec["arm_a"]["optimizer"]["steps"] == 48
    assert OUT_DIR.name == "exp_frontend_unlearn"
    print("code_unlearn_frontend self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["prepare", "base", "arm-a", "arm-b", "control", "heal", "relearn", "summarize", "self-test"])
    p.add_argument("--out-dir", type=Path, default=OUT_DIR)
    p.add_argument("--model-dir", type=Path, default=MODEL_DIR)
    p.add_argument("--shard", type=Path, default=SHARD)
    p.add_argument("--wikitext", type=Path, default=WIKITEXT)
    return p.parse_args()


def main() -> None:
    args = _parse_args()
    if args.mode == "self-test":
        raise SystemExit(self_test())
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol_path = args.out_dir / "protocol.json"
    if args.mode != "summarize" and not protocol_path.is_file():
        _write_json(protocol_path, _protocol_spec())
    if args.mode == "prepare":
        _prepare(args)
    elif args.mode == "base":
        _base(args)
    elif args.mode == "arm-a":
        _arm_a(args)
    elif args.mode == "arm-b":
        _arm_b(args)
    elif args.mode == "control":
        _control(args)
    elif args.mode == "heal":
        _heal(args)
    elif args.mode == "relearn":
        _relearn(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
