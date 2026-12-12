### Added（IR 证书的 Lean 锚点）

- `lean/TritFormal/IrCert.lean`：**只从证书文本**解析 `trit-ir` 证书（头、代数、变量表、
  节点表、根、`3^n` 真值串），在 Lean 里独立重算真值表。节点行首的下标必须与位置一致，
  arena 不变量（子下标小于自身、根是最后一个）也在这里再查一遍。
- `crates/trit-ir/examples/ir_vectors.rs`：Rust 侧先 `cert::check`，再打印
  `<路径>\t<代数>\t<真值串>`；`lean/scripts/ir_vectors.lean` 打印同样三列，
  但它那一列真值串是自己重算出来的，并与证书自带的串核对。
- `scripts/ir_align.py`：两侧输出逐字比对，任何一行不同即红；本机没有 `lake` 时明说跳过。
  自带 6 条反例自测（改一位、少一行、多一行、行号、五条上限）。
- 语料 `crates/trit-ir/examples/ir-vectors/`：11 份证书覆盖 k3/l3/b3 与
  and/or/xor/implies/equiv/not/const 两个变量以上，三个后端各至少两份。
- CI：`lean.yml` 末尾加一步 `python3 scripts/ir_align.py`；`lean-scope.txt` 把
  `cert.rs` / `enumerate.rs` / 语料 / 对齐器纳入证明域，改证书格式或语义都会触发。
- 反证实测：把 Lean 侧 K3 的 `xor` 换成 `and`、B3 的 `implies` 换成 `band`、
  L3 的 `xor` 换成 `strongAnd`，三次都判红（Lean 重算与证书真值串不符），还原后复绿。
- `self_update` 把 `ir_align.py` 记入豁免：它要在审面里编译并执行两侧载荷。
