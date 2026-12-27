### 合法三值输入上模三求和的查询复杂度分离

- 新增 `lean/TritFormal/TritParity.lean` 与 `TritSketch.lean`：在只允许局部布尔谓词异或的 bit 查询模型下，证明完整余数模三的自适应最坏次数恰为 `n+1`、预先固定查询恰为 `2n`，并与一次 F₃ 线性测量形成精确分离；同时给出随机成功率下界与最坏合法输入定理。
- 修正上一轮 ANF 结论的适用边界：满次数依赖非法码延拓；原“自适应必须 2n 个二值答案”的猜想被 `n=2` 的三问决策树否证。
- 新增 `crates/trit-mdd/examples/mod3_parity.rs` 可执行示例与独立穷举搜索器，穷举 `n=0..11` 全部 265,720 个合法输入；发布版实测新进位内核未跑赢直接双位平面 `popcount`（负结果保留在 `docs/research/TRIT-PARITY.md`）。
