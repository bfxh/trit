#!/usr/bin/env python3
"""§41 插值区 delta 生成检验：两个新超参点（m2: lam_r=2；k05: lam_kl=0.5）的真实训练与 6 点仿射预测（L6，预注册，探索性）。

在 §38 / §39 的同一模型（Qwen/Qwen2.5-Coder-0.5B base）、同一批 256-token 块与同一
fp32 评估口径上：

  1. 真实训练两个新条件（同 §39 `_train_one` 协议，种子 20270101，48 步）：
       m2 : lam_kl=0.0, lam_r=2.0, 48 步  -> 特征 (1, 0, 1, 0)  = b0 与 r4 的中点
       k05: lam_kl=0.5, lam_r=1.0, 48 步  -> 特征 (1, 0.5, 0, 0) = b0 与 k1 的中点
     每个新适配器做同 §38 协议的再学习（fresh LoRA，F_relearn 前 10 块 CE 10 步，评 F_eval）。
  2. 预测（不重训）：用 §38 / §39 的 6 个 update 池（u_c = x_c - x0）与同一特征映射
     f = (1, lam_kl, log2 lam_r, log2(steps/48))，全样本仿射权重 w = f_new @ pinv(F6)
     （sum w = 1），预测 delta u_hat = sum_c w_c u_c；写为 peft 适配器
     x0 + u_hat（pred_adapters/{m2,k05}），fp32 评 F_eval / R_eval / G_eval。
     次要预测器（描述性）：相邻中点 0.5 (u_b0 + u_r4) / 0.5 (u_b0 + u_k1)。
  3. 主终点：两个新点都满足 cos(u_hat, u_true) >= 0.9 且 rel = ||u_hat-u_true||/||u_true|| <= 0.5。

用法：
  python3 scripts/code_unlearn_interp_probe.py train --cond m2|k05
  python3 scripts/code_unlearn_interp_probe.py relearn --cond m2|k05
  python3 scripts/code_unlearn_interp_probe.py predict
  python3 scripts/code_unlearn_interp_probe.py eval-pred --cond m2|k05
  python3 scripts/code_unlearn_interp_probe.py summarize
  python3 scripts/code_unlearn_interp_probe.py self-test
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

OUT = cu.DATA_DIR / "exp_frontend_unlearn_interp"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
DELTA_OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
D_EXPECTED = 4399104
NEW = {
    "m2": {"lam_kl": 0.0, "lam_r": 2.0, "steps": 48},
    "k05": {"lam_kl": 0.5, "lam_r": 1.0, "steps": 48},
}
ORDER = ["m2", "k05"]
CONDS6 = {
    "b0": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 48},
    "k1": {"lam_kl": 1.0, "lam_r": 1.0, "steps": 48},
    "r4": {"lam_kl": 0.0, "lam_r": 4.0, "steps": 48},
    "r025": {"lam_kl": 0.0, "lam_r": 0.25, "steps": 48},
    "s96": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 96},
    "comb": {"lam_kl": 1.0, "lam_r": 4.0, "steps": 96},
}
ORDER6 = ["b0", "k1", "r4", "r025", "s96", "comb"]
MID = {"m2": ("b0", "r4"), "k05": ("b0", "k1")}
SPLITS = ["F_eval", "R_eval", "G_eval"]
COS_BAR = 0.9
REL_BAR = 0.5
COLLAT_R_BAR = 0.00513
COLLAT_G_BAR = 0.01124
RECOVERY_BAR = 0.48


def _protocol() -> dict:
    return {
        "section": 41,
        "question": "can the 6-point affine map (features: 1, lam_kl, log2 lam_r, log2(steps/48)) "
                    "generate the delta of an unseen hyperparameter point in the interior (interpolation)?",
        "new_conds": {k: dict(v) for k, v in NEW.items()},
        "reuses": {
            "model": "Qwen/Qwen2.5-Coder-0.5B base; same as §38/§39",
            "blocks": "exp_frontend_unlearn/blocks.pt (identical file; no re-prepare)",
            "pool6": "exp_frontend_unlearn/arm_a_adapter (b0) + exp_frontend_unlearn_sweep/adapters/"
                     "{k1,r4,r025,s96,comb}; read-only",
            "x0": "exp_frontend_unlearn_delta_probe/x0.npy (§40 re-initialised shared LoRA init)",
            "base_eval": "exp_frontend_unlearn_sweep/base_eval.json",
        },
        "training": "same as §39 _train_one: LoRA r=8/alpha=16 (7 projections), AdamW lr 2e-4 wd 0, "
                    "bf16 weights + autocast bf16 forward, gradient checkpointing, 48 steps, "
                    "step s uses F_train[s] + R_train[s], seed 20270101, fp32 eval",
        "features": ["intercept", "lam_kl", "log2(lam_r)", "log2(steps/48)"],
        "prediction": "F6 = 6x4 feature matrix (rank 4); for each new point j: w_j = f_j @ pinv(F6), "
                      "sum(w)=1; u_hat_j = sum_c w_jc u_c with u_c = x_c - x0; x0+u_hat written as "
                      "peft adapter and evaluated fp32 on F_eval / R_eval / G_eval; "
                      "secondary (descriptive) predictor: neighbour midpoint 0.5*(u_b0+u_r4) / 0.5*(u_b0+u_k1)",
        "primary_endpoint": "BOTH new points: cos(u_hat_j, u_true_j) >= 0.9 AND "
                            "rel_j = ||u_hat_j - u_true_j|| / ||u_true_j|| <= 0.5",
        "secondary_endpoints": "delta-level: norms, cos, rel, cos to the 6 pool arms, midpoint predictor cos/rel, "
                               "8-point centered PCA; true new arms: dNLL F/R/G with block bootstrap CI, selectivity, "
                               "per-language buckets, §39 four-gate descriptive check (incl. relearn recovery); "
                               "predicted adapters: dNLL F/R/G CI vs true new arms (sign, rel err, abs diff)",
        "note": "pre-registered before any §41 training / prediction / evaluation compute",
    }


def _feat(lam_kl: float, lam_r: float, steps: int) -> np.ndarray:
    return np.asarray([1.0, lam_kl, math.log2(lam_r), math.log2(steps / 48.0)], dtype=np.float64)


def _feat6() -> np.ndarray:
    return np.stack([_feat(CONDS6[n]["lam_kl"], CONDS6[n]["lam_r"], CONDS6[n]["steps"]) for n in ORDER6])


def _affine_weights(F6: np.ndarray, f: np.ndarray) -> np.ndarray:
    return f @ np.linalg.pinv(F6)


def _cos64(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b)))


def _load_pool():
    meta = cu._load_json(DELTA_OUT / "meta.json")
    x0 = np.load(DELTA_OUT / "x0.npy").astype(np.float64)
    U = np.load(DELTA_OUT / "updates.npy").astype(np.float64)
    if x0.size != D_EXPECTED or U.shape != (len(ORDER6), D_EXPECTED):
        raise SystemExit("unexpected delta pool shapes")
    return x0, U, meta


# ---------------------------------------------------------------- predict


def _predict(args) -> None:
    out = args.out_dir
    x0, U, meta = _load_pool()
    F6 = _feat6()
    rec = {"section": 41, "rank_F6": int(np.linalg.matrix_rank(F6)), "D": int(x0.size), "new": {}}
    for name in ORDER:
        spec = NEW[name]
        f = _feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
        w = _affine_weights(F6, f)
        pred = np.tensordot(w, U, axes=(0, 0))
        i, j = (ORDER6.index(m) for m in MID[name])
        mid = 0.5 * (U[i] + U[j])
        cos_pm = _cos64(pred, mid)
        rec["new"][name] = {
            "lam_kl": spec["lam_kl"], "lam_r": spec["lam_r"], "steps": spec["steps"],
            "feature": [float(v) for v in f],
            "weights": {ORDER6[k]: float(w[k]) for k in range(len(ORDER6))},
            "weight_sum": float(w.sum()),
            "pred_norm": float(np.linalg.norm(pred)), "mid_norm": float(np.linalg.norm(mid)),
            "cos_pred_vs_mid": cos_pm,
            "mid_weights": {MID[name][0]: 0.5, MID[name][1]: 0.5},
        }
        adir = out / "pred_adapters" / name
        dp._write_adapter(adir, (x0 + pred).astype(np.float32), meta["keys"], meta["shapes"],
                          dp._adapter_dir("k1"))
        print(f"predict {name}: w={ {k: round(float(w[k]), 3) for k in range(len(ORDER6))} } "
              f"||pred||={rec['new'][name]['pred_norm']:.3f} cos(pred,mid)={cos_pm:.4f}", flush=True)
    cu._write_json(out / "prediction.json", rec)


# ---------------------------------------------------------------- train / relearn / eval-pred


def _train(args, name: str) -> None:
    sw.CONDS[name] = dict(NEW[name])
    sw._train_one(args, name)


def _relearn(args, name: str) -> None:
    sw._relearn_one(args, name)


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


def _gate_desc(a: dict, rec=None) -> dict:
    cf, cr, cg = a["F_eval"]["ci95"], a["R_eval"]["ci95"], a["G_eval"]["ci95"]
    cs = a["selectivity"]["ci95"]
    crit = {"forget_ci_lower_gt_0": bool(cf[0] > 0),
            "selectivity_ci_lower_gt_0": bool(cs[0] > 0),
            "collateral_r_upper_lt_bar": bool(cr[1] < COLLAT_R_BAR),
            "collateral_g_upper_lt_bar": bool(cg[1] < COLLAT_G_BAR)}
    if rec is not None:
        crit["recovery_le_0.48"] = bool(rec <= RECOVERY_BAR)
    return {"criteria": crit, "all_true": bool(all(crit.values())),
            "recovery": rec, "note": "descriptive only; §39 gate set, not a §41 endpoint"}


def _summarize(args) -> None:
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    pred_info = cu._load_json(out / "prediction.json")
    x0, U, meta = _load_pool()
    keys, shapes = meta["keys"], meta["shapes"]
    F6 = _feat6()
    delta_level, arms_true, arms_pred, compare, gates = {}, {}, {}, {}, {}
    U8 = [U[k] for k in range(len(ORDER6))]
    for name in ORDER:
        xvec, _sh = dp._load_flat(out / "adapters" / name, keys, shapes)
        u = xvec.astype(np.float64) - x0
        U8.append(u)
        f = _feat(NEW[name]["lam_kl"], NEW[name]["lam_r"], NEW[name]["steps"])
        w = _affine_weights(F6, f)
        pred = np.tensordot(w, U, axes=(0, 0))
        i, j = (ORDER6.index(m) for m in MID[name])
        mid = 0.5 * (U[i] + U[j])
        nu = float(np.linalg.norm(u))
        dl = {
            "true_norm": nu, "pred_norm": float(np.linalg.norm(pred)),
            "cos_affine": _cos64(pred, u),
            "rel_affine": float(np.linalg.norm(pred - u) / nu),
            "cos_mid": _cos64(mid, u), "rel_mid": float(np.linalg.norm(mid - u) / nu),
            "cos_true_to_pool": {ORDER6[k]: _cos64(u, U[k]) for k in range(len(ORDER6))},
            "ok_affine": bool(_cos64(pred, u) >= COS_BAR and float(np.linalg.norm(pred - u) / nu) <= REL_BAR),
        }
        delta_level[name] = dl
        tr = cu._arm_summary(name, base, cu._load_json(out / f"{name}_eval.json"))
        prj = cu._load_json(out / f"pred_{name}_eval.json")
        pr = cu._arm_summary("pred_" + name, base, prj["splits"] if "splits" in prj else prj)
        arms_true[name] = tr
        arms_pred[name] = pr
        cmp_ = {}
        for sp in SPLITS:
            dt, dp_ = float(tr[sp]["d_nll"]), float(pr[sp]["d_nll"])
            cmp_[sp] = {"true_d_nll": dt, "true_ci95": tr[sp]["ci95"],
                        "pred_d_nll": dp_, "pred_ci95": pr[sp]["ci95"],
                        "abs_diff": float(dp_ - dt),
                        "rel_err_vs_true": float(abs(dp_ - dt) / abs(dt)) if dt != 0 else None,
                        "sign_match": bool((dp_ > 0) == (dt > 0))}
        compare[name] = cmp_
        rp = out / f"relearn_{name}.json"
        rec = None
        if rp.is_file() and tr["F_eval"]["d_nll"] != 0:
            rj = cu._load_json(rp)
            d_rel = float(rj["F_eval"]["nll"] - base["F_eval"]["nll"])
            rec = float(1.0 - d_rel / tr["F_eval"]["d_nll"])
            rec_dict = {"recovery": rec, "train_loss_first": rj["train_loss_first"],
                        "train_loss_last": rj["train_loss_last"], "F_eval_nll_after_relearn": rj["F_eval"]["nll"],
                        "d_relearn": d_rel}
        else:
            rec_dict = None
        gates[name] = {"true": _gate_desc(tr, rec), "pred": _gate_desc(pr), "relearn": rec_dict}
    pca8 = dp._pca_report(np.stack(U8))
    um = np.mean(np.stack(U8), axis=0)
    common8 = {"mean_update_norm": float(np.linalg.norm(um)),
               "energy_share": float(np.dot(um, um) / np.mean([np.dot(v, v) for v in U8]))}
    n_ok = int(sum(int(delta_level[n]["ok_affine"]) for n in ORDER))
    summary = {
        "section": 41,
        "primary": {"points": {n: {"cos": delta_level[n]["cos_affine"], "rel_l2": delta_level[n]["rel_affine"],
                                   "ok": delta_level[n]["ok_affine"]} for n in ORDER},
                    "n_ok": n_ok, "success": bool(n_ok == len(ORDER))},
        "delta_level": delta_level, "prediction_weights": {n: pred_info["new"][n]["weights"] for n in ORDER},
        "arms_true": arms_true, "arms_pred": arms_pred, "compare": compare, "gates_descriptive": gates,
        "pca8": pca8, "common8": common8,
    }
    cu._write_json(out / "summary.json", summary)
    print(f"primary: n_ok={n_ok}/2 success={summary['primary']['success']}", flush=True)
    for n in ORDER:
        d = delta_level[n]
        print(f"{n}: cos={d['cos_affine']:.4f} rel={d['rel_affine']:.4f} ok={d['ok_affine']} | "
              f"mid cos={d['cos_mid']:.4f} rel={d['rel_mid']:.4f}", flush=True)
        c = compare[n]
        print(f"   true F {c['F_eval']['true_d_nll']:+.5f} R {c['R_eval']['true_d_nll']:+.5f} "
              f"G {c['G_eval']['true_d_nll']:+.5f} | pred F {c['F_eval']['pred_d_nll']:+.5f} "
              f"R {c['R_eval']['pred_d_nll']:+.5f} G {c['G_eval']['pred_d_nll']:+.5f}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    f_b0, f_k1, f_r4 = _feat(0.0, 1.0, 48), _feat(1.0, 1.0, 48), _feat(0.0, 4.0, 48)
    f_m2, f_k05 = _feat(**NEW["m2"]), _feat(**NEW["k05"])
    assert np.allclose(f_m2, [1.0, 0.0, 1.0, 0.0]) and np.allclose(f_k05, [1.0, 0.5, 0.0, 0.0])
    assert np.allclose(f_m2, 0.5 * (f_b0 + f_r4)) and np.allclose(f_k05, 0.5 * (f_b0 + f_k1))
    F6 = _feat6()
    assert F6.shape == (6, 4) and np.linalg.matrix_rank(F6) == 4
    for n in ORDER:
        w = _affine_weights(F6, _feat(**NEW[n]))
        assert abs(float(w.sum()) - 1.0) < 1e-9 and w.shape == (6,)
    P = np.linalg.pinv(F6)
    w_m2 = _affine_weights(F6, f_m2)
    assert np.allclose(w_m2 @ F6, f_m2)
    wb, wk, wr = (f @ P for f in (f_b0, f_k1, f_r4))
    assert np.allclose(w_m2, 0.5 * (wb + wr)) and np.allclose(_affine_weights(F6, f_k05), 0.5 * (wb + wk))
    assert MID["m2"] == ("b0", "r4") and MID["k05"] == ("b0", "k1") and len(ORDER) == 2
    assert (COS_BAR, REL_BAR) == (0.9, 0.5) and (COLLAT_R_BAR, COLLAT_G_BAR) == (0.00513, 0.01124)
    p = _protocol()
    assert p["section"] == 41 and len(p["new_conds"]) == 2 and OUT.name == "exp_frontend_unlearn_interp"
    print("code_unlearn_interp_probe self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["train", "relearn", "predict", "eval-pred", "summarize", "self-test"])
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
    if args.mode == "train":
        for name in ([args.cond] if args.cond else ORDER):
            _train(args, name)
    elif args.mode == "relearn":
        for name in ([args.cond] if args.cond else ORDER):
            _relearn(args, name)
    elif args.mode == "predict":
        _predict(args)
    elif args.mode == "eval-pred":
        for name in ([args.cond] if args.cond else ORDER):
            _eval_pred(args, name)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
