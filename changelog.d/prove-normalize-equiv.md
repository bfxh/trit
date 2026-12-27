### Added（`prove --normalize` 双表达式判等 + Lean 稀疏变量槽位修正）

`trit prove --normalize LHS RHS` 现在分别计算两侧最简有理式：规范形相同判 `equivalent`
（退出 0），不同判 `different`（退出 2，并附带一个非负整数反例点与两侧有理数值）。
`--cert` 落 `kind = "rational-equivalence"` 证书，顶层与 `certificate` 重复保存
`left_*`/`right_*` 字段；`--check` 重算两侧并核对重复字段，`different` 还要代入反例点确认
两侧有定义且确实不等。`different` 找不到非负整数反例时返回 `unknown`（`no-counterexample`），
不落无法独立复核的证书。

Lean 侧新增 `lean/TritFormal/EquivCert.lean` 与 `lean/scripts/equiv_vectors.lean`：
独立解析证书、验证 `lhs = left.num/left.den`、`rhs = right.num/right.den`、等价时两侧项表一致、
不等价时用反例点重算两侧值并核对记录。同步修正 `ProveCert.lean` / `ModNCert.lean` 的变量槽位
语义：指数向量固定 `x=0 / y=1 / z=2`，`vars` 只登记实际出现的名字，不再按列表位置重排槽位，
因此 `z+1`、`y*z+1` 等不含 `x` 的证书也能被 Lean 正确核验。`scripts/prove_align.py` 扩展到
16 份展开 + 4 份整数证伪 + 9 份模 n + 4 份模 n 证伪 + 4 份多模 + 6 份反例 + 8 份规范形 +
13 份判等证书，并反向注入 6 份篡改证书（含稀疏槽位、判等项表、反例值、语义矛盾）要求 Lean 拒绝。
证书清单门 scripts/cert_manifest_gate.py 同步扩展到 7 类 prove 证书（新增规范形、判等等价、判等不等价），六类篡改各自整批退 1。
