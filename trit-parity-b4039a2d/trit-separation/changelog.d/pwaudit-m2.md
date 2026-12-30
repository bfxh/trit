### Added（口令审计 M2：慢哈希 bcrypt / scrypt / argon2 接进审计闭环）

- `crates/pwaudit/src/kdf/`：零依赖实现 bcrypt（Blowfish/Eksblowfish）、scrypt（PBKDF2-HMAC-SHA256 + ROMix）、argon2 d/i/id（BLAKE2b 核）。清单一行从「算法 + 十六进制」扩成「方案」：快哈希仍是 `Fast{algo,hex}`，慢哈希带盐与参数（`Bcrypt{cost,salt,tag}` / `Scrypt{log_n,r,p,salt,tag}` / `Argon2{variant,m_kib,t,p,salt,tag}`），PHC 串（`$2a$/$2b$/$2y$`、`$scrypt$ln=..`、`$argon2id$v=19$m=..`）由 `Scheme::parse` 解析。
- 判定与成本分家：`Scheme::matches` 是唯一判定入口；`cost_units()`（`2^cost` / `N·r·p` / `m·t`）只喂每族启动标定 → `est_ms`，用于 ETA、`--max-cost-ms` 闸门与内存预算，不参与判定。
- 新开关 `--max-cost-ms N`（0=不设）：单候选估计超限记 `Unknown(cost_over_cap)`、`tries=0`，不在跑到一半时停。`--max-ram-mb` 的峰值估算加上每线程 KDF 峰值（argon2 的 `m` 算进来）。
- 台账新增 `kdf` / `family` / `est_ms`，meta 新增 `max_cost_ms` 与 `kdf_calib`；`scripts/pwaudit_replay.py --targets` 用另一套实现（pycryptodome / hashlib / argon2-cffi）重算慢哈希 tag，缺库记 SKIP 不算通过。
- 判据 J8（成本口径与闸门）/ J9（慢哈希可复算）/ J10（PHC 参数不猜）。
- 读数：bcrypt cost 5→10 实测 31.1×、scrypt ln 10→14 17.5×，与 `2^cost`、`2^ln` 同向；`est_ms` 对 bcrypt/scrypt 在 ±25% 内，对 argon2 偏保守 3–5×（标定用最小实例），已写进 `docs/security/PWAUDIT-READINGS.md` §10。
- 参考向量全部来自 Python ground truth（bcrypt 完整串、scrypt RFC 7914 §12、argon2 三变体、BLAKE2b 三例）；`P/S` 表由 `scripts/pwaudit_pi_tables.py` 从 π 的十六进制展开重算并逐字对账（1042 字）。
- 为过模块预算拆出 `src/opt.rs`、`src/targets.rs`；`cli.rs` 109 行、`main.rs` 594 行。`god_object_surface` 登记新增 15 条，`mutation_check --pkg pwaudit` 7/7。
