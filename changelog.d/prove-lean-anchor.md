### Added（`trit prove` 整数展开证书的 Lean 锚点）

- `lean/TritFormal/ProveCert.lean`：不调用 Rust，只从证书文本读 `kind`、`field.vars`、
  `statement.lhs/rhs` 与 `certificate.lhs/rhs` 两张展开表；自带递归下降解析器与
  多项式引擎（加法、分配律乘法、幂、插入排序合并同类项），重新展开两侧后与证书
  记录逐项比对。只认 `kind="expansion"`，模 n 证书直接报错而不是悄悄放过。
- `lean/scripts/prove_vectors.lean`：逐份打印 `<路径>\t<kind>\t<左展开>\t<右展开>`，
  任何一份不符退 1。
- `scripts/prove_align.py`：用真实 `trit prove --cert` 现写 9 份证书（双目、括号与
  优先级、三元展开、带系数常量、九项展开），把证书里的表压成 Lean 的规范形后与
  Lean 输出逐字比对；`--self-test` 7 条反例（顺序、零系数、键槽位、差异可见性）。
- CI：`lean.yml` 在 IR 锚点之后加一步；`lean-scope.txt` 增补
  `crates/trit-cli/src/prove/zcheck.rs`、`crates/trit-cli/src/prove/int/**` 与
  `scripts/prove_align.py`；`self_update.GATE_EXEMPT` 登记理由；变异台账两条。
- 反证实测：把一份证书的 `1,1,0` 系数从 `2` 改成 `3`，Lean 判
  「左侧展开不一致：重算 0,2,0:1;1,1,0:2;2,0,0:1 / 证书 0,2,0:1;1,1,0:3;2,0,0:1」，rc=1。
- 代价：现写 9 份证书 + Lean 侧重算，本机约 20s；`--self-test` 不碰工具链。
