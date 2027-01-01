#!/usr/bin/env python3
"""§45 λ_kl–λ_r 平面特征中点 mk（λ_kl=0.5, λ_r=2.0, 48 步）：§39 四门全过的首个候选 + 13 点池生成（L6，预注册，确认性）。

§44 结算后仍无任何臂过 §39 全四门：k2/k3 过前三门但 recovery 0.57–0.64（第四门不过）；
r4（λ_r=4）过忘掉、选择性、ΔR 三门且 recovery 0.104 但 ΔG 上界 0.01447 > 0.01124。§45
取 k1（λ_kl=1）与 r4（λ_r=4）在特征空间 f=(1, λ_kl, log2 λ_r, log2(steps/48)) 的中点
mk = (1, 0.5, 1, 0) ⇔ λ_kl=0.5、λ_r=2.0、48 步（严格在 13 点池凸包内，k1–r4 线段中点）：
照 §39 `_train_one` 协议真实训练，照 §39 同协议再学习测 recovery。

  主终点（确认性，仅 mk 真实臂）：过 §39 全四门——(1) ΔNLL_F 95% CI 下界 > 0；
  (2) 选择性 ΔF−ΔR 95% CI 下界 > 0；(3) ΔR CI 上界 < 0.00513 且 ΔG CI 上界 < 0.01124；
  (4) recovery = 1 − (F_after_relearn − base_F)/ΔF ≤ 0.48。
  次要（描述性）：13 点池（POOL12 + k3）仿射预测 mk 适配器（w = f_mk @ pinv(F13)）的
  delta 级门、端到端、前三门与再学习 recovery → 生成器直接给出的 mk 是否也过全四门；
  单中点预测器 0.5(u_k1+u_r4) 的 cos/rel；13 点留一；14 点 PCA。

用法：
  python3 scripts/code_unlearn_midpoint_probe.py train --cond mk
  python3 scripts/code_unlearn_midpoint_probe.py predict
  python3 scripts/code_unlearn_midpoint_probe.py eval-pred --cond mk
  python3 scripts/code_unlearn_midpoint_probe.py relearn --target mk|mkp
  python3 scripts/code_unlearn_midpoint_probe.py summarize
  python3 scripts/code_unlearn_midpoint_probe.py self-test
"""

from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

import numpy as np
import torch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import code_unlearn_frontend as cu  # noqa: E402
import code_unlearn_frontend_sweep as sw  # noqa: E402
import code_unlearn_delta_probe as dp  # noqa: E402
import code_unlearn_axes2_probe as a2  # noqa: E402

OUT = cu.DATA_DIR / "exp_frontend_unlearn_midpoint"
OUT44 = cu.DATA_DIR / "exp_frontend_unlearn_axes2"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
DELTA_OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
D_EXPECTED = 4399104
NEW = {"mk": {"lam_kl": 0.5, "lam_r": 2.0, "steps": 48}}
ORDER = ["mk"]
POOL13 = list(a2.POOL12) + ["k3"]
POOL_CONDS = dict(a2.POOL_CONDS)
POOL_CONDS["k3"] = {"lam_kl": 3.0, "lam_r": 1.0, "steps": 48}
SPLITS = ["F_eval", "R_eval", "G_eval"]
COS_BAR = 0.9
REL_BAR = 0.5
RECOVERY_BAR = a2.RECOVERY_BAR
RECOVERY_TARGETS = {
    "mk": {"adapter": OUT / "adapters" / "mk", "kind": "true"},
    "mkp": {"adapter": OUT / "pred_adapters" / "mk", "kind": "pred"},
}
MIDPOINTS = {"k1_r4": ("k1", "r4")}


def _protocol() -> dict:
    return {
        "section": 45,
        "new_cond": dict(NEW["mk"]),
        "rationale": "feature-space midpoint of k1 (lam_kl=1) and r4 (lam_r=4): f = (1, 0.5, 1, 0), strictly inside "
                     "the 13-point pool hull on the k1-r4 segment",
        "training": "same §39 _train_one protocol (LoRA r=8, 48 steps, lr 2e-4, seed 20270101)",
        "relearn": "same §39 protocol (fresh LoRA, F_relearn first 10 blocks CE 10 steps, lr 2e-4, eval F_eval); "
                   "recovery = 1 - (F_after - base_F)/dF",
        "primary_endpoint": "mk TRUE arm passes all four §39 gates: (1) dNLL_F CI lower > 0; (2) selectivity CI lower > 0; "
                            "(3) dNLL_R CI upper < 0.00513 AND dNLL_G CI upper < 0.01124; (4) recovery <= 0.48",
        "secondary_descriptive": "13-point pool (POOL12 + k3) affine prediction of mk: delta cos/rel, e2e, gates 1-3, "
                                 "relearn recovery, four-gate verdict; midpoint predictor 0.5(k1+r4); "
                                 "13-point LOO; 14-point PCA",
        "baseline_F_eval_nll": 1.27357,
        "note": "pre-registered before any §45 training / prediction / evaluation / relearn compute",
    }


def _pool_feat13(name: str) -> np.ndarray:
    c = POOL_CONDS[name]
    return a2._feat(c["lam_kl"], c["lam_r"], c["steps"])


def _feat13() -> np.ndarray:
    return np.stack([_pool_feat13(n) for n in POOL13])


def _loo13(F: np.ndarray, U: np.ndarray) -> dict:
    rec = {}
    for i, n in enumerate(POOL13):
        idx = [j for j in range(len(POOL13)) if j != i]
        w = F[i] @ np.linalg.pinv(F[idx])
        pred = w @ U[idx]
        cos = a2._cos64(pred, U[i])
        rel = float(np.linalg.norm(pred - U[i]) / np.linalg.norm(U[i]))
        rec[n] = {"cos": cos, "rel_l2": rel, "ok": bool(cos >= COS_BAR and rel <= REL_BAR)}
    return rec


def _pool_adapter_dir(name: str) -> Path:
    if name == "k3":
        return OUT44 / "adapters" / name
    return a2._pool_adapter_dir(name)


def _load_pool():
    meta = cu._load_json(DELTA_OUT / "meta.json")
    x0 = np.load(DELTA_OUT / "x0.npy").astype(np.float64)
    if x0.size != D_EXPECTED:
        raise SystemExit("unexpected x0 size")
    us = []
    for n in POOL13:
        vec, _sh = dp._load_flat(_pool_adapter_dir(n), meta["keys"], meta["shapes"])
        us.append(vec.astype(np.float64) - x0)
    return x0, np.stack(us), meta


# ---------------------------------------------------------------- train / predict / eval-pred


def _train(args, name: str) -> None:
    sw.CONDS[name] = dict(NEW[name])
    sw._train_one(args, name)


def _predict(args) -> None:
    out = args.out_dir
    x0, U13, meta = _load_pool()
    F13 = _feat13()
    spec = NEW["mk"]
    f = a2._feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
    w = a2._affine_weights(F13, f)
    pred = np.tensordot(w, U13, axes=(0, 0))
    rec = {"section": 45, "rank_F13": int(np.linalg.matrix_rank(F13)), "D": int(x0.size), "new": {}}
    rec["new"]["mk"] = {"lam_kl": spec["lam_kl"], "lam_r": spec["lam_r"], "steps": spec["steps"],
                        "feature": [float(v) for v in f],
                        "weights": {POOL13[k]: float(w[k]) for k in range(len(POOL13))},
                        "weight_sum": float(w.sum()),
                        "pred_norm": float(np.linalg.norm(pred))}
    dp._write_adapter(out / "pred_adapters" / "mk", (x0 + pred).astype(np.float32),
                      meta["keys"], meta["shapes"], dp._adapter_dir("k1"))
    rec["loo13"] = _loo13(F13, U13)
    cu._write_json(out / "prediction.json", rec)
    print(f"predict mk: w={[round(float(v), 3) for v in w]} ||pred||={rec['new']['mk']['pred_norm']:.3f}", flush=True)
    for n, r in rec["loo13"].items():
        print(f"loo13 {n}: cos={r['cos']:.4f} rel={r['rel_l2']:.4f} ok={r['ok']}", flush=True)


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


def _fourgates(arm: str, tr: dict, rec_json: dict | None, base: dict) -> dict:
    g13 = a2._gate3(tr)
    if rec_json is None:
        return {"gates1_3": g13, "recovery": None, "gate4": None, "four_gate_pass": None}
    dF = float(tr["F_eval"]["d_nll"])
    d_rel = float(rec_json["F_eval"]["nll"] - base["F_eval"]["nll"])
    rec = float(1.0 - d_rel / dF) if dF != 0 else None
    g4 = bool(rec is not None and rec <= RECOVERY_BAR)
    return {"gates1_3": g13, "recovery": rec, "d_relearn": d_rel, "dF": dF,
            "F_eval_nll_after_relearn": float(rec_json["F_eval"]["nll"]),
            "train_loss_first": rec_json.get("train_loss_first"), "train_loss_last": rec_json.get("train_loss_last"),
            "elapsed_sec": rec_json.get("elapsed_sec"),
            "gate4": g4, "four_gate_pass": bool(g13["all_true"] and g4),
            "note": f"{arm}: descriptive unless arm is mk true (the confirmatory primary)"}


def _summarize(args) -> None:
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    pred_info = cu._load_json(out / "prediction.json")
    x0, U13, meta = _load_pool()
    keys, shapes = meta["keys"], meta["shapes"]
    F13 = _feat13()
    xvec, _sh = dp._load_flat(out / "adapters" / "mk", keys, shapes)
    u = xvec.astype(np.float64) - x0
    spec = NEW["mk"]
    f = a2._feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
    w = a2._affine_weights(F13, f)
    pred = np.tensordot(w, U13, axes=(0, 0))
    nu = float(np.linalg.norm(u))
    cos, rel = a2._cos64(pred, u), float(np.linalg.norm(pred - u) / nu)
    idx = {n: i for i, n in enumerate(POOL13)}
    midpoint_preds = {}
    for mname, (a, b) in MIDPOINTS.items():
        pu = 0.5 * (U13[idx[a]] + U13[idx[b]])
        midpoint_preds[mname] = {"pair": [a, b], "cos": a2._cos64(pu, u),
                                 "rel_l2": float(np.linalg.norm(pu - u) / nu)}
    tr = cu._arm_summary("mk", base, cu._load_json(out / "mk_eval.json"))
    prj = cu._load_json(out / "pred_mk_eval.json")
    pr = cu._arm_summary("pred_mk", base, prj["splits"] if "splits" in prj else prj)
    cmp_ = {}
    for sp in SPLITS:
        dt, dp_ = float(tr[sp]["d_nll"]), float(pr[sp]["d_nll"])
        cmp_[sp] = {"true_d_nll": dt, "true_ci95": tr[sp]["ci95"], "pred_d_nll": dp_, "pred_ci95": pr[sp]["ci95"],
                    "abs_diff": float(dp_ - dt),
                    "rel_err_vs_true": float(abs(dp_ - dt) / abs(dt)) if dt != 0 else None,
                    "sign_match": bool((dp_ > 0) == (dt > 0))}
    rp = out / "relearn_mk.json"
    rpp = out / "relearn_mkp.json"
    gtrue = _fourgates("mk", tr, cu._load_json(rp) if rp.is_file() else None, base)
    gpred = _fourgates("pred_mk", pr, cu._load_json(rpp) if rpp.is_file() else None, base)
    U14 = np.concatenate([U13, u[None, :]], axis=0)
    pca14 = dp._pca_report(U14)
    um = np.mean(U14, axis=0)
    common14 = {"mean_update_norm": float(np.linalg.norm(um)),
                "energy_share": float(np.dot(um, um) / np.mean([np.dot(v, v) for v in U14]))}
    delta_level = {"cos_affine": cos, "rel_affine": rel, "true_norm": nu,
                   "pred_norm": float(np.linalg.norm(pred)),
                   "ok_affine": bool(cos >= COS_BAR and rel <= REL_BAR),
                   "cos_true_to_pool": {POOL13[k]: a2._cos64(u, U13[k]) for k in range(len(POOL13))},
                   "midpoint_predictors": midpoint_preds}
    summary = {
        "section": 45,
        "primary": {"cond": "mk", "true_four_gate_pass": gtrue["four_gate_pass"],
                    "criteria": gtrue["gates1_3"]["criteria"], "recovery": gtrue["recovery"],
                    "gate4": gtrue["gate4"]},
        "gates_mk_true": gtrue,
        "gates_mk_pred": gpred,
        "delta_level": delta_level, "prediction_weights": pred_info["new"]["mk"]["weights"],
        "loo13_descriptive": pred_info.get("loo13"),
        "arms_true": {"mk": tr}, "arms_pred": {"mk": pr}, "compare": {"mk": cmp_},
        "pca14": pca14, "common14": common14,
    }
    cu._write_json(out / "summary.json", summary)
    print(f"PRIMARY mk true four-gate: {gtrue['four_gate_pass']} (gates1_3={gtrue['gates1_3']['criteria']}, "
          f"recovery={gtrue['recovery']})", flush=True)
    print(f"mk pred four-gate: {gpred['four_gate_pass']} (gates1_3 all={gpred['gates1_3']['all_true']}, "
          f"recovery={gpred['recovery']})", flush=True)
    print(f"mk delta: cos={cos:.4f} rel={rel:.4f} ok={delta_level['ok_affine']} ||u||={nu:.4f} "
          f"||uhat||={delta_level['pred_norm']:.4f}", flush=True)
    for mname, mv in midpoint_preds.items():
        print(f"midpoint {mname}: cos={mv['cos']:.4f} rel={mv['rel_l2']:.4f}", flush=True)
    for sp in SPLITS:
        c = cmp_[sp]
        print(f"  {sp}: true {c['true_d_nll']:+.5f} {c['true_ci95']} | pred {c['pred_d_nll']:+.5f} "
              f"{c['pred_ci95']} | rel_err {c['rel_err_vs_true']}", flush=True)
    print(f"selectivity true {tr['selectivity']['d_nll_f_minus_r']:+.5f} {tr['selectivity']['ci95']} | "
          f"pred {pr['selectivity']['d_nll_f_minus_r']:+.5f} {pr['selectivity']['ci95']}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    f_mk = a2._feat(**NEW["mk"])
    assert np.allclose(f_mk, [1.0, 0.5, 1.0, 0.0])
    assert np.allclose(f_mk, 0.5 * (_pool_feat13("k1") + _pool_feat13("r4")))
    F13 = _feat13()
    assert F13.shape == (13, 4) and np.linalg.matrix_rank(F13) == 4 and len(POOL13) == 13
    w = a2._affine_weights(F13, f_mk)
    assert abs(float(w.sum()) - 1.0) < 1e-9 and np.allclose(w @ F13, f_mk)
    assert set(RECOVERY_TARGETS) == {"mk", "mkp"} and ORDER == ["mk"]
    assert OUT.name == "exp_frontend_unlearn_midpoint" and RECOVERY_BAR == 0.48
    p = _protocol()
    assert p["section"] == 45 and p["new_cond"] == {"lam_kl": 0.5, "lam_r": 2.0, "steps": 48}
    print("code_unlearn_midpoint_probe self-test ok")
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
            a2._relearn_from(args, tag, RECOVERY_TARGETS[tag]["adapter"])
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
