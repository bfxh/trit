### Added（`trit prove --mod-n` 证书的 Lean 锚点）

- `lean/TritFormal/ModNCert.lean`：只从 `modn-expansion` 证书文本读模数、`form`、
  `coeff_order`、变量表、两侧语句与 `[[指数...], "系数"]` 项表；系数按 base64url
  6 bit 变长编码解码（旧证书的十进制整数也认），指数缺位补零，系数必须小于模数；
  语句在 `Z/nZ` 上重新展开后与证书记录逐项比对。`form` 必须是 `cross`，含除法的
  语句与 `modn-multi` 明确报错。
- `lean/scripts/modn_vectors.lean`：逐份打印 `<路径>\t<kind>\t<模数>\t<项表>`，
  任何一份不符退 1。
- `scripts/prove_align.py` 扩成两类证书：9 份整数展开 + 5 份模 n（模 5/7/11/13，
  含 `(x+1)^7 ≡ x^7+1` 这种「模下相等但非整数恒等」的例子、三元展开、带系数常量）。
- CI 的 prove 锚点步骤同时跑两类；`lean-scope.txt` 增补 `crates/trit-cli/src/prove/modn/**`；
  变异台账再加 2 条（项表补零、系数 64 进制）。
- 反证：一份模 5 证书的系数 `2→3` ⇒ 「左侧展开不一致」；只改
  `certificate.modulus` ⇒ 「与 field.modulus 不一致」，均 rc=1。
