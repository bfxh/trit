#!/usr/bin/env python3
"""变异登记表体检：每条锚点必须指得到一个文件、且在那个文件里唯一。

为什么单独一道门：`mutation_check.py` 的 preflight 也查这个，但它只在**那个包被跑到**时查。
CI 的变异作业按改动选包（`mutation (changed crates)`），于是「文件搬走了、锚点还指老路径」
这种漂移可以安静地烂好几年——2026-12-03 实测主干 1841 条里就有 10 条是这么死的
（`trit-circuit` 9 条指拆分前的 `src/coverage.rs`/`src/sat_cnf.rs`，`trit-build` 1 条指 `src/cache.rs`）。
那 10 条从拆分那天起一条都没跑过，而登记表还在声称它们存在 ⇒ 「这条判定有反证兜着」是假的。
这道门每次都跑，把「跳过」变成「判红」。

判定口径：
  - 拦：登记表目录空了（一道反证都没有 = 门自己没了）；
  - 拦：某张表读不出来 / 顶层不是数组 / 是空表 ⇒ 那个包的变异面**整块消失**。
        旧代码把这三种都当成「这张表没有条目」继续报绿，而仓里有 109 张表、
        少一张只让总数小几十，谁也不会察觉（`god_object_surface.json` 被整篇
        贴进来的残块骗过一整轮，就是同一个形状；这里是第二处）；
  - 拦：`file` 指向的文件不存在 ⇒ 点名条目与路径；
  - 拦：`old` 锚点在那个文件里出现 0 次或 >1 次 ⇒ 0 次等于门会 BAD MUTANT（或跳过），
        >1 次等于改错地方也能骗过；
  - 拦：同一个包内条目重名 ⇒ `--only <名字>` 会一条不剩或一抓一串，复跑口径失真；
  - 不拦：`new` 写得好不好看、跑不跑得动（那是变异门的事）。

用法：
  python scripts/mutant_anchors.py            # 体检全仓，有问题就 rc=1
  python scripts/mutant_anchors.py --quiet    # 只在有问题时说话
  python scripts/mutant_anchors.py --self-test
"""

from __future__ import annotations

import json
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
REG_DIR = "scripts/mutants"


def read_universal(path: pathlib.Path) -> str:
    """与 `mutation_check.py` 同口径：按通用换行读，CRLF 的工作树里锚点仍按 \\n 匹配。"""
    return path.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")


def load_registries(root: pathlib.Path) -> tuple[list[tuple[str, list[dict]]], list[str]]:
    """返回（各表, 读表的问题）。读坏了必须交出去：一张表变空 = 那个包的变异面整块没了。"""
    here = root / REG_DIR
    if not here.is_dir():
        return [], [f"{REG_DIR} 目录不存在 ⇒ 变异面整个空了"]
    out: list[tuple[str, list[dict]]] = []
    problems: list[str] = []
    for reg in sorted(here.glob("*.json")):
        try:
            rows = json.loads(reg.read_text(encoding="utf-8-sig"))
        except (OSError, ValueError) as exc:
            problems.append(f"{reg.name}: 读不出来（{exc.__class__.__name__}）⇒ 这个包的变异面整块消失")
            continue
        if not isinstance(rows, list):
            problems.append(f"{reg.name}: 顶层是 {type(rows).__name__} 不是数组 ⇒ 整篇贴错位置，一条都没读")
            continue
        if not rows:
            problems.append(f"{reg.name}: 表是空的 ⇒ 这个包一道反证都没有了")
        out.append((reg.name, rows))
    return out, problems


def entry_problems(entry: dict, root: pathlib.Path) -> list[str]:
    """一条登记项的问题清单（空 = 这条没问题）。"""
    name = str(entry.get("name") or "(无名条目)")
    rel = str(entry.get("file") or "")
    if not rel:
        return [f"{name}: 没写 file"]
    target = root / rel
    if not target.is_file():
        return [f"{name}: 锚点指向的文件不存在（{rel}）"]
    old = str(entry.get("old") or "")
    if not old:
        return [f"{name}: 没写 old 锚点（空串在每一行都算命中，等于没有反证）"]
    count = read_universal(target).count(old)
    if count == 0:
        return [f"{name}: 锚点在 {rel} 里出现 0 次（代码搬走了或改写了）"]
    if count > 1:
        return [f"{name}: 锚点在 {rel} 里出现 {count} 次（改哪一条都不确定）"]
    return []


def duplicate_problems(rows: list[dict]) -> list[str]:
    """同一个包内重名 ⇒ `--only` 的复跑口径失真。"""
    seen: dict[str, int] = {}
    for row in rows:
        if isinstance(row, dict):
            key = str(row.get("pkg") or "") + "\x00" + str(row.get("name") or "")
            seen[key] = seen.get(key, 0) + 1
    return [
        f"{pkg}: 同名条目 {n} 条（--only 点名会失准）"
        for pkg, n in sorted((key.split("\x00", 1)[0], n) for key, n in seen.items() if n > 1)
    ]


def audit(root: pathlib.Path) -> tuple[list[str], int]:
    """返回（问题清单，扫过的条目数）。"""
    registries, problems = load_registries(root)
    total = sum(len(rows) for _, rows in registries)
    if total == 0 and not problems:
        problems.append(f"{REG_DIR} 里一条登记都没有 ⇒ 变异面整个空了")
    for reg_name, rows in registries:
        for row in rows:
            if not isinstance(row, dict):
                problems.append(f"{reg_name}: 有条目不是对象")
                continue
            for problem in entry_problems(row, root):
                problems.append(f"{reg_name} :: {problem}")
        problems.extend(f"{reg_name} :: {problem}" for problem in duplicate_problems(rows))
    return problems, total


def main(argv: list[str]) -> int:
    quiet = "--quiet" in argv
    problems, total = audit(ROOT)
    if problems:
        print(f"登记表体检判红（{len(problems)} 条 / 共 {total} 条）：")
        for line in problems[:60]:
            print("  " + line)
        if len(problems) > 60:
            print(f"  …… 其余 {len(problems) - 60} 条同口径")
        print("修法：把 `file`/`old` 跟到代码的新家（锚点要在那个文件里唯一），"
              "确认这条判定不再存在才删条目——删条目等于把反证撤了。")
        return 1
    if not quiet:
        print(f"OK 登记表 {total} 条：文件都在、锚点唯一、包内无重名")
    return 0


def self_test() -> int:
    """每条判据一条反证：把它改坏必须在这里变红，不然就是摆设。"""
    import tempfile

    total = [0]
    failures: list[str] = []

    def check(label, got, want):
        total[0] += 1
        if got != want:
            failures.append(f"{label}：期望 {want!r}，实际 {got!r}")

    def repo(rows: list[dict], *, src: str = "def f():\n    return 1\n") -> pathlib.Path:
        root = pathlib.Path(tempfile.mkdtemp(prefix="anchors-"))
        (root / REG_DIR).mkdir(parents=True)
        (root / "a.py").write_text(src, encoding="utf-8")
        (root / REG_DIR / "a.json").write_text(json.dumps(rows, ensure_ascii=False), encoding="utf-8")
        return root

    good = [{"name": "a: 去掉守卫", "file": "a.py", "old": "    return 1", "new": "    return 2", "pkg": "a.py"}]
    check("锚点在 ⇒ 没问题", entry_problems(good[0], repo(good)), [])

    root = repo(good)
    (root / "a.py").unlink()
    check("文件不存在 ⇒ 点名路径（这就是主干烂掉的那 10 条的形状）",
          entry_problems(good[0], root), ["a: 去掉守卫: 锚点指向的文件不存在（a.py）"])

    root = repo(good, src="def f():\n    return 3\n")
    check("锚点 0 次 ⇒ 判红而不是跳过",
          entry_problems(good[0], root), ["a: 去掉守卫: 锚点在 a.py 里出现 0 次（代码搬走了或改写了）"])

    root = repo(good, src="x = 1\nreturn 1\ny = 2\nreturn 1\n")
    check("锚点多次 ⇒ 判红（改哪一条都不确定）",
          len(entry_problems(good[0], root)), 1)

    crlf = repo(good)
    crlf_row = dict(good[0], old="def f():\n    return 1")
    (crlf / "a.py").write_bytes("def f():\r\n    return 1\r\n".encode("utf-8"))
    check("CRLF 工作树里两行锚点 ⇒ 靠归一命中（不归一就假报 0 次）",
          entry_problems(crlf_row, crlf), [])
    check("CRLF 工作树里单行锚点也照旧命中", entry_problems(good[0], crlf), [])

    check("没写 file ⇒ 点名",
          entry_problems({"name": "空", "old": "x"}, repo(good)), ["空: 没写 file"])

    check("没写 old 锚点 ⇒ 点名（空串在每一行都算命中，等于没有反证）",
          entry_problems({"name": "空锚", "file": "a.py"}, repo(good)),
          ["空锚: 没写 old 锚点（空串在每一行都算命中，等于没有反证）"])

    dup = repo(good + [dict(good[0])])
    check("同包重名 ⇒ 判红（--only 点名会失准）",
          len(duplicate_problems(load_registries(dup)[0][0][1])), 1)

    empty = pathlib.Path(tempfile.mkdtemp(prefix="anchors-empty-"))
    (empty / REG_DIR).mkdir(parents=True)
    check("登记表目录空了 ⇒ 判红而不是「没问题」", audit(empty)[0],
          [f"{REG_DIR} 里一条登记都没有 ⇒ 变异面整个空了"])

    # 整张表被换掉/截断/清空：那个包的变异面整块消失，而别的表还在
    # ⇒ 只靠「总条目数为 0」是抓不到的（这正是 #1433 那个残块的形状）。
    swapped = repo(good)
    (swapped / REG_DIR / "a.json").write_text('{"mutants": []}', encoding="utf-8")
    check("表顶层被换成对象 ⇒ 点名那张表，而不是当「这张没条目」",
          audit(swapped)[0], ["a.json: 顶层是 dict 不是数组 ⇒ 整篇贴错位置，一条都没读"])

    broken = repo(good)
    (broken / REG_DIR / "a.json").write_text('[{"name": "a: 去掉守卫",', encoding="utf-8")
    check("表被截断成非法 JSON ⇒ 点名那张表",
          audit(broken)[0], ["a.json: 读不出来（JSONDecodeError）⇒ 这个包的变异面整块消失"])

    blank = repo(good)
    (blank / REG_DIR / "a.json").write_text("[]", encoding="utf-8")
    check("表被清成空数组 ⇒ 点名（这个包一道反证都没有了）",
          audit(blank)[0], ["a.json: 表是空的 ⇒ 这个包一道反证都没有了"])

    two = repo(good)
    (two / REG_DIR / "b.json").write_text("{}", encoding="utf-8")
    check("好表还在、坏表也在 ⇒ 照样点名坏的那张（总数 > 0 不能当没事）",
          audit(two)[0], ["b.json: 顶层是 dict 不是数组 ⇒ 整篇贴错位置，一条都没读"])

    dead = repo([dict(good[0], old="    return 9")])
    check("audit 端到端 ⇒ 死锚点被点名到登记表与条目（不是只在小函数里对）",
          audit(dead)[0],
          ["a.json :: a: 去掉守卫: 锚点在 a.py 里出现 0 次（代码搬走了或改写了）"])
    check("audit 数得到条数（0 条不等于没问题）", audit(dead)[1], 1)
    check("真仓全量 ⇒ 扫到条目且体检通过", (audit(ROOT)[1] > 1000, audit(ROOT)[0]), (True, []))

    if failures:
        for line in failures:
            print("  FAIL " + line)
        print(f"self-test: {total[0] - len(failures)}/{total[0]} passed")
        return 1
    print(f"self-test: {total[0]}/{total[0]} passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(self_test() if "--self-test" in sys.argv[1:] else main(sys.argv[1:]))
