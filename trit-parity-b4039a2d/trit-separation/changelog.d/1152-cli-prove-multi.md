### Added（`prove --int` 扩到多变量：`Z[x,y,z]`）

- `--int` 从 `Z[x]` 扩到 `Z[x,y,z]`：`IntPoly` 换成稀疏的 `MultiPoly`（`BTreeMap<[u16;3], i128>`），
  单变量退化成 `[n,0,0]` 的特例，所以原来的单变量路径没有被拆成两套代码。
- 变量固定为 `x` / `y` / `z`（`Var::X/Y/Z`），指数 `u16`、系数 `i128` 与之前一致。
  不开放自定义变量名：解析器与证书键都要跟着变，而三个变量已经盖住「多变量」这一类问题。
- 有限域后端遇到 `y` / `z` **直接报错**，不把它们当常数。这不是没做完，是判断了不该做：
  对单个变量取模不成理想，Kronecker 代换把次数从 `d` 抬到 `d^n`，两条路都不比直接展开省。
  真要在有限域上判多变量恒等，该走逐点求值 + Schwartz–Zippel 之类的算法，是另一条线。
- 证伪信息升级到「项」：`反例：x*y 项的系数 左 = 2，右 = 0`。单变量时项就是 `x^k`，
  多变量时必须带完整指数三元组，否则两个不同的项会被读成同一个。
- 证书的 `lhs` / `rhs` 从系数数组改成 `{"a,b,c": "系数"}` 的展开表，键是指数三元组。
  `--check` 按项重算再逐项比对：改任一系数、删项、改 `statement` 都会被拒。
- 结构（行数预算驱动）：渲染函数搬到 `prove/int/render.rs`；`intexpr.rs` 的 7 条单元测试
  搬到 `tests/int_expr.rs`；多变量 CLI 用例单独放 `tests/prove_multi_cmd.rs`。
  `int.rs` 245、`source.rs` 334、`intexpr.rs` 144，都在各自上限内。
- `IntExpr` 的 `var()` 与 `variables()` 退出 impl：`Var` 变体本身可构造，变量收集是
  「读一遍表达式」，不该占着 `impl::IntExpr` 的公开面（`god_object_surface` 的上限 32 不抬）。
- 新测试：`multipoly` 内嵌 8 条（交换律、结合、`(x+y)(x-y)`、`first_difference` 定位、
  指数溢出、单项次数）；`tests/int_expr.rs` 7 条；`tests/prove_multi_cmd.rs` 4 条
  （`(x+y)^2` 含交叉项、三变量 6 项、缺 `x*y` 项被证伪、GF(3) 遇 `y` 拒绝）。
