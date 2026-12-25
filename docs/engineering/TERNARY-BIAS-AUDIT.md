# 三值偏见审计：不靠模型“想象三值”，靠能跑红的门

模型训练语料里二进制多，写三值代码最常见的错误不是语法错，是第三态被悄悄压进 `bool` / 错误码 / `else` / 默认值。这里不靠谁“理解三值”，靠 `scripts/ternary_bias_audit.py` 与 `scripts/mutation_check.py` 判红。

## 门在哪

`python scripts/ternary_bias_audit.py` 查两件事：

1. `crates/*/src` 里公开三值声明（`pub fn/struct/enum/type/const/trait/use` 与公开字段，含 `Ternary*`、`Tri*`、`Trit*`、`B4`、`Belnap*` 等标记）登记在 `scripts/ternary_bias_ledger.json`。新增 crate 或公开三值面没登记，直接红。`pub(crate)` 与 `tests/` 不算公开面。
2. 台账里的固定塌缩变异覆盖 8 类：X→False、X→True、X→bool、¬X、忽略 unknowns 平面、B4 N→F、未定→通过、F3 digit 2。每条按名字在 `scripts/mutants/*.json` 找到唯一条目，锚点（`file` + `old`）存在且只出现一次，测试 `filter` 非空；缺类、缺条目、锚点漂移都红。

命令：

- 审核：`python scripts/ternary_bias_audit.py`
- 自测：`python scripts/ternary_bias_audit.py --self-test`
- 盘点：`python scripts/ternary_bias_audit.py --inventory`
- 跑塌缩变异本体（示例）：`python scripts/mutation_check.py --pkg trit-core --only "压成"`；CI 按包跑全量，不靠 `--only`。

注意：审计脚本只查“登记、分类、锚点”。变异有没有被测试杀死，由 `scripts/mutation_check.py` 的证据说话；测试没变红，不算过。

## 一页审稿卡

合并前只认四样，缺一样不合并：

1. **定义域 / 代数**：写清 K3、Ł3、B3、Belnap B4、F3、平衡三进制、三值权重中的哪一个。只写“三值”不够；一个函数跨两套代数，就分别列测试。参见 [TERNARY-BOUNDARIES.md](../positioning/TERNARY-BOUNDARIES.md) 与 [TERMINOLOGY.md](../specs/TERMINOLOGY.md)。
2. **真值或 oracle**：arity ≤ 3 的纯三值运算给完整 3^n 表或穷举测试；更大的给独立 oracle、代数律和反例。只测 0/1 不算覆盖。反例钉住这些等式：`True & Unknown = Unknown`、`False | Unknown = Unknown`、`!Unknown = Unknown`、`Unknown ^ True = Unknown`、B4 的 N 不是 F、F3 digit 2 参与模 3。
3. **第三态 witness**：每个三值状态都能被区分，`Unknown` 不能落进 `false` / `None` / `Err` / 默认分支；若公开 API 返回 `bool` 或错误码，函数名与文档写明“X 被拒绝/未知”，且另有三值入口。
4. **塌缩变异**：改动三值语义的 PR 让对应塌缩变异由绿变红（`scripts/mutation_check.py`）；新增语义入口时往 `collapse_mutants` 加名字，而不是只补一段说明。

两条边界，别误伤：

- 二进制硬件上用 2 bit/trit、双导轨 `(ones, unknowns)` 是宿主成本，不是套壳。
- 套壳是：`X` 不参与运算、只当错误/缺省/默认值；或把权重 `-1/0/+1` 说成三值逻辑。前者让第三态 witness 红，后者按 `domain` 登记（`weights` 不是 `logic`）。

## 当前盘点

`2026-12-25` 基线：34 个 crate、525 项公开三值声明；固定塌缩变异 9 条覆盖 8 类。新增公开面或基线变化时改台账并跑上面的审核命令；只改文档不算。