### Added（`trit prove` 反例证书的 Lean 锚点）

- `lean/TritFormal/WitnessCert.lean`：`kind=witness` 的证书只读点 `{x,y,z}`、两侧语句与
  `counterexample` 记录的两个整数值；Lean 侧独立解析语句、把点代进去重算，要求重算值与
  记录逐字相等、且两侧确实不相等。`certificate` 与 `counterexample` 两份记录必须一致。
  证书里没有变量表，变量固定为 `x,y,z`（与点对象的三个坐标一一对应）。
- `lean/scripts/witness_vectors.lean` 打一行 `<路径>\twitness\t<左值>\t<右值>\t<x,y,z>`。
- `scripts/prove_align.py` 增加 4 份反例证书（`(x+1)^2` vs `x^2+1`、`(x+y)^2` vs
  `x^2+y^2`、`(2*x+1)^2` vs `4*x^2+1`、`(x+2)^3` vs `x^3+8`）；`trit prove` 证伪时
  退 2 但证书仍落盘，生成阶段接受 0/2 两种退出码。比对规模 9 整数 + 5 单模 +
  3 多模 + 4 反例 = 21 份证书。
- 反证：只改 `certificate.lhs` 的 `4→5` ⇒ 「证书与反例记录不一致：5/2 vs 4/2」；
  点改成 `x=0`、两侧记录都改成 `1` ⇒ 「证书声称反例，但代入后两侧都等于 1」。
- `lean-scope` 增补 `crates/trit-cli/src/prove/witness/**`。
