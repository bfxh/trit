### 模 n 的证伪证书也带两张展开表，`--check` 与 Lean 锚点一起复核反例

`trit prove --mod-n` 判不等时原先只写 `counterexample`、不写 `certificate`，`--check` 一律判
「不是证书」；自动流水线的模预筛也一样。现在证伪也落 `kind=modn-expansion` 的两张模展开表
（交叉相乘后的口径，与证成同一套）：`--check` 先逐项复算两张表，再按指数向量字典序找第一个
系数不同的项，要求它就是点名的项、两个系数也与记录一致，反例里的 `modulus` 还必须与
`certificate.modulus` 相同。`ModNCert.lean` 加了 `parseRefutedCert`/`verifyRefuted` 做同一件事
的独立实现，`prove_align` 加 4 份单模证伪证书，比对规模到 40 份。
