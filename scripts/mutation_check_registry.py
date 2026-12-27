"""mutation_check 的目标解析、preflight、分片对账与门禁面审计（无副作用纯查询/读写配置）。"""

from __future__ import annotations

import json
import pathlib
import re
import sys
import tomllib
import zlib

ROOT = pathlib.Path(__file__).resolve().parents[1]

MUTANT_DIR = pathlib.Path(__file__).resolve().parent / "mutants"

# 门脚本自测面的标记串只能拼出来：本文件自己也是被检测对象，
# 写死字面量会让 `has_own_logic("scripts/mutation_check.py")` 把自己判成"有自测面"。
SELFTEST_MARKER = "def self_" + "test("
# bash 侧同理：标记串拼出来，别让自己的字面量把检测结果带偏。
SELFTEST_MARKER_SH = "self_" + "test() {"
SELFTEST_FUNC = re.compile(r"(?m)^def (?:_?self_?test|_?selftest)\(")

# 显式豁免：只有"整个 crate 不含自有逻辑"这种**可以被机器复核**的理由才收在这里。
# 复核在 has_own_logic()：一旦该包出现了 fn/impl，豁免自动失效并判红（防止理由烂掉）。
EXEMPT: dict[str, str] = {
    "sansheng": "三值工具箱的伞包：lib.rs 只有 pub use 转发与文档 doctest，无自有规则",
    "scripts/gen_docs_charts.py": "出图脚本，无自测面且非承重判定；不参与发布门禁",
    # 这两个是薄壳（5 / 19 行），没有可钉的判定；一旦有人给它们补 self_test()，豁免自动过期。
    "scripts/bench.sh": "基准薄壳（5 行）：只是把参数转给 cargo bench，无可变异判定",
    "scripts/publish.sh": "发布薄壳（19 行）：版本校验后转给 cargo publish，无可变异判定",
}

FN_OR_IMPL = re.compile(
    r"^\s*(pub\s+)?(const\s+|unsafe\s+|async\s+)*(fn|impl)\b", re.M
)

VERDICT_LINE = re.compile(
    r"^(caught|CRASH-KILL|HANG-KILL|TIMEOUT|LOCK-WAIT|SURVIVED|NO-OUTPUT|FALSE-KILL|UNNAMED)\s+(.+?)(?:\s\s\[.*)?$",
    re.M,
)

TEST_MODULE = re.compile(r"#\[cfg\(test\)\]\s*mod\s+\w+")

GATE_BASELINE = pathlib.Path("scripts") / "mutant_scope_baseline.txt"
REGISTRY = pathlib.Path(".agent") / "checks" / "registry.json"
GATE_CITE = re.compile(r"scripts/([A-Za-z0-9_.-]+\.py)")
TOOL_CITE = re.compile(r"tools/([A-Za-z0-9_.-]+\.py)")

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


def _test_args_of(mutant: dict) -> list[str] | None:
    """条目的自定义测试参数；没写 = 旧口径直接走自测入口。

    `tools/*.py` 的用户态门禁不全是统一自测参数（有的是子命令、有的是
    `-SelfTest` 或直接无参运行），允许在条目上显式声明。空数组表示"真的不带参数"，
    与没写（默认自测参数）区分开。
    """
    raw = mutant.get("test_args")
    if raw is None:
        return None
    if not isinstance(raw, list) or any(not isinstance(item, str) or not item for item in raw):
        raise ValueError("test_args 必须是字符串数组")
    return list(raw)


def selftest_marker(runner: str) -> str:
    return SELFTEST_MARKER_SH if runner == "bash" else SELFTEST_MARKER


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
    """脚本走自测入口；crate 走 cargo test。features 只对 cargo 有意义，必须带开关。"""
    if runner in ("python", "bash"):
        if targets or features:
            raise ValueError(f"{runner} 目标不支持 target/targets/features（它们不是 cargo 概念）")
        args = ["--self\u002dtest"] if test_args is None else list(test_args)
        if runner == "python":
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
    manifest = ROOT / "crates" / pkg / "Cargo.toml"
    standalone = manifest.is_file() and "\n[workspace]" in manifest.read_text(encoding="utf-8")
    package = ["--manifest-path", f"crates/{pkg}/Cargo.toml"] if standalone else ["-p", pkg]
    return ["cargo", "test", "-q", *package, *flags, test_filter, "--locked"]


def hang_secs_of(mutant: dict) -> float | None:
    """登记表里声明"这条变异必然死循环"时用它自己的短超时；没声明就用默认。"""
    declared = mutant.get("hang_secs")
    return float(declared) if declared else None


def has_own_logic(pkg: str, *, root: pathlib.Path = ROOT) -> bool:
    """豁免是否已过期。

    - python 门脚本（`scripts/*.py`）：**有自测面却不登记变异** ⇒ 过期（该补条目）；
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
            test_args = _test_args_of(mutant)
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

