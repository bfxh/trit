### Added（`prove --normalize` 证书补 Lean 独立复核锚点）

`lean/TritFormal/ProveCert.lean` 新增 `parseNormalize` / `verifyNormalize`，只从证书文本
读 `statement.lhs/rhs`、顶层与 `certificate` 内的变量表（只允许 `x/y/z`、不重复、≤3 个）
和 `numerator`/`denominator` 两张稀疏项表，核对顶层重复字段、分母非零，并用自己的多项式
引擎验证 `lhs*den = num*lhs.den`、`rhs*den = num*rhs.den` 与两侧交叉相乘恒等。
`lean/scripts/normalize_vectors.lean` 输出与 Rust 侧逐字对齐的行；`scripts/prove_align.py`
现写 6 份规范形证书与 Lean 对拍，并在同一轮反向注入两份篡改证书（改项表系数、改右侧原文），
要求 Lean 端都拒绝；`.github/lean-scope.txt` 补上 `crates/trit-cli/src/prove/normalize.rs`，
文档与变异登记同步更新。
