#!/usr/bin/env python3
"""§44 k2 的再学习 recovery 结算（§39 第四门）+ λ_kl 继续外推一档 k3（λ_kl=3）（L6，预注册，探索性）。

在 §38–§43 的同一模型（Qwen/Qwen2.5-Coder-0.5B base）、同一批 256-token 块与同一 fp32
评估口径上：

  A. 对 §43 的 k2 真实适配器（exp_frontend_unlearn_axes/adapters/k2）与 k2 预测适配器
     （.../pred_adapters/k2）各跑一次 §38/§39 同协议再学习（fresh LoRA、F_relearn 前 10
     块 CE 10 步、评 F_eval），算 recovery = 1 − (F_eval_after_relearn − base_F) / ΔF，
     与 §39 第四门 recovery ≤ 0.48 对照（描述性结算）。
  B. 新条件 k3（lam_kl=3.0、lam_r=1.0、48 步）照 §39 `_train_one` 协议真实训练；
     用 §43 之后的 12 点池（b0,k1,r4,r025,s96,comb,m2,k05,t3,e8,s72,k2）做同 4 特征仿射
     权重 w = f_new @ pinv(F12)（sum w = 1）预测 delta，写 pred_adapters/k3 并 fp32 评
     F/R/G。主终点（确认性，仅 k3）：cos ≥ 0.9 且 rel ≤ 0.5。

用法：
  python3 scripts/code_unlearn_axes2_probe.py relearn --target k2|k2p
  python3 scripts/code_unlearn_axes2_probe.py train --cond k3
  python3 scripts/code_unlearn_axes2_probe.py predict
  python3 scripts/code_unlearn_axes2_probe.py eval-pred --cond k3
  python3 scripts/code_unlearn_axes2_probe.py summarize
  python3 scripts/code_unlearn_axes2_probe.py self-test
"""

from __future__ import annotations

import argparse
import math
import sys
import time
from pathlib import Path

import numpy as np
import torch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import code_unlearn_frontend as cu  # noqa: E402
import code_unlearn_frontend_sweep as sw  # noqa: E402
import code_unlearn_delta_probe as dp  # noqa: E402

OUT = cu.DATA_DIR / "exp_frontend_unlearn_axes2"
OUT43 = cu.DATA_DIR / "exp_frontend_unlearn_axes"
OUT42 = cu.DATA_DIR / "exp_frontend_unlearn_interp2"
OUT41 = cu.DATA_DIR / "exp_frontend_unlearn_interp"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
DELTA_OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
D_EXPECTED = 4399104
NEW = {"k3": {"lam_kl": 3.0, "lam_r": 1.0, "steps": 48}}
ORDER = ["k3"]
POOL12 = ["b0", "k1", "r4", "r025", "s96", "comb", "m2", "k05", "t3", "e8", "s72", "k2"]
POOL_CONDS = {
    "b0": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 48},
    "k1": {"lam_kl": 1.0, "lam_r": 1.0, "steps": 48},
    "r4": {"lam_kl": 0.0, "lam_r": 4.0, "steps": 48},
    "r025": {"lam_kl": 0.0, "lam_r": 0.25, "steps": 48},
    "s96": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 96},
    "comb": {"lam_kl": 1.0, "lam_r": 4.0, "steps": 96},
    "m2": {"lam_kl": 0.0, "lam_r": 2.0, "steps": 48},
    "k05": {"lam_kl": 0.5, "lam_r": 1.0, "steps": 48},
    "t3": {"lam_kl": 1.0 / 3.0, "lam_r": 2.0 ** (2.0 / 3.0), "steps": 48},
    "e8": {"lam_kl": 0.0, "lam_r": 8.0, "steps": 48},
    "s72": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 72},
    "k2": {"lam_kl": 2.0, "lam_r": 1.0, "steps": 48},
}
RECOVERY_TARGETS = {
    "k2": {"adapter": OUT43 / "adapters" / "k2", "kind": "true"},
    "k2p": {"adapter": OUT43 / "pred_adapters" / "k2", "kind": "pred"},
}
SPLITS = ["F_eval", "R_eval", "G_eval"]
COS_BAR = 0.9
REL_BAR = 0.5
COLLAT_R_BAR = 0.00513
COLLAT_G_BAR = 0.01124
RECOVERY_BAR = 0.48


def _protocol() -> dict:
    return {
        "section": 44,
        "part_a": "relearn (same §38/§39 protocol: fresh LoRA, F_relearn first 10 blocks CE 10 steps, eval F_eval) "
                  "on §43 k2 true adapter and k2 predicted adapter; recovery = 1 - (F_after - base_F) / dF vs "
                  "§39 gate 4 recovery <= 0.48 (descriptive settlement)",
        "part_b": {"new_cond": dict(NEW["k3"]),
                   "pool12": {"names": POOL12, "conds": {k: dict(v) for k, v in POOL_CONDS.items()}},
                   "prediction": "F12 = 12x4 feature matrix (rank 4); w = f_new @ pinv(F12), sum(w)=1; "
                                 "u_hat = sum_c w_c u_c; x0+u_hat written as peft adapter and evaluated fp32",
                   "primary_endpoint": "k3 only: cos(u_hat_k3, u_true_k3) >= 0.9 AND rel_k3 <= 0.5"},
        "baseline_F_eval_nll": 1.27357,
        "note": "pre-registered before any §44 relearn / training / prediction / evaluation compute",
    }


def _feat(lam_kl: float, lam_r: float, steps: int) -> np.ndarray:
    return np.asarray([1.0, lam_kl, math.log2(lam_r), math.log2(steps / 48.0)], dtype=np.float64)


def _pool_feat(name: str) -> np.ndarray:
    c = POOL_CONDS[name]
    return _feat(c["lam_kl"], c["lam_r"], c["steps"])


def _feat12() -> np.ndarray:
    return np.stack([_pool_feat(n) for n in POOL12])


def _affine_weights(F: np.ndarray, f: np.ndarray) -> np.ndarray:
    return f @ np.linalg.pinv(F)


def _cos64(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b)))


def _pool_adapter_dir(name: str) -> Path:
    if name in ("s72", "k2"):
        return OUT43 / "adapters" / name
    if name in ("t3", "e8"):
        return OUT42 / "adapters" / name
    if name in ("m2", "k05"):
        return OUT41 / "adapters" / name
    return dp._adapter_dir(name)


def _load_pool():
    meta = cu._load_json(DELTA_OUT / "meta.json")
    x0 = np.load(DELTA_OUT / "x0.npy").astype(np.float64)
    if x0.size != D_EXPECTED:
        raise SystemExit("unexpected x0 size")
    us = []
    for n in POOL12:
        vec, _sh = dp._load_flat(_pool_adapter_dir(n), meta["keys"], meta["shapes"])
        us.append(vec.astype(np.float64) - x0)
    return x0, np.stack(us), meta


# ---------------------------------------------------------------- relearn


def _relearn_from(args, tag: str, adapter_dir: Path) -> None:
    from peft import PeftModel, get_peft_model

    out = args.out_dir
    blocks = sw._blocks()
    ids_f = blocks["F_relearn"]["ids"]
    base = cu._load_base(args, torch.bfloat16)
    m = PeftModel.from_pretrained(base, str(adapter_dir))
    base = m.merge_and_unload()
    torch.manual_seed(cu.SEED)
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
        loss = -cu._seq_logprob_sum(logits, ids) / (cu.BLOCK - 1)
        del logits
        loss.backward()
        opt.step()
        losses.append(float(loss.detach()))
    radapter = out / f"relearn_{tag}_adapter"
    model.save_pretrained(str(radapter))
    del model, opt, params
    cu._trim()
    ev_model = cu._fp32_model_with(args, adapters=[adapter_dir, radapter])
    ev = cu._eval_suite(ev_model, blocks, ["F_eval"])
    cu._write_json(out / f"relearn_{tag}.json", {
        "target": tag, "adapter_src": adapter_dir.name, "steps": cu.RELEARN_STEPS, "lr": cu.RELEARN_LR,
        "train_loss_first": losses[0], "train_loss_last": losses[-1],
        "elapsed_sec": time.time() - started, "F_eval": ev["F_eval"],
    })
    print(f"relearn {tag} ok: train {losses[0]:.4f}->{losses[-1]:.4f} F_eval {ev['F_eval']['nll']:.5f}", flush=True)
    del ev_model
    cu._trim()


# ---------------------------------------------------------------- train / predict / eval-pred


def _train(args, name: str) -> None:
    sw.CONDS[name] = dict(NEW[name])
    sw._train_one(args, name)


def _loo(F: np.ndarray, U: np.ndarray) -> dict:
    rec = {}
    for i, n in enumerate(POOL12):
        idx = [j for j in range(len(POOL12)) if j != i]
        w = F[i] @ np.linalg.pinv(F[idx])
        pred = w @ U[idx]
        cos = _cos64(pred, U[i])
        rel = float(np.linalg.norm(pred - U[i]) / np.linalg.norm(U[i]))
        rec[n] = {"cos": cos, "rel_l2": rel, "ok": bool(cos >= COS_BAR and rel <= REL_BAR)}
    return rec


def _predict(args) -> None:
    out = args.out_dir
    x0, U12, meta = _load_pool()
    F12 = _feat12()
    rec = {"section": 44, "rank_F12": int(np.linalg.matrix_rank(F12)), "D": int(x0.size), "new": {}}
    for name in ORDER:
        spec = NEW[name]
        f = _feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
        w = _affine_weights(F12, f)
        pred = np.tensordot(w, U12, axes=(0, 0))
        rec["new"][name] = {"lam_kl": spec["lam_kl"], "lam_r": spec["lam_r"], "steps": spec["steps"],
                            "feature": [float(v) for v in f],
                            "weights": {POOL12[k]: float(w[k]) for k in range(len(POOL12))},
                            "weight_sum": float(w.sum()),
                            "pred_norm": float(np.linalg.norm(pred))}
        dp._write_adapter(out / "pred_adapters" / name, (x0 + pred).astype(np.float32),
                          meta["keys"], meta["shapes"], dp._adapter_dir("k1"))
        print(f"predict {name}: w={[round(float(v), 3) for v in w]} "
              f"||pred||={rec['new'][name]['pred_norm']:.3f}", flush=True)
    rec["loo12"] = _loo(F12, U12)
    cu._write_json(out / "prediction.json", rec)
    for n, r in rec["loo12"].items():
        print(f"loo12 {n}: cos={r['cos']:.4f} rel={r['rel_l2']:.4f} ok={r['ok']}", flush=True)


def _eval_pred(args, name: str) -> None:
    out = args.out_dir
    adir = out / "pred_adapters" / name
    if not (adir / "adapter_model.safetensors").is_file():
        raise SystemExit(f"missing predicted adapter: {adir}")
    blocks = torch.load(cu.OUT_DIR / "blocks.pt", weights_only=False)
    t0 = time.time()
    model = cu._fp32_model_with(args, adapters=[adir])
    ev = cu._eval_suite(model, blocks, SPLITS)
    el = time.time() - t0
    rec = {"cond": name, "elapsed_sec": el, "splits": {
        sp: {"nll": ev[sp]["nll"], "ppl": ev[sp]["ppl"], "per_block_nll": ev[sp]["per_block_nll"],
             "per_group": ev[sp]["per_group"]}
        for sp in SPLITS}}
    cu._write_json(out / f"pred_{name}_eval.json", rec)
    print(f"pred eval {name} ok: F {ev['F_eval']['nll']:.5f} R {ev['R_eval']['nll']:.5f} "
          f"G {ev['G_eval']['nll']:.5f} ({el:.0f}s)", flush=True)
    del model
    cu._trim()


# ---------------------------------------------------------------- summarize


def _gate3(a: dict) -> dict:
    cf, cr, cg = a["F_eval"]["ci95"], a["R_eval"]["ci95"], a["G_eval"]["ci95"]
    cs = a["selectivity"]["ci95"]
    crit = {"forget_ci_lower_gt_0": bool(cf[0] > 0),
            "selectivity_ci_lower_gt_0": bool(cs[0] > 0),
            "collateral_r_upper_lt_bar": bool(cr[1] < COLLAT_R_BAR),
            "collateral_g_upper_lt_bar": bool(cg[1] < COLLAT_G_BAR)}
    return {"criteria": crit, "all_true": bool(all(crit.values())),
            "note": "descriptive only; §39 gates 1-3 (no recovery in this helper)"}


def _settle(args) -> dict:
    """k2 的 recovery 与 §39 四门结算（描述性）。"""
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    s43 = cu._load_json(OUT43 / "summary.json")
    outd = {}
    for tag in RECOVERY_TARGETS:
        rj = cu._load_json(out / f"relearn_{tag}.json")
        d_rel = float(rj["F_eval"]["nll"] - base["F_eval"]["nll"])
        if tag == "k2":
            dF = float(s43["arms_true"]["k2"]["F_eval"]["d_nll"])
            g13 = s43["gates_descriptive"]["k2"]["true"]["criteria"]
        else:
            dF = float(s43["arms_pred"]["k2"]["F_eval"]["d_nll"])
            g13 = s43["gates_descriptive"]["k2"]["pred"]["criteria"]
        rec = float(1.0 - d_rel / dF)
        outd[tag] = {"recovery": rec, "d_relearn": d_rel, "dF": dF,
                     "F_eval_nll_after_relearn": float(rj["F_eval"]["nll"]),
                     "train_loss_first": rj["train_loss_first"], "train_loss_last": rj["train_loss_last"],
                     "elapsed_sec": rj["elapsed_sec"],
                     "gate4_recovery_le_bar": bool(rec <= RECOVERY_BAR),
                     "gates1_3": g13,
                     "four_gate_pass": bool(all(g13.values()) and rec <= RECOVERY_BAR)}
    return outd


def _summarize(args) -> None:
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    pred_info = cu._load_json(out / "prediction.json")
    x0, U12, meta = _load_pool()
    keys, shapes = meta["keys"], meta["shapes"]
    F12 = _feat12()
    delta_level, arms_true, arms_pred, compare, gates = {}, {}, {}, {}, {}
    U13 = [U12[k] for k in range(len(POOL12))]
    for name in ORDER:
        xvec, _sh = dp._load_flat(out / "adapters" / name, keys, shapes)
        u = xvec.astype(np.float64) - x0
        U13.append(u)
        f = _feat(NEW[name]["lam_kl"], NEW[name]["lam_r"], NEW[name]["steps"])
        w = _affine_weights(F12, f)
        pred = np.tensordot(w, U12, axes=(0, 0))
        nu = float(np.linalg.norm(u))
        cos, rel = _cos64(pred, u), float(np.linalg.norm(pred - u) / nu)
        delta_level[name] = {
            "true_norm": nu, "pred_norm": float(np.linalg.norm(pred)),
            "cos_affine": cos, "rel_affine": rel,
            "cos_true_to_pool": {POOL12[k]: _cos64(u, U12[k]) for k in range(len(POOL12))},
            "ok_affine": bool(cos >= COS_BAR and rel <= REL_BAR)}
        tr = cu._arm_summary(name, base, cu._load_json(out / f"{name}_eval.json"))
        prj = cu._load_json(out / f"pred_{name}_eval.json")
        pr = cu._arm_summary("pred_" + name, base, prj["splits"] if "splits" in prj else prj)
        arms_true[name], arms_pred[name] = tr, pr
        cmp_ = {}
        for sp in SPLITS:
            dt, dp_ = float(tr[sp]["d_nll"]), float(pr[sp]["d_nll"])
            cmp_[sp] = {"true_d_nll": dt, "true_ci95": tr[sp]["ci95"],
                        "pred_d_nll": dp_, "pred_ci95": pr[sp]["ci95"],
                        "abs_diff": float(dp_ - dt),
                        "rel_err_vs_true": float(abs(dp_ - dt) / abs(dt)) if dt != 0 else None,
                        "sign_match": bool((dp_ > 0) == (dt > 0))}
        compare[name] = cmp_
        gates[name] = {"true": _gate3(tr), "pred": _gate3(pr)}
    pca13 = dp._pca_report(np.stack(U13))
    um = np.mean(np.stack(U13), axis=0)
    common13 = {"mean_update_norm": float(np.linalg.norm(um)),
                "energy_share": float(np.dot(um, um) / np.mean([np.dot(v, v) for v in U13]))}
    settlement = _settle(args)
    ok = bool(delta_level["k3"]["ok_affine"])
    summary = {
        "section": 44,
        "primary": {"point": "k3", "cos": delta_level["k3"]["cos_affine"],
                    "rel_l2": delta_level["k3"]["rel_affine"], "success": ok},
        "delta_level": delta_level, "prediction_weights": {n: pred_info["new"][n]["weights"] for n in ORDER},
        "loo12_descriptive": pred_info.get("loo12"),
        "arms_true": arms_true, "arms_pred": arms_pred, "compare": compare, "gates_descriptive": gates,
        "recovery_settlement": settlement, "pca13": pca13, "common13": common13,
    }
    cu._write_json(out / "summary.json", summary)
    print(f"primary k3: cos={summary['primary']['cos']:.4f} rel={summary['primary']['rel_l2']:.4f} "
          f"success={ok}", flush=True)
    for n in ORDER:
        d = delta_level[n]
        c = compare[n]
        print(f"{n}: ||u||={d['true_norm']:.4f} ||uhat||={d['pred_norm']:.4f} | "
              f"true F {c['F_eval']['true_d_nll']:+.5f} R {c['R_eval']['true_d_nll']:+.5f} "
              f"G {c['G_eval']['true_d_nll']:+.5f} | pred F {c['F_eval']['pred_d_nll']:+.5f} "
              f"R {c['R_eval']['pred_d_nll']:+.5f} G {c['G_eval']['pred_d_nll']:+.5f}", flush=True)
    for tag, v in settlement.items():
        print(f"settle {tag}: recovery={v['recovery']:.4f} gate4={v['gate4_recovery_le_bar']} "
              f"gates1_3={v['gates1_3']} four={v['four_gate_pass']}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    f_k2 = _pool_feat("k2")
    f_k3 = _feat(**NEW["k3"])
    assert np.allclose(f_k2, [1.0, 2.0, 0.0, 0.0]) and np.allclose(f_k3, [1.0, 3.0, 0.0, 0.0])
    assert np.allclose(_pool_feat("s72"), [1.0, 0.0, 0.0, math.log2(1.5)])
    F12 = _feat12()
    assert F12.shape == (12, 4) and np.linalg.matrix_rank(F12) == 4 and len(POOL12) == 12
    w = _affine_weights(F12, f_k3)
    assert abs(float(w.sum()) - 1.0) < 1e-9 and np.allclose(w @ F12, f_k3)
    assert set(RECOVERY_TARGETS) == {"k2", "k2p"} and RECOVERY_TARGETS["k2p"]["kind"] == "pred"
    assert ORDER == ["k3"] and OUT.name == "exp_frontend_unlearn_axes2" and RECOVERY_BAR == 0.48
    p = _protocol()
    assert p["section"] == 44 and p["part_b"]["new_cond"]["lam_kl"] == 3.0 and len(p["part_b"]["pool12"]["names"]) == 12
    print("code_unlearn_axes2_probe self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["relearn", "train", "predict", "eval-pred", "summarize", "self-test"])
    p.add_argument("--target", choices=list(RECOVERY_TARGETS), default=None)
    p.add_argument("--cond", choices=ORDER, default=None)
    p.add_argument("--out-dir", type=Path, default=OUT)
    p.add_argument("--model-dir", type=Path, default=cu.MODEL_DIR)
    return p.parse_args()


def main() -> None:
    args = _parse_args()
    if args.mode == "self-test":
        raise SystemExit(self_test())
    args.out_dir.mkdir(parents=True, exist_ok=True)
    if args.mode != "summarize" and not (args.out_dir / "protocol.json").is_file():
        cu._write_json(args.out_dir / "protocol.json", _protocol())
    if args.mode == "relearn":
        for tag in ([args.target] if args.target else list(RECOVERY_TARGETS)):
            _relearn_from(args, tag, RECOVERY_TARGETS[tag]["adapter"])
    elif args.mode == "train":
        for name in ([args.cond] if args.cond else ORDER):
            _train(args, name)
    elif args.mode == "predict":
        _predict(args)
    elif args.mode == "eval-pred":
        for name in ([args.cond] if args.cond else ORDER):
            _eval_pred(args, name)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
