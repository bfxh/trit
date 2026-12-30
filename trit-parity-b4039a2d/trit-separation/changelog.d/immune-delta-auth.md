### Fixed（增量帧与帧认证的行号假设：`HAVE` 必须在 HMAC 覆盖内，且认证后仍只发尾巴）

`KeyRing::sign_frame` 把 `KEYID` 插在 `WRITER` 之后、`AUTH` 再插在它之后，`verify_frame`
则按「第 3 行是 `KEYID`、第 4 行是 `AUTH`」定位。v1 帧只有「头 + `WRITER` + 条目」，
这个行号假设成立；v2 多出 `HAVE` 水位行以后，只要签名时的插入点算错一行，验签就会
在错的偏移上取 `AUTH`——不报错、悄悄验错帧。

这次把这条性质钉成测试（`tests/delta_auth.rs`）：

- `delta_sends_only_the_tail_under_key_ring`：密钥环模式下跑两轮增量——第一轮只搬 4 条尾巴，
  第二轮必须 0 条，拉完与主库逐字节一致。等于把「认证 + 水位」的组合路径走一遍，
  而不是只测 `Mode::Open`。
- `have_line_is_covered_by_the_hmac`：拿真日志编一个 v2 帧、用环签好，验签通过且水位还在；
  再把 `HAVE\t<写者>:<条数>` 的条数 +1，必须 `HMAC 校验失败`。这条是安全性质：
  水位若不在 HMAC 里，对端只要改一个数字就能让服务端少发条目、把本机日志永久卡在旧水位。

边界：这两条测的是「认证层不动帧语义」，不测轮换窗口——退役钥验旧帧的收敛在
`tests/rotation_tcp.rs`，那边走的是 v1 全量路径。
