"""`trit-gpu-id` 与 depth_sweep 卡池之间的桥：稳定指纹 + 目标 `--gpu-index` 映射。"""

from __future__ import annotations

import json
import os
import pathlib
import re
import shutil
import subprocess


class GpuSlot(int):
    """携带稳定指纹的 GPU 下标；与 int 完全兼容，`--gpu-index`/JSON 仍是数字。"""

    def __new__(cls, index, lease_id=None):
        self = int.__new__(cls, index)
        self.lease_id = lease_id
        self.gpu_id = lease_id
        return self

    def __repr__(self):
        return f"{int(self)}({self.lease_id})" if self.lease_id else int.__repr__(self)


_LINE = re.compile(r"^\s*(\d+)\s*:\s*(.*?)\s*\(([A-Za-z]+)\)\s*$")
_TYPE = {
    "discretegpu": "discrete",
    "integratedgpu": "integrated",
    "virtualgpu": "virtual",
    "cpu": "cpu",
    "other": "other",
}


def parse_list_gpus(text):
    rows = []
    for pos, line in enumerate(ln for ln in text.splitlines() if ln.strip()):
        m = _LINE.match(line)
        if m:
            rows.append({"index": int(m.group(1)), "name": m.group(2), "type": m.group(3)})
        else:
            rows.append({"index": pos, "name": line.strip(), "type": ""})
    return rows


def target_indices(rows):
    """与旧 parse_gpu_pool 同口径：优先 DiscreteGpu，否则非 CPU；空则 [0]。"""
    disc = [r["index"] for r in rows if r["type"].lower() == "discretegpu"]
    if not disc:
        disc = [r["index"] for r in rows if r["type"].lower() != "cpu"]
    return disc or [0]


def _norm(name):
    return re.sub(r"[^a-z0-9]+", "", str(name).lower())


def _same_type(target_type, physical_type):
    return _TYPE.get(str(target_type).lower(), str(target_type).lower()) == physical_type


def map_ids(rows, physical):
    """目标卡行 → `trit-gpu-id --json` 物理卡的稳定 id；名字+类型优先，退索引。"""
    by_name = {}
    for p in physical:
        by_name.setdefault(_norm(p.get("name", "")), []).append(p)
    out = {}
    for r in rows:
        cands = by_name.get(_norm(r["name"]), [])
        typed = [p for p in cands if _same_type(r["type"], p.get("device_type", ""))]
        hit = typed[0] if len(typed) == 1 else (cands[0] if len(cands) == 1 else None)
        if hit is None and 0 <= r["index"] < len(physical):
            hit = physical[r["index"]]
        if hit and hit.get("id"):
            out[r["index"]] = str(hit["id"])
    return out


def find_trit_gpu_id(bin_path):
    env = os.environ.get("TRIT_GPU_ID")
    if env and pathlib.Path(env).exists():
        return pathlib.Path(env)
    base = pathlib.Path(bin_path)
    names = ("trit-gpu-id.exe", "trit-gpu-id") if os.name == "nt" else ("trit-gpu-id", "trit-gpu-id.exe")
    for name in names:
        p = base.with_name(name)
        if p.exists():
            return p
    found = shutil.which("trit-gpu-id")
    return pathlib.Path(found) if found else None


def read_physical(exe):
    try:
        p = subprocess.run(
            [str(exe), "--json"], capture_output=True, text=True,
            encoding="utf-8", errors="replace", timeout=60
        )
        if p.returncode != 0:
            return []
        data = json.loads(p.stdout)
        return data.get("physical", []) if isinstance(data, dict) else []
    except Exception:
        return []


def detect_gpu_pool(bin_path, list_text):
    rows = parse_list_gpus(list_text)
    wanted = target_indices(rows)
    exe = find_trit_gpu_id(bin_path)
    ids = map_ids(rows, read_physical(exe)) if exe else {}
    slots = []
    for r in rows:
        if r["index"] not in wanted:
            continue
        gid = ids.get(r["index"])
        slots.append(GpuSlot(r["index"], gid) if gid else r["index"])
    return slots or [0]