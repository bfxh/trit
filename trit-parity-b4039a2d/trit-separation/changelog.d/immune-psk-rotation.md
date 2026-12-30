### Security（trit-immune 帧认证：PSK 可轮换，帧里点名密钥）

- 新增 `sync::keys::KeyRing`：一把主钥 + 若干退役钥；`retire` 把旧钥放进环里继续验旧帧。
- 签名帧多一行 `KEYID\t<16 位 hex>`，值是密钥指纹（`SHA-256("trit-immune/psk-id/v1" ‖ key)`
  前 8 字节）；`KEYID` 覆盖在 HMAC 里，改它必然验不过。
- 验证有 id 就只认那一把（找不到直接拒），没 id 的老帧按“主钥 → 退役钥”顺序试，
  过渡期双向可验；旧 `sign_frame` / `verify_frame` 行为不变。
- 测试 5 条：带 id 可验、退役钥帧仍可验、改 KEYID 被 HMAC 拒、未知 id 拒、短钥进不了环。

边界：帧格式仍是 v1 头。老代码只认第 3 行 AUTH，收到带 KEYID 的新帧会直接拒——
所以轮换要求两端都升级到本版；升级顺序是先换验证端（能收旧帧），再切签名端。
