import TritFormal.Trit
import TritFormal.K3
import TritFormal.L3
import TritFormal.B3
import TritFormal.Balanced

/-!
# trit-formal：主库三值语义与平衡三进制的 Lean 4 验证锚点

与 `verus/`（trit-verified）同位：用 Lean 4 这套**独立证明系统**交叉核对
`trit-core` 的 K3 / Ł3 / B3 真值表，并覆盖 verus 未及的 **L-数制层**
（平衡三进制求值唯一性、行波加法器正确性）。

本目录是验证锚点，不是运行时依赖：主库 `cargo build/test` 不构建它，
验证由本目录的 `lake build` 单独驱动。

模块图：

```text
TritFormal
├── TritFormal.Trit      三值公共类型（对应 value.rs::Ternary）与共用否定
├── TritFormal.K3        Kleene 强三值（algebra.rs @ Kleene + table.rs）
├── TritFormal.L3        Łukasiewicz 强运算 / MV 蕴含（algebra.rs @ Lukasiewicz）
├── TritFormal.B3        Bochvar 毒值（algebra.rs @ Bochvar）
└── TritFormal.Balanced  平衡三进制数制（对应 trit-codec::balanced，实验层）
```
-/
