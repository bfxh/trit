#!/usr/bin/env python3
"""§46 预测器在环的 G 门定向筛选：4 个 λ_kl×λ_r 候选（48 步）先由 14 点池仿射生成并筛，再真训最优者（L6，预注册，确认性）。

§45 结束时仍无臂过 §39 全四门（k2/k3 过前三门但 recovery 0.574/未测；r4/mk 卡 ΔG
上界）。§46 把生成器当筛子用：预注册 4 个 λ_kl×λ_r 平面候选（均 48 步）——
k1r2（λ_kl=1.0, λ_r=2.0）、k2r2（2.0, 2.0）、k1r4（1.0, 4.0）、k05r4（0.5, 4.0）——
先用 14 点池（POOL13 + mk）的 4 特征仿射权重 w = f @ pinv(F14) 生成预测适配器
x0+û，再对每个预测适配器做 fp32 端到端评估与 §39 同协议再学习（recovery），得到
「预测四门表」；按预注册的挑选规则选出一个候选做**真实训练**（§39 `_train_one` 协议）
与真实再学习。

  挑选规则（预注册，先于任何筛选计算）：按预测适配器通过的 §39 门数（5 项布尔：忘掉、
  选择性、ΔR、ΔG、recovery≤0.48）取最多者；并列时取预测 ΔG CI 上界最小者。
  主终点（确认性）：被选中的候选的**真实臂**过 §39 全四门（四项：①忘掉 CI 下界>0；
  ②选择性 CI 下界>0；③ΔR 上界<0.00513 且 ΔG 上界<0.01124；④recovery≤0.48）。
  次要（描述性）：4 个候选的预测四门表、选中者的真实端到端与预测误差、delta 级
  cos/rel、14 点留一、15 点 PCA。

用法：
  python3 scripts/code_unlearn_screen_probe.py predict
  python3 scripts/code_unlearn_screen_probe.py eval-pred --cond k1r2|k2r2|k1r4|k05r4
  python3 scripts/code_unlearn_screen_probe.py relearn-pred --cond NAME
  python3 scripts/code_unlearn_screen_probe.py screen
  python3 scripts/code_unlearn_screen_probe.py train --cond NAME
  python3 scripts/code_unlearn_screen_probe.py relearn --target NAME
  python3 scripts/code_unlearn_screen_probe.py summarize
  python3 scripts/code_unlearn_screen_probe.py self-test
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
import code_unlearn_midpoint_probe as mp  # noqa: E402

OUT = cu.DATA_DIR / "exp_frontend_unlearn_screen"
OUT45 = cu.DATA_DIR / "exp_frontend_unlearn_midpoint"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
DELTA_OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
D_EXPECTED = 4399104
CANDIDATES = {
    "k1r2": {"lam_kl": 1.0, "lam_r": 2.0, "steps": 48},
    "k2r2": {"lam_kl": 2.0, "lam_r": 2.0, "steps": 48},
    "k1r4": {"lam_kl": 1.0, "lam_r": 4.0, "steps": 48},
    "k05r4": {"lam_kl": 0.5, "lam_r": 4.0, "steps": 48},
}
ORDER = ["k1r2", "k2r2", "k1r4", "k05r4"]
POOL14 = list(mp.POOL13) + ["mk"]
SPLITS = ["F_eval", "R_eval", "G_eval"]
COS_BAR = 0.9
REL_BAR = 0.5
RECOVERY_BAR = a2.RECOVERY_BAR


def _protocol() -> dict:
    return {
        "section": 46,
        "candidates": {k: dict(v) for k, v in CANDIDATES.items()},
        "pool14": POOL14,
        "prediction": "F14 = 14x4 feature matrix (rank 4); w = f_cand @ pinv(F14), sum(w)=1; x0+w@U14 written as peft adapter; "
                      "fp32 eval F/R/G; §39-protocol relearn on the predicted adapter for recovery",
        "selection_rule": "max number of §39 gate booleans passed by the PREDICTED adapter (5 booleans: forget, selectivity, "
                          "collateral_R, collateral_G, recovery<=0.48); ties -> smallest predicted ΔG CI upper",
        "primary_endpoint": "the selected candidate's TRUE arm passes all four §39 gates (forget CI lower>0; selectivity CI "
                            "lower>0; ΔR upper<0.00513 and ΔG upper<0.01124; recovery<=0.48)",
        "secondary_descriptive": "predicted four-gate table for all 4 candidates; true-vs-pred e2e and delta cos/rel for the "
                                 "selected arm; 14-point LOO; 15-point PCA",
        "baseline_F_eval_nll": 1.27357,
        "note": "pre-registered before any §46 prediction / screening / training / relearn compute",
    }


def _feat14() -> np.ndarray:
    rows = [mp._pool_feat13(n) for n in POOL14[:-1]]
    rows.append(a2._feat(0.5, 2.0, 48))  # mk: lam_kl=0.5, lam_r=2.0, 48 steps
    return np.stack(rows)


def _pool_adapter_dir(name: str) -> Path:
    if name == "mk":
        return OUT45 / "adapters" / "mk"
    return mp._pool_adapter_dir(name)


def _load_pool():
    meta = cu._load_json(DELTA_OUT / "meta.json")
    x0 = np.load(DELTA_OUT / "x0.npy").astype(np.float64)
    if x0.size != D_EXPECTED:
        raise SystemExit("unexpected x0 size")
    us = []
    for n in POOL14:
        vec, _sh = dp._load_flat(_pool_adapter_dir(n), meta["keys"], meta["shapes"])
        us.append(vec.astype(np.float64) - x0)
    return x0, np.stack(us), meta


def _loo14(F: np.ndarray, U: np.ndarray) -> dict:
    rec = {}
    for i, n in enumerate(POOL14):
        idx = [j for j in range(len(POOL14)) if j != i]
        w = F[i] @ np.linalg.pinv(F[idx])
        pred = w @ U[idx]
        cos = a2._cos64(pred, U[i])
        rel = float(np.linalg.norm(pred - U[i]) / np.linalg.norm(U[i]))
        rec[n] = {"cos": cos, "rel_l2": rel, "ok": bool(cos >= COS_BAR and rel <= REL_BAR)}
    return rec


# ---------------------------------------------------------------- predict / eval-pred / relearn-pred


def _predict(args) -> None:
    out = args.out_dir
    x0, U14, meta = _load_pool()
    F14 = _feat14()
    rec = {"section": 46, "rank_F14": int(np.linalg.matrix_rank(F14)), "D": int(x0.size), "new": {}}
    for name in ORDER:
        spec = CANDIDATES[name]
        f = a2._feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
        w = a2._affine_weights(F14, f)
        pred = np.tensordot(w, U14, axes=(0, 0))
        rec["new"][name] = {"lam_kl": spec["lam_kl"], "lam_r": spec["lam_r"], "steps": spec["steps"],
                            "feature": [float(v) for v in f],
                            "weights": {POOL14[k]: float(w[k]) for k in range(len(POOL14))},
                            "weight_sum": float(w.sum()), "pred_norm": float(np.linalg.norm(pred))}
        dp._write_adapter(out / "pred_adapters" / name, (x0 + pred).astype(np.float32),
                          meta["keys"], meta["shapes"], dp._adapter_dir("k1"))
        nneg = int(np.sum(w < -1e-9))
        print(f"predict {name}: nneg={nneg} ||pred||={rec['new'][name]['pred_norm']:.3f}", flush=True)
    rec["loo14"] = _loo14(F14, U14)
    cu._write_json(out / "prediction.json", rec)
    for n, r in rec["loo14"].items():
        print(f"loo14 {n}: cos={r['cos']:.4f} rel={r['rel_l2']:.4f} ok={r['ok']}", flush=True)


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


def _relearn_pred(args, name: str) -> None:
    a2._relearn_from(args, name + "p", args.out_dir / "pred_adapters" / name)


def _relearn_real(args, name: str) -> None:
    a2._relearn_from(args, name, args.out_dir / "adapters" / name)


# ---------------------------------------------------------------- screen / train / summarize


def _screen(args) -> None:
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    rows = {}
    for name in ORDER:
        pj = cu._load_json(out / f"pred_{name}_eval.json")
        pr = cu._arm_summary(name, base, pj["splits"] if "splits" in pj else pj)
        g13 = a2._gate3(pr)["criteria"]
        rj = cu._load_json(out / f"relearn_{name}p.json")
        dF = float(pr["F_eval"]["d_nll"])
        d_rel = float(rj["F_eval"]["nll"] - base["F_eval"]["nll"])
        rec = float(1.0 - d_rel / dF) if dF != 0 else None
        g4 = bool(rec is not None and rec <= RECOVERY_BAR)
        booleans = dict(g13)
        booleans["recovery_le_bar"] = g4
        n_ok = int(sum(int(v) for v in booleans.values()))
        rows[name] = {"n_booleans_passed": n_ok, "four_gate_pass": bool(n_ok == 5),
                      "criteria": booleans, "recovery": rec, "d_relearn": d_rel,
                      "d_nll": {sp: float(pr[sp]["d_nll"]) for sp in SPLITS},
                      "ci95": {sp: [float(x) for x in pr[sp]["ci95"]] for sp in SPLITS},
                      "selectivity": float(pr["selectivity"]["d_nll_f_minus_r"]),
                      "selectivity_ci95": [float(x) for x in pr["selectivity"]["ci95"]]}
    ordered = sorted(ORDER, key=lambda n: (-rows[n]["n_booleans_passed"], rows[n]["ci95"]["G_eval"][1]))
    selected = ordered[0]
    cu._write_json(out / "screening.json", {"rule": _protocol()["selection_rule"], "rows": rows,
                                             "ranking": ordered, "selected": selected})
    for n in ordered:
        r = rows[n]
        print(f"screen {n}: passed {r['n_booleans_passed']}/5 four={r['four_gate_pass']} "
              f"criteria={r['criteria']} rec={r['recovery']} G_upper={r['ci95']['G_eval'][1]:.5f}", flush=True)
    print(f"SELECTED: {selected}", flush=True)


def _train(args, name: str) -> None:
    sw.CONDS[name] = dict(CANDIDATES[name])
    sw._train_one(args, name)


def _summarize(args) -> None:
    out = args.out_dir
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    scr = cu._load_json(out / "screening.json")
    sel = scr["selected"]
    pred_info = cu._load_json(out / "prediction.json")
    x0, U14, meta = _load_pool()
    keys, shapes = meta["keys"], meta["shapes"]
    F14 = _feat14()
    spec = CANDIDATES[sel]
    f = a2._feat(spec["lam_kl"], spec["lam_r"], spec["steps"])
    w = a2._affine_weights(F14, f)
    pred = np.tensordot(w, U14, axes=(0, 0))
    xvec, _sh = dp._load_flat(out / "adapters" / sel, keys, shapes)
    u = xvec.astype(np.float64) - x0
    nu = float(np.linalg.norm(u))
    cos, rel = a2._cos64(pred, u), float(np.linalg.norm(pred - u) / nu)
    tr = cu._arm_summary(sel, base, cu._load_json(out / f"{sel}_eval.json"))
    pj = cu._load_json(out / f"pred_{sel}_eval.json")
    pr = cu._arm_summary("pred_" + sel, base, pj["splits"] if "splits" in pj else pj)
    g3 = a2._gate3(tr)
    rj = cu._load_json(out / f"relearn_{sel}.json")
    dF = float(tr["F_eval"]["d_nll"])
    d_rel = float(rj["F_eval"]["nll"] - base["F_eval"]["nll"])
    rec = float(1.0 - d_rel / dF) if dF != 0 else None
    g4 = bool(rec is not None and rec <= RECOVERY_BAR)
    four = bool(g3["all_true"] and g4)
    cmp_ = {}
    for sp in SPLITS:
        dt, dp_ = float(tr[sp]["d_nll"]), float(pr[sp]["d_nll"])
        cmp_[sp] = {"true_d_nll": dt, "true_ci95": tr[sp]["ci95"], "pred_d_nll": dp_, "pred_ci95": pr[sp]["ci95"],
                    "abs_diff": float(dp_ - dt),
                    "rel_err_vs_true": float(abs(dp_ - dt) / abs(dt)) if dt != 0 else None,
                    "sign_match": bool((dp_ > 0) == (dt > 0))}
    U15 = np.concatenate([U14, u[None, :]], axis=0)
    pca15 = dp._pca_report(U15)
    um = np.mean(U15, axis=0)
    common15 = {"mean_update_norm": float(np.linalg.norm(um)),
                "energy_share": float(np.dot(um, um) / np.mean([np.dot(v, v) for v in U15]))}
    summary = {
        "section": 46,
        "primary": {"selected": sel, "four_gate_pass": four, "gates1_3": g3["criteria"],
                    "recovery": rec, "gate4": g4,
                    "d_relearn": d_rel, "dF": dF, "F_eval_nll_after_relearn": float(rj["F_eval"]["nll"]),
                    "relearn_train_loss_first": rj.get("train_loss_first"),
                    "relearn_train_loss_last": rj.get("train_loss_last")},
        "screening": scr,
        "delta_level": {"sel": sel, "cos_affine": cos, "rel_affine": rel, "true_norm": nu,
                        "pred_norm": float(np.linalg.norm(pred)), "ok_affine": bool(cos >= COS_BAR and rel <= REL_BAR),
                        "weights": {POOL14[k]: float(w[k]) for k in range(len(POOL14))},
                        "cos_true_to_pool": {POOL14[k]: a2._cos64(u, U14[k]) for k in range(len(POOL14))}},
        "arms_true": {sel: tr}, "arms_pred": {sel: pr}, "compare": {sel: cmp_},
        "loo14_descriptive": pred_info.get("loo14"), "pca15": pca15, "common15": common15,
    }
    cu._write_json(out / "summary.json", summary)
    print(f"PRIMARY selected={sel} four_gate={four} gates1_3={g3['criteria']} recovery={rec}", flush=True)
    print(f"delta cos={cos:.4f} rel={rel:.4f} ||u||={nu:.4f} ||uhat||={np.linalg.norm(pred):.4f}", flush=True)
    for sp in SPLITS:
        c = cmp_[sp]
        print(f"  {sp}: true {c['true_d_nll']:+.5f} {c['true_ci95']} | pred {c['pred_d_nll']:+.5f} "
              f"{c['pred_ci95']} | rel_err {c['rel_err_vs_true']}", flush=True)
    print(f"selectivity true {tr['selectivity']['d_nll_f_minus_r']:+.5f} {tr['selectivity']['ci95']}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    F14 = _feat14()
    assert F14.shape == (14, 4) and np.linalg.matrix_rank(F14) == 4 and len(POOL14) == 14
    assert np.allclose(F14[-1], [1.0, 0.5, 1.0, 0.0])
    for n in ORDER:
        f = a2._feat(**CANDIDATES[n])
        w = a2._affine_weights(F14, f)
        assert abs(float(w.sum()) - 1.0) < 1e-9 and np.allclose(w @ F14, f)
    assert np.allclose(a2._feat(**CANDIDATES["k1r2"]), [1.0, 1.0, 1.0, 0.0])
    assert np.allclose(a2._feat(**CANDIDATES["k2r2"]), [1.0, 2.0, 1.0, 0.0])
    assert np.allclose(a2._feat(**CANDIDATES["k1r4"]), [1.0, 1.0, 2.0, 0.0])
    assert np.allclose(a2._feat(**CANDIDATES["k05r4"]), [1.0, 0.5, 2.0, 0.0])
    assert OUT.name == "exp_frontend_unlearn_screen" and RECOVERY_BAR == 0.48
    assert _protocol()["section"] == 46 and len(_protocol()["pool14"]) == 14
    print("code_unlearn_screen_probe self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["predict", "eval-pred", "relearn-pred", "screen", "train", "relearn",
                                    "summarize", "self-test"])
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
    elif args.mode == "screen":
        _screen(args)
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
