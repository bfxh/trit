### 常驻监听线程不再 panic 式起死；危险门加第九条 `thread-spawn-panic`

`trit-wspace` 的 cli_mcp HTTP accept 循环、`trit-procscan` 的 MCP stdio 读线程、`trit-orch` 的 pgwire
监听循环里的 `std::thread::spawn` 全换 `Builder::spawn`：起不来时 HTTP 侧还并发位继续 accept、
MCP `session()` 把 Err 交给调用方、pgwire 靠 slot guard 的 drop 还名额并继续监听——都不再让
一次 EAGAIN 掀掉整条监听。

`scripts/hazard_gate.py` 新增第 9 条规则，只放行 5 处「失败即整次操作失败、没有降级形态」的
一次性工作线程（理由进 `docs/security/HAZARD-POLICY.md`）。顺带修了测试区识别：从字面
`#[cfg(test)]` 扩到 `#[cfg(all(test, …))]`，`pool/deadlock.rs` 的看门狗线程不再被误报成产品代码。
