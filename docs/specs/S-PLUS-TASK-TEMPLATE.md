# 任务：<S+ 任务名，含验收对象>

> 这是 S+ 任务卡模板，不是可执行任务；`scripts/task_card_lint.py` 会跳过 `TEMPLATE` 文件。
> 门禁说明：`docs/AGENT-TASK-GATE.md`。复制到 `docs/specs/S-PLUS-<topic>.md` 后，必须把所有 `<...>` 换成真实值。

## 元数据
- task_id: <小写-连字符-id>
- level: S+
- role: <theory|formal|gpu|review>
- start_sha: <7–40 位十六进制>
- oracle: <lean|verus|sat|exhaustive|second-implementation>
- formal_scope: <形式化覆盖域；例如 w=8 参数化到 32>
- reproduction_gap: <Rust/WGSL 不能复现的精确缺口；能复现写「无」>

## 级别与当量
S+；<预计墙钟>；<可并行度>

## 起点
- 仓库：`bfxh/trit`
- 分支：`<branch>`
- 起点 SHA：`<sha>`
- 环境：<版本 / 依赖 / 样本 / adapter>

## 必读（按顺序）
- `<文件:行>`：<为什么必须读>

## 目标（G1..Gn）
每条写成「输入 → 输出/裁决」，可被命令判真假。

### G1 <目标名>
<输入与判据>

### G2 <目标名>
<输入与判据>

## 非目标
- <明确不做什么>

## 形式化 / 独立 oracle
- 主定理: `<theorem_name>`（Lean/Verus 具名定理，不是 example）
- 覆盖域: <所有合法 32-trit word / w=8 参数化 / 有界穷举>
- 第二 oracle: <第二实现 / SAT / 穷举 / 第二证明系统>
- 反例搜索: <随机 + 有界穷举 + 边界用例>
- 复现缺口: <Rust/WGSL 不能复现时，定理 ≠ 实现正确性；缺哪一步 refinement>

## 验收（可复算）
```bash
<真实命令 1>
<真实命令 2>
```
期望：<退出码 / 计数 / DIFF 0 / 测试数下限 / axiom 列表>

## 禁区
- 不推 `main`；不抬 `module_budget` 台账；不改判据含义/测试期望。
- 不用 `sorry` / `axiom` / `native_decide` / `unsafe` 过门。
- 不把 Lean 定理写成「WGSL 内核已正确」；两者必须分开。

## 失败模式与回退
- 不可判定 → 先写探针，不猜。
- 负结果 → 入 `CHANGELOG.md` + 文档，带复算命令。
- Rust 不能复现 → Lean-only，写明模型定理与实现的缺口。

## 交付物
- 代码 / 测试 / 文档三处同步；`task-evidence.json` 证据包。
- PR 描述含测试数、`#print axioms`、benchmark、负结果与复算命令。

## 自检清单
- [ ] S+ 七门槛逐条有证据
- [ ] `routing` 回执由 `model_router.py --task-card` 生成，role/task_id/card sha 与卡一致
- [ ] `python scripts/task_card_lint.py --root .` 通过
- [ ] `python tools/task_evidence.py --all --root .` 通过
- [ ] `cargo test -p trit-policy --test frontier_design` 通过
- [ ] 一个任务包一个 PR，可独立回滚
