### Added（浏览器前端补全：Belnap 等价与网表 ATPG）

- `trit-wasm`：新增 `belnapEquiv` 纯 Rust API 与 WASM 导出，返回
  `{ equivalent, variable_count, counterexample }`，反例按变量名给出 B4 赋值；变量上限 8
  与 `trit belnap equiv` 对齐。Belnap 求值/真值表/等价拆到 `api_belnap.rs`，
  `#[wasm_bindgen]` 薄封装收拢到 `exports.rs`，`lib.rs` 只保留模块声明与重导出。
- `playground/`：四值面板接入 Belnap 等价判定与反例渲染（移除「请用 CLI」守卫）；
  新增网表 ATPG 面板，支持默认 AND 网表示例、三语义切换，渲染覆盖率/测试向量/不可测数，
  非法网表与 11 输入上限沿用统一错误状态且不覆盖旧结果。
- 验证：差分语料 98 → 111（人工边界 58 → 67，固定种子 40 → 44），核心套件 326 → 370 项检查/轮，
  单点变异 10 → 13（Belnap 等价误走三值/误标、ATPG 语义未透传/结果不渲染）；
  `scripts/mutants/trit-wasm.json` 迁移 Belnap 锚点并新增等价结论取反、变量上限删除两个变异；
  文档与模块预算台账同步更新。
