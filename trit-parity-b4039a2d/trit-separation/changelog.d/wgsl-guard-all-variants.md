### trit-gpu：所有 WGSL 内核变体的尾块装载改用显式 guard

`crates/trit-gpu/src/matmul.wgsl` 中 `main_tiled2v`、`main_splitk`、`main_tiled2w16`、
`main_tiled2o3`、`main_tiled2o2` 的全局输入装载仍用 `select(0u, a_pos[...], ok)`。
`select` 会先求值两个分支，尾行/尾块即使 `ok=false` 也会越界读全局缓冲。这次把
五处装载统一改成显式 `if (ok) { ... } else { ... = 0u; }`，与 `main_tiled` /
`main_tiled2` / `main_tiled4` 一致；Naga 解析/校验测试与 WGSL/Lean 冻结源对齐门继续通过。
