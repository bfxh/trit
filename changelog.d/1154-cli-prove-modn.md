### Added（`prove --mod-n`：`Z/nZ[x,y,z]` 后端）

- 新后端夹在 `--int` 与 GF(3) 之间。`--int` 结论最硬，但必须展开、系数一越过 `i128`
  就报 `Unknown`（`(x+1)^200` 在 `x^53` 项上溢出）；`GF(2)` / `GF(3)` 不溢出，但特征太小
  会漏判。`--mod-n N` 每步取模，所以 `(x+1)^1000` 这类式子能判（1001 项，全程不碰边界）。
- **强弱方向决定文案**。`Z` 上成立蕴含 `Z/nZ` 上成立，所以这里的证伪可以原样采信
  （「模 n 下不等，整数上一定不等」），证成只说明模 n 相等（「不是整数恒等——反例方向才
  可采信」）。这两句话直接进了 stdout，不是注释。
- 模数**不要求素数**：`Z/4Z` 是环不是域，但多项式环上的恒等判定只看环运算，照样成立。
  这一点写进 `modpoly.rs` 的模块文档与测试 `composite_modulus_still_judges`，免得和
  `GF(4)` 混淆。
- 这一版**不出证书**。`--cert` 直接报错：结论只在模 `n` 下成立，写成证书容易被读成整数
  恒等。`--check` 因此也不接 `modn` 后端，`cmd_check` 的兜底文案仍是「可选 gf3 / gf2 / z」。
- 互斥关系：`--mod-n` 与 `--int` / `--gf2` 冲突，`--check` 的冲突列表也加了它。
  选项名不是 `--mod`——那个位置已被 `--gf2` 的约简多项式 `--modulus` 占用。
- 报错分场景：`BadModulus` 给「模数必须 ≥ 2」，其余给「降低指数或项数；换更大的模数
  不解决溢出」。同时把 `int.rs` 的溢出提示从「改用有限域后端」改成「改用 `--mod-n`」，
  因为后者才是那条不溢出又保留反例可采信的路。
- `ModPoly` 与 `MultiPoly` 形状相同（`BTreeMap<[u16;3], u64>`），但没有复用：一个系数是
  `i128` 且能溢出、一个已经归一。合在一起会让两边都长出 `cfg` 分支。
- `expand(&IntExpr, modulus)` 放在 `modpoly.rs` 而不是 `intexpr.rs`：`impl IntExpr` 的面
  已被 `god_object_surface` 顶到 32，多一个方法就要抬限。
- 新测试 7 条（`tests/prove_modn_cmd.rs`）：模 5 证成、模 2 Frobenius 证成、模 3 证伪、
  `(x+1)^1000` 不溢出、模数 1 被拒、除法被拒、`--int` 溢出提示指向 `--mod-n`。
  `modpoly.rs` 另带 8 条单测（取模、归一、`first_difference`、项数上限）。
- 结构：`check_gf3` / `check_gf2` 搬到 `prove/check.rs`（`prove.rs` 551→454），
  `eval_mod` 从 `impl IntExpr` 搬成自由函数 `expand`（`intexpr.rs` 160→144）。
