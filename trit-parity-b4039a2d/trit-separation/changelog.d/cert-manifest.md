### Added（按清单复核：`--manifest`）

- `trit prove --manifest <FILE>` 与 `trit ir check --manifest <FILE>`：清单是文本，每行
  一份证书路径，`#` 开头是注释、空行跳过；相对路径按**清单所在目录**解析，CI 换个工作目录也
  不用改清单。清单只负责把路径展开成一串，判定仍走批量与单份的同一条复核代码。
- 清单自身有边界：`--manifest -` 直接拒（没有所在目录，相对路径无从解析）；重复条目直接拒
  （每行点名一次，去重会让「多写一行」静默消失）；空清单直接拒（多半是路径写错或注释多了）。
- 输出：文本先打一行 `清单 <file>：<n> 份`，再逐份 `OK` / `FAIL` 与汇总；JSON 的汇总对象多一个
  `manifest` 字段。`ir check` 同样，`--json` 时汇总带 `manifest`。
- 参数隔离：`--manifest` 与 `--check`（prove 里清单本身就是复核入口）、两侧表达式、各后端互斥；`ir check` 的路径改为
  `required_unless_present = "manifest"`。
- 顺带把三个入口文件按职责拆开，全仓行数棘轮不放宽：`--check` 的分派与单份输出进
  `prove/check_out.rs`，清单解析与参数进 `prove/check_batch/manifest.rs`，`ir cert` 进
  `commands/ir/cert.rs`、`ir check` 的单份输出进 `commands/ir/check/single.rs`。
- 测试 6 条：相对路径 + 注释的两份全过并汇总、混一份缺失的退 1、重复条目被拒、空清单被拒、
  清单不能和表达式同用、`ir check --manifest` 的逐份与 JSON `manifest` 字段。
- 变异 1 条：把 `#` 注释当证书路径，含注释的清单用例必红；搬文件后两条旧条目重新定位到
  `check_out.rs` 仍被原测试抓住。
