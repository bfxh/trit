"""depth_sweep 的自测套件（通过注入的被测主模块运行）。"""

from __future__ import annotations

import json
import pathlib
import sys
import tempfile
import threading
import time


def run_selftest(api):
    aggregate = api.aggregate
    cfg_matches = api.cfg_matches
    evaluate_promotion = api.evaluate_promotion
    is_complete = api.is_complete
    lease_acquire = api.lease_acquire
    lease_held = api.lease_held
    lease_read = api.lease_read
    lease_release = api.lease_release
    lease_try = api.lease_try
    lease_write = api.lease_write
    parse_gpu_pool = api.parse_gpu_pool
    render_template = api.render_template
    should_retry = api.should_retry
    slot_gpus = api.slot_gpus
    spec_sha = api.spec_sha
    stale_pids = api.stale_pids

    good = {"status": "verified", "metrics": {"rel_pct": 7.3, "base_pct": 7.91}}
    over = {"status": "verified", "metrics": {"rel_pct": 8.5, "base_pct": 7.91}}
    weak = {"status": "verified", "metrics": {"rel_pct": 7.8, "base_pct": 7.91}}
    unver = {"status": "verify-failed", "metrics": {"rel_pct": 7.0, "base_pct": 7.91}}
    rule = {"max": 8.0, "beat_baseline_pp": 0.5}

    # 断点续跑：清单 + 配置一致性 + 复核记录
    with tempfile.TemporaryDirectory() as td:
        model = pathlib.Path(td) / "m.dcn"
        cfg = {"hidden": 32, "lr": 0.002, "epochs": 3}
        assert not is_complete(model, cfg, True), "无产物应判未完成"
        (pathlib.Path(str(model) + ".manifest.json")).write_text(
            json.dumps({"config": {"hidden": 32, "lr": 0.002, "epochs": 2}}), encoding="utf-8"
        )
        assert not is_complete(model, cfg, True), "config 不一致应判未完成"
        (pathlib.Path(str(model) + ".manifest.json")).write_text(
            json.dumps({"config": cfg}), encoding="utf-8"
        )
        assert not is_complete(model, cfg, True), "缺 verify.json 应判未完成"
        assert is_complete(model, cfg, False), "不要求复核时应判完成"
        (pathlib.Path(str(model) + ".verify.json")).write_text("{}", encoding="utf-8")
        assert is_complete(model, cfg, True), "产物齐了应判完成"

    # GPU 租约：互斥 / 过期抢占 / release 只对 owner 生效 / 排队
    old_dir = api.LEASE_DIR
    with tempfile.TemporaryDirectory() as td:
        api.LEASE_DIR = pathlib.Path(td)
        api._LEASE.LEASE_DIR = api.LEASE_DIR
        try:
            assert lease_try(0, "a"), "空卡应能拿到"
            assert not lease_try(0, "b"), "被占时不能再拿"
            assert lease_held(0)
            lease_write(1, {"gpu": 1, "owner": "x", "expires": time.time() - 1})
            assert not lease_held(1), "过期租约不算占用"
            assert lease_try(1, "b"), "过期租约应可抢占"
            assert (lease_read(1) or {}).get("owner") == "b"
            assert not lease_release(1, "a"), "release 只对 owner 生效"
            assert lease_release(1, "b")
            assert not lease_held(1)
            assert lease_release(0, "a") and lease_try(0, "a")
            got = {}

            def waiter():
                got["g"] = lease_acquire([0], "b", wait=5, ttl=60, poll=0.05)

            th = threading.Thread(target=waiter)
            th.start()
            time.sleep(0.3)
            assert "g" not in got, "被占时不应立刻拿到"
            lease_release(0, "a")
            th.join(timeout=5)
            assert got.get("g") == 0, "释放后排队者应拿到"
            lease_release(0, "b")
            slot = api._GPU_ID.GpuSlot(0, "pci:0000:81:00.0")
            assert lease_try(slot, "a") and api.lease_path(slot).name == "gpu_pci%3A0000%3A81%3A00.0.json"
            assert (lease_read(slot) or {}).get("gpu_id") == "pci:0000:81:00.0"
            assert lease_release(slot, "a")
        finally:
            api.LEASE_DIR = old_dir
            api._LEASE.LEASE_DIR = old_dir

    gid = api._GPU_ID
    rows = gid.parse_list_gpus("0: NVIDIA GeForce RTX 4060 Ti (DiscreteGpu)\n1: Intel(R) Graphics (IntegratedGpu)\n")
    assert gid.target_indices(rows) == [0]
    phys = [{"name": "NVIDIA GeForce RTX 4060 Ti", "device_type": "discrete", "id": "pci:0000:81:00.0"}, {"name": "Intel(R) Graphics", "device_type": "integrated", "id": "pci:0000:00:02.0"}]
    assert gid.map_ids(rows, phys) == {0: "pci:0000:81:00.0", 1: "pci:0000:00:02.0"}
    cases = [
        ("达标", evaluate_promotion(good, rule), (True, "达标")),
        ("超上限", evaluate_promotion(over, rule)[0], False),
        ("赢基线不够", evaluate_promotion(weak, rule)[0], False),
        ("未复核", evaluate_promotion(unver, rule)[0], False),
        ("无规则", evaluate_promotion(good, None)[0], False),
        ("缺指标", evaluate_promotion({"status": "verified"}, rule)[0], False),
        ("只给上限", evaluate_promotion(weak, {"max": 8.0})[0], True),
        ("只给基线", evaluate_promotion(good, {"beat_baseline_pp": 0.5})[0], True),
        ("槽分配 4x2", slot_gpus(4, [0, 1]), [0, 1, 0, 1]),
        ("槽分配 3x1", slot_gpus(3, [0]), [0, 0, 0]),
        ("槽分配 2x[2,5]", slot_gpus(2, [2, 5]), [2, 5]),
        (
            "卡池：有独显只取独显",
            parse_gpu_pool("0: A (DiscreteGpu)\n1: B (IntegratedGpu)\n2: W (Cpu)\n"),
            [0],
        ),
        (
            "卡池：没独显用非 CPU",
            parse_gpu_pool("0: A (IntegratedGpu)\n1: W (Cpu)\n"),
            [0],
        ),
        (
            "自定义指标",
            evaluate_promotion(
                {"status": "verified", "metrics": {"mae_log": 0.07}},
                {"metric": "mae_log", "max": 0.08},
            )[0],
            True,
        ),
        ("模板替换", render_template("{out}/{tag}.tpm", {"out": "E:/r", "tag": "x"}), "E:/r/x.tpm"),
        (
            "下限达标",
            evaluate_promotion(
                {"status": "verified", "metrics": {"miou": 0.42}},
                {"metric": "miou", "min": 0.4},
            )[0],
            True,
        ),
        (
            "下限不够",
            evaluate_promotion(
                {"status": "verified", "metrics": {"miou": 0.39}},
                {"metric": "miou", "min": 0.4},
            )[0],
            False,
        ),
        (
            "闭合全过",
            evaluate_promotion(
                {"status": "verified", "metrics": {"iou_mean": 0.55, "closed": 8, "scenes": 8}},
                {"metric": "iou_mean", "min": 0.5, "all_closed": True},
            )[0],
            True,
        ),
        (
            "闭合不全",
            evaluate_promotion(
                {"status": "verified", "metrics": {"iou_mean": 0.55, "closed": 7, "scenes": 8}},
                {"metric": "iou_mean", "min": 0.5, "all_closed": True},
            )[0],
            False,
        ),
        (
            "闭合缺读数",
            evaluate_promotion(
                {"status": "verified", "metrics": {"iou_mean": 0.55}},
                {"metric": "iou_mean", "min": 0.5, "all_closed": True},
            )[0],
            False,
        ),
        ("重试：失败可重试", should_retry(101, False), True),
        ("重试：拒绝不重试", should_retry(1, True), False),
        ("重试：成功不重试", should_retry(0, False), False),
        ("配置匹配：一致", cfg_matches({"a": 1, "b": 2}, {"a": 1}), True),
        ("配置匹配：不一致", cfg_matches({"a": 1}, {"a": 2}), False),
        ("配置匹配：缺键", cfg_matches({}, {"a": 1}), False),
        ("配置匹配：非字典", cfg_matches(None, {"a": 1}), False),
        (
            "规格指纹：键序无关",
            spec_sha({"a": 1, "b": [2]}) == spec_sha({"b": [2], "a": 1}),
            True,
        ),
        ("规格指纹：内容敏感", spec_sha({"a": 1}) != spec_sha({"a": 2}), True),
        (
            "残留进程：只挑 running 且有 pid",
            stale_pids(
                {
                    "a": {"state": "running", "pid": 111},
                    "b": {"state": "done", "pid": 222},
                    "c": {"state": "running"},
                    "d": {"state": "failed", "pid": 333},
                }
            ),
            [111],
        ),
    ]
    # 未知占位符必须判红（打错键名不许静默跑）
    try:
        render_template("{nope}", {})
        unknown_red = False
    except SystemExit:
        unknown_red = True
    cases.append(("模板未知键判红", unknown_red, True))

    # 多种子聚合：同配置不同 seed → mean/range；不同 steps 分开；未复核不收
    agg_rows = [
        {"status": "verified", "config": {"steps": 5000, "seed": 2}, "metrics": {"iou_mean": 0.60}},
        {"status": "verified", "config": {"steps": 5000, "seed": 3}, "metrics": {"iou_mean": 0.70}},
        {"status": "verified", "config": {"steps": 5000, "seed": 5}, "metrics": {"iou_mean": 0.65}},
        {"status": "verified", "config": {"steps": 10000, "seed": 2}, "metrics": {"iou_mean": 0.50}},
        {"status": "verify-failed", "config": {"steps": 5000, "seed": 7}, "metrics": {"iou_mean": 0.99}},
    ]
    agg = aggregate(agg_rows, "seed", "iou_mean")
    cases += [("聚合组数", len(agg), 2), ("聚合 n=3", agg[0]["n"], 3), ("聚合均值", round(agg[0]["mean"], 4), 0.65),
        ("聚合极差", round(agg[0]["range"], 4), 0.10), ("聚合种子排序", agg[0]["seeds"], [2, 3, 5]),
        ("聚合按均值降序", round(agg[1]["mean"], 4), 0.5), ("聚合排除未复核", all(a["n"] <= 3 for a in agg), True)]

    bad = [n for n, got, want in cases if got != want]
    for n, got, want in cases:
        print(f"  {n}: {'ok' if got == want else 'FAIL'}（got={got} want={want}）")
    if bad:
        print(f"FAIL {len(bad)} 条：{bad}")
        sys.exit(1)
    print(f"self-test {len(cases) + 5}/{len(cases) + 5} 通过（含文件系统 + 租约断言）")
