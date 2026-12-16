# 互操作 conformance runner

独立 Cargo workspace。原有 profile 独立实现 `interop/spec/v0.md`；只有新增的 bulk profile 依赖实际 `trit-core`，用来比较 Lean 的视图和主库的读数。

## 运行

```bash
cd interop/runner
cargo run --release
# 或指定向量目录
cargo run --release -- --vectors ../vectors
```

默认读取 `../vectors`；输出每个文件的通过数/总数和总计。任何失败都会打印 vector `id` 与期望/实际，并以退出码 `1` 结束。

## 覆盖

- `k3` / `k3_bitplane`
- `kgate`
- `pack5`
- `belnap4` / `belnap4_bitplane`
- `bulk`（bitplane）：`view` 逐元素调用 `TriVec::get`，越界调用 `try_get`；输入约定及复算命令见[细化文档](../../docs/specs/TRIVEC-REFINEMENT.md)。

## 边界

- bulk 三方检查：Rust 结果、手工规则得到的 golden、Lean 记录必须一致。仅比较两份文本无法发现两边同步篡改成错值。
- 该 crate 是独立 workspace，不进入主 Cargo 工作区，由 `conformance` workflow 独立运行。
