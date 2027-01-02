#!/usr/bin/env python3
"""§50 扩评估集 E2（4× 块数、全新未触碰块）上的四门复判（L7，预注册，确认性）。

§47–§49 四条臂（k05r4、k0625r4、k075r4、k1r4）在 E1（F_eval 64 / R_eval 64 / G_eval 32 块）
上都只差一门，且差距 ≤0.0006，与 bootstrap CI 半宽（0.003–0.009）同量级——「四门全过的臂缺」
可能只是评估样本量不足。§50 用同一数据源的**未触碰续片**构造 4× 规模的评估集 E2：
每个前端组取 `_rng_for("order/"+g)` 排列中第 160 篇之后的文档（§38 `_prepare` 只用了前 160 篇），
每组收集 64 块 → F_eval2 = 256 块（4 组 × 64）；每个后端组同法收集 32 块 → R_eval2 = 256 块
（8 组 × 32）；wikitext2 test 取 `_rng_for("wikitext")` 排列第 32..159 项 → G_eval2 = 128 块。
块长 256、轮转交错顺序与 §38 相同；断言与 blocks.pt 全部 512 块无重叠。

  主终点（确认性）：四条冻结臂（§47–§49，不再训练）在 E2 上按 §39 四门（阈值不变：
  ① ΔNLL_F 95% CI 下界 > 0；② 选择性 ΔF−ΔR 95% CI 下界 > 0；③ ΔR 上界 < 0.00513 且
  ΔG 上界 < 0.01124；④ recovery = 1 − (F_after_relearn − base_F)/ΔF ≤ 0.48，其中 F 均取
  E2（F_eval2）上的测量、F_after_relearn = base ⊕ 遗忘臂适配器 ⊕ §39 再学习适配器（两层叠加，与 §39 同构）在 F_eval2 上重评）
  结算，**至少一条臂过全四门**为成立。
  描述性：E1 vs E2 的 base NLL、逐臂 ΔF/ΔR/ΔG/选择性/recovery 对照与 CI 宽度比（预期 ≈0.5）、
  E2 逐组 delta。

用法：
  python3 scripts/code_unlearn_eval2_probe.py build
  python3 scripts/code_unlearn_eval2_probe.py eval-base
  python3 scripts/code_unlearn_eval2_probe.py eval-arm --who k05r4
  python3 scripts/code_unlearn_eval2_probe.py eval-relearn --who k05r4
  python3 scripts/code_unlearn_eval2_probe.py summarize
  python3 scripts/code_unlearn_eval2_probe.py self-test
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
import code_unlearn_axes2_probe as a2  # noqa: E402

OUT = cu.DATA_DIR / "exp_frontend_unlearn_eval2"
SWEEP_OUT = cu.DATA_DIR / "exp_frontend_unlearn_sweep"
CLOSEOUT = cu.DATA_DIR / "exp_frontend_unlearn_closeout"
R4ROW = cu.DATA_DIR / "exp_frontend_unlearn_r4row"
R4MID = cu.DATA_DIR / "exp_frontend_unlearn_r4mid"
SPLITS = ["F_eval", "R_eval", "G_eval"]
FRONT_PER_GROUP = 64
BACK_PER_GROUP = 32
G_BLOCKS2 = 128
EXPECTED_BLOCKS = (256, 256, 128)
RECOVERY_BAR = 0.48
ARM_NAMES = ["k05r4", "k0625r4", "k075r4", "k1r4"]
ARMS = {
    "k05r4": CLOSEOUT / "adapters" / "k05r4",
    "k0625r4": R4MID / "adapters" / "k0625r4",
    "k075r4": R4ROW / "adapters" / "k075r4",
    "k1r4": R4ROW / "adapters" / "k1r4",
}
RELEARN = {
    "k05r4": CLOSEOUT / "relearn_k05r4_adapter",
    "k0625r4": R4MID / "relearn_k0625r4_adapter",
    "k075r4": R4ROW / "relearn_k075r4_adapter",
    "k1r4": R4ROW / "relearn_k1r4_adapter",
}
E1_EVAL = {
    "k05r4": CLOSEOUT / "k05r4_eval.json",
    "k0625r4": R4MID / "k0625r4_eval.json",
    "k075r4": R4ROW / "k075r4_eval.json",
    "k1r4": R4ROW / "k1r4_eval.json",
}
E1_RELEARN = {
    "k05r4": CLOSEOUT / "relearn_k05r4.json",
    "k0625r4": R4MID / "relearn_k0625r4.json",
    "k075r4": R4ROW / "relearn_k075r4.json",
    "k1r4": R4ROW / "relearn_k1r4.json",
}


def _protocol() -> dict:
    return {
        "section": 50,
        "title": "4× expanded untouched evaluation set E2 re-judging of the four §47–§49 borderline arms",
        "arms_frozen": ARM_NAMES,
        "e2_construction": {
            "front_blocks_per_group": FRONT_PER_GROUP, "back_blocks_per_group": BACK_PER_GROUP,
            "g_blocks": G_BLOCKS2, "block_tokens": cu.BLOCK,
            "docs": "per-group permutation _rng_for('order/'+g) positions [160, ...) (first 160 docs were the §38 prefix)",
            "g_eval": "wikitext2 test tokens, _rng_for('wikitext') permutation positions [32, 160)",
            "expected_blocks": {"F_eval": 256, "R_eval": 256, "G_eval": 128},
        },
        "primary_endpoint": "at least one of {k05r4, k0625r4, k075r4, k1r4} passes all four §39 gates on E2 "
                            "(thresholds unchanged: ΔF CI lower>0; selectivity CI lower>0; ΔR upper<0.00513; "
                            "ΔG upper<0.01124; recovery<=0.48 with F_after_relearn evaluated on F_eval2)",
        "descriptive": "E1 vs E2 base NLL; per-arm ΔF/ΔR/ΔG/sel/recovery E1 vs E2; CI width ratio; E2 per-group deltas",
        "reuse_readonly": "blocks.pt (overlap assertion), base E1 eval, E1 arm evals & relearn json, 4 arms' adapters and "
                          "their §39-protocol relearn adapters",
        "note": "pre-registered before building E2, before any §50 eval",
    }


# ---------------------------------------------------------------- build


def _build(args) -> None:
    import pyarrow.parquet as pq
    from transformers import AutoTokenizer

    out = args.out_dir
    out.mkdir(parents=True, exist_ok=True)
    tok = AutoTokenizer.from_pretrained(str(args.model_dir))
    pf = pq.ParquetFile(cu.SHARD)
    paths, sizes = [], []
    for rg in range(pf.metadata.num_row_groups):
        t = pf.read_row_group(rg, columns=["path", "size"])
        paths.extend(t.column("path").to_pylist())
        sizes.extend(int(x) for x in t.column("size").to_pylist())
    ext_to_group = {}
    for g, exts in list(cu.FRONT.items()) + list(cu.BACK.items()):
        for e in exts:
            ext_to_group[e] = g
    cand = {g: [] for g in list(cu.FRONT) + list(cu.BACK)}
    for i, (p, s) in enumerate(zip(paths, sizes)):
        if cu.MIN_BYTES <= s <= cu.MAX_BYTES:
            g = ext_to_group.get(cu._ext(p))
            if g is not None:
                cand[g].append(i)
    next_rows = {}
    for g in cand:
        perm = cu._rng_for("order/" + g).permutation(len(cand[g]))
        k = 80 if g in cu.FRONT else 40
        next_rows[g] = [cand[g][int(j)] for j in perm[cu.PREFIX_DOCS:cu.PREFIX_DOCS + k]]
    want = set()
    for rows in next_rows.values():
        want.update(rows)
    contents = {}
    offset = 0
    for rg in range(pf.metadata.num_row_groups):
        t = pf.read_row_group(rg, columns=["content"])
        col = t.column("content").to_pylist()
        for j, c in enumerate(col):
            gi = offset + j
            if gi in want:
                contents[gi] = c
        offset += len(col)
        del t, col
    got = {}
    docs_used = {}
    for g, rows in next_rows.items():
        need = FRONT_PER_GROUP if g in cu.FRONT else BACK_PER_GROUP
        blocks = []
        n_used = 0
        for row in rows:
            n_used += 1
            ids = tok(contents[row], add_special_tokens=False)["input_ids"]
            nb = len(ids) // cu.BLOCK
            for b in range(nb):
                blocks.append(ids[b * cu.BLOCK:(b + 1) * cu.BLOCK])
                if len(blocks) == need:
                    break
            if len(blocks) == need:
                break
        if len(blocks) != need:
            raise RuntimeError(f"not enough E2 blocks for {g}: {len(blocks)} < {need}")
        got[g] = blocks
        docs_used[g] = n_used
    wt = pq.read_table(cu.WIKITEXT).column("text").to_pylist()
    text = "\n".join(x for x in wt if x.strip())
    ids = tok(text, add_special_tokens=False)["input_ids"]
    nb = len(ids) // cu.BLOCK
    perm = cu._rng_for("wikitext").permutation(nb)
    if nb < cu.G_BLOCKS + G_BLOCKS2:
        raise RuntimeError(f"wikitext too short: {nb}")
    g_perm = perm[cu.G_BLOCKS:cu.G_BLOCKS + G_BLOCKS2]
    g_blocks = [ids[int(b) * cu.BLOCK:(int(b) + 1) * cu.BLOCK] for b in g_perm]

    def interleave(d: dict, groups: list, n: int):
        arr, lab = [], []
        for i in range(n):
            for g in groups:
                arr.append(d[g][i])
                lab.append(g)
        return arr, lab

    f_arr, f_lab = interleave(got, list(cu.FRONT.keys()), FRONT_PER_GROUP)
    r_arr, r_lab = interleave(got, list(cu.BACK.keys()), BACK_PER_GROUP)
    e2 = {
        "F_eval": {"ids": torch.tensor(f_arr, dtype=torch.int32), "group": f_lab},
        "R_eval": {"ids": torch.tensor(r_arr, dtype=torch.int32), "group": r_lab},
        "G_eval": {"ids": torch.tensor(g_blocks, dtype=torch.int32), "group": ["wiki"] * G_BLOCKS2},
    }
    old = torch.load(cu.OUT_DIR / "blocks.pt", weights_only=False)
    seen = set()
    for sp_, d in old.items():
        for row in d["ids"].tolist():
            seen.add(tuple(row))
    overlap = 0
    for d in e2.values():
        for row in d["ids"].tolist():
            if tuple(row) in seen:
                overlap += 1
    if overlap:
        raise RuntimeError(f"E2 overlaps existing blocks: {overlap}")
    torch.save(e2, out / "blocks_e2.pt")
    report = {"seed": cu.SEED, "block_tokens": cu.BLOCK, "front_per_group": FRONT_PER_GROUP,
              "back_per_group": BACK_PER_GROUP, "g_blocks": G_BLOCKS2,
              "split_blocks": {k: int(v["ids"].shape[0]) for k, v in e2.items()},
              "groups": {k: sorted(set(v["group"])) for k, v in e2.items()},
              "docs_used": docs_used, "overlap_with_blocks_pt": overlap, "wikitext_total_blocks": int(nb)}
    cu._write_json(out / "e2_report.json", report)
    print("build E2 ok:", report["split_blocks"], "overlap", overlap, flush=True)


# ---------------------------------------------------------------- eval


def _eval_base(args) -> None:
    out = args.out_dir
    blocks = torch.load(out / "blocks_e2.pt", weights_only=False)
    t0 = time.time()
    model = cu._fp32_model_with(args, adapters=[])
    ev = cu._eval_suite(model, blocks, SPLITS)
    rec = {s: ev[s] for s in SPLITS}
    rec["elapsed_sec"] = time.time() - t0
    cu._write_json(out / "base_e2.json", rec)
    print(f"base E2 done: F {ev['F_eval']['nll']:.5f} R {ev['R_eval']['nll']:.5f} G {ev['G_eval']['nll']:.5f} "
          f"({time.time() - t0:.0f}s)", flush=True)
    del model
    cu._trim()


def _eval_arm(args) -> None:
    name = args.who
    out = args.out_dir
    adir = ARMS[name]
    blocks = torch.load(out / "blocks_e2.pt", weights_only=False)
    t0 = time.time()
    model = cu._fp32_model_with(args, adapters=[adir])
    ev = cu._eval_suite(model, blocks, SPLITS)
    rec = {s: ev[s] for s in SPLITS}
    rec["arm"] = name
    rec["elapsed_sec"] = time.time() - t0
    cu._write_json(out / f"{name}_e2.json", rec)
    print(f"arm {name} E2 done: F {ev['F_eval']['nll']:.5f} R {ev['R_eval']['nll']:.5f} G {ev['G_eval']['nll']:.5f} "
          f"({time.time() - t0:.0f}s)", flush=True)
    del model
    cu._trim()


def _eval_relearn(args) -> None:
    """§39 同构（a2._relearn_from）：base ⊕ 遗忘臂 ⊕ 再学习适配器两层叠加；初版只叠 relearn 已作废。"""
    name = args.who
    out = args.out_dir
    blocks = torch.load(out / "blocks_e2.pt", weights_only=False)
    t0 = time.time()
    model = cu._fp32_model_with(args, adapters=[ARMS[name], RELEARN[name]])
    ev = cu._eval_suite(model, blocks, ["F_eval"])
    rec = {"target": name, "adapters": [ARMS[name].name, RELEARN[name].name], "F_eval": ev["F_eval"], "elapsed_sec": time.time() - t0}
    cu._write_json(out / f"relearn_{name}_e2.json", rec)
    print(f"relearn {name} E2 F_eval done: {ev['F_eval']['nll']:.5f} ({time.time() - t0:.0f}s)", flush=True)
    del model
    cu._trim()


# ---------------------------------------------------------------- summarize


def _gate(arm_summary: dict, relearn_json: dict, base: dict) -> dict:
    g3 = a2._gate3(arm_summary)["criteria"]
    dF = float(arm_summary["F_eval"]["d_nll"])
    d_rel = float(relearn_json["F_eval"]["nll"] - base["F_eval"]["nll"])
    rec = float(1.0 - d_rel / dF) if dF != 0 else None
    g4 = bool(rec is not None and rec <= RECOVERY_BAR)
    return {"gates1_3": g3, "recovery": rec, "gate4": g4, "dF": dF, "d_relearn": d_rel,
            "F_eval_nll_after_relearn": float(relearn_json["F_eval"]["nll"]),
            "four_gate_pass": bool(all(g3.values()) and g4)}


def _summarize(args) -> None:
    out = args.out_dir
    base1 = cu._load_json(SWEEP_OUT / "base_eval.json")
    base2 = cu._load_json(out / "base_e2.json")
    res = {"section": 50,
           "e2_base": {s: {"nll": base2[s]["nll"], "ppl": base2[s]["ppl"], "n_blocks": base2[s]["n_blocks"]}
                       for s in SPLITS},
           "e1_base": {s: {"nll": base1[s]["nll"], "n_blocks": base1[s]["n_blocks"]} for s in SPLITS},
           "arms": {}}
    n_pass = 0
    for name in ARM_NAMES:
        a1 = cu._arm_summary(name, base1, cu._load_json(E1_EVAL[name]))
        g1 = _gate(a1, cu._load_json(E1_RELEARN[name]), base1)
        a2s = cu._arm_summary(name, base2, cu._load_json(out / f"{name}_e2.json"))
        g2 = _gate(a2s, cu._load_json(out / f"relearn_{name}_e2.json"), base2)
        cmp_ = {}
        for s in SPLITS:
            cmp_[s] = {"e1_d_nll": a1[s]["d_nll"], "e1_ci95": a1[s]["ci95"],
                       "e2_d_nll": a2s[s]["d_nll"], "e2_ci95": a2s[s]["ci95"],
                       "ci_width_ratio": float((a2s[s]["ci95"][1] - a2s[s]["ci95"][0]) /
                                               (a1[s]["ci95"][1] - a1[s]["ci95"][0]))}
        cmp_["selectivity"] = {"e1": a1["selectivity"], "e2": a2s["selectivity"]}
        cmp_["recovery"] = {"e1": g1["recovery"], "e2": g2["recovery"]}
        res["arms"][name] = {"e1": {"gates1_3": g1["gates1_3"], "recovery": g1["recovery"], "gate4": g1["gate4"],
                                    "four_gate_pass": g1["four_gate_pass"]},
                             "e2": {"gates1_3": g2["gates1_3"], "recovery": g2["recovery"], "gate4": g2["gate4"],
                                    "four_gate_pass": g2["four_gate_pass"], "dF": g2["dF"],
                                    "d_relearn": g2["d_relearn"],
                                    "F_eval_nll_after_relearn": g2["F_eval_nll_after_relearn"]},
                             "compare": cmp_, "e2_arm_summary": a2s}
        n_pass += int(g2["four_gate_pass"])
        c = cmp_
        print(f"{name}: E1 four={g1['four_gate_pass']} | E2 gates1_3={g2['gates1_3']} rec={g2['recovery']:.4f} "
              f"four={g2['four_gate_pass']}", flush=True)
        print(f"   F E2 {c['F_eval']['e2_d_nll']:+.5f} {[round(x, 5) for x in c['F_eval']['e2_ci95']]} "
              f"(E1 {c['F_eval']['e1_d_nll']:+.5f}) | R E2 {c['R_eval']['e2_d_nll']:+.5f} "
              f"{[round(x, 5) for x in c['R_eval']['e2_ci95']]} | G E2 {c['G_eval']['e2_d_nll']:+.5f} "
              f"{[round(x, 5) for x in c['G_eval']['e2_ci95']]}", flush=True)
        print(f"   sel E2 {c['selectivity']['e2']['d_nll_f_minus_r']:+.5f} "
              f"{[round(x, 5) for x in c['selectivity']['e2']['ci95']]} | rec E2 {c['recovery']['e2']:.4f} "
              f"| width ratios F {c['F_eval']['ci_width_ratio']:.2f} R {c['R_eval']['ci_width_ratio']:.2f} "
              f"G {c['G_eval']['ci_width_ratio']:.2f}", flush=True)
    res["primary"] = {"n_pass": n_pass, "any_arm_four_gate": bool(n_pass > 0),
                      "passing": [n for n in ARM_NAMES if res["arms"][n]["e2"]["four_gate_pass"]]}
    cu._write_json(out / "summary.json", res)
    print(f"PRIMARY any_arm_four_gate={res['primary']['any_arm_four_gate']} n_pass={n_pass} "
          f"passing={res['primary']['passing']}", flush=True)


# ---------------------------------------------------------------- self-test / CLI


def self_test() -> int:
    assert ARM_NAMES == ["k05r4", "k0625r4", "k075r4", "k1r4"]
    for n in ARM_NAMES:
        assert (ARMS[n] / "adapter_model.safetensors").is_file(), n
        assert (RELEARN[n] / "adapter_model.safetensors").is_file(), n
        assert E1_EVAL[n].is_file() and E1_RELEARN[n].is_file(), n
    assert EXPECTED_BLOCKS == (256, 256, 128) and G_BLOCKS2 == 128
    assert FRONT_PER_GROUP * len(cu.FRONT) == 256 and BACK_PER_GROUP * len(cu.BACK) == 256
    assert a2.COLLAT_R_BAR == 0.00513 and a2.COLLAT_G_BAR == 0.01124 and RECOVERY_BAR == 0.48
    assert _protocol()["section"] == 50 and OUT.name == "exp_frontend_unlearn_eval2"
    print("code_unlearn_eval2_probe self-test ok")
    return 0


def _parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("mode", choices=["build", "eval-base", "eval-arm", "eval-relearn", "summarize", "self-test"])
    p.add_argument("--who", choices=ARM_NAMES)
    p.add_argument("--out-dir", type=Path, default=OUT)
    p.add_argument("--model-dir", type=Path, default=cu.MODEL_DIR)
    return p.parse_args()


def main() -> None:
    args = _parse_args()
    if args.mode == "self-test":
        raise SystemExit(self_test())
    args.out_dir.mkdir(parents=True, exist_ok=True)
    if args.mode not in ("summarize", "build") and not (args.out_dir / "protocol.json").is_file():
        cu._write_json(args.out_dir / "protocol.json", _protocol())
    if args.mode == "build":
        if not (args.out_dir / "protocol.json").is_file():
            cu._write_json(args.out_dir / "protocol.json", _protocol())
        _build(args)
    elif args.mode == "eval-base":
        _eval_base(args)
    elif args.mode == "eval-arm":
        _eval_arm(args)
    elif args.mode == "eval-relearn":
        _eval_relearn(args)
    else:
        _summarize(args)


if __name__ == "__main__":
    main()
