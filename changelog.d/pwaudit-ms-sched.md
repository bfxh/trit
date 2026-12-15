### Added（口令审计：毫秒预算调度 + Django/LDAP 两种 PBKDF2 外壳）

- 新增 `crates/pwaudit/src/sched.rs` 与 `--budget-ms B`：静态等估计毫秒配额。`c_t` 慢哈希取 `kdf_calib` 的 `est_ms`、快哈希取实测单次 `matches` 的 `fast_try_ns`；`N` = 会跑的目标数（解析失败与 `--max-cost-ms` 闸掉的不计）；每目标配额 `floor((B/N)/c_t)`，再以 `--budget-tries` 封顶；耗尽记 `not_within_budget` + `budget_hit="ms"`。meta 增 `budget_ms`、`fast_try_ns` 两字段。
- `crates/pwaudit/src/kdf/pbkdf2.rs` 增两种外壳（内部仍落 `Scheme::Pbkdf2`）：Django `pbkdf2_sha256$…` / `pbkdf2_sha1$…`（盐为 UTF-8 原文、标签是带 `=` 填充的标准 base64），LDAP `{PBKDF2-SHA256|SHA512|SHA1|}` + `<rounds>$<ab64 盐>$<ab64 标签>`（`{PBKDF2}` 是 SHA-1）。`parse.rs` 增非 `$` 开头的外壳分发，族名归一（小写、`_`→`-`、去 `{}`）。
- `pbkdf2.rs` 的单测搬到 `pbkdf2_tests.rs`（腾行数预算）；新增 Django 4 条与 LDAP 4 条向量（passlib 生成、`hashlib.pbkdf2_hmac` 复核）及形状/族名反例。
- `scripts/pwaudit_replay.py` 认 Django 与 LDAP 外壳（`hashlib.pbkdf2_hmac` 重算，self-test 25/25）；登记 7 条 pwaudit 新变异 + 2 条 replay 变异；`module_budget` / `test_surface` 台账已 `--update`。
- 读数（§10.25）：五条 1000 轮别名目标 8 次尝试全命中；replay `复核 5 条，失败 0 条`。
- 读数（§10.26）：4 慢 + 8 快合成混合语料 5 seed：B=600 ms 时等 tries 命中 0 → 等 ms 命中 9，B=2000 ms 时 4 → 11；快哈希单价只算哈希核，比完整管线低估约 1.3×；剩余份额不重分配，同 `--jobs 4` 除 `elapsed_ms` 外逐字段一致。
- 边界：`$6$`（sha512crypt）等其它 crypt(3) 变体仍 `Unknown`；`--budget-ms` 与 `--time-limit-ms` 同属运行时预算，不承诺 J2 逐字节复现。
