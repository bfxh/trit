### 整数证伪证书也能被 `--check` 复核，并纳入 Lean 锚点

`trit prove --int` 证伪时原先只写 `counterexample`、不写 `certificate`，`--check` 一律判
「不是证书」。现在证伪也落两张展开表：`--check` 先逐项复算两张表，再按指数向量字典序找
第一个系数不同的项，要求它就是点名的项、系数也与记录一致。`ProveCert.lean` 加了
`parseRefuted`/`verifyRefuted` 做同一件事的独立实现，`prove_align` 加 4 份整数证伪证书，
比对规模到 36 份。
