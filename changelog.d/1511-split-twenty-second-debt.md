### Changed（模块预算债务拆分：selftest 按段落拆为九段）

- `tools/selftest.ps1` 5945 → 85 行：入口保留参数、编码闸、公共函数与汇总落盘，
  其余段落按原顺序 dot-source `tools/selftest/` 下九个分文件（420–760 行），
  共享同一作用域与 `$passed` / `$failed` / `$skipped` 计数。
- S3 的源码自检改为拼接入口与全部段落文本，避免拆段后把后段断言误判成幽灵引用。
- 连带适配：Python/Rust doctor 均读取入口与 `tools/selftest/*.ps1` 分段；
  `terminology` 在分段目录存在时纳入扫描；`checks.py` 注册表 C054–C067 的 scope
  覆盖 `tools/selftest/*.ps1`；补回 `tools/affected.py` 缺失的 `_KIND_ORDER`
  re-export（修主分支既有 `NameError`）；收紧 privacy 基线并去掉 selftest 内硬编码盘符。
- module budget 超限债务 2 → 1；所有新文件均低于 800 行硬预算。

