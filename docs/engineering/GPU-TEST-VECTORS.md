# GPU 测试向量门

`crosscheck` 的 n=12 穷举路径有一个可选的精确 GPU 后端。它只接管纯三值、
变量数 10–12、无 constraints、无 binary 变量的 `count_exhaustive`，其余一律回退
CPU。后端不是近似，也不改变断言：GPU 结果会和 `trit_eval::truth_table` 的
531,441 行逐例对比。

## runner 要求

工作流 `.github/workflows/gpu.yml` 需要一台注册了以下标签的 self-hosted runner：

- `self-hosted`
- `windows`
- `x64`
- `gpu`（维护者加的信任标签，不是 GitHub 默认标签）

runner 必须有 NVIDIA 驱动和 `nvidia-smi`。工作流第一步就是硬检查；没有物理
GPU 会直接失败，不会退回 WARP 软件后端假装跑过。

## 触发规则

- `workflow_dispatch`：手动跑。
- `push` 到 `main`，且改动命中 `crates/trit-count/**`、`Cargo.toml`、
  `Cargo.lock` 或本工作流。
- `pull_request`：只跑带 `gpu` label 的 PR。self-hosted runner 会执行 PR 代码，
  所以未审查 PR 默认不跑，label 是维护者的信任信号。

## 门禁命令

```text
cargo nextest run -p trit-count --features gpu --locked
cargo run -p trit-count --features gpu --example gpu_exhaustive --release --locked
cargo clippy -p trit-count --features gpu --all-targets --locked -- -D warnings
```

`nextest` 同时覆盖 `tests/gpu_backend.rs` 的完整逐例对拍和
`tests/crosscheck.rs::random_n_twelve_match_exhaustive` 的 GPU 路径。
`gpu_exhaustive` 输出固定表达式和 9 组随机表达式的 GPU/CPU 读数与
`value_mismatches` / `count_mismatches`。

## 参考读数

RTX 4060 Ti 8188 MiB、driver 616.92：

- fixed 全算子表达式，531,441 例 × 3 algebra：GPU 1.68–2.06 ms；
  CPU `truth_table` 11.2–11.5 ms；CPU oracle 三 target 合计 877.95–894.49 ms。
- `random_n_twelve` 9 组：GPU 3.39–6.71 ms；CPU truth table 3.56–5.46 ms；
  CPU oracle 229.69–413.76 ms/target；9 组共 4,782,969 个赋值，逐例 mismatch 0。
- `crosscheck` 单测：CPU 5.53 s → GPU feature 2.43 s；整个测试文件
  CPU 4.73 s → GPU 1.08 s（受 test harness 并行影响，只作量级参考）。

## 边界

- 默认构建不编译 `wgpu`；没有 `--features gpu` 时行为不变。
- GPU 只替换 `crosscheck` 的穷举计数，不碰 DPLL、BDD、CLI、文件/进程测试。
- 只支持 10–12 个纯三值变量；更大 n、binary 变量、constraints 走 CPU。
- GitHub 托管的 windows-latest 没有物理 GPU，这个工作流不会被默认 CI 触发。
