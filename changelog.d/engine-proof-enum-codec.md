### 补齐真值表/等价枚举与赋值编号编解码的 Lean 形式证明

- 新增 `Spec/EvalEnumSpec.lean` / `EvalEnumRefines.lean`：建模 `trit-eval::{truth_table, truth_table_within, equivalent, equivalent_within}` 与 `Assignment` 编号编解码（`try_assignment_index` / `assignment_index` / `try_decode_assignment` / `decode_assignment`），证明 `evalEnum_refines` 总契约，覆盖预算拒绝、首次出现变量表、`3^n` 行生成、首个反例与解码环境、三进制编号与重复/越界拒绝。
- 新增 `Spec/EnumerateSpec.lean` / `EnumerateRefines.lean`：建模 `trit-ir::enumerate::{truth_table, equivalent}` 的枚举器数字约定 `0=False / 1=Unknown / 2=True`、`MAX_ENUM_VARS = 8` 预算精确拒绝 `TooManyVars { vars, limit }`、预算内首条反例完备性，证明 `irEnumerate_refines`。
- 引擎证明矩阵新增 2 个覆盖项（22 项覆盖、0 pending），规格清单扩到 19 个纯规格、规格反向变异扩到 42 条、choice-free 目标扩到 22 个，并同步 `ENGINE-PROOF-MATRIX.md`、`LEAN.md`、`VERIFICATION.md`、`docs/README.md` 与棘轮基线。
