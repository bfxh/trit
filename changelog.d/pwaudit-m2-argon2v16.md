### Added（口令审计 M2：argon2 v=16 接进慢哈希）

- 新增 `crates/pwaudit/src/kdf/argon2_phc.rs`：argon2 的 PHC 解析从 `mod.rs` 搬出来，并多认一个版本 `v=16`（1.0）。1.0 与 1.3 的差别只有两处，任一处理按 1.3 猜都不会报错、只出错标签：H_0 里的版本字（`0x10` / `0x13`），以及后续 pass 的写入语义（1.0 一律覆盖，1.3 在 `pass > 0` 时 XOR 旧值）。
- `kdf::argon2::Params` 增 `version` 字段，`Scheme::Argon2` 同步带版本；省略 `v=` 仍按 1.3 算，`v=16`/`v=19` 之外的版本号一律 `unsupported_version`，不猜。
- 台账 `kdf` 里 1.0 多一个 `"v":16`，1.3 形状不变；`cost_units` / `mem_bytes` 与版本无关，ETA 口径不动。
- 参考向量四条（`argon2id m=64,t=2,p=1`、`argon2id m=256,t=3,p=2`、`argon2i`、`argon2d`）来自 `argon2-cffi` 的 `hash_secret_raw(version=16)`；另加两条守门单测：同参数换版本必须算出不同标签、`v=16` 与 `v=19` 的 PHC 串都命中同一口令。
- 端到端：同一口令同一参数下 `$argon2id$v=16$…` 实测 4.30 ms/次、`est_ms` 4.09（0.95×）；`v=19` 4.16 ms（0.98×），两条互不串（`docs/security/PWAUDIT-READINGS.md` §10.9）。
- 边界收窄：两份文档的未证栏把「argon2 v=16」从「不做」挪到「已接」，剩下的只有 PBKDF2 族与其它 crypt(3) 变体。
