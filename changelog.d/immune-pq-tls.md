### Security（trit-immune TLS：密钥交换换成 X25519MLKEM768 混合组）

- `tls` feature 的 provider 从 `ring` 换成 `rustls-pq-rustcrypto`：TLS 1.3 首选
  X25519MLKEM768（ML-KEM-768 与 X25519 的混合组，FIPS 203、IANA `0x11ec`），
  对端不支持 ML-KEM 时按 `kx_groups` 顺序回落到 X25519 / P-256 / P-384，握手不会因此失败。
- 用 `builder_with_provider` 而不是 `install_default`：不替调用方装进程级默认 provider，
  只影响 `server_config` / `client_config_skip_verify` 建出来的配置。
- 新增 `provider_offers_ml_kem_first` 与 `handshake_negotiates_hybrid_group`：
  localhost 上跑真握手，断言协商到的组名含 `X25519MLKEM768`；只断言"配置能建"是不够的。
- 诚实边界：证书签名仍是 ECDSA。公共 CA 尚未签发 ML-DSA 证书，本次只解决
  「现在存、以后解」的密钥交换面；签名侧与归档证据的 ML-DSA 另立一件。
