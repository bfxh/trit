"""alignment_gate 的自测与随机压力套件（通过注入的被测模块运行）。"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import random
import tempfile


def run_selftest(api):
    SCHEMA_V2 = api.SCHEMA_V2
    SCHEMA_V3 = api.SCHEMA_V3
    _base_doc = api._base_doc
    _base_v2_doc = api._base_v2_doc
    _base_v3_doc = api._base_v3_doc
    _say = api._say
    _scaffold = api._scaffold
    _write = api._write
    argparse = api.argparse
    check = api.check
    hashlib = api.hashlib
    json = api.json
    os = api.os
    tempfile = api.tempfile
    validate = api.validate
    checks = 0

    def ok(cond, msg):
        nonlocal checks
        checks += 1
        if not cond:
            raise AssertionError(msg)

    def status(root, doc, changed=None, strict=True, executed=None, changed_known=False):
        return validate(root, doc, changed, strict, executed=executed,
                        changed_known=changed_known)

    def expect(report, code, msg):
        ok(any(f["code"] == code for f in report["failures"]), f"{msg}（实际 {report['failures']}）")

    with tempfile.TemporaryDirectory() as td:
        root = os.path.join(td, "root")
        os.makedirs(root)
        _write(root, "src/a.py", "def f():\n    return 1\n")
        _write(root, "tests/test_a.py", "from src.a import f\n\ndef test_a():\n    assert f() == 1\n")
        base = _base_doc()

        r = status(root, base)
        ok(r["status"] == "aligned" and r["exit"] == 0, "有效清单 aligned")
        ok(r["score"] == 1.0 and r["must_score"] == 1.0, "覆盖率 1.0")
        ok(r["coverage"]["goals_covered"] == 1, "goal 覆盖")
        ok(r["coverage"]["requirements_full"] == 2, "两条需求全链")
        ok(r["counts"]["goals"] == 1, "v1 单目标计数")

        d = _base_v2_doc()
        r = status(root, d)
        ok(r["status"] == "aligned" and r["schema"] == SCHEMA_V2, "v2 单根目标 aligned")
        r = check(root, _write(root, "v2.json", json.dumps(_base_v2_doc(), ensure_ascii=False)))
        ok(r["status"] == "aligned" and r["schema"] == SCHEMA_V2, "v2 清单经 check/load 仍 aligned")
        d = _base_v2_doc()
        d["goals"].append({"id": "G2", "text": "子目标", "parent": "G1"})
        d["requirements"][0]["parent"] = "G2"
        d["requirements"][1]["parent"] = "R1"
        r = status(root, d)
        ok(r["status"] == "aligned" and r["counts"]["goals"] == 2
           and r["coverage"]["goals_covered"] == 2,
           "v2 子目标链 aligned，且需求父链覆盖两层 goal")
        d = _base_v2_doc()
        d["goals"].append({"id": "G2", "text": "空挂的子目标", "parent": "G1"})
        r = status(root, d)
        expect(r, "goal-uncovered", "v2 子目标没有需求覆盖")
        ok(r["coverage"]["goals_covered"] == 1, "空挂子目标不计入 goals_covered")
        r = status(root, d, strict=False)
        expect(r, "goal-uncovered", "lenient 不降级 goal 覆盖")
        d = _base_v2_doc()
        d["goals"].append({"id": "G2", "text": "子目标", "parent": "G1"})
        d["goals"][0]["parent"] = "G2"
        expect(status(root, d), "goal-cycle", "v2 goal 成环")
        d = _base_v2_doc()
        d["goals"].append({"id": "G2", "text": "第二个根", "parent": None})
        expect(status(root, d), "goal-root", "v2 多个根")
        d = _base_v2_doc()
        d["goals"][0]["parent"] = "G9"
        expect(status(root, d), "unknown-goal-parent", "v2 未知 goal parent")
        d = _base_v2_doc()
        del d["goals"]
        expect(status(root, d), "goals-missing", "v2 缺 goals")
        d = _base_v2_doc()
        d["goal"] = {"id": "G1", "text": "混用 field"}
        expect(status(root, d), "goal-field", "v2 混用 goal 字段")
        d = _base_doc()
        d["goals"] = [{"id": "G1", "text": "混用 field"}]
        expect(status(root, d), "goals-field", "v1 混用 goals 字段")

        d = _base_v3_doc()
        r = status(root, d)
        ok(r["status"] == "aligned" and r["schema"] == SCHEMA_V3, "v3 声明清单 aligned")
        ok(r["counts"]["provenance"] == 1 and r["counts"]["provenance_verified"] == 0,
           "v3 preflight 只记 declared provenance")
        r = status(root, d, executed=["python -m pytest tests/test_a.py"])
        ok(r["status"] == "aligned" and r["counts"]["provenance_verified"] == 1,
           "v3 成功 run command 证明证据")
        ok(r["coverage"]["requirements_provenance_verified"] == 2,
           "v3 两条需求的证据都经实际命令验证")
        r = status(root, d, executed=["pytest -q"])
        expect(r, "evidence-not-executed", "v3 声明的 command 实际没跑")
        r = status(root, d, executed=["python -m pytest tests/test_a.py -q"])
        expect(r, "evidence-not-executed", "v3 command 只允许精确匹配")
        d = _base_v3_doc(); d["evidence"][0]["kind"] = "file"
        expect(status(root, d), "missing-provenance", "v3 must 不能只给静态文件证据")
        d = _base_v3_doc(); d["evidence"][0]["command"] = "python -m pytest"
        expect(status(root, d), "evidence-command-path", "v3 command 必须点名证据文件")
        d = _base_v3_doc(); d["evidence"][0]["command"] = ""
        expect(status(root, d), "evidence-command", "v3 run 证据缺 command")
        d = _base_v3_doc(); d["evidence"][0]["kind"] = "shell"
        expect(status(root, d), "evidence-kind", "v3 非法 evidence kind")
        d = _base_v3_doc(); d["evidence"][0]["receipt"] = "run.json"
        expect(status(root, d), "unknown-field", "v3 evidence 不接受未建模字段")
        d = _base_v3_doc()
        d["requirements"] = [{"id": "R1", "text": "只做可选", "priority": "may",
                              "parent": "G1", "artifacts": ["A1"], "evidence": ["E1"]}]
        d["evidence"][0]["kind"] = "file"
        r = status(root, d)
        ok(r["status"] == "aligned" and any(w["code"] == "optional-no-provenance"
                                             for w in r["warnings"]),
           "v3 may 静态证据只警告缺 provenance")
        d = _base_v3_doc(); d["goal"] = {"id": "G1", "text": "混用"}
        expect(status(root, d), "goal-field", "v3 混用 goal 字段")
        d = _base_v2_doc(); d["evidence"][0]["kind"] = "run"
        expect(status(root, d), "unknown-field", "v2 不接受 v3 evidence 字段")

        d = _base_doc(); del d["goal"]
        expect(status(root, d), "goal-missing", "缺 goal")
        d = _base_doc(); d["goal"]["text"] = ""
        expect(status(root, d), "goal-invalid", "空 goal text")
        d = _base_doc(); d["requirements"][1]["id"] = "R1"
        expect(status(root, d), "duplicate-id", "重复 id")
        d = _base_doc(); d["requirements"][0]["parent"] = "G9"
        expect(status(root, d), "unknown-parent", "未知 parent")
        d = _base_doc(); d["requirements"][0]["parent"] = "R2"; d["requirements"][1]["parent"] = "R1"
        expect(status(root, d), "parent-cycle", "parent 成环")
        d = _base_doc(); d["requirements"] = []
        expect(status(root, d), "no-requirements", "空需求")
        d = _base_doc(); d["requirements"][0]["artifacts"] = ["A9"]
        expect(status(root, d), "missing-artifact-ref", "悬空 artifact ref")
        d = _base_doc(); d["requirements"][0]["evidence"] = ["E9"]
        expect(status(root, d), "missing-evidence-ref", "悬空 evidence ref")
        d = _base_doc(); d["requirements"][0]["artifacts"] = []
        expect(status(root, d), "missing-artifact", "must 缺产物")
        d = _base_doc(); d["requirements"][0]["evidence"] = []
        expect(status(root, d), "missing-evidence", "must 缺证据")
        d = _base_doc(); d["requirements"][1]["evidence"] = []
        r = status(root, d, strict=True)
        expect(r, "missing-evidence", "strict 下 should 缺证据")
        r = status(root, d, strict=False)
        ok(r["status"] == "aligned" and any(w["code"] == "missing-evidence" for w in r["warnings"]),
           "lenient 下 should 缺证据只警告")
        d = _base_doc(); d["requirements"][0]["priority"] = "may"; d["requirements"][0]["artifacts"] = []
        r = status(root, d)
        ok(r["status"] == "aligned" and any(w["code"] == "optional-no-artifact" for w in r["warnings"]),
           "may 缺产物只警告")

        d = _base_doc(); d["artifacts"][0]["path"] = "src/missing.py"
        expect(status(root, d), "artifact-missing", "产物文件缺失")
        d = _base_doc(); d["evidence"][0]["path"] = "tests/missing.py"
        expect(status(root, d), "evidence-missing", "证据文件缺失")
        d = _base_doc(); d["artifacts"][0]["sha256"] = "0" * 64
        expect(status(root, d), "hash-mismatch", "哈希不符")
        good_sha = hashlib.sha256(open(os.path.join(root, "src/a.py"), "rb").read()).hexdigest()
        d = _base_doc(); d["artifacts"][0]["sha256"] = good_sha.upper()
        ok(status(root, d)["status"] == "aligned", "哈希大小写等价")
        d = _base_doc(); d["evidence"][0]["locator"] = "L1-L4"
        ok(status(root, d)["status"] == "aligned", "行号 locator 命中")
        d = _base_doc(); d["evidence"][0]["locator"] = "L99"
        expect(status(root, d), "locator-out-of-range", "行号越界")
        d = _base_doc(); d["evidence"][0]["locator"] = "text:not-here"
        expect(status(root, d), "locator-missing", "文本 locator 未命中")
        d = _base_doc(); d["evidence"][0]["locator"] = "## section"
        expect(status(root, d), "locator-invalid", "未知 locator 语法")

        d = _base_doc(); d["requirements"][0]["changes"] = ["src/other.py"]
        expect(status(root, d, changed=["misc/x.py"]), "unlinked-change", "变更未对齐")
        d = _base_doc(); d["requirements"][0]["changes"] = ["lib/**"]
        ok(status(root, d, changed=["lib/x.py"])["status"] == "aligned", "glob 对齐变更")
        d = _base_doc(); d["requirements"][0]["changes"] = []
        d["allow_unlinked"] = ["generated/**"]
        ok(status(root, d, changed=["generated/x.py"])["status"] == "aligned", "allow_unlinked")
        d = _base_doc(); d["non_goals"][0]["paths"] = ["src/**"]
        expect(status(root, d, changed=["src/a.py"]), "non-goal-change", "变更落进 non_goal")
        d = _base_doc(); d["requirements"][0]["changes"] = ["src/a.py"]
        r = status(root, d, changed=["src/a.py"], changed_known=True)
        ok(r["status"] == "aligned" and r["coverage"]["requirements_changes_realized"] == 1,
           "匹配的 declared change 才算已实现")
        d = _base_doc(); d["requirements"][0]["changes"] = ["src/old.py"]
        r = status(root, d, changed=["src/a.py"], changed_known=True)
        expect(r, "declared-change-missing", "声明的变更没有实际发生")
        d = _base_doc(); d["requirements"][0]["changes"] = ["src/old.py"]
        r = status(root, d, changed=["src/a.py"])
        ok(r["status"] == "aligned" and not any(f["code"] == "declared-change-missing"
                                                for f in r["failures"]),
           "preflight 的 --changed 是覆盖集，不强制声明变更全部兑现")
        d = _base_doc(); d["requirements"][0]["changes"] = ["src/a.py"]
        ok(status(root, d)["status"] == "aligned", "preflight 无实际变更集时只声明")
        expect(status(root, d, changed=[], changed_known=True),
               "declared-change-missing", "空实际变更集不是免检通行证")
        r = status(root, d, changed=[], changed_known=True)
        ok(r["counts"]["changed_known"] == 1 and r["counts"]["changed"] == 0,
           "changed_known 区分空集与未提供")
        d = _base_doc(); d["requirements"][0]["changes"] = ["src/**"]
        ok(status(root, d, changed=["src/a.py"], changed_known=True)["status"] == "aligned",
           "glob 覆盖实际变更")
        d = _base_doc(); d["requirements"][0]["changes"] = ["src/a.py", "src/old.py"]
        expect(status(root, d, changed=["src/a.py"], changed_known=True),
               "declared-change-missing", "一个声明命中不能掩盖另一个声明缺失")
        d = _base_doc(); d["requirements"][0]["changes"] = []
        d["requirements"][1]["changes"] = ["src/old.py"]
        expect(status(root, d, changed=[], changed_known=True), "declared-change-missing",
               "strict 下 should 的声明变更缺失也拒绝")
        d = _base_doc(); d["requirements"][0]["changes"] = []
        d["requirements"][1]["changes"] = ["src/old.py"]
        r = status(root, d, changed=[], changed_known=True, strict=False)
        ok(r["status"] == "aligned" and
           any(w["code"] == "declared-change-missing" for w in r["warnings"]),
           "lenient 下 should 声明变更缺失只警告")
        d = _base_doc()
        expect(status(root, d, changed=["../escape.py"]), "bad-change", "changed 逃逸")

        d = _base_doc(); d["requirements"][0]["contradicts"] = ["R2"]
        expect(status(root, d), "contradiction", "需求矛盾")
        d = _base_doc(); d["requirements"][0]["contradicts"] = ["R9"]
        expect(status(root, d), "unknown-contradiction", "矛盾对象不存在")
        d = _base_doc(); d["artifacts"][0]["path"] = "../escape.py"
        expect(status(root, d), "bad-path", ".. 逃逸")
        d = _base_doc(); d["artifacts"][0]["path"] = "C:/abs.py"
        expect(status(root, d), "bad-path", "绝对路径")
        d = _base_doc(); d["schema"] = "alignment/9"
        r = check(root, _write(root, "m1.json", json.dumps(d, ensure_ascii=False)))
        ok(r["status"] == "unknown" and r["exit"] == 3, "错误 schema -> unknown")
        _write(root, "bad.json", "{")
        r = check(root, os.path.join(root, "bad.json"))
        ok(r["status"] == "unknown" and r["exit"] == 3, "坏 JSON -> unknown")
        r = check(root, os.path.join(root, "none.json"))
        ok(r["status"] == "unknown" and r["exit"] == 3, "缺口清单 -> unknown")
        outside = _write(td, "outside.json", json.dumps(_base_doc(), ensure_ascii=False))
        r = check(root, outside)
        ok(r["status"] == "unknown" and any(f["code"] == "manifest-outside-root"
                                            for f in r["failures"]),
           "root 外的清单 -> unknown")
        d = _base_doc(); d["requirements"][0]["priority"] = "required"
        expect(status(root, d), "priority-invalid", "非法优先级")
        d = _base_doc(); d["requirements"][0]["typo"] = True
        expect(status(root, d), "unknown-field", "未知字段")
        d = _base_doc(); d["requirements"][0]["text"] = ""
        expect(status(root, d), "requirement-text", "空需求文本")
        d = _base_doc(); d["artifacts"][0]["sha256"] = "xyz"
        expect(status(root, d), "sha-invalid", "非法哈希格式")
        d = _base_doc(); d["requirements"][0]["changes"] = "src/a.py"
        expect(status(root, d), "changes-invalid", "changes 非数组")
        d = _base_doc(); d["non_goals"][0]["paths"] = []
        expect(status(root, d), "non-goal-paths", "non_goal 无路径")
        d = _base_doc(); d["non_goals"][0]["artifacts"] = ["A1"]
        expect(status(root, d), "non-goal-artifact", "requirement 引用 non_goal artifact")
        d = _base_doc(); d["non_goals"][0]["evidence"] = ["E1"]
        expect(status(root, d), "non-goal-evidence", "requirement 引用 non_goal evidence")
        d = _base_doc(); d["non_goals"][0]["artifacts"] = ["A9"]
        expect(status(root, d), "non-goal-artifacts-ref", "non_goal 引用未知 artifact")
        d = _base_doc(); d["non_goals"][0]["evidence"] = ["E9"]
        expect(status(root, d), "non-goal-evidence-ref", "non_goal 引用未知 evidence")
        d = _base_doc()
        d["artifacts"].append({"id": "A2", "path": "src/extra.py"})
        _write(root, "src/extra.py", "x = 1\n")
        d["non_goals"][0]["artifacts"] = ["A2"]
        r = status(root, d)
        ok(r["status"] == "aligned", "未被 requirement 引用的 non_goal artifact 不误报")
        _write(root, "vendor/a.py", "x = 1\n")
        d = _base_doc(); d["artifacts"][0]["path"] = "vendor/a.py"
        expect(status(root, d), "non-goal-artifact-path", "产物路径落进 non_goal")
        d = _base_doc(); d["requirements"][0]["changes"] = ["vendor/x.py"]
        expect(status(root, d), "non-goal-scope", "declared literal change 落进 non_goal")
        d = _base_doc(); d["requirements"][0]["changes"] = ["vendor/**"]
        expect(status(root, d), "non-goal-scope", "declared glob 与 non_goal 完全相同")
        d = _base_doc(); d["non_goals"][0]["paths"] = ["vendor/a.py"]
        d["requirements"][0]["changes"] = ["vendor/**"]
        expect(status(root, d), "non-goal-scope", "declared glob 覆盖 non_goal 字面路径")
        d = _base_doc(); d["allow_unlinked"] = ["vendor/**"]
        expect(status(root, d), "non-goal-scope", "allow_unlinked glob 与 non_goal 重叠")
        d = _base_doc(); d["allow_unlinked"] = ["vendor/x.py"]
        expect(status(root, d), "non-goal-scope", "allow_unlinked literal 落进 non_goal")

        scaffold = os.path.join(root, "scaffold.json")
        args = argparse.Namespace(root=root, manifest="scaffold.json", goal="对齐骨架",
                                  requirement=["需求一", "需求二"], force=False)
        ok(_scaffold(args) == 0 and os.path.isfile(scaffold), "scaffold 写出清单")
        sdoc = json.loads(open(scaffold, encoding="utf-8").read())
        ok(sdoc.get("schema") == SCHEMA_V2 and len(sdoc.get("goals", [])) == 1
           and len(sdoc.get("requirements", [])) == 2, "scaffold 形状 v2/goal/requirements")
        r = check(root, scaffold, changed=["src/a.py"])
        expect(r, "missing-evidence", "scaffold 未填证据仍拒绝")
        expect(r, "unlinked-change", "scaffold 未填 changes 仍拒绝")
        before = open(scaffold, encoding="utf-8").read()
        ok(_scaffold(args) == 2 and open(scaffold, encoding="utf-8").read() == before,
           "scaffold 不覆盖已有清单")
        args.force = True
        ok(_scaffold(args) == 0, "scaffold --force 覆盖")
        args = argparse.Namespace(root=root, manifest="../escape.json", goal="逃逸",
                                  requirement=["需求"], force=True)
        ok(_scaffold(args) == 2 and not os.path.exists(os.path.join(td, "escape.json")),
           "scaffold 拒绝 root 外路径")
        args = argparse.Namespace(root=root, manifest="empty.json", goal="没有需求",
                                  requirement=[], force=True)
        ok(_scaffold(args) == 2 and not os.path.exists(os.path.join(root, "empty.json")),
           "scaffold 没需求不落盘")

        r1 = status(root, _base_doc(), ["src/a.py"])
        r2 = status(root, _base_doc(), ["src/a.py"])
        ok(json.dumps(r1, sort_keys=True) == json.dumps(r2, sort_keys=True),
           "同输入输出确定")

    _say(f"alignment_gate self-test: {checks}/{checks}")
    return 0


def run_stress(api, cases):
    SCHEMA = api.SCHEMA
    _say = api._say
    _write = api._write
    json = api.json
    os = api.os
    random = api.random
    tempfile = api.tempfile
    validate = api.validate
    errors = 0
    aligned = 0
    rejected = 0
    rng = random.Random(20261124)
    with tempfile.TemporaryDirectory() as td:
        for i in range(cases):
            root = os.path.join(td, f"v{i}")
            os.makedirs(root)
            _write(root, "src/a.py", f"def f():\n    return {i}\n")
            _write(root, "tests/test_a.py", "def test_a():\n    assert True\n")
            d = {
                "schema": SCHEMA,
                "goal": {"id": "G1", "text": "压力用例"},
                "requirements": [],
                "artifacts": [{"id": "A1", "path": "src/a.py"}],
                "evidence": [{"id": "E1", "path": "tests/test_a.py"}],
                "non_goals": [{"id": "N1", "text": "不碰 vendor", "paths": ["vendor/**"]}],
            }
            for n in range(rng.randint(1, 4)):
                d["requirements"].append({
                    "id": f"R{n}", "text": f"需求 {n}", "priority": "must",
                    "parent": "G1", "artifacts": ["A1"], "evidence": ["E1"],
                    "changes": ["src/a.py"],
                })
            r = validate(root, d)
            if r["status"] == "aligned":
                aligned += 1
            else:
                errors += 1
                _say(f"stress valid case {i} unexpectedly {r['status']}: {r['failures']}")

            # mutation: guaranteed reject without touching the file set
            mut = json.loads(json.dumps(d))
            mode = rng.randrange(3)
            if mode == 0:
                mut["requirements"][0]["evidence"] = []
            elif mode == 1:
                mut["requirements"][0]["changes"] = ["unmapped.py"]
            else:
                mut["non_goals"][0]["paths"] = ["src/**"]
            changed = ["misc/x.py"] if mode == 1 else ["src/a.py"]
            r2 = validate(root, mut, changed)
            if r2["status"] == "unaligned":
                rejected += 1
            else:
                errors += 1
                _say(f"stress mutated case {i} unexpectedly {r2['status']}: {r2['failures']}")
    _say(f"alignment_gate stress: cases={cases * 2} valid_aligned={aligned} "
         f"mutated_rejected={rejected} errors={errors}")
    return 0 if errors == 0 else 1
