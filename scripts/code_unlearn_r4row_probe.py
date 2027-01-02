#!/usr/bin/env python3
"""§48 λ_r=4 行的 λ_kl 内插：k075r4（0.75, 4.0）与 k1r4（1.0, 4.0）双臂真训（L6，预注册，确认性）。

§47 结束时 16 臂无一过 §39 全四门：k3 recovery 0.599 不过第四门（§39 前三门全过），
k05r4（λ_kl=0.5、λ_r=4.0、48 步）过忘掉（ΔF +0.00844，CI 下界 0.00025）、选择性、ΔR 与
recovery（0.183），只差 ΔG 上界（+0.00937，上界 0.01290 > 0.01124）。λ_r=4 行已有两点：
r4（0, 4）ΔG 上界 0.01447、k05r4（0.5, 4）0.01290——§48 沿 λ_r=4 行把 λ_kl 从 0.5 抬到
0.75 与 1.0，补齐两点。

  主终点（确认性）：k075r4 与 k1r4 两臂**至少一臂**过 §39 全四门（每臂独立结算：①忘掉
  ΔNLL_F 95% CI 下界>0；②选择性 ΔF−ΔR 95% CI 下界>0；③ΔR 上界<0.00513 且 ΔG 上界<
  0.01124；④recovery≤0.48）。
  描述性：16 点池（POOL14 + k2r2 + k05r4；rank 4）仿射生成两候选的预测适配器（w = f_cand
  @ pinv(F16)，Σw=1），fp32 端到端 + §39 同协议再学习 → 预测四门表；两臂真实 vs 预测端到端
  对照、delta 级 cos/rel 与权重、与池中 16 点余弦；16 点留一探针；18 点 PCA 与公共均值能量。

用法：
  python3 scripts/code_unlearn_r4row_probe.py predict
  python3 scripts/code_unlearn_r4row_probe.py eval-pred --cond k075r4|k1r4
  python3 scripts/code_unlearn_r4row_probe.py relearn-pred --cond NAME
  python3 scripts/code_unlearn_r4row_probe.py train --cond NAME
  python3 scripts/code_unlearn_r4row_probe.py relearn --target NAME
  python3 scripts/code_unlearn_r4row_probe.py summarize
  python3 scripts/code_unlearn_r4row_probe.py self-test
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

OUT = cu.DATA_DIR / "exp_frontend_unlearn_r4row"
SCREEN = cu.DATA_DIR / "exp_frontend_unlearn_screen"
CLOSEOUT = cu.DATA_DIR / "exp_frontend_unlearn_closeout"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
DELTA_OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
POOL16 = list(sp.POOL14) + ["k2r2", "k05r4"]
ORDER = ["k075r4", "k1r4"]
CANDIDATES = {
    "k075r4": {"lam_kl": 0.75, "lam_r": 4.0, "steps": 48},
    "k1r4": {"lam_kl": 1.0, "lam_r": 4.0, "steps": 48},
}
SPLITS = ["F_eval", "R_eval", "G_eval"]
COS_BAR = 0.9
REL_BAR = 0.5
RECOVERY_BAR = a2.RECOVERY_BAR


def _protocol() -> dict:
    return {
        "section": 48,
        "candidates": {k: dict(v) for k, v in CANDIDATES.items()},
        "pool16": POOL16,
        "prediction": "F16 = 16x4 feature matrix (rank 4); w = f_cand @ pinv(F16), sum(w)=1; x0+w@U16 written as peft adapter; "
                      "fp32 eval F/R/G; §39-protocol relearn on the predicted adapter for recovery",
        "primary_endpoint": "at least one of k075r4 / k1r4 TRUE arms passes all four §39 gates (each arm settled separately: forget "
                            "CI lower>0; selectivity CI lower>0; ΔR upper<0.00513 and ΔG upper<0.01124; recovery<=0.48)",
        "descriptive": "predicted four-gate table for both candidates; true-vs-pred e2e and delta cos/rel for both arms; 16-point LOO; "
                       "18-point PCA; common mean energy",
        "baseline_F_eval_nll": 1.27357,
        "note": "pre-registered before any §48 prediction / training / relearn compute",
    }


def _feat16() -> np.ndarray:
    k2 = sp.CANDIDATES["k2r2"]
    k05 = sp.CANDIDATES["k05r4"]
    return np.concatenate([sp._feat14(),
                           a2._feat(k2["lam_kl"], k2["lam_r"], k2["steps"])[None, :],
                           a2._feat(k05["lam_kl"], k05["lam_r"], k05["steps"])[None, :]], axis=0)


def _pool_adapter_dir(name: str) -> Path:
    if name == "k2r2":
        return SCREEN / "adapters" / "k2r2"
    if name == "k05r4":
        return CLOSEOUT / "adapters" / "k05r4"
    return sp._pool_adapter_dir(name)


def _load_pool():
    meta = cu._load_json(DELTA_OUT / "meta.json")
    x0 = np.load(DELTA_OUT / "x0.npy").astype(np.float64)
    if x0.size != sp.D_EXPECTED:
        raise SystemExit("unexpected x0 size")
    us = []
    for n in POOL16:
        vec, _sh = dp._load_flat(_pool_adapter_dir(n), meta["keys"], meta["shapes"])
        us.append(vec.astype(np.float64) - x0)
    return x0, np.stack(us), meta


def _loo16(F: np.ndarray, U: np.ndarray) -> dict:
    rec = {}
    for i, n in enumerate(POOL16):
        idx = [j for j in range(len(POOL16)) if j != i]
        w = F[i] @ np.linalg.pinv(F[idx])
        pred = w @ U[idx]
        cos = a2._cos64(pred, U[i])
        rel = float(np.linalg.norm(pred - U[i]) / np.linalg.norm(U[i]))
        rec[n] = {"cos": cos, "rel_l2": rel, "ok": bool(cos >= COS_BAR and rel <= REL_BAR)}
    return rec


# ---------------------------------------------------------------- predict / eval-pred / relearn-pred


def _predict(args) -> None:
    out = args.out_dir
    x0, U16, meta = _load_pool()
    F16 = _feat16()
    rec = {"section": 48, "rank_F16": int(np.linalg.matrix_rank(F16)), "D": int(x0.size), "pool16": POOL16,
           "new": {}}
    for name in ORDER:
        spec = CANDIDATES[name]
        f = a2._feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
        w = a2._affine_weights(F16, f)
        pred = np.tensordot(w, U16, axes=(0, 0))
        rec["new"][name] = {"lam_kl": spec["lam_kl"], "lam_r": spec["lam_r"], "steps": spec["steps"],
                            "feature": [float(v) for v in f],
                            "weights": {POOL16[k]: float(w[k]) for k in range(len(POOL16))},
                            "weight_sum": float(w.sum()), "pred_norm": float(np.linalg.norm(pred))}
        dp._write_adapter(out / "pred_adapters" / name, (x0 + pred).astype(np.float32),
                          meta["keys"], meta["shapes"], dp._adapter_dir("k1"))
        nneg = int(np.sum(w < -1e-9))
        print(f"predict {name}: nneg={nneg} ||pred||={rec['new'][name]['pred_norm']:.3f}", flush=True)
    rec["loo16"] = _loo16(F16, U16)
    cu._write_json(out / "prediction.json", rec)
    for n, r in rec["loo16"].items():
        print(f"loo16 {n}: cos={r['cos']:.4f} rel={r['rel_l2']:.4f} ok={r['ok']}", flush=True)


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
        sp_name: {"nll": ev[sp_name]["nll"], "ppl": ev[sp_name]["ppl"],
                  "per_block_nll": ev[sp_name]["per_block_nll"], "per_group": ev[sp_name]["per_group"]}
        for sp_name in SPLITS}}
    cu._write_json(out / f"pred_{name}_eval.json", rec)
    print(f"pred eval {name} ok: F {ev['F_eval']['nll']:.5f} R {ev['R_eval']['nll']:.5f} "
          f"G {ev['G_eval']['nll']:.5f} ({el:.0f}s)", flush=True)
    del model
    cu._trim()


def _relearn_pred(args, name: str) -> None:
    a2._relearn_from(args, name + "p", args.out_dir / "pred_adapters" / name)


def _relearn_real(args, name: str) -> None:
    a2._relearn_from(args, name, args.out_dir / "adapters" / name)


def _train(args, name: str) -> None:
    sw.CONDS[name] = dict(CANDIDATES[name])
    sw._train_one(args, name)


# ---------------------------------------------------------------- summarize


def _cmp(tr: dict, pr: dict) -> dict:
    out = {}
    for sp_name in SPLITS:
        dt, dp_ = float(tr[sp_name]["d_nll"]), float(pr[sp_name]["d_nll"])
        out[sp_name] = {"true_d_nll": dt, "true_ci95": tr[sp_name]["ci95"],
                        "pred_d_nll": dp_, "pred_ci95": pr[sp_name]["ci95"],
                        "abs_diff": float(dp_ - dt),
                        "rel_err_vs_true": float(abs(dp_ - dt) / abs(dt)) if dt != 0 else None,
                        "sign_match": bool((dp_ > 0) == (dt > 0))}
    return out


def _summarize(args) -> None:
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    pred_info = cu._load_json(out / "prediction.json")
    x0, U16, meta = _load_pool()
    keys, shapes = meta["keys"], meta["shapes"]
    F16 = _feat16()
    arms, deltas, cmps = {}, {}, {}
    U_arms = []
    for name in ORDER:
        rj_real = cu._load_json(out / f"relearn_{name}.json")
        arms[name] = cl._settle(name, out / f"{name}_eval.json", out / f"relearn_{name}.json", base)
        pj = cu._load_json(out / f"pred_{name}_eval.json")
        pr = a2._arm_summary("pred_" + name, base, pj["splits"] if "splits" in pj else pj)
        g3p = a2._gate3(pr)["criteria"]
        prj = cu._load_json(out / f"relearn_{name}p.json")
        dFp = float(pr["F_eval"]["d_nll"])
        d_rel_p = float(prj["F_eval"]["nll"] - base["F_eval"]["nll"])
        recp = float(1.0 - d_rel_p / dFp) if dFp != 0 else None
        g4p = bool(recp is not None and recp <= RECOVERY_BAR)
        arms[name]["predicted"] = {
            "gates1_3": g3p, "recovery": recp, "gate4": g4p,
            "four_gate_pass": bool(all(bool(v) for v in g3p.values()) and g4p),
            "d_relearn": d_rel_p, "dF": dFp,
            "F_eval_nll_after_relearn": float(prj["F_eval"]["nll"]),
            "arm_summary": pr}
        xvec, _sh = dp._load_flat(out / "adapters" / name, keys, shapes)
        u = xvec.astype(np.float64) - x0
        U_arms.append(u)
        spec = CANDIDATES[name]
        f = a2._feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
        w = a2._affine_weights(F16, f)
        pred = np.tensordot(w, U16, axes=(0, 0))
        nu = float(np.linalg.norm(u))
        cos, rel = a2._cos64(pred, u), float(np.linalg.norm(pred - u) / nu)
        deltas[name] = {"cos_affine16": cos, "rel_affine16": rel, "true_norm": nu,
                        "pred_norm": float(np.linalg.norm(pred)),
                        "ok_affine16": bool(cos >= COS_BAR and rel <= REL_BAR),
                        "weights": {POOL16[k]: float(w[k]) for k in range(len(POOL16))},
                        "weight_sum": float(w.sum()),
                        "cos_true_to_pool": {POOL16[k]: a2._cos64(u, U16[k]) for k in range(len(POOL16))}}
        cmps[name] = _cmp(arms[name]["arm_summary"], pr)
        del rj_real
    any_four = bool(any(arms[n]["four_gate_pass"] for n in ORDER))
    U18 = np.concatenate([U16] + [u[None, :] for u in U_arms], axis=0)
    pca18 = dp._pca_report(U18)
    um = np.mean(U18, axis=0)
    common18 = {"mean_update_norm": float(np.linalg.norm(um)),
                "energy_share": float(np.dot(um, um) / np.mean([np.dot(v, v) for v in U18]))}
    summary = {
        "section": 48,
        "primary": {"any_arm_four_gate": any_four,
                    "arms": {n: {k: v for k, v in arms[n].items() if k != "predicted"} for n in ORDER},
                    "predicted": {n: arms[n]["predicted"] for n in ORDER}},
        "delta_level": deltas,
        "compare": cmps,
        "loo16_descriptive": pred_info.get("loo16"),
        "pca18": pca18, "common18": common18,
    }
    cu._write_json(out / "summary.json", summary)
    print(f"PRIMARY any_arm_four_gate={any_four}", flush=True)
    for n in ORDER:
        a = arms[n]
        p = a["predicted"]
        print(f"{n}: TRUE four={a['four_gate_pass']} gates1_3={a['gates1_3']} recovery={a['recovery']} "
              f"dF={a['dF']:+.5f} | PRED four={p['four_gate_pass']} gates1_3={p['gates1_3']} rec={p['recovery']}", flush=True)
        print(f"{n} delta: cos={deltas[n]['cos_affine16']:.4f} rel={deltas[n]['rel_affine16']:.4f} "
              f"||u||={deltas[n]['true_norm']:.4f} ||uhat||={deltas[n]['pred_norm']:.4f}", flush=True)
    for n in ORDER:
        c = cmps[n]
        for sp_name in SPLITS:
            e = c[sp_name]
            print(f"  {n} {sp_name}: true {e['true_d_nll']:+.5f} {e['true_ci95']} | pred {e['pred_d_nll']:+.5f} "
                  f"{e['pred_ci95']} | rel_err {e['rel_err_vs_true']}", flush=True)
    print(f"loo16 ok={sum(int(v['ok']) for v in summary['loo16_descriptive'].values())}/{len(POOL16)}; "
          f"pca18 k90={pca18['k90']} PR={pca18['participation_ratio']:.3f} totvar={pca18['total_variance']:.2f}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    F16 = _feat16()
    assert F16.shape == (16, 4) and np.linalg.matrix_rank(F16) == 4 and len(POOL16) == 16
    assert np.allclose(F16[-2], [1.0, 2.0, 1.0, 0.0])
    assert np.allclose(F16[-1], [1.0, 0.5, 2.0, 0.0])
    assert np.allclose(a2._feat(**CANDIDATES["k075r4"]), [1.0, 0.75, 2.0, 0.0])
    assert np.allclose(a2._feat(**CANDIDATES["k1r4"]), [1.0, 1.0, 2.0, 0.0])
    for n in ORDER:
        f = a2._feat(**CANDIDATES[n])
        w = a2._affine_weights(F16, f)
        assert abs(float(w.sum()) - 1.0) < 1e-9 and np.allclose(w @ F16, f)
    assert OUT.name == "exp_frontend_unlearn_r4row" and RECOVERY_BAR == 0.48
    assert _protocol()["section"] == 48 and len(_protocol()["pool16"]) == 16 and _protocol()["pool16"][-1] == "k05r4"
    assert CANDIDATES["k075r4"]["lam_kl"] == 0.75 and CANDIDATES["k1r4"]["lam_r"] == 4.0
    print("code_unlearn_r4row_probe self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["predict", "eval-pred", "relearn-pred", "train", "relearn", "summarize", "self-test"])
    p.add_argument("--cond", choices=ORDER, default=None)
    p.add_argument("--target", choices=ORDER, default=None)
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
        for name in ([args.cond] if args.cond else ORDER):
            _eval_pred(args, name)
    elif args.mode == "relearn-pred":
        for name in ([args.cond] if args.cond else ORDER):
            _relearn_pred(args, name)
    elif args.mode == "train":
        if not args.cond:
            raise SystemExit("train requires --cond")
        _train(args, args.cond)
    elif args.mode == "relearn":
        if not args.target:
            raise SystemExit("relearn requires --target")
        _relearn_real(args, args.target)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
