### Security（trit-immune 帧认证：手写 SHA-256/HMAC 换成 RustCrypto，PSK 加 32 字节下限）

- `auth.rs` 不再手写原语：SHA-256 / HMAC-SHA256 改用 `sha2` / `hmac`，常量时间比较改用
  `subtle::ConstantTimeEq`；公共接口（`Sha256`、`sha256`、`hmac_sha256`、`hex`、`ct_eq`）
  不变，FIPS 180-4 与 RFC 4231 官方向量继续逐一对拍——换实现不换语义。
- `hmac` 开 `zeroize` feature：MAC 状态在 drop 时清零，密钥展开不留在堆上等 GC。
- 新增 `auth::MIN_PSK_BYTES = 32` 与 `auth::check_psk`：Grover 把对称搜索从 2^n 降到
  2^(n/2)，256 位密钥才留 128 位余量；短钥在 `sign_frame` 与 `verify_frame` 两侧都直接
  `Err("PSK 太短…")`，不截断、不补零、不静默降级。
- `sync` 侧补两条测试：签名/验签双拦短钥、篡改 AUTH 行与错钥必拒；`auth` 侧补下限与
  常量时间比较的长度语义。
- 诚实边界：PSK 仍是**对称**模型，泄漏即历史帧可伪造；要"泄漏后旧证词仍可信"得上
  ML-DSA 归档签名（另见 `attest::attest_pq`）。
