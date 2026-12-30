### Fixed（trit-immune：accept 出错退避，监听循环不再忙等）

- `conn/listen.rs` 原来把每个 `Err` 当"没连接"直接重试。`EMFILE`/`ENFILE`（fd 耗尽）会让 `accept` 连续返回 `Err`，监听线程于是变成 100% CPU 的忙等——已经不能接连接了，还在把一个核烧满、把日志刷爆，反而更难恢复。现在 `Err` 一律先退避 20ms 再重试。
- `Ok` 路径抽成 `spawn_one`：`admit` 占位 → 设读写超时 → `Builder::spawn`；线程起不来就把并发位还回去（`account`），与 #1352 的语义一致，占位/还位对称由用例守住。
- 新文件 `listen_tests.rs`（49 行）：`accept_error_backs_off_instead_of_spinning` 用假 accept 连给两个 `Err`，断言退避常量有下限且总耗时 ≥ 2×退避（退避为零即忙等，直接红）；`account_keeps_the_slot_balance` 钉住成功起的线程自己还位、失败的立刻还位。该文件在 ASan 的 `--lib server::` 步骤里自动被覆盖。
- 变异 +1：`immune: accept 出错不退避（忙等）`（`Duration::from_millis(20)` → `Duration::ZERO`）；旧的「线程起不来不归还并发位」锚点跟到 `account` 的新写法。
