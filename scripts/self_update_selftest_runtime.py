#!/usr/bin/env python3
"""self_update 自测分片：单实例锁、更新台账、历史恢复与 Lean 门场景。"""

from __future__ import annotations

import json
import locale
import os
import pathlib
import shutil
import subprocess
import sys


def run(api, tmp, check_at, run_main, sh, mk_repo, with_remote) -> None:
    for _name, _value in api.items():
        if not _name.startswith('__'):
            globals()[_name] = _value

    # 单实例锁 + 更新台账：两者都落在仓库外（audit root），锁带 pid 与死活判定，
    # 台账 append-only（start 行写不进去就不落地，end 行写不进去只大声报）。
    def mk_pair(name: str, setup=None) -> tuple[pathlib.Path, pathlib.Path, pathlib.Path]:
        ws_x, remote_x = tmp / name, tmp / (name + ".git")
        mk_repo(ws_x)
        if setup is not None:
            setup(ws_x)
            sh(ws_x, "add", "-A")
            sh(ws_x, "commit", "-q", "-m", name + " setup")
        with_remote(ws_x, remote_x)
        clone_x = tmp / ("clone-" + name)
        sh(tmp, "clone", "-q", str(remote_x), str(clone_x))
        sh(clone_x, "checkout", "-q", "-B", "main", "origin/main")
        sh(clone_x, "config", "user.email", "t@t")
        sh(clone_x, "config", "user.name", "t")
        return ws_x, remote_x, clone_x

    def push_from(clone_x: pathlib.Path, ws_x: pathlib.Path, edit, message: str) -> None:
        """载荷侧改文件 → 提交 → 推上去；推完让被更新的检出自己 fetch（--offline 才看得见）。"""
        edit(clone_x)
        sh(clone_x, "add", "-A")
        sh(clone_x, "commit", "-q", "-m", message)
        sh(clone_x, "push", "-q", "origin", "main")
        sh(ws_x, "fetch", "-q", "origin")

    def loose_count(ws_x: pathlib.Path) -> int:
        return int(git(ws_x, "count-objects", "-v")[1].splitlines()[0].split()[1])

    ws21, _remote21, clone21 = mk_pair("ws21")
    push_from(clone21, ws21,
              lambda c: (c / "n21.txt").write_text("n\n", encoding="utf-8"), "next21")
    lock21, hist21 = lock_path(ws21), history_path(ws21)
    head21 = git(ws21, "rev-parse", "HEAD")[1].strip()

    def write_lock21(pid: int, host: str) -> None:
        lock21.parent.mkdir(parents=True, exist_ok=True)
        lock21.write_text(json.dumps({"pid": pid, "host": host, "branch": "main",
                                      "started": _now(), "token": "other"},
                                     ensure_ascii=False), encoding="utf-8")

    def rows21() -> list[dict]:
        # 台账不存在要返回空集，不能在这里炸：辅助函数一抛 FileNotFoundError，
        # 自测就在断言点名之前崩掉，变异门只能记成「崩溃判红」而非断言钉住。
        if not hist21.is_file():
            return []
        return [json.loads(line) for line in
                hist21.read_text(encoding="utf-8").splitlines() if line.strip()]

    write_lock21(os.getpid(), _host())
    rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
    check_at("单实例锁：别的会话还活着 ⇒ 拒绝落地、HEAD 不动、锁也不动",
             (rc, "另一个会话正在更新" in out,
              git(ws21, "rev-parse", "HEAD")[1].strip(), lock21.is_file()),
             (1, True, head21, True))

    dead21 = subprocess.Popen([sys.executable, "-c", "pass"])
    dead21.wait()
    # Windows 上进程退出后只要还有句柄没关，pid 仍判成活着（OpenProcess 照样成功）⇒
    # 先关句柄；万一还是判活，就扫一个确实没有进程的 pid（残留锁要的只是「pid 不在」）。
    handle21 = getattr(dead21, "_handle", None)
    if handle21 is not None and hasattr(handle21, "Close"):
        handle21.Close()
    dead_pid21 = dead21.pid if not _pid_alive(dead21.pid) else next(
        pid for pid in range(4_000_000, 4_000_200, 4) if not _pid_alive(pid))
    write_lock21(dead_pid21, _host())
    rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
    check_at("单实例锁：pid 已死 ⇒ 接管残留锁（回执点名）并照常落地，用完即删",
             (rc, "接管" in out, git(ws21, "rev-parse", "HEAD")[1].strip() != head21,
              lock21.exists()), (0, True, True, False))

    check_at("更新台账：一次 --apply 追加 start/end 两行，落在仓库外（仓库里没有台账文件）",
             ([row["phase"] for row in rows21()], hist21.parent == stable_base(),
              (ws21 / "self-update-history.jsonl").exists()),
             (["start", "end"], True, False))
    check_at("更新台账：end 行记 rc / old→new / head / 门回执",
             (rows21()[-1]["rc"], rows21()[-1]["old"] == head21, bool(rows21()[-1]["new"]),
              rows21()[-1]["head"] != head21,
              any("已快进到" in line for line in rows21()[-1]["lines"])),
             (0, True, True, True, True))
    check_at("更新台账：start 行记分支与这次带的放行旗标",
             (rows21()[0]["branch"], "--offline" in rows21()[0]["flags"],
              rows21()[0]["repo"].endswith("ws21")), ("main", True, True))

    write_lock21(os.getpid(), _host())
    rc, out = run_main(["--check", "--offline", "--repo-root", str(ws21)])
    check_at("--check：别的会话在更新 ⇒ 只报数、不抢锁、rc 不变、台账不多写",
             (rc, "另一个会话正在更新" in out, lock21.is_file(), len(rows21())),
             (0, True, True, 2))

    lock21.write_text("not json", encoding="utf-8")
    rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
    check_at("单实例锁：读不懂 ⇒ 按最坏处理拒绝并给路径（判不出死活 ≠ 没有别的会话）",
             (rc, "读不懂" in out, str(lock21) in out, len(rows21())), (1, True, True, 2))

    write_lock21(os.getpid(), "other-host-21")
    rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
    check_at("单实例锁：别的机器写的 ⇒ 判不出死活拒绝", (rc, "别的机器" in out), (1, True))
    lock21.unlink()

    push_from(clone21, ws21,
              lambda c: (c / "n21b.txt").write_text("n\n", encoding="utf-8"), "next21b")
    head21b = git(ws21, "rev-parse", "HEAD")[1].strip()
    rc, out = run_main(["--apply", "--offline", "--no-history", "--repo-root", str(ws21)])
    check_at("--no-history：不写台账也照常落地，台账行数不变",
             (rc, git(ws21, "rev-parse", "HEAD")[1].strip() != head21b, len(rows21())),
             (0, True, 2))

    push_from(clone21, ws21,
              lambda c: (c / "n21c.txt").write_text("n\n", encoding="utf-8"), "next21c")
    head21c = git(ws21, "rev-parse", "HEAD")[1].strip()
    hist21.unlink()
    hist21.mkdir()
    rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws21)])
    check_at("更新台账 start 行写不进去 ⇒ 不落地（这次更新会没记录），锁也放掉",
             (rc, "更新台账写不进去" in out, "不落地" in out,
              git(ws21, "rev-parse", "HEAD")[1].strip(), lock21.exists()),
             (1, True, True, head21c, False))
    hist21.rmdir()

    # 分叉时的对齐预演：审 merge(本地, origin) 的结果树（载荷＋本地提交），判定者仍是当前树；
    # 合并树写进仓库外的临时对象库 ⇒ 仓库零写入；读数不是门，分叉照旧 rc1。
    def stub_gate(marker: str) -> str:
        return ("import pathlib, sys\n"
                f"sys.exit(1 if pathlib.Path({marker!r}).exists() else 0)\n")

    def gate_setup(marker: str):
        def setup(w: pathlib.Path) -> None:
            (w / "scripts").mkdir(parents=True, exist_ok=True)
            (w / "scripts" / "docs_hygiene.py").write_text(stub_gate(marker),
                                                         encoding="utf-8")
        return setup

    ws22, _remote22, clone22 = mk_pair("ws22", gate_setup("local_only.txt"))
    push_from(clone22, ws22,
              lambda c: (c / "payload_clean.txt").write_text("p\n", encoding="utf-8"),
              "payload22")
    (ws22 / "local_only.txt").write_text("l\n", encoding="utf-8")
    sh(ws22, "add", "-A")
    sh(ws22, "commit", "-q", "-m", "local22")
    status22 = git(ws22, "status", "--porcelain")[1]
    head22, loose22 = git(ws22, "rev-parse", "HEAD")[1].strip(), loose_count(ws22)
    rc, out = run_main(["--check", "--offline", "--repo-root", str(ws22)])
    check_at("分叉不带旗标 ⇒ 只有拒绝，没有预演", (rc, "对齐预演" in out), (1, False))
    rc, out = run_main(["--check", "--offline", "--align-preview", "--repo-root", str(ws22)])
    check_at("对齐预演：本地侧的红读得到（合并树含本地提交），分叉照旧 rc1",
             (rc, "审的是 merge(本地, origin)" in out, "会红：docs_hygiene.py" in out,
              git(ws22, "status", "--porcelain")[1]), (1, True, True, status22))
    check_at("对齐预演：仓库零写入（对象库 / refs / 工作区都不动）",
             (loose_count(ws22), git(ws22, "rev-parse", "HEAD")[1].strip()),
             (loose22, head22))

    ws23, _remote23, clone23 = mk_pair("ws23", gate_setup("payload_only.txt"))
    push_from(clone23, ws23,
              lambda c: (c / "payload_only.txt").write_text("p\n", encoding="utf-8"),
              "payload23")
    (ws23 / "harmless.txt").write_text("h\n", encoding="utf-8")
    sh(ws23, "add", "-A")
    sh(ws23, "commit", "-q", "-m", "local23")
    rc, out = run_main(["--check", "--offline", "--align-preview", "--repo-root", str(ws23)])
    check_at("对齐预演：载荷侧的红也读得到（合并树含载荷）",
             (rc, "会红：docs_hygiene.py" in out), (1, True))

    ws24, _remote24, clone24 = mk_pair("ws24", gate_setup("never.txt"))
    push_from(clone24, ws24,
              lambda c: (c / "README.md").write_text("remote24\n", encoding="utf-8"),
              "payload24")
    (ws24 / "README.md").write_text("local24\n", encoding="utf-8")
    sh(ws24, "add", "-A")
    sh(ws24, "commit", "-q", "-m", "local24")
    rc, out = run_main(["--check", "--offline", "--align-preview", "--repo-root", str(ws24)])
    check_at("对齐预演：两边改同一处 ⇒ 报冲突、不跑门（满树冲突标记不能当门读数）",
             (rc, "有冲突" in out, "门 docs_hygiene.py" not in out), (1, True, True))

    ws25, _remote25, clone25 = mk_pair("ws25", gate_setup("never.txt"))
    push_from(clone25, ws25,
              lambda c: (c / "p25.txt").write_text("p\n", encoding="utf-8"), "payload25")
    (ws25 / "l25.txt").write_text("l\n", encoding="utf-8")
    sh(ws25, "add", "-A")
    sh(ws25, "commit", "-q", "-m", "local25")
    loose25 = loose_count(ws25)
    rc, out = run_main(["--check", "--offline", "--align-preview", "--repo-root", str(ws25)])
    check_at("对齐预演：合并后门全绿 ⇒ 明说全绿，但分叉照旧 rc1（预演不是门）",
             (rc, "对齐预演结论：合并后门全绿" in out, loose_count(ws25)),
             (1, True, loose25))

    # 回执编码：python 门子进程按 PYTHONIOENCODING=utf-8 写，判定者先按 utf-8 解、
    # 解不动再按本机首选编码回退（中文 Windows 上子进程默认 cp936）。
    def echo_setup(w: pathlib.Path) -> None:
        (w / "scripts").mkdir(parents=True, exist_ok=True)
        (w / "scripts" / "docs_hygiene.py").write_text(
            "import os\nprint('PYTHONIOENCODING=' + os.environ.get('PYTHONIOENCODING', '<none>'))\n",
            encoding="utf-8")

    ws26, _remote26, _clone26 = mk_pair("ws26", echo_setup)
    # 先把 PYTHONIOENCODING 从本进程环境里摘掉：门跑在带这个变量的环境里（变异门的分片就是这么起的），
    # 不摘的话子进程靠继承也拿得到，_gate_env() 被拆掉也照样绿。
    saved_ioenc = os.environ.pop("PYTHONIOENCODING", None)
    try:
        rc, out = run_main(["--check", "--offline", "--repo-root", str(ws26)])
    finally:
        if saved_ioenc is not None:
            os.environ["PYTHONIOENCODING"] = saved_ioenc
    check_at("python 门带 PYTHONIOENCODING=utf-8（子进程不再按 cp936 写回执）",
             (rc, "PYTHONIOENCODING=utf-8" in out), (0, True))
    check_at("回执解码：解不动的字节不炸栈（按本机首选编码回退）",
             _decode(b"\x80abc").endswith("abc"), True)
    check_at("回执解码：非 utf-8 字节按本机首选编码解回来（中文回执不再变乱码）",
             _decode("门绿".encode(locale.getpreferredencoding(False) or "utf-8")), "门绿")

    # 编译门分级：check（默认）/ clippy（-D warnings）/ nextest（真跑载荷测试代码）。
    LIB27 = ("pub fn f() {}\n\n#[cfg(test)]\nmod tests {\n    #[test]\n    fn t() {}\n}\n")

    def have_nextest(cwd: pathlib.Path) -> bool:
        """本机能不能跑 `cargo nextest`：探不到就按「没有」，让断言换形状而不是判红。"""
        try:
            return subprocess.run(["cargo", "nextest", "--version"], cwd=str(cwd),
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                  timeout=180).returncode == 0
        except (OSError, subprocess.SubprocessError):
            return False

    def crate_setup(w: pathlib.Path) -> None:
        (w / "src").mkdir(parents=True, exist_ok=True)
        (w / "Cargo.toml").write_text(
            chr(10).join(["[package]", 'name = "lv27"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (w / "src" / "lib.rs").write_text(LIB27, encoding="utf-8")
        lock27 = subprocess.run(["cargo", "generate-lockfile"], cwd=w,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if lock27.returncode != 0:
            raise RuntimeError("cargo generate-lockfile: "
                               + lock27.stdout.decode("utf-8", "replace"))

    check_at("编译门档位：check / clippy / nextest 各拼对命令（clippy 带 -D warnings）",
             (build_cmd("check", True, False), build_cmd("clippy", True, True),
              build_cmd("nextest", False, False)),
             (["cargo", "check", "--workspace", "--all-targets", "--locked"],
              ["cargo", "clippy", "--workspace", "--all-targets", "--locked", "--offline",
               "--", "-D", "warnings"],
              ["cargo", "nextest", "run", "--workspace"]))

    ws27, _remote27, clone27 = mk_pair("ws27", crate_setup)
    push_from(clone27, ws27,
              lambda c: (c / "src" / "lib.rs").write_text(
                  LIB27.replace("pub fn f() {}", "pub fn g() {}"), encoding="utf-8"),
              "payload27")
    rc, out = run_main(["--check", "--offline", "--payload-build", "clippy",
                        "--repo-root", str(ws27)])
    check_at("编译门档位 clippy：真跑 cargo clippy（带 -D warnings）且干净 ⇒ 绿",
             (rc, "编译门档位：clippy（cargo clippy --workspace --all-targets" in out,
              "门 载荷编译: 绿" in out), (0, True, True))
    rc, out = run_main(["--check", "--offline", "--payload-build", "nextest",
                        "--repo-root", str(ws27)])
    # `cargo-nextest` 不是跑自测的机器上保证有的东西（GitHub runner 就没装）。断言一旦假设它
    # 在，基线自测就会在那类机器上判红，而基线红 ⇒ 变异门一个变异都不给判决（先审后落拒的是自己）。
    # 所以装了钉「真跑且绿」，没装钉「档位起不来按红」，两种形状都验、不靠环境蒙。
    if have_nextest(ws27):
        check_at("编译门档位 nextest：真跑载荷的测试代码且全过 ⇒ 绿",
                 (rc, "编译门档位：nextest（cargo nextest run --workspace" in out,
                  "门 载荷编译: 绿" in out), (0, True, True))
    else:
        check_at("编译门档位 nextest：本机没有 cargo-nextest ⇒ 档位起不来按红（没跑过不等于绿）",
                 (rc, "编译门档位：nextest（cargo nextest run --workspace" in out,
                  "门 载荷编译: 绿" not in out), (1, True, True))
    rc, out = run_main(["--check", "--offline", "--payload-build", "bogus",
                        "--repo-root", str(ws27)])
    check_at("--payload-build 档位写错 ⇒ 用法错 rc2，一个门都不跑",
             (rc, "check/clippy/nextest" in out, "门 " not in out), (2, True, True))

    # —— Lean 门：落地后按证明域跑 lake build + 对齐（lake 用桩，不依赖本机 elan）——
    def lean_setup(root_x: pathlib.Path) -> None:
        (root_x / "lean").mkdir(exist_ok=True)
        (root_x / "lean" / "lakefile.lean").write_text("-- stub\n", encoding="utf-8")
        (root_x / ".github").mkdir(exist_ok=True)
        (root_x / ".github" / "lean-scope.txt").write_text("lean/**\n", encoding="utf-8")
        (root_x / "scripts").mkdir(exist_ok=True)
        shutil.copyfile(pathlib.Path(__file__).resolve().parent / "lean_scope.py",
                        root_x / "scripts" / "lean_scope.py")
        (root_x / "scripts" / "lean_align.py").write_text(
            "import sys\nprint('align ok')\nsys.exit(0)\n", encoding="utf-8")

    wsLean, _remote28, cloneLean = mk_pair("wsLean", lean_setup)
    lake_stub_lean = tmp / "lake_stub_lean.py"

    def write_lake_lean(code: int) -> None:
        lake_stub_lean.write_text(f"import sys\nprint('lake stub')\nsys.exit({code})\n",
                               encoding="utf-8")

    write_lake_lean(0)
    saved_lake = os.environ.get("TRIT_LAKE_BIN")
    os.environ["TRIT_LAKE_BIN"] = f'"{sys.executable}" "{lake_stub_lean}"'
    try:
        push_from(cloneLean, wsLean,
                  lambda c: (c / "README.md").write_text("n28\n", encoding="utf-8"), "readme28")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(wsLean)])

        check_at("Lean 门：未触碰证明域 ⇒ 跳过并明说",
                 (rc, "未触碰证明域" in out), (0, True))

        push_from(cloneLean, wsLean,
                  lambda c: (c / "lean" / "N28.lean").write_text("-- n\n", encoding="utf-8"),
                  "lean28")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(wsLean)])
        check_at("Lean 门：触碰证明域 ⇒ 落地后 lake build + 对齐都跑且绿",
                 (rc, "门 Lean lake build: 绿" in out, "门 Lean lean_align.py: 绿" in out),
                 (0, True, True))

        write_lake_lean(1)
        oldLean = git(wsLean, "rev-parse", "HEAD")[1].strip()
        push_from(cloneLean, wsLean,
                  lambda c: (c / "lean" / "N28b.lean").write_text("-- n\n", encoding="utf-8"),
                  "lean28b")
        rc, out = run_main(["--apply", "--offline", "--repo-root", str(wsLean)])
        check_at("Lean 门：lake build 红 ⇒ rc1 且默认回滚到旧 SHA",
                 (rc, "FAIL Lean 门红" in out,
                  git(wsLean, "rev-parse", "HEAD")[1].strip()), (1, True, oldLean))

        write_lake_lean(0)
        rc, out = run_main(["--apply", "--offline", "--no-lean", "--repo-root", str(wsLean)])
        check_at("Lean 门：--no-lean 明说没证明并照落",
                 (rc, "Lean 门：--no-lean ⇒ 不跑" in out,
                  git(wsLean, "rev-parse", "HEAD")[1].strip()
                  == git(wsLean, "rev-parse", "origin/main")[1].strip()), (0, True, True))
    finally:
        if saved_lake is None:
            os.environ.pop("TRIT_LAKE_BIN", None)
        else:
            os.environ["TRIT_LAKE_BIN"] = saved_lake
