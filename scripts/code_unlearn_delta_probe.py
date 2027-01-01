#!/usr/bin/env python3
"""§40 delta 可生成性检验：Qwen2.5-Coder-0.5B 的 6 个 LoRA 遗忘 update 的几何与留一可预测性（L6，预注册，探索性）。

数据（只读，不重训不重评）：§38 Arm A（b0）与 §39 五个新条件（k1 / r4 / r025 / s96 /
comb）的 peft LoRA 适配器（r=8，alpha=16，7 投影，336 个 fp32 张量）。全部适配器共享
同一 LoRA 初值 x0（seed 20270101 重建）；update u_c = x_c - x0 ∈ R^4399104。
检验：update 的范数 / 余弦矩阵 / 共享均值 / 居中 PCA 谱；留一仿射线性探针
（特征 (1, lam_kl, log2 lam_r, log2(steps/48))）；并对预测 delta x0 + pred(u_i)
做端到端 NLL 复核（F_eval / R_eval / G_eval）。

用法：
  python3 scripts/code_unlearn_delta_probe.py probe
  python3 scripts/code_unlearn_delta_probe.py eval [--cond b0|k1|r4|r025|s96|comb]
  python3 scripts/code_unlearn_delta_probe.py summarize
  python3 scripts/code_unlearn_delta_probe.py self-test
"""

from __future__ import annotations

import argparse
import json
import math
import shutil
import sys
import time
from pathlib import Path

import numpy as np
import torch

sys.path.insert(0, str(Path(__file__).resolve().parent))
import code_unlearn_frontend as cu  # noqa: E402

OUT = cu.DATA_DIR / "exp_frontend_unlearn_delta_probe"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
D_EXPECTED = 4399104
CONDS = {
    "b0": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 48},
    "k1": {"lam_kl": 1.0, "lam_r": 1.0, "steps": 48},
    "r4": {"lam_kl": 0.0, "lam_r": 4.0, "steps": 48},
    "r025": {"lam_kl": 0.0, "lam_r": 0.25, "steps": 48},
    "s96": {"lam_kl": 0.0, "lam_r": 1.0, "steps": 96},
    "comb": {"lam_kl": 1.0, "lam_r": 4.0, "steps": 96},
}
ORDER = ["b0", "k1", "r4", "r025", "s96", "comb"]
SPLITS = ["F_eval", "R_eval", "G_eval"]
COS_BAR = 0.9
REL_BAR = 0.5
MIN_PASS = 4


def _protocol() -> dict:
    return {
        "section": 40,
        "question": "can the 6 Qwen2.5-Coder-0.5B LoRA forgetting updates be predicted without training "
                    "from the 3 scalar hyperparameters (lam_kl, lam_r, steps)?",
        "reuses": {
            "adapters": "exp_frontend_unlearn/arm_a_adapter (b0) + exp_frontend_unlearn_sweep/adapters/"
                        "{k1,r4,r025,s96,comb}; read-only, no retraining, no re-evaluation of true states",
            "base_eval": "exp_frontend_unlearn_sweep/base_eval.json (per-block nll, §39 recomputed base)",
            "true_arms": "exp_frontend_unlearn_sweep/summary.json (arms + b0_ref + relearn)",
        },
        "delta_definition": "peft LoRA adapter tensors flattened and concatenated in sorted safetensors-key order; "
                            "D = 4399104 (336 tensors, fp32); update u_c = x_c - x0, x0 = re-initialised LoRA "
                            "(torch.manual_seed(20270101) -> bf16 base load -> get_peft_model, same order as the "
                            "training scripts; shared by all 6 adapters, checked before pre-registration)",
        "features": ["intercept", "lam_kl", "log2(lam_r)", "log2(steps/48)"],
        "conds": {k: dict(v) for k, v in CONDS.items()},
        "primary_endpoint": {
            "kind": "leave-one-out affine linear probe in update space",
            "fit": "for held-out i: OLS of U_{-i} on F_{-i} (5 rows, 4 features, full column rank 4 -> unique fit; "
                   "1 residual dof); w = f_i @ pinv(F_{-i}), pred u_i = sum_j w_j u_j (w sums to 1 by construction)",
            "metrics": "cos_i = cos(pred u_i, u_i); rel_i = ||pred u_i - u_i|| / ||u_i||; baseline m_i = mean of the "
                       "other 5 updates (baseline_cos_i, baseline_rel_l2_i)",
            "criteria": "ALL: (1) >= 4 of 6 conditions with cos_i >= 0.9 AND rel_i <= 0.5; "
                        "(2) mean(rel_i) < mean(baseline_rel_l2_i)",
        },
        "secondary_endpoints": "norms and 6x6 cosine matrix of updates; common-mean energy share; centered PCA "
                               "spectrum (5 nonzero eigvals, var ratios, cum, participation ratio, k90); in-sample "
                               "affine residual; end-to-end eval of predicted adapters x0+pred(u_i) on F_eval / "
                               "R_eval / G_eval (dNLL vs base with block bootstrap CI, sign match, rel err vs §39 "
                               "true dNLL); scalar metric LOO prediction (dNLL_F/R/G, recovery)",
        "note": "pre-registered before any §40 PCA / cosine / LOO / predicted-adapter evaluation computation "
                "(only x0 reconstruction and adapter key/shape checks were done)",
    }


# ---------------------------------------------------------------- helpers


def _adapter_dir(name: str) -> Path:
    if name == "b0":
        return cu.OUT_DIR / "arm_a_adapter"
    return SWEEP_OUT / "adapters" / name


def _feat_row(name: str) -> np.ndarray:
    c = CONDS[name]
    return np.asarray([1.0, c["lam_kl"], math.log2(c["lam_r"]), math.log2(c["steps"] / 48.0)], dtype=np.float64)


def _feat_matrix() -> np.ndarray:
    return np.stack([_feat_row(n) for n in ORDER])


def _load_flat(path: Path, keys=None, shapes=None):
    from safetensors.torch import load_file

    st = load_file(str(path / "adapter_model.safetensors"))
    ks = sorted(st)
    got_shapes = [list(st[k].shape) for k in ks]
    if keys is not None and ks != keys:
        raise ValueError(f"adapter key mismatch: {path}")
    if shapes is not None and got_shapes != shapes:
        raise ValueError(f"adapter shape mismatch: {path}")
    vec = torch.cat([st[k].float().reshape(-1) for k in ks]).numpy().astype(np.float32, copy=True)
    return vec, got_shapes


def _init_flat(args):
    from peft import get_peft_model

    torch.manual_seed(cu.SEED)
    model = cu._load_base(args, torch.bfloat16)
    model = get_peft_model(model, cu._lora_cfg())
    sd = {}
    for k, v in model.state_dict().items():
        if "lora_" in k:
            sd[k.replace(".default.weight", ".weight")] = (
                v.detach().float().reshape(-1).numpy().astype(np.float32, copy=True), list(v.shape))
    del model
    cu._trim()
    keys = sorted(sd)
    x0 = np.concatenate([sd[k][0] for k in keys])
    shapes = [sd[k][1] for k in keys]
    return x0, keys, shapes


def _loo_weights(F: np.ndarray, i: int):
    idx = [j for j in range(len(F)) if j != i]
    Fm = F[idx]
    w = F[i] @ np.linalg.pinv(Fm)
    return idx, w, int(np.linalg.matrix_rank(Fm))


def _cos64(a: np.ndarray, b: np.ndarray) -> float:
    return float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b)))


def _pca_report(U: np.ndarray) -> dict:
    V = U - U.mean(axis=0, keepdims=True)
    G = V @ V.T
    ev = np.clip(np.linalg.eigvalsh(G)[::-1], 0.0, None)
    tot = float(ev.sum())
    ratio = ev / tot if tot > 0 else ev
    cum = np.cumsum(ratio)
    sq = float(np.sum(ev ** 2))
    pr = float(tot * tot / sq) if sq > 0 else 0.0
    k90 = int(np.searchsorted(cum, 0.90) + 1)
    return {"eigvals": [float(x) for x in ev], "var_ratio": [float(x) for x in ratio],
            "cum_ratio": [float(x) for x in cum], "participation_ratio": pr, "k90": k90,
            "total_variance": tot}


def _write_adapter(adir: Path, xvec, keys, shapes, cfg_dir: Path) -> None:
    from safetensors.torch import save_file

    off = 0
    tensors = {}
    for k, sh in zip(keys, shapes):
        n = int(np.prod(sh))
        tensors[k] = torch.from_numpy(np.ascontiguousarray(xvec[off:off + n]).reshape(sh))
        off += n
    if off != int(np.asarray(xvec).size):
        raise ValueError("shape sum mismatch")
    adir.mkdir(parents=True, exist_ok=True)
    save_file(tensors, str(adir / "adapter_model.safetensors"))
    shutil.copyfile(str(cfg_dir / "adapter_config.json"), str(adir / "adapter_config.json"))


# ---------------------------------------------------------------- probe


def _probe(args) -> None:
    out = args.out_dir
    started = time.time()
    x0, keys, shapes = _init_flat(args)
    if x0.size != D_EXPECTED:
        raise SystemExit(f"unexpected D {x0.size} != {D_EXPECTED}")
    cu._write_json(out / "meta.json", {"keys": keys, "shapes": shapes, "D": int(x0.size), "n_keys": len(keys)})
    X = np.stack([_load_flat(_adapter_dir(n), keys, shapes)[0] for n in ORDER]).astype(np.float64)
    U = X - x0.astype(np.float64)[None, :]
    np.save(out / "x0.npy", x0.astype(np.float32))
    np.save(out / "updates.npy", U.astype(np.float32))
    x0d = x0.astype(np.float64)
    u_norms = np.linalg.norm(U, axis=1)
    x_norms = np.linalg.norm(X, axis=1)
    cos_x_x0 = (X @ x0d) / (x_norms * float(np.linalg.norm(x0d)))
    G = U @ U.T
    cos_u = G / np.outer(u_norms, u_norms)
    mean_u = U.mean(axis=0)
    common = {"mean_update_norm": float(np.linalg.norm(mean_u)),
              "mean_over_mean_u_norm": float(np.linalg.norm(mean_u) / u_norms.mean()),
              "energy_share": float(np.dot(mean_u, mean_u) / np.mean(u_norms ** 2))}
    pca = _pca_report(U)
    F = _feat_matrix()
    H = F @ np.linalg.pinv(F)
    fit = H @ U
    in_sample = {n: float(np.linalg.norm(fit[i] - U[i]) / u_norms[i]) for i, n in enumerate(ORDER)}
    loo = {}
    for i, n in enumerate(ORDER):
        idx, w, rank = _loo_weights(F, i)
        pred = w @ U[idx]
        base = U[idx].mean(axis=0)
        cos = _cos64(pred, U[i])
        rel = float(np.linalg.norm(pred - U[i]) / u_norms[i])
        loo[n] = {"cos": cos, "rel_l2": rel, "ok": bool(cos >= COS_BAR and rel <= REL_BAR),
                  "weights": {ORDER[j]: float(wk) for j, wk in zip(idx, w)},
                  "baseline_cos": _cos64(base, U[i]),
                  "baseline_rel_l2": float(np.linalg.norm(base - U[i]) / u_norms[i]),
                  "rank_F_loo": rank}
    n_ok = sum(int(loo[n]["ok"]) for n in ORDER)
    mean_rel_lin = float(np.mean([loo[n]["rel_l2"] for n in ORDER]))
    mean_rel_mean = float(np.mean([loo[n]["baseline_rel_l2"] for n in ORDER]))
    crit = {"n_ok": n_ok, "ge_4_of_6": bool(n_ok >= MIN_PASS),
            "mean_rel_lin": mean_rel_lin, "mean_rel_mean": mean_rel_mean,
            "linear_beats_mean": bool(mean_rel_lin < mean_rel_mean)}
    primary = {"n_ok": n_ok, "criteria": crit, "success": bool(crit["ge_4_of_6"] and crit["linear_beats_mean"])}
    s39 = cu._load_json(SWEEP_OUT / "summary.json")
    truth = {}
    for n in ORDER:
        a = s39["b0_ref"] if n == "b0" else s39["arms"][n]
        row = {sp: float(a[sp]["d_nll"]) for sp in SPLITS}
        row["recovery"] = float(s39["relearn"][n if n != "b0" else "b0_ref"]["recovery"])
        truth[n] = row
    metric_loo = {}
    for m in SPLITS + ["recovery"]:
        y = np.asarray([truth[n][m] for n in ORDER], dtype=np.float64)
        rec = {}
        for i, n in enumerate(ORDER):
            idx, w, _rank = _loo_weights(F, i)
            p = float(w @ y[idx])
            t = float(y[i])
            rec[n] = {"pred": p, "true": t, "rel_err": float(abs(p - t) / abs(t)),
                      "sign_match": bool((p > 0) == (t > 0))}
        metric_loo[m] = rec
    probe = {
        "section": 40,
        "dims": {"D": int(x0.size), "n_keys": len(keys)},
        "norms": {"x": {n: float(x_norms[i]) for i, n in enumerate(ORDER)},
                  "u": {n: float(u_norms[i]) for i, n in enumerate(ORDER)},
                  "cos_x_x0": {n: float(cos_x_x0[i]) for i, n in enumerate(ORDER)}},
        "cosine_u": {a: {b: float(cos_u[i, j]) for j, b in enumerate(ORDER)} for i, a in enumerate(ORDER)},
        "common": common,
        "pca": pca,
        "in_sample": in_sample,
        "loo": loo,
        "primary": primary,
        "metric_loo": metric_loo,
        "elapsed_sec": time.time() - started,
    }
    cu._write_json(out / "probe.json", probe)
    for n in ORDER:
        r = loo[n]
        print(f"loo {n}: cos={r['cos']:.4f} rel={r['rel_l2']:.4f} ok={int(r['ok'])} | "
              f"mean_base cos={r['baseline_cos']:.4f} rel={r['baseline_rel_l2']:.4f}", flush=True)
    print(f"pca: ratio={['%.3f' % x for x in pca['var_ratio'][:5]]} PR={pca['participation_ratio']:.3f} "
          f"k90={pca['k90']} | common energy={common['energy_share']:.3f}", flush=True)
    print(f"primary: n_ok={n_ok} mean_rel_lin={mean_rel_lin:.4f} mean_rel_mean={mean_rel_mean:.4f} "
          f"success={primary['success']}", flush=True)


# ---------------------------------------------------------------- predicted-adapter eval


def _eval_one(args, name: str) -> None:
    out = args.out_dir
    meta = cu._load_json(out / "meta.json")
    keys, shapes = meta["keys"], meta["shapes"]
    x0 = np.load(out / "x0.npy")
    U = np.load(out / "updates.npy")
    i = ORDER.index(name)
    idx, w, _rank = _loo_weights(_feat_matrix(), i)
    pred = np.tensordot(w, U[idx], axes=(0, 0)).astype(np.float32)
    xhat = (x0 + pred).astype(np.float32)
    if xhat.size != D_EXPECTED:
        raise SystemExit(f"unexpected D {xhat.size}")
    adir = out / "pred_adapters" / name
    _write_adapter(adir, xhat, keys, shapes, _adapter_dir("k1"))
    blocks = torch.load(cu.OUT_DIR / "blocks.pt", weights_only=False)
    t0 = time.time()
    model = cu._fp32_model_with(args, adapters=[adir])
    ev = cu._eval_suite(model, blocks, SPLITS)
    el = time.time() - t0
    rec = {"cond": name, "elapsed_sec": el, "splits": {
        sp: {"nll": ev[sp]["nll"], "ppl": ev[sp]["ppl"], "per_block_nll": ev[sp]["per_block_nll"]}
        for sp in SPLITS}}
    cu._write_json(out / f"pred_{name}_eval.json", rec)
    print(f"pred eval {name} ok: F {ev['F_eval']['nll']:.5f} R {ev['R_eval']['nll']:.5f} "
          f"G {ev['G_eval']['nll']:.5f} ({el:.0f}s)", flush=True)
    del model
    cu._trim()


# ---------------------------------------------------------------- summarize


def _summarize(args) -> None:
    out = args.out_dir
    probe = cu._load_json(out / "probe.json")
    s39 = cu._load_json(SWEEP_OUT / "summary.json")
    base = cu._load_json(SWEEP_OUT / "base_eval.json")
    pred_eval = {}
    for n in ORDER:
        p = out / f"pred_{n}_eval.json"
        if not p.is_file():
            continue
        ev = cu._load_json(p)
        a = s39["b0_ref"] if n == "b0" else s39["arms"][n]
        truth = {sp: float(a[sp]["d_nll"]) for sp in SPLITS}
        per = {}
        for sp in SPLITS:
            d = (np.asarray(ev["splits"][sp]["per_block_nll"], dtype=np.float64)
                 - np.asarray(base[sp]["per_block_nll"], dtype=np.float64))
            lo, hi = cu._boot_ci(d)
            dt, tt = float(d.mean()), truth[sp]
            per[sp] = {"d_nll": dt, "ci95": [lo, hi], "nll": ev["splits"][sp]["nll"],
                       "ppl": ev["splits"][sp]["ppl"], "true_d_nll": tt,
                       "sign_match": bool((dt > 0) == (tt > 0)),
                       "rel_err_vs_true": float(abs(dt - tt) / abs(tt))}
        pred_eval[n] = per
    summary = {"section": 40, "primary": probe["primary"], "pca": probe["pca"], "common": probe["common"],
               "norms": probe["norms"], "cosine_u": probe["cosine_u"], "in_sample": probe["in_sample"],
               "loo": probe["loo"], "metric_loo": probe["metric_loo"], "pred_eval": pred_eval}
    cu._write_json(out / "summary.json", summary)
    print(f"primary success={probe['primary']['success']} n_ok={probe['primary']['n_ok']}", flush=True)
    for n, per in pred_eval.items():
        print(f"pred_eval {n}: F {per['F_eval']['d_nll']:+.5f} (true {per['F_eval']['true_d_nll']:+.5f}) "
              f"R {per['R_eval']['d_nll']:+.5f} (true {per['R_eval']['true_d_nll']:+.5f}) "
              f"G {per['G_eval']['d_nll']:+.5f} (true {per['G_eval']['true_d_nll']:+.5f})", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    assert D_EXPECTED == 4399104 and len(ORDER) == 6 and ORDER[0] == "b0"
    F = _feat_matrix()
    assert F.shape == (6, 4)
    assert np.allclose(F[ORDER.index("b0")], [1, 0, 0, 0])
    assert np.allclose(F[ORDER.index("comb")], [1, 1, 2, 1])
    assert np.allclose(F[ORDER.index("r025")], [1, 0, -2, 0])
    assert np.allclose(F[ORDER.index("s96")], [1, 0, 0, 1])
    assert np.linalg.matrix_rank(F) == 4
    for i in range(6):
        idx, w, rank = _loo_weights(F, i)
        assert rank == 4 and len(idx) == 5
        assert abs(float(w.sum()) - 1.0) < 1e-9
        assert np.allclose(F[idx].T @ w, F[i], atol=1e-9)
    rng = np.random.default_rng(0)
    W = rng.normal(size=(4, 5))
    U = F @ W
    for i in range(6):
        idx, w, _ = _loo_weights(F, i)
        pred = w @ U[idx]
        assert np.allclose(pred, U[i], atol=1e-9) and _cos64(pred, U[i]) > 0.999999
    pca = _pca_report(U)
    assert int(np.sum(np.asarray(pca["eigvals"]) > 1e-9)) == 3
    assert abs(pca["cum_ratio"][2] - 1.0) < 1e-9 and 1.0 <= pca["participation_ratio"] <= 3.0 + 1e-6
    assert abs(_cos64(np.asarray([1.0, 0.0]), np.asarray([1.0, 0.0])) - 1.0) < 1e-12
    import tempfile
    from safetensors.torch import load_file
    with tempfile.TemporaryDirectory() as td:
        tdp = Path(td)
        cfg = tdp / "cfg"
        cfg.mkdir()
        (cfg / "adapter_config.json").write_text("{}", encoding="utf-8")
        vec = np.arange(7, dtype=np.float32)
        _write_adapter(tdp / "ad", vec, ["a", "b"], [[2, 2], [3]], cfg)
        st = load_file(str(tdp / "ad" / "adapter_model.safetensors"))
        got = torch.cat([st[k].reshape(-1) for k in sorted(st)]).numpy()
        assert sorted(st) == ["a", "b"] and list(st["a"].shape) == [2, 2] and np.allclose(got, vec)
    p = _protocol()
    assert p["section"] == 40 and len(p["features"]) == 4 and len(p["conds"]) == 6
    assert COS_BAR == 0.9 and REL_BAR == 0.5 and MIN_PASS == 4
    assert OUT.name == "exp_frontend_unlearn_delta_probe"
    print("code_unlearn_delta_probe self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["probe", "eval", "summarize", "self-test"])
    p.add_argument("--cond", choices=ORDER, default=None)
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
    if args.mode == "probe":
        _probe(args)
    elif args.mode == "eval":
        for n in ([args.cond] if args.cond else ORDER):
            _eval_one(args, n)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
