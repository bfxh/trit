# 同步运维手册（`trit-immune sync`）

> 面向运维的一句话版：**主库 `serve` 常驻，边缘机 `delta --watch` 跟着走；要双向合并才用 `pull`。**
> 代码位置：`crates/trit-immune/src/sync/tcp/`（传输）、`crates/trit-immune/src/sync/frame.rs`（帧）、
> `crates/trit-immune/src/bin/trit/sync.rs`（CLI）。

## 1. 三种角色

| 子命令 | 语义 | 谁会写账本 |
|---|---|---|
| `serve` | 对端常驻：收帧、合并、回帧 | 收 v1 全量帧时会写（adopt）；收 v2 增量帧**只读** |
| `pull` | 双向合并：两边互相补齐 | 两边都写 |
| `delta` | 只拉不推：只把对端缺的尾巴拿回来 | 只有本机写 |

判据不是「哪个更快」，而是**谁来负责这份账本**：主库要收别人的条目就用 `serve` + `pull`；
只读副本用 `serve` + `delta`。

## 2. 常用命令

```bash
# 主库：密钥环认证 + 有界并发（最多 4 条连接同时在飞，合并段仍串行）
trit-immune sync serve 0.0.0.0:47000 --ring-file ring.txt --threads 4

# 边缘机：每 60s 拉一次差集，协议错误就停（退出码 3），连接类错误继续等
trit-immune sync delta 10.0.0.5:47000 --ring-file ring.txt --watch --interval 60

# 一次性补齐 / 双向合并
trit-immune sync delta 10.0.0.5:47000 --psk-file psk.hex
trit-immune sync pull  10.0.0.5:47000 --psk-file psk.hex --retry 5

# 只处理一个连接就退出（排障用）
trit-immune sync serve 127.0.0.1:47000 --once
```

`-f` 指定账本（默认当前目录 `repo.tritj`）。`--psk-hex` 与 `--ring-file` 只能二选一，同时给会直接报错。

## 3. 认证三档与环文件

- **明文**（不给凭据）：只用于内网或回环，帧不做完整性校验。
- **单 PSK**（`--psk-hex/--psk-file`）：HMAC-SHA256，密钥下限 32 字节；换钥期间旧帧会验不过。
- **密钥环**（`--ring-file`）：帧里带 `KEYID\t<16 位 hex>`（`SHA-256("trit-immune/psk-id/v1" ‖ key)` 前 8 字节，
  公开不可逆），验签按 id 选钥，所以退役钥签的旧帧仍验得过 —— 这是不停机轮换的前提。

环文件是纯文本，一行一把钥：

```
# primary 恰一行，retired 任意行
primary 6f1c…（64 位 hex）
retired 9a3d…（旧钥，只验不签）
```

`primary` 只用来签，`retired` 只用来验。改完要重启 `serve`（环文件在启动时读入）。

## 4. 帧版本与水位

帧头两种：`trit-immune-log v1`（全量）与 `trit-immune-log v2`（带水位）。v2 在 `WRITER` 行后面带若干行

```
HAVE	<写者>:<条数>
```

含义是「我这边有该写者的前 n 条」。服务端据此只回差集；只报水位不带动条目就是探针（`delta` 的第一帧）。
**水位用条数而不是 HLC**：HLC 的 `counter` 同毫秒递增、换毫秒归零，不是随写者单调的量；而每个写者的条目
在任一副本里都是前缀（整份传输、合并取并集、只往尾上加），所以「前 n 条」在任何副本里是同一批。

兼容行为：

- 对端只认 v1（老版本 `serve`）→ 会回一份全量规范日志，`delta` 照样合得对，只是白跑带宽。
- 对端不认 v2 帧头 → 直接断连，改用 `pull`。
- `HAVE` 行在 HMAC 覆盖范围内（`src/sync/keys.rs` 的 `sign_frame`），改水位必然 `HMAC 校验失败`。

## 5. PSK 轮换（三段，别跳）

单钥直切会让两端互拒，因为帧里没说自己用的哪把钥（那正是 `KeyRing` 要解决的问题）。有环之后按三段走：

1. **两端都进混合态**：本端 `new(旧).retire(新)`，对端 `new(新).retire(旧)` —— 谁先切都能收敛。
2. **观察一个窗口**：日志里不再出现 `密钥 id 不在环上`，且 `--retry` 用尽的红灯消失。
3. **收尾**：两端都改成 `new(新)`，把旧钥从 `retired` 删掉；旧钥从此再也验不过，等于吊销。

轮换期间 `delta` 不受影响：水位与认证是正交的两层，`KEYID`/`HAVE` 各自在帧里有固定位置。

## 6. 排障表

| 现象 | 退出码 | 多半是 | 先看哪里 |
|---|---|---|---|
| `HMAC 校验失败` | 3 | 两端 PSK/环不一致 | 两边环文件 `primary` 是否同一把 |
| `密钥 id 不在环上：…` | 3 | 对端用了本端没登记的钥 | 该 `KEYID` 是否该进 `retired` |
| `adopt 拒绝` / 「日志比本机短」 | 3 | 对端回了更短的日志（空账本、被截断、`-f` 指错） | 对端账本行数与 `-f` 路径 |
| 每轮都搬整份日志 | 0 | 对端不认 v2 | 对端版本；或直接改用 `pull` |
| 连接被拒 / 超时 | 1 | 主库没起、端口错、防火墙 | 主库进程与监听地址 |
| 第二轮还是搬条目 | 0 | 水位没生效（对端走的是 v1 分支） | 对端 `serve` 报的帧版本 |

退出码约定：`0` 成功；`1` 运行期失败（含 `--retry` 用尽）；`3` 不可重试（协议/验签/adopt 拒绝）。
退出码 `3` 的处置见 §6 排障表最后一行：换钥、换地址、换 `-f`，同一请求重发只会再得一次 `3`。

## 7. 边界（别指望这些）

- `delta` **只拉不推**：服务端不会因为收到你的帧而写账本。要推就用 `pull`。
- 水位只比条数、不校验内容：两边同条数但内容不同（只有 PSK 被攻破才可能）这一层看不出来，靠 `adopt`
  的单调性守卫与合并重放兜底。
- `--watch` 不做 SIGINT 优雅退出：每轮结束账本已落盘，杀掉进程不会留半截状态，但也不会打完收尾日志。
- 不做压缩、不做去重：日志只增，「前缀」性质靠这个成立。
- 并发只在连接维度有界（`--threads N`）；合并段仍是串行（账本单写者）。

## 8. 相关测试

- `crates/trit-immune/tests/delta_sync.rs`：只发尾巴、第二轮 0 条、只拉不推、与全量 `pull` 收敛成同一份。
- `crates/trit-immune/tests/delta_auth.rs`：密钥环下增量仍只发尾巴；`HAVE` 数字被改后验签失败（`HMAC 校验失败`）。
- `crates/trit-immune/tests/delta_parallel.rs`：三个客户端同时拉（`--threads` 有界并发），各拉两轮收敛，
  服务端账本逐字节不变。
- `crates/trit-immune/tests/rotation_tcp.rs`：轮换混合态下两端仍收敛。