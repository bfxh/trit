### Added

- `crates/trit-machines/src/native/text.rs`：NTVM-1 文本汇编/反汇编器，支持注释、
  前后向标签、寄存器/内存/三值常量别名与规范数字目标往返；`examples/native/*.tvm`
  提供 `dot3`、`br3`、`loop_fuel`、`k3_demo` 四个示例。
- `trit-machines native asm FILE | disasm HEX | run FILE [--fuel N] [--mem ADDR=NZP]`：
  文本工具链 CLI，输出 JSON 或规范汇编；`tests/native_cli.rs` 覆盖汇编、反汇编、
  三路分支、燃料耗尽与语法错误。
- `lean/TritFormal/NativeMachine.lean`：补齐 `Fault` / `Status` / `step` / `runFuel`
  与 `run` 语义，证明 `SUM3`/`ADD3`/`MUL3`/`DOT3`、K3 逻辑、`BR3` 三分支、
  越界跳转故障与燃料耗尽。
- `lean/TritFormal/NativeCodec.lean`、`NativeVectors.lean` 与
  `scripts/native_lean_align.py`：规范 tryte 编解码正反证明；Rust 黄金向量生成后由
  Lean `decide` 复核并逐字对齐，接入 `.github/workflows/lean.yml` 与证明域清单。
