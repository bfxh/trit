### Security（KeyRing 接进 tcp 传输：真实同步链路终于能用轮换）

- 新增 `sync::tcp::pull_merge_ring` / `serve_merge_ring`（吃 `Option<&keys::KeyRing>`），
  落在 `sync/tcp/keyring.rs`；旧 `pull_merge_with` / `serve_merge_with`（吃 `Option<&[u8]>`）
  原样保留——环签出来的帧多一行 `KEYID`，老对端会拒收，动旧签名不可接受。
- `KeyRing` 文档补上轮换的三段顺序：① `new(旧).retire(新)` ② `new(新).retire(旧)` ③ `new(新)`。
  退役钥是**只验不签**位，两端同时直切必互拒；第②段就是混合态。
- 新增集测 `tests/rotation_tcp.rs` 3 条：混合态收敛、双端在新钥上收敛、退役窗口关掉后
  旧钥客户端被拒（不静默降级）。

边界：`KEYID` 是线上格式变更，升级顺序仍是「先服务端、后客户端」。

### Added（`trit attest pq sign|verify`：PQ 证词有了运维入口）

- `bin/trit.rs` 加 `attest` 子命令，落 `attest pq sign` / `attest pq verify` 两条：
  `sign` 产双签证词（HMAC-SHA256 + ML-DSA-65）写成纯文本 JSON，`verify` 只凭公钥复核归档层；
  给了 `--psk-hex` 就两层一起验。`-k` 单独落一份公钥 `.hex`，分发/留档用它。
- 新增 `attest::pq::vk_from_hex`（`verifying_key_hex` 的反向），`attest/pq/hex.rs` 放编解码。
  公钥长度不对直接拒，不给「截断也能验」留口子。
- 帮助文本拆到 `bin/trit/help.rs`（`bin/trit.rs` 已顶到 514 行上限）。

### Added（供应链基线：cargo-deny 四门）

- 新增 `deny.toml`：advisories（`yanked = "deny"`）、bans（纯路径通配放行、版本通配拒）、
  licenses（白名单）、sources（只认 crates.io + 自家 `trit-look` 一个 git 源）。
- 新增 `.github/workflows/supply-chain.yml`：PR / main / 每周一定时跑 `cargo deny check`，
  advisory 库会变，没改代码也可能红，这是这门的正常形态。
- 暂不进 `.github/required-checks.txt`：新门先攒稳定度，提到必需时要和分支保护同步改。

边界：`cargo vet` 没做（本机无该二进制，且要人工审每一版依赖的 diff）；这一层给的是
「谁、从哪来、什么许可、有没有已知洞」，不是「每一版源码我都读过」。
