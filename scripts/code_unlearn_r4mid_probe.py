#!/usr/bin/env python3
"""§49 λ_r=4 行 λ_kl 中点：k0625r4（0.625, 4.0, 48 步）单臂真训（L6，预注册，确认性）。

§48 结束时 18 臂无一过 §39 全四门：λ_r=4 行上 k05r4（0.5, 4）过忘掉（ΔF +0.00844，CI 下界
+0.00025）、选择性、ΔR 与 recovery（0.183），只差 ΔG 上界（0.01290 > 0.01124）；插值点
k075r4（0.75, 4）与 k1r4（1.0, 4）过选择性、ΔR、ΔG 上界（0.01064 / 0.01084）与 recovery
（0.325 / 0.431），只差忘掉门（ΔF CI 下界 −0.00037 / −0.00008）。§49 取 k05r4 与 k075r4 的
中点 λ_kl=0.625（λ_r=4.0、48 步），是这一行上最后一个同时还有忘掉与 ΔG 余量的插值点。

  主终点（确认性）：k0625r4 真实臂过 §39 全四门（①忘掉 ΔNLL_F 95% CI 下界>0；②选择性
  ΔF−ΔR 95% CI 下界>0；③ΔR 上界<0.00513 且 ΔG 上界<0.01124；④recovery≤0.48）。
  描述性：18 点池（POOL14 + k2r2 + k05r4 + k075r4 + k1r4；rank 4）仿射生成预测适配器
  （w = f @ pinv(F18)，Σw=1），fp32 端到端 + §39 同协议再学习 → 预测四门表；真实 vs 预测端到端
  对照、delta 级 cos/rel 与权重、与池中 18 点余弦；18 点留一探针；19 点 PCA 与公共均值能量。

用法：
  python3 scripts/code_unlearn_r4mid_probe.py predict
  python3 scripts/code_unlearn_r4mid_probe.py eval-pred
  python3 scripts/code_unlearn_r4mid_probe.py relearn-pred
  python3 scripts/code_unlearn_r4mid_probe.py train
  python3 scripts/code_unlearn_r4mid_probe.py relearn
  python3 scripts/code_unlearn_r4mid_probe.py summarize
  python3 scripts/code_unlearn_r4mid_probe.py self-test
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
import code_unlearn_screen_probe as sp  # noqa: E402
import code_unlearn_closeout_probe as cl  # noqa: E402

OUT = cu.DATA_DIR / "exp_frontend_unlearn_r4mid"
SCREEN = cu.DATA_DIR / "exp_frontend_unlearn_screen"
CLOSEOUT = cu.DATA_DIR / "exp_frontend_unlearn_closeout"
R4ROW = cu.DATA_DIR / "exp_frontend_unlearn_r4row"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
DELTA_OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
NAME = "k0625r4"
CAND = {"lam_kl": 0.625, "lam_r": 4.0, "steps": 48}
POOL18 = list(sp.POOL14) + ["k2r2", "k05r4", "k075r4", "k1r4"]
SPLITS = ["F_eval", "R_eval", "G_eval"]
COS_BAR = 0.9
REL_BAR = 0.5
RECOVERY_BAR = a2.RECOVERY_BAR


def _protocol() -> dict:
    return {
        "section": 49,
        "candidate": {"name": NAME, **CAND},
        "pool18": POOL18,
        "prediction": "F18 = 18x4 feature matrix (rank 4); w = f_cand @ pinv(F18), sum(w)=1; x0+w@U18 written as peft adapter; "
                      "fp32 eval F/R/G; §39-protocol relearn on the predicted adapter for recovery",
        "primary_endpoint": "k0625r4 TRUE arm passes all four §39 gates (forget CI lower>0; selectivity CI lower>0; ΔR upper<0.00513 "
                            "and ΔG upper<0.01124; recovery<=0.48)",
        "descriptive": "predicted four-gate table; true-vs-pred e2e and delta cos/rel; weights and cos-to-pool; 18-point LOO; "
                       "19-point PCA; common mean energy",
        "baseline_F_eval_nll": 1.27357,
        "note": "pre-registered before any §49 prediction / training / relearn compute",
    }


def _feat18() -> np.ndarray:
    k2 = sp.CANDIDATES["k2r2"]
    k05 = sp.CANDIDATES["k05r4"]
    return np.concatenate([sp._feat14(),
                           a2._feat(k2["lam_kl"], k2["lam_r"], k2["steps"])[None, :],
                           a2._feat(k05["lam_kl"], k05["lam_r"], k05["steps"])[None, :],
                           a2._feat(0.75, 4.0, 48)[None, :],
                           a2._feat(1.0, 4.0, 48)[None, :]], axis=0)


def _pool_adapter_dir(name: str) -> Path:
    if name == "k2r2":
        return SCREEN / "adapters" / "k2r2"
    if name == "k05r4":
        return CLOSEOUT / "adapters" / "k05r4"
    if name in ("k075r4", "k1r4"):
        return R4ROW / "adapters" / name
    return sp._pool_adapter_dir(name)


def _load_pool():
    meta = cu._load_json(DELTA_OUT / "meta.json")
    x0 = np.load(DELTA_OUT / "x0.npy").astype(np.float64)
    if x0.size != sp.D_EXPECTED:
        raise SystemExit("unexpected x0 size")
    us = []
    for n in POOL18:
        vec, _sh = dp._load_flat(_pool_adapter_dir(n), meta["keys"], meta["shapes"])
        us.append(vec.astype(np.float64) - x0)
    return x0, np.stack(us), meta


def _loo18(F: np.ndarray, U: np.ndarray) -> dict:
    rec = {}
    for i, n in enumerate(POOL18):
        idx = [j for j in range(len(POOL18)) if j != i]
        w = F[i] @ np.linalg.pinv(F[idx])
        pred = w @ U[idx]
        cos = a2._cos64(pred, U[i])
        rel = float(np.linalg.norm(pred - U[i]) / np.linalg.norm(U[i]))
        rec[n] = {"cos": cos, "rel_l2": rel, "ok": bool(cos >= COS_BAR and rel <= REL_BAR)}
    return rec


# ---------------------------------------------------------------- predict / eval-pred / relearn-pred


def _predict(args) -> None:
    out = args.out_dir
    x0, U18, meta = _load_pool()
    F18 = _feat18()
    f = a2._feat(CAND["lam_kl"], CAND["lam_r"], CAND["steps"])
    w = a2._affine_weights(F18, f)
    pred = np.tensordot(w, U18, axes=(0, 0))
    rec = {"section": 49, "rank_F18": int(np.linalg.matrix_rank(F18)), "D": int(x0.size), "pool18": POOL18,
           "new": {NAME: {"lam_kl": CAND["lam_kl"], "lam_r": CAND["lam_r"], "steps": CAND["steps"],
                          "feature": [float(v) for v in f],
                          "weights": {POOL18[k]: float(w[k]) for k in range(len(POOL18))},
                          "weight_sum": float(w.sum()), "pred_norm": float(np.linalg.norm(pred))}}}
    dp._write_adapter(out / "pred_adapters" / NAME, (x0 + pred).astype(np.float32),
                      meta["keys"], meta["shapes"], dp._adapter_dir("k1"))
    print(f"predict {NAME}: nneg={int(np.sum(w < -1e-9))} ||pred||={rec['new'][NAME]['pred_norm']:.3f}", flush=True)
    rec["loo18"] = _loo18(F18, U18)
    cu._write_json(out / "prediction.json", rec)
    print(f"loo18 ok={sum(int(v['ok']) for v in rec['loo18'].values())}/{len(POOL18)}", flush=True)


def _eval_pred(args) -> None:
    out = args.out_dir
    adir = out / "pred_adapters" / NAME
    if not (adir / "adapter_model.safetensors").is_file():
        raise SystemExit(f"missing predicted adapter: {adir}")
    blocks = torch.load(cu.OUT_DIR / "blocks.pt", weights_only=False)
    t0 = time.time()
    model = cu._fp32_model_with(args, adapters=[adir])
    ev = cu._eval_suite(model, blocks, SPLITS)
    el = time.time() - t0
    rec = {"cond": NAME, "elapsed_sec": el, "splits": {
        s: {"nll": ev[s]["nll"], "ppl": ev[s]["ppl"], "per_block_nll": ev[s]["per_block_nll"],
            "per_group": ev[s]["per_group"]}
        for s in SPLITS}}
    cu._write_json(out / f"pred_{NAME}_eval.json", rec)
    print(f"pred eval {NAME} ok: F {ev['F_eval']['nll']:.5f} R {ev['R_eval']['nll']:.5f} "
          f"G {ev['G_eval']['nll']:.5f} ({el:.0f}s)", flush=True)
    del model
    cu._trim()


def _relearn_pred(args) -> None:
    a2._relearn_from(args, NAME + "p", args.out_dir / "pred_adapters" / NAME)


def _relearn_real(args) -> None:
    a2._relearn_from(args, NAME, args.out_dir / "adapters" / NAME)


def _train(args) -> None:
    sw.CONDS[NAME] = dict(CAND)
    sw._train_one(args, NAME)


# ---------------------------------------------------------------- summarize


def _summarize(args) -> None:
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    pred_info = cu._load_json(out / "prediction.json")
    x0, U18, meta = _load_pool()
    keys, shapes = meta["keys"], meta["shapes"]
    F18 = _feat18()
    arm = cl._settle(NAME, out / f"{NAME}_eval.json", out / f"relearn_{NAME}.json", base)
    pj = cu._load_json(out / f"pred_{NAME}_eval.json")
    pr = cu._arm_summary("pred_" + NAME, base, pj["splits"] if "splits" in pj else pj)
    g3p = a2._gate3(pr)["criteria"]
    prj = cu._load_json(out / f"relearn_{NAME}p.json")
    dFp = float(pr["F_eval"]["d_nll"])
    d_rel_p = float(prj["F_eval"]["nll"] - base["F_eval"]["nll"])
    recp = float(1.0 - d_rel_p / dFp) if dFp != 0 else None
    g4p = bool(recp is not None and recp <= RECOVERY_BAR)
    arm["predicted"] = {"gates1_3": g3p, "recovery": recp, "gate4": g4p,
                        "four_gate_pass": bool(all(bool(v) for v in g3p.values()) and g4p),
                        "d_relearn": d_rel_p, "dF": dFp,
                        "F_eval_nll_after_relearn": float(prj["F_eval"]["nll"]),
                        "arm_summary": pr}
    xvec, _sh = dp._load_flat(out / "adapters" / NAME, keys, shapes)
    u = xvec.astype(np.float64) - x0
    f = a2._feat(CAND["lam_kl"], CAND["lam_r"], CAND["steps"])
    w = a2._affine_weights(F18, f)
    pred = np.tensordot(w, U18, axes=(0, 0))
    nu = float(np.linalg.norm(u))
    cos, rel = a2._cos64(pred, u), float(np.linalg.norm(pred - u) / nu)
    delta = {"cos_affine18": cos, "rel_affine18": rel, "true_norm": nu,
             "pred_norm": float(np.linalg.norm(pred)),
             "ok_affine18": bool(cos >= COS_BAR and rel <= REL_BAR),
             "weights": {POOL18[k]: float(w[k]) for k in range(len(POOL18))},
             "weight_sum": float(w.sum()),
             "cos_true_to_pool": {POOL18[k]: a2._cos64(u, U18[k]) for k in range(len(POOL18))}}
    tr = arm["arm_summary"]
    cmp_ = {}
    for s in SPLITS:
        dt, dp_ = float(tr[s]["d_nll"]), float(pr[s]["d_nll"])
        cmp_[s] = {"true_d_nll": dt, "true_ci95": tr[s]["ci95"], "pred_d_nll": dp_, "pred_ci95": pr[s]["ci95"],
                   "abs_diff": float(dp_ - dt),
                   "rel_err_vs_true": float(abs(dp_ - dt) / abs(dt)) if dt != 0 else None,
                   "sign_match": bool((dp_ > 0) == (dt > 0))}
    U19 = np.concatenate([U18, u[None, :]], axis=0)
    pca19 = dp._pca_report(U19)
    um = np.mean(U19, axis=0)
    common19 = {"mean_update_norm": float(np.linalg.norm(um)),
                "energy_share": float(np.dot(um, um) / np.mean([np.dot(v, v) for v in U19]))}
    summary = {
        "section": 49,
        "primary": {"arm": NAME, "four_gate_pass": arm["four_gate_pass"], "gates1_3": arm["gates1_3"],
                    "recovery": arm["recovery"], "gate4": arm["gate4"], "d_relearn": arm["d_relearn"],
                    "dF": arm["dF"], "F_eval_nll_after_relearn": arm["F_eval_nll_after_relearn"],
                    "relearn_train_loss_first": arm.get("relearn_train_loss_first"),
                    "relearn_train_loss_last": arm.get("relearn_train_loss_last"),
                    "relearn_elapsed_sec": arm.get("relearn_elapsed_sec")},
        "predicted": arm["predicted"], "arms_true": {NAME: tr},
        "delta_level": delta, "compare": cmp_,
        "loo18_descriptive": pred_info.get("loo18"), "pca19": pca19, "common19": common19,
    }
    cu._write_json(out / "summary.json", summary)
    p = arm["predicted"]
    print(f"PRIMARY {NAME} four_gate={arm['four_gate_pass']} gates1_3={arm['gates1_3']} recovery={arm['recovery']} "
          f"dF={arm['dF']:+.5f} d_relearn={arm['d_relearn']:+.5f}", flush=True)
    print(f"PRED four={p['four_gate_pass']} gates1_3={p['gates1_3']} rec={p['recovery']}", flush=True)
    print(f"delta cos={cos:.4f} rel={rel:.4f} ||u||={nu:.4f} ||uhat||={np.linalg.norm(pred):.4f}", flush=True)
    for s in SPLITS:
        e = cmp_[s]
        print(f"  {s}: true {e['true_d_nll']:+.5f} {e['true_ci95']} | pred {e['pred_d_nll']:+.5f} {e['pred_ci95']} "
              f"| rel_err {e['rel_err_vs_true']}", flush=True)
    print(f"sel true {tr['selectivity']['d_nll_f_minus_r']:+.5f} {tr['selectivity']['ci95']} | "
          f"pred {pr['selectivity']['d_nll_f_minus_r']:+.5f}", flush=True)
    print(f"loo18 ok={sum(int(v['ok']) for v in summary['loo18_descriptive'].values())}/{len(POOL18)}; "
          f"pca19 k90={pca19['k90']} PR={pca19['participation_ratio']:.3f} totvar={pca19['total_variance']:.2f}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    F18 = _feat18()
    assert F18.shape == (18, 4) and np.linalg.matrix_rank(F18) == 4 and len(POOL18) == 18
    assert np.allclose(F18[-4], [1.0, 2.0, 1.0, 0.0]) and np.allclose(F18[-3], [1.0, 0.5, 2.0, 0.0])
    assert np.allclose(F18[-2], [1.0, 0.75, 2.0, 0.0]) and np.allclose(F18[-1], [1.0, 1.0, 2.0, 0.0])
    f = a2._feat(CAND["lam_kl"], CAND["lam_r"], CAND["steps"])
    assert np.allclose(f, [1.0, 0.625, 2.0, 0.0])
    w = a2._affine_weights(F18, f)
    assert abs(float(w.sum()) - 1.0) < 1e-9 and np.allclose(w @ F18, f)
    assert NAME == "k0625r4" and OUT.name == "exp_frontend_unlearn_r4mid" and RECOVERY_BAR == 0.48
    assert _protocol()["section"] == 49 and _protocol()["pool18"][-1] == "k1r4"
    print("code_unlearn_r4mid_probe self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["predict", "eval-pred", "relearn-pred", "train", "relearn", "summarize", "self-test"])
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
    if args.mode == "predict":
        _predict(args)
    elif args.mode == "eval-pred":
        _eval_pred(args)
    elif args.mode == "relearn-pred":
        _relearn_pred(args)
    elif args.mode == "train":
        _train(args)
    elif args.mode == "relearn":
        _relearn_real(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
