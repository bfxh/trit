### Fixed（口令审计 M2：argon2 的 ETA 标定口径）

- 标定从 `kdf/mod.rs` 拆到 `kdf/calib.rs`。bcrypt / scrypt 仍是一个「ns/成本单位」，scrypt 的标定实例改成沿用目标自己的 `r`、`p`（`r=1` 的访存形状和真实目标差太远），只把 `ln` 压到 12 以内。
- argon2 改成按 `m` 分档解两个点：对清单里出现的每个 `m` 量 `t=1` 与 `t=2`，解 `T1=F+m·c`、`T2=F+2m·c`，得到每次调用的固定开销 `F`（分配 + 清零，64 MiB 约 20 ms）与单位成本 `c`，估计 = `F + m·t·c`。最多 4 档，超出取最近档；噪声导致 `T2 ≤ T1` 时退化成无固定开销。
- 台账 meta 的 `kdf_calib.argon2` 从标量变成一个按 `m` 升序的数组（`{m, fixed_ms, ns}`），旧台账仍可读（只多一个字段形状），ETA 可复算。
- 读数：6 条清单的 `est/实测` 从 argon2 的 4.92× / 2.98× 收到 0.99× / 0.91×，bcrypt / scrypt 在 1.06–1.09×；六条全部落在 ±10% 内（`docs/security/PWAUDIT-READINGS.md` §10.2–10.3）。
- `--max-cost-ms 5` 不再误拒 argon2id 4 MiB（旧口径估 19.6 ms、实测 4.2 ms），该档现在 3 命中 / 3 拒绝（§10.5）。
- 新增 `kdf/calib.rs` 的 5 条单测（档位精确命中、离网格取最近档、固定开销不按单位重复计、空表退化、meta JSON 形状）；`god_object_surface` 与 `module_budget` 台账随迁移更新（`Calib` 从 `mod.rs` 迁到 `calib.rs`，新增 `Argon2Tier`）。
