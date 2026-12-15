### Added（`trit sync pull --retry N`：部署窗口不再一次就失败，且不再盲重试）

- `pull` 此前一次就完事：对端重启 → `ConnectionRefused` → 直接失败，运维只能在外面套
  `while` 循环。而套了循环就分不清「网络还没起来（该等）」和「钥不对（等到天亮也没用）」。
- 新增 `bin/trit/sync/retry.rs`：`--retry N` 在进程内退避重试，0.5s 起翻倍、封顶 5s
  （`BASE_MS`/`CAP_MS` 两个常量，重试总数由 `--retry` 管，不靠延时堆）。
- **按错误种类决定要不要重试**：连接类（refused / reset / aborted / broken pipe / timed out /
  would-block / EOF / addr-in-use / not-connected / host-unreachable）才重试；
  `InvalidData` 一律不重试——那是帧头不对、HMAC 不验、adopt 拒采纳，同一条链路再试结果一样。
- 不可重试错误直接**退出码 3**（可重试耗尽仍是 1）：外层脚本据此别再把「钥不对」当网络抖动
  重试，把它当需要人看的告警。`serve` 不吃 `--retry`（会报未知参数，符合预期）。
- `pull` 与 `explain` 从 `sync.rs` 拆到 `bin/trit/sync/pull.rs`（那一支已顶到 257 行上限）。
- 新增六条单测：分类表、验签错误只试一次、重试次数正好 `1+N`、第三次成功、退避翻倍与封顶
  （含 `attempt=40` 不移位溢出）、`--retry` 剥离与缺值报错。

边界：退避是**同步 sleep**，不引入 runtime；想并发拉多台得自己起进程，`pull` 仍是单点单次。
