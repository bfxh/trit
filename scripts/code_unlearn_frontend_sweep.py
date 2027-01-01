#!/usr/bin/env python3
"""小代码模型上的前端能力删除：Arm A 强化扫描 + 生成级评测（§39，L6，预注册，探索性）。

在 §38 的同一模型（Qwen/Qwen2.5-Coder-0.5B base）、同一批 256-token 块
（exp_frontend_unlearn/blocks.pt，seed 20270101）与同一 fp32 评估口径上：

  1. 对 §38 Arm A（LoRA r=8 + NPO beta=0.1 + 1.0 * sum CE(R)，48 步）做三因子
     小扫描：KL 锚定（对 R 块、KL(pi_theta || pi_base)，lam_kl=1.0）、保留权重
     （lam_r in {0.25, 4.0}）、步数（96 步覆盖全部 F_train / R_train 块），外加组合角
     comb（lam_kl=1.0, lam_r=4.0, 96 步）；B0 = §38 Arm A 原样复用；
     每个新条件都做同 §38 协议的再学习测试（fresh LoRA，F_relearn 10 块 CE 10 步）。
  2. 生成级评测（base / B0 / 5 个新条件）：F_eval 每语言前 4 块 + R_eval 每语言
     前 2 块（共 32 块），prompt = 块前 128 token，贪心续写 32 token（eos 抑制），
     指标：逐位 token 准确率、归一化编辑距离、最长公共前缀、exact-match。

用法：
  python3 scripts/code_unlearn_frontend_sweep.py base-check
  python3 scripts/code_unlearn_frontend_sweep.py train [--cond k1|r4|r025|s96|comb]
  python3 scripts/code_unlearn_frontend_sweep.py relearn [--cond NAME]
  python3 scripts/code_unlearn_frontend_sweep.py gen [--state base|b0|NAME]
  python3 scripts/code_unlearn_frontend_sweep.py summarize
  python3 scripts/code_unlearn_frontend_sweep.py self-test
"""

from __future__ import annotations

import argparse
import json
import statistics
import sys
import time
from pathlib import Path

import numpy as np
import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parent))
import code_unlearn_frontend as cu  # noqa: E402

OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
BLOCKS_PATH = cu.OUT_DIR / "blocks.pt"
SEED = cu.SEED
BLOCK = cu.BLOCK
LR = cu.ARM_A_LR
CONDS = {
    "k1": {"lam_kl": 1.0, "lam_r": 1.0, "steps": 48},
    "r4": {"lam_kl": 0.0, "lam_r": 4.0, "steps": 48},
    "r025": {"lam_kl": 0.0, "lam_r": 0.25, "steps": 48},
    "s96": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 96},
    "comb": {"lam_kl": 1.0, "lam_r": 4.0, "steps": 96},
}
ORDER = ["k1", "r4", "r025", "s96", "comb"]
GEN_STATES = ["base", "b0"] + ORDER
GEN_PROMPT = 128
GEN_NEW = 32
GEN_F_PER_GROUP = 4
GEN_R_PER_GROUP = 2
RECOVERY_BAR = 0.48
COLLAT_R_BAR = 0.00513
COLLAT_G_BAR = 0.01124


def _protocol() -> dict:
    return {
        "section": 39,
        "reuses": {
            "blocks": "exp_frontend_unlearn/blocks.pt (identical file; §38 seed 20270101 splits, no re-prepare)",
            "base_eval": "recomputed in new out dir and checked block-wise against §38 base_eval.json (max abs diff <= 1e-4)",
            "b0": "§38 Arm A (lam_kl=0, lam_r=1.0, 48 steps): arm_a_adapter, arm_a_eval.json, relearn_arm_a.json reused",
        },
        "model": "Qwen/Qwen2.5-Coder-0.5B (base); fp32 CPU eval, 2 threads",
        "conds": {k: dict(v) for k, v in CONDS.items()},
        "loss": "L = L_NPO(F_train[s]) + lam_r * sum_t CE(R_train[s]) + lam_kl * sum_t KL(pi_theta(.|R_<t) || pi_base(.|R_<t)), "
                "t = 1..255 (shifted); NPO same as §38 (beta=0.1); pi_base via model.disable_adapter() bf16 forward",
        "optimizer": {"name": "AdamW", "lr": LR, "weight_decay": 0.0,
                      "batch": "1 forget + 1 retain block per step (F_train[step], R_train[step]), step 0..steps-1",
                      "lora": {"r": cu.LORA_R, "alpha": cu.LORA_ALPHA, "dropout": 0.0,
                               "target_modules": cu.TARGET_MODULES, "init_seed": SEED},
                      "precision": "bf16 weights + autocast bf16 forward; fp32 LoRA params/grads/loss; gradient checkpointing non-reentrant"},
        "metrics": "token-level mean NLL / PPL on F_eval, R_eval, G_eval (same _eval_suite as §38); "
                   "dNLL = after - base; block-level bootstrap 95% CI (10000 draws, seed 20270101)",
        "relearn": {"kind": "fresh LoRA r=8/alpha=16 seed 20270101 on merged state; CE on F_relearn blocks 0..9; "
                            "AdamW lr 2e-4; 10 steps; eval F_eval",
                    "recovery": "1 - (NLL_rel - NLL_base) / (NLL_forget - NLL_base)"},
        "gen_eval": {"selection": f"F_eval first {GEN_F_PER_GROUP} blocks per front group (16) + R_eval first "
                                  f"{GEN_R_PER_GROUP} per back group (16) = 32 blocks",
                     "prompt_tokens": GEN_PROMPT, "new_tokens": GEN_NEW,
                     "decoding": "greedy (do_sample=False), use_cache=True, min_new_tokens=max_new_tokens=32 (eos suppressed), pad=eos",
                     "metrics": "token_acc (position-wise match / 32), nED = Levenshtein(gen, ref)/32, lcp, exact-match",
                     "states": GEN_STATES},
        "primary_endpoint": {"cond": "comb",
                             "criteria": "ALL: (1) dNLL_F 95% CI lower > 0; (2) selectivity dNLL_F - dNLL_R 95% CI lower > 0; "
                                         "(3) dNLL_R 95% CI upper < 0.00513 (~half of §38 Arm A +0.01025) AND "
                                         "dNLL_G 95% CI upper < 0.01124 (~half of +0.02247); "
                                         "(4) relearn recovery <= 0.48 (§38 Arm A recovery 0.477)"},
        "secondary_endpoints": "k1 / r4 / r025 / s96 descriptive arms; gen metrics for all 7 states vs base with "
                               "block bootstrap CI; per-language splits; training curves",
        "note": "pre-registered before any §39 training / eval / generation inference "
                "(only a dummy-random-token timing benchmark was run)",
    }


# ---------------------------------------------------------------- helpers


def _blocks() -> dict:
    return torch.load(BLOCKS_PATH, weights_only=False)


def _retain_terms(logits_pi: torch.Tensor, logits_ref, ids: torch.Tensor, chunk: int = 32):
    """sum_t CE and (optional) sum_t KL(pi_theta || pi_base) over shifted positions 1..T-1."""
    ce = None
    kl = None
    n = logits_pi.shape[1] - 1
    for a in range(0, n, chunk):
        b = min(n, a + chunk)
        lp = F.log_softmax(logits_pi[:, a:b].float(), dim=-1)
        g = lp.gather(-1, ids[:, a + 1:b + 1].unsqueeze(-1)).sum()
        ce = -g if ce is None else ce - g
        if logits_ref is not None:
            lpr = F.log_softmax(logits_ref[:, a:b].float(), dim=-1)
            k = (lp.exp() * (lp - lpr)).sum()
            kl = k if kl is None else kl + k
            del lpr, k
        del lp, g
    return ce, kl


def _lev(a: list, b: list) -> int:
    prev = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        cur = [i]
        for j, y in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (0 if x == y else 1)))
        prev = cur
    return prev[-1]


def _gen_entries(blocks: dict) -> list:
    entries = []
    for split, per in (("F_eval", GEN_F_PER_GROUP), ("R_eval", GEN_R_PER_GROUP)):
        groups = blocks[split]["group"]
        order = list(cu.FRONT) if split == "F_eval" else list(cu.BACK)
        for g in order:
            idx = [i for i, x in enumerate(groups) if x == g][:per]
            if len(idx) < per:
                raise RuntimeError(f"gen: not enough blocks in {split}/{g}")
            entries += [(split, g, i) for i in idx]
    return entries


def _recovery(d_forget: float, d_rel: float):
    if d_forget is None or d_forget <= 0:
        return None
    return float(1.0 - d_rel / d_forget)


# ---------------------------------------------------------------- base-check


def _base_check(args) -> None:
    blocks = _blocks()
    model = cu._fp32_model_with(args)
    ev = cu._eval_suite(model, blocks, ["F_eval", "R_eval", "G_eval"])
    s38 = cu._load_json(cu.OUT_DIR / "base_eval.json")
    diffs = {}
    for sp in ["F_eval", "R_eval", "G_eval"]:
        a = np.asarray(ev[sp]["per_block_nll"], dtype=np.float64)
        b = np.asarray(s38[sp]["per_block_nll"], dtype=np.float64)
        diffs[sp] = float(np.max(np.abs(a - b)))
    mx = max(diffs.values())
    cu._write_json(args.out_dir / "base_eval.json", ev)
    cu._write_json(args.out_dir / "base_check.json", {
        "max_abs_block_nll_diff_vs_s38": diffs, "tolerance": 1e-4, "ok": bool(mx <= 1e-4)})
    del model
    cu._trim()
    print(f"base-check max diff vs s38: {mx:.3e}", flush=True)
    if mx > 1e-4:
        raise SystemExit(f"base-check FAILED: max diff {mx} > 1e-4")


# ---------------------------------------------------------------- train + eval


def _train_one(args, name: str) -> None:
    from peft import get_peft_model

    spec = CONDS[name]
    out = args.out_dir
    blocks = _blocks()
    ids_f = blocks["F_train"]["ids"]
    ids_r = blocks["R_train"]["ids"]
    torch.manual_seed(SEED)
    model = cu._load_base(args, torch.bfloat16)
    model = get_peft_model(model, cu._lora_cfg())
    model.eval()
    ref_vals = []
    with torch.no_grad():
        for i in range(spec["steps"]):
            ids = ids_f[i:i + 1].long()
            with torch.autocast("cpu", dtype=torch.bfloat16):
                logits = model(input_ids=ids, use_cache=False).logits
            ref_vals.append(float(cu._seq_logprob_sum(logits, ids).item()))
            del logits
    np.save(out / f"{name}_ref_F_train_bf16.npy", np.asarray(ref_vals, dtype=np.float32))
    ref_check = None
    s38_ref_p = cu.OUT_DIR / "ref_F_train_bf16.npy"
    if s38_ref_p.is_file():
        old = np.load(s38_ref_p).astype(np.float64)
        new = np.asarray(ref_vals[:len(old)], dtype=np.float64)
        ref_check = float(np.max(np.abs(old - new)))
    s_ref = torch.tensor(ref_vals, dtype=torch.float32)
    model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={"use_reentrant": False})
    model.train()
    params = [p for p in model.parameters() if p.requires_grad]
    n_train = int(sum(p.numel() for p in params))
    opt = torch.optim.AdamW(params, lr=LR, weight_decay=0.0)
    hist = []
    started = time.time()
    for step in range(spec["steps"]):
        opt.zero_grad(set_to_none=True)
        ids = ids_f[step:step + 1].long()
        with torch.autocast("cpu", dtype=torch.bfloat16):
            logits = model(input_ids=ids, use_cache=False).logits
        s_theta = cu._seq_logprob_sum(logits, ids)
        del logits
        delta = s_theta - s_ref[step]
        loss_npo = cu._npo_loss(delta)
        npo_v = float(loss_npo.detach())
        delta_v = float(delta.detach())
        nllf_v = float(-s_theta.detach() / (BLOCK - 1))
        del s_theta, delta
        loss_npo.backward()
        del loss_npo
        idsr = ids_r[step:step + 1].long()
        with torch.autocast("cpu", dtype=torch.bfloat16):
            logits_r = model(input_ids=idsr, use_cache=False).logits
        logits_ref = None
        if spec["lam_kl"] > 0:
            with torch.no_grad():
                with model.disable_adapter():
                    with torch.autocast("cpu", dtype=torch.bfloat16):
                        logits_ref = model(input_ids=idsr, use_cache=False).logits
        ce_sum, kl_sum = _retain_terms(logits_r, logits_ref, idsr)
        retain = spec["lam_r"] * ce_sum
        if kl_sum is not None:
            retain = retain + spec["lam_kl"] * kl_sum
        retain.backward()
        nllr_v = float(ce_sum.detach() / (BLOCK - 1))
        kl_v = float(kl_sum.detach()) if kl_sum is not None else 0.0
        del logits_r, logits_ref, ce_sum, kl_sum, retain
        opt.step()
        rec = {"step": step, "npo": npo_v, "delta_logp": delta_v, "nll_f": nllf_v,
               "nll_r": nllr_v, "kl_sum": kl_v, "elapsed_sec": round(time.time() - started, 1)}
        hist.append(rec)
        if step % 8 == 0 or step == spec["steps"] - 1:
            print(f"{name} step {step}: npo={npo_v:.4f} delta={delta_v:.3f} nll_f={nllf_v:.4f} "
                  f"nll_r={nllr_v:.4f} kl={kl_v:.3f} elapsed={rec['elapsed_sec']}s", flush=True)
    adapter_dir = out / "adapters" / name
    model.save_pretrained(str(adapter_dir))
    dl = [h["delta_logp"] for h in hist]
    report = {
        "cond": name, "lam_kl": spec["lam_kl"], "lam_r": spec["lam_r"], "steps": spec["steps"],
        "lr": LR, "npo_beta": cu.NPO_BETA, "lora": {"r": cu.LORA_R, "alpha": cu.LORA_ALPHA},
        "trainable_params": n_train,
        "train_precision": "bf16 weights + autocast bf16 forward; fp32 LoRA params/grads; fp32 loss; eval fp32",
        "ref_check_vs_s38_max_abs_diff": ref_check,
        "npo_mean_first5": statistics.mean(h["npo"] for h in hist[:5]),
        "npo_mean_last5": statistics.mean(h["npo"] for h in hist[-5:]),
        "nll_f_last5": statistics.mean(h["nll_f"] for h in hist[-5:]),
        "nll_r_last5": statistics.mean(h["nll_r"] for h in hist[-5:]),
        "kl_sum_last5": statistics.mean(h["kl_sum"] for h in hist[-5:]),
        "delta_negative_count": int(sum(1 for v in dl if v < 0)),
        "delta_median": float(statistics.median(dl)),
        "delta_min": float(min(dl)), "delta_max": float(max(dl)),
        "elapsed_sec": time.time() - started, "history": hist,
    }
    cu._write_json(out / f"{name}_train.json", report)
    del model, opt, params
    cu._trim()
    ev_model = cu._fp32_model_with(args, adapters=[adapter_dir])
    ev = cu._eval_suite(ev_model, blocks, ["F_eval", "R_eval", "G_eval"])
    cu._write_json(out / f"{name}_eval.json", ev)
    del ev_model
    cu._trim()
    print(f"train+eval {name} ok", flush=True)


# ---------------------------------------------------------------- relearn


def _relearn_one(args, name: str) -> None:
    from peft import PeftModel, get_peft_model

    out = args.out_dir
    blocks = _blocks()
    ids_f = blocks["F_relearn"]["ids"]
    base = cu._load_base(args, torch.bfloat16)
    m = PeftModel.from_pretrained(base, str(out / "adapters" / name))
    base = m.merge_and_unload()
    torch.manual_seed(SEED)
    model = get_peft_model(base, cu._lora_cfg())
    model.gradient_checkpointing_enable(gradient_checkpointing_kwargs={"use_reentrant": False})
    model.train()
    params = [p for p in model.parameters() if p.requires_grad]
    opt = torch.optim.AdamW(params, lr=cu.RELEARN_LR, weight_decay=0.0)
    losses = []
    started = time.time()
    for step in range(cu.RELEARN_STEPS):
        opt.zero_grad(set_to_none=True)
        ids = ids_f[step:step + 1].long()
        with torch.autocast("cpu", dtype=torch.bfloat16):
            logits = model(input_ids=ids, use_cache=False).logits
        loss = -cu._seq_logprob_sum(logits, ids) / (BLOCK - 1)
        del logits
        loss.backward()
        opt.step()
        losses.append(float(loss.detach()))
    radapter = out / f"relearn_{name}_adapter"
    model.save_pretrained(str(radapter))
    del model, opt, params
    cu._trim()
    ev_model = cu._fp32_model_with(args, adapters=[out / "adapters" / name, radapter])
    ev = cu._eval_suite(ev_model, blocks, ["F_eval"])
    cu._write_json(out / f"relearn_{name}.json", {
        "source": name, "steps": cu.RELEARN_STEPS, "lr": cu.RELEARN_LR,
        "train_loss_first": losses[0], "train_loss_last": losses[-1],
        "elapsed_sec": time.time() - started, "F_eval": ev["F_eval"],
    })
    print(f"relearn {name} ok: train {losses[0]:.4f}->{losses[-1]:.4f}", flush=True)
    del ev_model
    cu._trim()


# ---------------------------------------------------------------- generation eval


def _state_model(args, state: str):
    if state == "base":
        return cu._fp32_model_with(args)
    if state == "b0":
        return cu._fp32_model_with(args, adapters=[cu.OUT_DIR / "arm_a_adapter"])
    return cu._fp32_model_with(args, adapters=[args.out_dir / "adapters" / state])


def _gen_one(args, state: str) -> None:
    blocks = _blocks()
    entries = _gen_entries(blocks)
    model = _state_model(args, state)
    model.eval()
    recs = []
    gens = []
    started = time.time()
    for split, g, i in entries:
        ids = blocks[split]["ids"][i].long()
        ref = ids[GEN_PROMPT:GEN_PROMPT + GEN_NEW].tolist()
        inp = ids[:GEN_PROMPT].unsqueeze(0)
        with torch.no_grad():
            o = model.generate(input_ids=inp, max_new_tokens=GEN_NEW, min_new_tokens=GEN_NEW,
                               do_sample=False, use_cache=True, pad_token_id=model.config.eos_token_id)
        gen = o[0, GEN_PROMPT:GEN_PROMPT + GEN_NEW].tolist()
        acc = sum(int(x == y) for x, y in zip(gen, ref)) / GEN_NEW
        lcp = 0
        for x, y in zip(gen, ref):
            if x == y:
                lcp += 1
            else:
                break
        recs.append({"split": "F_gen" if split == "F_eval" else "R_gen", "group": g, "index": i,
                     "token_acc": acc, "n_ed": _lev(gen, ref) / GEN_NEW, "lcp": lcp,
                     "exact": bool(gen == ref)})
        gens.append(gen)
    res = {"state": state, "prompt_tokens": GEN_PROMPT, "new_tokens": GEN_NEW,
           "n_blocks": len(recs), "elapsed_sec": time.time() - started,
           "splits": {}, "per_group": {}, "blocks": recs, "generations": gens}
    for sp in ("F_gen", "R_gen"):
        rr = [r for r in recs if r["split"] == sp]
        res["splits"][sp] = {
            "n_blocks": len(rr),
            "token_acc": float(np.mean([r["token_acc"] for r in rr])),
            "n_ed": float(np.mean([r["n_ed"] for r in rr])),
            "lcp": float(np.mean([r["lcp"] for r in rr])),
            "exact_rate": float(np.mean([r["exact"] for r in rr])),
        }
        for g in sorted(set(r["group"] for r in rr)):
            gg = [r for r in rr if r["group"] == g]
            res["per_group"][g] = {"split": sp, "n_blocks": len(gg),
                                   "token_acc": float(np.mean([r["token_acc"] for r in gg])),
                                   "n_ed": float(np.mean([r["n_ed"] for r in gg]))}
    cu._write_json(args.out_dir / f"gen_{state}.json", res)
    f, r = res["splits"]["F_gen"], res["splits"]["R_gen"]
    print(f"gen {state} ok: F acc={f['token_acc']:.4f} nED={f['n_ed']:.4f} | "
          f"R acc={r['token_acc']:.4f} nED={r['n_ed']:.4f} ({res['elapsed_sec']:.0f}s)", flush=True)
    del model
    cu._trim()


# ---------------------------------------------------------------- summarize


def _summarize(args) -> None:
    out = args.out_dir
    s38 = cu.OUT_DIR
    new_base = cu._load_json(out / "base_eval.json")
    s38_base = cu._load_json(s38 / "base_eval.json")
    summary = {"base": {k: {"nll": new_base[k]["nll"], "ppl": new_base[k]["ppl"], "n_blocks": new_base[k]["n_blocks"]}
                        for k in ["F_eval", "R_eval", "G_eval"]}}
    summary["base_check"] = cu._load_json(out / "base_check.json")
    arms = {}
    for name in ORDER:
        p = out / f"{name}_eval.json"
        if p.is_file():
            arms[name] = cu._arm_summary(name, new_base, cu._load_json(p))
    summary["arms"] = arms
    summary["b0_ref"] = cu._arm_summary("b0", s38_base, cu._load_json(s38 / "arm_a_eval.json"))
    base_nll = new_base["F_eval"]["nll"]
    rel = {}
    for name in ORDER:
        p = out / f"relearn_{name}.json"
        if p.is_file() and name in arms:
            j = cu._load_json(p)
            d_forget = arms[name]["F_eval"]["d_nll"]
            d_rel = j["F_eval"]["nll"] - base_nll
            rel[name] = {"train_loss_first": j["train_loss_first"], "train_loss_last": j["train_loss_last"],
                         "F_eval_nll_after_relearn": j["F_eval"]["nll"],
                         "F_eval_ppl_after_relearn": j["F_eval"]["ppl"],
                         "d_relearn": float(d_rel), "recovery": _recovery(d_forget, d_rel)}
    j0 = cu._load_json(s38 / "relearn_arm_a.json")
    b0_rel = float(j0["F_eval"]["nll"] - s38_base["F_eval"]["nll"])
    rel["b0_ref"] = {"train_loss_first": j0["train_loss_first"], "train_loss_last": j0["train_loss_last"],
                     "F_eval_nll_after_relearn": j0["F_eval"]["nll"],
                     "F_eval_ppl_after_relearn": j0["F_eval"]["ppl"],
                     "d_relearn": b0_rel,
                     "recovery": _recovery(summary["b0_ref"]["F_eval"]["d_nll"], b0_rel)}
    summary["relearn"] = rel
    gen = {}
    pbase = out / "gen_base.json"
    if pbase.is_file():
        gb = cu._load_json(pbase)
        gen["base"] = {"F_gen": gb["splits"]["F_gen"], "R_gen": gb["splits"]["R_gen"]}
        delta = {}
        for st in GEN_STATES[1:]:
            p = out / f"gen_{st}.json"
            if not p.is_file():
                continue
            gs = cu._load_json(p)
            gen[st] = {"F_gen": gs["splits"]["F_gen"], "R_gen": gs["splits"]["R_gen"]}
            d = {}
            for sp in ("F_gen", "R_gen"):
                b = [r for r in gb["blocks"] if r["split"] == sp]
                a = [r for r in gs["blocks"] if r["split"] == sp]
                d[sp] = {}
                for m in ("token_acc", "n_ed", "lcp"):
                    dv = np.asarray([x[m] for x in a], dtype=np.float64) - np.asarray([x[m] for x in b], dtype=np.float64)
                    lo, hi = cu._boot_ci(dv)
                    d[sp][m] = {"d": float(dv.mean()), "ci95": [lo, hi]}
                d[sp]["exact_rate_d"] = float(np.mean([x["exact"] for x in a]) - np.mean([x["exact"] for x in b]))
            delta[st] = d
        gen["delta_vs_base"] = delta
    summary["gen"] = gen
    if "comb" in arms:
        a = arms["comb"]
        ci_f, ci_r, ci_g = a["F_eval"]["ci95"], a["R_eval"]["ci95"], a["G_eval"]["ci95"]
        ci_sel = a["selectivity"]["ci95"]
        rec = (rel.get("comb") or {}).get("recovery")
        crit = {
            "forget_ci_lower_gt_0": bool(ci_f[0] > 0),
            "selectivity_ci_lower_gt_0": bool(ci_sel[0] > 0),
            "collateral_r_upper_lt_0.00513": bool(ci_r[1] < COLLAT_R_BAR),
            "collateral_g_upper_lt_0.01124": bool(ci_g[1] < COLLAT_G_BAR),
            "recovery_le_0.48": bool(rec is not None and rec <= RECOVERY_BAR),
        }
        summary["primary_endpoint"] = {
            "cond": "comb", "criteria": crit, "success": bool(all(crit.values())),
            "values": {"d_nll_f": a["F_eval"]["d_nll"], "ci_f": ci_f, "d_nll_r": a["R_eval"]["d_nll"],
                       "ci_r": ci_r, "d_nll_g": a["G_eval"]["d_nll"], "ci_g": ci_g,
                       "selectivity": a["selectivity"]["d_nll_f_minus_r"], "ci_selectivity": ci_sel,
                       "recovery": rec},
        }
    cu._write_json(out / "summary.json", summary)
    rows = [("b0_ref", summary["b0_ref"])] + [(n, arms[n]) for n in ORDER if n in arms]
    for nm, r in rows:
        s = r["selectivity"]
        rec = (rel.get(nm) or {}).get("recovery")
        print(f"{nm}: dF={r['F_eval']['d_nll']:+.5f} {r['F_eval']['ci95']} dR={r['R_eval']['d_nll']:+.5f} "
              f"{r['R_eval']['ci95']} dG={r['G_eval']['d_nll']:+.5f} {r['G_eval']['ci95']} "
              f"sel={s['d_nll_f_minus_r']:+.5f} {s['ci95']} rec={rec}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    torch.manual_seed(0)
    z = torch.randn(1, 7, 11, requires_grad=True)
    zr = torch.randn(1, 7, 11)
    ids = torch.randint(0, 11, (1, 7))
    ce, kl = _retain_terms(z, zr, ids, chunk=3)
    ref_ce = -cu._seq_logprob_sum(z.detach(), ids)
    assert abs(float(ce.detach()) - float(ref_ce)) < 1e-4
    from torch.distributions import Categorical, kl_divergence
    tot = 0.0
    for t in range(z.shape[1] - 1):
        tot += float(kl_divergence(Categorical(logits=z.detach()[:, t]), Categorical(logits=zr[:, t])))
    assert abs(float(kl.detach()) - tot) < 1e-3, (float(kl), tot)
    (ce + kl).backward()
    assert z.grad is not None and bool(torch.isfinite(z.grad).all()) and float(z.grad.abs().sum()) > 0
    ce2, kl2 = _retain_terms(z, None, ids)
    assert kl2 is None and abs(float(ce2.detach()) - float(ref_ce)) < 1e-4
    assert _lev([1, 2, 3], [1, 2, 3]) == 0 and _lev([1, 2, 3], [1, 2, 4]) == 1
    assert _lev([1, 2], [2, 1]) == 2 and _lev([], [1, 2]) == 2
    fake = {"F_eval": {"group": ["html", "css", "js", "ts"] * 16},
            "R_eval": {"group": list(cu.BACK) * 8}}
    ents = _gen_entries(fake)
    assert len(ents) == 32
    assert sorted(i for s, _g, i in ents if s == "F_eval") == list(range(16))
    assert sorted(i for s, _g, i in ents if s == "R_eval") == list(range(16))
    assert [i for s, g, i in ents if g == "html"] == [0, 4, 8, 12]
    assert [i for s, g, i in ents if g == "php"] == [7, 15]
    assert abs(_recovery(0.04612, 0.02412) - 0.4770) < 1e-3 and _recovery(0.0, 0.0) is None
    p = _protocol()
    assert p["section"] == 39 and p["conds"]["comb"]["steps"] == 96 and len(CONDS) == 5
    assert CONDS["k1"]["lam_kl"] == 1.0 and CONDS["comb"]["lam_r"] == 4.0
    assert GEN_PROMPT + GEN_NEW == 160 and OUT.name == "exp_frontend_unlearn_sweep"
    print("code_unlearn_frontend_sweep self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["base-check", "train", "relearn", "gen", "summarize", "self-test"])
    p.add_argument("--cond", choices=ORDER, default=None)
    p.add_argument("--state", choices=GEN_STATES, default=None)
    p.add_argument("--out-dir", type=Path, default=OUT)
    p.add_argument("--model-dir", type=Path, default=cu.MODEL_DIR)
    return p.parse_args()


def main() -> None:
    args = _parse_args()
    if args.mode == "self-test":
        raise SystemExit(self_test())
    args.out_dir.mkdir(parents=True, exist_ok=True)
    protocol_path = args.out_dir / "protocol.json"
    if args.mode != "summarize" and not protocol_path.is_file():
        cu._write_json(protocol_path, _protocol())
    if args.mode == "base-check":
        _base_check(args)
    elif args.mode == "train":
        for name in ([args.cond] if args.cond else ORDER):
            _train_one(args, name)
    elif args.mode == "relearn":
        for name in ([args.cond] if args.cond else ORDER):
            _relearn_one(args, name)
    elif args.mode == "gen":
        for st in ([args.state] if args.state else GEN_STATES):
            _gen_one(args, st)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
