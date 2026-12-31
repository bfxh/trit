#!/usr/bin/env python3
"""A4 扫描器：N 配置 → 自动复核 → 按指标晋级 → 自动重建目录（带排队/重试/断点续跑）。

用法:
    python scripts/depth_sweep.py --spec sweeps/depth-basic.json [--jobs 2] [--retries 1]
    python scripts/depth_sweep.py --spec sweeps/depth-basic.json --fresh   # 忽略已有产物
    python scripts/depth_sweep.py --self-test

规格（JSON）:
{
  "family": "depth",
  "data": ["E:/.../scene0000", ...],              // 与 data_globs 二选一
  "data_globs": ["E:/.../scene*", "E:/.../pt*"],  // 排序后展开
  "holdout": ["scene0050", "scene0051"],
  "out_dir": "runs/depth/sweep-basic",
  "base": {"size": 64, "dil": 2, "accum": 8, "lr": 0.002, "epochs": 3, "stride": 2},
  "grid": {"hidden": [32, 64, 128], "lr": [0.001, 0.002]},
  "jobs": 2,
  "verify": true,
  "promote": {"max": 8.0, "beat_baseline_pp": 0.5},
  "catalogue": "docs/results/DEPTH-RESULTS.md"
}

模板模式（部件/纹理/提取族，`family` ≠ depth）：不给 `data/holdout` 也行，但必须给
`producer` / `verifier` / `model`：
{
  "family": "extract",
  "out_dir": "runs/extract/sweep-steps",
  "base": {"cell": 0.01}, "grid": {"steps": [5000, 20000]},
  "producer": {"bin": "parts-3d", "argv": ["occ", "--steps", "{steps}", "--save-model", "{model}",
                                          "--run-manifest", "{model}.manifest.json", ...]},
  "verifier": {"bin": "parts-extract-verify", "argv": ["--model", "{model}"]},
  "model": "{out}/{tag}.occ1",
  "promote": {"metric": "iou_mean", "min": 0.5, "all_closed": true},
  "replicate": "seed"
}
`replicate`（可选）：同一其余配置的多次运行（通常按 `seed`）会聚合成 mean/min/max/range
写进 `sweep.json` 的 `aggregates`；`--reaggregate <sweep.json>` 可对旧汇总重算（不重跑训练）。
**排序看聚合、晋级看门**：均值差小于种子极差时不要判优。

占位符：`{tag}` `{out}` `{model}` `{data}` `{holdout}` `{gpu}` + 每个配置键；
没解析掉的占位符**直接判红**。模板模式的生产器自己选卡 ⇒ 不抢 GPU 租约（`jobs` 别开太大）。

行为：
- 对 `grid` 做笛卡尔积（`base` 里同名键被覆盖），**并发**跑（每配置一个进程：训练 → 复核）。
- **断点续跑**：产物（清单 + 复核记录，且清单里 config 与本次一致）齐了就跳过，记 `cached`；
  进度写 `<out_dir>/sweep.queue.json`（带规格指纹，规格变了会拒绝续跑）。
- **重试**：训练/复核失败按 `--retries`（缺省 1）重试；「复核判定拒绝」（指纹不一致）不重试。
- 最后按 `promote` 评晋级，写 `sweep.json` / `promoted.json`，并重建整棵结果树目录。
"""

import argparse
import concurrent.futures
import glob
import hashlib
import importlib.util
import itertools
import json
import os
import pathlib
import queue
import subprocess
import sys
import tempfile
import threading
import time

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")

# 超时杀进程树的实现口在 tools/ 里；subprocess 已先在 stdlib 侧导入，
# 加这条路径不会让 tools/signal.py 遮蔽 stdlib signal。
_TOOLS = os.path.join(os.path.dirname(os.path.abspath(__file__)), os.pardir, "tools")
if _TOOLS not in sys.path:
    sys.path.append(os.path.abspath(_TOOLS))
import proc_tree  # noqa: E402
_SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))


def _load_sibling(name: str, filename: str):
    path = os.path.join(_SCRIPT_DIR, filename)
    spec = importlib.util.spec_from_file_location(name, path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


_LEASE = _load_sibling("trit_depth_sweep_lease", "depth_sweep_lease.py")
_GPU_ID = _load_sibling("trit_gpu_id_pool", "gpu_id_pool.py")
for _name in (
    "LEASE_DIR",
    "lease_path",
    "lease_read",
    "lease_held",
    "lease_write",
    "lease_try",
    "lease_acquire",
    "lease_release",
    "lease_heartbeat",
    "lease_start",
    "lease_stop",
):
    globals()[_name] = getattr(_LEASE, _name)

_REPORT = _load_sibling("trit_depth_sweep_report", "depth_sweep_report.py")
aggregate = _REPORT.aggregate
render_template = _REPORT.render_template


def print_aggregates(aggs):
    return _REPORT.print_aggregates(aggs, out)

_SELFTEST = _load_sibling("trit_depth_sweep_selftest", "depth_sweep_selftest.py")


PRINT_LOCK = threading.Lock()
QUEUE_LOCK = threading.Lock()


def out(msg):
    with PRINT_LOCK:
        print(msg, flush=True)


def build_configs(base, grid):
    keys = sorted(grid)
    cfgs = []
    for combo in itertools.product(*(grid[k] for k in keys)):
        cfg = dict(base)
        cfg.update(dict(zip(keys, combo)))
        cfgs.append(cfg)
    return cfgs


def tag_of(cfg, grid_keys, base):
    parts = []
    for k in grid_keys:
        v = cfg[k]
        parts.append(f"{k}{v:g}" if isinstance(v, float) else f"{k}{v}")
    for k in ("hidden", "dil"):
        if k in base and k not in grid_keys:
            parts.append(f"{k}{cfg[k]}")
    return "-".join(parts) or "run"


def resolve_data(spec):
    if "data" in spec:
        return list(spec["data"])
    dirs = []
    for g in spec.get("data_globs", []):
        dirs.extend(sorted(glob.glob(g)))
    if not dirs:
        sys.exit("规格里 data / data_globs 都没有展开出目录")
    return dirs


def cli_map(cfg):
    """把配置字典转成命令行参数（与 parts-depth-gpu 的开关一一对应）。"""
    flags = []
    for k in ("size", "hidden", "dil", "epochs", "stride", "pyr", "accum", "seed"):
        if k in cfg:
            flags += [f"--{k}", str(cfg[k])]
    if "lr" in cfg:
        flags += ["--lr", f"{cfg['lr']:g}"]
    for k in ("full", "f32"):
        if cfg.get(k):
            flags.append(f"--{k}")
    return flags


def slot_gpus(jobs, pool):
    """给 `jobs` 个并发槽分配 GPU 下标（从 `pool` 里轮转、确定性）。"""
    pool = list(pool) or [0]
    return [pool[i % len(pool)] for i in range(max(1, jobs))]


def parse_gpu_pool(text):
    """从 `--list-gpus` 输出里挑可用卡：优先独显；没有独显就用非 CPU 的全部。"""
    lines = [ln for ln in text.splitlines() if ln.strip()]
    idx = [i for i, ln in enumerate(lines) if "(DiscreteGpu)" in ln]
    if not idx:
        idx = [i for i, ln in enumerate(lines) if "(Cpu)" not in ln]
    return idx or [0]


def detect_gpu_pool(bin_path):
    """探测卡池并挂稳定设备指纹；失败按 `[0]`。"""
    try:
        p = subprocess.run(
            [str(bin_path), "--list-gpus"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=60
        )
        if p.returncode != 0:
            return [0]
        return _GPU_ID.detect_gpu_pool(bin_path, p.stdout)
    except Exception:
        return [0]


def run(cmd, log, timeout, on_start=None):
    """跑一条命令；返回 `(rc, secs)`。`on_start(pid)` 在进程起来后回调（记进队列）。"""
    t0 = time.time()
    with open(log, "w", encoding="utf-8") as f:
        p = subprocess.Popen(cmd, stdout=f, stderr=subprocess.STDOUT,
                             **proc_tree.spawn_kwargs())
        if on_start:
            on_start(p.pid)
        try:
            rc = p.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            # 训练命令会再 fork worker：只 kill 直接子进程等于把 GPU 留在别人手上。
            proc_tree.kill_tree(p)
            rc = -9
    return rc, time.time() - t0


def kill_pid(pid):
    """杀一个可能还活着的子进程（续跑前清理上次崩溃留下的孤儿训练进程）。"""
    if not pid:
        return False
    try:
        # 不带 /T 的 taskkill 只杀外壳：训练 worker 还在，GPU/锁仍被占着，
        # 「清完孤儿」就成了假象。树交给 tools/proc_tree.py 收。
        proc_tree.kill_tree_by_pid(pid)
        return True
    except Exception:
        return False


def stale_pids(states):
    """上次运行留下、仍标记 running 的子进程 pid。"""
    return [
        st["pid"]
        for st in states.values()
        if isinstance(st, dict) and st.get("state") == "running" and st.get("pid")
    ]


def run_with_retry(cmd, log, timeout, retries, on_start=None):
    """跑一条命令；非零退出按 `retries` 重试（第 n 次日志加 `.retryN`）。"""
    attempts = 0
    while True:
        attempts += 1
        lg = log if attempts == 1 else log.with_name(f"{log.name}.retry{attempts}")
        rc, secs = run(cmd, lg, timeout, on_start)
        if rc == 0 or attempts > retries:
            return rc, secs, attempts


def spec_sha(spec):
    """规格指纹：键排序后哈希（字段顺序不影响）。"""
    return hashlib.sha256(
        json.dumps(spec, sort_keys=True, ensure_ascii=False).encode("utf-8")
    ).hexdigest()


def cfg_matches(manifest_cfg, cfg):
    """清单里的 config 是否与本次配置一致（缺键也算不一致）。"""
    if not isinstance(manifest_cfg, dict):
        return False
    return all(k in manifest_cfg and manifest_cfg[k] == v for k, v in cfg.items())


def is_complete(model, cfg, verify_enabled):
    """产物已完成：清单在、config 一致；需要复核时 `.verify.json` 也在。"""
    mp = pathlib.Path(str(model) + ".manifest.json")
    if not mp.exists():
        return False
    try:
        man = json.loads(mp.read_text(encoding="utf-8"))
    except Exception:
        return False
    if not cfg_matches(man.get("config", {}), cfg):
        return False
    if verify_enabled and not pathlib.Path(str(model) + ".verify.json").exists():
        return False
    return True


def should_retry(rc, rejected):
    """非零退出、且不是「复核判定拒绝」才值得重试。"""
    return rc != 0 and not rejected


def load_queue(path, sha):
    if not path.exists():
        return {}
    try:
        q = json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return {}
    if q.get("spec_sha") != sha:
        sys.exit(f"{path} 的规格指纹与当前 --spec 不一致；换 out_dir 或加 --fresh")
    return q.get("jobs", {})


def save_queue(path, sha, states):
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(
        json.dumps({"spec_sha": sha, "jobs": states}, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )
    tmp.replace(path)


def cached_row(tag, cfg, model, verify, prev):
    row = {
        "tag": tag,
        "config": cfg,
        "model": str(model),
        "gpu": (prev or {}).get("gpu"),
        "status": "verified" if verify else "trained",
        "cached": True,
    }
    vp = pathlib.Path(str(model) + ".verify.json")
    if verify and vp.exists():
        try:
            row["metrics"] = json.loads(vp.read_text(encoding="utf-8")).get("metrics")
        except Exception:
            row["metrics"] = None
    mp = pathlib.Path(str(model) + ".manifest.json")
    if mp.exists():
        try:
            row["train_mse"] = json.loads(mp.read_text(encoding="utf-8")).get("result", {}).get(
                "final_mse"
            )
        except Exception:
            pass
    return row


def evaluate_promotion(row, rule):
    """按指标判晋级。返回 `(promoted, reason)`。

    规则键：`max` / `min`（`metric` 的上/下限）、`beat_baseline_pp`（要比常数基线至少低多少
    个百分点）、`all_closed`（`closed == scenes`，提取族的闭合门）、`metric`（默认 `rel_pct`）。
    只对**已复核**的行生效。
    """
    if not rule:
        return False, "未配置规则"
    if row.get("status") != "verified":
        return False, "未通过复核"
    m = row.get("metrics") or {}
    metric = rule.get("metric", "rel_pct")
    rel = m.get(metric)
    if rel is None:
        return False, "无指标"
    if "max" in rule and rel > rule["max"]:
        return False, f"{rel:g} > 上限 {rule['max']:g}"
    if "min" in rule and rel < rule["min"]:
        return False, f"{rel:g} < 下限 {rule['min']:g}"
    if rule.get("all_closed"):
        if m.get("closed") is None or m.get("scenes") is None:
            return False, "缺闭合读数"
        if m.get("closed") != m.get("scenes"):
            return False, f"闭合 {m['closed']}/{m['scenes']}"
    if "beat_baseline_pp" in rule:
        base = m.get("base_pct")
        if base is None:
            return False, "缺常数基线"
        gap = base - rel
        if gap < rule["beat_baseline_pp"]:
            return False, f"只比基线低 {gap:.2f}pp（需 ≥{rule['beat_baseline_pp']}pp）"
    return True, "达标"


def resolve_bin(name, bin_dir):
    """`bin` 可以是完整路径，也可以是 bin-dir 下的名字（Windows 自动补 .exe）。"""
    p = pathlib.Path(name)
    if p.exists():
        return p
    q = bin_dir / name
    if q.exists():
        return q
    if sys.platform.startswith("win") and not name.endswith(".exe"):
        q = bin_dir / f"{name}.exe"
        if q.exists():
            return q
    return q


def run_one(cfg, tag, gpu, ctx):
    model = ctx["out_dir"] / f"{tag}.dcn"
    tlog = ctx["out_dir"] / f"{tag}.train.log"
    vlog = ctx["out_dir"] / f"{tag}.verify.log"
    train_cmd = [
        str(ctx["train_bin"]), "cnn-train", "--data", ctx["data_arg"],
        "--holdout", ctx["hold"], "--out", str(model), "--gpu-index", str(gpu),
        *cli_map(cfg),
    ]
    out(f"[{tag}] 训练…（gpu {gpu}）")
    rc, secs, attempts = run_with_retry(
        train_cmd, tlog, ctx["timeout"], ctx["retries"], ctx.get("on_start")
    )
    row = {
        "tag": tag, "config": cfg, "model": str(model), "gpu": gpu,
        "train_rc": rc, "train_secs": round(secs, 1), "train_attempts": attempts,
    }
    if rc != 0:
        row["status"] = "train-failed"
        out(f"[{tag}] 训练失败 rc={rc}（{attempts} 次；日志 {tlog}）")
        return row
    if ctx["verify"]:
        verify_cmd = [
            str(ctx["verify_bin"]), "--dcn", str(model), "--data", ctx["data_arg"],
            "--holdout", ctx["hold"], "--size", str(cfg.get("size", 64)),
            "--stride", str(cfg.get("stride", 2)), "--pyr", str(cfg.get("pyr", 0)),
        ]
        if cfg.get("full"):
            verify_cmd.append("--full")
        out(f"[{tag}] 复核…")
        vattempts = 0
        while True:
            vattempts += 1
            lg = vlog if vattempts == 1 else vlog.with_name(f"{vlog.name}.retry{vattempts}")
            vrc, vsecs = run(verify_cmd, lg, ctx["timeout"], ctx.get("on_start"))
            rejected = pathlib.Path(str(model) + ".verify.reject.json").exists()
            if vrc == 0 or not should_retry(vrc, rejected) or vattempts > ctx["retries"]:
                break
            out(f"[{tag}] 复核失败 rc={vrc}，重试 {vattempts}/{ctx['retries']}")
        row["verify_rc"] = vrc
        row["verify_secs"] = round(vsecs, 1)
        row["verify_attempts"] = vattempts
        vpath = pathlib.Path(str(model) + ".verify.json")
        if vrc == 0 and vpath.exists():
            v = json.loads(vpath.read_text(encoding="utf-8"))
            row["metrics"] = v.get("metrics")
            row["status"] = "verified"
            m = row["metrics"]
            out(f"[{tag}] PASS {m['rel_pct']:.2f}% / δ {m['delta']:.3f} / 基线 {m['base_pct']:.2f}%")
        else:
            row["status"] = "verify-failed"
            out(f"[{tag}] FAIL 复核 rc={vrc}（{vattempts} 次；日志 {vlog}）")
    else:
        row["status"] = "trained"
    return row


def run_one_generic(cfg, tag, gpu, ctx):
    """模板模式：生产器 → 复核器 → 读 `<model>.verify.json` 的 metrics。"""
    t = dict(cfg)
    t.update(
        {
            "tag": tag,
            "out": str(ctx["out_dir"]),
            "data": ctx["data"],
            "holdout": ctx["holdout"],
            "gpu": gpu,
        }
    )
    t["model"] = render_template(ctx["model_tpl"], t)
    model = pathlib.Path(t["model"])
    tlog = ctx["out_dir"] / f"{tag}.train.log"
    vlog = ctx["out_dir"] / f"{tag}.verify.log"
    prod = [str(ctx["producer_bin"])] + [
        render_template(a, t) for a in ctx["producer_argv"]
    ]
    out(f"[{tag}] 生产…")
    rc, secs, attempts = run_with_retry(
        prod, tlog, ctx["timeout"], ctx["retries"], ctx.get("on_start")
    )
    row = {
        "tag": tag,
        "config": cfg,
        "model": str(model),
        "gpu": gpu,
        "train_rc": rc,
        "train_secs": round(secs, 1),
        "train_attempts": attempts,
    }
    if rc != 0:
        row["status"] = "train-failed"
        out(f"[{tag}] 生产失败 rc={rc}（{attempts} 次；日志 {tlog}）")
        return row
    if not ctx["verify"]:
        row["status"] = "trained"
        return row
    ver = [str(ctx["verify_bin"])] + [
        render_template(a, t) for a in ctx["verify_argv"]
    ]
    record = pathlib.Path(render_template(ctx["verify_record_tpl"], t))
    reject = pathlib.Path(str(record).removesuffix(".verify.json") + ".verify.reject.json")
    out(f"[{tag}] 复核…")
    vattempts = 0
    while True:
        vattempts += 1
        lg = vlog if vattempts == 1 else vlog.with_name(f"{vlog.name}.retry{vattempts}")
        vrc, vsecs = run(ver, lg, ctx["timeout"], ctx.get("on_start"))
        if vrc == 0 or not should_retry(vrc, reject.exists()) or vattempts > ctx["retries"]:
            break
        out(f"[{tag}] 复核失败 rc={vrc}，重试 {vattempts}/{ctx['retries']}")
    row["verify_rc"] = vrc
    row["verify_secs"] = round(vsecs, 1)
    row["verify_attempts"] = vattempts
    if vrc == 0 and record.exists():
        v = json.loads(record.read_text(encoding="utf-8"))
        row["metrics"] = v.get("metrics")
        row["status"] = "verified"
        m = row["metrics"] or {}
        brief = ", ".join(
            f"{k}={v:.4g}" if isinstance(v, float) else f"{k}={v}"
            for k, v in m.items()
            if isinstance(v, (int, float))
        )
        out(f"[{tag}] PASS {brief}")
    else:
        row["status"] = "verify-failed"
        out(f"[{tag}] FAIL 复核 rc={vrc}（{vattempts} 次；日志 {vlog}）")
    return row


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--spec")
    ap.add_argument("--bin-dir", default="target/release")
    ap.add_argument("--jobs", type=int, default=0, help="并发进程数（0 = 用规格里的 jobs，缺省 max(2, 卡数)）")
    ap.add_argument("--gpus", type=int, default=0, help="卡数（0 = 自动探测 --list-gpus）")
    ap.add_argument("--retries", type=int, default=1, help="训练/复核失败的重试次数（缺省 1）")
    ap.add_argument("--no-lease", action="store_true", help="不跨扫描器抢卡（默认会排队等租约）")
    ap.add_argument("--lease-wait", type=int, default=3600, help="等一张空闲卡的秒数（缺省 3600）")
    ap.add_argument("--lease-ttl", type=float, default=120.0, help="租约过期秒数（心跳每 ttl/3 续租）")
    ap.add_argument("--fresh", action="store_true", help="忽略已有产物与队列，全部重跑")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--timeout", type=int, default=3600, help="单个训练/复核的超时（秒）")
    ap.add_argument("--self-test", action="store_true")
    ap.add_argument("--reaggregate", help="只对已有 sweep.json 重算多种子聚合（不跑训练）")
    ap.add_argument("--by", default="", help="聚合键（缺省用规格里的 replicate，或 seed）")
    ap.add_argument("--metric", default="", help="聚合指标（缺省用 promote.metric）")
    args = ap.parse_args()
    if args.self_test:
        self_test()
        return
    if args.reaggregate:
        p = pathlib.Path(args.reaggregate)
        d = json.loads(p.read_text(encoding="utf-8"))
        spec0 = d.get("spec") or {}
        key = args.by or spec0.get("replicate") or "seed"
        metric = args.metric or (spec0.get("promote") or {}).get("metric") or "rel_pct"
        aggs = aggregate(d.get("rows", []), key, metric)
        d["aggregates"] = aggs
        p.write_text(json.dumps(d, ensure_ascii=False, indent=2), encoding="utf-8")
        print_aggregates(aggs)
        return
    if not args.spec:
        ap.error("需要 --spec（或 --self-test）")

    spec = json.loads(pathlib.Path(args.spec).read_text(encoding="utf-8"))
    # 模板模式（部件/纹理/提取）：producer + verifier 都由规格给 argv，深度专用逻辑不参与。
    generic = isinstance(spec.get("producer"), dict)
    if generic:
        data = list(spec.get("data", []))
        for g in spec.get("data_globs", []):
            data.extend(sorted(glob.glob(g)))
        holdout = list(spec.get("holdout", []))
    else:
        data = resolve_data(spec)
        holdout = spec["holdout"]
    base = spec.get("base", {})
    grid = spec.get("grid", {})
    out_dir = pathlib.Path(spec.get("out_dir", "runs/depth/sweep"))
    out_dir.mkdir(parents=True, exist_ok=True)
    bin_dir = pathlib.Path(args.bin_dir)
    if generic:
        # 生产器自己选卡（parts-train / parts-3d 都没有 --gpu-index），不做跨扫描器租约。
        pool = [0]
    else:
        pool = detect_gpu_pool(bin_dir / "parts-depth-gpu.exe")
        if args.gpus > 0:
            pool = pool[: args.gpus] or list(range(args.gpus))
    jobs = max(
        1,
        args.jobs
        or int(spec.get("jobs", 0))
        or (1 if generic else max(2, len(pool))),
    )
    slots = slot_gpus(jobs, pool)
    verify_on = spec.get("verify", True)
    mdl_tpl = spec.get("model", "{out}/{tag}")

    def model_for(cfg, tag):
        if not generic:
            return out_dir / f"{tag}.dcn"
        t = dict(cfg)
        t.update({"tag": tag, "out": str(out_dir)})
        return pathlib.Path(render_template(mdl_tpl, t))

    configs = build_configs(base, grid)
    grid_keys = sorted(grid)
    data_arg = ",".join(data)
    hold = ",".join(holdout)
    sha = spec_sha(spec)
    queue_path = out_dir / "sweep.queue.json"
    prev = {} if args.fresh else load_queue(queue_path, sha)
    out(
        f"共 {len(configs)} 个配置；数据 {len(data)} 目录；并发 {jobs}；卡池 {pool}（槽 {slots}）；"
        f"重试 {args.retries}；{'fresh' if args.fresh else '续跑'}；输出 {out_dir}"
    )

    if args.dry_run:
        for i, cfg in enumerate(configs):
            tag = tag_of(cfg, grid_keys, base)
            done = is_complete(model_for(cfg, tag), cfg, verify_on)
            if generic:
                t = dict(cfg)
                t.update(
                    {
                        "tag": tag,
                        "out": str(out_dir),
                        "data": ",".join(data),
                        "holdout": ",".join(holdout),
                        "gpu": slots[i % len(slots)],
                    }
                )
                t["model"] = render_template(mdl_tpl, t)
                prod = [spec["producer"]["bin"]] + [
                    render_template(a, t) for a in spec["producer"].get("argv", [])
                ]
                print(f"  [{'skip' if done and not args.fresh else 'run '}] {' '.join(prod)}")
                if verify_on:
                    ver = [spec["verifier"]["bin"]] + [
                        render_template(a, t) for a in spec["verifier"].get("argv", [])
                    ]
                    print(f"        verify: {' '.join(ver)}")
                continue
            cmd = " ".join([
                str(bin_dir / "parts-depth-gpu.exe"), "cnn-train", "--data", f"<{len(data)} dirs>",
                "--holdout", hold, "--out", str(out_dir / f"{tag}.dcn"),
                "--gpu-index", str(slots[i % len(slots)]), *cli_map(cfg),
            ])
            print(f"  [{'skip' if done and not args.fresh else 'run '}] {cmd}")
        return

    if generic:
        ctx = {
            "out_dir": out_dir,
            "data": ",".join(data),
            "holdout": ",".join(holdout),
            "producer_bin": resolve_bin(spec["producer"]["bin"], bin_dir),
            "producer_argv": spec["producer"].get("argv", []),
            "verify_bin": resolve_bin(spec["verifier"]["bin"], bin_dir),
            "verify_argv": spec["verifier"].get("argv", []),
            "model_tpl": mdl_tpl,
            "verify_record_tpl": spec.get("verify_record", "{model}.verify.json"),
            "verify": verify_on,
            "timeout": args.timeout,
            "retries": args.retries,
        }
    else:
        ctx = {
            "out_dir": out_dir, "data_arg": data_arg, "hold": hold,
            "train_bin": bin_dir / "parts-depth-gpu.exe",
            "verify_bin": bin_dir / "parts-depth-verify.exe",
            "verify": verify_on, "timeout": args.timeout, "retries": args.retries,
        }
    for b in ((ctx["producer_bin"], ctx["verify_bin"]) if generic
              else (ctx["train_bin"], ctx["verify_bin"])):
        if not b.exists():
            sys.exit(f"找不到 {b}（先 cargo build --release）")

    states = dict(prev)
    for pid in stale_pids(states):
        if kill_pid(pid):
            out(f"清理上次残留的训练进程 pid={pid}")
    pending = []
    rows = []
    for cfg in configs:
        tag = tag_of(cfg, grid_keys, base)
        model = model_for(cfg, tag)
        if not args.fresh and is_complete(model, cfg, verify_on):
            row = cached_row(tag, cfg, model, verify_on, prev.get(tag))
            rows.append(row)
            states[tag] = {"state": "cached", "metrics": row.get("metrics"), "gpu": row.get("gpu")}
            out(f"[{tag}] 已完成，跳过")
        else:
            pending.append((cfg, tag))

    t0 = time.time()
    tokens = queue.Queue()
    for g in slots:
        tokens.put(g)

    def mark_running(tag, gpu, pid):
        with QUEUE_LOCK:
            states[tag] = {"state": "running", "gpu": gpu, "pid": pid}
            save_queue(queue_path, sha, states)

    # 模板模式的生产器自己选卡 ⇒ 租约没有意义（租了也拦不住它用同一张卡）。
    lease_on = (not args.no_lease) and not generic
    owner = f"{out_dir.name}:{sha[:8]}:{os.getpid()}"

    def task(cfg, tag):
        t_wait = time.time()
        if lease_on:
            g = lease_acquire(pool, owner, args.lease_wait, args.lease_ttl)
            if g is None:
                out(f"[{tag}] 等卡超时（{args.lease_wait}s），跳过")
                return {"tag": tag, "config": cfg, "status": "lease-timeout"}
            waited = time.time() - t_wait
            if waited > 0.5:
                out(f"[{tag}] 排队 {waited:.0f}s 拿到 GPU {g}")
            stop = lease_start(g, owner, args.lease_ttl)
        else:
            g = tokens.get()
            stop = None
        try:
            ctx["on_start"] = lambda pid: mark_running(tag, g, pid)
            row = (run_one_generic if generic else run_one)(cfg, tag, g, ctx)
            with QUEUE_LOCK:
                states[tag] = {
                    "state": row["status"],
                    "gpu": g,
                    "train_attempts": row.get("train_attempts"),
                    "verify_attempts": row.get("verify_attempts"),
                    "metrics": row.get("metrics"),
                }
                save_queue(queue_path, sha, states)
            return row
        finally:
            if lease_on:
                lease_stop(g, owner, stop)
            else:
                tokens.put(g)

    if pending:
        with concurrent.futures.ThreadPoolExecutor(max_workers=jobs) as ex:
            futs = [ex.submit(task, cfg, tag) for cfg, tag in pending]
            for fut in concurrent.futures.as_completed(futs):
                rows.append(fut.result())
    wall = time.time() - t0
    order = {tag_of(c, grid_keys, base): i for i, c in enumerate(configs)}
    rows.sort(key=lambda r: order.get(r["tag"], 0))

    rule = spec.get("promote")
    promoted, rejected = [], []
    for r in rows:
        ok, why = evaluate_promotion(r, rule)
        r["promoted"] = ok
        r["promote_reason"] = why
        (promoted if ok else rejected).append({"tag": r["tag"], "why": why})

    replicate = spec.get("replicate")
    aggs = []
    if replicate:
        aggs = aggregate(rows, replicate, (spec.get("promote") or {}).get("metric", "rel_pct"))
    summary = out_dir / "sweep.json"
    summary.write_text(
        json.dumps(
            {"spec": spec, "jobs": jobs, "retries": args.retries, "wall_secs": round(wall, 1),
             "rows": rows, "aggregates": aggs},
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )
    (out_dir / "promoted.json").write_text(
        json.dumps(
            {"rule": rule, "promoted": [p["tag"] for p in promoted], "rejected": rejected},
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )
    ok = sum(1 for r in rows if r["status"] in ("verified", "trained"))
    cached = sum(1 for r in rows if r.get("cached"))
    out(
        f"\n完成 {ok}/{len(rows)}（跳过 {cached}，实跑 {len(pending)}）；墙钟 {wall:.0f}s；"
        f"晋级 {len(promoted)} 条；汇总 {summary}"
    )
    for p in promoted:
        out(f"  晋级 {p['tag']}")
    print_aggregates(aggs)

    cat = spec.get("catalogue")
    if cat:
        if generic:
            # 模板模式：目录器无参重建**全部**族表（默认路径），不猜是哪一族。
            subprocess.run([sys.executable, "scripts/depth_catalogue.py"], check=False)
            out("目录已重建（全部族表）")
        else:
            # 目录覆盖整棵结果树（默认 runs/depth），不是只扫本次 out_dir
            root = spec.get("catalogue_root", "runs/depth")
            subprocess.run(
                [sys.executable, "scripts/depth_catalogue.py", "--dir", root, "--out", cat],
                check=False,
            )
            out(f"目录已重建 {cat}（root={root}）")

    if any(r["status"] in ("train-failed", "verify-failed") for r in rows):
        sys.exit(1)


def self_test():
    rc = _SELFTEST.run_selftest(sys.modules[__name__])
    assert rc in (None, 0), f"depth_sweep self-test 返回异常码：{rc!r}"
    return 0
if __name__ == "__main__":
    main()
