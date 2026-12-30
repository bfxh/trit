# H1 嵌入式底座：no_std tryte GEMV

> 状态：主机与 QEMU 跑通；板级时序未测（2026-12-02）。
> 基线：`trit@d8f01734`。
> 关联：[HARDWARE-H2.md](HARDWARE-H2.md)（RTL 原型）、[`trit-embedded`](../../crates/trit-embedded/src/lib.rs)。

## 1. 结论

`trit-core` 已经能剥到 `no_std + 无 alloc` 的最小面（`value` / `pack` / `quant`），
新的 `trit-embedded` 在 Cortex-M4 上用 5 trits/byte 权重和 243 项查表跑通 384×384 GEMV：

- **QEMU `netduinoplus2`（STM32F405，128 KB SRAM）**：384×384，PASS，`max_abs_err = 1.335e-5`，
  `.bss = 107,496 B`（105.0 KB），`.text = 29,084 B`；
- **主机（x86_64，release，单线程标量）**：384×384 三次 `gemv_us = 22.76 / 23.30 / 24.67`，
  中位 **23.30 µs = 6.328 GMAC/s**，表 **73.1 KB**，建表 6.9–7.6 µs。

这不是「超过 `trit-ops` 的 124 GMAC/s」——那是多线程 + SIMD 的读数。本 H1 是
**MCU 可用的标量 no_std 内核**，只作嵌入式基线，不与桌面内核混比。

## 2. 改了什么

| 文件 | 改动 |
|---|---|
| `crates/trit-core/Cargo.toml` | 新增 `std`（默认）/`alloc` features；serde 改 `default-features = false`，thiserror 同步 |
| `crates/trit-core/src/lib.rs` | `#![cfg_attr(not(feature = "std"), no_std)]`；`extern crate alloc` 只在 `alloc` feature；AST/解析器/拓扑/指纹/并行在 no_std 下不编译 |
| `crates/trit-core/src/value.rs` | `std::fmt`/`std::ops` → `core::fmt`/`core::ops` |
| `crates/trit-core/src/pack.rs` | 新增 `pack_into(&[Ternary], &mut [u8])`（无分配）；`pack`/`unpack`/`Packed5Vec` 拆到 `pack_alloc.rs` 并收进 `alloc` feature |
| `crates/trit-core/src/quant.rs` | `Vec` 路径收进 `alloc`；`f32::round` 换成不依赖 std 的「半值远离零」表达式 |
| `crates/trit-embedded`（新） | `Shape`、`pack_rows_i8`、`build_tables_f32`、`gemv_f32`、`build_tables_q16`、`gemv_q16`；全部用调用方 scratch |
| `crates/trit-embedded/examples/gemv_bench.rs` | 主机基准，输出 CSV 字段 |
| `firmware/qemu-gemv`（新，独立 workspace） | Cortex-M4 裸机：384×384，权重按字节生成，DWT 计时，semihosting 输出 |

## 3. 判据对照

| 计划判据 | 结果 | 证据 |
|---|---|---|
| 两个 no_std target `--no-default-features` 编译通过 | **PASS**（`thumbv7em-none-eabihf`，无 alloc） | `cargo check -p trit-core --no-default-features --target thumbv7em-none-eabihf` |
| 384×384 整数路径与 x86 逐位一致 | **PASS**（pack 测试对拍 `trit-core::pack`） | `cargo test -p trit-embedded` 4/4 |
| f32 路径 `max_abs_err ≤ 2e-5`（对拍朴素内积） | **PASS**（384×384，1.14e-5） | `f32_384x384_matches_naive` |
| QEMU Cortex-M4 实测 cycles/MAC、GMAC/s | **部分**：QEMU 未实现 DWT，`cycles = n/a`；待上板 | 固件输出 |
| scratch RAM：384 列 f32 表 ≤ 96 KB | **PASS**：73.1 KB | 固件 `table_bytes=74844` |
| 384 列 Q16 表 ≤ 64 KB | 未测（Q16 内核有单测，未上板） | `q16_gemv_matches_f32_reference` |

## 4. 读数

### QEMU Cortex-M4（384×384）

```text
qemu-gemv: rows=384 cols=384 gpr=77 table_bytes=74844 weights_bytes=29568 mac=147456 max_err=0.00001335144
qemu-gemv: cycles=n/a (QEMU 未实现 DWT)
qemu-gemv: PASS
```

`size`：

```text
   text    data     bss     dec     hex filename
  29084       0  107496  136580   21584 qemu-gemv
```

无 alloc 链接：`trit-core` 不带 `alloc` feature 时，`pack`/`unpack`/`Packed5Vec` 不参与编译，
固件不需要 `#[global_allocator]`。

### 主机（x86_64，release，单线程）

```text
rows=384,cols=384,gpr=77,table_kb=73.1,pack_us=348.5,build_us=7.6,gemv_us=22.76,gmac_per_s=6.480,checksum=55.724606
rows=384,cols=384,gpr=77,table_kb=73.1,pack_us=351.7,build_us=7.0,gemv_us=23.30,gmac_per_s=6.328,checksum=55.724606
rows=384,cols=384,gpr=77,table_kb=73.1,pack_us=392.2,build_us=6.9,gemv_us=24.67,gmac_per_s=5.977,checksum=55.724606
```

中位：`gemv_us = 23.30`，`gmac_per_s = 6.328`。

## 5. 负结果与限制（必须保留）

1. **QEMU 不模拟 DWT CYCCNT**，`cycles` 读数恒 0。H1 的 cycles/MAC 只能等真实板；
   QEMU 只证明「算得对、塞得进 128 KB」，不证明速度。
2. **M4 的 128 KB 已用 105 KB**，只剩约 22 KB 给栈与中断；384×384 的 f32 表没有双缓冲空间。
   真实模型若超过 384 列，M4 会溢出，选型门 G1 建议直接上 M7（512 KB）。
3. **no_std 目前只覆盖 `value` / `pack` / `quant`**，AST、解析器、拓扑、指纹、并行仍是 std-only。
   这是分阶段收口，不是全量 no_std；`trit-codec` 的库层去 std 留到 H1-b。
4. **主机标量 6.3 GMAC/s 不是性能承诺**：它是单线程、无 SIMD、无分块的 MCU 基线；
   与 README 的 124.4 GMAC/s 不可直接比较。
5. `quant.rs` 的 `.round()` 换成「半值远离零」的内联表达式（`f32` 方法在 core 不可用）；
   现有 105 个 `trit-core` 单测通过，但浮点边界行为需在后续差分测试里继续盯。

## 6. 复算命令

```bash
# 1) no_std 编译（无 alloc）
cargo check -p trit-core --no-default-features --target thumbv7em-none-eabihf

# 2) 内核单测（主机）
cargo test -p trit-core
cargo test -p trit-embedded

# 3) 主机基准
cargo run -p trit-embedded --example gemv_bench --release -- 384 384 300

# 4) QEMU Cortex-M4
cd firmware/qemu-gemv
cargo build --release
qemu-system-arm -M netduinoplus2 -semihosting \
  -kernel target/thumbv7em-none-eabihf/release/qemu-gemv -nographic
```

## 7. 下一步（H1-b）

- 板级：NUCLEO-F446RE / STM32F407 Discovery 上跑同一固件，读 DWT cycles/MAC；
- 若 384 列超出 M4 预算，H1-b 增加「拆表 36 项」路径（`build_tables_split`），报性能降幅；
- `trit-codec` 库层去 std（`sop` 的 HashMap 换 BTreeMap 或 feature gate）；
- `trit-ops` 拆 `trit-ops-kernel`（no_std、无 SIMD、无 unsafe），供嵌入式复用更多内核。
