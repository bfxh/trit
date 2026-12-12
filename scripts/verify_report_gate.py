#!/usr/bin/env python3
"""verify 报告门禁：只读 `scripts/verify.py --report` 写出的 schema v1 报告，判红绿。

用法：
    python scripts/verify_report_gate.py verify.json
    python scripts/verify_report_gate.py verify.json --strict
    python scripts/verify_report_gate.py --self-test

判定：
- `schema != 1`、`engines` 为空、`name` 重名 / 缺字段 ⇒ 红；
- 任一项 `status=fail` ⇒ 红；
- `required=true` 的项不是 `pass`（含 `skip`）⇒ 红——没跑不算绿；
- `status=skip` 必须带理由，且 `name` 与理由前缀落在 `.github/verify-skip-allow.txt`；
  这个名单只对 `required=false` 的引擎有意义；
- `--strict`：任何 `skip` 都红（发布前 / 本地全量用）。

门禁不重跑引擎，只判报告；报告由 CI 生成并作为 artifact 上传。
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_ALLOW = ROOT / ".github" / "verify-skip-allow.txt"
STATUSES = {"pass", "skip", "fail"}

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")


def read_allow(path: Path) -> list[tuple[str, str]]:
    """读 `name|理由前缀` 行；注释与空行跳过。格式不对直接报错，不静默忽略。"""
    if not path.is_file():
        return []
    entries: list[tuple[str, str]] = []
    for number, raw in enumerate(path.read_text(encoding="utf-8").splitlines(), start=1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if "|" not in line:
            raise ValueError(f"{path.name}:{number} 不是 `name|理由前缀`：{raw!r}")
        name, prefix = (part.strip() for part in line.split("|", 1))
        if not name or not prefix:
            raise ValueError(f"{path.name}:{number} 的名字或理由为空：{raw!r}")
        entries.append((name, prefix))
    return entries


def counts(report: dict) -> dict[str, int]:
    out = {"pass": 0, "skip": 0, "fail": 0}
    engines = report.get("engines", []) if isinstance(report, dict) else []
    for item in engines:
        if isinstance(item, dict) and item.get("status") in STATUSES:
            out[item["status"]] += 1
    return out


def validate(report: dict, allow: list[tuple[str, str]], strict: bool) -> list[str]:
    problems: list[str] = []
    if not isinstance(report, dict):
        return ["报告不是 JSON 对象"]
    if report.get("schema") != 1:
        problems.append(f"schema 不是 1：{report.get('schema')!r}（旧扁平报告不再认）")
    engines = report.get("engines")
    if not isinstance(engines, list) or not engines:
        problems.append("engines 缺失或为空：没有引擎就没有复核")
        return problems

    names: set[str] = set()
    for item in engines:
        if not isinstance(item, dict):
            problems.append(f"engines 里有非对象：{item!r}")
            continue
        name = item.get("name")
        if not isinstance(name, str) or not name:
            problems.append(f"引擎缺 name：{item!r}")
            continue
        if name in names:
            problems.append(f"引擎重名：{name}")
            continue
        names.add(name)
        if not isinstance(item.get("kind"), str) or not item.get("kind"):
            problems.append(f"{name}：缺 kind")
        if not isinstance(item.get("required"), bool):
            problems.append(f"{name}：required 不是布尔")
        status = item.get("status")
        if status not in STATUSES:
            problems.append(f"{name}：status 不是 pass/skip/fail：{status!r}")
            continue
        if not isinstance(item.get("seconds"), (int, float)) or item["seconds"] < 0:
            problems.append(f"{name}：seconds 不是非负数")
        if status == "fail":
            problems.append(f"失败项：{name}")
        if item.get("required") and status != "pass":
            problems.append(f"required 未通过：{name}（{status}）")
        if status == "skip":
            reason = item.get("reason")
            if not isinstance(reason, str) or not reason.strip():
                problems.append(f"{name}：skip 没有理由")
            elif not any(name == allowed and reason.startswith(prefix) for allowed, prefix in allow):
                problems.append(f"skip 未登记：{name}")
            if strict:
                problems.append(f"strict：{name} 被跳过")
    return problems


def sample(engines: list[dict], ok: bool = True) -> dict:
    return {"schema": 1, "ok": ok, "engines": engines}


def item(
    name: str,
    status: str,
    required: bool = True,
    reason: str = "",
    kind: str = "verus",
) -> dict:
    data = {"name": name, "kind": kind, "required": required, "status": status, "seconds": 1.0}
    if reason:
        data["reason"] = reason
    return data


def self_test() -> int:
    checks: list[tuple[str, bool]] = []

    def check(label: str, cond: bool) -> None:
        checks.append((label, cond))

    allow = [("kani.local", "kani 未安装")]
    check("全过", validate(sample([item("verus.sync", "pass")]), allow, False) == [])
    check(
        "fail 判红",
        any("失败项" in p for p in validate(sample([item("verus.sync", "fail")]), allow, False)),
    )
    check(
        "required skip 判红",
        any(
            "required 未通过" in p
            for p in validate(sample([item("kani.local", "skip", True, "kani 未安装")]), allow, False)
        ),
    )
    check(
        "可选 skip 登记后放行",
        validate(sample([item("kani.local", "skip", False, "kani 未安装")]), allow, False) == [],
    )
    check(
        "可选 skip 未登记判红",
        any(
            "skip 未登记" in p
            for p in validate(sample([item("kani.other", "skip", False, "kani 未安装")]), allow, False)
        ),
    )
    check(
        "skip 无理由判红",
        any(
            "没有理由" in p
            for p in validate(sample([item("kani.local", "skip", False)]), allow, False)
        ),
    )
    blank = {
        "name": "kani.local",
        "kind": "kani",
        "required": False,
        "status": "skip",
        "seconds": 0.0,
        "reason": "",
    }
    check(
        "skip 空字符串理由判红",
        any("没有理由" in p for p in validate(sample([blank]), allow, False)),
    )
    check(
        "旧扁平报告判红",
        any("schema 不是 1" in p for p in validate({"engine": "verus", "ok": True}, allow, False)),
    )
    check(
        "重名判红",
        any(
            "重名" in p
            for p in validate(
                sample([item("verus.sync", "pass"), item("verus.sync", "pass")]), allow, False
            )
        ),
    )
    check("空 engines 判红", any("engines" in p for p in validate(sample([]), allow, False)))
    check(
        "strict 连可选 skip 也判红",
        any(
            "strict" in p
            for p in validate(sample([item("kani.local", "skip", False, "kani 未安装")]), allow, True)
        ),
    )

    bad = [label for label, ok in checks if not ok]
    for label in bad:
        print(f"FAIL {label}")
    if bad:
        return 1
    print(f"verify 报告门：{len(checks)} 条自测通过")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description="verify 报告门禁（schema v1）")
    parser.add_argument("report", nargs="?", help="verify.py --report 写出的 JSON")
    parser.add_argument("--allow", default=str(DEFAULT_ALLOW), help="skip 名单路径")
    parser.add_argument("--strict", action="store_true", help="任何 skip 都判红")
    parser.add_argument("--self-test", action="store_true", help="只跑门禁自身的夹具")
    args = parser.parse_args()

    if args.self_test:
        return self_test()
    if not args.report:
        parser.error("需要一份报告路径（或 --self-test）")

    path = Path(args.report)
    try:
        report = json.loads(path.read_text(encoding="utf-8"))
    except OSError as err:
        sys.stderr.write(f"verify 报告门：读不到 {path}：{err}\n")
        return 1
    except json.JSONDecodeError as err:
        sys.stderr.write(f"verify 报告门：{path} 不是合法 JSON：{err}\n")
        return 1

    try:
        allow = read_allow(Path(args.allow))
    except ValueError as err:
        sys.stderr.write(f"verify 报告门：{err}\n")
        return 1

    problems = validate(report, allow, args.strict)
    engines = report.get("engines", []) if isinstance(report, dict) else []
    tally = counts(report) if isinstance(report, dict) else {"pass": 0, "skip": 0, "fail": 0}
    print(
        f"verify 报告：{len(engines)} 项，"
        f"pass {tally['pass']} / skip {tally['skip']} / fail {tally['fail']}"
    )
    if problems:
        for problem in problems:
            print(f"- {problem}")
        sys.stderr.write(f"verify 报告门：红（{len(problems)} 条问题）\n")
        return 1
    print("verify 报告门：绿")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
