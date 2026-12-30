# CLI 并发写锁

状态：**已实现**。`trit-wspace` 的写命令在分发前对 `--out` / `--log` 路径加
advisory 锁文件，防止多进程同时读-改-写同一工件造成覆盖（lost update）。`atomic_write`
仍然负责“不半写”，两者分工不同。

## 1. 锁协议

- 锁文件是 `<target>.lock`（与目标同目录），以读+写方式打开后用
  [`File::try_lock`](../../crates/trit-wspace/src/cli/lock.rs)（Rust 1.89 稳定）加
  操作系统锁：Windows 走 `LockFileEx`，POSIX 走 `flock`。锁跟着**打开的句柄**走，
  进程退出或被 kill 都由内核释放，不需要任何计时器来判断持有者死活。
- 内容：`pid=<pid>\nunix_ms=<millis>\n`，只在拿到锁后写一次，纯诊断，不参与互斥判定。
- 获取顺序按路径字典序，多个锁（`--out` + `--log`）不会互相死锁。
- 默认等待 2 秒（`TRIT_LOCK_WAIT_MS` 环境变量可调），每 50 ms 重试；超时报
  `FAIL ... 被另一个进程锁定（pid=...）：等待 N ms 超时`，不写任何输出。
  Windows 上排他锁会挡住别的句柄读这个文件，取不到记录时如实报
  `（持有者未知）`，不猜持有者。
- `Drop` 只 `unlock`，**不删锁文件**：删了再建会让「打开→加锁」两步之间出现空窗，
  两个写者各自锁住不同的 inode，互斥直接失效。留下的 `.lock` 是空的会合点，
  不是残留的锁。
- 相对路径先经 `std::path::absolute` 归一，避免 `a.wsp` 与 `./a.wsp` 锁不同文件。

## 2. 覆盖范围

`cli::run` 在命令分发前扫描 `--out` / `--log` 并获取锁，覆盖整个读-改-写周期：

- 单工件输出：`patch`、`apply-candidate`、`rebase`、`transplant`、`dare-drop`、
  `repair`、`merge`、`task-*`、`unpack-artifact`、`join-artifact` 等；
- 目录输出：`split-artifact` / `shard` 等锁 `<dir>.lock`（父目录），同一目录的
  并发写同样被串行化；
- 审计日志：`--log` 也加锁，避免两个进程追加同一 JSONL 交错。

没有 `--out` / `--log` 的只读命令不加锁；读取不被阻塞（advisory 锁不阻止读）。

## 3. 真实读数

2026-12-02 在 Windows（10.0.28000）改用操作系统锁后复测，工件是 `arch 3 2` 的
wsp1（`out.wsp` 91 字节）：

- 5 个并发 `patch` 写同一 `--out`：**5/5 成功**（锁把它们串行化），`out.wsp` 存在且
  `read` 可解析，5 个 `--log` 各 1 条。`--out`/`--log` 的 6 个 `.lock` 留在原地，
  但都已释放——**「无残留」不再是判据**，判据是「别的进程能再拿到独占锁」。
- 外部进程持锁（Python `msvcrt.locking` 持有 `out.wsp.lock`）时，
  `TRIT_LOCK_WAIT_MS=100` 的 `patch`：`exit=1`、117 ms、`out.wsp` 未被写出，
  stderr：`FAIL ... 被另一个进程锁定（持有者未知）：等待 100 ms 超时（锁文件 ...）`。
- 释放句柄后同一条 `patch`：`exit=0`，`out.wsp` 91 字节。
- 回归：`cargo test -p trit-wspace --test lock` **5/5**。其中
  `live_lock_is_not_stolen_by_age` 把锁文件 mtime 推到 1200 s（超过旧的 10 分钟
  stale 阈值）再持锁写入 —— 新实现仍然挡住（旧实现在这里会删锁并放行，两个写者
  同时读-改-写同一工件）；`aged_lock_without_holder_is_acquirable` 说明没有持有者
  的旧锁不需要任何回收步骤就能直接拿到。

## 4. 边界（未证栏）

- **advisory**：只约束走 CLI `run` 的写入；库调用、mmap、外部编辑器直接写文件
  不会被阻止。
- MCP 工具未接锁：MCP 是单进程多会话，写路径仍只有 `atomic_write`，并发会话
  写同一工件没有这把锁。
- 跨主机 / NFS / 某些网络文件系统上 `flock` 的互斥语义不被保证（Windows SMB 上的
  `LockFileEx` 由服务端强制）。
- Windows 上锁被持有期间读不到持有者记录，超时报错只能写「持有者未知」；崩溃后
  锁已由内核释放，此时读同一个文件能看到上一次持有者的 pid。
- `.lock` 文件不会被删除，所以工件目录里会看到它们。写进 git 跟踪目录时是未跟踪
  噪声（`Cargo.lock` 之类同名规则不要顺手加进 `.gitignore`）。
- `std::path::absolute` 不解析 `..` / symlink，指向同一 inode 的别名路径仍可能
  锁不同文件。
