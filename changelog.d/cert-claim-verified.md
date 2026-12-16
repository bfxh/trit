### 证书里的强度标注不再自说自话：`integer_bound` 与 `strength` 也复核

`trit prove --check` 原先只看展开表，证书里 `certificate.integer_bound` 和顶层 `strength`
是写证书的人自己的说法——把界改小、把 `strength` 改成 `integer`，复核照样通过，读证书的
人或下游工具就拿着一句没根据的「整数恒等」。现在单模按模数、多模按模数乘积重算界：记了界
就必须与重算相等且 `strength=integer`；记 `null` 只算「claim 模下相等」（自动降级证书就这
么落，不判红）。Lean 侧新增 `parseBound`/`polyL1`/`checkClaim`，只验「记录是真上界且小于
space」，过度声称同样被拒。
