import Lake
open Lake DSL

/-- trit-formal：主库三值语义与平衡三进制的 Lean 4 验证锚点。
零依赖、离线构建；与 `verus/`（trit-verified，Verus）互为独立第二证明系统。 -/
package «trit_formal»

/-- 库根模块 `TritFormal.lean`；子模块经 imports 传递编译。 -/
@[default_target]
lean_lib «TritFormal»
