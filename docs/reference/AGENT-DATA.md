# 智能体数据 × 语言增强：可复算的高质量数据门（2026-11-23）

> 计划与判据，不是结果。定位与 `DATA-CLEANING-PLAN.md` 一致：**用可解释、可复算的规则与三值/三支决策做数据质量，不把唯一的裁判权交给另一个模型**。
> 论文只取能落成判据的部分；引用见 §1。

## 0. 结论（先给判断）

现有开源做法已经证明三件事：

1. **合成/轨迹数据的价值在“生成流程 + 过滤”，不在堆量**。AgentInstruct 用 agentic flows 生成 25M pairs，并明确说合成数据质量与多样性参差、需要大量人工策展；SWE-Gym 的关键是“可执行环境 + 单测 + 轨迹”，不是纯文本模仿。
2. **过程信号比只看最终答案更强**。PRM800K 证明 step-level 监督显著优于 outcome-only；Agent-as-a-Judge 把中间过程纳入评价，和人工基线一样可靠；Agent Q 进一步说明**失败轨迹也能用于学习**（MCTS + DPO），所以“拒绝”不应等于“丢弃”。
3. **模型过滤有效但会过量删除**。DCLM 的模型过滤把 7B/2.6T token 推到 64% MMLU；FineWeb-Edu 用教育性分类器拿到 1.3T token；Nemotron-CC 指出激进过滤会删掉约 90% 数据，改用**分类器集成 + 合成重写 + 少用启发式**，在长 token horizon 上更好。

因此本仓的主线不是“再训一个 judge 给每条数据打分”，而是：

- **硬门可复算**：可执行性、验证通过、证据哈希、预算、循环、去重——全部确定性规则；
- **软门显式不确定**：过程完整性、恢复、语言质量——用三值/三支决策，**不确定就 defer，不硬删**；
- **负样本入册**：reject 的轨迹带原因码保留，服务 DPO/偏好数据；
- **语言增强走重写闭环**：低质但信息量高的样本重写后再过同一门，原始与重写都保留 provenance；
- **数据卡可复现**：清单指纹、来源、许可证、原因分布、去污染结果。

## 1. 论文依据与“采用/不采用”

| 论文 | 关键结论 | 本仓怎么用 |
|---|---|---|
| AgentInstruct (arXiv:2407.03502) | agentic flows 生成 prompts+responses；25M pairs；质量/多样性需策展 | 生成与门控分离；门控输出 accept/reject/defer 与原因分布 |
| Agent-as-a-Judge (arXiv:2410.10934) | 过程级评价远好于 LLM-as-a-Judge；DevAI 55 任务/365 需求 | 每条轨迹记录 step 级证据与过程分；judge 只做对拍，不做唯一裁判 |
| SWE-Gym (arXiv:2412.21139) | 可执行环境 + 单测 + 真实轨迹；resolve rate +19% | 硬门要求 verifier 与 evidence；拒绝“无法执行/无法验证”的轨迹 |
| Agent Q (arXiv:2408.07199) | MCTS + 自 critique + 失败轨迹 DPO；booking 18.6%→81.7% | reject/defer 的轨迹进负样本池，不丢 |
| PRM800K (arXiv:2305.20050) | step-level 监督优于 outcome-only | 软门记录每步 observation/thought/错误恢复 |
| DCLM (arXiv:2406.11794) | 模型过滤是关键；7B/2.6T → 64% MMLU | 分类器可做 M1 软门，但不替代硬门 |
| FineWeb / FineWeb-Edu (arXiv:2406.17557) | 15T token；教育性过滤 1.3T，MMLU/ARC 显著提升 | 语言门的教育性分数作为软门特征，保留原分数与阈值 |
| Nemotron-CC (arXiv:2412.02595) | 激进过滤删 90%；分类器集成 + 合成重写更优 | 三支决策 + 重写闭环；defer 不做硬删除 |
| Tulu 3 (arXiv:2411.15124) | SFT/DPO/RLVR；开放数据配方；去污染 | 数据卡、去污染、可验证奖励；发布配方而不是只发数字 |

不采用：把某个 LLM judge 的分数当唯一标签；用 benchmark 题目参与训练；没有任何 provenance 的“清洗后数据”。

## 2. 统一数据 schema（JSONL，一行一条轨迹）

```json
{
  "schema": 1,
  "task_id": "swe-...",
  "source": "swe-gym",
  "license": "MIT",
  "model": "producer-model@version",
  "harness": "agent-harness@git-sha",
  "steps": [
    {
      "i": 0,
      "role": "assistant",
      "thought": "...",
      "action": {"tool": "bash", "args": {"cmd": "pytest -q"}},
      "observation": "...",
      "error": false
    }
  ],
  "outcome": {
    "verifier": "pytest",
    "passed": true,
    "evidence": ["sha256:..."],
    "final": "..."
  },
  "cost": {"tokens_in": 1200, "tokens_out": 300, "tool_calls": 6, "ms": 4200},
  "labels": ["code", "tool-use"]
}
```

约束：

- `task_id`、`model`、`steps` 必填；`steps[*].action.args` 必须是对象（无参数写 `{}`）。
- `outcome.verifier` 不得为空；`passed` 是布尔；`evidence` 每项是 `sha256:<64 hex>`。
- `source`/`license`/`harness` 缺失时数据可读，但数据卡会把它标成 `provenance_incomplete`（defer，不 reject）。

## 3. 质量门（M0）

### 3.1 硬门（任一失败 → reject，原因可复算）

| 代码 | 判据 |
|---|---|
| `schema` | task_id / model 非空；steps 非空；每步 role 非空 |
| `action_args` | 有 tool 的步必须有 args（对象），tool 名非空 |
| `budget` | steps ≤ 64；tokens_in+tokens_out ≤ 200000；tool_calls ≤ 128 |
| `loop` | 连续 3 步 `(tool, args)` 完全相同 |
| `verified` | 要求验证时：`verifier != "none"` 且 `passed == true` |
| `evidence` | 要求验证时：evidence 非空，且每项匹配 `sha256:[0-9a-f]{64}` |
| `dedup` | 规范化内容指纹与已见集合重复 |

### 3.2 软门（硬门通过后，任一失败 → defer）

| 代码 | 判据 |
|---|---|
| `recovery` | 出现 `error=true` 后，后续没有成功步 |
| `observation` | 工具步缺 observation |
| `thought` | 思考非空率 < 0.5 |
| `length` | 步数 < 2（单步解复杂任务）或 > 32（长尾空转） |
| `language` | 非空白字符比 < 0.6，或 4-gram 重复率 > 0.4，或控制字符比 > 0.01 |
| `unverified_soft` | 未强制验证且 `verifier == "none"` |

三支决策：hard fail → `reject`；否则 soft fail → `defer`；否则 `accept`。reject/defer 都保留轨迹与原因码（负样本池）。

### 3.3 输出

- `gate.report.json`：决策计数、每类原因计数、输入指纹（文件 SHA-256 + 内容级指纹）。
- `accepted.jsonl` / `rejected.jsonl` / `deferred.jsonl`：带 `gate` 字段的原记录。
- `dataset.manifest.json`：`schema/kind/created_unix/commit/input{path,sha256,records}/decisions/reasons/manifest{files,bytes,hash}`。

## 4. 语言增强（M1，重写闭环）

1. 语言门给样本分层：`accept`（直接入池）、`defer`（重写/再采样）、`reject`（只入负样本）。
2. 对 `defer` 中“信息量高但表达差”的样本做重写（WRAP/PRewrite/Magpie 式），**重写版本必须再过同一门**。
3. 保真检查用可复算规则：关键实体、数字、代码块、URL、引用编号必须保留（抽取式比对）；不通过则拒绝重写版本。
4. 原始与重写都保留 `provenance`，数据卡记录重写模型与提示词版本；训练配比按技能标签分层（DoReMi/RegMix 的小规模消融）。

## 5. 验收（机器可判）

- 单测：每条硬门/软门至少一正一反；三支决策覆盖 accept/reject/defer；指纹稳定（同内容不同顺序不影响文件集哈希，序列化顺序固定）。
- 对拍：500 条人工标注样本上，硬门与人工一致率 100%（硬门是定义）；软门与 LLM judge 的 Cohen's κ ≥ 0.6（低于则调阈值，不宣称有效）。
- 训练消融：固定 token/步数预算，raw vs gated vs gated+rewrite；下游 agent 任务与语言基准同时报告，**不许只报提升项**。
- 数据卡：`dataset.manifest.json` 可重建；来源/许可证/去污染（benchmark 题目与答案）逐项列出。

## 6. 实施顺序

- **M0（本轮）**：`crates/trit-data`：schema + 硬门 + 软门 + 三支决策 + 清单；CLI `gate`；单测。
- **M1**：语言门特征（教育性/信息密度/语言纯净度）+ 重写闭环 + 标注包导出（`label`）与 judge 对拍（`compare`）。
- **M2**：配比与消融、去污染、数据卡发布；与 `trit-orch` 轨迹（TraceEvent/CAS）对接，直接吃真实运行轨迹。

## 7. 边界与风险

- 不训练“唯一裁判”模型；模型分数只能进软门，且必须记录模型版本与阈值。
- 不把 benchmark 题目/答案混入训练；去污染是硬门的一部分。
- 许可证不明或来源不可追溯的数据只能 `defer`，不能 `accept`。
- 长尾/失败轨迹不丢：reject 是训练信号（Agent Q），不是垃圾。

## 8. 实现进度（2026-11-23）

- **M0 已落地**：`crates/trit-data` 的 schema、7 条硬门、6 条软门、三支决策、数据清单；
  CLI `trit-data gate`。
- **M1 库 + 对拍（复算：`cargo test -p trit-data --lib`）**：
  - `language.rs`：可复算文本特征与 `Good / Uncertain / Bad` 三值分类；
  - `rewrite.rs`：数字/URL/代码/引用锚点提取、保真检查（缺失 + 长度比）、重写后送回同一门；
  - `compare.rs`：多类 Cohen's κ；CLI `trit-data compare --a --b`。
- **M1 已接（gate 三支映射，复算：`cargo test -p trit-data --lib`）**：
  - `lang_policy.rs`：`LangPolicy { Off, Defer, Strict }`，默认 `Defer`（历史行为：Bad→defer、Uncertain 放过）；
    `Strict` 下 Bad→硬门 reject（原因码 `language_bad`）、Uncertain→软门 defer（`language_uncertain`）；
    `Off` 只保留语言 allow/deny 列表，不做质量分层。语言分类在硬门判空之前算，短文本也走同一口径。
  - CLI：`trit-data gate --lang-quality off|defer|strict` 或 `--no-lang-quality`。
  - 读数（3 条 demo 记录，真实二进制）：默认 → accept 2 / defer 1（`language`）；
    `strict` → accept 0 / reject 1（`language_bad`）/ defer 2（`language_uncertain`）；`off` → accept 3。
- **`rewrite --cmd` 已实现（复算：`trit-data rewrite ...`）**：
  - `trit-data rewrite --jsonl <deferred.jsonl> --cmd "<外部重写器>" [--timeout 30] [--out <dir>] [gate 参数…]`：
    stdin 传文本、stdout 收结果，三线程并行 + 截止时间轮询；超时 kill（`timeout: 超过 Ns`）、
    非 0 退出（`exit: <code> <stderr>`；stderr 本身解不动 UTF-8 时写作 `<非 UTF-8 stderr N 字节> <替换片段>`，
    字节数不丢，不再只剩一个退出码）、输出不是 UTF-8（`not-utf8: stdout 有 N 字节，但只有前 M 字节是
    UTF-8`）、空输出（`empty:`）一律 fail-closed 保留原文入 `rewrite.failed.jsonl`。
    Windows 下 PowerShell 5.1 的 `[Console]::In` / `Write-Output` 会经控制台码页转码，中文语料出来就不是
    UTF-8 —— 重写器要显式按 UTF-8 读写裸流（`[Console]::OpenStandardOutput()` + `UTF8Encoding`）。
  - 保真口径：短文本（<100 字）用绝对上下限 `b >= a*0.5 && b <= a*4+40`，长文本仍用 0.5..=2.0 比例；
    缺锚点或长度不过 → `reason=fidelity`（`length_ratio_ok=false`）。
  - 产物：`rewritten.accepted/deferred/rejected.jsonl` + `rewrite.failed.jsonl` + `rewrite.report.json`
    （输入 sha256、命令 argv、超时、`lang_policy`、counts、reasons、manifest 内容级指纹）。
  - 读数（输入为上面默认策略的 `deferred.jsonl`，1 条 Bad 轨迹）：keep → rewritten 1 / accepted 1（`rewrite.ok=true`、
    `orig_sha256` 留存）；`-Mode drop` → fidelity_failed 1（`length_ratio_ok=false`）；`-Mode sleep` + `--timeout 1`
    → failed 1（`reason=timeout`、`detail=timeout: 超过 1s`）。
  - 聚合读数（`rewrite.report.json.metrics`，stdout 同步打印）：`fidelity{attempted,passed,rate}`、
    `gate_decisions{accept,defer,reject,accept_share,defer_share}`、`length_ratio{p10,p50,p90,samples}`、
    `failure_reasons[{reason,count}]`；只有 counts 看不出“重写值不值得”的问题由此关闭。
    3 条 demo：keep → 保真通过率 100%、长度 p50=1.0000；`drop` → 0%、`failure_reasons` 为 `fidelity=3`。
  - 超时终止**进程树**：Unix 先 `process_group(0)`，再用 `sh -c "kill -9 -<pid>"` 按进程组终止
    （纯 safe，不用 FFI）；Windows 用 `taskkill /PID <pid> /T /F`，失败才退回 `Child::kill`。
    回归 `cargo test -p trit-data --test rewrite_kill`（Windows）：
    孙进程 `Start-Sleep 20` 在 `--timeout 2` 后消失。
- **轨迹级一条命令（复算：`cargo test -p trit-data --test pipeline_trajectories`）**：
  - `pipeline --trajectories <轨迹.jsonl|目录> [--cmd <重写器>] [--rewrite-timeout 30]
    [--mix-total N] [--mix-weights code=0.7,writing=0.3] [--out <dir>] [gate 参数…]`：
    目录输入会递归收集 `*.jsonl`；先跑 gate 三支，再把 `deferred` 送可选 rewrite，最后对
    `gate.accepted + rewritten.accepted` 按标签配额混样。
  - 产物：`accepted/deferred/rejected.jsonl`、`rewritten.{accepted,deferred,rejected}.jsonl`
    （启用 rewrite 时）、`rewrite.failed.jsonl`、`mix.json`、`mixed.jsonl`、
    `trajectory.pipeline.report.json`（输入指纹、gate 原因/比率、rewrite fidelity/长度分位、
    mix 配额）与 `manifest.json`；`mixed.jsonl` 按输入顺序取，不是重新排序。
  - 读数（`testdata/trajectories.jsonl` 4 条 + Windows PowerShell 前缀重写器）：gate
    accept 2 / defer 1 / reject 1；rewrite 1 条 deferred → accept 1、保真通过率 100%；
    `--mix-total 2` → 可用 3 / 选中 2，配额 `code 2→1`、`writing 1→1`；manifest 9 个数据文件。
  - CI：`data-pipeline.yml` 在仓库级管线后跑同一条命令（`--cmd "sed s/^/first/" --mix-total 2`），
    摘要同时贴 `trajectory.pipeline.report.json`。模块拆分后
    `cargo test -p trit-data --test pipeline_trajectories` **2 passed**。
- **κ 标注包（复算：`trit-data label ...`）**：
  - `label --jsonl <records.jsonl|目录> --sample 500 [--seed 0x…] [--out <dir>]`：每行先过默认门，
    按 `decision:主原因` 分层，比例配额 + 最大余数（每层不超过可用数），层内按 `seed ^ FNV(层名)` 洗牌取前 k；
    输出 `label.csv`（表头 `id,task_id,model_decision,reasons,human_decision,human_note,text`，人工三列留空）
    + `label.report.json`（输入 sha256、seed、抽样规则、strata、counts）。
  - `label --apply <label.csv> --out <dir>`：`human_decision` 只接受 `accept|defer|reject`，空值不默认
    （计入 `skipped_empty` 后整体报错）；写 `model.jsonl` / `human.jsonl`（顺序一致）与
    `label.apply.json{rows,skipped_empty,n,agreement,mismatches}`，并打印 `compare` 的下一步命令。
  - 读数（3 条 demo，`--sample 2`）：抽 2 条（2 层），`accept` 可用 2 / 抽 1、`defer:language` 可用 1 / 抽 1；
    手填 2 行（一致 1 / 不一致 1）→ `label.apply.json agreement=0.5`；接 `compare` 得
    `n=2, observed=0.5000, κ=0.0000`。样本只验证 CSV→JSONL→κ 链路，**不构成 κ 验收读数**。
- **CI 门（每次 PR）**：`ci.yml` 的 `check` job 在 doctest 之后加 `Audit (ternary codec + gguf verify)`
  step，先产 `target/ternary-corpus` 再跑 `codec_verify --corpus`（24 项 58,945 例，含量化误差界与
  黄金语料回灌）与 `gguf_verify`（4 项 237 例）；本机运行合计 <0.5s
  （不含编译），任一失败退出码 2 → step 直接红。`quality.yml` 仍是手工/周跑，不是 PR 门。
- **rewrite 集成测试（复算：`cargo test -p trit-data --test rewrite_cli`）**：`tests/rewrite_cli.rs`
  用平台原生 shell 夹具（Linux `sh` / Windows `powershell`）锁死 keep（rewritten 1）、保真失败
  （`reason=fidelity`、`length_ratio_ok=false`）、超时（`--timeout 1` → `reason=timeout`）三支。
  该测试顺带抓到并修掉一个真实 bug：保真失败记录曾重复写 `rewrite` 键（`failed(...)` 后又 `put`），
  导致 `rewrite.failed.jsonl` 出现同名字段两次。
- **仍是缺口（不宣称）**：500 条人工/LLM judge 标注语料尚未提供，软门 vs judge 的 Cohen's κ 与硬门一致率
  没有对拍读数；`label`（导出标注包）与 `compare`（算 κ）工具已就绪，填完 `human_decision` 即可跑，
  低于 κ≥0.6 不得宣称有效。

- **M2 CLI 与数据卡（复算：`trit-data decontaminate ...`、`trit-data mix ...`）**：
  - `trit-data decontaminate --jsonl <in> --bench <bench.jsonl> [--ngram 13] [--threshold 0.2] [--out <dir>]`：
    逐条写 `contamination {ratio, bench_index, contaminated}`，并输出报告；
  - `trit-data mix --jsonl <in> [--total 1000] [--weights code=0.7,writing=0.3] [--out <dir>]`：
    按标签配额输出 `mix.json`；
  - `gate.report.json` 新增 `dataset_card`：sources / licenses / labels 分布、
    `provenance_missing`、`rewritten`。

- **真实轨迹投影（复算：`trit-data project --events ...`，端到端 2 条事件 → accept 1）**：
  - `trit-data project --events <trace.jsonl> --out <dir>`：把 `trit-orch` 的
    TraceEvent 按 `trace_id` 分组、按 `chain_seq` 排序，机械投影成轨迹 JSONL；
    事件 → step（actor/kind/payload），`finish_confirmed` → `verifier=trace / passed`，
    `payload_hash`（空则事件内容 SHA-256）→ evidence；**不补写不存在的 thought**。
  - 真实轨迹没有 thought 字段时，用 `gate --min-thought 0`。
  - 端到端：2 条事件 → 1 条轨迹 → `gate` accept 1；数据卡显示 `trit-orch:trace`。

- **语言维度可选（2026-11-23）**：
  - `trit-data lang --text "..."`（单次）或 `--jsonl <in>`（批量）：输出主语言
    （`zh`/`ja`/`ko`/`ru`/`ar`/`en`/`other`）与各文字系统比例；`--deny zh,ja`、
    `--allow zh,en` 标记 `denied`；`--off` 直接关闭检测。
  - `gate` 新增：`--no-language`（整门关闭）、`--lang-allow zh,en`、
    `--lang-deny zh,ja`、`--no-dedup`、`--no-loop`；数据卡新增 `languages` 分布。

## 9. 风格 / 语义筛选与论文映射（2026-11-23）

- **可组合的标签筛选**（默认关闭）：
  - 风格：`formal` / `conversational` / `technical` / `tutorial` / `narrative` / `qa`；
  - 语义：`code` / `math` / `science` / `medical` / `legal` / `news` / `fiction` / `dialogue`；
  - `--style` / `--style-deny` / `--no-style`，`--semantics` / `--semantics-deny` / `--no-semantics`；
  - `gate`、`decontaminate`、`mix` 共用同一组开关；原因码 `style_filtered` / `semantics_filtered`。

- **论文映射**：

| 来源 | 规则 / 结论 | 本仓映射 |
|---|---|---|
| StarCoder / The Stack | 许可、PII、归因追踪、按语言覆盖 | 代码占比 + 语言识别 + 许可证缺失标记 |
| Stack v2 | 619 语言、SWHID、PR/notebook/文档 | 多语言代码特征表；source/license 数据卡 |
| DCLM | 模型过滤显著提升；7B/2.6T 64% MMLU | 保留为软门/外部分数，不替代硬门 |
| FineWeb-Edu | 教育性过滤 1.3T token | language 质量门（教育词/信息密度/重复率） |
| Nemotron-CC | 激进过滤删 90%；分类器集成 + 重写 | 三支决策 + 重写闭环；defer 不硬删 |
| Magpie | 4M 生成 → 300K 高质量筛选 | 生成与筛选分离；质量门 + 数据卡 |

## 10. 语言覆盖与论文阈值（2026-11-23）

- **代码语言**：前后端 + GPU/着色器 + 定理证明等
  （Python/Rust/TS/JS/Java/C/C++/C#/Go/PHP/Ruby/SQL/HTML/CSS/Shell/Kotlin/Swift/
  Scala/Vue/GLSL/HLSL/WGSL/CUDA/OpenCL/Metal/SPIR-V/Lean/汇编/Verilog/Solidity/
  Dart/Haskell/Lua/Julia/R）。
- **代码质量（Stack v2 / StarCoder 规则近似）**：行长 >1000 的行比例 ≤0.2、
  字母数字比 ≥0.25、注释比 ≤0.8、重复行 ≤0.3、无自动生成标记；
  `--code-quality`，默认关闭。
- **教育性（FineWeb-Edu 规则近似）**：0..5 分（教育词 0.4 / 结构 0.3 / 长度 0.3 -
  重复惩罚 0.5），`--edu-min 3` 是常用阈值；默认关闭。
- **数据卡**：`languages` / `styles` / `semantics` 分布已写入 `gate.report.json`。
