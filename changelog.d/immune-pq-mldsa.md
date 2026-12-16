### Security（trit-immune attestation：加一层 ML-DSA-65 归档签名）

- `attest::attest_pq` 在原有 HMAC-SHA256 statement 之上再签一层 ML-DSA-65（FIPS 204），
  两层覆盖同一串 payload；`verify_pq` 只凭公钥即可复核历史归档，`verify_all` 两层都验。
- 为什么不是替换：HMAC 的信任根是共享 PSK，秘密泄漏后**历史** attestation 全部可伪造；
  ML-DSA 是非对称的，私钥只签、公钥可公开分发，PSK 泄漏不影响已归档证据的可信度。
- `key_id` 带算法前缀（`ml-dsa-65:<name>`），`alg` 字段独立成项：验签先核算法再选钥，
  不接受签名随行文自证"我是哪种算法"。
- 签名走 `expanded_key().sign_deterministic`：同一 payload + 同一密钥逐字节一致，
  离线归档可复算；代价是不引入概率性签名带来的 RNG 依赖。
- 诚实边界：ML-DSA-65 签名 3309 字节（HMAC 的 103 倍），只在需要长期留证处开；
  这层不是证书链 PQC——公共 CA 还不签发 ML-DSA 证书，TLS 传输面见前一条。
