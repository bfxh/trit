#!/usr/bin/env python3
"""§42 插值生成器泛化与外推边界：二维内部点 t3 与 λ_r=8 外推点 e8（L6，预注册，探索性）。

在 §38 / §39 / §41 的同一模型（Qwen/Qwen2.5-Coder-0.5B base）、同一批 256-token 块与
同一 fp32 评估口径上：

  1. 真实训练两个新条件（同 §39 `_train_one` 协议，种子 20270101，48 步）：
       t3 : lam_kl = 1/3, lam_r = 2**(2/3) = 1.5874, 48 步 -> 特征 (1, 1/3, 2/3, 0)
            = b0、k1、r4 三点的重心（凸包内部、不在任何两两连线上）
       e8 : lam_kl = 0,   lam_r = 8.0,               48 步 -> 特征 (1, 0, 3, 0)
            （λ_r 轴上 r4 之外 1 个 log2 单位的外推点）
  2. 预测（不重训）：用 8 点 update 池（§38/§39 的 6 个 + §41 的 m2、k05），同一特征
     映射 f = (1, lam_kl, log2 lam_r, log2(steps/48))；w = f_new @ pinv(F8)（sum w = 1），
     u_hat = sum_c w_c u_c；写 pred_adapters/{t3,e8} = x0 + u_hat，fp32 评 F/R/G。
     次要（描述性）：t3 的三点等权均值预测器 (u_b0+u_k1+u_r4)/3；8 点池的留一探针。
  3. 主终点（确认性，仅 t3）：cos(u_hat, u_true) >= 0.9 且 rel <= 0.5（同 §40/§41 单点门）。
     e8 为次要（描述性）：报告同样 delta 级指标与端到端。

用法：
  python3 scripts/code_unlearn_interp_generalize.py train --cond t3|e8
  python3 scripts/code_unlearn_interp_generalize.py predict
  python3 scripts/code_unlearn_interp_generalize.py eval-pred --cond t3|e8
  python3 scripts/code_unlearn_interp_generalize.py summarize
  python3 scripts/code_unlearn_interp_generalize.py self-test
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

OUT = cu.DATA_DIR / "exp_frontend_unlearn_interp2"
OUT41 = cu.DATA_DIR / "exp_frontend_unlearn_interp"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
DELTA_OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
D_EXPECTED = 4399104
NEW = {
    "t3": {"lam_kl": 1.0 / 3.0, "lam_r": 2.0 ** (2.0 / 3.0), "steps": 48},
    "e8": {"lam_kl": 0.0, "lam_r": 8.0, "steps": 48},
}
ORDER = ["t3", "e8"]
POOL8 = ["b0", "k1", "r4", "r025", "s96", "comb", "m2", "k05"]
POOL_CONDS = {
    "b0": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 48},
    "k1": {"lam_kl": 1.0, "lam_r": 1.0, "steps": 48},
    "r4": {"lam_kl": 0.0, "lam_r": 4.0, "steps": 48},
    "r025": {"lam_kl": 0.0, "lam_r": 0.25, "steps": 48},
    "s96": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 96},
    "comb": {"lam_kl": 1.0, "lam_r": 4.0, "steps": 96},
    "m2": {"lam_kl": 0.0, "lam_r": 2.0, "steps": 48},
    "k05": {"lam_kl": 0.5, "lam_r": 1.0, "steps": 48},
}
VERTEX = ["b0", "k1", "r4"]
SPLITS = ["F_eval", "R_eval", "G_eval"]
COS_BAR = 0.9
REL_BAR = 0.5
COLLAT_R_BAR = 0.00513
COLLAT_G_BAR = 0.01124


def _protocol() -> dict:
    return {
        "section": 42,
        "question": "does the affine delta generator generalize to a 2-D interior point (t3) and where does it "
                    "break outside the hull (e8, lam_r=8)?",
        "new_conds": {k: dict(v) for k, v in NEW.items()},
        "pool8": {"names": POOL8, "conds": {k: dict(v) for k, v in POOL_CONDS.items()},
                  "src": "§38 arm_a_adapter (b0), §39 sweep adapters (k1,r4,r025,s96,comb), "
                         "§41 interp adapters (m2,k05); x0 = exp_frontend_unlearn_delta_probe/x0.npy"},
        "features": ["intercept", "lam_kl", "log2(lam_r)", "log2(steps/48)"],
        "prediction": "F8 = 8x4 feature matrix (rank 4); w = f_new @ pinv(F8), sum(w)=1; u_hat = sum_c w_c u_c; "
                      "x0+u_hat written as peft adapter and evaluated fp32 on F_eval / R_eval / G_eval; "
                      "descriptive: t3 vertex-mean predictor (u_b0+u_k1+u_r4)/3; LOO probe on the 8-point pool",
        "primary_endpoint": "t3 only: cos(u_hat_t3, u_true_t3) >= 0.9 AND rel_t3 <= 0.5",
        "secondary_endpoints": "e8 descriptive (cos, rel, weights, e2e); delta-level stats; 10-point centered PCA; "
                               "e2e dNLL F/R/G CI for true and predicted adapters; descriptive check of §39 gates "
                               "1-3 (no relearn, no recovery in this section)",
        "note": "pre-registered before any §42 training / prediction / evaluation compute",
    }


def _feat(lam_kl: float, lam_r: float, steps: int) -> np.ndarray:
    return np.asarray([1.0, lam_kl, math.log2(lam_r), math.log2(steps / 48.0)], dtype=np.float64)


def _pool_feat(name: str) -> np.ndarray:
    c = POOL_CONDS[name]
    return _feat(c["lam_kl"], c["lam_r"], c["steps"])


def _feat8() -> np.ndarray:
    return np.stack([_pool_feat(n) for n in POOL8])


def _affine_weights(F: np.ndarray, f: np.ndarray) -> np.ndarray:
    return f @ np.linalg.pinv(F)


def _cos64(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b)))


def _pool_adapter_dir(name: str) -> Path:
    if name in ("m2", "k05"):
        return OUT41 / "adapters" / name
    return dp._adapter_dir(name)


def _load_pool():
    meta = cu._load_json(DELTA_OUT / "meta.json")
    x0 = np.load(DELTA_OUT / "x0.npy").astype(np.float64)
    if x0.size != D_EXPECTED:
        raise SystemExit("unexpected x0 size")
    us = []
    for n in POOL8:
        vec, _sh = dp._load_flat(_pool_adapter_dir(n), meta["keys"], meta["shapes"])
        us.append(vec.astype(np.float64) - x0)
    return x0, np.stack(us), meta


# ---------------------------------------------------------------- predict


def _loo8(F8: np.ndarray, U8: np.ndarray) -> dict:
    rec = {}
    for i, n in enumerate(POOL8):
        idx = [j for j in range(len(POOL8)) if j != i]
        w = F8[i] @ np.linalg.pinv(F8[idx])
        pred = w @ U8[idx]
        rec[n] = {"cos": _cos64(pred, U8[i]),
                  "rel_l2": float(np.linalg.norm(pred - U8[i]) / np.linalg.norm(U8[i]))}
    return rec


def _predict(args) -> None:
    out = args.out_dir
    x0, U8, meta = _load_pool()
    F8 = _feat8()
    rec = {"section": 42, "rank_F8": int(np.linalg.matrix_rank(F8)), "D": int(x0.size), "new": {}}
    for name in ORDER:
        spec = NEW[name]
        f = _feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
        w = _affine_weights(F8, f)
        pred = np.tensordot(w, U8, axes=(0, 0))
        rec["new"][name] = {"lam_kl": spec["lam_kl"], "lam_r": spec["lam_r"], "steps": spec["steps"],
                            "feature": [float(v) for v in f],
                            "weights": {POOL8[k]: float(w[k]) for k in range(len(POOL8))},
                            "weight_sum": float(w.sum()),
                            "pred_norm": float(np.linalg.norm(pred))}
        if name == "t3":
            vi = [POOL8.index(m) for m in VERTEX]
            vm = U8[vi].mean(axis=0)
            rec["new"][name]["cos_pred_vs_vertexmean"] = _cos64(pred, vm)
            rec["new"][name]["vertexmean_norm"] = float(np.linalg.norm(vm))
        adir = out / "pred_adapters" / name
        dp._write_adapter(adir, (x0 + pred).astype(np.float32), meta["keys"], meta["shapes"],
                          dp._adapter_dir("k1"))
        print(f"predict {name}: w={ {k: round(float(w[k]), 3) for k in range(len(POOL8))} } "
              f"||pred||={rec['new'][name]['pred_norm']:.3f}", flush=True)
    rec["loo8"] = _loo8(F8, U8)
    cu._write_json(out / "prediction.json", rec)
    for n, r in rec["loo8"].items():
        print(f"loo8 {n}: cos={r['cos']:.4f} rel={r['rel_l2']:.4f}", flush=True)


# ---------------------------------------------------------------- train / eval-pred


def _train(args, name: str) -> None:
    sw.CONDS[name] = dict(NEW[name])
    sw._train_one(args, name)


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
            "note": "descriptive only; §39 gates 1-3 (no relearn, no recovery)"}


def _summarize(args) -> None:
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    pred_info = cu._load_json(out / "prediction.json")
    x0, U8, meta = _load_pool()
    keys, shapes = meta["keys"], meta["shapes"]
    F8 = _feat8()
    delta_level, arms_true, arms_pred, compare, gates = {}, {}, {}, {}, {}
    U10 = [U8[k] for k in range(len(POOL8))]
    for name in ORDER:
        xvec, _sh = dp._load_flat(out / "adapters" / name, keys, shapes)
        u = xvec.astype(np.float64) - x0
        U10.append(u)
        f = _feat(NEW[name]["lam_kl"], NEW[name]["lam_r"], NEW[name]["steps"])
        w = _affine_weights(F8, f)
        pred = np.tensordot(w, U8, axes=(0, 0))
        nu = float(np.linalg.norm(u))
        dl = {"true_norm": nu, "pred_norm": float(np.linalg.norm(pred)),
              "cos_affine": _cos64(pred, u),
              "rel_affine": float(np.linalg.norm(pred - u) / nu),
              "cos_true_to_pool": {POOL8[k]: _cos64(u, U8[k]) for k in range(len(POOL8))},
              "ok_affine": bool(_cos64(pred, u) >= COS_BAR and float(np.linalg.norm(pred - u) / nu) <= REL_BAR)}
        if name == "t3":
            vm = U8[[POOL8.index(m) for m in VERTEX]].mean(axis=0)
            dl["cos_vertexmean"] = _cos64(vm, u)
            dl["rel_vertexmean"] = float(np.linalg.norm(vm - u) / nu)
        delta_level[name] = dl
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
    pca10 = dp._pca_report(np.stack(U10))
    um = np.mean(np.stack(U10), axis=0)
    common10 = {"mean_update_norm": float(np.linalg.norm(um)),
                "energy_share": float(np.dot(um, um) / np.mean([np.dot(v, v) for v in U10]))}
    t3ok = bool(delta_level["t3"]["ok_affine"])
    summary = {
        "section": 42,
        "primary": {"point": "t3", "cos": delta_level["t3"]["cos_affine"],
                    "rel_l2": delta_level["t3"]["rel_affine"], "success": t3ok},
        "e8_descriptive": {"cos": delta_level["e8"]["cos_affine"], "rel_l2": delta_level["e8"]["rel_affine"],
                           "ok": delta_level["e8"]["ok_affine"]},
        "delta_level": delta_level, "prediction_weights": {n: pred_info["new"][n]["weights"] for n in ORDER},
        "loo8_descriptive": pred_info.get("loo8"), "arms_true": arms_true, "arms_pred": arms_pred,
        "compare": compare, "gates_descriptive": gates, "pca10": pca10, "common10": common10,
    }
    cu._write_json(out / "summary.json", summary)
    print(f"primary t3: cos={summary['primary']['cos']:.4f} rel={summary['primary']['rel_l2']:.4f} "
          f"success={t3ok}", flush=True)
    print(f"e8 descriptive: cos={summary['e8_descriptive']['cos']:.4f} "
          f"rel={summary['e8_descriptive']['rel_l2']:.4f} ok={summary['e8_descriptive']['ok']}", flush=True)
    for n in ORDER:
        d = delta_level[n]
        c = compare[n]
        print(f"{n}: ||u||={d['true_norm']:.4f} ||uhat||={d['pred_norm']:.4f} | "
              f"true F {c['F_eval']['true_d_nll']:+.5f} R {c['R_eval']['true_d_nll']:+.5f} "
              f"G {c['G_eval']['true_d_nll']:+.5f} | pred F {c['F_eval']['pred_d_nll']:+.5f} "
              f"R {c['R_eval']['pred_d_nll']:+.5f} G {c['G_eval']['pred_d_nll']:+.5f}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    f_b0, f_k1, f_r4 = _pool_feat("b0"), _pool_feat("k1"), _pool_feat("r4")
    f_t3, f_e8 = _feat(**NEW["t3"]), _feat(**NEW["e8"])
    assert np.allclose(f_t3, (f_b0 + f_k1 + f_r4) / 3.0) and np.allclose(f_t3, [1.0, 1.0 / 3.0, 2.0 / 3.0, 0.0])
    assert np.allclose(f_e8, [1.0, 0.0, 3.0, 0.0])
    assert np.allclose(_pool_feat("m2"), [1.0, 0.0, 1.0, 0.0]) and np.allclose(_pool_feat("k05"), [1.0, 0.5, 0.0, 0.0])
    F8 = _feat8()
    assert F8.shape == (8, 4) and np.linalg.matrix_rank(F8) == 4 and len(POOL8) == 8
    w_t3 = _affine_weights(F8, f_t3)
    assert abs(float(w_t3.sum()) - 1.0) < 1e-9 and np.allclose(w_t3 @ F8, f_t3)
    w_mean = (_affine_weights(F8, f_b0) + _affine_weights(F8, f_k1) + _affine_weights(F8, f_r4)) / 3.0
    assert np.allclose(w_t3, w_mean)
    assert VERTEX == ["b0", "k1", "r4"] and ORDER == ["t3", "e8"] and OUT.name == "exp_frontend_unlearn_interp2"
    p = _protocol()
    assert p["section"] == 42 and len(p["new_conds"]) == 2 and len(p["pool8"]["names"]) == 8
    print("code_unlearn_interp_generalize self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["train", "predict", "eval-pred", "summarize", "self-test"])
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
    elif args.mode == "predict":
        _predict(args)
    elif args.mode == "eval-pred":
        for name in ([args.cond] if args.cond else ORDER):
            _eval_pred(args, name)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
