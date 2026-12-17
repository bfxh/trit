### Fixed（`trit-parts` 剩余输出路径改走 fsguard 原子写）

- `depthunet::DepthUNet::save`、`data::write_rgb`、`geo::write_ply`、`mesh::write_ply` / `write_ply_rgb`、`uv::write_obj`、`splat::write_ply_3dgs` 以及 `parts-3d` 的 `output_guard::write_bytes` 全部改走 `trit_fsguard::save::write`，不再在检查后直接 `File::create` / `std::fs::write`，消除硬链接写穿与 check-then-write 窗口。PNG、PLY、OBJ/MTL 先在内存组装，再通过同目录临时文件原子替换。
- 新增 `crates/trit-parts/tests/output_write_hardlink.rs` 覆盖 6 组输出硬链接拒绝（depthunet、RGB PNG、点云 PLY、mesh PLY 两种、OBJ/MTL、splat PLY），并补 5 条对应 mutation；`output_write_baseline.json` 收紧 101 sites（本批删除 8 条、9 个写点）。
- `trit-parts` 默认全量测试（201 个 lib 测试与全部非 GPU 集成测试）、clippy 与仓库门禁通过。
