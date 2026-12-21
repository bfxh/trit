### Added

- `crates/trit-machines/src/native/`：NTVM-1 原生三值向量执行模型（实验层，`publish = false`）：
  81-lane 平衡三位平面寄存器、K3/F₃ 原生指令、`DOT3`/`SUM3` 归约、`BR3` 三路分支、
  5-trit tryte 编码与 fail-closed 运行时；8 个单元测试覆盖编码与语义对照。
- `lean/TritFormal/NativeMachine.lean`：NTVM-1 形式模型与 `native_dot_separation`
  定理，把原生 `DOT3` 接到加权 F₃ 线性式的二进制查询下界。
- `crates/trit-machines/benches/native.rs`：与解释型布尔双轨 VM 的同输入同输出对比：
  `k3_chain` 指令数 101 vs 321、字节 202 vs 1284、连续 5 轮中位时间约 400 vs 710 ns（1.76×）；
  `golay_syndrome` 141 vs 666 步、282 vs 2664 字节、约 924 vs 1664 ns（1.80×）；
  对直接编译的 Rust 标量参考仍为约 0.41× / 0.49×，边界见
  `docs/research/TRIT-NATIVE-MACHINE.md`。
