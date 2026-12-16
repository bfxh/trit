### Added（lean-crates：每个 crate 的形式化义务必须表态，入口新模块不许静默）

- 症状：`lean-scope.txt` / `lean-pending.txt` 只列「被管」的路径，**没说的路径默认不需要**。57 个 crate 里 53 个从来没被问过一句；更细的洞在 crate 入口 —— 审计只从「被清单命中的文件」往下看 `mod`，而 `lib.rs` 不在清单里，于是往入口加一行 `mod 新语义面;`，既不跑证明也不跑对齐，两道门都看不见。
- 做法一（表态）：新增 `.github/lean-crates.txt`，每个 crate 一行 `名字 proven|pending|none`（57 条：4 proven / 53 none）。状态必须与两张清单一致 —— 删掉一条 pattern 而状态没跟着改，就红；新 crate 不表态，也红。
- 做法二（入口）：`lib.rs` / `main.rs` 成为审计根。`mod` 出来的模块必须在两张清单之一，否则进 `scripts/lean_lib_baseline.json`（51 个模块 / 4 个入口，只许收紧；`--update` 拒绝变大，首次可播种）。
- 顺带修掉一个真 bug：`rust_submodules` 把 `lib.rs` 的子模块算成 `src/lib/keep.rs`（`mod.rs` 才算同目录），于是以入口为审计根时**一个模块都算不出来**，审计静默变空。是自测里「crate 入口新加的模块没人认领」那条抓住的 —— 先红在测试上，才红在仓上。
- 露出来的 51 个模块都是既有的（CLI 命令、IO、编解码、MCP），不是这轮新欠的债；但它们第一次有了名字，以后新长一个就得自己走过来登记。
- 反证：`lean_scope.py --self-test` 34 → 41 条（新 crate 未表态、状态词写错、状态与清单漂移、表态表死条目、入口基线缺失、入口新模块点名、`--update` 拒写、`--update` 收紧后变绿）。
- 变异：+7 条（新 crate 放过、状态词照收、漂移不算、死条目不算、`--update` 接受上涨、入口按 `lib/xxx.rs` 算、入口新模块不点名）。
- 接线：`lean.yml` 里已有的 `lean_scope.py --verify` 一步就覆盖这三张表，不新增检查名。
