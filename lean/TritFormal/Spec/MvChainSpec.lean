/-
trit-formal / Spec/MvChainSpec.lean

**规格隔离层**：`crates/trit-mv/src/lib.rs` 的有限 MV-代数（Łukasiewicz 链 Ł_{n+1}）。

模型口径：
- 链取值是整数层 `0..=n`（`n = levels`，真值个数减一），全部运算**整数精确**；
- `TNorm`：链上精确成立的四类 t-norm——Minimum / Łukasiewicz / Drastic /
  NilpotentMinimum（Product 不在其中：离散化后的乘法不满足结合律）；
- `tnorm`：t-norm 本身，对应 Rust `Chain::t_norm`；
- `residuum`：MV 蕴含，只对左连续 t-norm 有定义（Drastic 不是左连续 ⇒ `none`），
  对应 Rust `Chain::residuum`；
- `neg`：链上的否定 `n - x`，对应 Rust `Chain::neg`；
- `tconorm`：`¬(¬x ⊗ ¬y)`，对应 Rust `Chain::t_conorm`。

Rust 侧全整数精确、无浮点，Lean 侧因此不需要任何近似。

零依赖：只用 Lean 核心库。
-/
import Init.Omega

namespace TritFormal
namespace MvChainSpec

/-- t-norm 族（链上可精确成立的四类）。 -/
inductive TNorm where
  /-- 最小（Gödel）：`min(x, y)`。 -/
  | minimum
  /-- Łukasiewicz：`max(0, x + y - n)`。 -/
  | lukasiewicz
  /-- Drastic：`x` 或 `y` 到达链顶时取另一个，否则 0。 -/
  | drastic
  /-- NilpotentMinimum：`x + y > n` 时取 `min(x, y)`，否则 0。 -/
  | nilpotentMinimum

/-- t-norm 在链 `0..=n` 上的取值（Rust `Chain::t_norm`）。

`n` 是链的层数（取值上界）。 -/
def tnorm : TNorm → Nat → Nat → Nat → Nat
  | .minimum, _, x, y => min x y
  | .lukasiewicz, n, x, y => if x + y > n then x + y - n else 0
  | .drastic, n, x, y => if y = n then x else if x = n then y else 0
  | .nilpotentMinimum, n, x, y => if x + y > n then min x y else 0

/-- residuum（MV 蕴含）在链 `0..=n` 上的取值（Rust `Chain::residuum`）。

Drastic 不是左连续 ⇒ 无 residuum，返回 `none`。 -/
def residuum : TNorm → Nat → Nat → Nat → Option Nat
  | .minimum, n, x, y => some (if x ≤ y then n else y)
  | .lukasiewicz, n, x, y => some (min n (n - x + y))
  | .nilpotentMinimum, n, x, y => some (if x ≤ y then n else max (n - x) y)
  | .drastic, _, _, _ => none

/-- 链上的否定 `n - x`（Rust `Chain::neg`）。 -/
def neg : Nat → Nat → Nat
  | n, x => n - x

/-- t-conorm（强析取）`¬(¬x ⊗ ¬y)`（Rust `Chain::t_conorm`）。 -/
def tconorm : TNorm → Nat → Nat → Nat → Nat
  | k, n, x, y => neg n (tnorm k n (neg n x) (neg n y))

end MvChainSpec
end TritFormal
