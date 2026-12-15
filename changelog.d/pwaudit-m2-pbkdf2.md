### Added（口令审计 M2：PBKDF2-HMAC 接进慢哈希——passlib 三 ident）

- 新增 `crates/pwaudit/src/kdf/pbkdf2.rs`：认 passlib 的 `$pbkdf2$`（HMAC-SHA1）、`$pbkdf2-sha256$`、`$pbkdf2-sha512$`；盐与标签是 adapted base64（标准字母表，`+` 写成 `.`，无填充），按 PHC 的 base64 解会错在含 `+` 的盐上。
- `Scheme::Pbkdf2 { prf, rounds, salt, tag }`：判定走 `Scheme::matches` 唯一入口；成本单位 `rounds × 块数`；`params_json` = `{"family":"pbkdf2-sha256","rounds":N}`；`mem_bytes` = 0；族名 `pbkdf2-sha1` / `pbkdf2-sha256` / `pbkdf2-sha512`，清单族列写 `pbkdf2` 也认。
- `Scheme::parse` 与 `parse_phc` / `parse_scrypt` 从 `kdf/mod.rs` 搬到新文件 `kdf/parse.rs`（mod.rs 276 → 192 行）；`calib.rs` 的单测搬到 `calib_tests.rs`（为 `pbkdf2` 三格标定腾行数）；`module_budget` / `test_surface` 台账已 `--update`。
- 标定：`kdf_calib` 多一个 `pbkdf2` 数组（sha1 / sha256 / sha512 按 `Prf::index()`），每个 PRF 量 1000 轮的实例得 ns/轮。
- 参考向量六条由 passlib 生成、`hashlib.pbkdf2_hmac` 逐字节复核（两条带 `.` 的 ab64）；另加成本单位、族名不匹配与形状拒绝用例。
- 读数（§10.24）：四条目标各 29 次尝试命中，实测 ms/次 1.38 / 3.07 / 1.86 / 29.24，`est_ms` 1.51 / 3.19 / 1.86 / 31.35，估计/实测 1.00–1.10×（复跑三次同范围，方向偏保守）；25 000 轮 `--max-cost-ms 5` 记 `Unknown(cost_over_cap)`、`tries=0`。
- `scripts/pwaudit_replay.py` 认 `$pbkdf2…$`（`hashlib.pbkdf2_hmac` 重算）：四条合跑 `复核 4 条，失败 0 条`；改错明文立即 `[FAIL]`，不是 SKIP。
- 边界：Django 的 `pbkdf2_sha256$…`、LDAP 的 `{PBKDF2-SHA256}` 前缀、`$6$` 等其它 crypt(3) 变体仍 `Unknown`。
