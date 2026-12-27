#!/usr/bin/env python3
"""self_update 自测分片：CI 审面对齐、刷新台账、载荷门与追加型台账场景。"""

from __future__ import annotations

import os
import pathlib
import subprocess


def run(api, tmp, check_at, run_main, sh, mk_repo, with_remote) -> None:
    for _name, _value in api.items():
        if not _name.startswith('__'):
            globals()[_name] = _value

    here = pathlib.Path.cwd()
    gates28, unj28, tam28 = gates_for(here)
    check_at("审面接线：GATE_SCRIPTS 每一道都真进了门清单（不是只往元组里塞名字）",
             (sorted(n for n, _ in gates28 if n.endswith(".py")), unj28, tam28),
             (sorted(GATE_SCRIPTS), [], []))
    names28, err28 = ci_gate_names(here)
    if names28:
        check_at("真仓口径：CI 点名的门全被纳管，且审面清单不是空的",
                 (sorted(names28 - set(GATE_SCRIPTS) - set(GATE_EXEMPT)), len(names28) >= 20,
                  len(set(GATE_SCRIPTS) & names28) >= 16), ([], True, True))
    else:
        check_at("读不到 CI 清单的检出 ⇒ 明说读不出，不自证为空",
                 (bool(err28), names28 == set()), (True, True))

    # --refresh-ledgers：落地后收紧台账。桩门按参数分家：门模式（无参）安静绿，
    # --update 才写基线/拒收——否则审副本那一步自己就红，测不到落地后这半边。
    ws11, remote11 = tmp / "ws11", tmp / "remote11.git"
    mk_repo(ws11)
    with_remote(ws11, remote11)
    (ws11 / "scripts").mkdir()
    (ws11 / "scripts" / "module_budget.py").write_text(
        "import pathlib, sys\n"
        "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
        "    pathlib.Path('scripts/module_budget_baseline.json').write_text("
        "'{\"caps\": []}\\n', encoding='utf-8')\n"
        "    print('台账已写：module_budget')\n"
        "    sys.exit(0)\n"
        "print('stub ok')\n", encoding='utf-8')
    (ws11 / "scripts" / "test_surface.py").write_text(
        "import pathlib, sys\n"
        "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
        "    pathlib.Path('scripts/test_surface_baseline.json').write_text("
        "'{}\\n', encoding='utf-8')\n"
        "    print('台账已写：test_surface')\n"
        "    sys.exit(0)\n"
        "print('stub ok')\n", encoding='utf-8')
    sh(ws11, "add", "scripts/module_budget.py", "scripts/test_surface.py")
    sh(ws11, "commit", "-q", "-m", "台账门桩")
    sh(ws11, "push", "-q", "origin", "main")
    clone11 = tmp / "clone11"
    sh(tmp, "clone", "-q", str(remote11), str(clone11))
    sh(clone11, "checkout", "-q", "-B", "main", "origin/main")
    sh(clone11, "config", "user.email", "t@t")
    sh(clone11, "config", "user.name", "t")
    (clone11 / "next11.txt").write_text("next11\n", encoding="utf-8")
    sh(clone11, "add", "next11.txt")
    sh(clone11, "commit", "-q", "-m", "next11")
    sh(clone11, "push", "-q", "origin", "main")
    rc, out = run_main(["--apply", "--refresh-ledgers", "--repo-root", str(ws11)])
    check_at("刷新：两个台账门 --update 都绿 ⇒ rc0",
             (rc, "台账刷新 module_budget.py --update: 绿" in out,
              "台账刷新 test_surface.py --update: 绿" in out), (0, True, True))
    check_at("刷新出的基线留在工作区、只报告不提交、HEAD == origin",
             ("台账已刷新：2 个基线改动" in out,
              (ws11 / "scripts" / "module_budget_baseline.json").is_file(),
              (ws11 / "scripts" / "test_surface_baseline.json").is_file(),
              git(ws11, "rev-parse", "HEAD")[1].strip(),
              git(ws11, "rev-parse", "origin/main")[1].strip()),
             (True, True, True,
              git(ws11, "rev-parse", "origin/main")[1].strip(),
              git(ws11, "rev-parse", "origin/main")[1].strip()))
    rc, out = run_main(["--apply", "--repo-root", str(ws11)])
    check_at("脏树（基线未提交）照旧拒更；不带旗标没有刷新行",
             (rc, "脏工作区" in out, "台账刷新" in out), (1, True, False))
    (ws11 / "scripts" / "module_budget_baseline.json").unlink(missing_ok=True)
    (ws11 / "scripts" / "test_surface_baseline.json").unlink(missing_ok=True)

    ws15, remote15 = tmp / "ws15", tmp / "remote15.git"
    mk_repo(ws15)
    with_remote(ws15, remote15)
    (ws15 / "scripts").mkdir()
    (ws15 / "scripts" / "test_surface.py").write_text(
        "import pathlib, sys\n"
        "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
        "    pathlib.Path('scripts/test_surface_baseline.json').write_text("
        "'{}\\n', encoding='utf-8')\n"
        "    print('台账已写：test_surface')\n"
        "    sys.exit(0)\n"
        "print('stub ok')\n", encoding='utf-8')
    sh(ws15, "add", "scripts/test_surface.py")
    sh(ws15, "commit", "-q", "-m", "只有半个台账门")
    sh(ws15, "push", "-q", "origin", "main")
    clone15 = tmp / "clone15"
    sh(tmp, "clone", "-q", str(remote15), str(clone15))
    sh(clone15, "checkout", "-q", "-B", "main", "origin/main")
    sh(clone15, "config", "user.email", "t@t")
    sh(clone15, "config", "user.name", "t")
    (clone15 / "next15.txt").write_text("next15\n", encoding="utf-8")
    sh(clone15, "add", "next15.txt")
    sh(clone15, "commit", "-q", "-m", "next15")
    sh(clone15, "push", "-q", "origin", "main")
    rc, out = run_main(["--apply", "--refresh-ledgers", "--repo-root", str(ws15)])
    check_at("树里缺一个台账门 ⇒ 明说跳过、其余照刷",
             (rc, "台账刷新：跳过 module_budget.py（落地树里没有这个门）" in out,
              "台账刷新 test_surface.py --update: 绿" in out,
              (ws15 / "scripts" / "test_surface_baseline.json").is_file()),
             (0, True, True, True))

    ws12, remote12 = tmp / "ws12", tmp / "remote12.git"
    mk_repo(ws12)
    with_remote(ws12, remote12)
    (ws12 / "scripts").mkdir()
    (ws12 / "scripts" / "module_budget.py").write_text(
        "import pathlib, sys\n"
        "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
        "    pathlib.Path('scripts/module_budget_baseline.json').write_text("
        "'{}\\n', encoding='utf-8')\n"
        "    print('台账已写：module_budget')\n"
        "    sys.exit(0)\n"
        "print('stub ok')\n", encoding='utf-8')
    (ws12 / "scripts" / "test_surface.py").write_text(
        "import sys\n"
        "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
        "    print('REFUSED demo 5 -> 3（测试变少了）')\n"
        "    sys.exit(1)\n"
        "print('stub ok')\n", encoding='utf-8')
    sh(ws12, "add", "scripts/module_budget.py", "scripts/test_surface.py")
    sh(ws12, "commit", "-q", "-m", "拒收桩")
    sh(ws12, "push", "-q", "origin", "main")
    old12 = git(ws12, "rev-parse", "HEAD")[1].strip()
    clone12 = tmp / "clone12"
    sh(tmp, "clone", "-q", str(remote12), str(clone12))
    sh(clone12, "checkout", "-q", "-B", "main", "origin/main")
    sh(clone12, "config", "user.email", "t@t")
    sh(clone12, "config", "user.name", "t")
    (clone12 / "next12.txt").write_text("next12\n", encoding="utf-8")
    sh(clone12, "add", "next12.txt")
    sh(clone12, "commit", "-q", "-m", "next12")
    sh(clone12, "push", "-q", "origin", "main")
    rc, out = run_main(["--apply", "--refresh-ledgers", "--repo-root", str(ws12)])
    check_at("刷新拒收 ⇒ 判红并自动回滚（半套基线先收走，不赖给脏守卫）",
             (rc, "台账刷新 test_surface.py --update: 红" in out,
              "FAIL 台账刷新判红" in out, "已自动回滚到" in out), (1, True, True, True))
    check_at("回滚后 HEAD 回旧 SHA、本命令写的半套基线没留下",
             (git(ws12, "rev-parse", "HEAD")[1].strip(),
              (ws12 / "scripts" / "module_budget_baseline.json").exists(),
              (ws12 / "scripts" / "test_surface_baseline.json").exists()),
             (old12, False, False))
    rc, out = run_main(["--apply", "--refresh-ledgers", "--keep-on-red", "--repo-root", str(ws12)])
    check_at("--keep-on-red ⇒ 刷新红保留现场不回滚",
             (rc, git(ws12, "rev-parse", "HEAD")[1].strip() == old12,
              "--keep-on-red" in out),
             (1, False, True))
    check_at("保留现场时半套基线也留着（module_budget 那份在）",
             (ws12 / "scripts" / "module_budget_baseline.json").is_file(), True)

    # --deps-report：只报数不落锁。锁是真 cargo 生成的（零依赖包，离线也能解析）。
    ws13, remote13 = tmp / "ws13", tmp / "remote13.git"
    mk_repo(ws13)
    with_remote(ws13, remote13)
    (ws13 / "Cargo.toml").write_text(
        chr(10).join(["[package]", 'name = "fu13"', 'version = "0.1.0"',
                      'edition = "2021"', ""]), encoding="utf-8")
    (ws13 / "src").mkdir()
    (ws13 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
    sh(ws13, "add", "Cargo.toml", "src/lib.rs")
    sh(ws13, "commit", "-q", "-m", "rust13")
    sh(ws13, "push", "-q", "origin", "main")
    rc, out = run_main(["--check", "--offline", "--deps-report", "--repo-root", str(ws13)])
    check_at("离线 ⇒ 依赖报告明说跳过", (rc, "依赖报告：--offline 跳过" in out), (0, True))
    lockgen = subprocess.run(["cargo", "generate-lockfile"], cwd=ws13,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    check_at("夹具锁生成成功（零依赖不需要网络）", lockgen.returncode, 0)
    sh(ws13, "add", "Cargo.lock")
    sh(ws13, "commit", "-q", "-m", "lock")
    sh(ws13, "push", "-q", "origin", "main")
    lock_bytes = (ws13 / "Cargo.lock").read_bytes()
    rc, out = run_main(["--check", "--deps-report", "--repo-root", str(ws13)])
    check_at("依赖报告跑了且零写入（锁逐字节不变，不影响 rc）",
             (rc, "依赖报告" in out, (ws13 / "Cargo.lock").read_bytes() == lock_bytes),
             (0, True, True))
    rc, out = run_main(["--check", "--no-deps-report", "--repo-root", str(ws13)])
    check_at("--no-deps-report ⇒ 没有依赖报告行", (rc, "依赖报告" in out), (0, False))
    rc, out = run_main(["--check", "--repo-root", str(ws13)])
    check_at("不带旗标也默认出报告（默认开），锁仍逐字节不变",
             (rc, "依赖报告" in out, (ws13 / "Cargo.lock").read_bytes() == lock_bytes),
             (0, True, True))
    rc, out = run_main(["--check", "--deps-report", "--no-deps-report", "--repo-root", str(ws13)])
    check_at("两个旗标同时给 ⇒ 用法错", (rc, "二选一" in out), (2, True))
    clone13 = tmp / "clone13"
    sh(tmp, "clone", "-q", str(remote13), str(clone13))
    sh(clone13, "checkout", "-q", "-B", "main", "origin/main")
    sh(clone13, "config", "user.email", "t@t")
    sh(clone13, "config", "user.name", "t")
    (clone13 / "next13.txt").write_text("next13\n", encoding="utf-8")
    sh(clone13, "add", "next13.txt")
    sh(clone13, "commit", "-q", "-m", "next13")
    sh(clone13, "push", "-q", "origin", "main")
    rc, out = run_main(["--apply", "--deps-report", "--repo-root", str(ws13)])
    check_at("apply 落地后也出依赖报告，且锁仍逐字节不动",
             (rc, "依赖报告" in out, (ws13 / "Cargo.lock").read_bytes() == lock_bytes),
             (0, True, True))
    ws14, remote14 = tmp / "ws14", tmp / "remote14.git"
    mk_repo(ws14)
    with_remote(ws14, remote14)
    rc, out = run_main(["--check", "--deps-report", "--repo-root", str(ws14)])
    check_at("没有 Cargo.lock ⇒ 依赖报告明说跳过",
             (rc, "没有 Cargo.lock，跳过" in out), (0, True))

    # ws16：基线是**已跟踪**文件被改写（真仓里的常态）。这时收走半套基线只能
    # 靠 checkout 恢复，不能靠删——删掉跟踪文件等于把别人的历史一起抹了。
    ws16, remote16 = tmp / "ws16", tmp / "remote16.git"
    mk_repo(ws16)
    with_remote(ws16, remote16)
    (ws16 / "scripts").mkdir()
    (ws16 / "scripts" / "module_budget.py").write_text(
        "import pathlib, sys\n"
        "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
        "    pathlib.Path('scripts/module_budget_baseline.json').write_text("
        "'{\"v\": 2}\\n', encoding='utf-8')\n"
        "    print('台账改写：module_budget')\n"
        "    sys.exit(0)\n"
        "print('stub ok')\n", encoding='utf-8')
    (ws16 / "scripts" / "test_surface.py").write_text(
        "import sys\n"
        "if len(sys.argv) > 1 and sys.argv[1] == '--update':\n"
        "    print('REFUSED demo 5 -> 3（测试变少了）')\n"
        "    sys.exit(1)\n"
        "print('stub ok')\n", encoding='utf-8')
    # 桩基线必须是真台账形状：台账面按最坏处理形状读不懂的台账，{"v": 1} 会被判成读不懂。
    (ws16 / "scripts" / "module_budget_baseline.json").write_text(
        '{"limit": 800, "caps": []}\n', encoding='utf-8')
    sh(ws16, "add", "scripts/module_budget.py", "scripts/test_surface.py",
       "scripts/module_budget_baseline.json")
    sh(ws16, "commit", "-q", "-m", "已跟踪基线")
    sh(ws16, "push", "-q", "origin", "main")
    old16 = git(ws16, "rev-parse", "HEAD")[1].strip()
    clone16 = tmp / "clone16"
    sh(tmp, "clone", "-q", str(remote16), str(clone16))
    sh(clone16, "checkout", "-q", "-B", "main", "origin/main")
    sh(clone16, "config", "user.email", "t@t")
    sh(clone16, "config", "user.name", "t")
    (clone16 / "next16.txt").write_text("next16\n", encoding="utf-8")
    sh(clone16, "add", "next16.txt")
    sh(clone16, "commit", "-q", "-m", "next16")
    sh(clone16, "push", "-q", "origin", "main")
    rc, out = run_main(["--apply", "--refresh-ledgers", "--repo-root", str(ws16)])
    check_at("已跟踪基线被改写后刷新判红 ⇒ checkout 恢复（不是删）并回滚",
             (rc, "已自动回滚到" in out,
              git(ws16, "rev-parse", "HEAD")[1].strip(),
              (ws16 / "scripts" / "module_budget_baseline.json")
              .read_text(encoding="utf-8").replace("\r\n", "\n")),
             (1, True, old16, '{"limit": 800, "caps": []}\n'))

    # fmt 覆盖面：workspace 之外的路径依赖（被 exclude 的 third_party 之类）也必须在计划里，
    # 且覆盖面必须等于 `cargo fmt --all` —— 只遍历根成员就是本地绿、CI 的 --all 红。
    cov = tmp / "cov"
    for name in ("a", "third/p", "third/q", "third/d"):
        (cov / name / "src").mkdir(parents=True)
    (cov / "Cargo.toml").write_text(
        '[workspace]\nmembers = ["a"]\nexclude = ["third"]\n', encoding="utf-8")
    (cov / "a" / "Cargo.toml").write_text(
        chr(10).join(["[package]", 'name = "a"', 'version = "0.1.0"', 'edition = "2021"',
                      "", "[dependencies]",
                      'p = { path = "../third/p", optional = true }',
                      "", "[dev-dependencies]", 'q = { path = "../third/q" }', ""]),
        encoding="utf-8")
    (cov / "third" / "Cargo.toml").write_text(
        '[workspace]\nmembers = ["p", "q", "d"]\n', encoding="utf-8")
    for name in ("p", "q", "d"):
        (cov / "third" / name / "Cargo.toml").write_text(
            chr(10).join(["[package]", f'name = "{name}"', 'version = "0.1.0"',
                          'edition = "2021"', ""]), encoding="utf-8")
        (cov / "third" / name / "src" / "lib.rs").write_text("pub fn f() {}\n",
                                                             encoding="utf-8")
    (cov / "a" / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
    plan_cov, err_cov = fmt_plan(cov)
    check_at("fmt 计划 = 根成员 + 路径依赖 workspace 的全部成员（含从根不可达的）",
             (err_cov, sorted(label for label, _ in plan_cov)), ("", ["a", "d", "p", "q"]))
    check_at("workspace 外的包走 --manifest-path（-p 会报 not a member）",
             sorted(cmd[2] for label, cmd in plan_cov if label != "a"),
             ["--manifest-path"] * 3)
    check_at("全绿时 fmt 门绿", fmt_check(cov)[0], 0)
    (cov / "third" / "d" / "src" / "lib.rs").write_text("pub fn f( ) {  }\n",
                                                        encoding="utf-8")
    check_at("从根不可达的包没格式化 ⇒ 门红并点名它",
             (fmt_check(cov)[0], fmt_check(cov)[1].startswith("1/4 个包红：d")), (1, True))
    check_at("同一棵树 `cargo fmt --all -- --check` 也红（覆盖面真等于 --all）",
             run_cmd(["cargo", "fmt", "--all", "--", "--check"], cov)[0], 1)
    (cov / "third" / "d" / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
    (cov / "a" / "src" / "lib.rs").write_text("pub fn f( ) {  }\n", encoding="utf-8")
    check_at("根成员没格式化 ⇒ 门红并点名它",
             (fmt_check(cov)[0], fmt_check(cov)[1].startswith("1/4 个包红：a")), (1, True))
    broken = tmp / "broken"
    (broken / "src").mkdir(parents=True)
    (broken / "Cargo.toml").write_text('[package\nname = \n', encoding="utf-8")
    check_at("cargo metadata 读不懂 ⇒ fmt 门 fail-closed（看不见不等于绿）",
             (fmt_check(broken)[0], "cargo metadata 失败" in fmt_check(broken)[1]), (1, True))

    # 台账比对是纯函数：先按形状逐条验，再走端到端。
    caps_old = {"limit": 800, "caps": [{"file": "a.rs", "lines": 100}]}
    check_at("台账：模块预算上限抬高被点名",
             _regress_caps(caps_old, {"limit": 800, "caps": [{"file": "a.rs", "lines": 500}]}),
             ["module_budget 行数上限抬高：a.rs 100 → 500"])
    check_at("台账：模块预算收紧不算倒退",
             _regress_caps(caps_old, {"limit": 800, "caps": [{"file": "a.rs", "lines": 50}]}),
             [])
    check_at("台账：预算线抬高被点名",
             _regress_caps(caps_old, {"limit": 2000, "caps": [{"file": "a.rs", "lines": 100}]}),
             ["module_budget 预算线抬高：800 → 2000"])
    check_at("台账：形状读不懂按最坏处理",
             _regress_caps(caps_old, {"caps": "oops"}),
             ["module_budget 台账形状读不懂（要 {caps:[{file,lines}]}）⇒ 按最坏处理"])
    check_at("台账：测试计数改小被点名",
             _regress_counts({"crate/x": 10}, {"crate/x": 5}),
             ["test_surface 测试计数改小：crate/x 10 → 5"])
    check_at("台账：计数变大 / 载荷新增单位不算倒退",
             (_regress_counts({"crate/x": 10}, {"crate/x": 12}),
              _regress_counts({"crate/x": 10}, {"crate/x": 10, "crate/y": 3})), ([], []))
    check_at("台账：CHANGELOG 字节下限降低被点名",
             _regress_docs({"changelog": 1000, "drive_paths": {}},
                           {"changelog": 500, "drive_paths": {}}),
             ["docs_hygiene CHANGELOG 字节下限降低：1000 → 500"])
    check_at("台账：盘符路径上限抬高（含载荷新增的键）被点名",
             _regress_docs({"changelog": 1000, "drive_paths": {"docs/A.md": 2}},
                           {"changelog": 1000,
                            "drive_paths": {"docs/A.md": 9, "docs/B.md": 1}}),
             ["docs_hygiene 盘符路径上限抬高：docs/A.md 2 → 9",
              "docs_hygiene 盘符路径上限抬高：docs/B.md 0 → 1"])

    # 载荷台账面（端到端）：审副本时判定者的 scripts/ 整份盖进副本 ⇒ 载荷自己的台账在审的
    # 那一步根本不存在，门读的是判定者的台账；这里按 git 对象单独比，更松就拒绝落地。
    ws17, remote17 = tmp / "ws17", tmp / "remote17.git"
    mk_repo(ws17)
    with_remote(ws17, remote17)
    caps17 = '{"limit": 800, "caps": [{"file": "a.rs", "lines": 100}]}\n'
    counts17 = '{"crate/x": 10}\n'
    docs17 = '{"changelog": 1000, "drive_paths": {"docs/A.md": 2}}\n'
    (ws17 / "scripts").mkdir()
    (ws17 / "scripts" / "module_budget_baseline.json").write_text(caps17, encoding="utf-8")
    (ws17 / "scripts" / "test_surface_baseline.json").write_text(counts17, encoding="utf-8")
    (ws17 / "scripts" / "docs_hygiene_baseline.json").write_text(docs17, encoding="utf-8")
    sh(ws17, "add", "scripts")
    sh(ws17, "commit", "-q", "-m", "三本台账")
    sh(ws17, "push", "-q", "origin", "main")
    old17 = git(ws17, "rev-parse", "HEAD")[1].strip()
    clone17 = tmp / "clone17"
    sh(tmp, "clone", "-q", str(remote17), str(clone17))
    sh(clone17, "checkout", "-q", "-B", "main", "origin/main")
    sh(clone17, "config", "user.email", "t@t")
    sh(clone17, "config", "user.name", "t")

    def push17(caps: str | None, counts: str | None, docs: str | None, message: str) -> None:
        """把三本台账一次写成给定内容并推上去（None = 删掉），其余文件保持更新前的样子。"""
        for rel, text in (("scripts/module_budget_baseline.json", caps),
                          ("scripts/test_surface_baseline.json", counts),
                          ("scripts/docs_hygiene_baseline.json", docs)):
            if text is None:
                sh(clone17, "rm", "-q", "-f", rel)
            else:
                (clone17 / rel).write_text(text, encoding="utf-8")
                sh(clone17, "add", rel)
        sh(clone17, "commit", "-q", "-m", message)
        sh(clone17, "push", "-q", "origin", "main")

    push17(caps17.replace('"lines": 100', '"lines": 500'), counts17, docs17, "抬高行数上限")
    rc, out = run_main(["--check", "--repo-root", str(ws17)])
    check_at("check：台账倒退只报告不判红（读数不是门）",
             (rc, "module_budget 行数上限抬高：a.rs 100 → 500" in out,
              "--apply 会拒绝落地" in out), (0, True, True))
    rc, out = run_main(["--apply", "--repo-root", str(ws17)])
    check_at("apply：载荷台账更松 ⇒ 拒绝落地、HEAD 一动不动",
             (rc, "拒绝落地" in out, "未落地" in out,
              git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, True, old17))

    push17(caps17, counts17.replace('"crate/x": 10', '"crate/x": 5'), docs17, "计数改小")
    rc, out = run_main(["--apply", "--repo-root", str(ws17)])
    check_at("apply：测试计数改小 ⇒ 点名并拒绝落地",
             (rc, "test_surface 测试计数改小：crate/x 10 → 5" in out,
              git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

    push17(caps17, counts17, docs17.replace('"changelog": 1000', '"changelog": 500'),
           "字节下限降低")
    rc, out = run_main(["--apply", "--repo-root", str(ws17)])
    check_at("apply：CHANGELOG 字节下限降低 ⇒ 点名并拒绝落地",
             (rc, "docs_hygiene CHANGELOG 字节下限降低：1000 → 500" in out,
              git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

    push17(caps17, counts17, docs17.replace('"docs/A.md": 2', '"docs/A.md": 9'),
           "盘符路径上限抬高")
    rc, out = run_main(["--apply", "--repo-root", str(ws17)])
    check_at("apply：盘符路径上限抬高 ⇒ 点名并拒绝落地",
             (rc, "docs_hygiene 盘符路径上限抬高：docs/A.md 2 → 9" in out,
              git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

    push17(caps17, counts17, None, "删掉文档台账")
    rc, out = run_main(["--apply", "--repo-root", str(ws17)])
    check_at("apply：载荷把台账删了 ⇒ 棘轮没了，拒绝落地",
             (rc, "载荷把这本台账删了" in out,
              git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

    push17(caps17, "{不是 JSON\n", docs17, "台账写坏")
    rc, out = run_main(["--apply", "--repo-root", str(ws17)])
    check_at("apply：台账 JSON 读不懂 ⇒ fail-closed 拒绝落地",
             (rc, "JSON 读不懂" in out,
              git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

    push17('{"caps": "oops"}\n', counts17, docs17, "形状写坏")
    rc, out = run_main(["--apply", "--repo-root", str(ws17)])
    check_at("apply：台账形状读不懂 ⇒ 按最坏处理拒绝落地",
             (rc, "module_budget 台账形状读不懂" in out,
              git(ws17, "rev-parse", "HEAD")[1].strip()), (1, True, old17))

    push17(caps17.replace('"lines": 100', '"lines": 50'),
           counts17.replace('"crate/x": 10', '"crate/x": 12'),
           docs17.replace('"changelog": 1000', '"changelog": 1200')
                 .replace('"docs/A.md": 2', '"docs/A.md": 1'),
           "三本都收紧")
    rc, out = run_main(["--apply", "--repo-root", str(ws17)])
    check_at("apply：三本台账都收紧（净变化更严）⇒ 照常落地",
             (rc, "没有比更新前更松" in out,
              git(ws17, "rev-parse", "HEAD")[1].strip() != old17), (0, True, True))

    # 载荷编译门（--allow-payload-build）：默认关；开了才在隔离副本里跑 cargo check。
    # 它会执行载荷的 build.rs —— 这正是默认关的理由，所以旗标必须显式给。
    # 夹具的坏代码都得**能被 rustfmt 解析**（类型错，不是语法错）：否则 fmt 门先红，
    # 编译门根本轮不到，测的就不是编译门了。
    ws19, remote19 = tmp / "ws19", tmp / "remote19.git"
    mk_repo(ws19)
    with_remote(ws19, remote19)
    (ws19 / "Cargo.toml").write_text(
        chr(10).join(["[package]", 'name = "fu19"', 'version = "0.1.0"',
                      'edition = "2021"', ""]), encoding="utf-8")
    (ws19 / "src").mkdir()
    (ws19 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
    sh(ws19, "add", "Cargo.toml", "src/lib.rs")
    sh(ws19, "commit", "-q", "-m", "rust19")
    lock19 = subprocess.run(["cargo", "generate-lockfile"], cwd=ws19,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    check_at("编译门夹具的锁生成成功（零依赖，不需要网络）", lock19.returncode, 0)
    sh(ws19, "add", "Cargo.lock")
    sh(ws19, "commit", "-q", "-m", "lock19")
    sh(ws19, "push", "-q", "origin", "main")
    old19 = git(ws19, "rev-parse", "HEAD")[1].strip()
    clone19 = tmp / "clone19"
    sh(tmp, "clone", "-q", str(remote19), str(clone19))
    sh(clone19, "checkout", "-q", "-B", "main", "origin/main")
    sh(clone19, "config", "user.email", "t@t")
    sh(clone19, "config", "user.name", "t")

    def push19(edit, message: str) -> None:
        """载荷侧改文件 → 提交 → 推上去；推完让被更新的检出自己 fetch 一次（--offline 才看得见）。"""
        edit(clone19)
        sh(clone19, "add", "-A")
        sh(clone19, "commit", "-q", "-m", message)
        sh(clone19, "push", "-q", "origin", "main")
        sh(ws19, "fetch", "-q", "origin")

    def lib19(text: str):
        return lambda c: (c / "src" / "lib.rs").write_text(text, encoding="utf-8")

    push19(lib19("pub fn f() {\n    let x: u32 = \"s\";\n}\n"),
           "载荷编不过（类型错，rustfmt 认得）")
    rc, out = run_main(["--apply", "--offline", "--repo-root", str(ws19)])
    check_at("不带旗标 ⇒ 没有编译门，编不过的载荷照落（默认关）",
             (rc, "载荷编译" in out, git(ws19, "rev-parse", "HEAD")[1].strip() != old19),
             (0, False, True))
    sh(ws19, "reset", "-q", "--hard", old19)
    rc, out = run_main(["--apply", "--offline", "--allow-payload-build",
                        "--repo-root", str(ws19)])
    check_at("带旗标 ⇒ 编译门红：不落地、HEAD 一动不动",
             (rc, "门 载荷编译: 红" in out,
              git(ws19, "rev-parse", "HEAD")[1].strip()), (1, True, old19))
    st19 = git(ws19, "status", "--porcelain")[1]
    rc, out = run_main(["--check", "--offline", "--allow-payload-build",
                        "--repo-root", str(ws19)])
    check_at("--check 带旗标 ⇒ 编译门红判红，且零写入",
             (rc, "门 载荷编译: 红" in out, git(ws19, "status", "--porcelain")[1]),
             (1, True, st19))
    push19(lib19("pub fn f() {}\n"), "修好")
    rc, out = run_main(["--apply", "--offline", "--allow-payload-build",
                        "--repo-root", str(ws19)])
    check_at("载荷能编译 ⇒ 编译门绿并落地",
             (rc, "门 载荷编译: 绿" in out,
              git(ws19, "rev-parse", "HEAD")[1].strip() != old19), (0, True, True))

    def cfg19(c: pathlib.Path) -> None:
        (c / ".cargo").mkdir(exist_ok=True)
        (c / ".cargo" / "config.toml").write_text(
            '[build]\nrustc-wrapper = "no-such-wrapper-19"\n', encoding="utf-8")

    push19(cfg19, "载荷带会绊倒编译的 cargo 配置")
    rc, out = run_main(["--check", "--offline", "--allow-payload-build",
                        "--repo-root", str(ws19)])
    check_at("编译门先摘掉载荷 cargo 配置 ⇒ 照样绿（配置面由落地前那一步单独判）",
             (rc, "门 载荷编译: 绿" in out, "副本隔离" in out), (0, True, True))

    def tests19(c: pathlib.Path) -> None:
        (c / ".cargo" / "config.toml").unlink()
        (c / "tests").mkdir(exist_ok=True)
        (c / "tests" / "t.rs").write_text(
            "#[test]\nfn t() {\n    let x: u32 = \"s\";\n}\n", encoding="utf-8")

    push19(tests19, "只有测试目标编不过")
    head19 = git(ws19, "rev-parse", "HEAD")[1].strip()
    rc, out = run_main(["--apply", "--offline", "--allow-payload-build",
                        "--repo-root", str(ws19)])
    check_at("只有测试目标编不过 ⇒ --all-targets 让编译门红",
             (rc, "门 载荷编译: 红" in out,
              git(ws19, "rev-parse", "HEAD")[1].strip()), (1, True, head19))
    anc19 = tmp / "anc19" / "sub"
    anc19.mkdir(parents=True)
    (tmp / "anc19" / ".cargo").mkdir()
    (tmp / "anc19" / ".cargo" / "config.toml").write_text("[build]\n", encoding="utf-8")
    check_at("副本祖先目录的 cargo 配置被点名（本机环境，不是载荷）",
             (tmp / "anc19" / ".cargo" / "config.toml").as_posix()
             in [pathlib.Path(p).as_posix() for p in ancestor_cargo_configs(anc19)], True)
    check_at("编译门 target 默认落在副本自己的暂存目录里（不与本机别的构建抢锁）",
             build_target_dir(tmp / "stage19" / "quarantine"),
             (tmp / "stage19" / "target", False))
    saved_shared = os.environ.get("TRIT_BUILD_TARGET_DIR")
    try:
        os.environ["TRIT_BUILD_TARGET_DIR"] = str(tmp / "shared19")
        check_at("TRIT_BUILD_TARGET_DIR ⇒ 改用指定的共享目录（回执明说可能等锁）",
                 build_target_dir(tmp / "stage19" / "quarantine"),
                 (tmp / "shared19", True))
    finally:
        if saved_shared is None:
            os.environ.pop("TRIT_BUILD_TARGET_DIR", None)
        else:
            os.environ["TRIT_BUILD_TARGET_DIR"] = saved_shared
    slow19 = tmp / "slow19"
    (slow19 / "src").mkdir(parents=True)
    (slow19 / "Cargo.toml").write_text(
        chr(10).join(["[package]", 'name = "slow19"', 'version = "0.1.0"',
                      'edition = "2021"', ""]), encoding="utf-8")
    (slow19 / "src" / "lib.rs").write_text("pub fn f() {}\n", encoding="utf-8")
    saved_timeout = BUILD_TIMEOUT_SECS
    try:
        api["set_override"]("BUILD_TIMEOUT_SECS", 0.01)
        rc_timeout, note_timeout = build_check(slow19, [], offline=True)
    finally:
        api["set_override"]("BUILD_TIMEOUT_SECS", saved_timeout)
    check_at("编译门超时 ⇒ 按红处理并点名（没结论 ≠ 绿），进程树一起收掉",
             (rc_timeout, "超时" in note_timeout), (1, True))

    # 追加型台账面：mutants 清单（按 name）与检查登记（按 id）。条目被删而它覆盖的代码还在
    # 载荷里 ⇒ 拦；连代码一起没了 ⇒ 合法删除，只报数；形状读不懂 ⇒ 只报数**不拦**
    # （拦了判定者永远学不到新形状，脏树不能改判定者、改了又变成「本地领先」）。
    ws20, remote20 = tmp / "ws20", tmp / "remote20.git"
    mk_repo(ws20)
    with_remote(ws20, remote20)
    (ws20 / "src").mkdir()
    (ws20 / "src" / "a.rs").write_text("fn a() {}\n", encoding="utf-8")
    (ws20 / "src" / "b.rs").write_text("fn b() {}\n", encoding="utf-8")
    (ws20 / "scripts" / "mutants").mkdir(parents=True)
    mutants20 = ('[{"name": "m1", "file": "src/a.rs"},'
                 ' {"name": "m2", "file": "src/b.rs"},'
                 ' {"name": "m3"}]\n')
    (ws20 / "scripts" / "mutants" / "x.json").write_text(mutants20, encoding="utf-8")
    (ws20 / ".agent" / "checks").mkdir(parents=True)
    registry20 = ('{"version": 1, "checks": ['
                  '{"id": "C001", "scope": ["src/a.rs"]},'
                  '{"id": "C002", "scope": ["src/gone/*.rs"]}]}\n')
    # 后面几个场景只动 C002 / 只动 mutants：C001 必须留着，否则它自己就成了「被删而代码还在」。
    registry20_keep = '{"version": 1, "checks": [{"id": "C001", "scope": ["src/a.rs"]}]}\n'
    (ws20 / ".agent" / "checks" / "registry.json").write_text(registry20, encoding="utf-8")
    sh(ws20, "add", "-A")
    sh(ws20, "commit", "-q", "-m", "追加型清单")
    sh(ws20, "push", "-q", "origin", "main")
    clone20 = tmp / "clone20"
    sh(tmp, "clone", "-q", str(remote20), str(clone20))
    sh(clone20, "checkout", "-q", "-B", "main", "origin/main")
    sh(clone20, "config", "user.email", "t@t")
    sh(clone20, "config", "user.name", "t")

    def push20(mutants_text: str | None, registry_text: str | None, message: str,
               drop: tuple[str, ...] = ()) -> None:
        """把两份清单写成给定内容（None = 删掉）并推上去，可再删几个被覆盖的文件。"""
        for rel, text in (("scripts/mutants/x.json", mutants_text),
                          (".agent/checks/registry.json", registry_text)):
            if text is None:
                sh(clone20, "rm", "-q", "-f", rel)
            else:
                (clone20 / rel).write_text(text, encoding="utf-8")
                sh(clone20, "add", rel)
        for rel in drop:
            sh(clone20, "rm", "-q", "-f", rel)
        sh(clone20, "commit", "-q", "-m", message)
        sh(clone20, "push", "-q", "origin", "main")

    push20('[{"name": "m2", "file": "src/b.rs"}, {"name": "m3"}]\n', registry20, "删掉 m1")
    head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
    rc, out = run_main(["--check", "--repo-root", str(ws20)])
    check_at("check：追加型清单被删条目只报告不判红（读数不是门）",
             (rc, "条目被删而它覆盖的代码还在载荷里：m1" in out,
              "--apply 会拒绝落地" in out), (0, True, True))
    rc, out = run_main(["--apply", "--repo-root", str(ws20)])
    check_at("apply：删掉还覆盖现存代码的条目 ⇒ 拒绝落地、HEAD 一动不动",
             (rc, "拒绝落地" in out, "未落地" in out,
              git(ws20, "rev-parse", "HEAD")[1].strip()), (1, True, True, head20))
    rc, out = run_main(["--apply", "--allow-ledger-drop", "--repo-root", str(ws20)])
    check_at("--allow-ledger-drop ⇒ 放行并落地（回执照样点名）",
             (rc, "放行" in out, git(ws20, "rev-parse", "HEAD")[1].strip() != head20),
             (0, True, True))

    head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
    push20('[{"name": "m2", "file": "src/b.rs"}]\n', registry20, "删掉 m3")
    rc, out = run_main(["--apply", "--repo-root", str(ws20)])
    check_at("apply：删掉判不出覆盖面的条目 ⇒ 按最坏处理拒绝落地",
             (rc, "判不出它还覆盖不覆盖现存代码：m3" in out,
              git(ws20, "rev-parse", "HEAD")[1].strip()), (1, True, head20))

    head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
    push20('[{"name": "m3"}]\n', registry20, "m2 连同 src/b.rs 一起删",
           drop=("src/b.rs",))
    rc, out = run_main(["--apply", "--repo-root", str(ws20)])
    check_at("apply：条目连同它覆盖的文件一起没了 ⇒ 合法删除，只报数并落地",
             (rc, "合法删除" in out, "没有覆盖面被悄悄删掉" in out,
              git(ws20, "rev-parse", "HEAD")[1].strip() != head20), (0, True, True, True))

    head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
    push20('[{"name": "m3"}]\n',
           '{"version": 1, "checks": [{"id": "C002", "scope": ["src/gone/*.rs"]}]}\n',
           "删掉 C001")
    rc, out = run_main(["--apply", "--repo-root", str(ws20)])
    check_at("apply：检查登记被删而它 scope 里的文件还在 ⇒ 拒绝落地",
             (rc, "条目被删而它覆盖的代码还在载荷里：C001" in out,
              git(ws20, "rev-parse", "HEAD")[1].strip()), (1, True, head20))

    head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
    push20('[{"name": "m3"}]\n', registry20_keep, "删掉 C002")
    rc, out = run_main(["--apply", "--repo-root", str(ws20)])
    check_at("apply：登记的 scope 在载荷里已经没有文件 ⇒ 合法删除并落地",
             (rc, "合法删除" in out, git(ws20, "rev-parse", "HEAD")[1].strip() != head20),
             (0, True, True))

    head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
    push20('{"oops": 1}\n', registry20_keep, "清单形状改了")
    rc, out = run_main(["--apply", "--repo-root", str(ws20)])
    check_at("apply：清单形状读不懂 ⇒ 只报数不拦（拦了就把更新路径锁死）",
             (rc, "载荷把清单形状改了" in out,
              git(ws20, "rev-parse", "HEAD")[1].strip() != head20), (0, True, True))

    head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
    push20('[{"name": "m3"}, {"name": "m4", "file": "src/a.rs"}]\n',
           registry20_keep, "追加一条 m4")
    rc, out = run_main(["--apply", "--repo-root", str(ws20)])
    check_at("apply：追加条目不算倒退 ⇒ 照常落地",
             (rc, git(ws20, "rev-parse", "HEAD")[1].strip() != head20), (0, True))

    head20 = git(ws20, "rev-parse", "HEAD")[1].strip()
    push20(None, registry20_keep, "整份 mutants 清单删了")
    rc, out = run_main(["--apply", "--repo-root", str(ws20)])
    check_at("apply：整份清单被删而它覆盖的代码还在 ⇒ 逐条点名并拒绝落地",
             (rc, "条目被删而它覆盖的代码还在载荷里：m4" in out,
              git(ws20, "rev-parse", "HEAD")[1].strip()), (1, True, head20))
