### Changed

- `GaugeRule::check` / `GaugeRule::apply` 拒绝落在残差层上的结构规则（`SwapAdjacent` / `SwapAdjacentRow` / `NegateRow`）：跳连层的输出是 `sign(act(x) + x)`，换位 / 取反只翻 `act` 不动跳连通道 `x`，前向会变。守卫收在 `gauge/resid.rs`，`SetScale` 不参与三值前向，仍然放行。
- 新增 `crates/trit-wspace/tests/resid_gauge.rs`：2×2 网手工写出取反后的网，断言前向确实不同（锚定 Lean `TritFormal.WSP.SkipConn.skip_negate_row_breaks`），并钉住目标层 / 下游层两种拒绝路径、`apply` 失败不改网络、残差层改 `scale` 仍合法。
