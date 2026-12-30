### Toolchain（Lean 4.37.0 + RustSec 漏洞库 2026-12-15）

- 主 Lean 项目 `lean/lean-toolchain` 4.36.0 → 4.37.0；interop 独立包
  `interop/lean/lean-toolchain` 4.35.0 → v4.37.0；活跃文档里的 Lean 版本号同步更新。
- 4.37.0 下 `WSPLogicCellAccept.stepVals_nonSelfFalse_unknown` 的 `have` 不再自动
  zeta 归约，补 `dsimp only`；`lake build TritFormal` 335 jobs 全绿。`lean_align.py` /
  `wsp_lean_align.py` / `lean_axioms.py` / `lean_scope.py --verify` 全绿；
  interop 包 `lake build` 13 jobs、768/768 bridge 通过。
- 文档记录 4.37.0 下 interop 三条定理的 `#print axioms` 多了 `Classical.choice`
  （4.35.0 时仅 `[propext]`），无 `sorryAx` / `Quot.sound`。
- RustSec advisory-db 更新到 `e6a4960f`（2026-12-15）：扫描 14 份跟踪的 Cargo.lock，
  6 份嵌套锁里的 `serde_json 1.0.154` 落入 RUSTSEC-2026-0649 / 0650 / 0659（修复版
  ≥ 1.0.157），统一升到 1.0.157（依赖集未变）；其余命中仅为 informational unmaintained
  （fxhash / ring / rustls-pemfile / xml-rs / bare-metal）。
- 同步更新 `docs/specs/S-PLUS-TRIVEC-BRIDGE.evidence.json` 里 `interop/runner/Cargo.lock`
  的 artifact sha256（`task_evidence --all` 要求哈希与文件一致）。
