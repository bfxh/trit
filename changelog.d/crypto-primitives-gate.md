### Security（CI 密码原语门：经典非对称零容忍）

- 新增 `scripts/crypto_scan.py`：12 个经典 crate（rsa / p256 / p384 / p521 / k256 /
  secp256k1 / x25519-dalek / ed25519-dalek / curve25519-dalek / p224 / ecdsa / ring）
  在 `crates/**/Cargo.toml` 直接依赖与 `crates/**/*.rs` 的 `use` 面零命中。
- 正向断言同脚本内：`tls/provider.rs` 必须首选 `X25519MLKEM768`，`attest/pq.rs` 必须
  仍是 `ml-dsa-65` —— 防线被拆会红，不会绿着退化。
- CI 接入 `docs-gates` 作业：`--self-test`（9 个正反例）+ 全仓判定两步，不新增作业名。
- 自测 9/9（含正向断言在位/被拆两例）；仓内扫描当前 0 命中。
