"""alignment_gate 的清单校验核心：字段约束、路径安全、目标树与证据核对。"""

from __future__ import annotations

import copy
import importlib.util
import fnmatch
import hashlib
import json
import os
import re
import sys


_SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))


def _load_schema():
    path = os.path.join(_SCRIPT_DIR, "alignment_gate_schema.py")
    spec = importlib.util.spec_from_file_location("trit_alignment_gate_schema", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


_SCHEMA = _load_schema()
sys.modules["trit_alignment_gate_schema"] = _SCHEMA
from trit_alignment_gate_schema import (  # noqa: E402
    ART_FIELDS, AlignmentFailure, CHANGE_BAD_RX, EVIDENCE_KINDS, EV_FIELDS,
    EV_FIELDS_V3, GOAL_FIELDS, GOAL_V1_FIELDS, GOAL_V2_FIELDS, LOCATOR_RX,
    NG_FIELDS, PRIORITIES, REQ_FIELDS, SCHEMA, SCHEMAS, SCHEMA_V1, SCHEMA_V2,
    SCHEMA_V3, SHA_RX, TOP_FIELDS,
)

def _display(root, path):
    try:
        rel = os.path.relpath(os.path.abspath(path), os.path.abspath(root))
    except ValueError:
        return os.path.basename(path)
    if rel == ".":
        return "."
    if rel.startswith(os.pardir + os.sep) or rel == os.pardir:
        return os.path.basename(path)
    return rel.replace("\\", "/")


def _safe_rel(root, rel, node, what):
    """Resolve a repo-relative path and refuse escape (absolute, .., symlink)."""
    if not isinstance(rel, str) or not rel.strip():
        raise AlignmentFailure("bad-path", f"{what} 路径为空或不是字符串", node)
    raw = rel.strip().replace("\\", "/")
    if os.path.isabs(rel) or CHANGE_BAD_RX.match(rel):
        raise AlignmentFailure("bad-path", f"{what} 路径必须是仓库相对路径：{rel!r}", node)
    norm = os.path.normpath(raw).replace("\\", "/")
    if norm in ("", ".") or norm == ".." or norm.startswith("../"):
        raise AlignmentFailure("bad-path", f"{what} 路径逃出 root：{rel!r}", node)
    full = os.path.abspath(os.path.join(root, norm))
    root_real = os.path.realpath(root)
    full_real = os.path.realpath(full)
    try:
        common = os.path.commonpath([root_real, full_real])
    except ValueError:
        raise AlignmentFailure("bad-path", f"{what} 路径与 root 不同盘：{rel!r}", node)
    if os.path.normcase(common) != os.path.normcase(root_real):
        raise AlignmentFailure("bad-path", f"{what} 路径经符号链接逃出 root：{rel!r}", node)
    return norm, full


def _is_file(root, rel, node, what):
    norm, full = _safe_rel(root, rel, node, what)
    if not os.path.isfile(full):
        raise AlignmentFailure(f"{what}-missing", f"{what} 文件不存在：{norm}", node)
    return norm, full


def _line_text(full):
    try:
        with open(full, "r", encoding="utf-8", errors="replace") as fh:
            return fh.read()
    except OSError as e:
        raise AlignmentFailure("locator-unreadable", f"文件读不出：{e}")


def _check_locator(full, locator, node):
    if locator is None:
        return
    if not isinstance(locator, str) or not locator.strip():
        raise AlignmentFailure("locator-invalid", "locator 必须是非空字符串", node)
    token = locator.strip()
    m = LOCATOR_RX.match(token)
    if m:
        start = int(m.group(1))
        end = int(m.group(2) or start)
        if start < 1 or end < start:
            raise AlignmentFailure("locator-invalid", f"locator 行号非法：{token}", node)
        text = _line_text(full)
        lines = len(text.splitlines())
        if end > lines:
            raise AlignmentFailure("locator-out-of-range",
                                   f"locator {token} 超出文件行数 {lines}", node)
        return
    if token.startswith("text:"):
        needle = token[5:]
        if not needle:
            raise AlignmentFailure("locator-invalid", "text: locator 缺少内容", node)
        if needle not in _line_text(full):
            raise AlignmentFailure("locator-missing", f"locator 文本未出现：{needle!r}", node)
        return
    raise AlignmentFailure("locator-invalid",
                           f"locator 只支持 Lx、Lx-Ly 或 text:<片段>：{token!r}", node)


def _norm_command(value):
    """Whitespace/backslash/case-insensitive command identity for provenance."""
    return " ".join(str(value).replace("\\", "/").split()).lower()


def _check_sha(full, sha, node):
    if sha is None:
        return True
    if not isinstance(sha, str) or not SHA_RX.match(sha.strip()):
        raise AlignmentFailure("sha-invalid", f"sha256 不是 64 位十六进制：{sha!r}", node)
    h = hashlib.sha256()
    try:
        with open(full, "rb") as fh:
            for chunk in iter(lambda: fh.read(65536), b""):
                h.update(chunk)
    except OSError as e:
        raise AlignmentFailure("hash-unreadable", f"文件读不出：{e}", node)
    if h.hexdigest().lower() != sha.strip().lower():
        raise AlignmentFailure("hash-mismatch", "sha256 与磁盘内容不符", node)
    return True


def _norm_changed(root, changed):
    out = []
    for item in changed or []:
        if not isinstance(item, str) or not item.strip():
            raise AlignmentFailure("bad-change", f"changed 路径为空或不是字符串：{item!r}")
        try:
            norm, _ = _safe_rel(root, item, None, "changed")
        except AlignmentFailure as e:
            raise AlignmentFailure("bad-change", e.message)
        out.append(norm)
    return out


def _glob_match(path, patterns):
    for p in patterns:
        p = str(p).replace("\\", "/")
        if fnmatch.fnmatchcase(path, p):
            return True
    return False


def _has_glob(pattern):
    """True when a path pattern has fnmatch magic; literal paths can be intersected."""
    return any(ch in str(pattern) for ch in "*?[")


def _scope_overlap(pattern, ng_paths):
    """Conservative declared-scope overlap: literals exact, globs only vs literals."""
    pattern = str(pattern).replace("\\", "/")
    if _has_glob(pattern):
        return any(pattern == str(p).replace("\\", "/") or
                   (not _has_glob(p) and _glob_match(str(p).replace("\\", "/"), [pattern]))
                   for p in ng_paths)
    return any(_glob_match(pattern, [str(p)]) for p in ng_paths)


def _fail(report, code, message, node=None):
    report["failures"].append({"code": code, "message": message,
                              **({"node": node} if node else {})})


def _warn(report, code, message, node=None):
    report["warnings"].append({"code": code, "message": message,
                              **({"node": node} if node else {})})


def _as_list(value, node, field, report):
    if value is None:
        return []
    if not isinstance(value, list):
        _fail(report, f"{field}-invalid", f"{field} 必须是数组", node)
        return []
    return value


def _nonempty_str(value, node, what):
    return isinstance(value, str) and bool(value.strip())


def _unknown_fields(obj, allowed, node, what, report):
    if not isinstance(obj, dict):
        _fail(report, f"{what}-invalid", f"{what} 必须是对象", node)
        return False
    unknown = sorted(set(obj) - allowed)
    if unknown:
        _fail(report, "unknown-field", f"{what} 有未知字段：{unknown}", node)
    return True


def _build_report(root, manifest_path):
    return {
        "schema": SCHEMA,
        "status": "unknown",
        "exit": 3,
        "manifest": _display(root, manifest_path),
        "score": 0.0,
        "must_score": 0.0,
        "counts": {"goals": 0, "requirements": 0, "must": 0, "artifacts": 0, "evidence": 0,
                   "provenance": 0, "provenance_verified": 0,
                   "changed": 0, "changed_known": 0, "linked_changes": 0},
        "coverage": {"requirements_with_artifact": 0, "requirements_with_evidence": 0,
                     "requirements_with_provenance": 0, "requirements_provenance_verified": 0,
                     "requirements_with_changes": 0, "requirements_changes_realized": 0,
                     "requirements_full": 0, "must_full": 0, "goals_covered": 0},
        "failures": [],
        "warnings": [],
    }


def load_manifest(root, manifest_path):
    """Read and syntax-check the file. Unknown shape is a report, not a traceback."""
    report = _build_report(root, manifest_path)
    if not os.path.isfile(manifest_path):
        _fail(report, "manifest-missing", f"对齐清单不存在：{report['manifest']}")
        return None, report
    try:
        with open(manifest_path, "rb") as fh:
            doc = json.loads(fh.read().decode("utf-8-sig"))
    except (OSError, UnicodeDecodeError, ValueError) as e:
        _fail(report, "manifest-unreadable", f"对齐清单读不出或坏 JSON：{e}")
        return None, report
    if not isinstance(doc, dict):
        _fail(report, "manifest-unreadable", "对齐清单必须是 JSON 对象")
        return None, report
    if doc.get("schema") not in SCHEMAS:
        _fail(report, "schema-mismatch",
              f"schema 必须是 {' 或 '.join(repr(s) for s in SCHEMAS)}，实际 {doc.get('schema')!r}")
        return None, report
    report["schema"] = doc.get("schema")
    return doc, report


def _read_goals(doc, report):
    """Validate the goal layer and return ({goal_id: goal}, root_id).

    alignment/1 keeps the legacy single `goal` object.  alignment/2 and
    alignment/3 use `goals` with an optional `parent`, allow subgoals, and
    require exactly one root.
    """
    schema = doc.get("schema")
    if schema == SCHEMA_V1:
        if "goals" in doc:
            _fail(report, "goals-field",
                  "alignment/1 使用 goal 单对象；要子目标请改用 alignment/2 的 goals 数组")
        goal = doc.get("goal")
        if not isinstance(goal, dict):
            _fail(report, "goal-missing", "必须有一个 goal 对象")
            return {}, ""
        _unknown_fields(goal, GOAL_V1_FIELDS, "goal", "goal", report)
        goal_id = str(goal.get("id", "")).strip()
        if not goal_id:
            _fail(report, "goal-invalid", "goal.id 不能为空")
        if not _nonempty_str(goal.get("text"), goal_id or None, "goal.text"):
            _fail(report, "goal-invalid", "goal.text 不能为空", goal_id or None)
        if goal_id:
            goal["_id"] = goal_id
            report["goal"] = goal_id
            report["counts"]["goals"] = 1
        return ({goal_id: goal} if goal_id else {}), goal_id

    if schema not in (SCHEMA_V2, SCHEMA_V3):
        return {}, ""

    if "goal" in doc:
        _fail(report, "goal-field",
              f"{schema} 使用 goals 数组；单目标也写成 goals:[{{...}}]")
    raw = _as_list(doc.get("goals"), None, "goals", report)
    if not raw:
        _fail(report, "goals-missing", f"{schema} 至少需要一个 goal")
        return {}, ""

    goal_map = {}
    for i, goal in enumerate(raw):
        node = f"goal[{i}]"
        if not isinstance(goal, dict):
            _fail(report, "goal-invalid", f"{node} 必须是对象", node)
            continue
        _unknown_fields(goal, GOAL_V2_FIELDS, node, "goal", report)
        goal_id = str(goal.get("id", "")).strip()
        if not goal_id:
            _fail(report, "goal-invalid", f"{node} 缺少 id", node)
            continue
        if goal_id in goal_map:
            _fail(report, "duplicate-id", f"goal id 重复：{goal_id}", goal_id)
            continue
        if not _nonempty_str(goal.get("text"), goal_id, "goal.text"):
            _fail(report, "goal-invalid", f"{goal_id} 的 text 不能为空", goal_id)
        goal["_id"] = goal_id
        goal_map[goal_id] = goal

    report["counts"]["goals"] = len(goal_map)
    parent_of = {}
    roots = []
    for goal_id, goal in goal_map.items():
        parent = goal.get("parent")
        if parent is None:
            roots.append(goal_id)
            continue
        if not isinstance(parent, str) or not parent.strip():
            _fail(report, "goal-parent",
                  f"{goal_id} 的 parent 必须是 goal id 或 null", goal_id)
            continue
        parent = parent.strip()
        parent_of[goal_id] = parent
        if parent not in goal_map:
            _fail(report, "unknown-goal-parent",
                  f"{goal_id} 的 parent 不存在：{parent}", goal_id)

    if len(roots) != 1:
        _fail(report, "goal-root",
              f"必须有且只有一个根 goal（parent=null），实际 {len(roots)} 个：{roots}")
        root_id = ""
    else:
        root_id = roots[0]
        report["goal"] = root_id

    # Every goal must reach the unique root; cycles and unknown parents fail.
    for goal_id in goal_map:
        seen = []
        cur = goal_id
        while cur in goal_map:
            if cur in seen:
                _fail(report, "goal-cycle",
                      f"goal parent 链成环：{' -> '.join(seen + [cur])}", goal_id)
                break
            seen.append(cur)
            parent = parent_of.get(cur)
            if parent is None:
                if root_id and cur != root_id:
                    _fail(report, "goal-not-root",
                          f"{goal_id} 的 goal 链没有落到根 {root_id}（实际 {cur}）", goal_id)
                break
            cur = parent
        else:
            if cur:
                _fail(report, "goal-not-root",
                      f"{goal_id} 的 goal 链没有落到根 {root_id or '<none>'}（实际 {cur}）", goal_id)
    return goal_map, root_id


def validate(root, doc, changed=None, strict=True, executed=None, changed_known=False):
    root = os.path.abspath(root)
    report = _build_report(root, os.path.join(root, ".agent", "alignment.json"))
    if not isinstance(doc, dict):
        _fail(report, "manifest-invalid", "对齐清单必须是对象")
        return report
    # validate() must be idempotent: it annotates nodes with `_id`/`_priority`
    # while walking the graph.  Work on a copy so a second validation of the
    # same caller object cannot see its own synthetic fields as unknown keys.
    doc = copy.deepcopy(doc)
    schema = doc.get("schema", SCHEMA)
    report["schema"] = schema
    _unknown_fields(doc, TOP_FIELDS, "manifest", "manifest", report)
    evidence_fields = EV_FIELDS_V3 if schema == SCHEMA_V3 else EV_FIELDS

    goal_map, _root_id = _read_goals(doc, report)

    requirements = _as_list(doc.get("requirements"), None, "requirements", report)
    artifacts = _as_list(doc.get("artifacts"), None, "artifacts", report)
    evidence = _as_list(doc.get("evidence"), None, "evidence", report)
    non_goals = _as_list(doc.get("non_goals"), None, "non_goals", report)
    allow_unlinked = _as_list(doc.get("allow_unlinked"), None, "allow_unlinked", report)
    for i, item in enumerate(allow_unlinked):
        if not isinstance(item, str) or not item.strip():
            _fail(report, "allow-unlinked-invalid",
                  f"allow_unlinked[{i}] 必须是非空 glob 字符串", "allow_unlinked")
    for i, raw in enumerate(allow_unlinked):
        if isinstance(raw, str):
            norm = raw.replace("\\", "/")
            if os.path.isabs(raw) or CHANGE_BAD_RX.match(raw) or ".." in norm.split("/"):
                _fail(report, "allow-unlinked-invalid",
                      f"allow_unlinked[{i}] 必须是仓库相对 glob：{raw!r}", "allow_unlinked")

    if not requirements:
        _fail(report, "no-requirements", "至少需要一条 requirement；空清单不算对齐")

    # --- ids: one namespace for goal/requirements/artifacts/evidence/non_goals -----
    ids = {}
    for goal_id in goal_map:
        ids[goal_id] = "goal"
    for kind, items, spec in (("requirement", requirements, REQ_FIELDS),
                              ("artifact", artifacts, ART_FIELDS),
                              ("evidence", evidence, evidence_fields),
                              ("non_goal", non_goals, NG_FIELDS)):
        for i, item in enumerate(items):
            node = f"{kind}[{i}]"
            if not isinstance(item, dict):
                _fail(report, f"{kind}-invalid", f"{node} 必须是对象", node)
                continue
            _unknown_fields(item, spec, node, kind, report)
            item_id = str(item.get("id", "")).strip()
            if not item_id:
                _fail(report, f"{kind}-id", f"{node} 缺少 id", node)
                continue
            if item_id in ids:
                _fail(report, "duplicate-id", f"id 重复：{item_id}", item_id)
            else:
                ids[item_id] = kind
            item["_id"] = item_id
            item["_kind"] = kind

    req_map = {r.get("_id"): r for r in requirements
               if isinstance(r, dict) and r.get("_id")}
    artifact_map = {a.get("_id"): a for a in artifacts
                    if isinstance(a, dict) and a.get("_id")}
    evidence_map = {e.get("_id"): e for e in evidence
                    if isinstance(e, dict) and e.get("_id")}
    non_goal_map = {n.get("_id"): n for n in non_goals
                    if isinstance(n, dict) and n.get("_id")}

    # Explicit non-goal object references: a requirement may not cite an
    # artifact/evidence that the manifest already excluded by name.
    ng_art_refs = set()
    ng_ev_refs = set()
    for nid, ng in non_goal_map.items():
        for field, target, sink in (("artifacts", artifact_map, ng_art_refs),
                                    ("evidence", evidence_map, ng_ev_refs)):
            refs = _as_list(ng.get(field), nid, field, report)
            for ref in refs:
                if not isinstance(ref, str) or ref not in target:
                    _fail(report, f"non-goal-{field}-ref",
                          f"{nid} 引用了不存在的 {field}：{ref!r}", nid)
                    continue
                sink.add(ref)

    # --- requirement shape/parent chain ------------------------------------------
    valid_parents = set(req_map) | set(goal_map)
    parent_of = {}
    for i, req in enumerate(requirements):
        if not isinstance(req, dict):
            continue
        rid = req.get("_id") or f"requirement[{i}]"
        if not _nonempty_str(req.get("text"), rid, "requirement.text"):
            _fail(report, "requirement-text", f"{rid} 的 text 不能为空", rid)
        priority = req.get("priority", "must")
        if priority not in PRIORITIES:
            _fail(report, "priority-invalid", f"{rid} 的 priority 必须是 must/should/may", rid)
            priority = "must"
        req["_priority"] = priority
        changes = req.get("changes")
        if changes is not None and not isinstance(changes, list):
            _fail(report, "changes-invalid", f"{rid} 的 changes 必须是数组", rid)
        parent = req.get("parent")
        if not isinstance(parent, str) or not parent.strip():
            _fail(report, "missing-parent", f"{rid} 没有 parent（需求必须显式挂到目标或上层需求）", rid)
            parent = ""
        else:
            parent = parent.strip()
            parent_of[rid] = parent
            if parent not in valid_parents:
                _fail(report, "unknown-parent", f"{rid} 的 parent 不存在：{parent}", rid)

    # cycle detection: every requirement must terminate at the single goal
    for rid in req_map:
        seen = []
        cur = rid
        while cur in req_map:
            if cur in seen:
                _fail(report, "parent-cycle", f"parent 链成环：{' -> '.join(seen + [cur])}", rid)
                break
            seen.append(cur)
            cur = parent_of.get(cur, "")
        else:
            if cur not in goal_map:
                _fail(report, "goal-not-reached",
                      f"{rid} 的 parent 链没有终止在任何 goal（实际 {cur or '<empty>'}）", rid)

    # A goal is covered only when at least one requirement's parent chain passes
    # through it.  Merely having some requirement somewhere in the tree is not
    # coverage: a child goal with no descendant requirement is a decorative
    # branch, and the old `goals_covered = 1 if req_map else 0` hid that.
    covered_goals = set()
    for rid in req_map:
        cur = rid
        seen = set()
        while cur in req_map and cur not in seen:
            seen.add(cur)
            cur = parent_of.get(cur, "")
        goal_cur = cur
        goal_seen = set()
        while goal_cur in goal_map and goal_cur not in goal_seen:
            goal_seen.add(goal_cur)
            covered_goals.add(goal_cur)
            parent = goal_map[goal_cur].get("parent")
            if not isinstance(parent, str) or not parent.strip():
                break
            goal_cur = parent.strip()
    for gid in goal_map:
        if gid not in covered_goals:
            _fail(report, "goal-uncovered",
                  f"{gid} 没有任何 requirement 的父链覆盖它", gid)

    # --- artifacts/evidence: path, hash, locator --------------------------------
    artifact_ok = set()
    for i, art in enumerate(artifacts):
        if not isinstance(art, dict):
            continue
        aid = art.get("_id") or f"artifact[{i}]"
        path = art.get("path")
        if not isinstance(path, str) or not path.strip():
            _fail(report, "artifact-path", f"{aid} 缺少 path", aid)
            continue
        try:
            norm, full = _is_file(root, path, aid, "artifact")
            _check_sha(full, art.get("sha256"), aid)
            _check_locator(full, art.get("locator"), aid)
            artifact_ok.add(aid)
            art["_path"] = norm
        except AlignmentFailure as e:
            _fail(report, e.code, e.message, e.node or aid)

    evidence_ok = set()
    evidence_prov = set()
    evidence_verified = set()
    executed_norm = None
    if executed is not None:
        executed_norm = {_norm_command(x) for x in executed
                         if isinstance(x, str) and x.strip()}
    for i, ev in enumerate(evidence):
        if not isinstance(ev, dict):
            continue
        eid = ev.get("_id") or f"evidence[{i}]"
        kind = ev.get("kind", "file") if schema == SCHEMA_V3 else "file"
        if schema == SCHEMA_V3 and kind not in EVIDENCE_KINDS:
            _fail(report, "evidence-kind",
                  f"{eid} 的 kind 必须是 file 或 run：{kind!r}", eid)
            continue
        path = ev.get("path")
        if not isinstance(path, str) or not path.strip():
            _fail(report, "evidence-path", f"{eid} 缺少 path", eid)
            continue
        try:
            norm, full = _is_file(root, path, eid, "evidence")
            _check_sha(full, ev.get("sha256"), eid)
            _check_locator(full, ev.get("locator"), eid)
            evidence_ok.add(eid)
            ev["_path"] = norm
        except AlignmentFailure as e:
            _fail(report, e.code, e.message, e.node or eid)
            continue
        if schema == SCHEMA_V3 and kind == "run":
            command = ev.get("command")
            if not isinstance(command, str) or not command.strip():
                _fail(report, "evidence-command",
                      f"{eid} 是 run 证据，但没有声明 command", eid)
                continue
            if norm.lower() not in _norm_command(command):
                _fail(report, "evidence-command-path",
                      f"{eid} 的 command 没有点名证据文件 {norm}", eid)
                continue
            evidence_prov.add(eid)
            if executed_norm is not None:
                if _norm_command(command) in executed_norm:
                    evidence_verified.add(eid)
                else:
                    _fail(report, "evidence-not-executed",
                          f"{eid} 声明的 command 没有出现在本次成功 run 记录里：{command!r}", eid)

    # --- non_goals must be concrete path globs ---------------------------------
    for i, ng in enumerate(non_goals):
        if not isinstance(ng, dict):
            continue
        nid = ng.get("_id") or f"non_goal[{i}]"
        if not _nonempty_str(ng.get("text"), nid, "non_goal.text"):
            _fail(report, "non-goal-text", f"{nid} 的 text 不能为空", nid)
        paths = ng.get("paths")
        if not isinstance(paths, list) or not paths:
            _fail(report, "non-goal-paths", f"{nid} 必须给出至少一个 paths glob", nid)
            ng["_paths"] = []
            continue
        clean = []
        for p in paths:
            if not isinstance(p, str) or not p.strip():
                _fail(report, "non-goal-paths", f"{nid} 的 paths 含空值", nid)
                continue
            raw = p.strip().replace("\\", "/")
            if os.path.isabs(p) or CHANGE_BAD_RX.match(p) or raw.startswith("../") \
                    or ".." in raw.split("/"):
                _fail(report, "non-goal-paths", f"{nid} 的路径必须是仓库相对 glob：{p!r}", nid)
                continue
            clean.append(raw)
        ng["_paths"] = clean

    # Declared scope must not overlap a non-goal before the run even starts.
    # Glob-vs-glob intersection is not decidable with fnmatch, so exact duplicate
    # globs and literal paths are rejected; actual changes stay the post-run net.
    for aid, art in artifact_map.items():
        apath = art.get("_path")
        if not apath:
            continue
        for nid, ng in non_goal_map.items():
            if _glob_match(apath, ng.get("_paths", [])):
                _fail(report, "non-goal-artifact-path",
                      f"{aid} 的产物路径落进 non_goal {nid}：{apath}", aid)
    for raw in allow_unlinked:
        if not isinstance(raw, str):
            continue
        for nid, ng in non_goal_map.items():
            paths = ng.get("_paths", [])
            if _scope_overlap(raw, paths):
                _fail(report, "non-goal-scope",
                      f"allow_unlinked {raw!r} 与 non_goal {nid} 重叠", "allow_unlinked")

    # --- requirement references + coverage --------------------------------------
    total_full = 0
    must_total = must_full = 0
    for i, req in enumerate(requirements):
        if not isinstance(req, dict):
            continue
        rid = req.get("_id") or f"requirement[{i}]"
        arts = _as_list(req.get("artifacts"), rid, "artifacts", report)
        evs = _as_list(req.get("evidence"), rid, "evidence", report)
        for aid in arts:
            if not isinstance(aid, str) or aid not in artifact_map:
                _fail(report, "missing-artifact-ref", f"{rid} 引用了不存在的 artifact：{aid!r}", rid)
            elif aid in ng_art_refs:
                _fail(report, "non-goal-artifact",
                      f"{rid} 引用了 non_goal 明确排除的 artifact：{aid}", rid)
        for eid in evs:
            if not isinstance(eid, str) or eid not in evidence_map:
                _fail(report, "missing-evidence-ref", f"{rid} 引用了不存在的 evidence：{eid!r}", rid)
            elif eid in ng_ev_refs:
                _fail(report, "non-goal-evidence",
                      f"{rid} 引用了 non_goal 明确排除的 evidence：{eid}", rid)
        changes = req.get("changes")
        if isinstance(changes, list):
            for p in changes:
                if not isinstance(p, str):
                    continue
                for nid, ng in non_goal_map.items():
                    paths = ng.get("_paths", [])
                    if _scope_overlap(p, paths):
                        _fail(report, "non-goal-scope",
                              f"{rid} 的 declared change 与 non_goal {nid} 重叠：{p}", rid)
        has_art = any(aid in artifact_ok for aid in arts if isinstance(aid, str))
        has_ev = any(eid in evidence_ok for eid in evs if isinstance(eid, str))
        has_prov = schema == SCHEMA_V3 and any(
            eid in evidence_prov for eid in evs if isinstance(eid, str))
        has_verified = schema == SCHEMA_V3 and any(
            eid in evidence_verified for eid in evs if isinstance(eid, str))
        priority = req.get("_priority", "must")
        if has_art:
            report["coverage"]["requirements_with_artifact"] += 1
        if has_ev:
            report["coverage"]["requirements_with_evidence"] += 1
        if has_prov:
            report["coverage"]["requirements_with_provenance"] += 1
        if has_verified:
            report["coverage"]["requirements_provenance_verified"] += 1
        if has_art and has_ev:
            total_full += 1
        if priority == "must":
            must_total += 1
            if has_art and has_ev:
                must_full += 1
            if not has_art:
                _fail(report, "missing-artifact", f"{rid} 是 must，但没有有效产物", rid)
            if not has_ev:
                _fail(report, "missing-evidence", f"{rid} 是 must，但没有有效证据", rid)
            if schema == SCHEMA_V3 and not has_prov:
                _fail(report, "missing-provenance",
                      f"{rid} 是 must，但没有绑定 run command 的证据", rid)
        elif priority == "should":
            if strict and not has_art:
                _fail(report, "missing-artifact", f"{rid} 是 should（strict），但没有有效产物", rid)
            elif not has_art:
                _warn(report, "missing-artifact", f"{rid} 是 should，但没有有效产物", rid)
            if strict and not has_ev:
                _fail(report, "missing-evidence", f"{rid} 是 should（strict），但没有有效证据", rid)
            elif not has_ev:
                _warn(report, "missing-evidence", f"{rid} 是 should，但没有有效证据", rid)
            if schema == SCHEMA_V3 and not has_prov:
                if strict:
                    _fail(report, "missing-provenance",
                          f"{rid} 是 should（strict），但没有绑定 run command 的证据", rid)
                else:
                    _warn(report, "missing-provenance",
                          f"{rid} 是 should，但没有绑定 run command 的证据", rid)
        else:
            if not has_art:
                _warn(report, "optional-no-artifact", f"{rid} 是 may，没有产物（仅警告）", rid)
            if not has_ev:
                _warn(report, "optional-no-evidence", f"{rid} 是 may，没有证据（仅警告）", rid)
            if schema == SCHEMA_V3 and not has_prov:
                _warn(report, "optional-no-provenance",
                      f"{rid} 是 may，没有绑定 run command 的证据（仅警告）", rid)
        req["_artifacts"] = arts
        req["_evidence"] = evs

    # --- contradictions ----------------------------------------------------------
    pairs = set()
    for i, req in enumerate(requirements):
        if not isinstance(req, dict):
            continue
        rid = req.get("_id") or f"requirement[{i}]"
        for other in _as_list(req.get("contradicts"), rid, "contradicts", report):
            if not isinstance(other, str) or other not in req_map:
                _fail(report, "unknown-contradiction", f"{rid} 声明矛盾的对象不存在：{other!r}", rid)
                continue
            if other == rid:
                _fail(report, "self-contradiction", f"{rid} 声明与自己矛盾", rid)
                continue
            pair = tuple(sorted((rid, other)))
            if pair in pairs:
                continue
            pairs.add(pair)
            _fail(report, "contradiction", f"需求互相矛盾：{pair[0]} <-> {pair[1]}",
                  f"{pair[0]}|{pair[1]}")

    # --- changed files: every change must align to a requirement or artifact ------
    # `changed` alone is a caller-supplied coverage set (it may be a subset);
    # only `changed_known` says the full actual set is known, so only that can
    # prove every declared change actually happened.
    coverage_known = changed is not None or changed_known
    full_known = changed_known
    changed_norm = []
    if coverage_known:
        try:
            changed_norm = _norm_changed(root, changed or [])
        except AlignmentFailure as e:
            _fail(report, e.code, e.message)
            changed_norm = []
        report["counts"]["changed_known"] = 1 if full_known else 0
        report["counts"]["changed"] = len(changed_norm)
        linked = set()
        for path in changed_norm:
            hit_ng = [nid for nid, ng in non_goal_map.items()
                      if _glob_match(path, ng.get("_paths", []))]
            if hit_ng:
                _fail(report, "non-goal-change",
                      f"变更落进 non_goal {hit_ng[0]}：{path}", hit_ng[0])
                continue
            if _glob_match(path, allow_unlinked):
                linked.add(path)
                continue
            hit_req = []
            for rid, req in req_map.items():
                if _glob_match(path, req.get("changes", []) if isinstance(req.get("changes"), list) else []):
                    hit_req.append(rid)
            hit_art = [aid for aid, art in artifact_map.items() if art.get("_path") == path]
            if hit_req or hit_art:
                linked.add(path)
            else:
                _fail(report, "unlinked-change", f"变更没有对齐到任何 requirement：{path}")
        report["counts"]["linked_changes"] = len(linked)
        # A declared change is a promise: only the full actual set can witness it.
        # An empty set is not a free pass (the old no-op smoke proved that hole);
        # must/strict failures, may warns.
        if full_known:
            for rid, req in req_map.items():
                patterns = req.get("changes") if isinstance(req.get("changes"), list) else []
                if not patterns:
                    continue
                report["coverage"]["requirements_with_changes"] += 1
                missing = [str(p) for p in patterns
                           if not any(_glob_match(path, [str(p)]) for path in changed_norm)]
                if not missing:
                    report["coverage"]["requirements_changes_realized"] += 1
                    continue
                message = f"{rid} 声明的变更在本次实际变更中不存在：{', '.join(missing)}"
                priority = req.get("_priority", "must")
                if priority == "must" or (priority == "should" and strict):
                    _fail(report, "declared-change-missing", message, rid)
                else:
                    _warn(report, "declared-change-missing", message, rid)

    report["counts"].update({"requirements": len(req_map), "artifacts": len(artifact_ok),
                             "evidence": len(evidence_ok),
                             "provenance": len(evidence_prov),
                             "provenance_verified": len(evidence_verified)})
    report["counts"]["must"] = must_total
    report["coverage"].update({"requirements_full": total_full, "must_full": must_full,
                               "goals_covered": len(covered_goals)})
    total_req = len(req_map)
    report["score"] = round(total_full / total_req, 3) if total_req else 0.0
    report["must_score"] = round(must_full / must_total, 3) if must_total else 0.0

    if report["failures"]:
        report["status"] = "unaligned"
        report["exit"] = 1
    else:
        report["status"] = "aligned"
        report["exit"] = 0
    return report
