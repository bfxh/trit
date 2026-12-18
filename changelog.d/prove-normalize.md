### Added（`prove --normalize`：把有理函数化成规范形）

`trit prove --normalize "<expr>"` 新增化简后端：把单个表达式展开成 `Z[x…q]` 上互素的
规范有理式，约去多变量最大公因子与整数内容、分母首项归一为正——`(x^2-1)/(x-1)` 直接得到
`x + 1`，`(2*x+2)/(4*x+4)` 得到 `1/2`，`(x^2-y^2)/(x-y)` 得到 `x + y`。判不了的情形
（分母恒零、整数中间系数越过 `i128`、预估项数超过 `--max-terms`）照旧如实报 `unknown`
并以退出码 `1` 结束，不猜结论。

`--cert` 写出带 `kind = rational-normal-form` 的证书，内含变量表与分子/分母稀疏项表；
`--check` 按 `backend = normalize` 分派，从原表达式重算规范形与两张项表并逐项比对，
篡改任一表项都会拒绝。核心多变量 GCD 与规范化位于 `trit-mdd::ratfunc`（`simplify_rat` /
`gcd_poly`），CLI 接线、8 条集成测试、README 与 `docs/reference/PROVE-NORMALIZE.md` 文档同步补齐。
