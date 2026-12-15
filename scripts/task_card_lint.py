#!/usr/bin/env python3
"""task-card-lint: machine gate for S / S+ task cards.

    python scripts/task_card_lint.py --root .
    python scripts/task_card_lint.py --root . --json
    python scripts/task_card_lint.py --selftest

The standard (docs/AGENT-TASK-STANDARD.md) is prose, but a task card must be
machine-checkable.  This tool only judges the *card*, not the work:

  * S cards: the four S gates must be present (oracle / property / budget /
    negative result), plus a non-empty acceptance section.
  * S+ cards: additionally require a `## 元数据` block, a
    `## 形式化 / 独立 oracle` block, concrete fields, and a concrete
    acceptance command block.  A prose "TODO" card is refused.
  * no vendor-name coupling in task cards: capability + role + receipt, not
    "give this to GPT/Claude".

Exit codes: 0 all cards pass; 1 at least one card fails; 2 bad invocation.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import tempfile
from pathlib import Path

HEADING_RX = re.compile(r"^#+\s*(.*?)\s*$")
FIELD_RX = re.compile(r"^\s*[-*]\s*([^:：]+)[:：]\s*(.*?)\s*$")
CODE_RX = re.compile(r"```[A-Za-z0-9_-]*\n(.*?)```", re.DOTALL)
VENDOR_RX = re.compile(
    r"\b(GPT|ChatGPT|Claude|OpenAI|Anthropic|Gemini|Copilot|Qwen|DeepSeek)\b",
    re.IGNORECASE,
)
TASK_ID_RX = re.compile(r"^[a-z0-9][a-z0-9-]{2,63}$")
ROLE_RX = re.compile(r"^[a-z][a-z0-9_-]{0,31}$")
SHA_RX = re.compile(r"^[0-9a-f]{7,40}$")

S_GATES = (
    ("独立 oracle", ("独立 oracle", "oracle", "官方引擎差分", "官方实现", "第二实现", "穷举", "SAT")),
    ("性质", ("性质", "不变量")),
    ("性能/预算", ("性能", "吞吐", "预算")),
    ("负结果", ("负结果", "负更新")),
)

S_PLUS_SECTIONS = (
    "元数据",
    "级别与当量",
    "起点",
    "必读",
    "目标",
    "非目标",
    "形式化 / 独立 oracle",
    "验收",
    "禁区",
    "失败模式与回退",
    "交付物",
    "自检清单",
)

S_PLUS_FIELDS = ("主定理", "覆盖域", "第二 oracle", "反例搜索", "复现缺口")
S_PLUS_META = ("task_id", "level", "role", "start_sha", "oracle", "formal_scope", "reproduction_gap")
PLACEHOLDER_RX = re.compile(r"<[^>\n]+>|\bTODO\b|\bTBD\b", re.IGNORECASE)


def normalize_heading(text: str) -> str:
    text = text.strip()
    text = re.sub(r"^\d+[.)]\s*", "", text)
    text = re.sub(r"（.*?）|\(.*?\)", "", text)
    return re.sub(r"\s+", " ", text).strip()


def sections(text: str) -> dict[str, list[str]]:
    out: dict[str, list[str]] = {}
    current = ""
    for line in text.splitlines():
        match = HEADING_RX.match(line)
        if match:
            current = normalize_heading(match.group(1))
            out.setdefault(current, [])
        else:
            out.setdefault(current, []).append(line)
    return out


def fields(lines: list[str]) -> dict[str, str]:
    out = {}
    for line in lines:
        match = FIELD_RX.match(line)
        if match:
            key = re.sub(r"\s+", " ", match.group(1).strip())
            out[key] = match.group(2).strip()
    return out


def is_task_name(name: str) -> bool:
    if "TEMPLATE" in name.upper():
        return False
    return name.endswith("-TASK.md") or (
        name.startswith("S-") and name.endswith(".md")
    )


def task_level(name: str, text: str) -> str:
    if name.startswith("S-PLUS-"):
        return "S+"
    if re.search(r"级别[^\n]*S\+", text) or re.search(r"^\s*level:\s*S\+", text, re.M):
        return "S+"
    return "S"


def lint_one(path: Path) -> list[str]:
    text = path.read_text(encoding="utf-8-sig")
    name = path.name
    level = task_level(name, text)
    problems: list[str] = []
    secs = sections(text)

    vendor = sorted({m.group(0) for m in VENDOR_RX.finditer(text)})
    if vendor:
        problems.append(f"任务卡绑定厂商/型号：{vendor}（只写能力、角色与验收）")

    if level == "S":
        for label, candidates in S_GATES:
            if not any(candidate in text for candidate in candidates):
                problems.append(f"S 级缺四门槛之一：{label}")
        if "验收" not in secs or not any(line.strip() for line in secs["验收"]):
            problems.append("S 级缺非空验收段")
        return problems

    # ---- S+ ----
    if not name.startswith("S-PLUS-"):
        problems.append("S+ 卡文件名必须是 S-PLUS-*.md")
    if not name.startswith("S-PLUS-") and re.search(r"^\s*level:\s*S\+", text, re.M):
        problems.append("S+ 级别与文件名不一致")

    for section in S_PLUS_SECTIONS:
        if section not in secs:
            problems.append(f"S+ 缺段：## {section}")

    meta = fields(secs.get("元数据", []))
    for key in S_PLUS_META:
        if not meta.get(key):
            problems.append(f"S+ 元数据缺字段：{key}")
    if meta.get("level") and meta["level"] != "S+":
        problems.append(f"S+ 元数据 level 必须是 S+，实际 {meta['level']!r}")
    if meta.get("task_id") and not TASK_ID_RX.match(meta["task_id"]):
        problems.append(f"S+ task_id 形状非法：{meta['task_id']!r}")
    if meta.get("role") and not ROLE_RX.match(meta["role"]):
        problems.append(f"S+ role 形状非法：{meta['role']!r}")
    if meta.get("start_sha") and not SHA_RX.match(meta["start_sha"]):
        problems.append(f"S+ start_sha 必须是 7–40 位十六进制：{meta['start_sha']!r}")
    for key in ("oracle", "formal_scope", "reproduction_gap"):
        if PLACEHOLDER_RX.search(meta.get(key, "")):
            problems.append(f"S+ 元数据 {key} 仍是占位符：{meta.get(key)!r}")

    formal = fields(secs.get("形式化 / 独立 oracle", []))
    for key in S_PLUS_FIELDS:
        value = formal.get(key, "")
        if not value:
            problems.append(f"S+ 形式化段缺字段：{key}")
        elif PLACEHOLDER_RX.search(value):
            problems.append(f"S+ 形式化段 {key} 仍是占位符：{value!r}")

    acceptance = "\n".join(secs.get("验收", []))
    if "期望" not in acceptance:
        problems.append("S+ 验收段缺「期望」")
    blocks = CODE_RX.findall(acceptance)
    if not blocks:
        problems.append("S+ 验收段缺可复制命令块")
    else:
        commands = [
            line.strip()
            for line in blocks[0].splitlines()
            if line.strip() and not line.strip().startswith("#")
        ]
        if not commands:
            problems.append("S+ 验收命令块为空")
        if any(PLACEHOLDER_RX.search(command) for command in commands):
            problems.append("S+ 验收命令仍含 <...> / TODO / TBD 占位符")

    if not formal.get("覆盖域"):
        problems.append("S+ 缺覆盖域；4 位穷举不能冒充 32 位一般结论")
    return problems


def lint(root: Path) -> dict:
    problems = []
    checked = 0
    files = []
    for directory in (root / "docs/AGENT-TASKS", root / "docs/specs"):
        if not directory.exists():
            continue
        for path in sorted(directory.iterdir()):
            if not path.is_file() or not is_task_name(path.name):
                continue
            checked += 1
            level = task_level(path.name, path.read_text(encoding="utf-8-sig"))
            errors = lint_one(path)
            files.append({"path": str(path.relative_to(root)), "level": level, "ok": not errors})
            for error in errors:
                problems.append({"path": str(path.relative_to(root)), "level": level, "error": error})
    if checked == 0:
        problems.append({"path": ".", "level": "-", "error": "没有找到任何任务卡"})
    return {"ok": not problems, "checked": checked, "files": files, "problems": problems}


def write_demo(root: Path, name: str, body: str) -> Path:
    path = root / "docs/AGENT-TASKS" / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(body, encoding="utf-8")
    return path


def self_test() -> int:
    with tempfile.TemporaryDirectory() as tmp:
        root = Path(tmp)
        valid = """# 任务：demo
## 元数据
- task_id: demo-task
- level: S+
- role: theory
- start_sha: 5b258ee1
- oracle: lean
- formal_scope: w=8 到 32 的参数化
- reproduction_gap: Rust 不复现，Lean-only

## 级别与当量
S+；1 天

## 起点
repo / branch / sha

## 必读
- docs/AGENT-TASK-STANDARD.md

## 目标
G1：证明定理。

## 非目标
不做实现。

## 形式化 / 独立 oracle
- 主定理: `demo_sound`
- 覆盖域: 所有合法 32-trit word
- 第二 oracle: SAT 有界搜索 w=8
- 反例搜索: 随机 10k + 有界穷举
- 复现缺口: Rust/WGSL 不复现，Lean-only

## 验收
```bash
cd lean && lake build > /tmp/lake.log
```
期望：rc 0，无 sorry。

## 禁区
不推 main。

## 失败模式与回退
负结果入册。

## 交付物
Lean 模块 + AxiomAudit。

## 自检清单
- [ ] 门禁已跑
"""
        write_demo(root, "S-PLUS-DEMO.md", valid)
        report = lint(root)
        if not report["ok"]:
            print(json.dumps(report, ensure_ascii=False, indent=2))
            return 1

        bad = valid.replace("- role: theory", "- role: Theory!").replace(
            "- 主定理: `demo_sound`", "- 主定理: TODO"
        )
        write_demo(root, "S-PLUS-BAD.md", bad)
        report = lint(root)
        if report["ok"]:
            print("  FAIL 坏卡竟然通过")
            return 1
        # 断言"点名了哪几处"，不是只断言"没过"：单点改坏时，别的检查会把 ok 继续压住，
        # 只断言 ok 的夹具等于给变异留了掩体（cert 门那轮就是这么 SURVIVED 的）。
        why = " / ".join(item["error"] for item in report["problems"])
        for needle in ("role 形状非法", "主定理"):
            if needle not in why:
                print(f"  FAIL 坏卡没有点名「{needle}」：{why}")
                return 1

        (root / "docs/AGENT-TASKS/S-PLUS-BAD.md").unlink()
        report = lint(root)
        if not report["ok"]:
            print("  FAIL 删掉坏卡后好卡被误拒")
            return 1

        (root / "docs/AGENT-TASKS/S-BAD.md").write_text(
            "# 任务：bad\n\n## 验收\n```bash\ntrue\n```\n", encoding="utf-8"
        )
        report = lint(root)
        if report["ok"] or not any(
            item["path"].endswith("S-BAD.md") for item in report["problems"]
        ):
            print("  FAIL 坏 S 卡竟然通过或没被点名")
            return 1
    print("self-test: OK")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", default=".")
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--selftest", "--self-test", dest="selftest", action="store_true")
    args = parser.parse_args()
    if args.selftest:
        return self_test()
    root = Path(args.root).resolve()
    report = lint(root)
    if args.json:
        print(json.dumps(report, ensure_ascii=False, indent=2))
    else:
        print(
            f"task-card-lint: checked={report['checked']} ok={report['ok']} "
            f"problems={len(report['problems'])}"
        )
        for item in report["problems"]:
            print(f"  {item['path']} [{item['level']}]: {item['error']}")
    return 0 if report["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
