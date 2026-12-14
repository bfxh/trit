### Security（CI 密码原语门：经典非对称零容忍）

- 新增 `scripts/crypto_scan.py`：12 个经典 crate（rsa / p224 / p256 / p384 / p521 /
  k256 / secp256k1 / x25519-dalek / ed25519-dalek / curve25519-dalek / ecdsa / ring）
  在工作区根与 `crates/**/Cargo.toml` 直接依赖面零命中。
- 源码面拦四种引入：`use x::…`、`use x as y;`、`extern crate x`、绝对路径 `::x::…`。
  只拦 `use` 的话，别名和绝对路径就是现成的绕过口。
- 正向断言同脚本内：`tls/provider.rs` 必须首选 `X25519MLKEM768`，`attest/pq.rs` 必须
  仍是 `ml-dsa-65` —— 防线被拆会红，不会绿着退化。
- CI 接入 `docs-gates` 作业：`--self-test`（15 个正反例）+ 全仓判定两步，不新增作业名；
  `self_update` 审面名单同步登记（否则 C103 判红）。
- 变异 7 条全被断言抓住（存活 0）；仓内扫描当前 0 命中。

边界：这是静态门，拦得住常见引入面；刻意规避（crate 改名、`#[path]` 把扫描面外的文件
拉进来）仍是评审面。抗量子保证仍来自 TLS 协商组与 ML-DSA-65 的验签测试。
