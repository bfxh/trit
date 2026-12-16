### Added（`trit prove --mod-n 5,7` 多模证书的 Lean 锚点）

- `lean/TritFormal/ModNCert.lean` 从「单模一张表」扩成「一列模数 + 一列表」：
  `kind=modn-multi` 读 `certificate.moduli`（与 `field.moduli` 必须一致）、
  `lhs` 表数组（长度必须等于模数个数），每个模数各在 `Z/nZ` 上重算两侧、
  各比一张表；单模 `modn-expansion` 走同一套结构（一列一元）。
- `lean/scripts/modn_vectors.lean` 每个模数打一行 `<路径>\t<kind>\t<模数>\t<项表>`。
- `scripts/prove_align.py` 增加 3 份多模证书（模 5×7、7×11、5×13，含三元展开与
  带系数常量），期望行按模数顺序展开；比对规模 9 整数 + 5 单模 + 3 多模。
- 反证：改多模证书第二张表的系数 `3→4`，Lean 判
  「模 7 左侧展开不一致：重算 … / 证书 …」，rc=1。
- `--self-test` 15 条；`lean-scope` 已含 `crates/trit-cli/src/prove/modn/**`，无需再加。
