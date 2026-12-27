#!/usr/bin/env python3
"""发布前校验：tag 签名、发布资产校验和与 provenance attestation。

用法：
  python scripts/release_verify.py tag --repo OWNER/REPO --tag vX.Y.Z \
      [--expect-commit SHA] [--allow-unsigned]
  python scripts/release_verify.py tagname --tag vX.Y.Z[-rc.N] --version 0.12.0
  python scripts/release_verify.py assets --dir dist
  python scripts/release_verify.py provenance --dir dist --repo OWNER/REPO \
      --workflow OWNER/REPO/.github/workflows/release.yml \
      --source-ref refs/tags/vX.Y.Z --source-digest SHA \
      [--bundle-dir bundles --trusted-root trusted_root.jsonl]
  python scripts/release_verify.py provenance-bundles --dir dist --repo OWNER/REPO --bundle-dir bundles
  python scripts/release_verify.py provenance-root --out trusted_root.jsonl
  python scripts/release_verify.py --self-test

口径：
- `tagname` 允许 `vX.Y.Z` 或 `vX.Y.Z-<prerelease>`（后缀仅字母数字与 . -），破折号前的基版本
  必须等于 `trit-cli` 工作区版本；不匹配、空前/后缀非法或没有 v 前缀一律判红。
- tag 签名只读 GitHub API `git/ref/tags/<tag>` → `git/tags/<sha>` 的
  `verification.verified`，不碰本机 gpg；轻量 tag（直接指向 commit）视为未签名。
- `--expect-commit` 非空时要求 tag 指向的提交与它逐字一致，防止发错对象。
- `assets` 要求 `SHA256SUMS` 恰好覆盖目录里的普通文件：缺文件、多文件、
  摘要不符、非法/重复行都判红。只接受纯文件名，不接受路径分隔符或符号链接。
- `provenance` 对目录里每个普通文件（含 `SHA256SUMS`）调用 `gh attestation verify`，
  文件名不得以 `-` 开头，路径以绝对路径传入，避免被 `gh` 误当选项；逐个绑定 repo、signer workflow、tag ref 与 commit digest，且要求 GitHub-hosted
  runner 签出的 SLSA provenance v1；任一文件验不过整条判红。加 `--bundle-dir` 与
  `--trusted-root` 时切离线验签：只读本地 `sha256-<digest>.jsonl` bundle 与 trusted root，
  不再向 GitHub 拉 attestation；`provenance-bundles` 负责给目录逐文件下载 bundle，
  `provenance-root` 负责导出离线 trusted root。
- 未知响应形状、gh 调用失败一律 fail-closed；`--allow-unsigned` 是显式逃生口，
  放行时必须在输出里点名「未签名」。
"""
from __future__ import annotations

import hashlib
import json
import pathlib
import re
import subprocess
import sys
import tempfile

REPO_RE = re.compile(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$")
TAG_RE = re.compile(r"^[A-Za-z0-9._+-]+$")
VER_RE = re.compile(r"^\d+\.\d+\.\d+(?:\.\d+)?$")
PRE_RE = re.compile(r"^[0-9A-Za-z]+(?:[.-][0-9A-Za-z]+)*$")
SUM_RE = re.compile(r"^([0-9a-f]{64}) [ *](.+)$")
DIGEST_RE = re.compile(r"^[0-9a-f]{40}$")
PROV_REF_RE = re.compile(r"^refs/tags/[A-Za-z0-9._+-]+$")
PROV_WORKFLOW_RE = re.compile(
    r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/\.github/workflows/[A-Za-z0-9_.-]+\.ya?ml$")
PROVENANCE_PREDICATE = "https://slsa.dev/provenance/v1"


def _gh_api_default(path: str) -> tuple[dict | None, str]:
    try:
        proc = subprocess.run(
            ["gh", "api", path], stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            text=True, encoding="utf-8", errors="replace", timeout=60,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        return None, str(exc)
    if proc.returncode != 0:
        return None, (proc.stderr.strip() or proc.stdout.strip() or f"rc={proc.returncode}")[:300]
    try:
        data = json.loads(proc.stdout)
    except json.JSONDecodeError as exc:
        return None, f"JSON 解析失败：{exc}"
    return data if isinstance(data, dict) else None, "响应不是 JSON 对象"


def verify_tag_name(tag: str, version: str) -> tuple[bool, list[str]]:
    """校验发布 tag 名：v<version> 或 v<version>-<prerelease>；返回 (ok, lines)。"""
    version = version.strip()
    if not VER_RE.match(version):
        return False, [f"FAIL 工作区版本形状不对：{version!r}"]
    if not tag.startswith("v"):
        return False, [f"FAIL tag 必须以 v 开头：{tag!r}"]
    bare = tag[1:]
    if "-" in bare:
        base, _, pre = bare.partition("-")
        if not pre or not PRE_RE.match(pre):
            return False, [f"FAIL tag 的预发布后缀不合法：{tag!r}"]
        kind = f"预发布（{pre}）"
    else:
        base = bare
        kind = "正式"
    if base != version:
        return False, [f"FAIL tag {tag} 的基版本是 {base}，不是工作区版本 {version}"]
    return True, [f"OK tag {tag} 与 trit-cli 版本 {version} 一致（{kind}）"]


def verify_tag(
    repo: str,
    tag: str,
    expect_commit: str = "",
    allow_unsigned: bool = False,
    api: object = None,
) -> tuple[bool, list[str]]:
    """校验 tag 签名与指向提交；返回 (ok, lines)。api 可注入用于自测。"""
    lines: list[str] = []
    if not REPO_RE.match(repo):
        return False, [f"FAIL repo 形状不对：{repo!r}（要 owner/repo）"]
    if not TAG_RE.match(tag):
        return False, [f"FAIL tag 名形状不对：{tag!r}"]
    expect = expect_commit.strip().lower()
    if expect and not re.fullmatch(r"[0-9a-f]{40}", expect):
        return False, [f"FAIL --expect-commit 要 40 位十六进制：{expect_commit!r}"]
    get = api or _gh_api_default

    ref_path = f"repos/{repo}/git/ref/tags/{tag}"
    ref, err = get(ref_path)
    if ref is None:
        return False, [f"FAIL 读不到 tag ref（{ref_path}）：{err}"]
    obj = ref.get("object") if isinstance(ref, dict) else None
    if not isinstance(obj, dict) or not isinstance(obj.get("type"), str) \
            or not isinstance(obj.get("sha"), str):
        return False, [f"FAIL tag ref 响应缺 object.type/sha：{ref_path}"]

    actual = obj["sha"].strip().lower()
    signed = False
    reason = ""
    signer = ""
    if obj["type"] == "commit":
        reason = "unsigned（轻量 tag，直接指向 commit）"
    elif obj["type"] == "tag":
        tag_path = f"repos/{repo}/git/tags/{actual}"
        tag_obj, err = get(tag_path)
        if tag_obj is None:
            return False, [f"FAIL 读不到附注 tag 对象（{tag_path}）：{err}"]
        target = tag_obj.get("object")
        if not isinstance(target, dict) or target.get("type") != "commit" \
                or not isinstance(target.get("sha"), str):
            return False, [f"FAIL tag 对象没有指向 commit（{tag_path}）"]
        actual = target["sha"].strip().lower()
        verification = tag_obj.get("verification")
        if not isinstance(verification, dict):
            return False, [f"FAIL tag 响应缺 verification（{tag_path}）"]
        verified = verification.get("verified") is True
        reason = str(verification.get("reason") or ("valid" if verified else "unknown"))
        signer = str(verification.get("signer") or "")
        signed = verified
    else:
        return False, [f"FAIL tag ref 指向 {obj['type']!r}，不是 commit/tag：{tag}"]
    if not signed and not allow_unsigned:
        who = f"，签名者 {signer}" if signer else ""
        return False, [f"FAIL tag {tag} 没有可验证的签名（{reason}{who}）"]
    if expect and actual != expect:
        return False, [f"FAIL tag {tag} 指向 {actual[:12]}，不是期望的 {expect[:12]}"]

    if signed:
        lines.append(f"OK tag {tag} 签名可验证（{reason}）；签名者：{signer or '-'}；"
                     f"指向：{actual[:12]}")
    else:
        lines.append(f"放行 tag {tag}：{reason}（--allow-unsigned，显式放行未签名 tag）；"
                     f"指向：{actual[:12]}")
    return True, lines


def verify_assets(directory: pathlib.Path) -> tuple[bool, list[str]]:
    """校验目录里的 SHA256SUMS 与文件逐字节一致，且恰好覆盖全部普通文件。"""
    lines: list[str] = []
    if not directory.is_dir():
        return False, [f"FAIL 资产目录不存在：{directory}"]
    manifest = directory / "SHA256SUMS"
    if manifest.is_symlink():
        return False, [f"FAIL 校验和清单不能是符号链接：{manifest}"]
    if not manifest.is_file():
        return False, [f"FAIL 缺校验和清单：{manifest}"]
    try:
        text = manifest.read_text(encoding="utf-8")
    except (OSError, UnicodeDecodeError) as exc:
        return False, [f"FAIL 读不了 SHA256SUMS：{exc}"]
    entries: dict[str, str] = {}
    red: list[str] = []
    for lineno, raw in enumerate(text.splitlines(), 1):
        match = SUM_RE.match(raw)
        if not match:
            red.append(f"FAIL SHA256SUMS:{lineno} 行格式不对：{raw[:120]!r}")
            continue
        digest, name = match.group(1), match.group(2)
        if "/" in name or "\\" in name or name in (".", ".."):
            red.append(f"FAIL SHA256SUMS:{lineno} 非法文件名：{name!r}")
            continue
        if name in entries:
            red.append(f"FAIL SHA256SUMS:{lineno} 重复条目：{name}")
            continue
        entries[name] = digest
        path = directory / name
        if path.is_symlink() or not path.is_file():
            red.append(f"FAIL 清单里的 {name} 不是普通文件（缺文件或符号链接）")
            continue
        actual = hashlib.sha256(path.read_bytes()).hexdigest()
        if actual != digest:
            red.append(f"FAIL {name} 摘要不符：清单 {digest[:12]}，实际 {actual[:12]}")
    if not entries and not red:
        red.append("FAIL SHA256SUMS 没有条目")
    present = {path.name for path in directory.iterdir() if path.name != "SHA256SUMS"}
    for name in sorted(present - set(entries)):
        red.append(f"FAIL 目录里的 {name} 不在 SHA256SUMS 里")
    for name in sorted(set(entries) - present):
        red.append(f"FAIL 清单里的 {name} 不在目录里")
    if red:
        return False, red
    lines.append(f"OK 资产校验和：{len(entries)} 个文件与 SHA256SUMS 一致且清单无遗漏/多余："
                 + ", ".join(sorted(entries)))
    return True, lines


def _gh_attestation_default(cmd: list[str]) -> tuple[int, str]:
    try:
        proc = subprocess.run(
            ["gh", "attestation", "verify", *cmd],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
            encoding="utf-8", errors="replace", timeout=120,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 1, str(exc)
    output = (proc.stderr.strip() or proc.stdout.strip())
    return proc.returncode, output


def _gh_download_default(cmd: list[str], cwd: str) -> tuple[int, str]:
    try:
        proc = subprocess.run(
            ["gh", "attestation", "download", *cmd],
            cwd=cwd,
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
            encoding="utf-8", errors="replace", timeout=120,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 1, str(exc)
    return proc.returncode, (proc.stderr.strip() or proc.stdout.strip())


def _gh_root_default() -> tuple[int, str]:
    try:
        proc = subprocess.run(
            ["gh", "attestation", "trusted-root"],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
            encoding="utf-8", errors="replace", timeout=120,
        )
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 1, str(exc)
    return proc.returncode, (proc.stdout.strip() or proc.stderr.strip())


def _sha256_file(path: pathlib.Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _bundle_candidates(bundle_dir: pathlib.Path, path: pathlib.Path) -> list[pathlib.Path]:
    digest = _sha256_file(path)
    return [
        bundle_dir / f"sha256-{digest}.jsonl",
        bundle_dir / f"sha256:{digest}.jsonl",
    ]


def _find_bundle(bundle_dir: pathlib.Path, path: pathlib.Path) -> pathlib.Path | None:
    for candidate in _bundle_candidates(bundle_dir, path):
        if candidate.is_file() and not candidate.is_symlink() and candidate.stat().st_size > 0:
            return candidate
    return None


def _collect_provenance_files(directory: pathlib.Path) -> tuple[list[pathlib.Path], list[str]]:
    if not directory.is_dir():
        return [], [f"FAIL 资产目录不存在：{directory}"]
    files: list[pathlib.Path] = []
    red: list[str] = []
    for path in sorted(directory.iterdir(), key=lambda item: item.name):
        if path.is_symlink() or not path.is_file():
            red.append(f"FAIL provenance 输入不是普通文件：{path.name}")
        elif path.name.startswith("-"):
            red.append(f"FAIL provenance 输入文件名不能以 '-' 开头：{path.name}")
        else:
            files.append(path)
    if red:
        return [], red
    names = [path.name for path in files]
    if "SHA256SUMS" not in names:
        return [], ["FAIL provenance 输入缺 SHA256SUMS"]
    if len(files) < 2:
        return [], ["FAIL provenance 输入除 SHA256SUMS 外没有发布资产"]
    return files, []


def download_provenance_bundles(
    directory: pathlib.Path,
    repo: str,
    bundle_dir: pathlib.Path,
    runner: object = None,
) -> tuple[bool, list[str]]:
    """为目录里每个资产下载 GitHub attestation bundle（sha256-<digest>.jsonl）。"""
    if not REPO_RE.match(repo):
        return False, [f"FAIL repo 形状不对：{repo!r}（要 owner/repo）"]
    files, errors = _collect_provenance_files(directory)
    if errors:
        return False, errors
    if bundle_dir.is_symlink():
        return False, [f"FAIL bundle 输出目录不能是符号链接：{bundle_dir}"]
    if bundle_dir.exists() and not bundle_dir.is_dir():
        return False, [f"FAIL bundle 输出不是目录：{bundle_dir}"]
    bundle_dir.mkdir(parents=True, exist_ok=True)
    run = runner or _gh_download_default
    lines: list[str] = []
    red = False
    for path in files:
        for candidate in _bundle_candidates(bundle_dir, path):
            if candidate.exists() or candidate.is_symlink():
                candidate.unlink()
        cmd = [
            str(path.resolve()),
            "--repo", repo,
            "--predicate-type", PROVENANCE_PREDICATE,
        ]
        rc, output = run(cmd, str(bundle_dir))
        bundle = _find_bundle(bundle_dir, path)
        if rc != 0 or bundle is None:
            detail = (output or "").strip().splitlines()
            detail_line = detail[-1] if detail else ("bundle 没落盘" if rc == 0 else f"rc={rc}")
            lines.append(f"FAIL 下载 bundle {path.name}：{detail_line[:240]}")
            red = True
        else:
            lines.append(f"OK 下载 bundle {path.name} → {bundle.name}")
    if red:
        return False, lines
    lines.append(f"OK 下载 attestation bundle：{len(files)} 个文件，输出目录 {bundle_dir}")
    return True, lines


def export_trusted_root(out: pathlib.Path, runner: object = None) -> tuple[bool, list[str]]:
    """把 `gh attestation trusted-root` 的输出落成离线验签用的 trusted_root.jsonl。"""
    if out.is_symlink():
        return False, [f"FAIL trusted-root 输出不能是符号链接：{out}"]
    if out.exists() and not out.is_file():
        return False, [f"FAIL trusted-root 输出不是普通文件：{out}"]
    if not out.parent.is_dir():
        return False, [f"FAIL trusted-root 输出目录不存在：{out.parent}"]
    run = runner or _gh_root_default
    rc, output = run()
    text = (output or "").strip()
    if rc != 0:
        detail = text.splitlines()[-1] if text else f"rc={rc}"
        return False, [f"FAIL 获取 trusted root：{detail[:240]}"]
    if not text or not text.startswith("{"):
        return False, ["FAIL trusted root 输出为空或不是 JSONL 对象"]
    out.write_text(text + "\n", encoding="utf-8", newline="\n")
    return True, [f"OK trusted root 已写入 {out}（{out.stat().st_size} 字节）"]


def verify_provenance(
    directory: pathlib.Path,
    repo: str,
    workflow: str,
    source_ref: str,
    source_digest: str,
    runner: object = None,
    bundle_dir: pathlib.Path | None = None,
    trusted_root: pathlib.Path | None = None,
) -> tuple[bool, list[str]]:
    """逐个文件验证 SLSA provenance attestation；runner 可注入用于自测。

    指定 `bundle_dir` 与 `trusted_root` 时走离线验签：每个文件必须匹配本地
    `sha256-<digest>.jsonl`（或 `sha256:<digest>.jsonl`）bundle，并传
    `--custom-trusted-root`，不依赖在线拉取 attestation。
    """
    if not REPO_RE.match(repo):
        return False, [f"FAIL repo 形状不对：{repo!r}（要 owner/repo）"]
    workflow = workflow.strip()
    if not PROV_WORKFLOW_RE.match(workflow) or not workflow.startswith(repo + "/"):
        return False, [f"FAIL signer workflow 形状不对或不属于 {repo}：{workflow!r}"]
    source_ref = source_ref.strip()
    if not PROV_REF_RE.match(source_ref):
        return False, [f"FAIL --source-ref 要 refs/tags/<tag>：{source_ref!r}"]
    digest = source_digest.strip().lower()
    if not DIGEST_RE.match(digest):
        return False, [f"FAIL --source-digest 要 40 位十六进制：{source_digest!r}"]
    offline = bundle_dir is not None or trusted_root is not None
    if offline and (bundle_dir is None or trusted_root is None):
        return False, ["FAIL 离线验签要同时给 --bundle-dir 与 --trusted-root"]
    if bundle_dir is not None:
        if bundle_dir.is_symlink() or not bundle_dir.is_dir():
            return False, [f"FAIL offline bundle 目录不存在或不是目录：{bundle_dir}"]
    if trusted_root is not None:
        if trusted_root.is_symlink() or not trusted_root.is_file() or trusted_root.stat().st_size == 0:
            return False, [f"FAIL offline trusted-root 文件不存在或为空：{trusted_root}"]
    files, errors = _collect_provenance_files(directory)
    if errors:
        return False, errors

    run = runner or _gh_attestation_default
    lines: list[str] = []
    red: list[str] = []
    for path in files:
        cmd = [
            str(path.resolve()),
            "--repo", repo,
            "--signer-workflow", workflow,
            "--source-ref", source_ref,
            "--source-digest", digest,
            "--predicate-type", PROVENANCE_PREDICATE,
            "--deny-self-hosted-runners",
        ]
        if offline:
            bundle = _find_bundle(bundle_dir, path)
            if bundle is None:
                lines.append(f"FAIL provenance {path.name}：缺离线 bundle sha256-{_sha256_file(path)}.jsonl")
                red.append(path.name)
                continue
            cmd += ["--bundle", str(bundle.resolve()),
                    "--custom-trusted-root", str(trusted_root.resolve())]
        rc, output = run(cmd)
        if rc == 0:
            mode = "offline " if offline else ""
            lines.append(f"OK {mode}provenance {path.name}（{workflow} @ {source_ref}，commit {digest[:12]}）")
        else:
            detail = (output or "").strip().splitlines()
            detail_line = detail[-1] if detail else f"rc={rc}"
            lines.append(f"FAIL provenance {path.name}：{detail_line[:240]}")
            red.append(path.name)
    if red:
        return False, lines
    suffix = "离线 " if offline else ""
    lines.append(f"OK {suffix}provenance：{len(files)} 个文件全部通过 SLSA provenance 验收")
    return True, lines


def _value(argv: list[str], flag: str, default: str = "") -> str:
    if flag not in argv:
        return default
    index = argv.index(flag)
    if index + 1 >= len(argv):
        raise SystemExit(f"{flag} 缺值")
    return argv[index + 1]


def _usage() -> int:
    print("用法：release_verify.py tag --repo OWNER/REPO --tag TAG [--expect-commit SHA] "
          "[--allow-unsigned] | tagname --tag TAG --version VER | assets --dir DIR | "
          "provenance --dir DIR --repo OWNER/REPO --workflow OWNER/REPO/.github/workflows/release.yml "
          "--source-ref refs/tags/TAG --source-digest SHA [--bundle-dir DIR --trusted-root FILE] | "
          "provenance-bundles --dir DIR --repo OWNER/REPO --bundle-dir DIR | "
          "provenance-root --out FILE | --self-test")
    return 2


def _check(name: str, got: object, want: object) -> bool:
    ok = got == want
    print(f"{'OK' if ok else 'FAIL'} {name}" + ("" if ok else f"（want={want!r}, got={got!r}）"))
    return ok


def self_test() -> int:
    commit = "a" * 40
    other = "b" * 40
    tag_sha = "c" * 40
    unsigned_tag_sha = "d" * 40
    fixtures: dict[str, dict] = {
        "repos/o/r/git/ref/tags/v1.2.3": {"object": {"type": "tag", "sha": tag_sha}},
        f"repos/o/r/git/tags/{tag_sha}": {
            "object": {"type": "commit", "sha": commit},
            "verification": {"verified": True, "reason": "valid", "signer": "bfxh"},
        },
        "repos/o/r/git/ref/tags/v1.2.4": {"object": {"type": "commit", "sha": commit}},
        "repos/o/r/git/ref/tags/v1.2.5": {"object": {"type": "tag", "sha": unsigned_tag_sha}},
        f"repos/o/r/git/tags/{unsigned_tag_sha}": {
            "object": {"type": "commit", "sha": commit},
            "verification": {"verified": False, "reason": "unsigned"},
        },
        "repos/o/r/git/ref/tags/v1.2.6": {"object": {"type": "tree", "sha": tag_sha}},
    }

    def fake(path: str) -> tuple[dict | None, str]:
        if path in fixtures:
            return fixtures[path], ""
        return None, "not found"

    passed = total = 0

    def check(name: str, got: object, want: object) -> None:
        nonlocal passed, total
        total += 1
        if _check(name, got, want):
            passed += 1

    ok, lines = verify_tag("o/r", "v1.2.3", api=fake)
    check("已签名 tag 通过", ok, True)
    check("签名读数点名签名者与指向", any("bfxh" in line and commit[:12] in line
                                            for line in lines), True)
    check("期望提交一致时通过", verify_tag("o/r", "v1.2.3", expect_commit=commit, api=fake)[0], True)
    check("期望提交不符判红", verify_tag("o/r", "v1.2.3", expect_commit=other, api=fake)[0], False)
    check("轻量 tag 默认判红", verify_tag("o/r", "v1.2.4", api=fake)[0], False)
    check("轻量 tag 显式放行", verify_tag("o/r", "v1.2.4", allow_unsigned=True, api=fake)[0], True)
    check("未签名附注 tag 默认判红", verify_tag("o/r", "v1.2.5", api=fake)[0], False)
    check("未签名附注 tag 放行时点名", any("未签名" in line for line in
                                       verify_tag("o/r", "v1.2.5", allow_unsigned=True, api=fake)[1]),
          True)
    check("非 commit/tag 对象判红", verify_tag("o/r", "v1.2.6", api=fake)[0], False)
    check("API 读不到判红", verify_tag("o/r", "v9.9.9", api=fake)[0], False)
    check("repo 形状不对判红", verify_tag("o", "v1.2.3", api=fake)[0], False)
    check("tag 名带空格判红", verify_tag("o/r", "v1 2", api=fake)[0], False)
    check("expect-commit 非法判红", verify_tag("o/r", "v1.2.3", expect_commit="abc", api=fake)[0],
          False)

    check("正式 tag 与版本一致", verify_tag_name("v0.12.0", "0.12.0")[0], True)
    check("预发布 tag 与基版本一致", verify_tag_name("v0.12.0-rc.1", "0.12.0")[0], True)
    check("预发布读数点名后缀", "rc.1" in verify_tag_name("v0.12.0-rc.1", "0.12.0")[1][0], True)
    check("基版本不符判红", verify_tag_name("v0.12.1-rc.1", "0.12.0")[0], False)
    check("空预发布后缀判红", verify_tag_name("v0.12.0-", "0.12.0")[0], False)
    check("无 v 前缀判红", verify_tag_name("0.12.0", "0.12.0")[0], False)
    check("工作区版本非法判红", verify_tag_name("v0.12.0", "latest")[0], False)

    def provenance_case(files: dict[str, bytes], *, fail_name: str = "",
                        repo: str = "o/r", workflow: str = "o/r/.github/workflows/release.yml",
                        source_ref: str = "refs/tags/v1.2.3",
                        source_digest: str = commit) -> tuple[bool, list[str], list[list[str]]]:
        calls: list[list[str]] = []

        def fake_run(cmd: list[str]) -> tuple[int, str]:
            calls.append(cmd)
            if fail_name and pathlib.Path(cmd[0]).name == fail_name:
                return 1, "verification failed: no matching attestations"
            return 0, ""

        with tempfile.TemporaryDirectory(prefix="release-provenance-") as tmp:
            root = pathlib.Path(tmp)
            for name, body in files.items():
                (root / name).write_bytes(body)
            ok_, lines_ = verify_provenance(root, repo, workflow, source_ref,
                                            source_digest, runner=fake_run)
        return ok_, lines_, calls

    prov_files = {"SHA256SUMS": b"sums", "a.tar.gz": b"alpha"}
    ok, lines, calls = provenance_case(prov_files)
    check("provenance 逐文件通过", ok, True)
    check("provenance 覆盖 SHA256SUMS 与资产", len(calls), 2)
    check("provenance 命令绑定 repo/workflow/ref/digest",
          all("--repo" in cmd and "o/r" in cmd and "--signer-workflow" in cmd
              and "o/r/.github/workflows/release.yml" in cmd
              and "--source-ref" in cmd and "refs/tags/v1.2.3" in cmd
              and "--source-digest" in cmd and commit in cmd for cmd in calls), True)
    check("provenance 要求 SLSA v1 与托管 runner",
          all("--predicate-type" in cmd and PROVENANCE_PREDICATE in cmd
              and "--deny-self-hosted-runners" in cmd for cmd in calls), True)
    check("provenance 传给 gh 的资产路径是绝对路径",
          all(pathlib.Path(cmd[0]).is_absolute() for cmd in calls), True)
    check("provenance 输出汇总", any("provenance" in line and "2 个文件" in line for line in lines),
          True)
    ok, lines, calls = provenance_case(prov_files, fail_name="a.tar.gz")
    check("任一文件 provenance 失败则整体判红", ok, False)
    check("provenance 失败点名文件", any("FAIL provenance a.tar.gz" in line for line in lines),
          True)
    check("provenance 失败仍检查其余文件", len(calls), 2)
    ok, lines, calls = provenance_case({"SHA256SUMS": b"sums", "-a.tar.gz": b"alpha"})
    check("provenance 拒绝 '-' 开头文件名", ok, False)
    check("provenance '-' 开头文件名不调用 gh", len(calls), 0)
    check("provenance '-' 开头文件名点名",
          any("不能以 '-' 开头" in line for line in lines), True)
    check("provenance 非法 digest 判红", provenance_case(prov_files, source_digest="abc")[0], False)
    check("provenance 非 tag ref 判红",
          provenance_case(prov_files, source_ref="refs/heads/main")[0], False)
    check("provenance workflow 不属于 repo 判红",
          provenance_case(prov_files, workflow="x/y/.github/workflows/release.yml")[0], False)
    check("provenance 缺 SHA256SUMS 判红",
          provenance_case({"a.tar.gz": b"alpha"})[0], False)
    check("provenance 只有 SHA256SUMS 判红",
          provenance_case({"SHA256SUMS": b"sums"})[0], False)
    with tempfile.TemporaryDirectory(prefix="release-provenance-empty-") as tmp:
        check("provenance 目录缺失判红",
              verify_provenance(pathlib.Path(tmp) / "missing", "o/r",
                                "o/r/.github/workflows/release.yml",
                                "refs/tags/v1.2.3", commit)[0], False)

    with tempfile.TemporaryDirectory(prefix="release-provenance-offline-") as tmp:
        root = pathlib.Path(tmp)
        assets = root / "dist"
        assets.mkdir()
        for name, body in prov_files.items():
            (assets / name).write_bytes(body)
        bundles = root / "bundles"
        bundles.mkdir()
        for name, body in prov_files.items():
            digest = hashlib.sha256(body).hexdigest()
            (bundles / f"sha256-{digest}.jsonl").write_text("{}\n", encoding="utf-8")
        trusted = root / "trusted_root.jsonl"
        trusted.write_text('{"mediaType":"application/vnd.dev.sigstore.trustedroot+json;version=0.1"}\n',
                           encoding="utf-8")
        calls: list[list[str]] = []

        def offline_run(cmd: list[str]) -> tuple[int, str]:
            calls.append(cmd)
            return 0, ""

        ok, lines = verify_provenance(assets, "o/r", "o/r/.github/workflows/release.yml",
                                      "refs/tags/v1.2.3", commit, runner=offline_run,
                                      bundle_dir=bundles, trusted_root=trusted)
        check("provenance 离线 bundle 验签通过", ok, True)
        check("provenance 离线验签带 --bundle/--custom-trusted-root",
              all("--bundle" in cmd and "--custom-trusted-root" in cmd for cmd in calls)
              and len(calls) == 2, True)
        check("provenance 离线验签仍绑定 repo/ref/digest",
              all("--repo" in cmd and "--source-ref" in cmd and commit in cmd for cmd in calls), True)
        missing_dir = root / "empty-bundles"
        missing_dir.mkdir()
        ok, lines = verify_provenance(assets, "o/r", "o/r/.github/workflows/release.yml",
                                      "refs/tags/v1.2.3", commit, runner=offline_run,
                                      bundle_dir=missing_dir, trusted_root=trusted)
        check("缺离线 bundle 判红", ok, False)
        check("缺离线 bundle 不调用 gh",
              any("缺离线 bundle" in line for line in lines), True)
        check("离线验签只给一半参数判红",
              verify_provenance(assets, "o/r", "o/r/.github/workflows/release.yml",
                                "refs/tags/v1.2.3", commit, runner=offline_run,
                                bundle_dir=bundles)[0], False)
        check("离线 trusted-root 为空判红",
              verify_provenance(assets, "o/r", "o/r/.github/workflows/release.yml",
                                "refs/tags/v1.2.3", commit, runner=offline_run,
                                bundle_dir=bundles, trusted_root=root / "missing.jsonl")[0], False)

        downloads = root / "downloads"
        dl_calls: list[tuple[list[str], str]] = []

        def fake_download(cmd: list[str], cwd: str) -> tuple[int, str]:
            dl_calls.append((cmd, cwd))
            digest = hashlib.sha256(pathlib.Path(cmd[0]).read_bytes()).hexdigest()
            (pathlib.Path(cwd) / f"sha256-{digest}.jsonl").write_text('{"bundle":true}\n',
                                                                      encoding="utf-8")
            return 0, ""

        ok, lines = download_provenance_bundles(assets, "o/r", downloads, runner=fake_download)
        check("provenance-bundles 逐文件下载", ok, True)
        check("provenance-bundles 调对目录与 predicate",
              len(dl_calls) == 2 and all("--predicate-type" in cmd and PROVENANCE_PREDICATE in cmd
                                         and "--repo" in cmd and pathlib.Path(cmd[0]).is_absolute()
                                         for cmd, _ in dl_calls)
              and all(cwd == str(downloads) for _, cwd in dl_calls), True)
        check("provenance-bundles 产出两个 bundle",
              len(list(downloads.glob("*.jsonl"))) == 2, True)

        def fail_download(cmd: list[str], cwd: str) -> tuple[int, str]:
            return 1, "no attestations found"

        check("下载 bundle 失败判红",
              download_provenance_bundles(assets, "o/r", root / "bad", runner=fail_download)[0], False)
        check("下载 bundle 空目录判红",
              download_provenance_bundles(assets, "o/r", root / "empty-out",
                                          runner=lambda cmd, cwd: (0, ""))[0], False)

        ok, lines = export_trusted_root(root / "root.jsonl",
                                        runner=lambda: (0, '{"mediaType":"trustedroot"}\n'))
        check("导出 trusted root 成功", ok, True)
        check("trusted root 落盘内容正确",
              (root / "root.jsonl").read_text(encoding="utf-8").startswith('{"mediaType"'), True)
        check("trusted root 失败判红",
              export_trusted_root(root / "root2.jsonl", runner=lambda: (1, "network down"))[0], False)
        check("trusted root 非 JSONL 判红",
              export_trusted_root(root / "root3.jsonl", runner=lambda: (0, "not json"))[0], False)

    def assets_case(files: dict[str, bytes], manifest_text: str | None = None) -> tuple[bool, list[str]]:
        with tempfile.TemporaryDirectory(prefix="release-verify-") as tmp:
            root = pathlib.Path(tmp)
            for name, body in files.items():
                (root / name).write_bytes(body)
            if manifest_text is None:
                lines_out = []
                for name in sorted(files):
                    digest = hashlib.sha256(files[name]).hexdigest()
                    lines_out.append(f"{digest}  {name}")
                manifest_text = "\n".join(lines_out) + "\n"
            (root / "SHA256SUMS").write_text(manifest_text, encoding="utf-8")
            return verify_assets(root)

    good = {"a.tar.gz": b"alpha", "b.zip": b"beta"}
    check("资产与清单一致通过", assets_case(good)[0], True)
    bad_digest = "\n".join([
        f"{'0' * 64}  a.tar.gz",
        f"{hashlib.sha256(b'beta').hexdigest()}  b.zip",
    ]) + "\n"
    check("摘要不符判红", assets_case(good, bad_digest)[0], False)
    only_a = f"{hashlib.sha256(b'alpha').hexdigest()}  a.tar.gz\n"
    check("漏列目录文件判红", assets_case(good, only_a)[0], False)
    extra = "\n".join([
        f"{hashlib.sha256(b'alpha').hexdigest()}  a.tar.gz",
        f"{hashlib.sha256(b'beta').hexdigest()}  b.zip",
        f"{hashlib.sha256(b'x').hexdigest()}  ghost.tar.gz",
    ]) + "\n"
    check("清单列了不存在文件判红", assets_case(good, extra)[0], False)
    check("清单空判红", assets_case(good, "")[0], False)
    dup = "\n".join([
        f"{hashlib.sha256(b'alpha').hexdigest()}  a.tar.gz",
        f"{hashlib.sha256(b'alpha').hexdigest()}  a.tar.gz",
        f"{hashlib.sha256(b'beta').hexdigest()}  b.zip",
    ]) + "\n"
    check("重复条目判红", assets_case(good, dup)[0], False)
    unsafe = "\n".join([
        f"{hashlib.sha256(b'alpha').hexdigest()}  ../a.tar.gz",
        f"{hashlib.sha256(b'beta').hexdigest()}  b.zip",
    ]) + "\n"
    check("路径穿越判红", assets_case(good, unsafe)[0], False)
    check("格式坏行判红", assets_case(good, "not a checksum\n")[0], False)
    with tempfile.TemporaryDirectory(prefix="release-verify-empty-") as tmp:
        check("目录缺失清单判红", verify_assets(pathlib.Path(tmp) / "missing")[0], False)
    with tempfile.TemporaryDirectory(prefix="release-verify-manifest-link-") as tmp:
        root = pathlib.Path(tmp)
        (root / "a.tar.gz").write_bytes(b"alpha")
        manifest = root / "SHA256SUMS"
        manifest.write_text(f"{hashlib.sha256(b'alpha').hexdigest()}  a.tar.gz\n",
                            encoding="utf-8")
        real_is_symlink = pathlib.Path.is_symlink
        from unittest import mock
        with mock.patch.object(pathlib.Path, "is_symlink",
                               lambda p: p == manifest or real_is_symlink(p)):
            ok_link, lines_link = verify_assets(root)
        check("SHA256SUMS 符号链接判红", ok_link, False)
        check("SHA256SUMS 符号链接点名", any("符号链接" in line for line in lines_link), True)

    print(f"release_verify self-test: {passed}/{total} passed")
    return 0 if passed == total else 1


def main(argv: list[str]) -> int:
    for stream in (sys.stdout, sys.stderr):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8", errors="replace")
    if "--self-test" in argv:
        return self_test()
    if not argv or "-h" in argv or "--help" in argv:
        return _usage()
    cmd = argv[0]
    if cmd == "tagname":
        try:
            ok, lines = verify_tag_name(_value(argv, "--tag"), _value(argv, "--version"))
        except SystemExit as exc:
            print(f"FAIL {exc}")
            return 2
        for line in lines:
            print(line)
        return 0 if ok else 1
    try:
        if cmd == "tag":
            ok, lines = verify_tag(
                _value(argv, "--repo"), _value(argv, "--tag"),
                expect_commit=_value(argv, "--expect-commit"),
                allow_unsigned="--allow-unsigned" in argv,
            )
        elif cmd == "assets":
            ok, lines = verify_assets(pathlib.Path(_value(argv, "--dir")))
        elif cmd == "provenance":
            bundle_dir = _value(argv, "--bundle-dir")
            trusted_root = _value(argv, "--trusted-root")
            ok, lines = verify_provenance(
                pathlib.Path(_value(argv, "--dir")),
                _value(argv, "--repo"),
                _value(argv, "--workflow"),
                _value(argv, "--source-ref"),
                _value(argv, "--source-digest"),
                bundle_dir=pathlib.Path(bundle_dir) if bundle_dir else None,
                trusted_root=pathlib.Path(trusted_root) if trusted_root else None,
            )
        elif cmd == "provenance-bundles":
            ok, lines = download_provenance_bundles(
                pathlib.Path(_value(argv, "--dir")),
                _value(argv, "--repo"),
                pathlib.Path(_value(argv, "--bundle-dir")),
            )
        elif cmd == "provenance-root":
            ok, lines = export_trusted_root(pathlib.Path(_value(argv, "--out")))
        else:
            return _usage()
    except SystemExit as exc:
        print(f"FAIL {exc}")
        return 2
    for line in lines:
        print(line)
    return 0 if ok else 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))