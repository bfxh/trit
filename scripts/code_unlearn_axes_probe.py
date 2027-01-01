#!/usr/bin/env python3
"""§43 步数轴插值点 s72 与 λ_kl 外推点 k2（L6，预注册，探索性）。

在 §38–§42 的同一模型（Qwen/Qwen2.5-Coder-0.5B base）、同一批 256-token 块与同一 fp32
评估口径上：

  1. 真实训练两个新条件（同 §39 `_train_one` 协议，种子 20270101）：
       s72 : lam_kl = 0, lam_r = 1.0, steps = 72 -> 特征 (1, 0, 0, log2(1.5)=0.58496)
             = b0（48 步）与 s96（96 步）的 0.585 内分点（步数轴插值点）
       k2  : lam_kl = 2.0, lam_r = 1.0, steps = 48 -> 特征 (1, 2, 0, 0)
             （k1 之外沿 λ_kl 轴 1 个单位的外推点）
  2. 预测（不重训）：用 10 点 update 池（§38/§39 的 6 个 + §41 的 m2、k05 + §42 的
     t3、e8），特征 f = (1, lam_kl, log2 lam_r, log2(steps/48))；
     w = f_new @ pinv(F10)（sum w = 1），u_hat = sum_c w_c u_c；
     写 pred_adapters/{s72,k2} = x0 + u_hat，fp32 评 F/R/G。
     描述性：10 点池的留一探针；12 点 PCA（10 池 + 2 新）。
  3. 主终点（确认性，仅 s72）：cos(u_hat, u_true) >= 0.9 且 rel <= 0.5。
     k2 为次要（描述性）：同样报告 delta 级指标、端到端与 §39 前三条门检查。

用法：
  python3 scripts/code_unlearn_axes_probe.py train --cond s72|k2
  python3 scripts/code_unlearn_axes_probe.py predict
  python3 scripts/code_unlearn_axes_probe.py eval-pred --cond s72|k2
  python3 scripts/code_unlearn_axes_probe.py summarize
  python3 scripts/code_unlearn_axes_probe.py self-test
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

OUT = cu.DATA_DIR / "exp_frontend_unlearn_axes"
OUT42 = cu.DATA_DIR / "exp_frontend_unlearn_interp2"
OUT41 = cu.DATA_DIR / "exp_frontend_unlearn_interp"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
DELTA_OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
D_EXPECTED = 4399104
NEW = {
    "s72": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 72},
    "k2": {"lam_kl": 2.0, "lam_r": 1.0, "steps": 48},
}
ORDER = ["s72", "k2"]
POOL10 = ["b0", "k1", "r4", "r025", "s96", "comb", "m2", "k05", "t3", "e8"]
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
}
SPLITS = ["F_eval", "R_eval", "G_eval"]
COS_BAR = 0.9
REL_BAR = 0.5
COLLAT_R_BAR = 0.00513
COLLAT_G_BAR = 0.01124


def _protocol() -> dict:
    return {
        "section": 43,
        "question": "steps-axis interpolation point s72 (b0-s96 0.585 interior point) and lam_kl extrapolation "
                    "point k2 (lam_kl=2, one unit beyond k1)",
        "new_conds": {k: dict(v) for k, v in NEW.items()},
        "pool10": {"names": POOL10, "conds": {k: dict(v) for k, v in POOL_CONDS.items()},
                   "src": "§38 arm_a_adapter (b0); §39 sweep adapters (k1,r4,r025,s96,comb); §41 interp "
                          "adapters (m2,k05); §42 interp2 adapters (t3,e8); x0 = exp_frontend_unlearn_delta_probe/x0.npy"},
        "features": ["intercept", "lam_kl", "log2(lam_r)", "log2(steps/48)"],
        "prediction": "F10 = 10x4 feature matrix (rank 4); w = f_new @ pinv(F10), sum(w)=1; u_hat = sum_c w_c u_c; "
                      "x0+u_hat written as peft adapter and evaluated fp32 on F_eval / R_eval / G_eval; "
                      "descriptive: LOO probe on the 10-point pool; 12-point centered PCA",
        "primary_endpoint": "s72 only: cos(u_hat_s72, u_true_s72) >= 0.9 AND rel_s72 <= 0.5",
        "secondary_endpoints": "k2 descriptive (cos, rel, weights, e2e); delta-level stats; 12-point centered PCA; "
                               "e2e dNLL F/R/G CI for true and predicted adapters; descriptive check of §39 gates "
                               "1-3 (no relearn, no recovery in this section)",
        "note": "pre-registered before any §43 training / prediction / evaluation compute",
    }


def _feat(lam_kl: float, lam_r: float, steps: int) -> np.ndarray:
    return np.asarray([1.0, lam_kl, math.log2(lam_r), math.log2(steps / 48.0)], dtype=np.float64)


def _pool_feat(name: str) -> np.ndarray:
    c = POOL_CONDS[name]
    return _feat(c["lam_kl"], c["lam_r"], c["steps"])


def _feat10() -> np.ndarray:
    return np.stack([_pool_feat(n) for n in POOL10])


def _affine_weights(F: np.ndarray, f: np.ndarray) -> np.ndarray:
    return f @ np.linalg.pinv(F)


def _cos64(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b)))


def _pool_adapter_dir(name: str) -> Path:
    if name in ("m2", "k05"):
        return OUT41 / "adapters" / name
    if name in ("t3", "e8"):
        return OUT42 / "adapters" / name
    return dp._adapter_dir(name)


def _load_pool():
    meta = cu._load_json(DELTA_OUT / "meta.json")
    x0 = np.load(DELTA_OUT / "x0.npy").astype(np.float64)
    if x0.size != D_EXPECTED:
        raise SystemExit("unexpected x0 size")
    us = []
    for n in POOL10:
        vec, _sh = dp._load_flat(_pool_adapter_dir(n), meta["keys"], meta["shapes"])
        us.append(vec.astype(np.float64) - x0)
    return x0, np.stack(us), meta


# ---------------------------------------------------------------- predict


def _loo(F10: np.ndarray, U10: np.ndarray) -> dict:
    rec = {}
    for i, n in enumerate(POOL10):
        idx = [j for j in range(len(POOL10)) if j != i]
        w = F10[i] @ np.linalg.pinv(F10[idx])
        pred = w @ U10[idx]
        rec[n] = {"cos": _cos64(pred, U10[i]),
                  "rel_l2": float(np.linalg.norm(pred - U10[i]) / np.linalg.norm(U10[i])),
                  "ok": bool(_cos64(pred, U10[i]) >= COS_BAR
                             and float(np.linalg.norm(pred - U10[i]) / np.linalg.norm(U10[i])) <= REL_BAR)}
    return rec


def _predict(args) -> None:
    out = args.out_dir
    x0, U10, meta = _load_pool()
    F10 = _feat10()
    rec = {"section": 43, "rank_F10": int(np.linalg.matrix_rank(F10)), "D": int(x0.size), "new": {}}
    for name in ORDER:
        spec = NEW[name]
        f = _feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
        w = _affine_weights(F10, f)
        pred = np.tensordot(w, U10, axes=(0, 0))
        rec["new"][name] = {"lam_kl": spec["lam_kl"], "lam_r": spec["lam_r"], "steps": spec["steps"],
                            "feature": [float(v) for v in f],
                            "weights": {POOL10[k]: float(w[k]) for k in range(len(POOL10))},
                            "weight_sum": float(w.sum()),
                            "pred_norm": float(np.linalg.norm(pred))}
        dp._write_adapter(out / "pred_adapters" / name, (x0 + pred).astype(np.float32),
                          meta["keys"], meta["shapes"], dp._adapter_dir("k1"))
        print(f"predict {name}: w={[round(float(v), 3) for v in w]} "
              f"||pred||={rec['new'][name]['pred_norm']:.3f}", flush=True)
    rec["loo10"] = _loo(F10, U10)
    cu._write_json(out / "prediction.json", rec)
    for n, r in rec["loo10"].items():
        print(f"loo10 {n}: cos={r['cos']:.4f} rel={r['rel_l2']:.4f} ok={r['ok']}", flush=True)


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
    x0, U10, meta = _load_pool()
    keys, shapes = meta["keys"], meta["shapes"]
    F10 = _feat10()
    delta_level, arms_true, arms_pred, compare, gates = {}, {}, {}, {}, {}
    U12 = [U10[k] for k in range(len(POOL10))]
    for name in ORDER:
        xvec, _sh = dp._load_flat(out / "adapters" / name, keys, shapes)
        u = xvec.astype(np.float64) - x0
        U12.append(u)
        f = _feat(NEW[name]["lam_kl"], NEW[name]["lam_r"], NEW[name]["steps"])
        w = _affine_weights(F10, f)
        pred = np.tensordot(w, U10, axes=(0, 0))
        nu = float(np.linalg.norm(u))
        dl = {"true_norm": nu, "pred_norm": float(np.linalg.norm(pred)),
              "cos_affine": _cos64(pred, u),
              "rel_affine": float(np.linalg.norm(pred - u) / nu),
              "cos_true_to_pool": {POOL10[k]: _cos64(u, U10[k]) for k in range(len(POOL10))},
              "ok_affine": bool(_cos64(pred, u) >= COS_BAR and float(np.linalg.norm(pred - u) / nu) <= REL_BAR)}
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
    pca12 = dp._pca_report(np.stack(U12))
    um = np.mean(np.stack(U12), axis=0)
    common12 = {"mean_update_norm": float(np.linalg.norm(um)),
                "energy_share": float(np.dot(um, um) / np.mean([np.dot(v, v) for v in U12]))}
    ok = bool(delta_level["s72"]["ok_affine"])
    summary = {
        "section": 43,
        "primary": {"point": "s72", "cos": delta_level["s72"]["cos_affine"],
                    "rel_l2": delta_level["s72"]["rel_affine"], "success": ok},
        "k2_descriptive": {"cos": delta_level["k2"]["cos_affine"], "rel_l2": delta_level["k2"]["rel_affine"],
                           "ok": delta_level["k2"]["ok_affine"]},
        "delta_level": delta_level, "prediction_weights": {n: pred_info["new"][n]["weights"] for n in ORDER},
        "loo10_descriptive": pred_info.get("loo10"), "arms_true": arms_true, "arms_pred": arms_pred,
        "compare": compare, "gates_descriptive": gates, "pca12": pca12, "common12": common12,
    }
    cu._write_json(out / "summary.json", summary)
    print(f"primary s72: cos={summary['primary']['cos']:.4f} rel={summary['primary']['rel_l2']:.4f} "
          f"success={ok}", flush=True)
    print(f"k2 descriptive: cos={summary['k2_descriptive']['cos']:.4f} "
          f"rel={summary['k2_descriptive']['rel_l2']:.4f} ok={summary['k2_descriptive']['ok']}", flush=True)
    for n in ORDER:
        d = delta_level[n]
        c = compare[n]
        print(f"{n}: ||u||={d['true_norm']:.4f} ||uhat||={d['pred_norm']:.4f} | "
              f"true F {c['F_eval']['true_d_nll']:+.5f} R {c['R_eval']['true_d_nll']:+.5f} "
              f"G {c['G_eval']['true_d_nll']:+.5f} | pred F {c['F_eval']['pred_d_nll']:+.5f} "
              f"R {c['R_eval']['pred_d_nll']:+.5f} G {c['G_eval']['pred_d_nll']:+.5f}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    f_b0, f_s96 = _pool_feat("b0"), _pool_feat("s96")
    f_s72, f_k2 = _feat(**NEW["s72"]), _feat(**NEW["k2"])
    w_line = 0.4150374992788438  # 1 - log2(1.5) ... exact weight on s96 such that f = (1-w)*b0 + w*s96
    w_line = float(f_s72[3])
    assert abs(f_s72[3] - math.log2(1.5)) < 1e-12 and np.allclose(f_s72, (1 - w_line) * f_b0 + w_line * f_s96)
    assert np.allclose(f_k2, [1.0, 2.0, 0.0, 0.0])
    assert np.allclose(_pool_feat("t3"), [1.0, 1.0 / 3.0, 2.0 / 3.0, 0.0])
    assert np.allclose(_pool_feat("e8"), [1.0, 0.0, 3.0, 0.0])
    F10 = _feat10()
    assert F10.shape == (10, 4) and np.linalg.matrix_rank(F10) == 4 and len(POOL10) == 10
    w_s72 = _affine_weights(F10, f_s72)
    assert abs(float(w_s72.sum()) - 1.0) < 1e-9 and np.allclose(w_s72 @ F10, f_s72)
    w_k2 = _affine_weights(F10, f_k2)
    assert abs(float(w_k2.sum()) - 1.0) < 1e-9 and np.allclose(w_k2 @ F10, f_k2)
    assert ORDER == ["s72", "k2"] and OUT.name == "exp_frontend_unlearn_axes"
    p = _protocol()
    assert p["section"] == 43 and len(p["new_conds"]) == 2 and len(p["pool10"]["names"]) == 10
    print("code_unlearn_axes_probe self-test ok")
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
