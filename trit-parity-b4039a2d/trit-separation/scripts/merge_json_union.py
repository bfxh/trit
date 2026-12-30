#!/usr/bin/env python3
"""棘轮 JSON 的 git 合并驱动：按策略做确定性 union，不产生冲突标记。

用法（由 `.gitattributes` + `git config merge.json-union.driver` 调起）：
    python scripts/merge_json_union.py <base> <ours> <theirs>

git 约定：结果写回 `<ours>`，退出 0 表示合并成功；退出 1 表示冲突（fail-closed）。

策略（按文件形状识别，不认识就退出 1，交给 git 报冲突）：
  - 测试面棘轮（每个单位一个测试数）：键并集，值取 **max**（计数只增）；
  - 模块预算台账（`caps` / `over_budget` 列表）：按文件并集，行数取 **min**（上限只降）；
  - 文档卫生台账（`changelog` + `drive_paths`）：`changelog` 取 min，`drive_paths` 按文件取 min；
  - 追加型清单（mutants 清单按 `name`、检查登记 `.agent/checks/registry.json` 按 `id`）：
    整条目三方并——只有一边动就取那一边，两边都动且结果不同 ⇒ 退出 1；`covers` 这类行号列表
    只在"两边都只是在祖先上追加"时取并集，按行号数值排序。

前三类是单调棘轮，不看共同祖先也不会算错；后两类会删条目也会改条目，只看两边必然把
"对面删掉的"当成"我这轮新增的"复活回来，所以必须用 base 做三方判定，判不清就 fail-closed。

自测：`python scripts/merge_json_union.py --self-test`
（纯函数之外，还真的起临时 git 仓让 git 调这个驱动合并一次——纯函数测过不等于接上线了。）
"""

from __future__ import annotations

import json
import os
import pathlib
import subprocess
import sys
import tempfile
from pathlib import Path


def load(path: str) -> dict:
    return json.loads(Path(path).read_text(encoding="utf-8"))


def merge_caps(left: list[dict], right: list[dict]) -> list[dict]:
    merged: dict[str, int] = {}
    for entry in left + right:
        name = entry["file"]
        lines = int(entry["lines"])
        merged[name] = min(merged.get(name, lines), lines)
    return [{"file": name, "lines": lines} for name, lines in sorted(merged.items())]


def merge_flat_counts(left: dict, right: dict) -> dict:
    merged: dict[str, int] = {}
    for key in set(left) | set(right):
        merged[key] = max(int(left.get(key, 0)), int(right.get(key, 0)))
    return dict(sorted(merged.items()))


def merge_docs_hygiene(left: dict, right: dict) -> dict:
    merged = dict(left)
    if "changelog" in left or "changelog" in right:
        merged["changelog"] = min(int(left.get("changelog", 0)), int(right.get("changelog", 0)))
    paths: dict[str, int] = {}
    for source in (left.get("drive_paths", {}), right.get("drive_paths", {})):
        for key, value in source.items():
            paths[key] = min(int(paths.get(key, value)), int(value))
    if "drive_paths" in left or "drive_paths" in right:
        merged["drive_paths"] = dict(sorted(paths.items()))
    return merged


_MISSING = object()


def _row_sort_key(value) -> tuple:
    """台账编号按数值排：`L30` 要排在 `L204` 之前，不能按字典序。"""
    text = str(value)
    digits = "".join(ch for ch in text if ch.isdigit())
    return (int(digits) if digits else 0, text)


def _three_way(base_value, ours_value, theirs_value):
    """一方没动取另一方；两边动成一样取那个值；判不清返回 None（调用方 fail-closed）。"""
    if ours_value == theirs_value:
        return ours_value
    if ours_value == base_value:
        return theirs_value
    if theirs_value == base_value:
        return ours_value
    return None


def _index_by(rows: list, key: str, where: str) -> dict:
    indexed: dict = {}
    for row in rows:
        name = row[key]
        if name in indexed:
            raise ValueError(f"{where} 里 {key}={name} 出现两次，不敢猜哪条算数")
        indexed[name] = row
    return indexed


def _appended_only(base_value, side_value) -> bool:
    return (
        isinstance(base_value, list)
        and isinstance(side_value, list)
        and all(any(item == one for item in side_value) for one in base_value)
    )


def _merged_field(base_value, ours_value, theirs_value, field: str, union_fields):
    chosen = _three_way(base_value, ours_value, theirs_value)
    if chosen is not None or field not in union_fields:
        return chosen
    if not (_appended_only(base_value, ours_value) and _appended_only(base_value, theirs_value)):
        return None
    union = list(ours_value)
    for item in theirs_value:
        if not any(item == one for one in union):
            union.append(item)
    return sorted(union, key=_row_sort_key)


def _merge_row(base_row: dict, ours_row: dict, theirs_row: dict, union_fields) -> dict | None:
    merged = dict(base_row)
    fields = list(base_row) + [f for f in ours_row if f not in base_row] + [
        f for f in theirs_row if f not in base_row and f not in ours_row
    ]
    for field in fields:  # 有序遍历：键序不能跟着 set 的哈希顺序漂，否则每次合并都写出新 diff
        chosen = _merged_field(
            base_row.get(field, _MISSING),
            ours_row.get(field, _MISSING),
            theirs_row.get(field, _MISSING),
            field,
            union_fields,
        )
        if chosen is None:
            return None
        if chosen is _MISSING:
            merged.pop(field, None)
        else:
            merged[field] = chosen
    return merged


def _merge_records(
    base: list, ours: list, theirs: list, key: str, union_fields: tuple[str, ...] = ()
) -> list:
    """按 key 做整条目三方并；顺序 = 祖先原序 → 我们新增 → 他们新增。"""
    bmap = _index_by(base, key, "base")
    omap = _index_by(ours, key, "ours")
    tmap = _index_by(theirs, key, "theirs")
    order: list = []
    for name in [row[key] for row in base] + [row[key] for row in ours] + [
        row[key] for row in theirs
    ]:
        if name not in order:
            order.append(name)
    merged: list = []
    for name in order:
        ours_row = omap.get(name, _MISSING)
        theirs_row = tmap.get(name, _MISSING)
        base_row = bmap.get(name, _MISSING)
        if ours_row is not _MISSING and theirs_row is not _MISSING:
            if ours_row == theirs_row:
                merged.append(ours_row)
                continue
            if base_row is _MISSING:
                raise ValueError(f"{key}={name}：两边各自新增且不同，留给 git 报冲突")
            chosen = _merge_row(base_row, ours_row, theirs_row, union_fields)
            if chosen is None:
                raise ValueError(f"{key}={name}：两边都改了同一条目且不同，留给 git 报冲突")
            merged.append(chosen)
        elif ours_row is not _MISSING:
            if base_row is _MISSING:
                merged.append(ours_row)
            elif ours_row == base_row:
                continue  # 对面删了、我没改 ⇒ 跟着删
            else:
                raise ValueError(f"{key}={name}：一边删一边改，留给 git 报冲突")
        elif theirs_row is not _MISSING:
            if base_row is _MISSING:
                merged.append(theirs_row)
            elif theirs_row == base_row:
                continue  # 我这删了、对面没改 ⇒ 跟着删
            else:
                raise ValueError(f"{key}={name}：一边删一边改，留给 git 报冲突")
    return merged


def merge_mutants(base, ours: list, theirs: list) -> list:
    for where, payload in (("base", base), ("theirs", theirs)):
        if not isinstance(payload, list):
            raise ValueError(f"mutants 清单：{where} 不是列表")
    return _merge_records(base, ours, theirs, "name")


def merge_registry(base, ours: dict, theirs: dict) -> dict:
    for where, payload in (("base", base), ("ours", ours), ("theirs", theirs)):
        if not isinstance(payload, dict) or not isinstance(payload.get("checks"), list):
            raise ValueError(f"检查登记：{where} 缺 `checks` 列表")
    merged: dict = {}
    for field in list(ours) + [name for name in theirs if name not in ours]:
        if field == "checks":
            merged["checks"] = _merge_records(
                base["checks"], ours["checks"], theirs["checks"], "id", ("covers",)
            )
            continue
        chosen = _three_way(
            base.get(field, _MISSING), ours.get(field, _MISSING), theirs.get(field, _MISSING)
        )
        if chosen is _MISSING:
            continue  # 两边都删了这个顶层键
        if chosen is None:
            raise ValueError(f"检查登记：顶层 `{field}` 两边都改且不同，留给 git 报冲突")
        merged[field] = chosen
    return merged


def _need_base(base, where: str):
    if base is None:
        raise ValueError(f"{where}：这种形状要看共同祖先才敢并，没拿到 base 不敢猜")
    return base


def _looks_like_registry(ours) -> bool:
    return isinstance(ours, dict) and isinstance(ours.get("checks"), list)


def _looks_like_mutants(ours) -> bool:
    return isinstance(ours, list) and all(
        isinstance(row, dict) and isinstance(row.get("name"), str) for row in ours
    )


def merge(ours, theirs, base=None) -> tuple[object, int]:
    """返回 (合并结果, 推荐缩进)；不认识形状或判不清抛 ValueError。"""
    if isinstance(ours, dict) and ("caps" in ours or "caps" in theirs):
        merged = dict(ours)
        merged["caps"] = merge_caps(ours.get("caps", []), theirs.get("caps", []))
        # 兼容旧格式：两边都没有 caps 时走 over_budget
        if "over_budget" in ours or "over_budget" in theirs:
            merged["over_budget"] = merge_caps(
                ours.get("over_budget", []), theirs.get("over_budget", [])
            )
        return merged, 2
    if isinstance(ours, dict) and _looks_like_registry(ours):
        return merge_registry(_need_base(base, "检查登记"), ours, theirs), 2
    if isinstance(ours, dict) and ("changelog" in ours or "drive_paths" in ours):
        return merge_docs_hygiene(ours, theirs), 1
    if (
        isinstance(ours, dict)
        and isinstance(theirs, dict)
        and (not ours or all(isinstance(v, int) for v in ours.values()))
        and (not theirs or all(isinstance(v, int) for v in theirs.values()))
    ):
        return merge_flat_counts(ours, theirs), 1
    if isinstance(ours, list) and _looks_like_mutants(ours):
        return merge_mutants(_need_base(base, "mutants 清单"), ours, theirs), 1
    raise ValueError("不认识的 JSON 形状")


def _git(repo: pathlib.Path, *args: str) -> tuple[int, str]:
    proc = subprocess.run(
        ["git", "-C", str(repo), *args],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        env={
            **os.environ,
            "GIT_MERGE_AUTOEDIT": "no",
            "GIT_CONFIG_GLOBAL": os.devnull,
        },
    )
    return proc.returncode, proc.stdout.decode("utf-8", "replace")


def _driver_command() -> str:
    exe = (sys.executable or "python").replace("\\", "/")
    script = str(pathlib.Path(__file__).resolve()).replace("\\", "/")
    return f'"{exe}" "{script}" %O %A %B'


def _driver_bytes(base, ours, theirs, seed: int) -> bytes:
    """按 git 的 %O %A %B 口径直接调一次驱动，返回合并后 ours 文件的字节。

    seed 用来改 PYTHONHASHSEED：同一份输入换个哈希种子必须写出完全一样的字节。
    """
    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        paths = []
        for name, payload in (("base", base), ("ours", ours), ("theirs", theirs)):
            path = root / f"{name}.json"
            path.write_text(json.dumps(payload) + "\n", encoding="utf-8")
            paths.append(path)
        code = subprocess.run(
            [sys.executable or "python", str(pathlib.Path(__file__).resolve()), *paths],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            env={**os.environ, "PYTHONHASHSEED": str(seed)},
        ).returncode
        return paths[1].read_bytes() if code == 0 else b""


# 接线用例：(base, ours/mine, theirs/side, 期望合并结果)；期望 None ⇒ 必须判冲突。
SCENARIOS = {
    "union": ({"a": 1}, {"b": 2}, {"a": 3}, {"a": 3, "b": 2}),
    "weird": ({"w": [1]}, {"w": [3]}, {"w": [2]}, None),
    "caps": (
        {"limit": 800, "caps": [{"file": "x.rs", "lines": 10}]},
        {"limit": 800, "caps": [{"file": "x.rs", "lines": 10}, {"file": "y.rs", "lines": 20}]},
        {"limit": 800, "caps": [{"file": "x.rs", "lines": 8}]},
        {"limit": 800, "caps": [{"file": "x.rs", "lines": 8}, {"file": "y.rs", "lines": 20}]},
    ),
    "mutants": (
        [{"name": "a", "new": 1}],
        [{"name": "a", "new": 1}, {"name": "b", "new": 2}],
        [{"name": "a", "new": 7}, {"name": "c", "new": 3}],
        [{"name": "a", "new": 7}, {"name": "b", "new": 2}, {"name": "c", "new": 3}],
    ),
    "mutants-clash": (
        [{"name": "a", "new": 1}],
        [{"name": "a", "new": 2}],
        [{"name": "a", "new": 3}],
        None,
    ),
    "mutants-drop-vs-edit": (
        [{"name": "a", "new": 1}],
        [{"name": "a", "new": 5}],
        [],
        None,
    ),
    "registry": (
        {"version": 1, "checks": [{"id": "C001", "covers": ["L10"]}]},
        {
            "version": 1,
            "checks": [{"id": "C001", "covers": ["L10", "L30"]}, {"id": "C002", "covers": ["L9"]}],
        },
        {"version": 1, "checks": [{"id": "C001", "covers": ["L10", "L20"]}]},
        {
            "version": 1,
            "checks": [{"id": "C001", "covers": ["L10", "L20", "L30"]}, {"id": "C002", "covers": ["L9"]}],
        },
    ),
    "registry-clash": (
        {"version": 1, "checks": [{"id": "C001", "min": 1}]},
        {"version": 1, "checks": [{"id": "C001", "min": 2}]},
        {"version": 1, "checks": [{"id": "C001", "min": 3}]},
        None,
    ),
    "registry-fields": (
        {"version": 1, "checks": [{"id": "C001", "covers": ["L10"]}]},
        {"version": 1, "checks": [{"id": "C001", "covers": ["L10"], "tier": "fast"}]},
        {"version": 1, "checks": [{"id": "C001", "covers": ["L10"], "shell": "bash"}]},
        {
            "version": 1,
            "checks": [
                {"id": "C001", "covers": ["L10"], "tier": "fast", "shell": "bash"}
            ],
        },
    ),
}


def merge_scenario(shape: str) -> tuple[int, str]:
    """真起一个临时仓：让 git 按 .gitattributes 调本驱动合并一次。

    shape 取自 SCENARIOS（`base/ours/theirs` 三方内容与期望结果）。
    返回 (merge 退出码, 合并后的文件内容)；冲突时内容为空串。
    """
    with tempfile.TemporaryDirectory() as tmp:
        repo = pathlib.Path(tmp)
        _git(repo, "init", "-q")
        _git(repo, "config", "user.email", "merge@example.invalid")
        _git(repo, "config", "user.name", "merge selftest")
        _git(repo, "config", "commit.gpgsign", "false")
        _git(repo, "config", "merge.json-union.driver", _driver_command())
        name = "ledger.json"
        (repo / ".gitattributes").write_text(f"{name} merge=json-union\n", encoding="utf-8")
        base, mine, theirs, _ = SCENARIOS[shape]
        (repo / name).write_text(json.dumps(base) + "\n", encoding="utf-8")
        _git(repo, "add", "-A")
        _git(repo, "commit", "-q", "-m", "base")
        default = _git(repo, "symbolic-ref", "--short", "HEAD")[1].strip()
        for branch, payload in (("side", theirs), ("mine", mine)):
            _git(repo, "switch", "-c", branch, default)
            (repo / name).write_text(json.dumps(payload) + "\n", encoding="utf-8")
            _git(repo, "add", "-A")
            _git(repo, "commit", "-q", "-m", branch)
        _git(repo, "switch", "mine")
        rc, _ = _git(repo, "merge", "--no-edit", "side")
        content = (repo / name).read_text(encoding="utf-8") if rc == 0 else ""
        return rc, content


def main(argv: list[str]) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()
    if len(argv) != 4:
        print(__doc__)
        return 2
    _, base_path, ours_path, theirs_path = argv
    try:
        ours = load(ours_path)
        theirs = load(theirs_path)
        base = load(base_path)
        merged, indent = merge(ours, theirs, base)
    except (OSError, ValueError, KeyError, TypeError, json.JSONDecodeError) as exc:
        print(f"json-union: 无法安全合并（{exc}）——留给 git 报冲突", file=sys.stderr)
        return 1
    Path(ours_path).write_text(
        json.dumps(merged, ensure_ascii=False, indent=indent) + "\n",
        encoding="utf-8",
        newline="\n",
    )
    return 0


def self_test() -> int:
    failures: list[str] = []
    total = [0]

    def check(name: str, actual, expected) -> None:
        total[0] += 1
        if actual != expected:
            failures.append(name)
            print(f"FAIL {name}: 期望 {expected!r}，实际 {actual!r}")

    def merge_of(*args):
        """判不清 ⇒ 返回 ("BAIL", 0)：正向用例靠断言判红，不靠抛异常炸掉整轮自测。"""
        try:
            return merge(*args)
        except ValueError:
            return ("BAIL", 0)

    # 测试面：max
    merged, indent = merge({"a": 3, "b": 5}, {"a": 4, "c": 1})
    check("flat union+max", merged, {"a": 4, "b": 5, "c": 1})
    check("flat indent", indent, 1)

    # 模块预算：min
    merged, indent = merge(
        {"limit": 800, "caps": [{"file": "x.rs", "lines": 10}, {"file": "y.rs", "lines": 20}]},
        {"limit": 800, "caps": [{"file": "x.rs", "lines": 8}, {"file": "z.rs", "lines": 5}]},
    )
    check(
        "caps union+min",
        merged["caps"],
        [
            {"file": "x.rs", "lines": 8},
            {"file": "y.rs", "lines": 20},
            {"file": "z.rs", "lines": 5},
        ],
    )
    check("caps indent", indent, 2)
    check("caps keeps limit", merged["limit"], 800)

    # 文档卫生：changelog min；drive_paths 并集 min
    merged, _ = merge(
        {"changelog": 100, "drive_paths": {"a.md": 3, "b.md": 2}},
        {"changelog": 120, "drive_paths": {"a.md": 1, "c.md": 4}},
    )
    check("docs changelog min", merged["changelog"], 100)
    check("docs drive_paths", merged["drive_paths"], {"a.md": 1, "b.md": 2, "c.md": 4})

    # 不认识的形状 ⇒ 抛错（调用方退出 1）
    try:
        merge({"weird": [1, 2]}, {"weird": [3]})
        check("unknown shape raises", False, True)
    except ValueError:
        check("unknown shape raises", True, True)

    # 追加型清单（mutants 清单）：整条目三方并
    merged, indent = merge_of(
        [{"name": "a", "new": 1}, {"name": "b", "new": 2}, {"name": "c", "new": 3}],
        [{"name": "a", "new": 9}, {"name": "b", "new": 2}, {"name": "d", "new": 4}],
        [{"name": "a", "new": 1}, {"name": "b", "new": 2}],
    )
    check(
        "mutants 三方并+顺序",
        merged,
        [
            {"name": "a", "new": 9},
            {"name": "b", "new": 2},
            {"name": "c", "new": 3},
            {"name": "d", "new": 4},
        ],
    )
    check("mutants indent", indent, 1)
    check(
        "mutants 对面删了跟删",
        merge_of([], [{"name": "a", "new": 1}], [{"name": "a", "new": 1}])[0],
        [],
    )
    check(
        "mutants 我们删了跟删",
        merge_of([{"name": "a", "new": 1}], [], [{"name": "a", "new": 1}])[0],
        [],
    )
    check(
        "mutants 异名各自新增取并",
        merge_of([{"name": "z", "new": 1}], [{"name": "y", "new": 1}], [])[0],
        [{"name": "z", "new": 1}, {"name": "y", "new": 1}],
    )
    check(
        "mutants 同名各自新增相同取一份",
        merge_of([{"name": "z", "new": 1}], [{"name": "z", "new": 1}], [])[0],
        [{"name": "z", "new": 1}],
    )
    check(
        "mutants 一边删一条一边改另一条",
        merge_of(
            [{"name": "b", "new": 2}],
            [{"name": "a", "new": 1}, {"name": "b", "new": 3}],
            [{"name": "a", "new": 1}, {"name": "b", "new": 2}],
        )[0],
        [{"name": "b", "new": 3}],
    )

    # 检查登记（registry）：条目按 id 并，covers 只在两边都追加时按行号取并
    merged, indent = merge_of(
        {"version": 1, "checks": [{"id": "C001", "covers": ["L10", "L30"]}]},
        {"version": 1, "checks": [{"id": "C001", "covers": ["L3", "L10"]}]},
        {"version": 1, "checks": [{"id": "C001", "covers": ["L10"]}]},
    )
    check(
        "registry covers 按行号数值并集",
        merged,
        {"version": 1, "checks": [{"id": "C001", "covers": ["L3", "L10", "L30"]}]},
    )
    check("registry indent", indent, 2)
    check(
        "registry 我们删条目跟删",
        merge_of(
            {"version": 1, "checks": [{"id": "C002", "min": 1}]},
            {"version": 1, "checks": [{"id": "C001", "min": 1}, {"id": "C002", "min": 1}]},
            {"version": 1, "checks": [{"id": "C001", "min": 1}, {"id": "C002", "min": 1}]},
        )[0],
        {"version": 1, "checks": [{"id": "C002", "min": 1}]},
    )
    check(
        "registry 对面删条目跟删",
        merge_of(
            {"version": 1, "checks": [{"id": "C001", "min": 1}, {"id": "C002", "min": 1}]},
            {"version": 1, "checks": [{"id": "C002", "min": 1}]},
            {"version": 1, "checks": [{"id": "C001", "min": 1}, {"id": "C002", "min": 1}]},
        )[0],
        {"version": 1, "checks": [{"id": "C002", "min": 1}]},
    )
    check(
        "registry 顶层新增取有的一侧",
        merge_of(
            {"version": 1, "checks": [], "owner_root": "."},
            {"version": 1, "checks": []},
            {"version": 1, "checks": []},
        )[0],
        {"version": 1, "checks": [], "owner_root": "."},
    )
    check(
        "registry 两边同改 covers 之外的字段取改动方",
        merge_of(
            {"checks": [{"id": "C001", "min": 2, "covers": ["L10"]}]},
            {"checks": [{"id": "C001", "min": 1, "covers": ["L10", "L20"]}]},
            {"checks": [{"id": "C001", "min": 1, "covers": ["L10"]}]},
        )[0],
        {"checks": [{"id": "C001", "min": 2, "covers": ["L10", "L20"]}]},
    )

    for name, args in (
        ("mutants 一边删一边改", ([], [{"name": "a", "new": 2}], [{"name": "a", "new": 1}])),
        (
            "mutants 两边同改不同",
            ([{"name": "a", "new": 2}], [{"name": "a", "new": 3}], [{"name": "a", "new": 1}]),
        ),
        ("mutants 同名各自新增不同", ([{"name": "a", "new": 1}], [{"name": "a", "new": 2}], [])),
        (
            "mutants 同一份清单里 name 重复",
            (
                [{"name": "a", "new": 1}, {"name": "a", "new": 2}],
                [{"name": "a", "new": 1}, {"name": "a", "new": 2}],
                [],
            ),
        ),
        (
            "registry 条目两边同改不同",
            (
                {"checks": [{"id": "C001", "min": 2}]},
                {"checks": [{"id": "C001", "min": 3}]},
                {"checks": [{"id": "C001", "min": 1}]},
            ),
        ),
        (
            "registry covers 一边删一边加",
            (
                {"checks": [{"id": "C001", "covers": ["L20"]}]},
                {"checks": [{"id": "C001", "covers": ["L10", "L30"]}]},
                {"checks": [{"id": "C001", "covers": ["L10"]}]},
            ),
        ),
        (
            "registry 顶层两边同改",
            (
                {"version": 2, "checks": []},
                {"version": 3, "checks": []},
                {"version": 1, "checks": []},
            ),
        ),
        ("registry 一边缺 checks", ({"checks": []}, {"version": 1}, {"version": 1})),
        ("mutants 清单缺 base", ([{"name": "a", "new": 1}], [{"name": "a", "new": 1}], None)),
        ("registry 缺 base", ({"checks": []}, {"checks": []}, None)),
    ):
        check(f"{name} ⇒ 留给冲突", merge_of(*args)[0], "BAIL")

    # 键序确定性：同一份输入换哈希种子复跑，字节必须一致（旧写法遍历 set，键序跟着种子漂）
    det_base, det_ours, det_theirs, det_expect = SCENARIOS["registry-fields"]
    round_zero = _driver_bytes(det_base, det_ours, det_theirs, 0)
    check("换哈希种子首跑有输出", bool(round_zero), True)
    # 2/5/10/11 是实测下来会让 set 遍历换顺序的种子；钉死这几个，回归才不会空跑。
    for seed in (2, 5, 10, 11):
        check(
            f"换 PYTHONHASHSEED={seed} 复跑字节一致",
            _driver_bytes(det_base, det_ours, det_theirs, seed),
            round_zero,
        )
    det_rows = [list(row) for row in json.loads(round_zero.decode("utf-8"))["checks"]] if round_zero else []
    check(
        "新增字段按 祖先→我们→他们 落键序",
        det_rows,
        [list(row) for row in det_expect["checks"]],
    )

    # 接线：让 git 真的按 .gitattributes 调用本驱动，每个形状都起一个临时仓合一次
    for shape, (_, _, _, expected) in SCENARIOS.items():
        rc, content = merge_scenario(shape)
        if expected is None:
            check(f"git 接线：{shape} 留给冲突", rc != 0, True)
            continue
        check(f"git 接线：{shape} 合并成功", rc, 0)
        check(f"git 接线：{shape} 无冲突标记", "<<<<<<<" in content, False)
        try:
            parsed = json.loads(content)
        except json.JSONDecodeError:
            parsed = None
        check(f"git 接线：{shape} 结果", parsed, expected)

    if failures:
        print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
        return 1
    print(f"self-test: {total[0]}/{total[0]} passed")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
