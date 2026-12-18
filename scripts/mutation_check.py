#!/usr/bin/env python3
"""变异门：对关键规则做单点文本变异，跑对应回归；测试必须变红。

用法：python scripts/mutation_check.py [--pkg <目标>]... [--only <名字片段>] [--shard i/n]
目标 = crate 名，或带自测面的脚本路径（`scripts/*.py`、`crates/*/scripts/*.sh`）。
`--only` 只用于本地复跑个别条目，会大声打 `PARTIAL RUN`，且一条都没选中时判红（打错字不等于跑过）。
`--shard i/n` 只跑第 i 片（crc32(file\0name) 稳定分片，1 ≤ i ≤ n，越界 rc2）；
各片必须在**不同检出**里跑（同树有单实例锁与共享文件）；空片是真空集，明说后放行。
`--partition n [--logs <目录>]` 是聚合门（不跑测试）：核对分片是干净划分；给了日志再逐条对账——
全表每条在日志里恰好一个判决且是杀死。CI 的 full 矩阵各片上传日志，聚合 job 用它收口。
`--parallel n` 是**本地**并行门（不落任何改动）：按同一套 crc32 分片开 n 棵临时检出
（`git worktree add --detach`，共享对象库，每棵约 26 MB），把当前未提交改动/未跟踪文件铺进去，
各片带着自己那把锁跑完，再按全表逐条对账。它替代「四片手动开四个终端」；
CI 不用它（CI 是矩阵分片 + 聚合 job），两边判决口径相同。
每个变异都会在 finally 里**按字节、原子替换**恢复原文件；退出码 1 表示有变异存活、假杀、超时或无输出。
跑完再拿开工时记下的原样**逐文件复核**（打印 `收尾自证`），并把进度落在锁目录里 ——
门自己得能被看出"跑完了"还是"被打断在中途"，不能靠外围管道 rc 猜（2026-12-03 实测：
后台 `... | tail` 报 exit 0 时门还在跑，工作树停在一个未还原的变异体上）。

六个反脆弱的阀门（都是本机踩出来的，不是设想）：
  · **每条变异有超时**（`MUTANT_TIMEOUT_SECS`，默认 900 秒）。踩过两次：同一台机器两个会话各跑一轮门，
    抢同一把 target 目录锁 ⇒ `cargo` 只等不编（有 cargo 无 rustc 子进程），整轮静默挂 20 分钟以上。
    超时报 `TIMEOUT` 并判红 —— 那是"没结论"，不是"抓住"。杀超时进程时杀**整棵树**：
    `subprocess.run` 只杀直接子进程，cargo 死了、它拉起的测试 exe 还在原地烧一个核
    （2026-11-05 本地实测：pid 27480 空转，CPU 每秒 +1）。
  · **等 target 目录锁要单列**：cargo 打 `Blocking waiting for file lock` 后不再静默等满 900 秒；
    最多等 `MUTANT_LOCK_GRACE_SECS`（默认 120 秒）就杀整棵树，报 `LOCK-WAIT` 并判红（没结论）。
  · **target 存在性 fail-closed**：变异条目可声明 `target: "wire"` / `"test:wire"` / `"lib"` /
    `"bin:name"`（或 `targets: [...]`）。声明后只编这些 target；文件不存在、类型认不出，
    或基线跑出 0 个测试，都在 preflight/基线阶段判红，绝不静默当成"绿"。
  · **必然死循环的变异在登记表里写 `hang_secs`**：拆掉终止守卫这类变异（`if rows.pop().is_none() { break }`
    → 永不 break）没有断言可钉，只能靠超时判。写 `hang_secs` = 用短超时 + 单列成 `HANG-KILL`，
    **不计入"断言抓住"**；没写这条声明的超时仍然判红，防止把环境卡死当成抓住。
  · **单实例锁**（`scripts/.mutation-check.lock/`，记 pid）。已有活着的门在跑就直接拒；
    持有者已死算陈旧锁，接管并点名。确认要并行：`MUTATION_CHECK_ALLOW_CONCURRENT=1`。
  · **写文件走 temp + os.replace**。踩过：SIGKILL 正好落在 `write_text` 中间 ⇒ 源文件被截成 0 字节。

语言口径见 RUNNERS：
  cargo  —— `cargo test -p <crate> <测试名> --locked`
  python —— `<python> <脚本> --self-test`
  bash   —— `bash <脚本> --self-test`
登记表里没写 runner 时按 pkg 后缀推断（.py / .sh），避免脚本被当成 crate 去跑 cargo。
"""

from __future__ import annotations

import contextlib
import io
import json
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import tomllib
import zlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

# 一条变异正常是几秒到几十秒；900 秒是「慢」与「卡死」的分界，不是性能目标。
DEFAULT_TIMEOUT_SECS = float(os.environ.get("MUTANT_TIMEOUT_SECS", "900"))
# 超时用哨兵退出码，绝不能与真实 rc 撞上（真实测试失败是 101/10，崩溃是 0xC000…）。
TIMEOUT_RC = 100_000
# 等 target 目录锁超时也单列：等锁是"没结论"，不是抓住，也不是存活。
LOCK_WAIT_RC = 100_001
# 看到 cargo 的 file lock 消息后再给这么久等锁；默认 120 秒，超了就杀整棵树判红。
DEFAULT_LOCK_GRACE_SECS = float(os.environ.get("MUTANT_LOCK_GRACE_SECS", "120"))
LOCK_WAIT_RE = re.compile(r"^\s*Blocking waiting for file lock", re.I)
LOCK_DIR = pathlib.Path(__file__).resolve().parent / ".mutation-check.lock"
# 并行模式的整体墙钟上限：单片内部还有每条的 MUTANT_TIMEOUT_SECS，
# 这里防的是「片卡在 preflight/编译里」这种没有单条超时兜得住的形状。
PARALLEL_TIMEOUT_SECS = float(os.environ.get("MUTATION_PARALLEL_TIMEOUT_SECS", "3600"))
# 进度落在锁目录里：门被打断时，唯一还能从盘上读出它跑到哪儿的就是这个文件。
PROGRESS_NAME = "progress"


def lock_path() -> pathlib.Path:
    """锁目录可注入：自测走临时目录，绝不碰仓里那把真锁。

    CI 会把 `mutation_check.py` 自己的变异也跑一遍（子进程 = `--self-test`），那时外层门正持有真锁；
    自测若去抢同一把就是"自己挡自己"，基线直接判红（2026-11-05 在 CI 上实测踩到）。"""
    override = os.environ.get("MUTATION_CHECK_LOCK_DIR")
    return pathlib.Path(override) if override else LOCK_DIR

MUTANT_DIR = pathlib.Path(__file__).resolve().parent / "mutants"


def load_mutants(directory: pathlib.Path) -> list[dict]:
    """把登记表按目标拆成 `mutants/<目标>.json` 再拼回来。

    为什么不是一张内联大表（之前 4983 行、占全文 90%）：多个智能体各自给**不同目标**
    加变异时，插入点全在同一处 ⇒ 必然冲突（今天真撞过一次，还是靠认领闸门先点的名）。
    拆开后只有真的改同一个目标才会撞。文件名与条目都排序，diff 稳定。
    """
    if not directory.is_dir():
        raise SystemExit(f"找不到登记表目录 {directory} —— 没表不等于没有变异，判红")
    found: list[dict] = []
    for entry_file in sorted(directory.glob("*.json")):
        data = json.loads(entry_file.read_text(encoding="utf-8"))
        if not isinstance(data, list):
            raise SystemExit(f"登记表格式不对：{entry_file.name} 应该是数组")
        found.extend(data)
    return found


MUTANTS = load_mutants(MUTANT_DIR)


def ran_any(output: str) -> bool:
    match = re.search(r"test result: ok\. (\d+) passed", output)
    return bool(match and int(match.group(1)) > 0)


# 每种语言一条命令口径：pkg 就是要跑的目标（crate 名 或 脚本路径），
# 由 CI 的 collect 步骤按改动文件生成 `--pkg <目标>`。
# 门脚本自测面的标记串只能拼出来：本文件自己也是被检测对象，
# 写死字面量会让 `has_own_logic("scripts/mutation_check.py")` 把自己判成"有自测面"。
SELFTEST_MARKER = "def self_" + "test("
# bash 侧同理：标记串拼出来，别让自己的字面量把检测结果带偏。
SELFTEST_MARKER_SH = "self_" + "test() {"

RUNNERS: dict[str, dict[str, str]] = {
    # cargo：跑 crate 里被点名的那个测试
    "cargo": {"cmd": "cargo", "syntax": "error[E"},
    # python：门脚本自带的 --self-test（正例 + 逐项反证），失败时打印 `FAIL <例名>`
    "python": {"cmd": "python", "syntax": "SyntaxError"},
    # bash：冒烟/门脚本自带的 --self-test，失败时同样打印 `FAIL <例名>`
    # 语法判红的签名分语言环境：中文 Windows 的 bash 打「语法错误」而不是 "syntax error"
    "bash": {"cmd": "bash", "syntax": "syntax error|语法错误"},
}


def test_args_of(mutant: dict) -> list[str] | None:
    """条目的自定义测试参数；没写 = 旧口径 `--self-test`。

    `tools/*.py` 的用户态门禁不全是 `--self-test` 统一参数（有的是子命令、有的是
    `-SelfTest` 或直接无参运行），允许在条目上显式声明。空数组表示"真的不带参数"，
    与没写（默认 `--self-test`）区分开。
    """
    raw = mutant.get("test_args")
    if raw is None:
        return None
    if not isinstance(raw, list) or any(not isinstance(item, str) or not item for item in raw):
        raise ValueError("test_args 必须是字符串数组")
    return list(raw)


def selftest_marker(runner: str) -> str:
    return SELFTEST_MARKER_SH if runner == "bash" else SELFTEST_MARKER


SELFTEST_FUNC = re.compile(r"(?m)^def (?:_?self_?test|_?selftest)\(")


def declared_targets(mutant: dict) -> list[str]:
    """读条目的 target/targets；没写 = 保持旧口径（编整包）。

    写成空串、空数组、或同时写两个字段都判错：静默退回"编全包"会让本该缩小的编译面
    悄悄涨回去，而且没人知道 target 写错了。"""
    if "target" in mutant and "targets" in mutant:
        raise ValueError("target 与 targets 只能写一个")
    raw = mutant.get("targets", mutant.get("target"))
    if raw is None:
        return []
    if isinstance(raw, str) and raw.strip():
        return [raw.strip()]
    if (
        isinstance(raw, list)
        and raw
        and all(isinstance(item, str) and item.strip() for item in raw)
    ):
        return [item.strip() for item in raw]
    raise ValueError("target/targets 必须是非空字符串或非空字符串数组")


def crate_root(pkg: str, *, root: pathlib.Path = ROOT) -> pathlib.Path | None:
    """workspace 布局（crates/<pkg>）与单 crate 布局（仓根 package）都认。"""
    candidate = root / "crates" / pkg
    if candidate.is_dir():
        return candidate
    manifest = root / "Cargo.toml"
    if manifest.is_file():
        text = manifest.read_text(encoding="utf-8", errors="replace")
        match = re.search(r'(?m)^\s*name\s*=\s*"([^"]+)"', text)
        if match and match.group(1) == pkg:
            return root
    return None


def manifest_target_paths(
    pkg: str, *, root: pathlib.Path = ROOT
) -> dict[tuple[str, str], pathlib.Path]:
    """manifest 里 [[test]]/[[bin]] 显式写的 path（name → 绝对路径）。

    默认路径（tests/<名>.rs、src/bin/<名>.rs）由 cargo 自动发现，这里只收覆盖项。
    只看文件存在会把「校验 tests/wire.rs、实际跑 tests/sub/wire.rs」当成通过。
    """
    base = crate_root(pkg, root=root)
    if base is None:
        return {}
    manifest = base / "Cargo.toml"
    if not manifest.is_file():
        return {}
    try:
        data = tomllib.loads(manifest.read_text(encoding="utf-8"))
    except (tomllib.TOMLDecodeError, OSError):
        return {}
    overrides: dict[tuple[str, str], pathlib.Path] = {}
    for kind in ("test", "bin"):
        for entry in data.get(kind) or []:
            if not isinstance(entry, dict):
                continue
            name, path = entry.get("name"), entry.get("path")
            if isinstance(name, str) and name and isinstance(path, str) and path:
                overrides[(kind, name)] = base / path
    return overrides


def target_spec(
    target: str, pkg: str, *, root: pathlib.Path = ROOT
) -> tuple[str, str | None]:
    """把 target 写法解析成 (kind, name)；裸名字按文件事实推断，认不出就判错。"""
    raw = target.strip()
    if raw == "lib":
        return "lib", None
    if raw.startswith("test:"):
        name = raw.split(":", 1)[1].strip()
        if not name:
            raise ValueError("test: 后面要写 target 名")
        return "test", name
    if raw.startswith("bin:"):
        name = raw.split(":", 1)[1].strip()
        if not name:
            raise ValueError("bin: 后面要写 target 名")
        return "bin", name
    base = crate_root(pkg, root=root)
    if base is None:
        raise ValueError(f"找不到 crate 目录：{pkg}")
    overrides = manifest_target_paths(pkg, root=root)
    if ("test", raw) in overrides or (base / "tests" / f"{raw}.rs").is_file():
        return "test", raw
    if ("bin", raw) in overrides or (base / "src" / "bin" / f"{raw}.rs").is_file() or (
        base / "src" / "bin" / raw / "main.rs"
    ).is_file():
        return "bin", raw
    if raw == pkg and (base / "src" / "main.rs").is_file():
        return "bin", raw
    raise ValueError(
        f"认不出的 target {raw!r}；写成 lib / test:<名> / bin:<名>，"
        "或确认 tests/<名>.rs 存在"
    )


def target_problem(pkg: str, target: str, *, root: pathlib.Path = ROOT) -> str | None:
    """target 必须真实存在；返回人话错误，None 表示通过。"""
    try:
        kind, name = target_spec(target, pkg, root=root)
    except ValueError as exc:
        return str(exc)
    base = crate_root(pkg, root=root)
    if base is None:
        return f"找不到 crate 目录：{pkg}"
    if kind == "lib":
        if not (base / "src" / "lib.rs").is_file():
            return "lib target 不存在（缺 src/lib.rs）"
        return None
    overrides = manifest_target_paths(pkg, root=root)

    def rel(path: pathlib.Path) -> str:
        try:
            return path.relative_to(base).as_posix()
        except ValueError:  # pragma: no cover - path 跳出 crate 目录才会走到
            return str(path)

    if kind == "test":
        path = overrides.get(("test", name or "")) or base / "tests" / f"{name}.rs"
        if not path.is_file():
            return f"test target 不存在（缺 {rel(path)}）"
        return None
    override = overrides.get(("bin", name or ""))
    candidates = [override] if override else [
        base / "src" / "bin" / f"{name}.rs",
        base / "src" / "bin" / name / "main.rs",
    ]
    if name == pkg and not override:
        candidates.append(base / "src" / "main.rs")
    if not any(path.is_file() for path in candidates):
        return f"bin target 不存在（缺 src/bin/{name}.rs 或 src/bin/{name}/main.rs）"
    return None


def argv_of(
    pkg: str,
    test_filter: str,
    runner: str,
    targets: list[str] | None = None,
    features: list[str] | None = None,
    test_args: list[str] | None = None,
) -> list[str]:
    """跑法：脚本走自己的 `--self-test`（或条目声明的 test_args），crate 走 cargo test；
    声明了 target 就只编它。

    `features` 只对 cargo 有意义：feature 门后的代码（如 `tls`）默认构建不编译，
    变异必须带上开关，否则改掉的是一段死代码，测试永远绿。
    """
    if runner in ("python", "bash"):
        if targets or features:
            raise ValueError(f"{runner} 目标不支持 target/targets/features（它们不是 cargo 概念）")
        args = ["--self-test"] if test_args is None else list(test_args)
        if runner == "python":
            # -X utf8 是硬要求：中文 Windows 默认 cp936，子进程打的 `FAIL <例名>` 会被
            # 按 utf-8 解成乱码 ⇒ 门还能判红，但点名的那条断言读不出人话。
            return [sys.executable, "-X", "utf8", pkg, *args]
        return ["bash", pkg, *args]
    flags: list[str] = []
    for target in targets or []:
        kind, name = target_spec(target, pkg)
        if kind == "lib":
            flags.append("--lib")
        elif kind == "test":
            flags.extend(["--test", name or ""])
        else:
            flags.extend(["--bin", name or ""])
    if features:
        flags.extend(["--features", ",".join(features)])
    return ["cargo", "test", "-q", "-p", pkg, *flags, test_filter, "--locked"]


def kill_tree(proc: subprocess.Popen[str]) -> None:
    """连子进程一起杀。

    `subprocess.run(timeout=)` 只杀直接子进程：cargo 死了，它拉起的测试 exe 还在原地空转烧核
    （拆掉终止守卫的那条变异正是这种）。Windows 用 taskkill /T，POSIX 用进程组。"""
    with contextlib.suppress(OSError, subprocess.TimeoutExpired):
        if os.name == "nt":
            subprocess.run(
                ["taskkill", "/PID", str(proc.pid), "/T", "/F"],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=60,
            )
        else:
            os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
    with contextlib.suppress(OSError):
        proc.kill()


def proc_gone(pid: int) -> bool:
    """孙进程是否真的没了。

    POSIX 上 `os.kill(pid, 0)` 对**僵尸**仍然成功：父进程一起被杀后，孩子要等 init 收尸，
    这中间它既是"死的"又"还在"。CI 上踩过：判据用 _pid_alive ⇒ 把僵尸读成"没杀掉"，自测自己假红。"""
    if not _pid_alive(pid):
        return True
    if os.name == "nt":
        return False
    with contextlib.suppress(Exception):
        state = subprocess.run(
            ["ps", "-o", "stat=", "-p", str(pid)],
            capture_output=True,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=10,
        ).stdout.strip()
        if not state or state.startswith("Z"):
            return True
    return False


def run_command(
    argv: list[str],
    timeout: float,
    *,
    lock_grace: float | None = None,
    detect_lock: bool = False,
) -> subprocess.CompletedProcess[str]:
    """跑一条命令；超时与等锁都**不当成抓住**，各返回独立哨兵 rc。

    这里不能再用 `communicate(timeout=)`：它在进程退出前拿不到任何输出，
    而 cargo 等锁时只打一行 `Blocking waiting for file lock` 然后静默。
    改成边读边攒，看到这行就开始计时：最多 `lock_grace` 秒（默认 120）就杀整棵树，
    报 `LOCK-WAIT`（没结论）；总超时仍按 `timeout` 判 `TIMEOUT`。

    `detect_lock` 只对 cargo 开：python/bash 的自测输出里可能带同样的字样，
    父门把它当 cargo 等锁会误杀（2026-11-06 门跑自己的自测时真踩到）。
    """
    kwargs: dict = {
        "cwd": ROOT,
        "stdout": subprocess.PIPE,
        "stderr": subprocess.STDOUT,
        "text": True,
        "encoding": "utf-8",
        "errors": "replace",
        "bufsize": 1,
    }
    if os.name != "nt":
        # POSIX：自成进程组，超时可以整组端掉（CI 的 ubuntu/macos 走这条）。
        kwargs["start_new_session"] = True
    proc = subprocess.Popen(argv, **kwargs)
    lines: list[str] = []
    lock_line: list[str] = []
    lock_seen = threading.Event()

    def pump() -> None:
        if proc.stdout is None:
            return
        for line in proc.stdout:
            lines.append(line)
            if detect_lock and not lock_seen.is_set() and LOCK_WAIT_RE.search(line):
                lock_line.append(line.strip())
                lock_seen.set()

    reader = threading.Thread(target=pump, daemon=True)
    reader.start()
    start = time.monotonic()
    lock_at: float | None = None
    grace = DEFAULT_LOCK_GRACE_SECS if lock_grace is None else max(0.0, lock_grace)

    def finish(rc: int, extra: str = "") -> subprocess.CompletedProcess[str]:
        # 进程已死/已退出：把管道读干净，别丢半截日志。
        with contextlib.suppress(Exception):
            proc.wait(timeout=10)
        with contextlib.suppress(Exception):
            reader.join(timeout=5)
        return subprocess.CompletedProcess(argv, rc, stdout="".join(lines) + extra, stderr="")

    while True:
        rc = proc.poll()
        if rc is not None:
            return finish(rc)
        now = time.monotonic()
        if lock_seen.is_set() and lock_at is None:
            lock_at = now
            detail = lock_line[-1] if lock_line else "file lock"
            print(
                f"LOCK-WAIT：cargo 在等 target 目录锁（{detail}）；"
                f"最多再等 {grace:g}s 就杀整棵树，不把等锁计成结论。",
                flush=True,
            )
        if lock_at is not None and now - lock_at >= grace:
            kill_tree(proc)
            tail = (
                f"\nMUTANT LOCK-WAIT {grace:g}s：cargo 在等 target 目录锁"
                "（`Blocking waiting for file lock`），已连同测试 exe 被杀 ⇒ 这条没有结论。"
                "等锁释放后重跑；并发实例请给每个工人独立的 CARGO_TARGET_DIR。\n"
            )
            return finish(LOCK_WAIT_RC, tail)
        if now - start >= timeout:
            kill_tree(proc)
            tail = (
                f"\nMUTANT TIMEOUT {timeout:.0f}s：子进程连同它的测试 exe 已被杀 ⇒ 这条没有结论。"
                "本机常见原因是另一个门/编译占着 target 目录锁"
                "（`cargo` 在 `Blocking waiting for file lock`：有 cargo、没有 rustc 子进程）。\n"
            )
            return finish(TIMEOUT_RC, tail)
        time.sleep(0.2)


def hang_secs_of(mutant: dict) -> float | None:
    """登记表里声明"这条变异必然死循环"时用它自己的短超时；没声明就用默认。"""
    declared = mutant.get("hang_secs")
    return float(declared) if declared else None


def run_tests(
    pkg: str,
    test_filter: str,
    runner: str = "cargo",
    timeout: float | None = None,
    targets: list[str] | None = None,
    lock_grace: float | None = None,
    features: list[str] | None = None,
    test_args: list[str] | None = None,
) -> subprocess.CompletedProcess[str]:
    return run_command(
        argv_of(pkg, test_filter, runner, targets, features, test_args),
        DEFAULT_TIMEOUT_SECS if timeout is None else timeout,
        lock_grace=lock_grace,
        detect_lock=(runner == "cargo"),
    )


# 显式豁免：只有"整个 crate 不含自有逻辑"这种**可以被机器复核**的理由才收在这里。
# 复核在 has_own_logic()：一旦该包出现了 fn/impl，豁免自动失效并判红（防止理由烂掉）。
EXEMPT: dict[str, str] = {
    "sansheng": "三值工具箱的伞包：lib.rs 只有 pub use 转发与文档 doctest，无自有规则",
    "scripts/gen_docs_charts.py": "出图脚本，无 --self-test 且非承重判定；不参与发布门禁",
    # 这两个是薄壳（5 / 19 行），没有可钉的判定；一旦有人给它们补 self_test()，豁免自动过期。
    "scripts/bench.sh": "基准薄壳（5 行）：只是把参数转给 cargo bench，无可变异判定",
    "scripts/publish.sh": "发布薄壳（19 行）：版本校验后转给 cargo publish，无可变异判定",
}

FN_OR_IMPL = re.compile(
    r"^\s*(pub\s+)?(const\s+|unsafe\s+|async\s+)*(fn|impl)\b", re.M
)


def has_own_logic(pkg: str, *, root: pathlib.Path = ROOT) -> bool:
    """豁免是否已过期。

    - python 门脚本（`scripts/*.py`）：**有 `--self-test` 面却不登记变异** ⇒ 过期（该补条目）；
      没有自测面才允许豁免（钉不住任何东西），等它补上自测再逼登记。
    - bash 脚本（`*.sh`）：同上口径，认 `self_test() {`。
    - rust crate：出现了自有 `fn`/`impl` ⇒ 过期（纯转发伞包才允许豁免）。
    """
    if pkg.endswith(".py") or pkg.endswith(".sh"):
        script = root / pkg
        if not script.is_file():
            return False
        text = script.read_text(encoding="utf-8")
        return selftest_marker("bash" if pkg.endswith(".sh") else "python") in text
    src = root / "crates" / pkg / "src"
    if not src.is_dir():
        return True
    for path in sorted(src.rglob("*.rs")):
        body = "\n".join(
            line
            for line in path.read_text(encoding="utf-8").splitlines()
            if not line.lstrip().startswith(("//!", "///", "//"))
        )
        if FN_OR_IMPL.search(body):
            return True
    return False


def write_atomic(path: pathlib.Path, data: bytes) -> None:
    """原地替换：中途被杀不可能留下半篇源文件（踩过：write_text 被 SIGKILL 打断 ⇒ 整篇成 0 字节）。"""
    tmp = path.with_name(path.name + ".mutant-tmp")
    tmp.write_bytes(data)
    os.replace(tmp, path)


def _pid_alive(pid: int) -> bool:
    """跨平台的"这个 pid 还在不在"。查不到就当作还在（宁可拒，也不要两个门互锁）。"""
    if pid <= 0:
        return False
    if os.name == "nt":
        import ctypes

        PROCESS_QUERY_LIMITED_INFORMATION = 0x1000
        kernel32 = ctypes.windll.kernel32  # type: ignore[attr-defined]
        handle = kernel32.OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, False, pid)
        if not handle:
            return False
        kernel32.CloseHandle(handle)
        return True
    try:
        os.kill(pid, 0)
    except OSError:
        return False
    return True


def acquire_lock() -> tuple[bool, str]:
    """单实例：两个门互抢 target 锁会一起挂死 ⇒ 后来者直接被拒，而不是排队装忙。"""
    if os.environ.get("MUTATION_CHECK_ALLOW_CONCURRENT") == "1":
        return True, "并行已显式允许（MUTATION_CHECK_ALLOW_CONCURRENT=1）"
    here = lock_path()
    if here.exists():
        pid = -1
        try:
            pid = int((here / "pid").read_text(encoding="utf-8").strip() or "-1")
        except (OSError, ValueError):
            pass
        if _pid_alive(pid):
            return False, f"另一个变异门正在跑（pid {pid}）⇒ 等它结束，或确认它已死后删 {here}"
        done = total = -1
        match = re.match(r"(\d+)/(\d+)", read_progress(here))
        if match:
            done, total = int(match.group(1)), int(match.group(2))
        note = f"接管陈旧锁（原持有者 pid {pid} 已不在）；{stale_lock_note(done, total)}"
        release_lock()
    else:
        note = ""
    here.mkdir(parents=True, exist_ok=True)
    (here / "pid").write_text(str(os.getpid()), encoding="utf-8")
    return True, note


def stale_lock_note(done: int, total: int) -> str:
    """接手陈旧锁时把「上一轮跑到哪儿」说出口：被打断在 3/254 和被打断在 254/254 查法不同。

    恢复只在正常收尾的路上（每个变异跑完在 finally 里按字节写回），SIGKILL 不走这条路 ⇒
    门自己不知道自己是被打断的，外面看管道 rc 也看不出来（2026-12-03 实测：后台 `| tail`
    报 exit 0 时 python 还在跑，工作树停在一个未还原的变异体上）。
    """
    if total <= 0 or done < 0:
        return "上一轮跑到哪儿读不出（进度读数形状不认识）⇒ 开工前自己核一遍工作树"
    if done == 0:
        return "上一轮一条变异都没开始就断了 ⇒ 大概不是门里哪条判据的事，先看它为什么没跑起来"
    if done >= total:
        return f"上一轮看着跑完了（{done}/{total}）却没回收锁 ⇒ 收尾那一步被打断，工作树要自己核"
    return (f"上一轮被打断在 {done}/{total} ⇒ 恢复只在正常收尾的路上，"
            "被打断时文件可能还留着变异体，开工前核一遍工作树")


def read_progress(here: pathlib.Path) -> str:
    """进度读数读不到就回空串：接管陈旧锁这件事不该因为少一个文件而卡住。"""
    try:
        return (here / PROGRESS_NAME).read_text(encoding="utf-8").strip()
    except OSError:
        return ""


def write_progress(done: int, total: int, name: str) -> None:
    """进度写进锁目录（同一套原子替换）：中途被杀只会留下上一轮完整读数。"""
    here = lock_path()
    if here.is_dir():
        write_atomic(here / PROGRESS_NAME, f"{done}/{total} {name}".rstrip().encode("utf-8"))


def restore_leftovers(records: dict[pathlib.Path, bytes]) -> list[str]:
    """收尾复核：开工时记下的原样，跑完还得是那个样。

    按开工读数比，不按 HEAD 比——带着未提交改动跑门是正常用法（门版本要从仓里读那条说的
    就是这件事），按 HEAD 比会把人自己的手活喊成残留。
    """
    leftovers: list[str] = []
    for path, data in records.items():
        try:
            same = path.read_bytes() == data
        except OSError:
            same = False
        if not same:
            leftovers.append(str(path))
    return leftovers


def release_lock() -> None:
    here = lock_path()
    with contextlib.suppress(OSError):
        (here / "pid").unlink(missing_ok=True)
        (here / PROGRESS_NAME).unlink(missing_ok=True)
        here.rmdir()


def runner_of(mutant: dict) -> str:
    """条目的 runner 优先；没写就按 pkg 后缀推断，免得脚本被当成 crate 去 `cargo test`。"""
    explicit = mutant.get("runner")
    if explicit:
        return explicit
    pkg = mutant["pkg"]
    if pkg.endswith(".py"):
        return "python"
    if pkg.endswith(".sh"):
        return "bash"
    return "cargo"


def select(pkgs: list[str], files: list[str] | None = None) -> list[dict]:
    chosen = MUTANTS if not pkgs else [mutant for mutant in MUTANTS if mutant["pkg"] in pkgs]
    if files:
        wanted = {name.replace("\\", "/") for name in files if name}
        # `--files` 只描述 cargo 的改动面：python/bash 目标不是 cargo target，按 --pkg
        # 选中即跑。否则 CI 拼出来的「脚本 + 任意 crate .rs」会把脚本的自变异整包过滤掉。
        chosen = [
            mutant for mutant in chosen
            if runner_of(mutant) != "cargo" or mutant["file"] in wanted
        ]
    return chosen


def shard_key(mutant: dict) -> int:
    """稳定分片键：file+name 的 crc32。不依赖登记表顺序、不依赖进程与对象身份——
    同一条在任何检出、任何一次运行里都落同一片；新增条目只挪它自己，不重排别人。"""
    return zlib.crc32((mutant["file"] + "\0" + mutant["name"]).encode("utf-8"))


def select_shard(mutants: list[dict], i: int, n: int) -> list[dict]:
    return [mutant for mutant in mutants if shard_key(mutant) % n == i - 1]


def partition_report(mutants: list[dict], n: int) -> dict:
    """纯计算：n 片是不是全表的干净划分。covers_all 按集合（有没有漏），
    disjoint 按重数（有没有一条落多片）——两个判据分开，坏法才能各自点名。"""
    shards = [select_shard(mutants, i, n) for i in range(1, n + 1)]
    union = [mutant["name"] for shard in shards for mutant in shard]
    registered = {mutant["name"] for mutant in mutants}
    return {
        "counts": [len(shard) for shard in shards],
        "covers_all": set(union) == registered,
        "disjoint": len(union) == len(set(union)),
    }


VERDICT_LINE = re.compile(
    r"^(caught|CRASH-KILL|HANG-KILL|TIMEOUT|LOCK-WAIT|SURVIVED|NO-OUTPUT|FALSE-KILL|UNNAMED)\s+(.+?)(?:\s\s\[.*)?$",
    re.M,
)


def verdicts_from_log(text: str) -> list[tuple[str, str]]:
    """只认行首的判决行：结尾缩进的 TIMEOUT/HANG-KILL 清单是汇总不是判决，
    算进去会把同一条计两次。名字里有空格与中文，按 `  [` 分隔截断。"""
    return [(match.group(2), match.group(1)) for match in VERDICT_LINE.finditer(text)]


def coverage_report(mutants: list[dict], logs: list[str]) -> dict:
    """各片日志合起来是否恰好覆盖全表：缺判决/_unknown/重复/非杀死都单列点名。"""
    registered = [mutant["name"] for mutant in mutants]
    seen: dict[str, list[str]] = {}
    for text in logs:
        for name, kind in verdicts_from_log(text):
            seen.setdefault(name, []).append(kind)
    kills = ("caught", "CRASH-KILL", "HANG-KILL")
    return {
        "missing": sorted(set(registered) - set(seen)),
        "unknown": sorted(set(seen) - set(registered)),
        "duplicated": sorted(name for name, kinds in seen.items() if len(kinds) > 1),
        "not_killed": sorted({name for name, kinds in seen.items() if any(kind not in kills for kind in kinds)}),
        "caught": sum(kinds.count("caught") for kinds in seen.values()),
        "crash": sum(kinds.count("CRASH-KILL") for kinds in seen.values()),
        "hang": sum(kinds.count("HANG-KILL") for kinds in seen.values()),
    }


def partition_audit(n: int, logs_dir: pathlib.Path | None) -> int:
    """聚合门：划分本身必须是干净划分；给了日志再逐条对账。
    读不到日志、缺条目、重条目、不认识条目、非杀死判决 ⇒ 全判红（读不到不等于跑过了）。"""
    if not MUTANTS:
        print("NO MUTANTS REGISTERED：聚合模式全表为空 ⇒ 判红。")
        return 1
    report = partition_report(MUTANTS, n)
    detail = ", ".join(f"片{i}={count}" for i, count in enumerate(report["counts"], 1))
    print(f"PARTITION {n} 片：{detail}（共 {len(MUTANTS)} 条）")
    red = False
    if not report["covers_all"]:
        print("PARTITION BROKEN：各片并集 ≠ 全表（有漏片）⇒ 判红")
        red = True
    if not report["disjoint"]:
        print("PARTITION BROKEN：同一条落进多片（重复）⇒ 判红")
        red = True
    if logs_dir is None:
        return 1 if red else 0
    files = sorted(path for path in logs_dir.glob("*.log") if path.is_file())
    if not files:
        print(f"NO SHARD LOGS：{logs_dir} 下没有 *.log ⇒ 判红（读不到不等于跑过了）")
        return 1
    cov = coverage_report(MUTANTS, [path.read_text(encoding="utf-8", errors="replace") for path in files])
    print(f"COVERAGE {len(files)} 份日志：caught {cov['caught']} + crash {cov['crash']} + hang {cov['hang']}（全表 {len(MUTANTS)} 条）")
    for label, names in (("缺判决", cov["missing"]), ("不认识条目", cov["unknown"]),
                         ("重复判决", cov["duplicated"]), ("非杀死", cov["not_killed"])):
        if names:
            print(f"COVERAGE BROKEN：{label} {len(names)} 条 ⇒ 判红：{', '.join(names[:20])}")
            red = True
    return 1 if red else 0


TEST_MODULE = re.compile(r"#\[cfg\(test\)\]\s*mod\s+\w+")


def preflight(mutants: list[dict], *, root: pathlib.Path = ROOT) -> list[str]:
    """跑测试之前先把文件与锚点查一遍：路径写错/锚点漂移要立刻报全，不等到跑一半才崩。

    锚点落在 `#[cfg(test)] mod ...` 之后也算错：改测试代码不会改产品行为，
    这类变异就算「没抓住」也不说明断言弱，只会把债账搅浑（拆模块时真踩到过）。
    """
    problems: list[str] = []
    for mutant in mutants:
        runner = runner_of(mutant)
        try:
            targets = declared_targets(mutant)
        except ValueError as exc:
            problems.append(f"{mutant['name']}: {exc}")
            targets = []
        if targets and runner != "cargo":
            problems.append(f"{mutant['name']}: {runner} 目标不支持 target/targets")
        try:
            test_args = test_args_of(mutant)
        except ValueError as exc:
            problems.append(f"{mutant['name']}: {exc}")
            test_args = None
        if test_args is not None and runner not in ("python", "bash"):
            problems.append(f"{mutant['name']}: {runner} 目标不支持 test_args")
        for target in targets:
            problem = target_problem(mutant["pkg"], target, root=root)
            if problem:
                problems.append(f"{mutant['name']}: target {target!r} {problem}")

        raw = mutant["file"]
        if "\\" in raw:
            problems.append(f"{mutant['name']}: 路径含反斜杠（Linux 打不开）: {raw}")
            continue
        path = root / raw
        if not path.is_file():
            problems.append(f"{mutant['name']}: 文件不存在: {raw}")
            continue
        text = path.read_text(encoding="utf-8")
        count = text.count(mutant["old"])
        if count != 1:
            problems.append(f"{mutant['name']}: 锚点出现 {count} 次（{raw}）")
            continue
        anchor = text.find(mutant["old"])
        if runner == "python":
            matches = [m.start() for m in SELFTEST_FUNC.finditer(text)]
            at = matches[-1] if matches else -1
            label = "自测函数"
        elif runner == "bash":
            marker = selftest_marker(runner)
            at = text.rfind(marker)
            label = marker
        else:
            # cargo 侧仍按原口径：只认 `#[cfg(test)] mod xxx`，
            # 放宽成裸 `#[cfg(test)]` 会把 trit-build 的 4 条正常条目误判成"落在测试里"。
            matches = [m.start() for m in TEST_MODULE.finditer(text)]
            at = matches[-1] if matches else -1
            label = "#[cfg(test)] mod"
        if at >= 0 and anchor > at:
            problems.append(f"{mutant['name']}: 锚点落在测试/自测代码里（{raw}，{label} 之后）")
    return problems


def classify(out: str, rc: int, runner: str) -> tuple[str, str]:
    """把一次变异运行的结果判成五类：caught / false_kill / crash / unnamed / inconclusive。

    rc==0 的"存活"由调用方先判，不在这里。
    返回 (kind, detail)：caught 的 detail 是点名，crash 的 detail 是崩溃提示。
    这一层是门最容易被改坏的地方（编译红当抓住、把崩溃当断言各踩过一次），
    所以抽成纯函数，由 `--self-test` 用合成输出逐类钉住。
    """
    syntax = RUNNERS[runner]["syntax"]
    if not out.strip():
        # 一条输出都没有 ⇒ 测试根本没跑起来（被杀、被锁挡在编译前）。
        # 这类"红"最容易被当成抓住：昨晚手工杀掉死循环的测试 exe，cargo 空输出退出，
        # 门就把那条记成了 caught。单列成没结论，判红。
        return "inconclusive", "无输出：进程没跑完就被杀或没跑起来"
    # 只认工具链自己打的诊断：断言行的例名里可能出现 "SyntaxError" 这类字样，
    # 把断言文本当成编译失败就会把"真抓住"误判成假杀（门自测第一版就这么翻车）。
    # lstrip 不是装饰：`ci_budget / secret_wiring / oops` 印的是缩进的 `  FAIL <例名>`，
    # 不认缩进 ⇒ 这 50 条既进不了 diag 剔除、也点不出名，全落 unnamed（2026-11-03 全表普查实测）。
    diag = "\n".join(line for line in out.splitlines() if not line.lstrip().startswith("FAIL "))
    if "could not compile" in diag or any(tok in diag for tok in syntax.split("|")):
        # 变异让代码编不过 ⇒ 测试根本没跑，这条"红"不证明任何断言。
        return "false_kill", ""
    named = next((line for line in out.splitlines() if "FAILED" in line), None)
    if runner in ("python", "bash"):
        # 门脚本自测面的点名方式各不相同，按能点名的优先：
        #   `FAIL <例名>`（module_budget / publish_graph / bash 冒烟脚本）、
        #   `SELF-TEST FAIL: <规则>`（hazard_gate）、
        #   裸 `assert` 抛出的 `AssertionError: <话>`（pr_hygiene）—— 那也是断言。
        for probe in (
            lambda: next((l for l in out.splitlines() if l.lstrip().startswith(("FAIL ", "FAIL:"))), None),
            lambda: next((l for l in out.splitlines() if "SELF-TEST FAIL" in l), None),
            lambda: next(
                (
                    "断言失败: {} ｜ 位置 {}".format(
                        l.split("AssertionError", 1)[-1].strip(": ").strip() or "(无消息)",
                        next(
                            (
                                f"{m.group(1).rsplit('/', 1)[-1].rsplit(chr(92), 1)[-1]}:{m.group(2)} in {m.group(3)}"
                                for m in reversed(
                                    [
                                        fr
                                        for fr in re.finditer(
                                            r'File "([^"]+)", line (\d+), in (\S+)', out
                                        )
                                    ]
                                )
                                if "mutation_check" not in m.group(1)
                            ),
                            "?",
                        ),
                    )
                    for l in out.splitlines()
                    if "AssertionError" in l
                ),
                None,
            ),
        ):
            if named is None:
                named = probe()
        if named is not None and "self-test:" in out:
            tally = next((l for l in out.splitlines() if "self-test:" in l), "")
            named = f"{named.strip()} ｜ {tally.strip()}"
    tests = sorted({m.group(1) for m in re.finditer(r"^---- (\S+) stdout ----", out, re.M)})
    if named is None and tests:
        named = " / ".join(tests) + " 断言失败"
    if named is None:
        # 没有断言痕迹，只有进程异常退出（Windows 上常见 0xC00000FD 栈溢出、
        # 0xC0000005 访问违例；Linux 上是 signal: 6/11）。这类"红"只证明
        # 去掉守卫会炸，不证明有断言钉住它 ⇒ 单列成 CRASH-KILL，不与断言混计。
        crash = rc < 0 or rc >= 0xC0000000 or bool(
            re.search(r"overflowed its stack|signal: \d+|exit code: 0xc00000", out)
        ) or (
            runner == "python"
            and "Traceback (most recent call last)" in out
            and "AssertionError" not in out
        )
        if crash:
            hint = next(
                (
                    line.strip()
                    for line in out.splitlines()
                    if "overflowed" in line or "exit code" in line or "signal:" in line
                ),
                f"rc={rc}",
            )
            return "crash", hint
        return "unnamed", ""
    return "caught", named.strip()


def overlay_entries(porcelain: str) -> list[tuple[str, str]]:
    """`git status --porcelain` 的行 → [(相对路径, "copy"|"delete")]。

    并行片要在**独立检出**里还原「本树这一刻的内容」：改动/未跟踪的文件拷进去，
    已删的文件在那边也删掉——否则那棵树比原树多文件，测试看见的是幻影。
    重命名拆成「删旧 + 拷新」：只拷新的话旧路径还留在那边。
    """
    entries: list[tuple[str, str]] = []
    for line in porcelain.splitlines():
        if len(line) < 4:
            continue
        rest = line[3:]
        if " -> " in rest:
            old, new = rest.split(" -> ", 1)
            entries.append((old.strip().strip('"'), "delete"))
            entries.append((new.strip().strip('"'), "copy"))
            continue
        action = "delete" if line[0] == "D" or line[1] == "D" else "copy"
        entries.append((rest.strip().strip('"'), action))
    return entries


def overlay_copy(root: pathlib.Path, dest: pathlib.Path, entries: list[tuple[str, str]]) -> None:
    for rel, action in entries:
        src, dst = root / rel, dest / rel
        if action == "delete":
            with contextlib.suppress(OSError):
                dst.unlink()
        elif src.is_file():
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src, dst)


def git_text(args: list[str], root: pathlib.Path) -> str | None:
    """读一条 git 读数；失败回 None（调用方据此判红，不猜）。"""
    proc = subprocess.run(["git", "-C", str(root), *args], stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, text=True, encoding="utf-8", errors="replace")
    return proc.stdout if proc.returncode == 0 else None


def run_parallel(mutants: list[dict], n: int, pkgs: list[str], only: str, files: list[str]) -> int:
    """开 n 棵临时检出并行跑分片，再按全表对账。

    为什么必须临时检出：门是**就地改文件**跑的（同树一把锁 + 共享 target），
    两片同树会互相踩。临时检出各自带独立锁，原树只被读。
    """
    root = ROOT
    commit = (git_text(["rev-parse", "HEAD"], root) or "").strip()
    if not commit:
        print("PARALLEL FAILED：读不出 HEAD（这不像是 git 检出）⇒ 判红")
        return 1
    entries = overlay_entries(git_text(["status", "--porcelain"], root) or "")
    tmp = pathlib.Path(tempfile.mkdtemp(prefix="trit-mutparallel-"))
    workers: list[pathlib.Path] = []
    procs: list[tuple[int, subprocess.Popen, object, pathlib.Path]] = []
    results: list[tuple[int, int, pathlib.Path]] = []
    started = time.monotonic()
    try:
        for i in range(1, n + 1):
            dest = tmp / f"w{i}"
            proc = subprocess.run(["git", "-C", str(root), "worktree", "add", "--detach", str(dest), commit],
                                  stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                  encoding="utf-8", errors="replace")
            if proc.returncode != 0:
                print(f"PARALLEL FAILED：第 {i} 棵检出建不起来（rc={proc.returncode}）：{proc.stdout.strip()} ⇒ 判红")
                return 1
            workers.append(dest)
            overlay_copy(root, dest, entries)
        child_args: list[str] = []
        for pkg in pkgs:
            child_args += ["--pkg", pkg]
        if only:
            child_args += ["--only", only]
        if files:
            child_args += ["--files", ",".join(files)]
        for i, dest in enumerate(workers, 1):
            log_path = tmp / f"shard{i}.log"
            handle = log_path.open("w", encoding="utf-8")
            env = {**os.environ, "PYTHONUTF8": "1", "PYTHONIOENCODING": "utf-8"}
            # 脚本要从**这棵树**里取：锁目录按 __file__ 定位，跑原树那份会让四片抢同一把锁
            script = str(dest / "scripts" / "mutation_check.py")
            procs.append((i, subprocess.Popen([sys.executable, script, *child_args, "--shard", f"{i}/{n}"],
                                              cwd=str(dest), stdout=handle, stderr=subprocess.STDOUT, env=env),
                          handle, log_path))
        deadline = time.monotonic() + PARALLEL_TIMEOUT_SECS
        for i, proc, handle, log_path in procs:
            remaining = max(1.0, deadline - time.monotonic())
            try:
                rc = proc.wait(timeout=remaining)
            except subprocess.TimeoutExpired:
                # 整棵子树杀：cargo 死了、它拉起的测试 exe 还会原地烧核
                kill_tree(proc)
                rc = TIMEOUT_RC
            with contextlib.suppress(Exception):
                handle.close()
            results.append((i, rc, log_path))
        logs = [path.read_text(encoding="utf-8", errors="replace") for _, _, path in results]
        cov = coverage_report(mutants, logs)
        problems = [f"片{i} rc={rc}（不是 0：片里有没结论的条目，见日志）"
                    for i, rc, _ in results if rc != 0]
        for label, names in (("缺判决", cov["missing"]), ("不认识条目", cov["unknown"]),
                             ("重复判决", cov["duplicated"]), ("非杀死", cov["not_killed"])):
            problems += [f"{label}: {name}" for name in names]
        elapsed = time.monotonic() - started
        detail = ", ".join(f"片{i}={len(select_shard(mutants, i, n))}" for i in range(1, n + 1))
        print(f"PARALLEL {n}：{detail}（共 {len(mutants)} 条，各在独立检出里跑，{elapsed:.0f}s）")
        print(f"PARALLEL 汇总：caught {cov['caught']} + crash {cov['crash']} + hang {cov['hang']}"
              f"（全表 {len(mutants)} 条）")
        if problems:
            keep = root / ".agent" / "logs" / f"mutation-parallel-{time.strftime('%Y%m%dT%H%M%SZ', time.gmtime())}"
            with contextlib.suppress(OSError):
                keep.mkdir(parents=True, exist_ok=True)
                for _, _, path in results:
                    shutil.copy2(path, keep / path.name)
            print(f"PARALLEL RED（{len(problems)} 条问题）：")
            for problem in problems:
                print(f"  {problem}")
            print(f"  分片日志留档：{keep}")
            return 1
        return 0
    finally:
        for _, proc, handle, _ in procs:
            if proc.poll() is None:
                kill_tree(proc)
            with contextlib.suppress(Exception):
                handle.close()
        for path in workers:
            subprocess.run(["git", "-C", str(root), "worktree", "remove", "--force", str(path)],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.run(["git", "-C", str(root), "worktree", "prune"],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        shutil.rmtree(tmp, ignore_errors=True)


def covered_source(path: str) -> bool:
    """这个改动文件是否属于「必须登记变异」的源码面。

    只认 `crates/<pkg>/src/**`，且 `<pkg>` 不在 EXEMPT：tests/benches/examples 改动
    本来就不是产品行为；EXEMPT 的伞包按定义没有可钉的判定，也不逼登记。
    """
    parts = path.split("/")
    if len(parts) < 4 or parts[0] != "crates" or parts[2] != "src":
        return False
    return parts[1] not in EXEMPT


def unregistered_sources(
    files: list[str], mutants: list[dict], *, root: pathlib.Path = ROOT
) -> list[str]:
    """`--files` 里「必须登记却没有条目」的源码文件。

    文件必须仍在树上：删除型 PR 的已删文件不算漏登记（与 workflow 剔除消失靶子的口径一致）。
    """
    known = {mutant["file"] for mutant in mutants}
    missing = sorted({
        name.replace("\\", "/")
        for name in files
        if name and name.replace("\\", "/") not in known
    })
    return [name for name in missing if covered_source(name) and (root / name).is_file()]


GATE_BASELINE = pathlib.Path("scripts") / "mutant_scope_baseline.txt"
REGISTRY = pathlib.Path(".agent") / "checks" / "registry.json"
GATE_CITE = re.compile(r"scripts/([A-Za-z0-9_.-]+\.py)")
TOOL_CITE = re.compile(r"tools/([A-Za-z0-9_.-]+\.py)")


def registry_cited_gates(root: pathlib.Path = ROOT) -> dict[str, str]:
    """CI 经 `tools/checks.sh run -Ci` 间接执行的 registry fast cmd 门。

    workflow 里只点名了 `tools/checks.sh`，真正跑哪些 `scripts/*.py` 写在 registry.json
    的 `run` 字段里；只扫 workflow 文本会漏掉这些间接门。CI 默认跑 fast 且跳过
    local_only，所以只算这两类里的 cmd 检查。parse 失败不在这里判红：registry 坏时
    CI 的 `checks.sh run/audit` 自己会红，此处只是不替它臆造覆盖面。
    """
    try:
        doc = json.loads((root / REGISTRY).read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {}
    checks = doc.get("checks") if isinstance(doc, dict) else None
    if not isinstance(checks, list):
        return {}
    out: dict[str, str] = {}
    for check in checks:
        if not isinstance(check, dict) or check.get("kind") != "cmd":
            continue
        if check.get("tier") == "heavy" or check.get("local_only"):
            continue
        run = check.get("run")
        if not isinstance(run, str):
            continue
        cid = check.get("id") if isinstance(check.get("id"), str) else "?"
        for name in GATE_CITE.findall(run):
            script = root / "scripts" / name
            if script.is_file():
                out.setdefault(name, f"{REGISTRY.as_posix()}#{cid}")
    return out


def cited_gates(root: pathlib.Path = ROOT) -> dict[str, str]:
    """被 CI workflow、`tools/checks.sh` 间接执行的 registry 检查或 AGENTS.md 点名的门。

    返回 `{脚本名: 第一个点名它的位置}`。能被 CI 执行、能决定红绿的 `scripts/*.py`，
    就是在替人做判决；workflow 只点名 `tools/checks.sh` 时，从 registry.json 的
    fast cmd `run` 里继续找同一批门。
    """
    sites: dict[str, str] = {}
    workflows_dir = root / ".github" / "workflows"
    sites_seen: list[pathlib.Path] = sorted([*workflows_dir.glob("*.yml"),
                                            *workflows_dir.glob("*.yaml")])
    sites_seen.append(root / "AGENTS.md")
    for path in sites_seen:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for name in GATE_CITE.findall(text):
            if (root / "scripts" / name).is_file():
                sites.setdefault(name, path.relative_to(root).as_posix())
    for name, where in registry_cited_gates(root).items():
        sites.setdefault(name, where)
    return sites


def registry_cited_tools(root: pathlib.Path = ROOT) -> dict[str, str]:
    """registry fast cmd 里点名的 `tools/*.py` 门禁（与 scripts 门同一口径）。"""
    try:
        doc = json.loads((root / REGISTRY).read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return {}
    checks = doc.get("checks") if isinstance(doc, dict) else None
    if not isinstance(checks, list):
        return {}
    out: dict[str, str] = {}
    for check in checks:
        if not isinstance(check, dict) or check.get("kind") != "cmd":
            continue
        if check.get("tier") == "heavy" or check.get("local_only"):
            continue
        run = check.get("run")
        if not isinstance(run, str):
            continue
        cid = check.get("id") if isinstance(check.get("id"), str) else "?"
        for name in TOOL_CITE.findall(run):
            if (root / "tools" / name).is_file():
                out.setdefault(name, f"{REGISTRY.as_posix()}#{cid}")
    return out


def cited_tools(root: pathlib.Path = ROOT) -> dict[str, str]:
    """被 CI workflow 或 registry fast cmd 点名的 `tools/*.py` 门禁。

    AGENTS.md 里点名的工具里有一批是操作辅助命令（declutter / git_safe / pitfalls /
    signal 等，没有自测面），不是 CI 判决门；tools 口径只认真正在 CI/registry 跑的门。
    """
    sites: dict[str, str] = {}
    workflows_dir = root / ".github" / "workflows"
    sites_seen: list[pathlib.Path] = sorted([*workflows_dir.glob("*.yml"),
                                            *workflows_dir.glob("*.yaml")])
    for path in sites_seen:
        try:
            text = path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for name in TOOL_CITE.findall(text):
            if (root / "tools" / name).is_file():
                sites.setdefault(name, path.relative_to(root).as_posix())
    for name, where in registry_cited_tools(root).items():
        sites.setdefault(name, where)
    return sites


def load_gate_baseline(root: pathlib.Path = ROOT) -> tuple[set[str], list[str]]:
    """`scripts/mutant_scope_baseline.txt`：冻结的欠账清单，一行一个 `scripts/<门禁>.py`。"""
    try:
        text = (root / GATE_BASELINE).read_text(encoding="utf-8")
    except OSError:
        return set(), [f"{GATE_BASELINE.name} 读不到 ⇒ 哪些门禁还没有变异条目没人记"
                       "（删掉清单不等于都补齐了）"]
    frozen: set[str] = set()
    problems: list[str] = []
    for lineno, line in enumerate(text.splitlines(), 1):
        row = line.split("#", 1)[0].strip()
        if not row:
            continue
        name = row[len("scripts/"):] if row.startswith("scripts/") else ""
        if not name or not (root / "scripts" / name).is_file():
            problems.append(f"gate-baseline-bad-line={lineno}: {row}"
                            "（写 `scripts/<门禁>.py`，文件还得在）")
            continue
        if name in frozen:
            problems.append(f"gate-baseline-dup={name}（同一行写了两遍）")
            continue
        frozen.add(name)
    return frozen, problems


def gate_scope_audit(mutants: list[dict], *, root: pathlib.Path = ROOT) -> list[str]:
    """每道门都要有自己的变异条目；欠的账冻结在清单里，只许减少。

    这一面原先没人管：`--files` 只逼 `crates/<pkg>/src/**`，脚本改动的登记全靠人记得，
    新门（自己就是判决者）可以一条变异都没有就合进来，CI 也不会问。
    「门」= 被 CI workflow 或 AGENTS.md 点名的 `scripts/*.py`。
    """
    frozen, problems = load_gate_baseline(root)
    registered = {mutant["pkg"] for mutant in mutants}
    for name, where in sorted(cited_gates(root).items()):
        if name in frozen or f"scripts/{name}" in registered:
            continue
        problems.append(f"gate-no-mutants=scripts/{name}（{where} 点名它 ⇒ 它替人做判决，"
                        "却一条变异都没有：补登记，别把门禁自己放进盲区）")
    for name, where in sorted(cited_tools(root).items()):
        if f"tools/{name}" in registered:
            continue
        problems.append(f"tool-gate-no-mutants=tools/{name}（{where} 点名它 ⇒ 它替人做判决，"
                        "却一条变异都没有：补登记，别把门禁自己放进盲区）")
    for name in sorted(frozen):
        if name not in cited_gates(root):
            problems.append(f"gate-baseline-stale=scripts/{name}（已经不被点名 ⇒ 清单该减）")
        elif f"scripts/{name}" in registered:
            problems.append(f"gate-baseline-stale=scripts/{name}（已有变异条目 ⇒ 清单该减）")
    return problems


def main(pkgs: list[str], only: str = "", shard: tuple[int, int] | None = None,
         partition: int = 0, logs: str = "", files: list[str] | None = None,
         parallel: int = 0, gate_scope: bool = False) -> int:
    # Windows 控制台默认可能是 GBK；变异名里有中国字与 Ł，统一按 UTF-8 输出。
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if gate_scope:
        gaps = gate_scope_audit(MUTANTS)
        if gaps:
            print(f"门禁面判红（{len(gaps)} 处）：")
            for line in gaps:
                print("  " + line)
            print("修法：给这道门补一条变异（锚点 + 对应测试名），或把它从 workflow / "
                  "AGENTS.md 里的点名删掉；清单只许减少，不许为新欠账加行。")
            return 1
        print(f"OK 门禁面：{len(cited_gates())} 道 scripts 门、{len(cited_tools())} 道 tools 门"
              "都有变异条目或冻结在清单里")
        return 0
    if partition:
        return partition_audit(partition, pathlib.Path(logs) if logs else None)
    mutants = select(pkgs, files)
    # fail-closed（**逐目标**）：某个目标在登记表里 0 条时，"它绿了"没有任何含义。
    # 多个目标一起选中时更危险——别的目标有变异可杀，这个目标会被静默跳过
    # （2026-11-02 的 trit-immune 就是这样在 CI 报 14s 通过的）。
    # 唯一的松口是 EXEMPT：必须是"纯转发/无判决面"这种**可自证**的理由，自证一失效就判红。
    counts = {pkg: sum(1 for mutant in MUTANTS if mutant["pkg"] == pkg) for pkg in pkgs}
    uncovered = [pkg for pkg, n in counts.items() if n == 0]
    unexplained = [pkg for pkg in uncovered if pkg not in EXEMPT]
    stale = [pkg for pkg in uncovered if pkg in EXEMPT and has_own_logic(pkg)]
    if unexplained or stale:
        scope = ", ".join(unexplained or ["(全仓)"]) if unexplained else ", ".join(stale)
        print(f"NO MUTANTS REGISTERED：{scope} 在 MUTANTS 里是 0 条 ⇒ 判红。"
              "补登记（锚点 + 对应测试名），或确认它是纯转发后登记进 EXEMPT 并写理由。")
        for pkg in stale:
            print(f"EXEMPT 过期：{pkg} 已经有自己的 fn/impl 了，豁免不再成立 ⇒ 请补登记变异。")
        return 1
    for pkg in uncovered:
        print(f"EXEMPT（已自证无自有逻辑）: {pkg} —— {EXEMPT[pkg]}")
    # `--files` 是 CI 的改动面：选中的源码文件必须真的有条目，否则这个文件没被任何变异覆盖。
    # 只查 crates/<pkg>/src/** 且文件仍在 HEAD 上：tests/benches/examples 改动不要求变异，
    # EXEMPT 的 crate 不逼登记，删除型 PR 的已删文件也不该判红。
    if files:
        missing_src = unregistered_sources(files, MUTANTS, root=ROOT)
        if missing_src and not mutants:
            print("UNREGISTERED CHANGED FILES：改动的源码文件没有变异条目，选中 0 条 ⇒ 判红。")
            for name in missing_src:
                print(f"  {name}")
            print("补登记（锚点 + 对应测试名）；纯转发/无判决面的包先进 EXEMPT 并写理由。")
            return 1
        if missing_src:
            print("UNREGISTERED CHANGED FILES（仅提醒，不判红）：这些改动源码文件没有变异条目，本次不会跑到：")
            for name in missing_src:
                print(f"  {name}")
            print("同一批里有别的条目在跑，所以不判红；补登记后这些文件才会被覆盖。")
    if not mutants:
        if not pkgs:
            print("NO MUTANTS REGISTERED：（全仓）MUTANTS 是空的 ⇒ 判红。")
            return 1
        return 0
    if pkgs:
        selected = {pkg: 0 for pkg in pkgs}
        for mutant in mutants:
            selected[mutant["pkg"]] = selected.get(mutant["pkg"], 0) + 1
        detail = ", ".join(f"{pkg}={selected[pkg]}/{counts[pkg]}" for pkg in sorted(counts))
        print(f"只跑所选包（{detail}）：{len(mutants)} 个变异")
    if only:
        picked = [m for m in mutants if only in m["name"]]
        if not picked:
            print(f"NO MUTANTS MATCHED --only {only!r}：{len(mutants)} 条里一条都没选中 ⇒ 判红（打错字不等于跑过了）")
            return 1
        print(f"PARTIAL RUN --only {only!r}：{len(picked)}/{len(mutants)} 条 —— 这不是全量复跑，CI 仍按包跑全部")
        mutants = picked
    if parallel > 1:
        if shard is not None:
            print("--parallel 与 --shard 不能同时给：并行模式自己分片 ⇒ 用法错误")
            return 2
        if len(mutants) > 1:
            return run_parallel(mutants, min(parallel, len(mutants)), pkgs, only, files or [])
        print(f"PARALLEL {parallel}：只有 {len(mutants)} 条，退化成单跑")
    if shard is not None:
        i, n = shard
        picked = select_shard(mutants, i, n)
        print(f"SHARD {i}/{n}: {len(picked)}/{len(mutants)} 条 —— 这不是全量复跑；各片必须在**不同检出**里跑（同树有单实例锁与共享文件）")
        if not picked:
            print(f"SHARD {i}/{n}: 0 条（真空集：登记条目都落在别的片）⇒ 本片放行")
            return 0
        mutants = picked
    held, lock_note = acquire_lock()
    if not held:
        print(f"REFUSED：{lock_note}")
        return 1
    if lock_note:
        print(f"锁：{lock_note}")
    try:
        return _run(mutants)
    finally:
        release_lock()


def tally(
    total: int, survived: int, false_kills: int, crash_kills: int,
    timed_out: int, hang_kills: int, no_output: int, unnamed: int,
    lock_waits: int = 0,
) -> tuple[int, bool]:
    """抓住多少条，以及门该不该判红。

    `unnamed` = 进程 rc≠0 但既没有断言点名也没有崩溃签名：磁盘写满导致链接失败、
    cargo 不在 PATH、harness 自己报错都落这一格。它不证明任何断言钉住了什么 ⇒
    既不能计成抓住，也不能静默算过（原先就是把它计进 killed，于是环境一坏门反而"全绿"）。
    `lock_waits` 同理：等 target 目录锁等超时被杀的条目没有结论，既不算抓住也不算存活，
    但要判红（重跑一次就好，绝不能把"没跑起来"读成"绿"）。
    `crash` / `hang` 单列但维持不判红：崩溃至少证明把守卫去掉会炸，只是没有断言兜着；
    hang 是登记表声明的死循环，无断言可钉。
    """
    killed = (total - survived - false_kills - crash_kills
              - timed_out - hang_kills - no_output - unnamed - lock_waits)
    return killed, bool(survived or false_kills or timed_out or no_output or unnamed or lock_waits)


def baseline_problem(
    key: tuple[object, ...],
    pkg: str,
    filt: str,
    runner: str,
    targets: list[str],
    test_args: list[str] | None = None,
    features: list[str] | None = None,
) -> str | None:
    """基线自检：声明的**每个** target 都必须真跑到测试。

    `ran_any` 看的是整条输出，多个 target 一起跑时「一个 target 有测试」就会掩盖另一个
    target 0 个测试（`--lib` 1 条 + `--test wire` 0 条仍算绿）。这里按 target 分开跑基线：
    少编译一次的时间，换「声明的 target 真被测到」这条口径。返回人话错误，None = 放行。
    """
    specs = [[target] for target in targets] if len(targets) > 1 else [targets]
    for spec in specs:
        result = run_tests(pkg, filt, runner, targets=spec or None,
                           features=features, test_args=test_args)
        label = key if len(targets) <= 1 else f"{key} target={spec[0]}"
        if result.returncode == LOCK_WAIT_RC:
            return f"BASELINE LOCK-WAIT：{label}\n{result.stdout[-1200:]}"
        if result.returncode == TIMEOUT_RC:
            return f"BASELINE TIMEOUT：{label}\n{result.stdout[-1200:]}"
        if result.returncode != 0:
            return f"BASELINE RED: {label}\n{result.stdout[-2000:]}"
        if spec and not ran_any(result.stdout):
            return (
                f"BASELINE NO TESTS：{label}\n"
                "声明的 target 里 filter 没匹配到任何测试 ⇒ 判红（fail-closed，"
                "不能把“0 个测试”算成基线绿）。"
            )
    return None


def _run(mutants: list[dict]) -> int:
    problems = preflight(mutants, root=ROOT)
    if problems:
        print(f"PREFLIGHT FAILED（{len(problems)}/{len(mutants)} 条）:")
        for problem in problems:
            print(f"  {problem}")
        return 1

    baseline: dict[tuple[object, ...], bool] = {}
    timed_out: list[str] = []
    hang_kills: list[str] = []
    lock_waits: list[str] = []
    no_output: list[str] = []
    survived = 0
    false_kills: list[str] = []
    crash_kills: list[str] = []
    unnamed: list[str] = []
    originals: dict[pathlib.Path, bytes] = {}
    total = len(mutants)
    write_progress(0, total, "")
    for index, mutant in enumerate(mutants, start=1):
        pkg = mutant["pkg"]
        filt = mutant["filter"]
        runner = runner_of(mutant)
        targets = declared_targets(mutant)
        test_args = test_args_of(mutant)
        features = mutant.get("features") or []
        key = (pkg, filt, runner, tuple(targets),
               None if test_args is None else tuple(test_args), tuple(features))
        if key not in baseline:
            problem = baseline_problem(key, pkg, filt, runner, targets, test_args,
                                       features=features)
            if problem:
                print(problem)
                return 1
            baseline[key] = True

        path = ROOT / mutant["file"]
        original_bytes = path.read_bytes()
        # setdefault 不是赋值：同一文件被多条变异轮流改，记的必须是开工第一手那份原样。
        # 写成赋值时，只要有一轮恢复悄悄失败，下一轮就把残留当成"原样"，收尾复核必然自证通过。
        originals.setdefault(path, original_bytes)
        # 与 preflight 的 read_text 同口径（通用换行）：CRLF 工作树里锚点仍按 \n 匹配
        original = original_bytes.decode("utf-8").replace("\r\n", "\n")
        count = original.count(mutant["old"])
        if count != 1:
            print(f"BAD MUTANT {mutant['name']}: anchor 出现 {count} 次")
            return 1

        # newline="" 是硬要求：默认写回会把整篇 \n 翻成 \r\n（Windows），
        # bash/sh 见到 \r 直接语法错，结果被误判成"崩溃"而不是断言——本地与 CI 就分叉了。
        write_atomic(path, original.replace(mutant["old"], mutant["new"]).encode("utf-8"))
        # 声明了 hang_secs 的变异：拆掉终止守卫后测试永不返回，短超时即可判死循环
        hang = hang_secs_of(mutant)
        try:
            result = run_tests(pkg, filt, runner, timeout=hang, targets=targets,
                               features=features, test_args=test_args)
        finally:
            # 恢复按字节，保证工作树回到原样（换行风格也不许被门顺手改掉）
            write_atomic(path, original_bytes)
            assert path.read_bytes() == original_bytes, "恢复失败"
        write_progress(index, total, mutant["name"])

        if result.returncode == LOCK_WAIT_RC:
            lock_waits.append(mutant["name"])
            print(f"LOCK-WAIT {mutant['name']}  [等 target 目录锁超时：没有结论，不算抓住也不算存活]")
            continue
        if result.returncode == TIMEOUT_RC:
            if hang is not None:
                hang_kills.append(mutant["name"])
                print(f"HANG-KILL {mutant['name']}  [登记表声明的死循环 {hang:.0f}s：无断言可钉，不计入断言抓住]")
                continue
            timed_out.append(mutant["name"])
            print(f"TIMEOUT   {mutant['name']}  [没结论：不算抓住，也不算存活]")
            continue
        if result.returncode == 0:
            if targets and not ran_any(result.stdout):
                no_output.append(mutant["name"])
                print(f"NO-OUTPUT {mutant['name']}  [声明的 target 里 0 个测试：不算存活]")
                continue
            survived += 1
            print(f"SURVIVED  {mutant['name']}")
            continue
        out = result.stdout
        kind, detail = classify(out, result.returncode, runner)
        if kind == "inconclusive":
            no_output.append(mutant["name"])
            print(f"NO-OUTPUT {mutant['name']}  [没结论：{detail}]")
            continue
        if kind == "false_kill":
            false_kills.append(mutant["name"])
            print(f"FALSE-KILL {mutant['name']}  [{runner} 编译/语法红：测试没跑，不算锁]")
            continue
        if kind == "crash":
            crash_kills.append(mutant["name"])
            print(f"CRASH-KILL {mutant['name']}  [崩溃红 {hex(result.returncode & 0xFFFFFFFF)}：{detail[:100]}]")
            continue
        if kind == "unnamed":
            unnamed.append(mutant["name"])
            print(f"UNNAMED   {mutant['name']}  [既无断言也无崩溃签名，多半是环境/工具链坏了]")
            continue
        print(f"caught    {mutant['name']}  [{detail}]")

    killed, red = tally(
        len(mutants), survived, len(false_kills), len(crash_kills),
        len(timed_out), len(hang_kills), len(no_output), len(unnamed),
        len(lock_waits),
    )
    leftovers = restore_leftovers(originals)
    if leftovers:
        print(f"收尾自证：{len(originals)} 个被改过的文件里，{len(leftovers)} 个没回到开工原样：")
        for path in leftovers:
            print(f"  - {path}")
        print("  ⇒ 门判红：这一轮的读数是拿改过的源码跑出来的，别当结论用；"
              "先 `git checkout -- <上面这些路径>`（确认不是你自己的手活再动）再重跑。")
        red = True
    else:
        print(f"收尾自证：{len(originals)} 个被改过的文件全部回到开工原样")

    print(
        f"\n断言抓住 {killed}，死循环抓住 {len(hang_kills)}，崩溃抓住 {len(crash_kills)}，"
        f"编译红假杀 {len(false_kills)}，存活 {survived}，超时 {len(timed_out)}，"
        f"锁等待 {len(lock_waits)}，无输出 {len(no_output)}，未点名 {len(unnamed)}（共 {len(mutants)}）"
    )
    for name in timed_out:
        print(f"  TIMEOUT {name}")
    for name in lock_waits:
        print(f"  LOCK-WAIT {name}")
    for name in no_output:
        print(f"  NO-OUTPUT {name}")
    for name in false_kills:
        print(f"  FALSE-KILL {name}")
    if hang_kills:
        print("  HANG-KILL（登记表声明的必然死循环：拆掉守卫会转不停，没有断言能钉住）：")
        for name in hang_kills:
            print(f"    - {name}")
    if crash_kills:
        print("  CRASH-KILL（证明守卫移除会炸，但不是断言钉住）：")
        for name in crash_kills:
            print(f"    - {name}")
    if unnamed:
        print(f"  未点名（既无断言也无崩溃签名）: {', '.join(unnamed)}")
    if red:
        print("⇒ 门判红：假杀的条目要么改成语义变异（编得过、只改行为），要么删除；"
              "超时/无输出的条目要么等锁空闲重跑，要么抬 MUTANT_TIMEOUT_SECS 并写理由；"
              "锁等待的条目等 target 目录锁释放后重跑，或给并发实例独立的 CARGO_TARGET_DIR；"
              "未点名的条目要先把它跑红的原因查清（盘满 / cargo 缺失 / harness 自身报错）；"
              "确实只会死循环的条目在登记表里写 hang_secs 声明，别让它冒充抓住。")
        return 1
    return 0


def parse_shard(text: str) -> tuple[int, int]:
    match = re.fullmatch(r"(\d+)/(\d+)", text.strip())
    if not match:
        print(f"--shard 形状不对: {text!r}（要 i/n，例如 1/4）⇒ 用法错误", file=sys.stderr)
        raise SystemExit(2)
    i, n = int(match.group(1)), int(match.group(2))
    if n < 1 or not 1 <= i <= n:
        print(f"--shard 越界: {text!r}（要 1 ≤ i ≤ n，n ≥ 1）⇒ 用法错误", file=sys.stderr)
        raise SystemExit(2)
    return i, n


def parse_partition(text: str) -> int:
    match = re.fullmatch(r"\d+", text.strip())
    if not match or int(match.group(0)) < 1:
        print(f"--partition 形状不对: {text!r}（要正整数，例如 4）⇒ 用法错误", file=sys.stderr)
        raise SystemExit(2)
    return int(match.group(0))


def parse_parallel(text: str) -> int:
    match = re.fullmatch(r"\d+", text.strip())
    if not match or int(match.group(0)) < 1:
        print(f"--parallel 形状不对: {text!r}（要正整数，例如 4；1 就是单跑）⇒ 用法错误", file=sys.stderr)
        raise SystemExit(2)
    return int(match.group(0))


def parse_args(argv: list[str]) -> tuple[list[str], str, tuple[int, int] | None, int, str, list[str], int, bool]:
    pkgs: list[str] = []
    only = ""
    shard: tuple[int, int] | None = None
    partition = 0
    logs = ""
    files: list[str] = []
    parallel = 0
    gate_scope = False
    rest = list(argv)
    while rest:
        arg = rest.pop(0)
        if arg == "--gate-scope":
            gate_scope = True
        elif arg == "--pkg" and rest:
            pkgs.append(rest.pop(0))
        elif arg.startswith("--pkg="):
            pkgs.append(arg.split("=", 1)[1])
        elif arg == "--only" and rest:
            only = rest.pop(0)
        elif arg.startswith("--only="):
            only = arg.split("=", 1)[1]
        elif arg == "--shard" and rest:
            shard = parse_shard(rest.pop(0))
        elif arg.startswith("--shard="):
            shard = parse_shard(arg.split("=", 1)[1])
        elif arg == "--parallel" and rest:
            parallel = parse_parallel(rest.pop(0))
        elif arg.startswith("--parallel="):
            parallel = parse_parallel(arg.split("=", 1)[1])
        elif arg == "--partition" and rest:
            partition = parse_partition(rest.pop(0))
        elif arg.startswith("--partition="):
            partition = parse_partition(arg.split("=", 1)[1])
        elif arg == "--logs" and rest:
            logs = rest.pop(0)
        elif arg.startswith("--logs="):
            logs = arg.split("=", 1)[1]
        elif arg == "--files" and rest:
            files = [part for part in rest.pop(0).split(",") if part]
        elif arg.startswith("--files="):
            files = [part for part in arg.split("=", 1)[1].split(",") if part]
        else:
            raise SystemExit(f"未知参数: {arg}")
    return pkgs, only, shard, partition, logs, files, parallel, gate_scope


def self_test() -> int:
    """门自身判定链的自测：合成输出逐类判定 + 临时夹具验 preflight/has_own_logic 边界。

    这不是"再跑一遍变异"：不碰 cargo，秒级（两条超时夹具各等 0.5 秒与 6 秒），
    专钉门里最容易改坏的那几行
    （编译红当抓住、崩溃当断言、空输出当抓住、脚本落到 cargo、空集放行，这五类都真踩过）。
    失败打印 `FAIL <例名>`（与门脚本族同口径），全过打印 `self-test: N/N passed`。
    """
    total = 0
    failures: list[str] = []

    def check(label: str, actual, expected) -> None:
        nonlocal total
        total += 1
        if actual != expected:
            failures.append(f"FAIL {label}: 期望 {expected!r}，实际 {actual!r}")

    # 一、五类裁决：编译红不算锁、崩溃不算断言、空输出不算抓住
    check("cargo 编译红→false_kill", classify("error[E0308]: mismatched types", 1, "cargo")[0], "false_kill")
    check("cargo 栈溢出→crash", classify("thread 'x' has overflowed its stack", 134, "cargo")[0], "crash")
    check("cargo 0xc00000fd→crash", classify("boom", 0xC00000FD, "cargo")[0], "crash")
    check(
        "cargo 点名测试→caught",
        classify("---- t1 stdout ----\nthread 't1' panicked", 101, "cargo"),
        ("caught", "t1 断言失败"),
    )
    check("cargo 无痕迹→unnamed", classify("nothing useful", 1, "cargo")[0], "unnamed")
    check("空输出→没结论（不算抓住）", classify("", 1, "cargo")[0], "inconclusive")
    check("只有空白也算空输出→没结论", classify("\n  \n", 101, "python")[0], "inconclusive")
    check("python SyntaxError→false_kill", classify("SyntaxError: invalid syntax", 1, "python")[0], "false_kill")
    check(
        "python FAIL 点名→caught",
        # 真脚本里 FAIL 行与 `self-test:` 计数行是两行，门会把计数拼在后面
        classify("FAIL red: stale baseline\nself-test: 9/10 passed", 1, "python"),
        ("caught", "FAIL red: stale baseline ｜ self-test: 9/10 passed"),
    )
    check("python 裸 traceback→crash", classify("Traceback (most recent call last):\nKeyError: 1", 1, "python")[0], "crash")
    check(
        "files 过滤只留改动文件（cargo）",
        [m["file"] for m in select([], ["crates/trit-wspace/src/trit.rs"]) if runner_of(m) == "cargo"],
        ["crates/trit-wspace/src/trit.rs"],
    )
    check(
        "files 过滤保留非 cargo 目标",
        all(runner_of(m) != "cargo" for m in select([], ["crates/trit-wspace/src/nope.rs"])),
        True,
    )
    check(
        "files 过滤命中 0 条（cargo）",
        [m for m in select([], ["crates/trit-wspace/src/nope.rs"]) if runner_of(m) == "cargo"],
        [],
    )
    check("python AssertionError→caught", classify("AssertionError: 断言失败: x", 1, "python")[0], "caught")
    check(
        "断言文本里的 SyntaxError 不算编译红",
        classify("FAIL python SyntaxError→false_kill: 期望 a，实际 b\nself-test: 26/27 passed", 1, "python")[0],
        "caught",
    )
    check("bash 中文语法红→false_kill", classify("行 13: 未预期的记号 附近有语法错误", 2, "bash")[0], "false_kill")
    check(
        "bash FAIL 点名→caught",
        classify("FAIL 自测：run 失败后没有中止脚本", 1, "bash"),
        ("caught", "FAIL 自测：run 失败后没有中止脚本"),
    )
    check("ran_any: 0 个测试不算跑过", ran_any("test result: ok. 0 passed; 0 failed"), False)
    check("ran_any: 1 个测试算跑过（反证）", ran_any("test result: ok. 1 passed; 0 failed"), True)

    # 一b、计数口径：unnamed 不计算住且判红（环境坏了把整门"绿化"是踩过的假绿）
    check("全抓住→不判红", tally(3, 0, 0, 0, 0, 0, 0, 0), (3, False))
    check("未点名不算抓住且判红", tally(3, 0, 0, 0, 0, 0, 0, 1), (2, True))
    check("崩溃单列但不判红", tally(3, 0, 0, 1, 0, 0, 0, 0), (2, False))
    check("死循环单列但不判红", tally(3, 0, 0, 0, 0, 1, 0, 0), (2, False))
    check("锁等待不算抓住且判红", tally(3, 0, 0, 0, 0, 0, 0, 0, 1), (2, True))
    check(
        "超时/无输出任一即判红",
        [tally(3, 0, 0, 0, 1, 0, 0, 0)[1], tally(3, 0, 0, 0, 0, 0, 1, 0)[1]],
        [True, True],
    )
    check(
        "缩进两格的 FAIL 也算点名（ci_budget/secret_wiring/oops 的印法）",
        classify("  FAIL red: stale baseline\nself-test: 9/10 passed", 1, "python"),
        ("caught", "FAIL red: stale baseline ｜ self-test: 9/10 passed"),
    )
    check(
        "缩进 FAIL 行里的 SyntaxError 同样不算编译红",
        classify("  FAIL x: 文案里有 SyntaxError 字样\nself-test: 2/3 passed", 1, "python")[0],
        "caught",
    )

    # 二、runner 推断：脚本绝不能落到 cargo 去跑
    check("runner .py→python", runner_of({"pkg": "scripts/x.py"}), "python")
    check("runner .sh→bash", runner_of({"pkg": "crates/a/scripts/x.sh"}), "bash")
    check("runner crate→cargo", runner_of({"pkg": "trit-core"}), "cargo")
    check("runner 显式优先", runner_of({"pkg": "scripts/x.py", "runner": "cargo"}), "cargo")

    # 三、空集 fail-closed：没有登记就"绿"没有含义（真跑 main，输出吞掉免得像报错）
    def rc_of(targets: list[str]) -> object:
        # 判定链被改坏时 main 可能直接抛异常（例如 EXEMPT[pkg] KeyError）；
        # 把异常也变成可比较的返回值，这样它会以断言失败被点名，而不是被算成"崩溃红"。
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                return main(targets)
        except Exception as exc:
            return f"异常 {type(exc).__name__}"

    empty_rc = rc_of(["no-such-target-xyz"])
    exempt_rc = rc_of(["sansheng"])
    # 多目标一起选中时，0 条的那个不能被别的目标"带绿"
    partial_rc = rc_of(["scripts/gen_docs_charts.py", "no-such-target-xyz"])
    covered_rc = rc_of(["sansheng", "scripts/gen_docs_charts.py"])
    saved = MUTANTS[:]
    try:
        MUTANTS.clear()
        whole_empty_rc = rc_of([])
    finally:
        MUTANTS.extend(saved)
    check("空集未豁免→判红", empty_rc, 1)
    # 这三条的夹具是主仓里真实存在的目标（伞包 sansheng、无自测面的 gen_docs_charts.py）；
    # 独立镜像仓里没有 ⇒ 大声 SKIP，不许把它们算成"通过"。
    has_ambient = (ROOT / "crates" / "sansheng").is_dir() and (ROOT / "scripts" / "gen_docs_charts.py").is_file()
    if has_ambient:
        check("空集但自证豁免→放行", exempt_rc, 0)
        check("多目标里 0 条的那个→判红", partial_rc, 1)
        check("全部是自证豁免→放行", covered_rc, 0)
    else:
        print("SKIP 豁免/多目标 3 条：本仓没有夹具目标（主仓专属）")
    check("全仓登记为空→判红", whole_empty_rc, 1)
    check("选中过滤", [m["pkg"] for m in select(["sansheng"])], [])
    check("空选择=全表", len(select([])), len(MUTANTS))
    # 豁免项自己也要可复核：路径写错时 has_own_logic 会返回 False，豁免会静静地套在空气上
    if (ROOT / "crates").is_dir():
        for pkg in EXEMPT:
            exists = pkg.endswith((".py", ".sh")) and (ROOT / pkg).is_file()
            check(f"EXEMPT 路径存在：{pkg}", exists or (ROOT / "crates" / pkg).is_dir(), True)
    else:
        print("SKIP EXEMPT 台账对账：本仓没有 crates/ 目录（台账属于主仓）")

    # 四、豁免过期与 preflight 边界（按语言分判），用临时夹具，不碰真仓
    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        (root / "crates" / "umbrella" / "src").mkdir(parents=True)
        (root / "crates" / "umbrella" / "src" / "lib.rs").write_text("pub use trit_core::*;\n", encoding="utf-8")
        (root / "crates" / "real" / "src").mkdir(parents=True)
        (root / "crates" / "real" / "src" / "lib.rs").write_text("pub fn f() -> u8 {\n    1\n}\n", encoding="utf-8")
        (root / "crates" / "real" / "tests").mkdir()
        (root / "crates" / "real" / "tests" / "wire.rs").write_text("#[test]\nfn t() {}\n", encoding="utf-8")
        (root / "crates" / "real" / "src" / "bin").mkdir()
        (root / "crates" / "real" / "src" / "bin" / "tool.rs").write_text("fn main() {}\n", encoding="utf-8")
        (root / "crates" / "real" / "Cargo.toml").write_text(
            '[package]\nname = "real"\nversion = "0.0.0"\n\n'
            '[[test]]\nname = "deep"\npath = "tests/sub/deep.rs"\n\n'
            '[[test]]\nname = "ghost"\npath = "tests/sub/ghost.rs"\n\n'
            '[[bin]]\nname = "app"\npath = "src/app_main.rs"\n',
            encoding="utf-8",
        )
        (root / "crates" / "real" / "tests" / "sub").mkdir()
        (root / "crates" / "real" / "tests" / "sub" / "deep.rs").write_text(
            "#[test]\nfn t() {}\n", encoding="utf-8")
        (root / "crates" / "real" / "src" / "app_main.rs").write_text(
            "fn main() {}\n", encoding="utf-8")
        (root / "scripts").mkdir()
        (root / "scripts" / "plain.py").write_text("print(1)\n", encoding="utf-8")
        (root / "scripts" / "gate.py").write_text("x = 1\ndef self_test():\n    return 0\ny = 2\n", encoding="utf-8")
        (root / "scripts" / "gate.sh").write_text("a=1\nself_test() {\n  :\n}\nb=2\n", encoding="utf-8")
        check("伞包（只 pub use）→不过期", has_own_logic("umbrella", root=root), False)
        check("自有 fn→过期", has_own_logic("real", root=root), True)
        check("脚本无自测面→不过期", has_own_logic("scripts/plain.py", root=root), False)
        check("python 有自测面→过期", has_own_logic("scripts/gate.py", root=root), True)
        check("bash 有自测面→过期", has_own_logic("scripts/gate.sh", root=root), True)

        # 四b、`--files` 的覆盖口径：改动源码必须有条目；tests / EXEMPT / 已删文件不逼。
        (root / "crates" / "real" / "src" / "new_file.rs").write_text("pub fn g() {}\n", encoding="utf-8")
        fake = [{"name": "m", "pkg": "real", "file": "crates/real/src/lib.rs", "old": "1", "new": "2"}]
        fake_py = [{"name": "py", "pkg": "scripts/gate.py", "file": "scripts/gate.py",
                    "old": "x = 1", "new": "x = 2"}]
        saved_mutants = globals()["MUTANTS"]
        saved_exempt = globals()["EXEMPT"]
        saved_root = globals()["ROOT"]
        globals()["MUTANTS"] = fake + fake_py
        globals()["EXEMPT"] = {"umbrella": "纯转发"}
        globals()["ROOT"] = root
        try:
            with contextlib.redirect_stdout(io.StringIO()):
                missing_rc = main(["real"], files=["crates/real/src/new_file.rs"])
                tests_rc = main(["real"], files=["crates/real/tests/wire.rs"])
                deleted_rc = main(["real"], files=["crates/real/src/deleted.rs"])
            check("改动源码文件 0 条→判红", missing_rc, 1)
            check("只改 tests 不逼登记", tests_rc, 0)
            check("已删源码文件不判红", deleted_rc, 0)
            with contextlib.redirect_stdout(io.StringIO()) as part_buf:
                partial_rc = main(
                    ["real"],
                    files=["crates/real/src/new_file.rs", "crates/real/src/lib.rs"],
                    only="zzz",
                )
            check("部分覆盖不判红但要点名（rc 来自 --only 未命中）", partial_rc, 1)
            check("部分覆盖会提醒", "仅提醒" in part_buf.getvalue(), True)
            check("部分覆盖点名未登记文件", "crates/real/src/new_file.rs" in part_buf.getvalue(), True)
            check("源码文件要求登记", covered_source("crates/real/src/new_file.rs"), True)
            check("tests 不要求登记", covered_source("crates/real/tests/wire.rs"), False)
            check("EXEMPT 不要求登记", covered_source("crates/umbrella/src/lib.rs"), False)
            check(
                "--files 不误伤脚本目标",
                [m["name"] for m in select(["scripts/gate.py", "real"], ["crates/real/src/lib.rs"])],
                ["m", "py"],
            )
            check(
                "--files 仍过滤 cargo 条目",
                [m["name"] for m in select(["real"], ["crates/real/tests/wire.rs"])],
                [],
            )
        finally:
            globals()["MUTANTS"] = saved_mutants
            globals()["EXEMPT"] = saved_exempt
            globals()["ROOT"] = saved_root

        # 三b、登记表拆成 mutants/<目标>.json 之后，loader 自己必须钉得住
        with tempfile.TemporaryDirectory() as md:
            mdir = pathlib.Path(md)
            (mdir / "b.json").write_text(
                '[{"name":"y","pkg":"p","file":"f","old":"a","new":"b"}]', encoding="utf-8")
            (mdir / "a.json").write_text(
                '[{"name":"x","pkg":"p","file":"f","old":"a","new":"b"}]', encoding="utf-8")
            check("拆开的表能拼回来", len(load_mutants(mdir)), 2)
            check("拼接顺序按文件名稳定（否则 diff 每次抖）",
                  [entry["name"] for entry in load_mutants(mdir)], ["x", "y"])
            (mdir / "bad.json").write_text('{"不是":"数组"}', encoding="utf-8")
            try:
                load_mutants(mdir)
                problem = "没报错"
            except SystemExit as exc:
                problem = str(exc)
            check("形状不对要报出是哪个文件", "bad.json" in problem, True)
            try:
                load_mutants(mdir / "没有这个目录")
                missing = "没报错"
            except SystemExit as exc:
                missing = str(exc)
            check("目录不存在要判红（没表不等于没变异）", "判红" in missing, True)

        def fixture(file: str, old: str, runner: str) -> list[dict]:
            return [{"name": "fixture", "file": file, "old": old, "pkg": file, "filter": "", "runner": runner}]

        check("preflight 锚点在 python 自测面之后→报错", len(preflight(fixture("scripts/gate.py", "y = 2", "python"), root=root)), 1)
        check("preflight 锚点在自测面之前→放行", preflight(fixture("scripts/gate.py", "x = 1", "python"), root=root), [])
        check("preflight 锚点在 bash 自测面之后→报错", len(preflight(fixture("scripts/gate.sh", "b = 2", "bash"), root=root)), 1)

        # 三c、target 存在性 fail-closed：声明了就必须真存在，认不出/双写/空串都判红。
        def target_fixture(target: str) -> dict:
            return {
                "name": "fixture",
                "file": "crates/real/src/lib.rs",
                "old": "1",
                "pkg": "real",
                "filter": "t",
                "target": target,
            }

        def target_problems(mutant: dict) -> list[str]:
            return preflight([mutant], root=root)

        def has_problem(mutant: dict, needle: str) -> bool:
            return any(needle in problem for problem in target_problems(mutant))

        check("target lib 存在→放行", target_problems(target_fixture("lib")), [])
        check("target test:wire 存在→放行", target_problems(target_fixture("test:wire")), [])
        check("target 裸 wire 推断 test→放行", target_problems(target_fixture("wire")), [])
        check("target bin:tool 存在→放行", target_problems(target_fixture("bin:tool")), [])
        check("target 不存在→判红", has_problem(target_fixture("test:nope"), "test target 不存在"), True)
        check("target 裸名认不出→判红", has_problem(target_fixture("nope"), "认不出的 target"), True)
        # manifest 的 [[test]]/[[bin]] 可以覆盖默认路径：校验必须按 manifest 认，
        # 否则「校验 tests/wire.rs、实际跑 tests/sub/deep.rs」会被当成通过。
        check("target test 自定义 path→放行", target_problems(target_fixture("test:deep")), [])
        check("target 裸名走 manifest 的 test→放行", target_problems(target_fixture("deep")), [])
        check("target bin 自定义 path→放行", target_problems(target_fixture("bin:app")), [])
        check("target 裸名走 manifest 的 bin→放行", target_problems(target_fixture("app")), [])
        check(
            "manifest path 指向不存在的文件→判红",
            has_problem(target_fixture("test:ghost"), "test target 不存在"),
            True,
        )
        dual = target_fixture("lib")
        dual["targets"] = ["lib"]
        check("target 与 targets 同写→判红", has_problem(dual, "只能写一个"), True)
        blank = target_fixture("lib")
        del blank["target"]
        blank["targets"] = ["lib", " "]
        check("targets 有空串→判红", has_problem(blank, "非空字符串"), True)
        script_target = {
            "name": "fixture",
            "file": "scripts/gate.py",
            "old": "x = 1",
            "pkg": "scripts/gate.py",
            "filter": "t",
            "runner": "python",
            "target": "lib",
        }
        check("脚本目标写 target→判红", has_problem(script_target, "不支持 target"), True)

        check(
            "无 target 保持旧 argv",
            argv_of("real", "t", "cargo"),
            ["cargo", "test", "-q", "-p", "real", "t", "--locked"],
        )
        check(
            "lib target 进 argv",
            argv_of("real", "t", "cargo", targets=["lib"]),
            ["cargo", "test", "-q", "-p", "real", "--lib", "t", "--locked"],
        )
        check(
            "test target 进 argv",
            argv_of("real", "t", "cargo", targets=["test:wire"]),
            ["cargo", "test", "-q", "-p", "real", "--test", "wire", "t", "--locked"],
        )
        check(
            "bin target 进 argv",
            argv_of("real", "t", "cargo", targets=["bin:tool"]),
            ["cargo", "test", "-q", "-p", "real", "--bin", "tool", "t", "--locked"],
        )
        many = target_fixture("lib")
        del many["target"]
        many["targets"] = ["lib", "test:wire"]
        check("多个 target 都存在→放行", target_problems(many), [])
        many_bad = dict(many)
        many_bad["targets"] = ["lib", "test:nope"]
        check("多个 target 有一个不存在→判红", has_problem(many_bad, "test target 不存在"), True)
        check(
            "多个 target 同时进 argv",
            argv_of("real", "t", "cargo", targets=["lib", "test:wire"]),
            ["cargo", "test", "-q", "-p", "real", "--lib", "--test", "wire", "t", "--locked"],
        )
        check(
            "features 进 argv（feature 门后的变异必须带开关，否则改的是死代码）",
            argv_of("real", "t", "cargo", features=["tls"]),
            ["cargo", "test", "-q", "-p", "real", "--features", "tls", "t", "--locked"],
        )
        try:
            argv_of("scripts/gate.py", "t", "python", features=["tls"])
            script_features_raised = False
        except ValueError:
            script_features_raised = True
        check("脚本 argv 不接受 features", script_features_raised, True)
        try:
            argv_of("scripts/gate.py", "t", "python", targets=["lib"])
            script_argv_raised = False
        except ValueError:
            script_argv_raised = True
        check("脚本 argv 不接受 target", script_argv_raised, True)
        check(
            "脚本条目可声明自定义 test_args",
            argv_of("tools/gate.py", "t", "python", test_args=["self-test"]),
            [sys.executable, "-X", "utf8", "tools/gate.py", "self-test"],
        )
        check(
            "test_args 空数组表示真的无参",
            argv_of("tools/gate.py", "t", "python", test_args=[]),
            [sys.executable, "-X", "utf8", "tools/gate.py"],
        )

        # 三d、基线 0 测试按 target 逐条判：聚合 ran_any 会让「另一个 target 0 条」混过去。
        saved_run_tests = globals()["run_tests"]
        seen_features: list[tuple[str, ...]] = []

        def fake_run_tests(pkg, filt, runner="cargo", timeout=None, targets=None,
                           lock_grace=None, features=None, test_args=None):
            seen_features.append(tuple(features or []))
            outs = []
            for target in targets or []:
                if target == "test:wire":
                    outs.append(
                        "running 0 tests\n"
                        "test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 1 filtered out; "
                        "finished in 0.00s\n"
                    )
                else:
                    outs.append(
                        "running 1 test\n"
                        "test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; "
                        "finished in 0.00s\n"
                    )
            if not targets:
                outs.append(
                    "running 1 test\n"
                    "test result: ok. 1 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; "
                    "finished in 0.00s\n"
                )
            return subprocess.CompletedProcess(["fake"], 0, stdout="".join(outs), stderr="")

        globals()["run_tests"] = fake_run_tests
        try:
            check(
                "基线单 target 0 测试→判红",
                "BASELINE NO TESTS" in (
                    baseline_problem(
                        ("real", "t", "cargo", ("test:wire",)),
                        "real", "t", "cargo", ["test:wire"],
                    ) or ""
                ),
                True,
            )
            check(
                "基线多 target 有一个 0 测试→判红",
                "target=test:wire" in (
                    baseline_problem(
                        ("real", "t", "cargo", ("lib", "test:wire")),
                        "real", "t", "cargo", ["lib", "test:wire"],
                    ) or ""
                ),
                True,
            )
            check(
                "基线多 target 都有测试→放行",
                baseline_problem(
                    ("real", "t", "cargo", ("lib", "bin:tool")),
                    "real", "t", "cargo", ["lib", "bin:tool"],
                ),
                None,
            )
            check(
                "基线无 target 保持旧口径",
                baseline_problem(("real", "t", "cargo", ()), "real", "t", "cargo", []),
                None,
            )
            seen_features.clear()
            check(
                "基线带 features 仍放行",
                baseline_problem(
                    ("real", "t", "cargo", ("lib",), (), ("gpu",)),
                    "real", "t", "cargo", ["lib"], features=["gpu"],
                ),
                None,
            )
            check(
                "基线 features 透传给 cargo",
                seen_features[-1],
                ("gpu",),
            )
        finally:
            globals()["run_tests"] = saved_run_tests

    # 单 crate 布局（仓根就是 package，不在 crates/ 下）也要认。
    with tempfile.TemporaryDirectory() as solo:
        solo_root = pathlib.Path(solo)
        (solo_root / "src").mkdir()
        (solo_root / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
        (solo_root / "tests").mkdir()
        (solo_root / "tests" / "one.rs").write_text("#[test]\nfn t() {}\n", encoding="utf-8")
        (solo_root / "Cargo.toml").write_text('[package]\nname = "solo"\n', encoding="utf-8")
        check("单 crate 布局 lib target 存在", target_problem("solo", "lib", root=solo_root), None)
        check("单 crate 布局 test target 存在", target_problem("solo", "test:one", root=solo_root), None)

    # 五、门自己的五条反脆弱阀门：超时 / 杀整棵树 / 死循环声明 / 原子写 / 单实例锁（都是本机踩出来的）
    slow = run_command([sys.executable, "-c", "import time; time.sleep(5)"], timeout=0.5)
    check("超时必须返回哨兵 rc（不是假装跑完）", slow.returncode == TIMEOUT_RC, True)
    check("超时要点名 MUTANT TIMEOUT", "MUTANT TIMEOUT" in slow.stdout, True)
    check("超时要指出 target 目录锁这个成因", "file lock" in slow.stdout, True)
    fast = run_command([sys.executable, "-c", "print(1)"], timeout=30)
    check("给足超时的正常命令不该被判超时（反证）", fast.returncode == 0, True)
    check("正常命令不该带超时字样（反证）", "MUTANT TIMEOUT" in fast.stdout, False)

    # 等锁检测：cargo 只打一行 Blocking waiting for file lock 然后静默；
    # 必须按 grace 提前杀树并单列成 LOCK-WAIT，不能等满 timeout。
    lock_cmd = [
        sys.executable,
        "-c",
        "import time; print('Blocking waiting for file lock on build directory', flush=True); time.sleep(30)",
    ]
    lock_started = time.monotonic()
    locked = run_command(lock_cmd, timeout=30, lock_grace=0.5, detect_lock=True)
    lock_elapsed = time.monotonic() - lock_started
    check("锁等待返回独立哨兵 rc", locked.returncode, LOCK_WAIT_RC)
    check("锁等待要点名 MUTANT LOCK-WAIT", "MUTANT LOCK-WAIT" in locked.stdout, True)
    check("锁等待按 grace 提前结束（不等满 timeout）", lock_elapsed < 8, True)
    quick_lock = run_command(
        [
            sys.executable,
            "-c",
            "print('Blocking waiting for file lock on build directory'); print('ok')",
        ],
        timeout=30,
        lock_grace=0.5,
        detect_lock=True,
    )
    check("锁消息后很快退出→正常返回（不误杀）", quick_lock.returncode, 0)
    check("锁消息后很快退出→输出不丢", "ok" in quick_lock.stdout, True)
    # 反证：python/bash 的 self-test 输出里也可能出现同样的字样，不能被当成 cargo 等锁。
    decoy = run_command(
        [
            sys.executable,
            "-c",
            "import time; print('Blocking waiting for file lock on build directory', flush=True); time.sleep(2); print('ok')",
        ],
        timeout=10,
        lock_grace=0.5,
        detect_lock=False,
    )
    check("非 cargo 输出里的锁字样不误判（反证）", decoy.returncode, 0)
    check("非 cargo 不会被 LOCK-WAIT 杀（反证）", "MUTANT LOCK-WAIT" in decoy.stdout, False)

    check("声明 hang_secs 的变异用短超时", hang_secs_of({"hang_secs": 300}), 300.0)
    check("没声明就是 None（走默认 900）", hang_secs_of({}), None)
    check("hang_secs=0 不算声明（0 秒超时会假杀一切）", hang_secs_of({"hang_secs": 0}), None)

    # 超时只杀直接子进程是不够的：cargo 死了，它拉起的测试 exe 还在原地空转烧核
    # （2026-11-05 本地实测 pid 27480，CPU 每秒 +1，杀掉 cargo 之后它照样活着）。
    with tempfile.TemporaryDirectory() as td:
        pid_file = pathlib.Path(td) / "kid.pid"
        pathlib.Path(td, "kid.py").write_text(
            "import os, time\n"
            'with open(os.environ["MUTANT_KID_PID_FILE"], "w") as f:\n'
            "    f.write(str(os.getpid()))\n"
            "time.sleep(120)\n",
            encoding="utf-8",
        )
        kid_py = str(pathlib.Path(td, "kid.py"))
        pathlib.Path(td, "parent.py").write_text(
            "import os, subprocess, sys, time\n"
            'subprocess.Popen([sys.executable, os.environ["MUTANT_KID_PY"]])\n'
            "time.sleep(120)\n",
            encoding="utf-8",
        )
        parent_py = str(pathlib.Path(td, "parent.py"))
        # 夹具靠环境变量认路：run_command 继承本进程环境，改完必须清掉。
        os.environ["MUTANT_KID_PID_FILE"] = str(pid_file)
        os.environ["MUTANT_KID_PY"] = kid_py
        try:
            tree = run_command([sys.executable, parent_py], timeout=6)
        finally:
            os.environ.pop("MUTANT_KID_PID_FILE", None)
            os.environ.pop("MUTANT_KID_PY", None)
        check("夹具要真的把孙进程起来（否则这条白测）", pid_file.exists(), True)
        check("父命令超时被判哨兵 rc", tree.returncode == TIMEOUT_RC, True)
        if pid_file.exists():
            kid_pid = int(pid_file.read_text(encoding="utf-8"))
            # 给 5 秒收尸窗口：Linux 上刚被 SIGKILL 的孩子会以僵尸身份短暂"还在"
            # （CI 上就是把僵尸读成"没杀掉"，自测自己假红了一次）。
            gone = False
            for _ in range(50):
                if proc_gone(kid_pid):
                    gone = True
                    break
                time.sleep(0.1)
            check("超时要把孙进程（真正的测试进程）一起端掉", gone, True)

    with tempfile.TemporaryDirectory() as td:
        target = pathlib.Path(td) / "src.txt"
        original = "原始" + chr(10)
        target.write_text(original, encoding="utf-8")
        write_atomic(target, ("变异后" + chr(10)).encode("utf-8"))
        check("原子写的内容要落对", target.read_text(encoding="utf-8"), "变异后" + chr(10))
        check("原子写不许留临时文件", list(pathlib.Path(td).glob("*.mutant-tmp")), [])
        write_atomic(target, original.encode("utf-8"))
        check("恢复要回到原文（幂等）", target.read_bytes(), original.encode("utf-8"))
        check("恢复后同样不许留临时文件", list(pathlib.Path(td).glob("*.mutant-tmp")), [])

    # 锁的断言一律跑在注入的临时目录里：CI 自测时外层门正持有仓里那把真锁（踩过）。
    # 守卫问的是"没碰那把真锁"，不是"那把锁不存在"——外层门正在跑时它本来就该在。
    real_pid_file = LOCK_DIR / "pid"
    before = real_pid_file.read_text(encoding="utf-8") if real_pid_file.exists() else None
    with tempfile.TemporaryDirectory() as lock_box:
        os.environ["MUTATION_CHECK_LOCK_DIR"] = str(pathlib.Path(lock_box) / "lock")
        try:
            ok, _ = acquire_lock()
            check("第一次拿锁要成功", ok, True)
            ok2, why = acquire_lock()
            check("同一个仓里第二个门必须被拒（互抢 target 锁会一起挂死）", ok2, False)
            check("拒绝时要点名持有者 pid", str(os.getpid()) in why, True)
            release_lock()
            check("释放后要能再拿", acquire_lock()[0], True)
            release_lock()
            lock_path().mkdir(parents=True, exist_ok=True)
            (lock_path() / "pid").write_text("4000000", encoding="utf-8")
            stale_ok, stale_note = acquire_lock()
            check("陈旧锁（持有者已死）要能接管，不能永久卡住门", stale_ok, True)
            check("接管要说明是陈旧锁", "陈旧" in stale_note, True)
            release_lock()
            check("锁释放后目录要消失", lock_path().exists(), False)
        finally:
            os.environ.pop("MUTATION_CHECK_LOCK_DIR", None)
        check("自测没碰仓里那把真锁（外层门在跑时也不许接管或释放它）",
              (real_pid_file.read_text(encoding="utf-8") if real_pid_file.exists() else None) == before,
              True)

    # 五b、门自己的完成状态落在盘上：被打断要读得出来，不信外围管道 rc（2026-12-03 踩过）。
    check("陈旧锁·进度读不出（形状不认识）单独一格", stale_lock_note(-1, 0).startswith("上一轮跑到哪儿读不出"), True)
    check("陈旧锁·分母为 0 不许当成跑完", stale_lock_note(0, 0).startswith("上一轮跑到哪儿读不出"), True)
    check("陈旧锁·一条变异都没开始", "都没开始" in stale_lock_note(0, 254), True)
    check("陈旧锁·打断在中途要点名分子分母", stale_lock_note(137, 254).count("137/254"), 1)
    check("陈旧锁·打断在中途不许说成跑完", "看着跑完" in stale_lock_note(137, 254), False)
    check("陈旧锁·跑完却没回收锁另说一格", "没回收锁" in stale_lock_note(254, 254), True)
    with tempfile.TemporaryDirectory() as box:
        here = pathlib.Path(box) / "lock"
        here.mkdir(parents=True, exist_ok=True)
        saved_lock = os.environ.get("MUTATION_CHECK_LOCK_DIR")
        os.environ["MUTATION_CHECK_LOCK_DIR"] = str(here)
        try:
            write_progress(3, 7, "某条变异")
            check("进度落在锁目录里", read_progress(here), "3/7 某条变异")
            check("进度也走原子替换（不留临时文件）", list(here.glob("*.mutant-tmp")), [])
            (here / "pid").write_text("4000000", encoding="utf-8")
            stale_ok2, stale_note2 = acquire_lock()
            check("接管陈旧锁要把进度一起念出来", (stale_ok2, "3/7" in stale_note2), (True, True))
            release_lock()
            check("释放锁把进度一起收掉（正常收尾不留半个读数）", read_progress(here), "")
        finally:
            if saved_lock is None:
                os.environ.pop("MUTATION_CHECK_LOCK_DIR", None)
            else:
                os.environ["MUTATION_CHECK_LOCK_DIR"] = saved_lock

    # 五c、收尾自证：按开工记下的字节比，不按 HEAD 比——带着未提交改动跑门是正常用法。
    with tempfile.TemporaryDirectory() as box:
        keep = pathlib.Path(box) / "keep.py"
        keep.write_bytes(b"a\n")
        moved = pathlib.Path(box) / "moved.py"
        moved.write_bytes(b"MUTANT\n")
        vanished = pathlib.Path(box) / "gone.py"
        check("全部复原→无残留", restore_leftovers({keep: b"a\n"}), [])
        check("没复原的文件要点名（不合并成一句「工作树脏」）",
              restore_leftovers({keep: b"a\n", moved: b"b\n"}), [str(moved)])
        check("文件不见了不算复原", restore_leftovers({vanished: b"b\n"}), [str(vanished)])
        check("空记录→空残留（一条变异没跑时不许喊脏）", restore_leftovers({}), [])

    # 五d、端到端跑一轮门（临时树里的假脚本）：收尾自证与进度落盘只在 `_run` 这条路上，纯函数钉不住。
    # 夹具乙故意让测试把**邻居文件**写脏——逐文件的 finally 只看自己那个文件，这种正是它看不见的。
    fake_a = ("VALUE = 1\n"
              "\n\ndef self_test():\n"
              '    if VALUE != 1:\n        print("FAIL 夹具甲：值被改了")\n        return 1\n    return 0\n'
              '\n\nif __name__ == "__main__":\n    raise SystemExit(self_test())\n')
    fake_b = ("import pathlib\n\nMARK = 1\n"
              "\n\ndef self_test():\n"
              "    if MARK != 1:\n"
              '        pathlib.Path(__file__).with_name("a.py").write_text("VALUE = 9\\n", encoding="utf-8")\n'
              '        print("FAIL 夹具乙：顺手把邻居写脏")\n        return 1\n    return 0\n'
              '\n\nif __name__ == "__main__":\n    raise SystemExit(self_test())\n')
    with tempfile.TemporaryDirectory() as box:
        fake_root = pathlib.Path(box)
        (fake_root / "scripts").mkdir()
        (fake_root / "scripts" / "a.py").write_text(fake_a, encoding="utf-8")
        (fake_root / "scripts" / "b.py").write_text(fake_b, encoding="utf-8")
        lock_box = fake_root / "lock"
        lock_box.mkdir()
        fake_mutants = [
            {"name": "夹具甲", "pkg": "scripts/a.py", "file": "scripts/a.py",
             "old": "VALUE = 1", "new": "VALUE = 2", "filter": "", "runner": "python"},
            {"name": "夹具乙", "pkg": "scripts/b.py", "file": "scripts/b.py",
             "old": "MARK = 1", "new": "MARK = 2", "filter": "", "runner": "python"},
        ]
        saved_root = globals()["ROOT"]
        saved_lock = os.environ.get("MUTATION_CHECK_LOCK_DIR")
        globals()["ROOT"] = fake_root
        os.environ["MUTATION_CHECK_LOCK_DIR"] = str(lock_box)
        try:
            with contextlib.redirect_stdout(io.StringIO()) as clean_buf:
                clean_rc = _run(fake_mutants[:1])
            check("端到端·全部复原⇒判绿", clean_rc, 0)
            check("端到端·收尾要自证复原", "全部回到开工原样" in clean_buf.getvalue(), True)
            check("端到端·进度按条落盘", read_progress(lock_box), "1/1 夹具甲")
            with contextlib.redirect_stdout(io.StringIO()) as dirty_buf:
                dirty_rc = _run(fake_mutants)
            check("端到端·邻居被测试写脏⇒判红（逐文件 finally 看不见这种）", dirty_rc, 1)
            check("端到端·判红要点名是哪个文件没复原", "a.py" in dirty_buf.getvalue(), True)
            check("端到端·进度走到第二条仍落盘", read_progress(lock_box), "2/2 夹具乙")
            check("端到端·脏文件确实留在树上（反证：不是夹具自己没生效）",
                  (fake_root / "scripts" / "a.py").read_text(encoding="utf-8"), "VALUE = 9\n")
        finally:
            globals()["ROOT"] = saved_root
            if saved_lock is None:
                os.environ.pop("MUTATION_CHECK_LOCK_DIR", None)
            else:
                os.environ["MUTATION_CHECK_LOCK_DIR"] = saved_lock

    # 六、分片与聚合：稳定划分 / 越界拒 / 真空集 / preflight 只查所选 / 逐条对账
    check("shard 形状解析", parse_shard("1/4"), (1, 4))
    check("shard 末片", parse_shard("4/4"), (4, 4))
    for bad in ("0/4", "5/4", "1/0", "abc", "1/4/2", "-1/4", "1.5/4", ""):
        try:
            parse_shard(bad)
            code: object = "没报错"
        except SystemExit as exc:
            code = exc.code
        check(f"shard 越界/形状错必须拒（rc2）: {bad!r}", code, 2)
    try:
        parse_partition("0")
        pcode: object = "没报错"
    except SystemExit as exc:
        pcode = exc.code
    check("partition 0 必须拒（rc2）", pcode, 2)
    check("partition 形状解析", parse_partition("4"), 4)

    synth = [
        {"name": f"entry-{k}", "pkg": "p", "file": f"f{k % 7}.rs", "old": "a", "new": "b", "filter": ""}
        for k in range(40)
    ]
    shards = [select_shard(synth, i, 4) for i in range(1, 5)]
    union = [m["name"] for s in shards for m in s]
    check("分片并集=全表", sorted(union), sorted(m["name"] for m in synth))
    check("分片互不重叠", len(union), len(set(union)))
    check("分片计数和=全表", sum(len(s) for s in shards), len(synth))
    check("n=1 就是全表", select_shard(synth, 1, 1), synth)
    check("空表分片还是空", select_shard([], 1, 4), [])
    rebuilt = [dict(m) for m in reversed(synth)]
    check("分片不依赖登记顺序与对象身份（重建列表后同片归属不变）",
          [sorted(m["name"] for m in select_shard(rebuilt, i, 4)) for i in range(1, 5)],
          [sorted(m["name"] for m in s) for s in shards])
    check("分片键同时认 file 与 name",
          shard_key({"file": "a.rs", "name": "x"}) != shard_key({"file": "b.rs", "name": "x"}), True)
    rep = partition_report(synth, 4)
    check("划分报告：干净划分", (rep["covers_all"], rep["disjoint"], sum(rep["counts"])), (True, True, 40))

    sample = chr(10).join([
        "caught    claims: repair 不改重复 id  [t1 断言失败]",
        "CRASH-KILL 栈溢出  [崩溃红 0xc00000fd]",
        "HANG-KILL 死循环  [登记表声明]",
        "SURVIVED  存活者",
        "TIMEOUT   没结论  [x]",
        "LOCK-WAIT 锁等待  [x]",
        "NO-OUTPUT 空  [x]",
        "FALSE-KILL 编译红  [x]",
        "UNNAMED   未点名  [x]",
        "  TIMEOUT 没结论  [缩进汇总，不是判决]",
        "    - 死循环",
        "断言抓住 8，死循环抓住 1，崩溃抓住 1（共 10）",
    ])
    verdicts = verdicts_from_log(sample)
    check("判决行只认行首（缩进汇总不重计）", len(verdicts), 9)
    check("带空格/中文的名字读全", verdicts[0], ("claims: repair 不改重复 id", "caught"))
    check("九类判决都认得", sorted({k for _, k in verdicts}),
          sorted(["caught", "CRASH-KILL", "HANG-KILL", "TIMEOUT", "LOCK-WAIT",
                  "SURVIVED", "NO-OUTPUT", "FALSE-KILL", "UNNAMED"]))

    def fixture_entry(name: str) -> dict:
        return {"name": name, "pkg": "sansheng", "file": "no/such/file.rs", "old": "a", "new": "b", "filter": ""}

    entry_a = fixture_entry("shard-fixture-a")
    shard_a = shard_key(entry_a) % 4 + 1
    # 键退化成对象身份时 id%4 恒 0（地址对齐）全落片 1：夹具带兜底才构造得出来，让变异死在断言而非 StopIteration。
    candidates = [fixture_entry(f"shard-fixture-b{k}") for k in range(100)]
    entry_b = next((c for c in candidates if shard_key(c) % 4 + 1 != shard_a), candidates[0])
    shard_b = shard_key(entry_b) % 4 + 1

    saved = MUTANTS[:]
    with tempfile.TemporaryDirectory() as box:
        root = pathlib.Path(box)
        os.environ["MUTATION_CHECK_LOCK_DIR"] = str(root / "lock")
        try:
            MUTANTS.clear()
            MUTANTS.extend([entry_a, entry_b])

            def shard_rc(shard: tuple[int, int]) -> tuple[object, str]:
                buf = io.StringIO()
                try:
                    with contextlib.redirect_stdout(buf):
                        rc: object = main(["sansheng"], shard=shard)
                except Exception as exc:
                    rc = f"异常 {type(exc).__name__}"
                return rc, buf.getvalue()

            other = next(s for s in range(1, 5) if s not in (shard_a, shard_b))
            rc_empty, out_empty = shard_rc((other, 4))
            check("真空片放行（rc0）", rc_empty, 0)
            check("真空片要明说是真空集", "真空集" in out_empty, True)
            rc_run, out_run = shard_rc((shard_a, 4))
            check("选中片真的窄化（夹具走到 preflight）", rc_run, 1)
            check("选中片要大声声明部分跑", f"SHARD {shard_a}/4" in out_run, True)
            check("preflight 只查所选（1/1 而不是 2/2）", "PREFLIGHT FAILED（1/1 条）" in out_run, True)
            check("所选条目被点名", "shard-fixture-a" in out_run, True)
            check("别片条目不被 preflight", "shard-fixture-b" not in out_run, True)

            MUTANTS.clear()
            MUTANTS.extend(synth)
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                dispatch_rc = main([], partition=4)
            check("main --partition 直连（干净划分放行）", dispatch_rc, 0)
            check("partition 模式打出 PARTITION 读数", "PARTITION 4 片" in buf.getvalue(), True)

            original_select = globals()["select_shard"]
            try:
                globals()["select_shard"] = lambda ms, i, n: original_select(ms, i, n)[:-1]
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    drop_rc = partition_audit(4, None)
                check("聚合：漏片必须判红", drop_rc, 1)
                check("漏片要点名", "有漏片" in buf.getvalue(), True)
                globals()["select_shard"] = lambda ms, i, n: original_select(ms, i, n) + ([ms[0]] if i == 1 and ms else [])
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    dup_rc = partition_audit(4, None)
                check("聚合：重复落片必须判红", dup_rc, 1)
                check("重复落片要点名", "重复" in buf.getvalue(), True)
            finally:
                globals()["select_shard"] = original_select

            log_dir = root / "logs"
            log_dir.mkdir()
            names = [m["name"] for m in synth]
            half = len(names) // 2
            caught_lines = [f"caught    {n}  [t 断言失败]" for n in names]

            def logs_rc(lines1: list[str], lines2: list[str]) -> tuple[object, str]:
                (log_dir / "shard-1.log").write_text(chr(10).join(lines1) + chr(10), encoding="utf-8")
                (log_dir / "shard-2.log").write_text(chr(10).join(lines2) + chr(10), encoding="utf-8")
                buf = io.StringIO()
                with contextlib.redirect_stdout(buf):
                    rc: object = partition_audit(4, log_dir)
                return rc, buf.getvalue()

            rc_full, out_full = logs_rc(caught_lines[:half], caught_lines[half:])
            check("聚合：全覆盖放行", rc_full, 0)
            check("聚合要打出 COVERAGE 读数", "COVERAGE 2 份日志" in out_full, True)
            rc_miss, out_miss = logs_rc(caught_lines[:half], caught_lines[half:-1])
            check("聚合：缺判决必须判红", rc_miss, 1)
            check("缺判决要点名到条目", "缺判决" in out_miss and names[-1] in out_miss, True)
            rc_unk, out_unk = logs_rc(caught_lines[:half], caught_lines[half:] + ["caught    ghost-entry  [x]"])
            check("聚合：不认识条目必须判红", rc_unk, 1)
            check("不认识条目要点名", "不认识条目" in out_unk and "ghost-entry" in out_unk, True)
            rc_dup, out_dup = logs_rc(caught_lines[:half] + [caught_lines[0]], caught_lines[half:])
            check("聚合：重复判决必须判红", rc_dup, 1)
            check("重复判决要点名", "重复判决" in out_dup, True)
            rc_bad, out_bad = logs_rc(caught_lines[:half], caught_lines[half:-1] + [f"SURVIVED  {names[-1]}"])
            check("聚合：非杀死判决必须判红", rc_bad, 1)
            check("非杀死要点名", "非杀死" in out_bad and names[-1] in out_bad, True)
            empty_dir = root / "empty"
            empty_dir.mkdir()
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc_nolog = partition_audit(4, empty_dir)
            check("聚合：读不到日志必须判红", rc_nolog, 1)
            check("无日志要点名 NO SHARD LOGS", "NO SHARD LOGS" in buf.getvalue(), True)

            MUTANTS.clear()
            buf = io.StringIO()
            with contextlib.redirect_stdout(buf):
                rc_empty_reg = partition_audit(4, None)
            check("聚合：空登记表同样判红", rc_empty_reg, 1)
        finally:
            MUTANTS.clear()
            MUTANTS.extend(saved)
            os.environ.pop("MUTATION_CHECK_LOCK_DIR", None)

    # 六、并行片：分区与铺树都是纯函数，用合成账钉住（真跑要开检出，自测不碰磁盘）
    sample = [{"name": f"m{i}", "file": "scripts/x.py", "pkg": "scripts/x.py",
               "filter": "", "old": "", "new": ""} for i in range(1, 9)]
    report4 = partition_report(sample, 4)
    check("并行：4 片覆盖全表", report4["covers_all"], True)
    check("并行：4 片不重叠", report4["disjoint"], True)
    check("并行：各片条数合起来等于总数", sum(report4["counts"]), len(sample))
    check("并行：overlay 认出已删文件", overlay_entries(" D scripts/a.py\n"), [("scripts/a.py", "delete")])
    check("并行：overlay 拆重命名", overlay_entries("R  old.py -> new.py\n"),
          [("old.py", "delete"), ("new.py", "copy")])
    check("并行：overlay 去掉引号", overlay_entries('?? "a b/c.py"\n'), [("a b/c.py", "copy")])
    check("并行：--parallel 解析", parse_args(["--parallel", "4", "--pkg", "x"])[6], 4)
    check("并行：--parallel=3 解析", parse_args(["--parallel=3"])[6], 3)

    def rejected_parallel(text: str) -> bool:
        try:
            parse_parallel(text)
        except SystemExit as exc:
            return exc.code == 2
        return False

    check("并行：--parallel 0 拒", rejected_parallel("0"), True)
    check("并行：--parallel 非数拒", rejected_parallel("abc"), True)
    merged = coverage_report(sample[:-1], ["caught m1\nCRASH-KILL m2\n", "caught m3\nSURVIVED m4\n"])
    check("并行：缺判决点名", merged["missing"], ["m5", "m6", "m7"])
    check("并行：存活不进 caught", merged["not_killed"], ["m4"])

    # 四c、门禁面：被 workflow / AGENTS.md 点名的门都要有变异条目；欠账冻结在清单里，只许减少。
    with tempfile.TemporaryDirectory() as scope_tmp:
        sroot = pathlib.Path(scope_tmp)
        (sroot / "scripts").mkdir()
        (sroot / ".github" / "workflows").mkdir(parents=True)
        (sroot / "scripts" / "open_gate.py").write_text("x = 1\n", encoding="utf-8")
        (sroot / "scripts" / "orphan.py").write_text("y = 1\n", encoding="utf-8")
        (sroot / ".github" / "workflows" / "ci.yml").write_text(
            "run: python3 scripts/open_gate.py\n", encoding="utf-8")
        check("被点名的门认得出来", sorted(cited_gates(sroot)), ["open_gate.py"])
        check("没被点名的小工具不算门", "orphan.py" in cited_gates(sroot), False)
        (sroot / ".github" / "workflows" / "ghost.yml").write_text(
            "run: python3 scripts/ghost.py\n", encoding="utf-8")
        check("workflow 点名但文件不在 ⇒ 不算门（点错字不等于有一道门）",
              "ghost.py" in cited_gates(sroot), False)
        baseline = sroot / "scripts" / "mutant_scope_baseline.txt"
        baseline.write_text("# 空清单\n", encoding="utf-8")
        gap = gate_scope_audit([], root=sroot)
        check("门一条变异都没有 ⇒ 红", [line.split("（")[0] for line in gap],
              ["gate-no-mutants=scripts/open_gate.py"])
        baseline.write_text("scripts/open_gate.py\n", encoding="utf-8")
        check("冻结在清单里 ⇒ 绿", gate_scope_audit([], root=sroot), [])
        registered = [{"name": "m", "pkg": "scripts/open_gate.py",
                       "file": "scripts/open_gate.py", "old": "x = 1", "new": "x = 2"}]
        check("已补齐却还留在清单 ⇒ 红（清单该减）",
              [line.split("（")[0] for line in gate_scope_audit(registered, root=sroot)],
              ["gate-baseline-stale=scripts/open_gate.py"])
        baseline.write_text("scripts/orphan.py\n", encoding="utf-8")
        check("清单指向不被点名的脚本 ⇒ 红",
              any(line.startswith("gate-baseline-stale=scripts/orphan.py")
                  for line in gate_scope_audit(registered, root=sroot)), True)
        baseline.write_text("open_gate\n", encoding="utf-8")
        check("清单行没写 scripts/ 前缀 ⇒ 红",
              any("gate-baseline-bad-line" in line
                  for line in gate_scope_audit([], root=sroot)), True)
        baseline.unlink()
        check("清单缺失 ⇒ 红（删清单不等于补齐）",
              any("读不到" in line for line in gate_scope_audit([], root=sroot)), True)
        (sroot / "scripts" / "yaml_gate.py").write_text("z = 1\n", encoding="utf-8")
        (sroot / ".github" / "workflows" / "extra.yaml").write_text(
            "run: python3 scripts/yaml_gate.py\n", encoding="utf-8")
        check("workflow 用 .yaml 后缀也被扫到（只认 *.yml 会漏一道门）",
              "yaml_gate.py" in cited_gates(sroot), True)
        (sroot / ".agent" / "checks").mkdir(parents=True)
        for name in ("registry_gate.py", "heavy_gate.py", "local_gate.py"):
            (sroot / "scripts" / name).write_text("v = 1\n", encoding="utf-8")
        (sroot / ".agent" / "checks" / "registry.json").write_text(json.dumps({"checks": [
            {"id": "C1", "kind": "cmd", "tier": "fast",
             "run": "python scripts/registry_gate.py --self-test"},
            {"id": "C2", "kind": "cmd", "tier": "heavy",
             "run": "python scripts/heavy_gate.py --self-test"},
            {"id": "C3", "kind": "cmd", "tier": "fast", "local_only": True,
             "run": "python scripts/local_gate.py --self-test"},
        ]}), encoding="utf-8")
        reg_cg = cited_gates(sroot)
        check("tools/checks.sh 间接跑的 registry fast cmd 门也算门",
              reg_cg.get("registry_gate.py"), ".agent/checks/registry.json#C1")
        check("heavy / local_only 的 registry 检查 CI 不跑，不算门",
              sorted(n for n in ("heavy_gate.py", "local_gate.py") if n in reg_cg), [])
        check("`--gate-scope` 走的是审计不是跑变异",
              parse_args(["--gate-scope"])[7], True)
        (sroot / "tools").mkdir()
        (sroot / "tools" / "tool_gate.py").write_text("q = 1\n", encoding="utf-8")
        (sroot / ".github" / "workflows" / "tool.yml").write_text(
            "run: python tools/tool_gate.py --self-test\n", encoding="utf-8")
        check("tools 门也被门禁面扫到", "tool_gate.py" in cited_tools(sroot), True)
        tool_gap = gate_scope_audit([], root=sroot)
        check("tools 门缺变异条目 ⇒ 红",
              any(line.startswith("tool-gate-no-mutants=tools/tool_gate.py")
                  for line in tool_gap), True)
        tool_registered = [{"name": "tm", "pkg": "tools/tool_gate.py",
                            "file": "tools/tool_gate.py", "old": "q = 1", "new": "q = 2"}]
        check("tools 门补上变异条目 ⇒ 该条缺口消失",
              any(line.startswith("tool-gate-no-mutants=tools/tool_gate.py")
                  for line in gate_scope_audit(tool_registered, root=sroot)), False)

    if failures:
        for line in failures:
            print(line)
        print(f"self-test: {total - len(failures)}/{total} passed")
        return 1
    print(f"self-test: {total}/{total} passed")
    return 0


if __name__ == "__main__":
    if "--self-test" in sys.argv[1:]:
        sys.exit(self_test())
    sys.exit(main(*parse_args(sys.argv[1:])))
