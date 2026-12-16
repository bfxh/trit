#!/usr/bin/env python3
"""发版一致性：版本号 ↔ 最新 tag ↔ CHANGELOG，缺一个就打 tag。

用法：
  python scripts/release.py check             # 只看，不一致就非零
  python scripts/release.py tag 0.13.0 [--apply] [--push] [--allow-unsigned]
  python scripts/release.py --self-test

口径：
  - 版本的唯一来源是根 `Cargo.toml` 的 `[workspace.package] version`；
  - 最新 tag 取 `git tag --sort=-v:refname` 的第一项（按版本序，不靠 describe）；
  - CHANGELOG 必须提到该版本号（或 `[Unreleased]` 非空，表示还没切版）；
  - `tag` 默认 dry-run；`--apply` 才建 tag；`--push` 才推远端；
  - **打的默认是签名附注 tag（`git tag -s`）**：这台机上签不了就**拒绝**，不静默退回 `-a`
    ——历史上每个 tag 都是 `-a` 打的，`required_signatures` 一开就是一把永远关不上的门。
    要有意留一个未签名 tag 得显式 `--allow-unsigned`，它会把代价打在输出里。
"""

from __future__ import annotations

import os
import pathlib
import re
import subprocess
import sys

_TOOLS = pathlib.Path(__file__).resolve().parents[1] / "tools"
if str(_TOOLS) not in sys.path:
    sys.path.append(os.path.abspath(_TOOLS))
import proc_tree  # noqa: E402  超时要连进程树一起收，见 docs/engineering/AGENT-STABILITY.md

ROOT = pathlib.Path(__file__).resolve().parents[1]
SEMVER = re.compile(r"^\d+\.\d+\.\d+([-+][0-9A-Za-z.-]+)?$")
WORKSPACE_VERSION = re.compile(r"(?m)^\[workspace\.package\][\s\S]*?^version\s*=\s*\"([^\"]+)\"")
SIGN_TIMEOUT_S = 60
SIGN_FIX = ("git config --global gpg.format ssh && "
            "git config --global user.signingkey ~/.ssh/id_ed25519")


def git(args: list[str], root: pathlib.Path) -> str:
    result = subprocess.run(
        ["git", *args], cwd=root, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
        text=True, encoding="utf-8", errors="replace",
    )
    return result.stdout.strip() if result.returncode == 0 else ""


def workspace_version(root: pathlib.Path) -> str:
    manifest = root / "Cargo.toml"
    if not manifest.is_file():
        return ""
    match = WORKSPACE_VERSION.search(manifest.read_text(encoding="utf-8"))
    return match.group(1) if match else ""


def latest_tag(root: pathlib.Path) -> str:
    """按**版本序**取最高 tag。

    不用 `git describe`：多个 tag 指向同一提交时它挑哪个不确定（自测里 v1.0.0 与 v1.2.3 同提交，describe 返回了 1.0.0）。
    """
    tags = git(["tag", "--sort=-v:refname"], root).splitlines()
    return tags[0].lstrip("v") if tags else ""


def changelog_mentions(root: pathlib.Path, version: str) -> tuple[bool, bool]:
    """(有该版本的段落, [Unreleased] 非空)。"""
    path = root / "CHANGELOG.md"
    if not path.is_file():
        return False, False
    text = path.read_text(encoding="utf-8")
    has_version = re.search(rf"(?m)^##\s*\[?{re.escape(version)}\]?\s*$", text) is not None
    unreleased = False
    match = re.search(r"(?ms)^##\s*\[Unreleased\].*?(?=^##\s|\Z)", text)
    if match:
        body = match.group(0).split("\n", 1)[-1]
        unreleased = any(line.strip() and not line.startswith("#") for line in body.splitlines())
    return has_version, unreleased


def check(root: pathlib.Path) -> list[str]:
    problems: list[str] = []
    version = workspace_version(root)
    if not version:
        return ["读不到 [workspace.package] version"]
    if not SEMVER.match(version):
        problems.append(f"版本号不是 semver：{version}")
    tag = latest_tag(root)
    if tag and tag != version:
        problems.append(f"最新 tag({tag}) 与工作区版本({version}) 不一致")
    if not tag:
        problems.append("仓库还没有任何 tag")
    has_version, unreleased = changelog_mentions(root, version)
    if not has_version and not unreleased:
        problems.append(f"CHANGELOG 既没有 [{version}] 段落，[Unreleased] 也是空的")
    return problems


def signing_config(root: pathlib.Path) -> dict:
    """签名相关的两条 git 配置读回来（读不到就是空串，不猜）。"""
    return {key: git(["config", "--get", key], root) for key in ("gpg.format", "user.signingkey")}


def key_file_present(cfg: dict) -> bool:
    """`gpg.format=ssh` 时 `user.signingkey` 是私钥**路径**；gpg 格式下它是 key id，不作文件判。"""
    if (cfg.get("gpg.format") or "gpg").strip().lower() != "ssh":
        return True
    key = (cfg.get("user.signingkey") or "").strip()
    return pathlib.Path(os.path.expanduser(key)).is_file() if key else True


def signing_problems(cfg: dict, key_ok: bool = True) -> list[str]:
    """能不能签：判据是纯函数，不碰 gpg 也不碰密钥文件。

    为什么不直接跑 `git tag -s` 试：这台机上 `gpg.format` 没配就是 gpg，而 gpg-agent 挂着
    陈旧锁 ⇒ 命令**不返回**。发布命令卡死比拒绝更难查，所以先把能静态判的判掉。
    """
    if not (cfg.get("user.signingkey") or "").strip():
        return [f"没配 user.signingkey ⇒ `git tag -s` 无从签名（ssh 口径：{SIGN_FIX}）"]
    if not key_ok:
        return [f"gpg.format=ssh 但私钥文件不存在：{cfg.get('user.signingkey')}"
                "（改指到真实私钥，或 `ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519`）"]
    return []


def tag_command(version: str, sign: bool) -> list[str]:
    return ["git", "tag", "-s" if sign else "-a", f"v{version}", "-m", f"v{version}"]


def sign_timeout(sign: bool):
    """签名这一步必须有超时：这一句不返回时，卡死的发布比拒绝更难查。"""
    return SIGN_TIMEOUT_S if sign else None


def make_tag(root: pathlib.Path, version: str, apply: bool, push: bool,
             sign: bool = True, cfg: dict | None = None) -> int:
    if not SEMVER.match(version):
        print(f"拒绝：版本号不是 semver：{version}")
        return 2
    current = workspace_version(root)
    if current and current != version:
        print(f"拒绝：Cargo.toml 里是 {current}，要打的 tag 是 {version}（先改版本号）")
        return 2
    if git(["rev-parse", "--verify", f"refs/tags/v{version}"], root):
        print(f"拒绝：tag v{version} 已存在")
        return 2
    has_version, unreleased = changelog_mentions(root, version)
    if not has_version and not unreleased:
        print(f"拒绝：CHANGELOG 没有 [{version}]，[Unreleased] 也是空的")
        return 2
    blocked: list[str] = []
    if sign:
        resolved = cfg if cfg is not None else signing_config(root)
        blocked = signing_problems(resolved, key_file_present(resolved))
        if blocked and apply:
            for problem in blocked:
                print(f"拒绝：{problem}")
            print("      有意打一个未签名 tag 才加 --allow-unsigned；开了 required_signatures 之后"
                  "它会过不了合并门（见 docs/engineering/AUTO-UPDATE.md §4）")
            return 2
    steps = [(tag_command(version, sign), sign_timeout(sign))]
    if push:
        steps.append((["git", "push", "origin", f"v{version}"], None))
    if not apply:
        print("dry-run：将执行")
        for command, _ in steps:
            print("  " + " ".join(command))
        print("  签名：" + ("git tag -s（附注 + 签名）" if sign else "未签名（--allow-unsigned）"))
        for problem in blocked:
            print(f"  注意：{problem} ⇒ --apply 会被拒")
        return 0
    for command, timeout in steps:
        try:
            result = proc_tree.run(
                command, cwd=root, timeout=timeout, stdin=subprocess.DEVNULL,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                text=True, encoding="utf-8", errors="replace",
            )
        except subprocess.TimeoutExpired:
            print(f"拒绝：{' '.join(command[:3])} 卡了 {timeout}s 没返回 ⇒ 已连进程树一起终止，tag 没建")
            print(f"      gpg-agent 挂锁就是这个形状；改用 ssh 签名：{SIGN_FIX}")
            return 1
        print(f"$ {' '.join(command[:3])} … rc={result.returncode}")
        if result.returncode != 0:
            print(result.stdout[-800:])
            return 1
    print(f"已创建{'已签名' if sign else '未签名'} tag v{version}"
          + (" 并推送" if push else "（未推送；要推加 --push）"))
    return 0


def self_test() -> int:
    failures: list[str] = []
    total: list[int] = [0]

    def expect(name: str, actual, expected) -> None:
        total[0] += 1
        if actual != expected:
            failures.append(name)
            print(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    import contextlib
    import io
    import tempfile

    def expect_refuse(name: str, box_root: pathlib.Path, version: str, want: str) -> None:
        """拒绝必须连原因一起判：只判 rc=2 时，后一道门（比如没配密钥）会替前一道门顶绿。"""
        sink = io.StringIO()
        with contextlib.redirect_stdout(sink):
            rc = make_tag(box_root, version, apply=True, push=False)
        expect(name, (rc, want in sink.getvalue()), (2, True))

    expect("没配 signingkey ⇒ 判出不签名",
           any("signingkey" in p for p in signing_problems({"gpg.format": "ssh", "user.signingkey": ""})),
           True)
    expect("ssh 格式但私钥文件不存在 ⇒ 点名",
           any("私钥文件不存在" in p
               for p in signing_problems({"gpg.format": "ssh", "user.signingkey": "x"}, key_ok=False)),
           True)
    expect("配好私钥 ⇒ 无问题",
           signing_problems({"gpg.format": "ssh", "user.signingkey": "x"}, key_ok=True), [])
    expect("默认的命令是签名 tag", tag_command("1.2.3", True),
           ["git", "tag", "-s", "v1.2.3", "-m", "v1.2.3"])
    expect("显式退路才允许 -a", tag_command("1.2.3", False),
           ["git", "tag", "-a", "v1.2.3", "-m", "v1.2.3"])
    expect("签名这步必须有超时", (sign_timeout(True), sign_timeout(False)), (SIGN_TIMEOUT_S, None))
    expect("ssh 口径下私钥文件不存在 ⇒ 判不可签",
           key_file_present({"gpg.format": "ssh",
                             "user.signingkey": str(pathlib.Path(tempfile.gettempdir()) / "trit-无此钥匙")}),
           False)
    expect("gpg 口径下 signingkey 是 key id，不作文件判",
           key_file_present({"gpg.format": "gpg", "user.signingkey": "ABC123DEF"}), True)

    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        (root / "Cargo.toml").write_text(
            '[workspace]\nmembers = []\n\n[workspace.package]\nversion = "1.2.3"\n', encoding="utf-8"
        )
        (root / "CHANGELOG.md").write_text("# Changelog\n\n## [Unreleased]\n\n- 一条真实改动\n", encoding="utf-8")
        expect("解析工作区版本", workspace_version(root), "1.2.3")
        subprocess.run(["git", "init", "-q"], cwd=root)
        subprocess.run(["git", "config", "user.email", "t@example.com"], cwd=root)
        subprocess.run(["git", "config", "user.name", "t"], cwd=root)
        problems = check(root)
        expect("没 tag 会被指出", any("还没有任何 tag" in p for p in problems), True)
        expect("[Unreleased] 非空则不要求版本段落", any("CHANGELOG" in p for p in problems), False)

        subprocess.run(["git", "add", "-A"], cwd=root)
        subprocess.run(["git", "commit", "-qm", "init"], cwd=root)
        subprocess.run(["git", "tag", "-a", "v1.0.0", "-m", "v1.0.0"], cwd=root)
        problems = check(root)
        expect("tag 落后于版本会被指出", any("不一致" in p for p in problems), True)

        expect("dry-run 不建 tag", make_tag(root, "1.2.3", apply=False, push=False), 0)
        expect("dry-run 后没有新 tag", git(["tag", "-l", "v1.2.3"], root), "")
        expect_refuse("版本号不是 semver ⇒ 拒绝且点名格式", root, "1.2", "版本号不是 semver")
        expect_refuse("版本与 Cargo.toml 不符 ⇒ 拒绝且点名版本", root, "9.9.9", "Cargo.toml 里是")
        # 没密钥时必须拒绝，而且**不许**留下半个 tag 或静默降级成 -a
        expect("签不了名时 --apply 拒绝",
               make_tag(root, "1.2.3", apply=True, push=False,
                        cfg={"gpg.format": "ssh", "user.signingkey": ""}), 2)
        expect("拒绝时没建出 tag", git(["tag", "-l", "v1.2.3"], root), "")
        (root / "CHANGELOG.md").write_text("# Changelog\n\n## [1.2.3]\n\n- 发版\n", encoding="utf-8")
        sign_ok = subprocess.run(
            ["ssh-keygen", "-t", "ed25519", "-N", "", "-f", str(root / "signkey"), "-q",
             "-C", "t@example.com"], stdin=subprocess.DEVNULL).returncode == 0
        if sign_ok:
            subprocess.run(["git", "config", "gpg.format", "ssh"], cwd=root)
            subprocess.run(["git", "config", "user.signingkey",
                            str(root / "signkey").replace("\\", "/")], cwd=root)
        else:
            print("注意：本机没有 ssh-keygen ⇒ 真实签名这步按未签名路径跑（判据仍由纯函数钉住）")
        expect("--apply 建 tag", make_tag(root, "1.2.3", apply=True, push=False, sign=sign_ok), 0)
        expect("tag 真的存在", git(["tag", "-l", "v1.2.3"], root), "v1.2.3")
        if sign_ok:
            expect("默认打出来的 tag 带签名块",
                   "BEGIN SSH SIGNATURE" in git(["cat-file", "tag", "v1.2.3"], root), True)
            subprocess.run(["git", "tag", "-d", "v1.2.3"], cwd=root)
            expect("--allow-unsigned 退回附注 tag",
                   make_tag(root, "1.2.3", apply=True, push=False, sign=False), 0)
            expect("退路打的 tag 里没有签名块",
                   "BEGIN SSH SIGNATURE" in git(["cat-file", "tag", "v1.2.3"], root), False)
        expect("重复打 tag 被拒", make_tag(root, "1.2.3", apply=True, push=False, sign=sign_ok), 2)
        expect("打完后 check 通过", check(root), [])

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
    command = argv[0] if argv else "check"
    if command == "check":
        problems = check(root)
        for problem in problems:
            print(f"- {problem}")
        print("发版一致性：OK" if not problems else f"发版一致性：{len(problems)} 项不一致")
        return 0 if not problems else 1
    if command == "tag":
        rest = [a for a in argv[1:] if not a.startswith("--")]
        if not rest:
            print("用法：release.py tag <版本> [--apply] [--push] [--allow-unsigned]")
            return 2
        return make_tag(root, rest[0], "--apply" in argv, "--push" in argv,
                        sign="--allow-unsigned" not in argv)
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
