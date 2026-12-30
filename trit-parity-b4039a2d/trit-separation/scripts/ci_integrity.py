#!/usr/bin/env python3
"""CI 完整性门：让"分支保护 / workflow / 必需检查"三者对不上时判红。

为什么需要它（真实混乱场景）：
  - 保护规则里写了一个**拼错**的检查名 ⇒ 该 context 永不到来 ⇒ 所有 PR 永久卡死；
  - 某个 job 的 workflow 只在 push 触发 ⇒ 设成必需后 PR 永远等不到它；
  - 改了 workflow 的 job 名但没同步保护规则 ⇒ 旧名成为幽灵必需项；
  - 必需检查所在 workflow 不在 merge_group 触发（或 job 的 if 只认 pull_request）
    ⇒ 进 merge queue 后永远等不到它；
  - 反过来：PR 上跑门禁脚本（scripts/ 或 tools/ 下的 .py/.sh）的 job 没进必需列表
    ⇒ 检查是绿的，但没人拿它当门槛；要么进 required-checks.txt，要么在
    .github/unrequired-gates.txt 写清为什么不能设成必需（带理由，条目死了也判红）。

用法：
  python scripts/ci_integrity.py                # 本地：workflows ↔ .github/required-checks.txt
  python scripts/ci_integrity.py --remote       # 再核对 GitHub 上真实的 required_status_checks
  python scripts/ci_integrity.py --self-test
"""

from __future__ import annotations

import json
import pathlib
import re
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
WORKFLOWS = pathlib.Path(".github/workflows")
REQUIRED_FILE = pathlib.Path(".github/required-checks.txt")
UNREQUIRED_FILE = pathlib.Path(".github/unrequired-gates.txt")
# 一行里点到 scripts/ 或 tools/ 下的门禁脚本（python / bash）就算这个 job 跑了门禁。
GATE_CALL = re.compile(r"(?:scripts|tools)/[A-Za-z0-9_./-]+\.(?:py|sh)\b")

JOB_ID = re.compile(r"^  ([A-Za-z0-9_-]+):\s*$")
JOB_NAME = re.compile(r"^    name:\s*(.+?)\s*$")
JOB_IF = re.compile(r"^    if:\s*(.+?)\s*$")
ON_PULL = re.compile(r"^\s{2,}pull_request(-[a-z_]+)?:\s*$|^\s{2}pull_request:\s*$")
USES_LINE = re.compile(r"^\s*(?:-\s*)?uses:\s*([^\s#]+)(?:\s*#\s*(.+?))?\s*$", re.MULTILINE)
HEX_REF = re.compile(r"^[0-9a-fA-F]{7,}$")
PIN_LEN = 40
ON_KEY = re.compile(r"^['\"]?on['\"]?:\s*(.*)$")
EVENT_KEY = re.compile(r"^([A-Za-z_][A-Za-z0-9_-]*)\s*:(?:\s|$)")


def trigger_events(text: str) -> set[str]:
    """只读顶层 `on:` 块里的触发事件：2 格缩进的直接子键 / 流式 `[a, b]` / 单值。

    为什么不用一条正则：`on:[^#]*?merge_group` 会扫到 `on:` 之后、文件里任意位置的
    那个词（某个 step 里 `echo merge_group` 都算）；`^\\s{2}merge_group` 又不看父键，
    `env:\\n  merge_group:` 也算 —— 两种都能让「不在 merge_group 触发」的判红静默放行。
    """
    lines = text.splitlines()
    events: set[str] = set()
    for index, line in enumerate(lines):
        head = ON_KEY.match(line)
        if not head:
            continue
        rest = head.group(1).split("#", 1)[0].strip()
        if rest:
            if rest.startswith("[") and rest.endswith("]"):
                for part in rest[1:-1].split(","):
                    name = part.strip().strip("'\"")
                    if name:
                        events.add(name)
            else:
                events.add(rest.strip("'\""))
            return events
        for raw in lines[index + 1:]:
            if not raw.strip() or raw.lstrip().startswith("#"):
                continue
            if not raw.startswith(" "):
                break  # 回到顶层键 ⇒ on 块结束
            indent = len(raw) - len(raw.lstrip(" "))
            if indent != 2:
                continue  # 事件自己的配置（branches / paths …）不是触发事件
            stripped = raw.strip()
            if stripped.startswith("- "):
                item = stripped[2:].strip().strip("'\"")
                match = EVENT_KEY.match(item)
                events.add(match.group(1) if match else item)
                continue
            match = EVENT_KEY.match(stripped)
            if match:
                events.add(match.group(1))
        return events
    return events


def parse_workflows(root: pathlib.Path) -> list[dict]:
    """不依赖 YAML 库：按缩进抠出 job 名、是否带 if、workflow 是否在 PR 上触发。"""
    jobs: list[dict] = []
    for path in sorted((root / WORKFLOWS).glob("*.yml")) + sorted((root / WORKFLOWS).glob("*.yaml")):
        text = path.read_text(encoding="utf-8")
        in_jobs = False
        current: dict | None = None
        for line in text.splitlines():
            if re.match(r"^jobs:\s*$", line):
                in_jobs = True
                continue
            if in_jobs and re.match(r"^[a-z]", line):
                in_jobs = False
            if not in_jobs:
                continue
            job_id = JOB_ID.match(line)
            if job_id:
                current = {"workflow": path.name, "id": job_id.group(1), "name": "", "if": "",
                           "on_pr": False, "on_merge_group": False, "has_matrix": False,
                           "runs_gate": False}
                jobs.append(current)
                continue
            if current is None:
                continue
            if GATE_CALL.search(line):
                current["runs_gate"] = True
            name = JOB_NAME.match(line)
            if name:
                current["name"] = name.group(1).strip("'\"")
            guard = JOB_IF.match(line)
            if guard:
                current["if"] = guard.group(1).strip()
            if re.match(r"^\s+matrix:\s*$", line):
                current["has_matrix"] = True
        events = trigger_events(text)
        for job in jobs:
            if job["workflow"] == path.name:
                job["on_pr"] = "pull_request" in events
                job["on_merge_group"] = "merge_group" in events
    return jobs


MATRIX_TOKEN = re.compile(r"\$\{\{\s*matrix\.\w+\s*\}\}")


def name_pattern(template: str) -> re.Pattern[str]:
    """矩阵 job 的名字是模板（`fmt + clippy + test (${{ matrix.os }})`），把矩阵占位当通配。"""
    parts = MATRIX_TOKEN.split(template)
    return re.compile(".*".join(re.escape(part) for part in parts))


def matches_context(job: dict, context: str) -> bool:
    name = job["name"] or job["id"]
    if name_pattern(name).fullmatch(context):
        return True
    # GitHub 会把矩阵值拼在名字后面：`fmt + clippy + test` + ` (ubuntu-latest)`
    if job.get("has_matrix") and context.startswith(name + " (") and context.endswith(")"):
        return True
    return False


def runs_on_pr(job: dict) -> bool:
    """这个 job 在 PR 事件上是否真会跑：workflow 带 PR 触发，且 if 没把 PR 排除掉。"""
    if not job["on_pr"]:
        return False
    cond = job["if"]
    if not cond:
        return True
    negated = re.search(r"!=\s*['\"]pull_request['\"]", cond) is not None
    return "pull_request" in cond and not negated


def load_unrequired(root: pathlib.Path) -> tuple[list[tuple[str, str, str]], list[str]]:
    """`.github/unrequired-gates.txt`：跑了门禁脚本但没设成必需检查的 job，每行写清理由。

    语法 `<workflow 文件名> <job id> <理由≥4字>`；文件不存在 = 没有例外（不是豁免通道）。
    """
    path = root / UNREQUIRED_FILE
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return [], []
    rows: list[tuple[str, str, str]] = []
    problems: list[str] = []
    for lineno, line in enumerate(text.splitlines(), 1):
        row = line.strip()
        if not row or row.startswith("#"):
            continue
        parts = row.split(None, 2)
        if len(parts) < 3 or len(parts[2].strip()) < 4:
            problems.append(f"unrequired-gate-bad-line={lineno}: {row}"
                            "（要 `<workflow 文件名> <job id> <理由≥4字>`）")
            continue
        rows.append((parts[0], parts[1], parts[2].strip()))
    return rows, problems


def validate(jobs: list[dict], required: list[str], remote: list[str] | None = None,
             unrequired: list[tuple[str, str, str]] | None = None) -> list[str]:
    problems: list[str] = []
    for context in required:
        matches = [job for job in jobs if matches_context(job, context)]
        if not matches:
            problems.append(f"必需检查在 workflow 里找不到同名 job：{context}（拼错或 job 改名了）")
            continue
        if len(matches) > 1:
            problems.append(f"必需检查名不唯一：{context} 出现在 {[m['workflow'] for m in matches]}")
        for job in matches:
            if not job["on_pr"]:
                problems.append(f"{context} 所在 workflow（{job['workflow']}）不在 pull_request 上触发 ⇒ PR 永远等不到")
            cond = job["if"]
            negated = re.search(r"!=\s*['\"]pull_request['\"]", cond) is not None
            if cond and ("pull_request" not in cond or negated):
                problems.append(f"{context} 的 if 条件不覆盖 pull_request（{cond}）⇒ 某些 PR 会等不到它")
            if not job["on_merge_group"]:
                problems.append(f"{context} 所在 workflow（{job['workflow']}）不在 merge_group 上触发 ⇒ merge queue 永远等不到")
            mg_negated = re.search(r"!=\s*['\"]merge_group['\"]", cond) is not None
            if cond and ("merge_group" not in cond or mg_negated):
                problems.append(f"{context} 的 if 条件不覆盖 merge_group（{cond}）⇒ merge queue 会永远等不到它")

    # 反向：PR 上跑门禁脚本的 job 必须被必需清单认领，或在 unrequired 表里写明理由。
    exempt = {(wf, jid) for wf, jid, _reason in (unrequired or [])}
    for job in jobs:
        if not job.get("runs_gate") or not runs_on_pr(job):
            continue
        if any(matches_context(job, context) for context in required):
            continue
        if (job["workflow"], job["id"]) in exempt:
            continue
        problems.append(
            f"gate-job-unrequired={job['workflow']}::{job['id']}「{job['name'] or job['id']}」"
            "在 PR 上跑门禁脚本，却没进必需清单 ⇒ 它红了不挡合并；"
            f"加进 {REQUIRED_FILE.as_posix()}，或在 {UNREQUIRED_FILE.as_posix()} 写明理由"
        )
    for wf, jid, _reason in (unrequired or []):
        found = [j for j in jobs if j["workflow"] == wf and j["id"] == jid]
        if not found:
            problems.append(f"unrequired-gate-stale={wf}::{jid}（没有这个 job ⇒ 删掉这行）")
        elif not found[0].get("runs_gate"):
            problems.append(f"unrequired-gate-stale={wf}::{jid}（这个 job 不再跑门禁脚本 ⇒ 删掉这行）")
        elif any(matches_context(found[0], context) for context in required):
            problems.append(f"unrequired-gate-stale={wf}::{jid}（已经是必需检查 ⇒ 删掉这行）")

    if remote is not None:
        missing_remote = sorted(set(required) - set(remote))
        extra_remote = sorted(set(remote) - set(required))
        if missing_remote:
            problems.append(f"本地清单有、GitHub 上没设：{missing_remote}")
        if extra_remote:
            problems.append(f"GitHub 上设了、本地清单没有：{extra_remote}")
    return problems


def pin_violations(root: pathlib.Path) -> list[str]:
    """`uses:` 必须固定到 40 位 commit SHA，且同一 action 的同一版本标签必须同一个 ref。

    为什么加这一层（2026-11-15 真实事故）：新增 docs-gates job 时把 `actions/checkout` 的 pin
    抄成 39 位（`d5a048` 掉了 `d`），本机 YAML 能解析、本门另外三条判据也查不出，只有 runner 在
    `Set up job` 里报 "Unable to resolve action" —— 整条门禁一次都没跑。

    为什么不允许 `@v4` / `@nightly` 这类可移动 ref：上游 tag/branch 指向的代码一变，
    下一次 PR 在拿仓库 token 的 runner 上跑的就是新代码；只有 40 位 commit SHA 才把
    “这次审过的是哪份 action 代码”钉死。本地 `./` action 与 `docker://` 不在本检查内。

    为什么按「注释标签」比一致而不是按 action 比：`dtolnay/rust-toolchain` 的 ref 是**工具链版本的
    commit**（`# stable` / `# 1.88` / `# nightly` 各不相同是设计，不是漂移）；按 action 强行一致会误伤。
    而 `# v5`、`# v2` 这类标签天然就是「同一版本」的声明，同一标签给两种 pin 一定有一处抄错。
    """
    problems: list[str] = []
    seen: dict[tuple[str, str], tuple[str, str]] = {}
    for path in sorted((root / WORKFLOWS).glob("*.yml")) + sorted((root / WORKFLOWS).glob("*.yaml")):
        for m in USES_LINE.finditer(path.read_text(encoding="utf-8")):
            ref, label = m.group(1), (m.group(2) or "").strip()
            if ref.startswith(("./", "docker://")):
                continue
            action, _, version = ref.partition("@")
            if not version:
                problems.append(f"{path.name} 的 `uses: {ref}` 没写 @版本 —— tag 会漂，CI 无声变样")
                continue
            if not re.fullmatch(r"[0-9a-fA-F]{40}", version):
                if HEX_REF.match(version):
                    problems.append(
                        f"{path.name} 的 `uses: {ref}`：看着像 commit SHA，但长度是 {len(version)} 位"
                        f"（要求 {PIN_LEN} 位；runner 会报 Unable to resolve action）"
                    )
                else:
                    problems.append(
                        f"{path.name} 的 `uses: {ref}` 没固定到 {PIN_LEN} 位 commit SHA"
                        " —— tag/branch 可被上游移动，CI 供应链会漂移"
                    )
                continue
            if not label:
                continue
            previous = seen.get((action, label))
            if previous is None:
                seen[(action, label)] = (ref, path.name)
            elif previous[0] != ref:
                problems.append(
                    f"{action} 的 `# {label}` 有两种 pin：{path.name} 用 `{version}`，"
                    f"{previous[1]} 用 `{previous[0].partition('@')[2]}` —— 同一标签必须同一个 ref"
                )
    return problems


def job_blocks(text: str) -> dict[str, str]:
    """按 `jobs:` 下 2 空格缩进的 job id 切块，保留每个 job 的完整原文给发布供应链检查用。"""
    blocks: dict[str, str] = {}
    in_jobs = False
    current: str | None = None
    buf: list[str] = []
    for line in text.splitlines():
        if re.match(r"^jobs:\s*$", line):
            in_jobs = True
            current = None
            buf = []
            continue
        if in_jobs and re.match(r"^[A-Za-z\"']", line):
            in_jobs = False
        if not in_jobs:
            continue
        m = re.match(r"^  ([A-Za-z0-9_-]+):\s*$", line)
        if m:
            if current is not None:
                blocks[current] = "\n".join(buf)
            current = m.group(1)
            buf = []
            continue
        if current is not None:
            buf.append(line)
    if current is not None:
        blocks[current] = "\n".join(buf)
    return blocks


RELEASE_PROOF_WORKFLOWS = ("./.github/workflows/verus.yml", "./.github/workflows/lean.yml")


def release_gate_violations(root: pathlib.Path) -> list[str]:
    """发布 tag 必须和 PR 共用 verus/lean 证明门：release 的 needs 链要覆盖两者。

    只检查文件里存在 uses 不够：proof job 若没被 `release` 经 `needs` 链依赖，
    它红了也不会挡住 `publish`；而调用的 workflow 若没有 workflow_call，
    tag 下的发布 job 会在运行时直接报错而不是成为门槛。
    """
    problems: list[str] = []
    release = root / WORKFLOWS / "release.yml"
    if not release.is_file():
        return ["release-gate-missing: .github/workflows/release.yml 不存在"]
    text = release.read_text(encoding="utf-8")
    jobs: dict[str, dict[str, object]] = {}
    in_jobs = False
    current: str | None = None
    needs_key = False
    for line in text.splitlines():
        if re.match(r"^jobs:\s*$", line):
            in_jobs = True
            current = None
            needs_key = False
            continue
        if in_jobs and re.match(r"^[A-Za-z\"]", line):
            in_jobs = False
        if not in_jobs:
            continue
        job_id = JOB_ID.match(line)
        if job_id:
            current = job_id.group(1)
            jobs[current] = {"uses": "", "needs": []}
            needs_key = False
            continue
        if current is None:
            continue
        if needs_key:
            item = re.match(r"^\s{6}-\s*([A-Za-z0-9_-]+)\s*$", line)
            if item:
                jobs[current]["needs"].append(item.group(1))  # type: ignore[union-attr]
                continue
            if line.strip() and not line.lstrip().startswith("#"):
                needs_key = False
        uses = re.match(r"^    uses:\s*(\S+)\s*$", line)
        if uses:
            jobs[current]["uses"] = uses.group(1)
            continue
        needs = re.match(r"^    needs:\s*(.+?)\s*$", line)
        if needs:
            raw = needs.group(1).strip()
            if raw.startswith("[") and raw.endswith("]"):
                jobs[current]["needs"] = [  # type: ignore[assignment]
                    item.strip().strip("'\"") for item in raw[1:-1].split(",") if item.strip()
                ]
            else:
                jobs[current]["needs"] = [raw.strip("'\"")]  # type: ignore[assignment]
            continue
        if re.match(r"^    needs:\s*$", line):
            needs_key = True

    reachable: set[str] = set()
    stack = list(jobs.get("release", {}).get("needs", []))  # type: ignore[arg-type]
    while stack:
        dep = stack.pop()
        if dep in reachable:
            continue
        reachable.add(dep)
        stack.extend(jobs.get(dep, {}).get("needs", []))  # type: ignore[arg-type]

    for workflow in RELEASE_PROOF_WORKFLOWS:
        source = root / workflow[2:]
        if not source.is_file():
            problems.append(f"release-gate-missing-file: {workflow} 不存在")
        elif "workflow_call" not in trigger_events(source.read_text(encoding="utf-8")):
            problems.append(
                f"release-gate-not-reusable: {workflow} 缺 workflow_call 触发 ⇒ release 无法复用"
            )
        proof_ids = [jid for jid, job in jobs.items() if job["uses"] == workflow]
        if not proof_ids:
            problems.append(
                f"release-gate-missing-proof-call: release.yml 没有通过 uses 调用 {workflow}"
            )
            continue
        for proof_id in proof_ids:
            if proof_id not in reachable:
                problems.append(
                    f"release-gate-unreachable: {workflow} 的 job `{proof_id}` 未被 release 的 needs 链覆盖"
                )

    # 发布产物的供应链证据：构建归档与最终 SHA256SUMS 必须有 GitHub OIDC
    # provenance，且对应 job 必须拿到 id-token / attestations 权限。
    blocks = job_blocks(text)
    provenance = "actions/attest-build-provenance@"
    for job_id, subject in (("build", "dist/${{ matrix.archive }}"), ("assemble", "dist/SHA256SUMS")):
        block = blocks.get(job_id)
        if block is None:
            continue
        if provenance not in block or subject not in block:
            problems.append(
                f"release-gate-provenance-missing: release.yml 的 `{job_id}` 作业没有对 {subject} 生成 provenance"
            )
        for perm in ("id-token: write", "attestations: write"):
            if perm not in block:
                problems.append(
                    f"release-gate-provenance-permissions: release.yml 的 `{job_id}` 作业缺 `{perm}`"
                )
    assemble = blocks.get("assemble")
    if assemble is not None and "refs/tags" in assemble:
        problems.append(
            "release-gate-provenance-tag-only: release.yml 的 `assemble` 作业不能只在 tag 上跑"
            "（否则 workflow_dispatch 演练测不到 SHA256SUMS provenance）"
        )
    release_needs = jobs.get("release", {}).get("needs", [])
    if blocks.get("assemble") is not None and "assemble" not in release_needs:
        problems.append(
            "release-gate-assemble-unreachable: release.yml 的 `release` 作业没有依赖 `assemble`"
            "（否则 publish 可能绕过校验清单 provenance）"
        )

    # 只生成 attestation 不够：publish 前必须用 gh attestation verify（经
    # release_verify.py provenance）逐个验收资产与 SHA256SUMS 的 provenance，
    # 且该步骤必须早于 action-gh-release。
    release_block = blocks.get("release")
    verify_marker = "release_verify.py provenance"
    publish_marker = "action-gh-release@"
    if release_block is None:
        problems.append(
            "release-gate-provenance-unverified: release.yml 缺 `release` 作业，"
            "无法确认发布前验收 provenance"
        )
    else:
        if verify_marker not in release_block:
            problems.append(
                "release-gate-provenance-unverified: release.yml 的 `release` 作业没有在发布前"
                "调用 release_verify.py provenance 验收 attestation"
            )
        else:
            for flag in ("--dir", "--repo", "--workflow", "--source-ref", "--source-digest"):
                if flag not in release_block:
                    problems.append(
                        f"release-gate-provenance-unverified: release 作业的 provenance 验收缺 `{flag}`"
                    )
            verify_at = release_block.find(verify_marker)
            publish_at = release_block.find(publish_marker)
            if publish_at != -1 and verify_at > publish_at:
                problems.append(
                    "release-gate-provenance-verify-order: provenance 验收必须在"
                    " action-gh-release 发布步骤之前"
                )
        if "attestations: read" not in release_block:
            problems.append(
                "release-gate-provenance-verify-permissions: release.yml 的 `release` 作业缺 `attestations: read`"
            )
    return problems


def read_required(root: pathlib.Path) -> list[str]:
    path = root / REQUIRED_FILE
    if not path.is_file():
        return []
    return [
        line.strip()
        for line in path.read_text(encoding="utf-8").splitlines()
        if line.strip() and not line.strip().startswith("#")
    ]


def remote_required(repo: str, run=subprocess.run) -> tuple[list[str] | None, str | None]:
    """读 GitHub 上真实的必需检查清单；读不到 / 返回坏数据 ⇒ 错误（fail-closed，不静默跳过）。"""
    result = run(
        ["gh", "api", f"repos/{repo}/branches/main/protection/required_status_checks"],
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if result.returncode != 0:
        return None, (f"远端保护规则读不到（gh rc={result.returncode}）："
                      f"{result.stdout[-300:].strip()}")
    try:
        data = json.loads(result.stdout)
    except json.JSONDecodeError as exc:
        return None, f"远端保护规则返回的不是 JSON（{exc}）"
    contexts = data.get("contexts") if isinstance(data, dict) else None
    if not isinstance(contexts, list):
        return None, "远端保护规则里没有 contexts 列表"
    return [str(item) for item in contexts], None


def remote_contexts(repo: str, run=subprocess.run) -> tuple[list[str] | None, list[str]]:
    """--remote 的 fail-closed 包装：读不到就返回问题（由主流程判红），不静默跳过。"""
    contexts, err = remote_required(repo, run)
    return (contexts if err is None else None), ([err] if err is not None else [])


def self_test() -> int:
    failures: list[str] = []
    total = [0]

    good_verus = "name: verus\non:\n  workflow_call:\n\njobs:\n  verify:\n    runs-on: ubuntu-latest\n"
    good_lean = "name: lean\non:\n  workflow_call:\n\njobs:\n  verify:\n    runs-on: ubuntu-latest\n"
    good_release = (
        "name: Release\non:\n  push:\n    tags: [\"v*\"]\n\njobs:\n"
        "  guard:\n    runs-on: ubuntu-latest\n"
        "  prove-verus:\n    uses: ./.github/workflows/verus.yml\n"
        "  prove-lean:\n    uses: ./.github/workflows/lean.yml\n"
        "  build:\n    needs: [guard, prove-verus, prove-lean]\n    runs-on: ubuntu-latest\n"
        "    permissions:\n      contents: read\n      id-token: write\n      attestations: write\n"
        "    steps:\n"
        "      - uses: actions/attest-build-provenance@4d101475d8b20a2381f78447822ac1eab6504dd8 # v4\n"
        "        with:\n          subject-path: dist/${{ matrix.archive }}\n"
        "  assemble:\n    needs: build\n    runs-on: ubuntu-latest\n"
        "    permissions:\n      contents: read\n      id-token: write\n      attestations: write\n"
        "    steps:\n"
        "      - uses: actions/attest-build-provenance@4d101475d8b20a2381f78447822ac1eab6504dd8 # v4\n"
        "        with:\n          subject-path: dist/SHA256SUMS\n"
        "  release:\n    needs: assemble\n    runs-on: ubuntu-latest\n"
        "    permissions:\n      contents: write\n      attestations: read\n"
        "    steps:\n"
        "      - run: |\n"
        "          python scripts/release_verify.py provenance \\\n"
        "            --dir dist --repo o/r --workflow o/r/.github/workflows/release.yml \\\n"
        "            --source-ref refs/tags/v1 --source-digest abc\n"
        "      - uses: softprops/action-gh-release@3bb12739c298aeb8a4eeaf626c5b8d85266b0e65 # v2\n"
    )

    def check(name: str, actual, expected) -> None:
        total[0] += 1
        if actual != expected:
            failures.append(name)
            print(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    jobs = [
        {"workflow": "ci.yml", "id": "check", "name": "fmt + clippy + test (ubuntu-latest)", "if": "",
         "on_pr": True, "on_merge_group": True},
        {"workflow": "ci.yml", "id": "budget", "name": "module budget (god objects)", "if": "",
         "on_pr": True, "on_merge_group": True},
        {"workflow": "t3.yml", "id": "check", "name": "t3 fmt + clippy + test", "if": "",
         "on_pr": True, "on_merge_group": True},
        {"workflow": "push-only.yml", "id": "x", "name": "push only gate", "if": "",
         "on_pr": False, "on_merge_group": False},
        {"workflow": "ci.yml", "id": "y", "name": "guarded gate", "if": "github.event_name != 'pull_request'",
         "on_pr": True, "on_merge_group": True},
    ]
    good = ["fmt + clippy + test (ubuntu-latest)", "module budget (god objects)", "t3 fmt + clippy + test"]
    check("正常清单无问题", validate(jobs, good), [])
    check("拼错检查名判红", any("找不到" in p for p in validate(jobs, good + ["fmt + clippy + test (ubunto)"])), True)
    check("只在 push 触发的 job 判红", any("不在 pull_request" in p for p in validate(jobs, ["push only gate"])), True)
    check("if 同时覆盖 pull_request 与 merge_group 时放行",
          validate(jobs + [{"workflow": "ci.yml", "id": "z", "name": "pr only gate",
                            "if": "github.event_name == 'pull_request' || github.event_name == 'merge_group'",
                            "on_pr": True, "on_merge_group": True}], ["pr only gate"]), [])
    check("if 条件不覆盖 PR 时判红",
          any("if 条件不覆盖 pull_request" in p for p in validate(jobs, ["guarded gate"])), True)
    mg_missing = [dict(jobs[0], name="no mg gate", on_merge_group=False)]
    check("不在 merge_group 触发的 job 判红",
          any("不在 merge_group" in p for p in validate(mg_missing, ["no mg gate"])), True)
    mg_guarded = [{"workflow": "ci.yml", "id": "g", "name": "pr only mg gate",
                   "if": "github.event_name == 'pull_request'", "on_pr": True, "on_merge_group": True}]
    check("if 只认 pull_request 时 merge_group 判红",
          any("if 条件不覆盖 merge_group" in p for p in validate(mg_guarded, ["pr only mg gate"])), True)
    matrix_job = [{"workflow": "ci.yml", "id": "check", "name": "fmt + clippy + test (${{ matrix.os }})",
                   "if": "", "on_pr": True, "on_merge_group": True}]
    check("矩阵模板匹配展开后的名字", validate(matrix_job, ["fmt + clippy + test (ubuntu-latest)"]), [])
    suffix_job = [{"workflow": "ci.yml", "id": "check", "name": "fmt + clippy + test", "if": "",
                   "on_pr": True, "on_merge_group": True, "has_matrix": True}]
    check("矩阵后缀匹配（名字里没有占位）",
          validate(suffix_job, ["fmt + clippy + test (windows-latest)"]), [])
    check("无 matrix 时后缀不算匹配",
          validate([dict(suffix_job[0], has_matrix=False)], ["fmt + clippy + test (x)"]),
          validate([dict(suffix_job[0], has_matrix=False)], ["fmt + clippy + test (x)"]))
    check("无 matrix 后缀确实判红",
          any("找不到" in p for p in validate([dict(suffix_job[0], has_matrix=False)],
                                              ["fmt + clippy + test (x)"])), True)
    drift = validate(jobs, good, remote=good[:-1] + ["stale-name"])
    check("远端漂移判红", bool(drift), True)

    def fake_run(rc: int, out: str):
        return lambda cmd, **kw: subprocess.CompletedProcess(cmd, rc, out)

    check("远端读取失败返回错误（不静默跳过）",
          remote_required("o/r", run=fake_run(1, "HTTP 403"))[1] is not None, True)
    check("远端返回非 JSON 报错",
          remote_required("o/r", run=fake_run(0, "not json"))[1] is not None, True)
    check("远端缺 contexts 列表报错",
          remote_required("o/r", run=fake_run(0, "{}"))[1] is not None, True)
    check("远端正常读出 contexts",
          remote_required("o/r", run=fake_run(0, json.dumps({"contexts": ["a"]}))), (["a"], None))

    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        (root / WORKFLOWS).mkdir(parents=True)
        (root / WORKFLOWS / "ci.yml").write_text(
            "name: CI\non:\n  pull_request:\n  merge_group:\n\njobs:\n  check:\n    name: fmt + clippy + test\n"
            "    runs-on: ubuntu-latest\n    steps:\n      - run: python3 scripts/some_gate.py\n",
            encoding="utf-8",
        )
        (root / REQUIRED_FILE).write_text("# 注释\nfmt + clippy + test\n", encoding="utf-8")
        parsed = parse_workflows(root)
        check("解析出 job 名", [j["name"] for j in parsed], ["fmt + clippy + test"])
        check("解析出 on.pull_request", parsed[0]["on_pr"], True)
        check("解析出 on.merge_group", parsed[0]["on_merge_group"], True)
        check("解析出 job 跑了门禁脚本", parsed[0]["runs_gate"], True)
        check("读必需清单跳过注释", read_required(root), ["fmt + clippy + test"])
        check("端到端无问题", validate(parsed, read_required(root)), [])
        (root / WORKFLOWS / "ci.yml").write_text(
            "name: CI\non:\n  pull_request:\n\njobs:\n  check:\n    name: fmt + clippy + test\n"
            "    runs-on: ubuntu-latest\n",
            encoding="utf-8",
        )
        parsed_no_mg = parse_workflows(root)
        check("解析出没有 on.merge_group", parsed_no_mg[0]["on_merge_group"], False)
        check("缺 merge_group 的必需检查判红",
              any("不在 merge_group" in p for p in validate(parsed_no_mg, read_required(root))), True)
        (root / WORKFLOWS / "ci.yml").write_text(
            "name: CI\non:\n  pull_request:\n\njobs:\n  gate:\n    name: some gate\n    runs-on: ubuntu-latest\n"
            "    steps:\n      - run: python3 scripts/some_gate.py\n"
            "  unit:\n    name: plain unit\n    runs-on: ubuntu-latest\n    steps:\n      - run: cargo test\n",
            encoding="utf-8",
        )
        parsed_gate = parse_workflows(root)
        check("解析出哪个 job 跑了门禁脚本", [j["runs_gate"] for j in parsed_gate], [True, False])
        check("parse 出来的 gate job 没进必需名单照样判红",
              any("gate-job-unrequired" in p and "ci.yml::gate" in p
                  for p in validate(parsed_gate, ["plain unit"])), True)

    gate_job = {"workflow": "ci.yml", "id": "g", "name": "some gate", "if": "",
                "on_pr": True, "on_merge_group": True, "runs_gate": True}
    check("gate job 没进必需清单判红",
          any("gate-job-unrequired" in p for p in validate([gate_job], [])), True)
    check("gate job 进了必需清单放行", validate([gate_job], ["some gate"]), [])
    check("allowlist 写了理由放行",
          validate([gate_job], [], unrequired=[("ci.yml", "g", "只在某些 PR 上跑，写清理由")]), [])
    check("allowlist 条目已是必需检查 ⇒ 陈旧判红",
          any("unrequired-gate-stale" in p
              for p in validate([gate_job], ["some gate"],
                                unrequired=[("ci.yml", "g", "只在某些 PR 上跑，写清理由")])), True)
    check("allowlist 指向不存在的 job ⇒ 判红",
          any("unrequired-gate-stale" in p
              for p in validate([gate_job], [], unrequired=[("ci.yml", "nope", "理由理由")])), True)
    check("allowlist 指向不跑门禁的 job ⇒ 判红",
          any("unrequired-gate-stale" in p
              for p in validate([dict(gate_job, runs_gate=False)], [],
                                unrequired=[("ci.yml", "g", "理由理由")])), True)
    check("没跑门禁脚本的 job 不要求必需",
          validate([dict(gate_job, runs_gate=False)], []), [])
    check("PR 之外才跑的 gate job 不算缺口",
          validate([dict(gate_job, name="nightly gate",
                         **{"if": "github.event_name != 'pull_request'"})], []), [])
    with tempfile.TemporaryDirectory() as tmp:
        uroot = pathlib.Path(tmp)
        (uroot / ".github").mkdir()
        (uroot / UNREQUIRED_FILE).write_text(
            "# 注释\nci.yml g 只在某些路径触发的 PR 上跑\nci.yml h\n", encoding="utf-8")
        urows, uproblems = load_unrequired(uroot)
        check("读 allowlist 跳注释、记理由", urows, [("ci.yml", "g", "只在某些路径触发的 PR 上跑")])
        check("allowlist 缺理由判红", any("unrequired-gate-bad-line" in p for p in uproblems), True)
    check("allowlist 文件不存在 = 没有例外",
          load_unrequired(pathlib.Path(tempfile.gettempdir()) / "no-such-dir-xyz"), ([], []))

    # on: 块按缩进解析，不能拿全文正则碰运气
    check("step 文案里的 merge_group 不算触发", trigger_events(
        "name: X\non:\n  pull_request:\n\njobs:\n  a:\n    name: gate\n"
        "    runs-on: ubuntu-latest\n    steps:\n      - run: echo merge_group\n"), {"pull_request"})
    check("env 下的同名键不算触发", trigger_events(
        "name: X\non:\n  pull_request:\nenv:\n  merge_group: keep\n\njobs:\n  a:\n"
        "    name: gate\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo hi\n"), {"pull_request"})
    check("on 块里更深缩进的同名键不算触发",
          trigger_events("on:\n  push:\n    merge_group: weird\n"), {"push"})
    check("流式 on: [push, pull_request, merge_group]",
          trigger_events("on: [push, pull_request, merge_group]\n"),
          {"push", "pull_request", "merge_group"})
    check("单值 on: pull_request", trigger_events("on: pull_request\n"), {"pull_request"})
    check("块序列 on: 下的 - pull_request",
          trigger_events("on:\n  - push\n  - pull_request\n"), {"push", "pull_request"})
    check("整份 workflow 里没有 on 块 ⇒ 空集", trigger_events("name: X\njobs:\n  a:\n    name: g\n"), set())
    with tempfile.TemporaryDirectory() as tmp:
        oroot = pathlib.Path(tmp)
        (oroot / WORKFLOWS).mkdir(parents=True)
        (oroot / WORKFLOWS / "spoof.yml").write_text(
            "name: X\non:\n  pull_request:\n\njobs:\n  a:\n    name: spoof gate\n"
            "    runs-on: ubuntu-latest\n    steps:\n      - run: echo merge_group\n",
            encoding="utf-8")
        spoof = parse_workflows(oroot)
        check("端到端：run 文案里的 merge_group 不让 on_merge_group 变 True",
              spoof[0]["on_merge_group"], False)
        check("端到端：on_pr 仍为 True", spoof[0]["on_pr"], True)

    # --remote 读不到远端保护规则时必须判红（以前打印「跳过」就 rc 0）
    import contextlib
    import io
    with tempfile.TemporaryDirectory() as tmp:
        mroot = pathlib.Path(tmp)
        (mroot / WORKFLOWS).mkdir(parents=True)
        (mroot / WORKFLOWS / "ci.yml").write_text(
            "name: CI\non:\n  pull_request:\n  merge_group:\n\njobs:\n  check:\n"
            "    name: fmt + clippy + test\n    runs-on: ubuntu-latest\n"
            "    steps:\n      - run: echo hi\n", encoding="utf-8")
        (mroot / REQUIRED_FILE).write_text("fmt + clippy + test\n", encoding="utf-8")
        (mroot / WORKFLOWS / "verus.yml").write_text(good_verus, encoding="utf-8")
        (mroot / WORKFLOWS / "lean.yml").write_text(good_lean, encoding="utf-8")
        (mroot / WORKFLOWS / "release.yml").write_text(good_release, encoding="utf-8")
        old_remote = globals()["remote_required"]
        try:
            globals()["remote_required"] = lambda repo, run=None: (None, "boom")
            with contextlib.redirect_stdout(io.StringIO()):
                rc = main(["--root", str(mroot), "--remote"])
            check("--remote 读不到保护规则 ⇒ 主流程红（不静默跳过）", rc, 1)
            globals()["remote_required"] = lambda repo, run=None: (["fmt + clippy + test"], None)
            with contextlib.redirect_stdout(io.StringIO()):
                rc = main(["--root", str(mroot), "--remote"])
            check("--remote 对得上 ⇒ 主流程绿", rc, 0)
        finally:
            globals()["remote_required"] = old_remote

    sha = "fbc6f3992d24b796d5a048ff273f7fcc4a7b6c09"
    with tempfile.TemporaryDirectory() as tmp:
        pin_root = pathlib.Path(tmp)
        (pin_root / WORKFLOWS).mkdir(parents=True)
        pin_file = pin_root / WORKFLOWS / "pin.yml"
        good_pin = f"jobs:\n  a:\n    steps:\n      - uses: actions/checkout@{sha} # v5\n"
        pin_file.write_text(good_pin, encoding="utf-8")
        check("正例：40 位 SHA、同一标签同一个 ref", pin_violations(pin_root), [])

        pin_file.write_text(good_pin.replace(sha, sha[:-1]), encoding="utf-8")
        check("反证 1：SHA 少一位（39 位）", any("长度是 39 位" in p for p in pin_violations(pin_root)), True)

        pin_file.write_text("jobs:\n  a:\n    steps:\n      - uses: actions/checkout@v4\n", encoding="utf-8")
        check("反证 1b：可变 tag 判红", any("没固定到 40 位" in p for p in pin_violations(pin_root)), True)

        pin_file.write_text("jobs:\n  a:\n    steps:\n      - uses: dtolnay/rust-toolchain@nightly\n", encoding="utf-8")
        check("反证 1c：可变 branch 判红", any("没固定到 40 位" in p for p in pin_violations(pin_root)), True)

        pin_file.write_text(good_pin + f"      - uses: actions/checkout@{sha[:-1]}d # v5\n", encoding="utf-8")
        check("反证 2：同一标签两种 pin", any("两种 pin" in p for p in pin_violations(pin_root)), True)

        pin_file.write_text(
            f"jobs:\n  a:\n    steps:\n      - uses: dtolnay/rust-toolchain@{sha} # stable\n"
            f"      - uses: dtolnay/rust-toolchain@{sha} # 1.88\n",
            encoding="utf-8",
        )
        check("反证 3：不同标签用不同 ref 不算漂移（工具链版本）", pin_violations(pin_root), [])

        pin_file.write_text("jobs:\n  a:\n    steps:\n      - uses: actions/checkout\n", encoding="utf-8")
        check("反证 4：没写 @版本", any("没写 @版本" in p for p in pin_violations(pin_root)), True)

    with tempfile.TemporaryDirectory() as tmp:
        rroot = pathlib.Path(tmp)
        (rroot / WORKFLOWS).mkdir(parents=True)
        (rroot / WORKFLOWS / "verus.yml").write_text(good_verus, encoding="utf-8")
        (rroot / WORKFLOWS / "lean.yml").write_text(good_lean, encoding="utf-8")
        (rroot / WORKFLOWS / "release.yml").write_text(good_release, encoding="utf-8")
        check("release gate 正例", release_gate_violations(rroot), [])
        no_lean_call = good_release.replace(
            "  prove-lean:\n    uses: ./.github/workflows/lean.yml\n", ""
        ).replace("prove-verus, prove-lean", "prove-verus")
        (rroot / WORKFLOWS / "release.yml").write_text(no_lean_call, encoding="utf-8")
        check("release gate 缺 lean 调用判红",
              any("release-gate-missing-proof-call" in p for p in release_gate_violations(rroot)), True)
        unreachable = good_release.replace("prove-verus, prove-lean", "prove-verus")
        (rroot / WORKFLOWS / "release.yml").write_text(unreachable, encoding="utf-8")
        check("release gate proof job 不在 needs 链判红",
              any("release-gate-unreachable" in p for p in release_gate_violations(rroot)), True)
        (rroot / WORKFLOWS / "release.yml").write_text(good_release, encoding="utf-8")
        (rroot / WORKFLOWS / "verus.yml").write_text(
            "name: verus\non:\n  pull_request:\n\njobs:\n  verify:\n    runs-on: ubuntu-latest\n",
            encoding="utf-8",
        )
        check("release gate 被调用 workflow 缺 workflow_call 判红",
              any("release-gate-not-reusable" in p for p in release_gate_violations(rroot)), True)
        (rroot / WORKFLOWS / "release.yml").write_text(good_release, encoding="utf-8")
        no_build_attest = good_release.replace(
            "      - uses: actions/attest-build-provenance@4d101475d8b20a2381f78447822ac1eab6504dd8 # v4\n"
            "        with:\n          subject-path: dist/${{ matrix.archive }}\n", "")
        (rroot / WORKFLOWS / "release.yml").write_text(no_build_attest, encoding="utf-8")
        check("release gate build 缺 provenance 判红",
              any("release-gate-provenance-missing" in p for p in release_gate_violations(rroot)), True)
        no_assemble_attest = good_release.replace(
            "      - uses: actions/attest-build-provenance@4d101475d8b20a2381f78447822ac1eab6504dd8 # v4\n"
            "        with:\n          subject-path: dist/SHA256SUMS\n", "")
        (rroot / WORKFLOWS / "release.yml").write_text(no_assemble_attest, encoding="utf-8")
        check("release gate assemble 缺 SHA256SUMS provenance 判红",
              any("release-gate-provenance-missing" in p for p in release_gate_violations(rroot)), True)
        no_perm = good_release.replace("      attestations: write\n", "", 1)
        (rroot / WORKFLOWS / "release.yml").write_text(no_perm, encoding="utf-8")
        check("release gate build 缺 attestations 权限判红",
              any("release-gate-provenance-permissions" in p for p in release_gate_violations(rroot)), True)
        tag_only = good_release.replace(
            "  assemble:\n    needs: build\n    runs-on: ubuntu-latest\n",
            "  assemble:\n    needs: build\n    if: startsWith(github.ref, 'refs/tags/v')\n    runs-on: ubuntu-latest\n", 1)
        (rroot / WORKFLOWS / "release.yml").write_text(tag_only, encoding="utf-8")
        check("release gate assemble 只在 tag 跑判红",
              any("release-gate-provenance-tag-only" in p for p in release_gate_violations(rroot)), True)
        no_needs = good_release.replace("    needs: assemble\n", "    needs: build\n", 1)
        (rroot / WORKFLOWS / "release.yml").write_text(no_needs, encoding="utf-8")
        check("release gate release 绕过 assemble 判红",
              any("release-gate-assemble-unreachable" in p for p in release_gate_violations(rroot)), True)
        verify_snippet = (
            "      - run: |\n"
            "          python scripts/release_verify.py provenance \\\n"
            "            --dir dist --repo o/r --workflow o/r/.github/workflows/release.yml \\\n"
            "            --source-ref refs/tags/v1 --source-digest abc\n"
        )
        no_prov_verify = good_release.replace(verify_snippet, "")
        (rroot / WORKFLOWS / "release.yml").write_text(no_prov_verify, encoding="utf-8")
        check("release gate 缺 provenance 验收判红",
              any("release-gate-provenance-unverified" in p for p in release_gate_violations(rroot)), True)
        no_digest = good_release.replace(" --source-digest abc", "")
        (rroot / WORKFLOWS / "release.yml").write_text(no_digest, encoding="utf-8")
        check("release gate provenance 验收缺 --source-digest 判红",
              any("release-gate-provenance-unverified" in p for p in release_gate_violations(rroot)), True)
        no_read_perm = good_release.replace("      attestations: read\n", "")
        (rroot / WORKFLOWS / "release.yml").write_text(no_read_perm, encoding="utf-8")
        check("release gate release 缺 attestations: read 判红",
              any("release-gate-provenance-verify-permissions" in p
                  for p in release_gate_violations(rroot)), True)
        publish_line = "      - uses: softprops/action-gh-release@3bb12739c298aeb8a4eeaf626c5b8d85266b0e65 # v2\n"
        publish_before_verify = good_release.replace(verify_snippet, "").replace(
            publish_line, publish_line + verify_snippet, 1)
        (rroot / WORKFLOWS / "release.yml").write_text(publish_before_verify, encoding="utf-8")
        check("release gate provenance 验收晚于发布判红",
              any("release-gate-provenance-verify-order" in p
                  for p in release_gate_violations(rroot)), True)

    if failures:
        print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
        return 1
    print(f"self-test: {total[0]}/{total[0]} passed")
    return 0


def main(argv: list[str]) -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()
    root = ROOT
    if "--root" in argv:
        root = pathlib.Path(argv[argv.index("--root") + 1]).resolve()
    repo = argv[argv.index("--repo") + 1] if "--repo" in argv else "bfxh/trit"
    required = read_required(root)
    if not required:
        print(f"{REQUIRED_FILE} 为空或不存在 ⇒ 判红（否则这层等于没开）")
        return 1
    unrequired, unrequired_problems = load_unrequired(root)
    problems = list(unrequired_problems)
    remote: list[str] | None = None
    if "--remote" in argv:
        remote, remote_problems = remote_contexts(repo)
        problems += remote_problems
    problems += validate(parse_workflows(root), required, remote, unrequired=unrequired)
    problems += pin_violations(root)
    problems += release_gate_violations(root)
    if problems:
        print(f"CI 完整性失败（{len(problems)} 项）：")
        for problem in problems:
            print(f"  - {problem}")
        return 1
    print(f"CI 完整性通过：{len(required)} 项必需检查都与 workflow 对得上，action pin 自洽")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
