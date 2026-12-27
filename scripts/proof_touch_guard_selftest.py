"""proof_touch_guard 的自测套件（通过注入的被测主模块运行）。"""

from __future__ import annotations

import contextlib
import json
import os
import pathlib
import subprocess
import sys
import tempfile


def run_selftest(api):
    GuardError = api.GuardError
    run_check = api.run_check
    verify_log = api.verify_log
    verify_surface = api.verify_surface
    passed, failed = 0, []

    def ok(name: str, cond: bool) -> None:
        nonlocal passed
        if cond:
            passed += 1
        else:
            failed.append(name)

    def git(root: pathlib.Path, *args: str) -> subprocess.CompletedProcess:
        env = {**os.environ, "GIT_TERMINAL_PROMPT": "0", "LC_ALL": "C"}
        no_hooks = f"core.hooksPath={root / '.no-hooks'}"
        return subprocess.run(["git", "-C", str(root), "-c", no_hooks, *args],
                              stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env)

    with tempfile.TemporaryDirectory(prefix="proof-touch-selftest-") as td:
        root = pathlib.Path(td) / "repo"
        root.mkdir()
        files = {
            ".github/proof-touch-protected.txt":
                "[common]\nscripts/proof_touch_guard.py\n"
                "scripts/mutants/scripts__proof_touch_guard.py.json\n"
                ".github/proof-touch-protected.txt\n.github/proof-developers.txt\n\n"
                "[lean]\nlean/**\nscripts/lean_*.py\n\n"
                "[verus]\nverus/**\nscripts/verify.py\nscripts/check_k3_impl.py\n\n"
                "[kani]\ncrates/trit-core/kani/**\nscripts/verify.py\n",
            ".github/proof-developers.txt": "# dev list\nbfxh bfxh@users.noreply.github.com\n",
            "lean/Proof.lean": "theorem proof_ok : True := trivial\n",
            "verus/src/k3.rs": "// verus proof placeholder\n",
            "crates/trit-core/kani/proofs.rs": "// kani harness placeholder\n",
            "scripts/proof_touch_guard.py": "# guard placeholder\n",
            "scripts/mutants/scripts__proof_touch_guard.py.json": "[]\n",
            "scripts/lean_other.py": "print('x')\n",
            "scripts/verify.py": "print('verify')\n",
            "scripts/check_k3_impl.py": "print('sync')\n",
            "notes.txt": "outside protected surface\n",
        }
        for rel, text in files.items():
            path = root / rel
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
        git(root, "init", "-q")
        for key, value in (("core.autocrlf", "false"), ("user.name", "bfxh"),
                           ("user.email", "bfxh@users.noreply.github.com"), ("commit.gpgsign", "false")):
            git(root, "config", key, value)
        git(root, "add", ".")
        ok("自测仓库初始提交", git(root, "commit", "-q", "-m", "base").returncode == 0)
        base = git(root, "rev-parse", "HEAD").stdout.decode().strip()
        log, alert, summary = root / "audit.jsonl", root / "alert.json", root / "summary.md"
        env = {"PROOF_TOUCH_ACTOR": "", "PROOF_TOUCH_DEV_REASON": "",
               "LEAN_TOUCH_ACTOR": "", "LEAN_TOUCH_DEV_REASON": "", "GITHUB_ACTIONS": "false"}
        proof = root / "lean" / "Proof.lean"
        verus_file = root / "verus" / "src" / "k3.rs"
        kani_file = root / "crates" / "trit-core" / "kani" / "proofs.rs"
        guard_file = root / "scripts" / "proof_touch_guard.py"
        manifest = root / ".github" / "proof-touch-protected.txt"
        original_manifest = manifest.read_text(encoding="utf-8")

        def run(**kw):
            return run_check(root, log_arg=str(log), env=env, write_output=False, **kw)

        # 1 正向：全部三类证明面未触碰
        r = run(base_arg=base, alert_arg=str(alert), step_summary_arg=str(summary), domain="all")
        ok("正向：未触碰收据（all）", r["exit_code"] == 0 and r["verdict"] == "UNTOUCHED"
           and r["domain"] == "all" and r["surface_digest_base"] == r["surface_digest_now"]
           and verify_log(log)[0] == [] and verify_log(log)[2] == 1)
        # 2 反向：未授权改 Lean
        proof.write_text("-- touched\n" + files["lean/Proof.lean"], encoding="utf-8")
        r = run(base_arg=base, alert_arg=str(alert), step_summary_arg=str(summary))
        ok("反向：未授权修改 Lean", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH"
           and [c["path"] for c in r["changed"]] == ["lean/Proof.lean"]
           and json.loads(alert.read_text(encoding="utf-8"))["authorized"] is False
           and json.loads(alert.read_text(encoding="utf-8"))["domain"] == "all"
           and verify_log(log)[0] == [] and verify_log(log)[2] == 2)
        proof.write_text(files["lean/Proof.lean"], encoding="utf-8")
        # 3 反向：未授权改 Verus / Kani 也进入同一判定、日志与告警
        verus_file.write_text("// touched\n" + files["verus/src/k3.rs"], encoding="utf-8")
        r = run(base_arg=base, alert_arg=str(alert))
        ok("反向：未授权修改 Verus", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH"
           and [c["path"] for c in r["changed"]] == ["verus/src/k3.rs"])
        verus_file.write_text(files["verus/src/k3.rs"], encoding="utf-8")
        kani_file.write_text("// touched\n" + files["crates/trit-core/kani/proofs.rs"], encoding="utf-8")
        r = run(base_arg=base, alert_arg=str(alert))
        ok("反向：未授权修改 Kani", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH"
           and [c["path"] for c in r["changed"]] == ["crates/trit-core/kani/proofs.rs"])
        # 4 域隔离：kani 改动在 lean / verus 域不可见，在 kani 域可见
        r_lean = run(base_arg=base, domain="lean")
        r_verus = run(base_arg=base, domain="verus")
        r_kani = run(base_arg=base, domain="kani")
        ok("域隔离：kani 改动不污染 lean/verus 域", r_lean["verdict"] == "UNTOUCHED"
           and r_verus["verdict"] == "UNTOUCHED" and r_kani["verdict"] == "UNAUTHORIZED_TOUCH"
           and [c["path"] for c in r_kani["changed"]] == ["crates/trit-core/kani/proofs.rs"])
        kani_file.write_text(files["crates/trit-core/kani/proofs.rs"], encoding="utf-8")
        # 5 [common] 守卫自身改动在任何域都算触碰（防改守卫失明）
        guard_file.write_text("# guard touched\n" + files["scripts/proof_touch_guard.py"], encoding="utf-8")
        r_lean = run(base_arg=base, domain="lean")
        r_kani = run(base_arg=base, domain="kani")
        ok("公共段：改守卫在 lean/kani 域均被看见", r_lean["exit_code"] == 1
           and r_kani["exit_code"] == 1
           and [c["path"] for c in r_lean["changed"]] == ["scripts/proof_touch_guard.py"]
           and [c["path"] for c in r_kani["changed"]] == ["scripts/proof_touch_guard.py"])
        guard_file.write_text(files["scripts/proof_touch_guard.py"], encoding="utf-8")
        # 6 反向：未跟踪新文件也算触碰（不看内容是什么）
        (root / "lean" / "Probe.lean").write_text("-- local probe\n", encoding="utf-8")
        r = run(base_arg=base)
        ok("反向：未跟踪新增", r["exit_code"] == 1
           and [(c["status"], c["path"]) for c in r["changed"]] == [("A", "lean/Probe.lean")])
        (root / "lean" / "Probe.lean").unlink()
        # 7 反向：删除受保护文件
        proof.unlink()
        r = run(base_arg=base)
        ok("反向：删除文件", r["exit_code"] == 1
           and [(c["status"], c["path"]) for c in r["changed"]] == [("D", "lean/Proof.lean")])
        git(root, "checkout", "--", "lean/Proof.lean")
        # 8 反向：改清单本身也算触碰；缺锚点段/缺自身保护则 fail-closed
        manifest.write_text(original_manifest + "\n# touched\n", encoding="utf-8")
        r = run(base_arg=base)
        ok("反向：改清单被识别", r["exit_code"] == 1
           and [c["path"] for c in r["changed"]] == [".github/proof-touch-protected.txt"])
        manifest.write_text(original_manifest.replace("[verus]\nverus/**\n", "[verus]\n"), encoding="utf-8")
        try:
            run(base_arg=base)
            ok("反向：缺 verus 锚点应抛错", False)
        except GuardError:
            ok("反向：缺 verus 锚点应抛错", True)
        manifest.write_text(original_manifest.replace(".github/proof-developers.txt\n", ""), encoding="utf-8")
        try:
            run(base_arg=base)
            ok("反向：缺自身保护应抛错", False)
        except GuardError:
            ok("反向：缺自身保护应抛错", True)
        manifest.write_text(original_manifest, encoding="utf-8")

        # 9 反向：开发者身份但没理由 ⇒ 仍拦（防「身份=自动放行」）
        proof.write_text("-- dev without reason\n" + files["lean/Proof.lean"], encoding="utf-8")
        r = run(base_arg=base, actor_arg="bfxh")
        ok("反向：开发者无理由仍拦", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH")
        # 10 反向：非白名单身份即使带理由也拦
        r = run(base_arg=base, actor_arg="some-ai-bot", reason_arg="想改证明")
        ok("反向：非白名单带理由仍拦", r["exit_code"] == 1 and r["verdict"] == "UNAUTHORIZED_TOUCH")
        # 11 加固后：白名单开发者 + 显式理由 ⇒ 放行但记成授权触碰，不伪装未触碰
        r = run(base_arg=base, actor_arg="bfxh", reason_arg="更新证明", alert_arg=str(alert))
        ok("加固后：授权放行留痕", r["exit_code"] == 0 and r["verdict"] == "DEVELOPER_AUTHORIZED_TOUCH"
           and "更新证明" in log.read_text(encoding="utf-8")
           and json.loads(alert.read_text(encoding="utf-8"))["authorized"] is True)
        # 12 加固后：授权改动提交后，相对新基准恢复未触碰
        proof.write_text("theorem proof_ok : True := trivial\n-- v2\n", encoding="utf-8")
        git(root, "add", "lean/Proof.lean")
        ok("加固后：提交授权改动", git(root, "commit", "-q", "-m", "dev proof change").returncode == 0)
        new_base = git(root, "rev-parse", "HEAD").stdout.decode().strip()
        r = run(base_arg=new_base)
        ok("加固后：新基准未触碰", r["exit_code"] == 0 and r["verdict"] == "UNTOUCHED")
        # 13 反向：staged 模式只看暂存区（未暂存脏改不误报；暂存改动会拦）
        proof.write_text("theorem proof_ok : True := trivial\n-- unstaged only\n", encoding="utf-8")
        ok("staged：未暂存不误报", run(base_arg="HEAD", staged=True)["exit_code"] == 0)
        git(root, "add", "lean/Proof.lean")
        r = run(base_arg="HEAD", staged=True)
        ok("staged：暂存改动被拦", r["exit_code"] == 1
           and [c["path"] for c in r["changed"]] == ["lean/Proof.lean"])
        git(root, "checkout", "HEAD", "--", "lean/Proof.lean")
        # 14 反向：日志被改/被截断均能抓到（头锚）；恢复后链仍完整
        raw = log.read_text(encoding="utf-8")
        log.write_text(raw.replace("更新证明", "更新证明(篡改)"), encoding="utf-8")
        ok("日志篡改被抓", bool(verify_log(log)[0]))
        log.write_text(raw, encoding="utf-8")
        log.write_text("".join(raw.splitlines(keepends=True)[:-1]), encoding="utf-8")
        ok("日志截断被头锚抓到", bool(verify_log(log)[0]))
        log.write_text(raw, encoding="utf-8")
        ok("日志恢复后校验通过", verify_log(log)[0] == [])
        # 15 清单体检：死条目判红，正常清单绿
        ok("清单体检正常", verify_surface(root) == 0)
        manifest.write_text(original_manifest + "\n[kani]\ncrates/trit-core/kani/NoSuchFile.rs\n", encoding="utf-8")
        git(root, "add", ".github/proof-touch-protected.txt")
        with contextlib.redirect_stderr(open(os.devnull, "w", encoding="utf-8")):
            ok("死条目清单体检判红", verify_surface(root) != 0)

    if failed:
        print(f"self-test: {passed}/{passed + len(failed)} passed", file=sys.stderr)
        for item in failed:
            print(f"SELF-TEST FAIL: {item}", file=sys.stderr)
        return 1
    print(f"self-test: {passed}/{passed} passed（正向 + 未授权增/删/改/未跟踪 + 三类证明域与隔离 + "
          "公共段守卫自身 + 清单缺锚点/失明 + 开发者无理由/非白名单 + 授权放行留痕 + "
          "提交后未触碰 + staged + 篡改/截断日志）")
    return 0
