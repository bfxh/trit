"""depth_sweep 的多种子聚合与模板渲染（纯函数）。"""

from __future__ import annotations

import json


def aggregate(rows, key, metric):
    """按 `key`（典型是 `seed`）聚合：其余配置相同的多次运行给 mean / min / max / range。

    只收 `verified` 行；缺指标的行不参与。返回按均值降序的列表——**别用单行排序**：
    种子极差（实测 0.07–0.18）会压过预算/超参的小差。
    """
    groups = {}
    for r in rows:
        if r.get("status") != "verified":
            continue
        cfg = dict(r.get("config") or {})
        rep = cfg.pop(key, None)
        gk = json.dumps(cfg, sort_keys=True)
        g = groups.setdefault(gk, {"config": cfg, "seeds": [], "values": []})
        if rep is not None:
            g["seeds"].append(rep)
        v = (r.get("metrics") or {}).get(metric)
        if isinstance(v, (int, float)):
            g["values"].append(float(v))
    out = []
    for g in groups.values():
        vals = g["values"]
        if not vals:
            continue
        out.append(
            {
                "config": g["config"],
                "seeds": sorted(g["seeds"]),
                "n": len(vals),
                "metric": metric,
                "mean": sum(vals) / len(vals),
                "min": min(vals),
                "max": max(vals),
                "range": max(vals) - min(vals),
            }
        )
    out.sort(key=lambda a: -a["mean"])
    return out

def render_template(tpl, ctx):
    """把 `{key}` 换成 ctx 里的值。没替换掉的占位符**直接判红**（打错键名不许静默跑）。"""
    s = tpl
    for k, v in ctx.items():
        s = s.replace("{" + k + "}", str(v))
    if "{" in s:
        i = s.find("{")
        raise SystemExit(f"模板占位符未解析：{s[i:i + 40]!r}（可用键：{sorted(ctx)}）")
    return s


def print_aggregates(aggs, log):
    if not aggs:
        return
    log("多种子聚合（按均值降序；range 是同一配置的种子极差）：")
    for a in aggs:
        cfg = json.dumps(a["config"], ensure_ascii=False, sort_keys=True)
        tag = f"n={a['n']}" + ("" if a["n"] >= 2 else "（**单种子**）")
        log(
            f"  {cfg}  {tag}  mean={a['mean']:.4f}  "
            f"range={a['min']:.4f}–{a['max']:.4f}（Δ{a['range']:.4f}）  seeds={a['seeds']}"
        )
