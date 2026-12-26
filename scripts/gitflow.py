#!/usr/bin/env python3
"""gitflow：一句话把改动送达 GitHub——提交 / 推送 / 开 PR / 看 CI / 绿即合。

用法：
  python scripts/gitflow.py publish --title "标题" [--body-file 正文.md] --files a b c
                                     [--branch 分支名] [--base main] [--no-merge] [--dry-run]
  python scripts/gitflow.py secret-scan --files a b c
  python scripts/gitflow.py status
  python scripts/gitflow.py branch list|start <名>|sync|prune [--apply]
                                      |protect [--apply] [--dry-run] [--require-signed-commits]
                                      [--keep-server-switches]
  python scripts/gitflow.py worktree add|list|remove
  python scripts/gitflow.py pr triage|sync <n> [--dry-run]
  python scripts/gitflow.py stack [--repair [--apply]] | diagnose --pr <n> | flaky | dco | queue
  python scripts/gitflow.py merge <分支或 PR 号> [--wait-minutes N] [--auto-sync [--auto-sync-max N]]
                                     [--require-signed-tags] [--allow-protection-gap]
                                     （同仓同一时刻只让一个 merge 动主干；确实要并行才设
                                       TRIT_MERGE_ALLOW_CONCURRENT=1，锁落在 git-common-dir 下）
  python scripts/gitflow.py --self-test

为什么不是"git add -A"：
  开源仓库最怕把密钥/大文件/无关改动顺手提交。这里**必须显式点名文件**，
  提交前对内容做密钥扫描（sk-*、GitHub/Slack token、私钥头、AKIA…），命中就拒绝。
  没有任何路径会 force-push；`--dry-run` 只打印将执行的命令，不碰远端。

为什么 commit 前先问一次索引：
  改动可能已经在分支上提交过（`git reset --soft` 之后重来、或提交完又补了文件）。那时 `git commit`
  返回 1 是状态不是错误——判据落在 `git diff --cached --quiet` 的退出码上（那句输出是本地化的，
  认文字在中文/英文机器上必错一边），空就跳过 commit，推送与开 PR 照旧走。

调用方只需要说"提交"，由代理跑这条命令——用户不必自己敲 git/gh。
"""

from __future__ import annotations

import contextlib
import datetime
import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]

# 模式串在运行期拼接：本文件自己的源码里不许出现能被这些模式命中的字面量，
# 否则扫描器会把"它自己"判成泄密，工具就永远提交不了自己（自锁时真踩到过）。
SECRET_PATTERNS = [
    (re.compile("sk" + r"-[A-Za-z0-9]{16,}"), "OpenAI/DeepSeek 形状的 sk- 密钥"),
    (re.compile("gh" + r"p_[A-Za-z0-9]{36}"), "GitHub PAT"),
    (re.compile("AK" + r"IA[0-9A-Z]{16}"), "AWS access key"),
    (re.compile("xox" + r"[baprs]-[A-Za-z0-9-]{10,}"), "Slack token"),
    (re.compile(r"-----BEGIN " + r"[A-Z ]*PRIVATE KEY-----"), "私钥"),
]
ALLOW_MARKER = "secret-scan: allow"
SECRET_FILE_NAMES = {"credentials.json", "id_rsa", "id_ed25519", "id_dsa", ".npmrc", ".pypirc", "secrets.json", "secrets.yaml"}


# 纯判据在 merge_gate.py；按脚本同目录找，不依赖 cwd。
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import merge_gate  # noqa: E402

# 按职责分段装入同一模块命名空间：CLI 仍是单一入口，`--self-test` 对 globals() 的补丁也照旧生效。
_PARTS_DIR = pathlib.Path(__file__).resolve().parent / "gitflow_parts"
_PARTS = ("01_foundation.py", "02_branch_stack.py", "03_pr_publish.py", "04_watch_lock.py", "05_cli.py", "06_selftest_driver.py")
for _part in _PARTS:
    _part_path = _PARTS_DIR / _part
    exec(compile(_part_path.read_text(encoding="utf-8"), str(_part_path), "exec"), globals())
del _part, _part_path


def _install_selftest():
    def self_test() -> int:
        assert callable(_selftest_driver), "self_test driver 未装载"
        return _selftest_driver()
    return self_test
self_test = _install_selftest()

if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
