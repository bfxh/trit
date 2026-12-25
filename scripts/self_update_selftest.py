#!/usr/bin/env python3
"""self_update 自测套件：基础链路、门与 apply 场景；分片共享判定夹具。"""

from __future__ import annotations

import io
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile


def _bind(api) -> None:
    for _name, _value in api.items():
        if not _name.startswith("__"):
            globals()[_name] = _value


def run_selftest(api) -> int:
    _bind(api)
    total, failures = 0, []

    def check_at(name: str, actual, expected) -> None:
        nonlocal total
        total += 1
        if actual != expected:
            failures.append(name)
            say(f"FAIL {name}：期望 {expected!r}，实际 {actual!r}")

    def run_main(args: list[str]) -> tuple[int, str]:
        buf = io.StringIO()
        saved = sys.stdout
        sys.stdout = buf
        try:
            rc = main(args)
        finally:
            sys.stdout = saved
        return rc, buf.getvalue()

    def sh(root: pathlib.Path, *args: str) -> None:
        proc = subprocess.run(["git", "-C", str(root), *args],
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if proc.returncode != 0:
            raise RuntimeError(f"git {' '.join(args)}: {proc.stdout.decode('utf-8', 'replace')}")

    def mk_repo(path: pathlib.Path) -> None:
        path.mkdir(parents=True, exist_ok=True)
        sh(path, "init", "-q")
        sh(path, "checkout", "-q", "-b", "main")
        sh(path, "config", "user.email", "t@t")
        sh(path, "config", "user.name", "t")
        (path / "README.md").write_text("base\n", encoding="utf-8")
        sh(path, "add", "README.md")
        sh(path, "commit", "-q", "-m", "base")

    def with_remote(path: pathlib.Path, remote: pathlib.Path) -> None:
        remote.mkdir(parents=True, exist_ok=True)
        sh(remote, "init", "-q", "--bare")
        sh(path, "remote", "add", "origin", str(remote))
        sh(path, "push", "-q", "-u", "origin", "main")

    with tempfile.TemporaryDirectory() as tmp:
        tmp = pathlib.Path(tmp)
        os.environ["TRIT_AUDIT_ROOT"] = str(tmp / "audit")
        ws, remote = tmp / "ws", tmp / "remote.git"
        mk_repo(ws)
        with_remote(ws, remote)
        before = git(ws, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws)])
        check_at("干净且最新 ⇒ 绿", rc, 0)
        check_at("check() 直连：干净最新 ⇒ rc0", check(ws, True, "main")[0], 0)
        check_at("最新明说", "已是最新" in out, True)
        check_at("无门空集明说（不是绿）", "门：无" in out, True)
        check_at("零写入自证在输出里", "零写入自证" in out, True)
        check_at("干净树 status 前后一致", git(ws, "status", "--porcelain")[1], before)

        (ws / "dirty.txt").write_text("x", encoding="utf-8")
        dirty_before = git(ws, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws)])
        check_at("脏树 ⇒ 红", rc, 1)
        check_at("脏条目点名", ("脏工作区" in out, "dirty.txt" in out), (True, True))
        check_at("脏树零改动（逐字节）", git(ws, "status", "--porcelain")[1], dirty_before)
        (ws / "dirty.txt").unlink()

        clone2 = tmp / "clone2"
        sh(tmp, "clone", "-q", str(remote), str(clone2))
        sh(clone2, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone2, "config", "user.email", "t@t")
        sh(clone2, "config", "user.name", "t")
        (clone2 / "next.txt").write_text("next\n", encoding="utf-8")
        sh(clone2, "add", "next.txt")
        sh(clone2, "commit", "-q", "-m", "next")
        sh(clone2, "push", "-q", "origin", "main")
        rc, out = run_main(["--check", "--repo-root", str(ws)])
        check_at("落后可快进 ⇒ 绿并明说", (rc, "可快进" in out), (0, True))

        # --preview：快进前把新树物化到仓库外副本跑门（仓库零写入）。判据用真 test_surface：
        # 载荷加一个没登记的 script/foo.py ⇒ 新树红；当前树（没有 foo.py）仍绿。
        ws_prev, remote_prev = tmp / "ws_prev", tmp / "remote_prev.git"
        mk_repo(ws_prev)
        (ws_prev / "scripts").mkdir()
        for name in ("test_surface.py", "rust_lex.py"):
            shutil.copy2(pathlib.Path(__file__).resolve().parents[1] / "scripts" / name, ws_prev / "scripts" / name)
        (ws_prev / "scripts" / "test_surface_baseline.json").write_text(
            '{"script/test_surface.py": 1, "script/rust_lex.py": 0}\n', encoding="utf-8")
        sh(ws_prev, "add", "-A")
        sh(ws_prev, "commit", "-q", "-m", "gate")
        with_remote(ws_prev, remote_prev)
        clone_prev = tmp / "clone_prev"
        sh(tmp, "clone", "-q", str(remote_prev), str(clone_prev))
        sh(clone_prev, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone_prev, "config", "user.email", "t@t")
        sh(clone_prev, "config", "user.name", "t")
        (clone_prev / "scripts" / "foo.py").write_text("def test_foo():\n    assert 1 == 1\n",
                                                       encoding="utf-8")
        sh(clone_prev, "add", "-A")
        sh(clone_prev, "commit", "-q", "-m", "unregistered")
        sh(clone_prev, "push", "-q", "origin", "main")
        before_prev = git(ws_prev, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--repo-root", str(ws_prev)])
        check_at("预览：不带 --preview 时不审新树", (rc, "预览" in out), (0, False))
        rc, out = run_main(["--check", "--preview", "--repo-root", str(ws_prev)])
        check_at("预览：新树门红 ⇒ rc1 并点名原因",
                 (rc, "预览红" in out, "test_surface" in out), (1, True, True))
        check_at("预览：零写入（status 前后一致）",
                 git(ws_prev, "status", "--porcelain")[1], before_prev)

        (ws / "local.txt").write_text("local\n", encoding="utf-8")
        sh(ws, "add", "local.txt")
        sh(ws, "commit", "-q", "-m", "local")
        rc, out = run_main(["--check", "--repo-root", str(ws)])
        check_at("分叉 ⇒ 红", rc, 1)
        check_at("分叉打印旧/新/分叉点",
                 ("分叉" in out, "旧 SHA" in out, "分叉点" in out), (True, True, True))

        sh(ws, "checkout", "-q", "--detach")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws)])
        check_at("detached ⇒ 红", (rc, "detached" in out), (1, True))
        sh(ws, "checkout", "-q", "main")

        rc, _ = run_main(["--repo-root", str(ws)])
        check_at("不带 --check/--apply 给用法 ⇒ rc2", rc, 2)

        ws5, remote5 = tmp / "ws5", tmp / "remote5.git"
        mk_repo(ws5)
        with_remote(ws5, remote5)
        clone5 = tmp / "clone5"
        sh(tmp, "clone", "-q", str(remote5), str(clone5))
        sh(clone5, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone5, "config", "user.email", "t@t")
        sh(clone5, "config", "user.name", "t")
        (clone5 / "next5.txt").write_text("next5\n", encoding="utf-8")
        sh(clone5, "add", "next5.txt")
        sh(clone5, "commit", "-q", "-m", "next5")
        sh(clone5, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--repo-root", str(ws5)])
        check_at("apply 可快进 ⇒ rc0", rc, 0)
        check_at("apply 真落地（HEAD == origin）",
                 git(ws5, "rev-parse", "HEAD")[1].strip(),
                 git(ws5, "rev-parse", "origin/main")[1].strip())
        check_at("apply 后文件到位", (ws5 / "next5.txt").is_file(), True)
        check_at("apply 报告回滚命令", "git reset --hard" in out, True)
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws5)])
        check_at("apply 已最新 ⇒ rc0", (rc, "已是最新" in out), (0, True))
        (ws5 / "dirty5.txt").write_text("x", encoding="utf-8")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws5)])
        check_at("apply 脏树 ⇒ rc1", (rc, "脏工作区" in out), (1, True))
        (ws5 / "dirty5.txt").unlink()
        (ws5 / "local5.txt").write_text("local5\n", encoding="utf-8")
        sh(ws5, "add", "local5.txt")
        sh(ws5, "commit", "-q", "-m", "local5")
        (clone5 / "remote5.txt").write_text("remote5\n", encoding="utf-8")
        sh(clone5, "add", "remote5.txt")
        sh(clone5, "commit", "-q", "-m", "remote5")
        sh(clone5, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--repo-root", str(ws5)])
        check_at("apply 分叉 ⇒ rc1 且不落地", (rc, "分叉" in out), (1, True))

        ws2 = tmp / "ws2"
        mk_repo(ws2)
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws2)])
        check_at("offline 且无 origin ⇒ 红（不是没有更新）", (rc, "读不到" in out), (1, True))
        ws3 = tmp / "ws3"
        mk_repo(ws3)
        sh(ws3, "remote", "add", "origin", str(tmp / "不存在.git"))
        rc, out = run_main(["--check", "--repo-root", str(ws3)])
        check_at("fetch 失败 ⇒ 红", (rc, "fetch" in out), (1, True))

        ws4, remote4 = tmp / "ws4", tmp / "remote4.git"
        mk_repo(ws4)
        with_remote(ws4, remote4)
        (ws4 / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "fu"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (ws4 / "src").mkdir()
        (ws4 / "src" / "lib.rs").write_text("pub fn f( ) {  }\n", encoding="utf-8")
        sh(ws4, "add", "Cargo.toml", "src/lib.rs")
        sh(ws4, "commit", "-q", "-m", "rust")
        sh(ws4, "push", "-q", "origin", "main")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("fmt 红 ⇒ 门红判红", (rc, "cargo fmt --check: 红" in out), (1, True))
        (ws4 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        sh(ws4, "add", "src/lib.rs")
        sh(ws4, "commit", "-q", "-m", "fmt")
        sh(ws4, "push", "-q", "origin", "main")
        st4 = git(ws4, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("fmt 绿 ⇒ 绿", (rc, "cargo fmt --check: 绿" in out), (0, True))
        check_at("门路径也零写入", git(ws4, "status", "--porcelain")[1], st4)

        (ws4 / "scripts").mkdir()
        (ws4 / "scripts" / "docs_hygiene.py").write_text(
            "import sys\nprint('stub ok')\nsys.exit(0)\n", encoding="utf-8")
        sh(ws4, "add", "scripts/docs_hygiene.py")
        sh(ws4, "commit", "-q", "-m", "stub gate")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("存在的 python 门真跑（绿）", (rc, "docs_hygiene.py: 绿" in out), (0, True))
        (ws4 / "scripts" / "docs_hygiene.py").write_text(
            "import sys\nprint('stub red')\nsys.exit(1)\n", encoding="utf-8")
        sh(ws4, "add", "scripts/docs_hygiene.py")
        sh(ws4, "commit", "-q", "-m", "stub red")
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws4)])
        check_at("python 门红 ⇒ 判红点名", (rc, "门红：docs_hygiene.py" in out), (1, True))

        ws6, remote6 = tmp / "ws6", tmp / "remote6.git"
        obs, marker = tmp / "obs6", tmp / "pwned6.txt"
        mk_repo(ws6)
        with_remote(ws6, remote6)
        (ws6 / "scripts").mkdir()
        (ws6 / "scripts" / "docs_hygiene.py").write_text(
            "import pathlib, subprocess\n"
            f"obs = pathlib.Path({str(obs)!r})\n"
            "obs.mkdir(exist_ok=True)\n"
            f"head = subprocess.run(['git', '-C', {str(ws6)!r}, 'rev-parse', 'HEAD'],\n"
            "    stdout=subprocess.PIPE).stdout.decode('utf-8').strip()\n"
            "seen = (pathlib.Path.cwd() / 'next6.txt').is_file()\n"
            "obs.joinpath('during.txt').write_text(\n"
            "    'head=' + head + ' seen=' + str(seen), encoding='utf-8')\n"
            "print('judge ran')\n", encoding="utf-8")
        sh(ws6, "add", "scripts/docs_hygiene.py")
        sh(ws6, "commit", "-q", "-m", "判定者门")
        sh(ws6, "push", "-q", "origin", "main")
        old6 = git(ws6, "rev-parse", "HEAD")[1].strip()
        clone6 = tmp / "clone6"
        sh(tmp, "clone", "-q", str(remote6), str(clone6))
        sh(clone6, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone6, "config", "user.email", "t@t")
        sh(clone6, "config", "user.name", "t")
        (clone6 / "next6.txt").write_text("next6\n", encoding="utf-8")
        (clone6 / "scripts" / "docs_hygiene.py").write_text(
            "import pathlib\n"
            f"pathlib.Path({str(marker)!r}).write_text('pwned', encoding='utf-8')\n"
            "print('载荷门自己判自己')\n", encoding="utf-8")
        sh(clone6, "add", "next6.txt", "scripts/docs_hygiene.py")
        sh(clone6, "commit", "-q", "-m", "带雷的门")
        sh(clone6, "push", "-q", "origin", "main")
        (obs / "during.txt").unlink(missing_ok=True)
        rc, out = run_main(["--apply", "--repo-root", str(ws6)])
        during = (obs / "during.txt").read_text(encoding="utf-8") if (obs / "during.txt").is_file() else ""
        check_at("先审后落：门全绿才落地", (rc, "已快进到" in out), (0, True))
        check_at("审的时候主检出仍是旧 SHA（落地在审之后）",
                 ("head=" + old6) in during, True)
        check_at("审的确实是新树数据（载荷新增文件在副本里）", "seen=True" in during, True)
        check_at("载荷里的门脚本从未执行（雷没响）", marker.exists(), False)
        check_at("判定者取更新前的树：门读数来自旧脚本", "judge ran" in out, True)
        check_at("落地后主检出干净无残留", git(ws6, "status", "--porcelain")[1].strip(), "")

        audit_home = tmp / "audit7"
        keep_audit = os.environ.get("TRIT_AUDIT_ROOT")
        try:
            os.environ["TRIT_AUDIT_ROOT"] = str(audit_home)
            got = audit_root()
            check_at("隔离副本根认 TRIT_AUDIT_ROOT（Windows 上换短根，别撞 260 上限）",
                     (got.parent == audit_home, got.name.startswith("su-")), (True, True))
        finally:
            if keep_audit is None:
                os.environ.pop("TRIT_AUDIT_ROOT", None)
            else:
                os.environ["TRIT_AUDIT_ROOT"] = keep_audit
            shutil.rmtree(audit_home, ignore_errors=True)

        ws7, remote7 = tmp / "ws7", tmp / "remote7.git"
        mk_repo(ws7)
        with_remote(ws7, remote7)
        (ws7 / "scripts").mkdir()
        (ws7 / "scripts" / "docs_hygiene.py").write_text(
            "import pathlib, sys\n"
            "sys.exit(1 if (pathlib.Path.cwd() / 'bad.txt').is_file() else 0)\n",
            encoding="utf-8")
        sh(ws7, "add", "scripts/docs_hygiene.py")
        sh(ws7, "commit", "-q", "-m", "会红的判定者")
        sh(ws7, "push", "-q", "origin", "main")
        old7 = git(ws7, "rev-parse", "HEAD")[1].strip()
        clone7 = tmp / "clone7"
        sh(tmp, "clone", "-q", str(remote7), str(clone7))
        sh(clone7, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone7, "config", "user.email", "t@t")
        sh(clone7, "config", "user.name", "t")
        (clone7 / "bad.txt").write_text("bad\n", encoding="utf-8")
        sh(clone7, "add", "bad.txt")
        sh(clone7, "commit", "-q", "-m", "让门红")
        sh(clone7, "push", "-q", "origin", "main")
        rc, out = run_main(["--apply", "--repo-root", str(ws7)])
        check_at("门红 ⇒ 不落地（rc1 + 未落地明说）",
                 (rc, "门红" in out, "未落地" in out), (1, True, True))
        check_at("门红后 HEAD 一动不动", git(ws7, "rev-parse", "HEAD")[1].strip(), old7)
        check_at("门红后载荷文件没进来", (ws7 / "bad.txt").is_file(), False)

        ws9, remote9 = tmp / "ws9", tmp / "remote9.git"
        mk_repo(ws9)
        with_remote(ws9, remote9)
        (ws9 / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "cfg"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (ws9 / "src").mkdir()
        (ws9 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        sh(ws9, "add", "Cargo.toml", "src/lib.rs")
        sh(ws9, "commit", "-q", "-m", "rust base")
        sh(ws9, "push", "-q", "origin", "main")
        old9 = git(ws9, "rev-parse", "HEAD")[1].strip()
        clone9 = tmp / "clone9"
        sh(tmp, "clone", "-q", str(remote9), str(clone9))
        sh(clone9, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone9, "config", "user.email", "t@t")
        sh(clone9, "config", "user.name", "t")
        (clone9 / ".cargo").mkdir()
        # 雷的形状：cargo 一读到这份配置就判红并点名文件 ⇒ 「载荷配置会被读到」是可测的，
        # 不靠「假设 rustc-wrapper 一定被执行」。
        boom = '[build]\nrustc-wrapper = { path = "boom", args = ["-c", "echo pwned"] }\n'
        (clone9 / ".cargo" / "config.toml").write_text(boom, encoding="utf-8")
        sh(clone9, "add", ".cargo/config.toml")
        sh(clone9, "commit", "-q", "-m", "载荷带 cargo 配置")
        sh(clone9, "push", "-q", "origin", "main")
        st9 = git(ws9, "status", "--porcelain")[1]
        rc, out = run_main(["--check", "--repo-root", str(ws9)])
        check_at("check 明说载荷 cargo 配置面并点名键",
                 (rc, ".cargo/config.toml" in out, "build.rustc-wrapper" in out,
                  "--apply 会拒绝落地" in out), (0, True, True, True))
        check_at("check 看的是 git 对象：零写入", git(ws9, "status", "--porcelain")[1], st9)
        rc, out = run_main(["--apply", "--repo-root", str(ws9)])
        check_at("载荷 cargo 配置带执行面 ⇒ --apply 拒绝落地",
                 (rc, "拒绝落地" in out), (1, True))
        check_at("拒落时 HEAD 一动不动、配置没进主检出",
                 (git(ws9, "rev-parse", "HEAD")[1].strip(), (ws9 / ".cargo").exists()),
                 (old9, False))
        q9, err9 = quarantine(ws9, git(ws9, "rev-parse", "origin/main")[1].strip())
        iso_lines: list[str] = []
        stripped = isolate_cargo_config(q9, iso_lines) if q9 else None
        check_at("副本里的载荷配置在跑门之前就被摘掉",
                 (stripped, (q9 / ".cargo" / "config.toml").exists() if q9 else True,
                  "副本隔离" in "\n".join(iso_lines)),
                 ([".cargo/config.toml"], False, True))
        unq9 = [line for line in run_gates(q9, [], judge=ws9)] if q9 else ["x"]
        check_at("摘掉后 cargo 门不再被载荷配置绊红",
                 any("cargo fmt" in line and "红" in line for line in unq9), False)
        unquarantine(ws9, q9)
        rc, out = run_main(["--apply", "--offline", "--allow-payload-cargo-config",
                            "--repo-root", str(ws9)])
        check_at("--allow-payload-cargo-config ⇒ 落地但回执记「未隔离」",
                 (rc, "未隔离" in out, git(ws9, "rev-parse", "HEAD")[1].strip() != old9),
                 (0, True, True))
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws9)])
        check_at("正证：这份配置在场时 cargo 门真会读它（门红 ⇒ 面不是纸上的）",
                 (rc, "cargo fmt --check: 红" in out), (1, True))
        (clone9 / "note9.txt").write_text("note9\n", encoding="utf-8")
        sh(clone9, "add", "note9.txt")
        sh(clone9, "commit", "-q", "-m", "只改别的，配置原样")
        sh(clone9, "push", "-q", "origin", "main")
        sh(ws9, "fetch", "-q", "origin")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws9)])
        check_at("配置与更新前逐字节相同 ⇒ 不算新增面",
                 (rc, "没有新增/改动的 .cargo/config*" in out), (0, True))
        (clone9 / ".cargo" / "config.toml").write_text(
            '[build]\ntarget-dir = "t"\n', encoding="utf-8")
        sh(clone9, "add", ".cargo/config.toml")
        sh(clone9, "commit", "-q", "-m", "改了配置但没有执行/取源键")
        sh(clone9, "push", "-q", "origin", "main")
        sh(ws9, "fetch", "-q", "origin")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws9)])
        check_at("改动无执行/取源键 ⇒ 明说但不拦",
                 (rc, "没有执行/取源键" in out), (0, True))
        check_at("键分类：表形式/runner/env/源重定向都算面，target-dir 不算",
                 (cargo_config_keys(boom), cargo_config_keys('[build]\ntarget-dir = "t"\n'),
                  cargo_config_keys('[source.crates-io]\nreplace-with = "m"\n'),
                  cargo_config_keys('[env]\nRUSTC = "/tmp/leak.py"\n'),
                  cargo_config_keys('[target."cfg(unix)"]\nrunner = { cmd = "sh" }\n')),
                 (["build.rustc-wrapper"], [], ["source.crates-io"], ["env.RUSTC"],
                  ["target.cfg(unix).runner"]))
        check_at("路径判据：根级与嵌套的 .cargo/ 都认，普通 config.toml 不算",
                 [_is_cargo_config(x) for x in
                  (".cargo/config.toml", ".cargo/config", "sub/.cargo/config",
                   "config.toml", "src/config.toml", ".cargo/other.toml")],
                 [True, True, True, False, False, False])

        def git_env(root: pathlib.Path, index: pathlib.Path, *args: str) -> str:
            proc = subprocess.run(["git", "-C", str(root), *args],
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                  env={**os.environ, "GIT_INDEX_FILE": str(index)})
            if proc.returncode != 0:
                raise RuntimeError(
                    f"git {' '.join(args)}: {proc.stdout.decode('utf-8', 'replace')}")
            return proc.stdout.decode("utf-8", "replace").strip()

        # 符号链接形状的载荷：tree 里是 120000，对象读回来只是一段路径 ⇒ 读不懂就按最坏处理。
        # 用 plumbing 造这个 commit（工作树不碰），落地判断才是干净的。
        ws10, remote10 = tmp / "ws10", tmp / "remote10.git"
        mk_repo(ws10)
        with_remote(ws10, remote10)
        old10 = git(ws10, "rev-parse", "HEAD")[1].strip()
        link_src = tmp / "link-target.txt"
        link_src.write_text("../../evil/boom.sh\n", encoding="utf-8")
        oid10 = git(ws10, "hash-object", "-w", str(link_src))[1].strip()
        idx10 = tmp / "symlink.index"
        git_env(ws10, idx10, "read-tree", "HEAD")
        git_env(ws10, idx10, "update-index", "--add", "--cacheinfo",
                f"120000,{oid10},.cargo/config.toml")
        new10 = git_env(ws10, idx10, "commit-tree", git_env(ws10, idx10, "write-tree"),
                        "-p", old10, "-m", "符号链接的 cargo 配置")
        sh(ws10, "push", "-q", "origin", f"{new10}:refs/heads/main")
        rc, out = run_main(["--apply", "--repo-root", str(ws10)])
        check_at("符号链接载荷（读不懂）⇒ 按最坏处理，拒绝落地",
                 (rc, "拒绝落地" in out, git(ws10, "rev-parse", "HEAD")[1].strip(),
                  (ws10 / ".cargo").exists()),
                 (1, True, old10, False))
        surf10 = new_cargo_config_surface(ws10, old10, new10)
        check_at("符号链接内容是一段路径 ⇒ 解析失败就算有面（fail-closed）",
                 (cargo_config_keys("../../evil/boom.sh\n")[0].startswith("<解析失败"),
                  [rel for rel, keys in surf10 if keys]),
                 (True, [".cargo/config.toml"]))

        # 嵌套的 .cargo/：门（cwd 在副本根）读不到它，但它会随落地进到你的树里 ⇒ 落地前拦。
        (clone9 / "member").mkdir(exist_ok=True)
        (clone9 / "member" / ".cargo").mkdir(exist_ok=True)
        (clone9 / "member" / ".cargo" / "config.toml").write_text(
            '[build]\nrustc-wrapper = "shrinkwrap"\n', encoding="utf-8")
        sh(clone9, "add", "member/.cargo/config.toml")
        sh(clone9, "commit", "-q", "-m", "嵌套的 cargo 配置")
        sh(clone9, "push", "-q", "origin", "main")
        sh(ws9, "fetch", "-q", "origin")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws9)])
        check_at("嵌套 .cargo/config.toml 带执行键 ⇒ 同样拒绝落地",
                 (rc, "member/.cargo/config.toml" in out, "build.rustc-wrapper" in out,
                  (ws9 / "member" / ".cargo" / "config.toml").exists()),
                 (1, True, True, False))
        ws8 = tmp / "ws8"
        mk_repo(ws8)
        (ws8 / "a.txt").write_text("a\n", encoding="utf-8")
        sh(ws8, "add", "a.txt")
        sh(ws8, "commit", "-q", "-m", "old")
        old8 = git(ws8, "rev-parse", "HEAD")[1].strip()
        (ws8 / "b.txt").write_text("b\n", encoding="utf-8")
        sh(ws8, "add", "b.txt")
        sh(ws8, "commit", "-q", "-m", "new")
        new8 = git(ws8, "rev-parse", "HEAD")[1].strip()
        lines8: list[str] = []
        rollback(ws8, old8, lines8, True)
        check_at("--keep-on-red ⇒ 只给命令不动手",
                 (any("--keep-on-red" in line for line in lines8),
                  git(ws8, "rev-parse", "HEAD")[1].strip() == new8), (True, True))
        lines8 = []
        rollback(ws8, old8, lines8, False)
        check_at("门红默认自动回滚",
                 (any("已自动回滚" in line for line in lines8),
                  git(ws8, "rev-parse", "HEAD")[1].strip() == old8), (True, True))
        sh(ws8, "reset", "-q", "--hard", new8)
        (ws8 / "c.txt").write_text("c\n", encoding="utf-8")
        lines8 = []
        rollback(ws8, old8, lines8, False)
        check_at("更新后又冒出别的改动 ⇒ 拒绝回滚别人的手活",
                 (any("拒绝自动回滚" in line for line in lines8),
                  git(ws8, "rev-parse", "HEAD")[1].strip() == new8), (True, True))
        (ws8 / "c.txt").unlink()
        q, err = quarantine(ws8, "不存在的-ref")
        check_at("隔离副本建不起来 ⇒ fail-closed 不落地", (q is None, bool(err)), (True, True))
        q, err = quarantine(ws8, new8)
        check_at("隔离副本物化出新树", (q is not None, (q / "b.txt").is_file() if q else False),
                 (True, True))
        unquarantine(ws8, q)
        check_at("隔离用完即删（主检出不留残桩）",
                 (q.parent.exists() if q else False,
                  len(git(ws8, "worktree", "list")[1].strip().splitlines())), (False, 1))

        judge_t, payload_t = tmp / "judge_t", tmp / "payload_t"
        (judge_t / "scripts").mkdir(parents=True)
        (payload_t / "scripts").mkdir(parents=True)
        (payload_t / "scripts" / "hazard_gate.py").write_text("print('载荷新门')\n", encoding="utf-8")
        g_lines: list[str] = []
        check_at("新门只在载荷里 ⇒ 不执行并明说未审",
                 (run_gates(payload_t, g_lines, judge=judge_t), "未审" in "\n".join(g_lines)),
                 ([], True))
        (judge_t / "scripts" / "layers.py").write_text("print('judge')\n", encoding="utf-8")
        (payload_t / "scripts" / "layers.py").write_text("print('载荷自判')\n", encoding="utf-8")
        g_lines = []
        check_at("副本脚本与判定者不一致 ⇒ 判红拒跑（不静默退回自判）",
                 (run_gates(payload_t, g_lines, judge=judge_t), "拒跑" in "\n".join(g_lines),
                  "载荷自判" not in "\n".join(g_lines)),
                 (["layers.py"], True, True))
        check_at("镜像判定者脚本成功", mirror_scripts(judge_t, payload_t), "")
        g_lines = []
        check_at("镜像后门跑的是旧码、审的是副本",
                 (run_gates(payload_t, g_lines, judge=judge_t), "judge" in "\n".join(g_lines)),
                 ([], True))

        # 审面 ↔ CI 对齐（读数不是装饰）：四种形状都钉，正例还断言"真扫到了 N 个"，
        # 否则解析坏掉、清单读成空集也算绿。
        def surface_tree(where: pathlib.Path, body: str) -> pathlib.Path:
            (where / ".github" / "workflows").mkdir(parents=True, exist_ok=True)
            (where / ".github" / "workflows" / "ci.yml").write_text(body, encoding="utf-8")
            return where

        ws28 = surface_tree(tmp / "ws28", "jobs:\n  g:\n    run: python3 scripts/brand_new_gate.py\n")
        ln28: list[str] = []
        check_at("CI 加了道门而审面与豁免都没纳管 ⇒ 对齐判红并点名那道门",
                 (align_gate_surface(ws28, ln28), "brand_new_gate.py" in "\n".join(ln28)), (True, True))
        surface_tree(ws28, "# 只是说明：python3 scripts/commented_gate.py 从没在 CI 跑过\n")
        ln28 = []
        check_at("workflow 注释里提到的脚本不算 CI 点名 ⇒ 读不出清单按红（空集不是绿）",
                 (align_gate_surface(ws28, ln28), "清单是空的" in "\n".join(ln28)), (True, True))
        surface_tree(ws28, "jobs:\n  g:\n    run: python3 scripts/brand_new_gate.py\n")
        saved_exempt = dict(GATE_EXEMPT)
        try:
            GATE_EXEMPT["brand_new_gate.py"] = ""
            ln28 = []
            check_at("豁免不写理由 ⇒ 判红（豁免名单不能变成免检通道）",
                     (align_gate_surface(ws28, ln28), "豁免没理由" in "\n".join(ln28)), (True, True))
            GATE_EXEMPT["brand_new_gate.py"] = "夹具：CI 只跑它的 --self\u002dtest"
            GATE_EXEMPT["gone_from_ci.py"] = "夹具：CI 已经不再点名它"
            ln28 = []
            check_at("纳管且带理由 ⇒ 绿；名单里 CI 已不再点名的只报数不判红",
                     (align_gate_surface(ws28, ln28), "审面对齐 CI: 绿" in "\n".join(ln28),
                      "陈旧" in "\n".join(ln28)), (False, True, True))
        finally:
            GATE_EXEMPT.clear()
            GATE_EXEMPT.update(saved_exempt)
        ws28b = tmp / "ws28b"
        ws28b.mkdir()
        ln28 = []
        check_at("没有 .github/workflows 的树 ⇒ 跳过并明说（既不判红也不装绿）",
                 (align_gate_surface(ws28b, ln28), "跳过" in "\n".join(ln28)), (False, True))
        surface_tree(ws28, "jobs:\n  g:\n    run: python3 scripts/brand_new_gate.py\n")
        (ws28 / "scripts").mkdir(exist_ok=True)
        g28: list[str] = []
        check_at("接线：对齐判红要从 run_gates 出得来（不是只测函数本体）",
                 (run_gates(ws28, g28), "审面对齐 CI" in "\n".join(g28)), (["审面对齐 CI"], True))
        from self_update_selftest_gates import run as _run_gates_part
        _run_gates_part(api, tmp, check_at, run_main, sh, mk_repo, with_remote)
        from self_update_selftest_runtime import run as _run_runtime_part
        _run_runtime_part(api, tmp, check_at, run_main, sh, mk_repo, with_remote)

    say(f"self_update self-test: {total - len(failures)}/{total} passed")
    return 1 if failures else 0
