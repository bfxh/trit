### Fixed（安全加固）

- `trit-log` 的 `TRIT_LOG_FILE` 文件 sink 打开前经 `trit_fsguard::reject_output`，拒绝符号链接、硬链接与祖先链接；`trit-fsguard` 现为其依赖。
- `trit-immune` 的 journal `create`/`open`/`adopt` 统一走 `journal_guard` 闸门，追加句柄在 `open_append` 内复核目标后打开，不再裸 `OpenOptions::append`；新增有效日志硬链接/符号链接回归测试。
- `trit-wspace` CLI 的 `.lock` 文件创建前经 `ensure_dir` + `reject_output` 守卫，拒绝硬链接/符号链接锁文件，避免写持有者记录时写穿；新增锁文件输出守卫测试。
- `trit-parts` 的 `parts-guard` 登记表追加改为读取+追加+200 行裁剪后由 `trit_fsguard::save::write` 原子落盘，`tee` 日志与状态路径统一经 `trit_fsguard` 守卫，且日志被拒时仍持续排空子进程管道避免 broken pipe；新增登记表/日志硬链接测试。
- 审计其余 OpenOptions 站点：`trit-build` 临时流文件已为 `reject_output + ensure_dir + create_new` 唯一临时名；`trit-schedule` checkpoint 的 `owner.json` 已 `create_new` 于原子 `create_dir` 锁目录内，二者保留现状。
