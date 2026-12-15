#!/usr/bin/env python3
"""README「稳定 API」表 ↔ Cargo 发布口径对账门。

动机（真实漂移，#1147）：这张表是人手维护的，坏掉时句子照样通顺——

1. 表头写「**N 个**」，N 和表内行数各自演化（多一行少一行都不报）；
2. 表里列了已经 `publish = false` 的 crate（`trit-orch` 就是这样挂着的），
   读者照着 `cargo add` 会 404；
3. crate 改名/删除后，表里留着一个不存在的名字；
4. 同一行重复两遍，计数却只算一次。

口径：这张表是**对外承诺的子集**，不要求所有可发布 crate 都上表（内部件如
`trit-log` / `trit-fmt` 可以不上）。所以只判三件事：

1. 计数：表头 `**N 个**` == 表内数据行数；
2. 存在：每一行都能在 `crates/<name>/Cargo.toml` 找到；
3. 可发布：该 crate 的 `publish` 不得是 `false` / `[]`，
   含 `publish.workspace = true` 时继承根 `[workspace.package].publish` 的情形。

读不到表、读不到根 Cargo.toml ⇒ 判红（失明不等于对上了）。

用法：
  python scripts/readme_crates.py
  python scripts/readme_crates.py --self-test
"""

from __future__ import annotations

import pathlib
import re
import sys
import tempfile
import tomllib

ROOT = pathlib.Path(__file__).resolve().parents[1]
README = ROOT / "README.md"
CRATES = ROOT / "crates"

SECTION = re.compile(r"稳定 API（[^）]*?，\*\*(\d+) 个\*\*[^）]*）")
HEADER = re.compile(r"^\|\s*crate\s*\|\s*内容\s*\|\s*$")
ROW = re.compile(r"^\|\s*`([A-Za-z0-9_-]+)`\s*\|")


def parse_table(text: str) -> tuple[int, list[str]]:
    """从 README 里抠出（表头计数, 表内 crate 名列表）。"""
    lines = text.splitlines()
    start = None
    count = 0
    for index, line in enumerate(lines):
        match = SECTION.search(line)
        if match:
            start = index
            count = int(match.group(1))
            break
    if start is None:
        raise ValueError("找不到「稳定 API（…，**N 个**）」表头行")

    header = None
    for index in range(start, len(lines)):
        if HEADER.match(lines[index]):
            header = index
            break
        if lines[index].startswith("## "):
            break
    if header is None:
        raise ValueError("「稳定 API」行之后找不到 `| crate | 内容 |` 表格")

    names: list[str] = []
    for line in lines[header + 2 :]:  # 跳过表头与分隔行
        match = ROW.match(line)
        if not match:
            break
        names.append(match.group(1))
    if not names:
        raise ValueError("「稳定 API」表格没有任何数据行")
    return count, names


def publish_banned(crate_toml: pathlib.Path, workspace_publish: object) -> bool:
    """该 crate 是否被禁止发布（publish = false 或 publish = []）。"""
    data = tomllib.loads(crate_toml.read_text(encoding="utf-8"))
    publish = data.get("package", {}).get("publish", None)
    if isinstance(publish, dict) and publish.get("workspace") is True:
        publish = workspace_publish
    if publish is False:
        return True
    return isinstance(publish, list) and len(publish) == 0


def check(
    text: str,
    crates_dir: pathlib.Path,
    workspace_publish: object,
) -> list[str]:
    """返回问题列表；空列表即绿。"""
    try:
        count, names = parse_table(text)
    except ValueError as error:
        return [str(error)]

    problems: list[str] = []
    if len(names) != count:
        problems.append(f"表头写 {count} 个，表内实际 {len(names)} 行")

    seen: set[str] = set()
    for name in names:
        if name in seen:
            problems.append(f"`{name}` 在表里重复出现")
        seen.add(name)

        manifest = crates_dir / name / "Cargo.toml"
        if not manifest.is_file():
            problems.append(f"`{name}` 不在 crates/ 下（找不到 {name}/Cargo.toml）")
            continue
        if publish_banned(manifest, workspace_publish):
            problems.append(f"`{name}` 已 publish = false，不能列进「可发布」表")
    return problems


def workspace_publish() -> object:
    """根 Cargo.toml 的 [workspace.package].publish。"""
    data = tomllib.loads((ROOT / "Cargo.toml").read_text(encoding="utf-8"))
    return data.get("workspace", {}).get("package", {}).get("publish", None)


FIXTURE_OK = """\
# 夹具

稳定 API（对外承诺的子集，**2 个**，均可发布到 crates.io）：

| crate | 内容 |
|---|---|
| `a` | 甲 |
| `b` | 乙 |
"""


def _fixture(root: pathlib.Path, readme: str, b_banned: bool) -> pathlib.Path:
    crates = root / "crates"
    for name in ("a", "b"):
        directory = crates / name
        directory.mkdir(parents=True, exist_ok=True)
        extra = "publish = false\n" if (name == "b" and b_banned) else ""
        (directory / "Cargo.toml").write_text(
            f'[package]\nname = "{name}"\nversion = "0.1.0"\n{extra}',
            encoding="utf-8",
        )
    return crates


def self_test() -> int:
    cases = [
        ("正例：2 项都在、都可发布", FIXTURE_OK, False, None),
        ("计数不符", FIXTURE_OK.replace("**2 个**", "**3 个**"), False, "表头写 3 个"),
        (
            "不存在的 crate",
            FIXTURE_OK.replace("| `b` | 乙 |", "| `ghost` | 乙 |"),
            False,
            "不在 crates/ 下",
        ),
        ("publish = false", FIXTURE_OK, True, "publish = false"),
        (
            "重复行",
            FIXTURE_OK.replace("| `b` | 乙 |", "| `a` | 乙 |"),
            False,
            "重复出现",
        ),
    ]
    failed = 0
    with tempfile.TemporaryDirectory() as tmp:
        root = pathlib.Path(tmp)
        for label, readme, banned, expect in cases:
            crates = _fixture(root, readme, banned)
            problems = check(readme, crates, None)
            if expect is None:
                ok = not problems
                detail = "绿" if ok else "；".join(problems)
            else:
                ok = any(expect in problem for problem in problems)
                detail = "；".join(problems) or "（没有报出任何问题）"
            if ok:
                print(f"ok        {label}  [{detail}]")
            else:
                print(f"  FAIL {label}  [{detail}]")
                failed += 1
    print(f"self-test: {len(cases) - failed}/{len(cases)} passed")
    return 0 if failed == 0 else 1


def main() -> int:
    if "--self-test" in sys.argv[1:]:
        return self_test()
    try:
        text = README.read_text(encoding="utf-8")
        inherited = workspace_publish()
    except OSError as error:
        print(f"结论：红（读不到文件：{error}）")
        return 1

    problems = check(text, CRATES, inherited)
    if problems:
        print(f"结论：红（{len(problems)} 条）")
        for problem in problems:
            print(f"- {problem}")
        return 1

    count, names = parse_table(text)
    print(f"结论：绿（表头 {count} 个 = 表内 {len(names)} 行，全部有 crate 且可发布）")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
