# S / S+ 任务门禁（机器可判）

> 标准正文：`docs/AGENT-TASK-STANDARD.md`。本文只说明**怎么跑门禁**，不重复标准理由。
> S+ 任务卡模板：`docs/specs/S-PLUS-TASK-TEMPLATE.md`。
> 目标：任务卡不能靠散文过门；证据包不能靠「本地通过」过门。

## 1. 任务卡门禁

```bash
python scripts/task_card_lint.py --root .
python scripts/task_card_lint.py --root . --json
```

判据：

- S 卡：四门槛关键词 + 非空验收段。
- S+ 卡：文件名 `S-PLUS-*.md`；`## 元数据` 七个字段齐全；`## 形式化 / 独立 oracle`
  五个字段齐全；验收段有真实命令块与「期望」；无 `<...>` / `TODO` / `TBD`。
- 所有任务卡：禁止 `GPT / Claude / OpenAI / Anthropic / Gemini / Copilot / Qwen / DeepSeek`
  等厂商/型号绑定；只写能力、角色与验收（门禁：`scripts/task_card_lint.py`）。

Schema：[`TASK-CARD.schema.json`](specs/TASK-CARD.schema.json)。

## 2. 证据包门禁

```bash
python tools/task_evidence.py --task docs/AGENT-TASKS/S-PLUS-X.md \
  --evidence docs/AGENT-TASKS/S-PLUS-X.evidence.json --json
python tools/task_evidence.py --all --root .
```

判据：

- `task_id / level / task_card_sha256` 与任务卡一致。
- 每条记录命令 `exit=0`；测试数 ≥ 1；docs / module / frontier 三个门禁为 0。
- S+ 必须有 `oracle.independent=true`、`reproduction.status`、至少一条负结果。（门禁：`tools/task_evidence.py`）
- S+ 必须有 `routing` 回执，且 role / task_id / task-card sha / prompt sha 与任务卡一致。（门禁：`tools/task_evidence.py`）
- Lean 证据必须有 `build_exit=0`、`sorry=false`、显式 `axioms` 列表。（门禁：`tools/task_evidence.py`）
- benchmark 若有：≥5 个原始样本，退化 ≤10%。（门禁：`tools/task_evidence.py`）
- artifact 路径必须存在，sha256 必须匹配。（门禁：`tools/task_evidence.py`）

Schema：[`TASK-EVIDENCE.schema.json`](specs/TASK-EVIDENCE.schema.json)。

## 3. model_router 回执绑定

S+ 任务不能用「我跑过最强模型」当证据，必须把回执和任务卡绑死（门禁：`tools/task_evidence.py`）：

```bash
python tools/model_router.py call \
  --task-card docs/specs/S-PLUS-TRIVEC-BRIDGE.md \
  --out answer.md --receipt trit-task-evidence.json
```

- `--task-card` 把任务卡原文作为 prompt，按卡里的 `role` 路由；`--prompt` / `--prompt-file`
  与它互斥，显式 `--role` 与卡不一致直接拒绝。
- 回执写入 `task_id`、`task_card_sha256`；`prompt_sha256` 必须等于同一张卡的哈希。（门禁：`tools/task_evidence.py`）
- S+ 证据包的 `routing` 段必须存在，且 `role / task_id / task_card_sha256 / prompt_sha256`
  与任务卡一致；`ok=true`、`exit=0`、`model/provider/output_sha256` 齐全。（门禁：`tools/task_evidence.py`）
- 这里仍然只校验**回执声明**，不重新调用模型；模型输出的质量仍靠 oracle、反例与评审。

## 4. agent_verify 链内挂钩

`tools/agent_verify.py` 在 preflight / budget 之后、checks 之前加了任务门（step 名
`task-card-lint`、`task-evidence`）：

- 仓内只要存在 S / S+ 任务卡，链就会跑 `scripts/task_card_lint.py --root .`；
  任一张卡是散文卡、占位符卡或带厂商/型号绑定，整条链在 journal-begin 之前拒绝。
- 没有点名任务时，链跑 `tools/task_evidence.py --all --root .`；任一证据包
  schema / 哈希 / 路由回执不一致，整条链拒绝。
- 点名任务时，`--task-card` 与 `--task-evidence` 必须成对给出，且都位于
  `docs/AGENT-TASKS` 或 `docs/specs`；`task_evidence.py` 用这对路径做精确校验（门禁：`tools/task_evidence.py`）。
- `.agent/task.json` 可把当前任务固定到链上；文件存在时链自动读取，不需要每次
  重复传参，也不能只写一半（它是本机状态，已加入 `.gitignore`）：

```json
{
  "card": "docs/specs/S-PLUS-TRIVEC-BRIDGE.md",
  "evidence": "docs/specs/S-PLUS-TRIVEC-BRIDGE.evidence.json"
}
```

没有「跳过任务门」的开关。若当前任务还没有证据包，链会拒绝——这正是
「S+ 不能靠散文过门」的本地执行面；要过门，先产出 `trit-task-evidence/1` 包。

## 5. CI 接入

`crates/trit-policy/tests/frontier_design.rs` 已增加三条测试：

- `task_card_linter_selftest_and_repo_pass`
- `task_evidence_validator_selftest_and_repo_pass`
- `model_router_binds_task_card`

因此以下命令会同时跑两个自测、router 自测和仓库扫描：

```bash
cargo test -p trit-policy --test frontier_design
```

期望：7/7 通过（原有 4 条 + 新增 3 条）。

## 6. 边界（如实）

- 这是**声明 + 哈希**门禁，不是沙箱：`task_evidence.py` 不执行证据包里的命令。
- 证据包能证明「记录过什么、工件有没有变」，不能证明「命令在当时真的产生该输出」；
  后者仍需 journal / 回执 / 独立复算。
- S+ 的独立 oracle 是否真的独立，门禁只能判字段和哈希；质量仍靠评审与负结果。
- `routing` 只证明「回执是为这张卡写的」，不证明模型在该时刻真的执行了这张卡；
  执行日志仍需 journal / 成本账 / 会话记录。
- `agent_verify` 的任务门只校验**当前树里的卡与证据**；它不能证明执行者真的按卡
  做了工作，也不能把「证据包缺失」判成「工作没做」——它只会拒绝放行。
