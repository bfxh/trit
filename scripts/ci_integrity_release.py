#!/usr/bin/env python3
"""发布门禁核对：从 ci_integrity.py 拆出的 release.yml 供应链与证明门检查。

只做一件事：确认 release tag 的 needs 链真正覆盖 verus/lean 证明门，
并且发布产物带 provenance、发布前用 `release_verify.py provenance` 验收。
workflow 的 `trigger_events` 解析仍由 ci_integrity.py 提供，调用时注入，避免双口径。
"""

from __future__ import annotations

import pathlib
import re

WORKFLOWS = pathlib.Path(".github/workflows")
JOB_ID = re.compile(r"^  ([A-Za-z0-9_-]+):\s*$")
RELEASE_PROOF_WORKFLOWS = ("./.github/workflows/verus.yml", "./.github/workflows/lean.yml")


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


def release_gate_violations(root: pathlib.Path, trigger_events_fn) -> list[str]:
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
        elif "workflow_call" not in trigger_events_fn(source.read_text(encoding="utf-8")):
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