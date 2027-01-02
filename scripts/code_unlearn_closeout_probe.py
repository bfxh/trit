#!/usr/bin/env python3
"""§47 四门图谱收口：k3 recovery 结算（主终点）+ k05r4 真臂（第二确认项）+ 15 点池 delta 描述（L6，预注册）。

§46 结束时 15 臂无一过 §39 全四门：k2/k3/k2r2 过前三门（k2 0.574、k2r2 0.672 均卡第四门；
k3 的 recovery 仍未测），r4/mk 卡 ΔG 门；§46 预测里唯一过 recovery 门（0.316）的 4/5 候选
k05r4 的真臂未训（其预测忘掉门不过：F CI 下界 −0.00085）。§47 把这两处空缺一起补上：
(A) 主终点：对 §44 已训的 k3 适配器（λ_kl=3.0、λ_r=1.0、48 步）按 §39 同协议做再学习，
    结算 gate 4；k3 的 gates 1–3 在 §44 已过（ΔF +0.02010 [0.01156, 0.03138]、选择性
    +0.01829 [0.00921, 0.02972]、ΔR +0.00181 [−0.00024, 0.00397]、ΔG +0.00478
    [0.00243, 0.00708]）→ 若 recovery ≤ 0.48 则 k3 为 §38 以来首个过全四门的臂。
(B) 第二确认项：k05r4（λ_kl=0.5、λ_r=4.0、48 步）按 §39 `_train_one` 协议真训 + fp32 端到端
    + §39 同协议再学习 → 四门结算。
(C) 描述性：k05r4 的 15 点池（POOL14 + k2r2）仿射 delta 级 cos/rel、15 点留一、16 点 PCA。

用法：
  python3 scripts/code_unlearn_closeout_probe.py relearn-k3
  python3 scripts/code_unlearn_closeout_probe.py train-k05r4
  python3 scripts/code_unlearn_closeout_probe.py relearn-k05r4
  python3 scripts/code_unlearn_closeout_probe.py summarize
  python3 scripts/code_unlearn_closeout_probe.py self-test
"""

from __future__ import annotations

import argparse
import sys
import time
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import code_unlearn_frontend as cu  # noqa: E402
import code_unlearn_frontend_sweep as sw  # noqa: E402
import code_unlearn_delta_probe as dp  # noqa: E402
import code_unlearn_axes2_probe as a2  # noqa: E402
import code_unlearn_screen_probe as sp  # noqa: E402

OUT = cu.DATA_DIR / "exp_frontend_unlearn_closeout"
AXES2 = cu.DATA_DIR / "exp_frontend_unlearn_axes2"
SCREEN = cu.DATA_DIR / "exp_frontend_unlearn_screen"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
DELTA_OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
POOL15 = list(sp.POOL14) + ["k2r2"]
SPLITS = ["F_eval", "R_eval", "G_eval"]
RECOVERY_BAR = a2.RECOVERY_BAR
K05R4 = dict(sp.CANDIDATES["k05r4"])
K2R2 = dict(sp.CANDIDATES["k2r2"])


def _protocol() -> dict:
    return {
        "section": 47,
        "primary_endpoint": "k3 true arm (λ_kl=3.0, λ_r=1.0, 48 steps; §44 adapter, gates 1–3 already met in §44) passes §39 gate 4: "
                            "§39-protocol relearn recovery ≤ 0.48 -> first arm passing all four §39 gates",
        "secondary_endpoint": "k05r4 true arm (λ_kl=0.5, λ_r=4.0, 48 steps; §39 `_train_one` + §39-protocol relearn) passes all four §39 gates",
        "descriptive": "k05r4 delta-level cos/rel vs 15-point pool (POOL14 + k2r2) affine prediction; 15-point LOO; 16-point PCA; "
                       "§46 predicted k05r4 row reference",
        "pool15": POOL15,
        "recovery_bar": RECOVERY_BAR,
        "note": "pre-registered before any §47 relearn / training / delta compute",
    }


def _feat15() -> np.ndarray:
    return np.concatenate([sp._feat14(), a2._feat(K2R2["lam_kl"], K2R2["lam_r"], K2R2["steps"])[None, :]], axis=0)


def _pool_adapter_dir(name: str) -> Path:
    if name == "k2r2":
        return SCREEN / "adapters" / "k2r2"
    return sp._pool_adapter_dir(name)


def _load_pool15():
    meta = cu._load_json(DELTA_OUT / "meta.json")
    x0 = np.load(DELTA_OUT / "x0.npy").astype(np.float64)
    us = []
    for n in POOL15:
        vec, _sh = dp._load_flat(_pool_adapter_dir(n), meta["keys"], meta["shapes"])
        us.append(vec.astype(np.float64) - x0)
    return x0, np.stack(us), meta


def _loo15(F: np.ndarray, U: np.ndarray) -> dict:
    rec = {}
    for i, n in enumerate(POOL15):
        idx = [j for j in range(len(POOL15)) if j != i]
        w = F[i] @ np.linalg.pinv(F[idx])
        pred = w @ U[idx]
        cos = a2._cos64(pred, U[i])
        rel = float(np.linalg.norm(pred - U[i]) / np.linalg.norm(U[i]))
        rec[n] = {"cos": cos, "rel_l2": rel, "ok": bool(cos >= sp.COS_BAR and rel <= sp.REL_BAR)}
    return rec


def _settle(name: str, eval_path: Path, relearn_path: Path, base: dict) -> dict:
    tr = cu._arm_summary(name, base, cu._load_json(eval_path))
    g3 = a2._gate3(tr)
    rj = cu._load_json(relearn_path)
    dF = float(tr["F_eval"]["d_nll"])
    d_rel = float(rj["F_eval"]["nll"] - base["F_eval"]["nll"])
    rec = float(1.0 - d_rel / dF) if dF != 0 else None
    g4 = bool(rec is not None and rec <= RECOVERY_BAR)
    return {"arm": name, "four_gate_pass": bool(g3["all_true"] and g4), "gates1_3": g3["criteria"],
            "recovery": rec, "gate4": g4, "d_relearn": d_rel, "dF": dF,
            "F_eval_nll_after_relearn": float(rj["F_eval"]["nll"]),
            "relearn_train_loss_first": rj.get("train_loss_first"),
            "relearn_train_loss_last": rj.get("train_loss_last"),
            "relearn_elapsed_sec": rj.get("elapsed_sec"), "arm_summary": tr}


# ---------------------------------------------------------------- steps


def _relearn_k3(args) -> None:
    src = AXES2 / "adapters" / "k3"
    if not (src / "adapter_model.safetensors").is_file():
        raise SystemExit(f"missing §44 k3 adapter: {src}")
    t0 = time.time()
    a2._relearn_from(args, "k3", src)
    print(f"relearn k3 done ({time.time() - t0:.0f}s)", flush=True)


def _train_k05r4(args) -> None:
    sw.CONDS["k05r4"] = dict(K05R4)
    sw._train_one(args, "k05r4")


def _relearn_k05r4(args) -> None:
    src = args.out_dir / "adapters" / "k05r4"
    if not (src / "adapter_model.safetensors").is_file():
        raise SystemExit(f"missing k05r4 adapter: {src}")
    a2._relearn_from(args, "k05r4", src)


# ---------------------------------------------------------------- summarize


def _summarize(args) -> None:
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    k3 = _settle("k3", AXES2 / "k3_eval.json", out / "relearn_k3.json", base)
    k05 = _settle("k05r4", out / "k05r4_eval.json", out / "relearn_k05r4.json", base)
    x0, U15, meta = _load_pool15()
    keys, shapes = meta["keys"], meta["shapes"]
    F15 = _feat15()
    f = a2._feat(K05R4["lam_kl"], K05R4["lam_r"], K05R4["steps"])
    w = a2._affine_weights(F15, f)
    pred = np.tensordot(w, U15, axes=(0, 0))
    xvec, _sh = dp._load_flat(out / "adapters" / "k05r4", keys, shapes)
    u = xvec.astype(np.float64) - x0
    nu = float(np.linalg.norm(u))
    cos, rel = a2._cos64(pred, u), float(np.linalg.norm(pred - u) / nu)
    w14 = a2._affine_weights(sp._feat14(), f)
    pred14 = np.tensordot(w14, U15[:len(sp.POOL14)], axes=(0, 0))
    cos14, rel14 = a2._cos64(pred14, u), float(np.linalg.norm(pred14 - u) / nu)
    pv, _sh2 = dp._load_flat(SCREEN / "pred_adapters" / "k05r4", keys, shapes)
    pdelta = pv.astype(np.float64) - x0
    cos_pred46, rel_pred46 = a2._cos64(pdelta, u), float(np.linalg.norm(pdelta - u) / nu)
    scr = cu._load_json(SCREEN / "screening.json")
    U16 = np.concatenate([U15, u[None, :]], axis=0)
    pca16 = dp._pca_report(U16)
    um = np.mean(U16, axis=0)
    common16 = {"mean_update_norm": float(np.linalg.norm(um)),
                "energy_share": float(np.dot(um, um) / np.mean([np.dot(v, v) for v in U16]))}
    summary = {
        "section": 47,
        "primary": {k: v for k, v in k3.items()},
        "secondary": {k: v for k, v in k05.items()},
        "delta_level": {"arm": "k05r4", "pool": POOL15, "cos_affine15": cos, "rel_affine15": rel,
                        "true_norm": nu, "pred_norm": float(np.linalg.norm(pred)),
                        "cos_affine14": cos14, "rel_affine14": rel14,
                        "cos_pred46_vs_true": cos_pred46, "rel_pred46_vs_true": rel_pred46,
                        "ok_affine15": bool(cos >= sp.COS_BAR and rel <= sp.REL_BAR),
                        "weights": {POOL15[k]: float(w[k]) for k in range(len(POOL15))},
                        "cos_true_to_pool": {POOL15[k]: a2._cos64(u, U15[k]) for k in range(len(POOL15))}},
        "loo15_descriptive": _loo15(F15, U15),
        "pca16": pca16, "common16": common16,
        "screening46_row": scr["rows"].get("k05r4"),
        "k3_pred44": cu._load_json(AXES2 / "summary.json").get("primary"),
    }
    cu._write_json(out / "summary.json", summary)
    for tag, r in [("PRIMARY k3", k3), ("SECONDARY k05r4", k05)]:
        print(f"{tag}: four_gate={r['four_gate_pass']} gates1_3={r['gates1_3']} recovery={r['recovery']} "
              f"dF={r['dF']:+.5f} d_relearn={r['d_relearn']:+.5f} F_after={r['F_eval_nll_after_relearn']:.5f}", flush=True)
    print(f"delta k05r4: cos15={cos:.4f} rel15={rel:.4f} cos14={cos14:.4f} rel14={rel14:.4f} "
          f"cos(pred46,true)={cos_pred46:.4f} ||u||={nu:.4f} ||uhat||={np.linalg.norm(pred):.4f}", flush=True)
    print(f"loo15 ok={sum(int(v['ok']) for v in summary['loo15_descriptive'].values())}/{len(POOL15)}; "
          f"pca16 k90={pca16['k90']} PR={pca16['participation_ratio']:.3f} totvar={pca16['total_variance']:.2f}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    F15 = _feat15()
    assert F15.shape == (15, 4) and np.linalg.matrix_rank(F15) == 4 and len(POOL15) == 15
    assert np.allclose(F15[-1], [1.0, 2.0, 1.0, 0.0])
    f = a2._feat(K05R4["lam_kl"], K05R4["lam_r"], K05R4["steps"])
    assert np.allclose(f, [1.0, 0.5, 2.0, 0.0])
    w = a2._affine_weights(F15, f)
    assert abs(float(w.sum()) - 1.0) < 1e-9 and np.allclose(w @ F15, f)
    assert K05R4 == {"lam_kl": 0.5, "lam_r": 4.0, "steps": 48}
    assert OUT.name == "exp_frontend_unlearn_closeout" and RECOVERY_BAR == 0.48
    assert _protocol()["section"] == 47 and _protocol()["pool15"][-1] == "k2r2"
    print("code_unlearn_closeout_probe self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["relearn-k3", "train-k05r4", "relearn-k05r4", "summarize", "self-test"])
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
    if args.mode == "relearn-k3":
        _relearn_k3(args)
    elif args.mode == "train-k05r4":
        _train_k05r4(args)
    elif args.mode == "relearn-k05r4":
        _relearn_k05r4(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
