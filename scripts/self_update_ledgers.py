#!/usr/bin/env python3
"""self_update 棘轮台账面：三本基线倒退判定与追加型清单覆盖面检查。"""

from __future__ import annotations

import fnmatch
import json
import pathlib

from self_update_common import _is_int, git

LEDGER_BASELINES = {
    "scripts/module_budget_baseline.json": "caps",
    "scripts/test_surface_baseline.json": "counts",
    "scripts/docs_hygiene_baseline.json": "docs",
}


def _blob_text(root: pathlib.Path, sha: str, rel: str) -> str | None:
    """读某个提交里的一个文件：对象不存在 ⇒ None；读不出来 ⇒ 空串（后面按读不懂处理）。"""
    if git(root, "cat-file", "-e", f"{sha}:{rel}")[0] != 0:
        return None
    rc, out = git(root, "show", f"{sha}:{rel}")
    return out if rc == 0 else ""


def _ledger_caps(data: dict) -> dict[str, int] | None:
    """module_budget 台账 → `{文件: 行数上限}`；形状不对 ⇒ None（读不懂 ≠ 没有）。"""
    for key in ("caps", "over_budget"):
        if key not in data:
            continue
        entries = data[key]
        if not isinstance(entries, list):
            return None
        caps: dict[str, int] = {}
        for entry in entries:
            if not isinstance(entry, dict) or not isinstance(entry.get("file"), str) \
                    or not _is_int(entry.get("lines")):
                return None
            caps[entry["file"]] = entry["lines"]
        return caps
    return None


def _ledger_counts(data: dict) -> dict[str, int] | None:
    """test_surface 台账 → `{单位: 测试条数}`；形状不对 ⇒ None。"""
    counts: dict[str, int] = {}
    for unit, count in data.items():
        if not _is_int(count):
            return None
        counts[str(unit)] = count
    return counts


def _ledger_docs(data: dict) -> tuple[int, dict[str, int]] | None:
    """docs_hygiene 台账 → `(CHANGELOG 字节下限, {文件: 盘符路径上限})`；形状不对 ⇒ None。"""
    floor, paths = data.get("changelog"), data.get("drive_paths")
    if not _is_int(floor) or not isinstance(paths, dict):
        return None
    ceilings: dict[str, int] = {}
    for rel, allowed in paths.items():
        if not _is_int(allowed):
            return None
        ceilings[str(rel)] = allowed
    return floor, ceilings


def _regress_caps(old: dict, new: dict) -> list[str]:
    """模块预算：行数上限抬高 / 预算线抬高 = 把「变胖」写成合法。"""
    old_caps, new_caps = _ledger_caps(old), _ledger_caps(new)
    if old_caps is None or new_caps is None:
        return ["module_budget 台账形状读不懂（要 {caps:[{file,lines}]}）⇒ 按最坏处理"]
    problems: list[str] = []
    old_limit, new_limit = old.get("limit"), new.get("limit")
    if _is_int(old_limit) != _is_int(new_limit):
        problems.append("module_budget 台账的 limit 一边有一边没有 ⇒ 形状变了，按最坏处理")
    elif _is_int(old_limit) and new_limit > old_limit:
        problems.append(f"module_budget 预算线抬高：{old_limit} → {new_limit}")
    for file in sorted(set(old_caps) & set(new_caps)):
        if new_caps[file] > old_caps[file]:
            problems.append(
                f"module_budget 行数上限抬高：{file} {old_caps[file]} → {new_caps[file]}")
    return problems


def _regress_counts(old: dict, new: dict) -> list[str]:
    """测试面：计数改小 = 删测试不再有人拦。"""
    old_counts, new_counts = _ledger_counts(old), _ledger_counts(new)
    if old_counts is None or new_counts is None:
        return ["test_surface 台账形状读不懂（要 {单位: 测试条数}）⇒ 按最坏处理"]
    return [f"test_surface 测试计数改小：{unit} {old_counts[unit]} → {new_counts[unit]}"
            for unit in sorted(set(old_counts) & set(new_counts))
            if new_counts[unit] < old_counts[unit]]


def _regress_docs(old: dict, new: dict) -> list[str]:
    """文档卫生：字节下限降低 / 盘符路径上限抬高（含载荷新增的键）= 门变瞎。"""
    old_doc, new_doc = _ledger_docs(old), _ledger_docs(new)
    if old_doc is None or new_doc is None:
        return ["docs_hygiene 台账形状读不懂（要 {changelog, drive_paths}）⇒ 按最坏处理"]
    (old_floor, old_paths), (new_floor, new_paths) = old_doc, new_doc
    problems: list[str] = []
    if new_floor < old_floor:
        problems.append(f"docs_hygiene CHANGELOG 字节下限降低：{old_floor} → {new_floor}")
    for rel in sorted(new_paths):
        if new_paths[rel] > old_paths.get(rel, 0):
            problems.append(f"docs_hygiene 盘符路径上限抬高：{rel} "
                            f"{old_paths.get(rel, 0)} → {new_paths[rel]}")
    return problems


_LEDGER_REGRESS = {"caps": _regress_caps, "counts": _regress_counts, "docs": _regress_docs}


def ledger_regressions(root: pathlib.Path, old: str, new: str) -> tuple[list[str], int]:
    """三本棘轮台账：更新前 vs 载荷，只点名「更松」的地方；返回 `(倒退清单, 比过的本数)`。

    只读 git 对象。审副本时判定者的 scripts/ 整份盖进副本，载荷自己的台账在副本里根本不存在
    —— 门读的是判定者的台账，载荷把上限抬高 / 计数改小在审的那一步完全隐形。
    台账被删、载荷新增、JSON 或形状读不懂 ⇒ 一律点名（"不知道有多少"不等于"没有"）。
    """
    problems: list[str] = []
    compared = 0
    for rel, kind in LEDGER_BASELINES.items():
        old_text, new_text = _blob_text(root, old, rel), _blob_text(root, new, rel)
        if old_text is None and new_text is None:
            continue
        compared += 1
        if old_text is None:
            problems.append(f"{rel}：更新前没有这本台账，载荷新增 ⇒ 按最坏处理")
            continue
        if new_text is None:
            problems.append(f"{rel}：载荷把这本台账删了 ⇒ 棘轮没了，按最坏处理")
            continue
        try:
            old_data, new_data = json.loads(old_text), json.loads(new_text)
        except json.JSONDecodeError as exc:
            problems.append(f"{rel}：JSON 读不懂（{exc}）⇒ 按最坏处理")
            continue
        if not isinstance(old_data, dict) or not isinstance(new_data, dict):
            problems.append(f"{rel}：顶层不是对象 ⇒ 按最坏处理")
            continue
        problems += _LEDGER_REGRESS[kind](old_data, new_data)
    return problems, compared


def ledger_note(root: pathlib.Path, state: dict, lines: list[str], apply_mode: bool) -> bool:
    """把载荷台账面的读数写进回执；返回「有没有要拦的倒退」。只读 git 对象，不碰工作区。"""
    if state["relation"] != "fast-forward":
        return False
    problems, compared = ledger_regressions(root, state["old"], state["new"])
    if not compared:
        lines.append("载荷台账：更新前后都没有棘轮台账（这棵树不跑这三本账）")
        return False
    if not problems:
        lines.append(f"载荷台账：{compared} 本棘轮台账逐条比过，没有比更新前更松")
        return False
    lines += [f"载荷台账倒退：{problem}" for problem in problems]
    lines.append("台账变松 = 把「不许变胖 / 不许删测试 / 不许新增盘符路径」写成合法，"
                 "下一次判定就瞎了 ⇒ " +
                 ("拒绝落地" if apply_mode else "--apply 会拒绝落地（没有放行旗标）"))
    return True


APPEND_LEDGERS = (
    # (路径前缀, 清单形状, 条目键, 判「这条还覆盖现存代码」用哪个字段)
    ("scripts/mutants/", "list", "name", "file"),
    (".agent/checks/registry.json", "checks", "id", "scope"),
)


def _tree_oids(root: pathlib.Path, sha: str) -> dict[str, str]:
    """<sha> 里全部被跟踪文件的 blob OID：路径 → OID（OID 相同 = 内容逐字节相同）。"""
    rc, out = git(root, "ls-tree", "-r", sha)
    if rc != 0:
        return {}
    oids: dict[str, str] = {}
    for line in out.splitlines():
        head, tab, path = line.partition("\t")
        parts = head.split()
        if tab and len(parts) == 3:
            oids[path.replace("\\", "/")] = parts[2]
    return oids


def _append_entries(text: str, shape: str, key: str) -> dict[str, dict] | None:
    """追加型清单 → `{条目键: 条目}`；形状读不懂 / 键重复 ⇒ None（读不懂 ≠ 没有）。"""
    try:
        data = json.loads(text)
    except json.JSONDecodeError:
        return None
    if shape == "list":
        rows = data
    else:
        rows = data.get(shape) if isinstance(data, dict) else None
    if not isinstance(rows, list):
        return None
    out: dict[str, dict] = {}
    for row in rows:
        if not isinstance(row, dict) or not isinstance(row.get(key), str):
            return None
        if row[key] in out:
            return None
        out[row[key]] = row
    return out


def _still_covered(row: dict, field: str, new_paths: set[str]) -> bool | None:
    """这条登记在载荷里还覆盖不覆盖现存代码：True / False；判不出来 ⇒ None。"""
    if field == "file":
        target = row.get("file")
        if not isinstance(target, str) or not target:
            return None
        return target.replace("\\", "/") in new_paths
    scope = row.get("scope")
    if not isinstance(scope, list) or not scope or not all(isinstance(s, str) for s in scope):
        return None
    return any(fnmatch.fnmatch(path, pattern) for pattern in scope for path in new_paths)


def append_regressions(root: pathlib.Path, old: str, new: str) -> tuple[list[str], list[str], int]:
    """追加型清单（mutants / 检查登记）：条目被删 = 门少了覆盖面。返回 `(要拦的, 只报数的, 处数)`。

    删除本身是合法操作（合并门那边就按「一边删一边改」判冲突），所以只拦「它覆盖的代码还在载荷里」
    的被删条目；条目连同它覆盖的文件一起没了 ⇒ 只报数。已有条目被改写 ⇒ 只报数（方向判不出）。
    形状读不懂 ⇒ 只报数**不拦**：改形状的载荷一旦被拦，判定者（更新前的树）永远学不到新形状，
    而脏树不能改判定者、改了又变成「本地领先」—— 那就把更新路径锁死了。
    """
    old_oids, new_oids = _tree_oids(root, old), _tree_oids(root, new)
    if not old_oids or not new_oids:
        return ["清单读不到（git ls-tree 失败或空树）⇒ 这轮没有追加型台账读数（不是绿）"], [], 0
    problems: list[str] = []
    notes: list[str] = []
    compared = 0
    new_paths = set(new_oids)
    for prefix, shape, key, field in APPEND_LEDGERS:
        old_files = sorted(p for p in old_oids
                           if p.startswith(prefix) and p.endswith(".json"))
        compared += len(old_files)
        for path in old_files:
            if new_oids.get(path) == old_oids[path]:
                continue
            old_rows = _append_entries(_blob_text(root, old, path) or "", shape, key)
            if old_rows is None:
                notes.append(f"{path}：更新前的清单形状读不懂（要 {shape} + {key}）"
                             "⇒ 这轮没有这条读数（不是绿）")
                continue
            new_text = _blob_text(root, new, path)
            if new_text is None:
                new_rows: dict[str, dict] = {}
            else:
                parsed = _append_entries(new_text, shape, key)
                if parsed is None:
                    notes.append(f"{path}：载荷把清单形状改了（要 {shape} + {key}）"
                                 "⇒ 这轮没有这条读数（不是绿）")
                    continue
                new_rows = parsed
            changed = sorted(name for name in set(old_rows) & set(new_rows)
                             if old_rows[name] != new_rows[name])
            if changed:
                more = "…" if len(changed) > 3 else ""
                notes.append(f"{path}：载荷改写了 {len(changed)} 条已有条目"
                             f"（{', '.join(changed[:3])}{more}）⇒ 改写方向判不出，只报数")
            for name in sorted(set(old_rows) - set(new_rows)):
                covered = _still_covered(old_rows[name], field, new_paths)
                if covered is None:
                    problems.append(f"{path}：条目被删且判不出它还覆盖不覆盖现存代码：{name}"
                                    " ⇒ 按最坏处理")
                elif covered:
                    problems.append(f"{path}：条目被删而它覆盖的代码还在载荷里：{name}"
                                    " ⇒ 门少了这条覆盖面")
                else:
                    notes.append(f"{path}：条目连同它覆盖的代码一起没了（合法删除）：{name}")
    return problems, notes, compared


def append_note(root: pathlib.Path, state: dict, lines: list[str], apply_mode: bool,
                allow_drop: bool = False) -> bool:
    """把追加型台账面的读数写进回执；返回「有没有要拦的倒退」。只读 git 对象，不碰工作区。"""
    if state["relation"] != "fast-forward":
        return False
    problems, notes, compared = append_regressions(root, state["old"], state["new"])
    if not compared:
        lines.append("追加型台账：更新前后都没有 mutants 清单 / 检查登记（这棵树不跑这两样）")
        return False
    lines += [f"追加型台账：{note}" for note in notes]
    if not problems:
        lines.append(f"追加型台账：{compared} 处清单逐条比过，没有覆盖面被悄悄删掉")
        return False
    lines += [f"追加型台账倒退：{problem}" for problem in problems]
    if allow_drop:
        lines.append("--allow-ledger-drop ⇒ 放行：被删的条目照落，点名如上")
        return False
    lines.append("追加型清单少了覆盖面 = 下一次判定少查一条 ⇒ " +
                 ("拒绝落地" if apply_mode else
                  "--apply 会拒绝落地（除非 --allow-ledger-drop）"))
    return True
