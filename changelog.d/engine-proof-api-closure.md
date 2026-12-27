### 补齐 TriVec 构造/单点、trit-eval 标量入口与 IR Pipeline 编排层的 Lean 形式证明

- 新增 `Spec/BulkApiSpec.lean` / `BulkApiRefines.lean`：给出 `TriVec::{try_from_binary, from_bools, from_ternary, try_get, try_set, try_word}` 的隔离契约与 `bulkApi_refines` 总定理，覆盖字数错误、尾部清零、逐位往返、越界错误、写后读/frame 与字视图 lane 对齐。
- 新增 `Spec/EvalEntrySpec.lean` / `EvalEntryRefines.lean`：建模命名赋值环境 `Assignment::set/get` 与 `trit-eval::{eval, eval_within}`，证明 `evalNamed` 在变量翻译成功时与既有 `EvalSpec.evalScalar` 同值，并给出预算通过与拒绝的错误契约。
- 新增 `Spec/PipelineSpec.lean` / `PipelineRefines.lean`：建模 `trit-ir::passes::Pipeline::{run, run_verified}` 的 pass 编排与 `PassReport` 计数，证明泛型 `pipeline_refines` / `pipeline_reports_bounded` 及 `foldPass` / `simplifyPass` 两段默认串联 refinement。
- 引擎证明矩阵新增 3 个覆盖项（20 项覆盖、0 pending），规格清单扩到 17 个纯规格、规格反向变异扩到 36 条、choice-free 目标扩到 20 个，并同步 `ENGINE-PROOF-MATRIX.md`、`LEAN.md`、`VERIFICATION.md`、`docs/README.md` 与棘轮基线。
