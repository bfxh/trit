### Added（口令审计 M2：crypt(3) 的 `$7$` 接进慢哈希）

- 新增 `crates/pwaudit/src/kdf/crypt7.rs`：解析 `$7$<11 字符参数><盐>$<43 字符标签>`。三处与 PHC 不同，都按本机 `crypt(3)` 实测反推、再用 `hashlib.scrypt` 逐字节复核：参数与盐在同一字段；参数（`logN` + `r` + `p`）与标签是 6 bit 小端打包；**盐是明文字节，不做 base64**。
- `Scheme::parse` 多认一个前缀：`$7$` 归一成 `Scheme::Scrypt{log_n,r,p,salt,tag}`，判定仍走 `Scheme::matches` 唯一入口，`cost_units` 仍是 `N·r·p`，`params_json` 形状不变（`family=scrypt`）。
- 参考向量四条（ln=14/10/12/8，含 `r=4,p=2` 与带 `.` `/` 的盐），全部由 libcrypt 生成、`hashlib.scrypt` 复核；另加形状拒绝用例（缺标签、盐为空、标签非 32 字节、字符出表、参数段 10 字符、族名标成 bcrypt）。
- `scripts/pwaudit_replay.py` 认 `$7$`：用 `hashlib.scrypt` 重算标签再比，不再退化成 SKIP。端到端两条目标 61 次尝试命中，`elapsed_ms/tries` 实测 30.61 ms / 1.84 ms，`est_ms` 33.75 / 2.11，估计/实测 1.10× / 1.15×（`docs/security/PWAUDIT-READINGS.md` §10.8）。
- 边界收窄：`docs/security/PWAUDIT.md` 与 `PWAUDIT-READINGS.md` 的未证栏把 `$7$` 从「不做」挪到「已接」，剩下的仍是 argon2 v=16、PBKDF2 族与其它 crypt(3) 变体。
