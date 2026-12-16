### Added（`mutation_check --gate-scope`：门禁自己也要有人证）

- 洞：`--files` 只逼 `crates/<pkg>/src/**` 登记变异，`scripts/*.py` 从来不在这个口径里。于是一道门（自己就是判决者）可以一条变异都没有就合进来 —— `doc_gate.py` 这种决定 476 条文档规矩红绿的脚本，它有没有被证伪过，全靠改它的人自觉。
- 改：新增 `--gate-scope` 审计。「门」的定义不靠人维护名单，而是**被谁点名**：`.github/workflows/*.yml` 或 `AGENTS.md` 里出现 `scripts/<x>.py` 且文件在树上，它就是门 —— 能被 CI 跑起来、能决定红绿的，就是在替人做判决。
- 每道门必须有自己的变异条目（`pkg` 指到该脚本）；欠的账冻结在 `scripts/mutant_scope_baseline.txt`，**只许减少**：清单外的门没条目判红（`gate-no-mutants`），清单里的门补齐了还留着也判红（`gate-baseline-stale`）—— 于是「加一行欠账」本身就是红的。
- 清单缺失判红（删清单不等于都补齐了）；清单行必须写 `scripts/<门禁>.py` 且文件在树上（`gate-baseline-bad-line`）；workflow 里点错名字不算门（`ghost.py` 不存在 ⇒ 不算有一道门）。
- 现状：58 道门，47 道已有变异条目，11 道冻结（`agent_quality_gate` / `ai_vendor_scan` / `cert_manifest_gate` / `lean_align` / `mcp_smoke` / `output_write_gate` / `privacy_scan` / `readme_crates` / `verify` / `wsp_lean_align` / `wsp_trace_align`）。这 11 道是实的欠账，不是豁免；补齐一条删一行。
- CI：`mutation gate (self-test)` 作业里加一步 `python3 scripts/mutation_check.py --gate-scope`（必需检查名不变）。
- 反证：self-test 207 → **217** 条；本包变异 58 → **62** 条，4/4 断言层 caught。第一轮的「文件存在性不查」是 **SURVIVED**，因为夹具里没写「workflow 点名了但文件不在」这一例 —— 补上 `ghost.py` 才抓住。
- 顺带记一个 Windows 抖动：`超时要把孙进程一起端掉` 这条在负载高时会偶发 FAIL（同分钟重跑即过），与本次改动无关。
