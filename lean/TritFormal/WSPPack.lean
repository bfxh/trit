/-
trit-formal / WSPPack.lean

`crates/trit-wspace/src/wsp2/bytes.rs` 的 2-bit 打包语义锚点。

主库把 trit 压成 2 bit 落盘（WSP2 容器，`-1/0/+1 → 0/1/2`，**3 保留为非法**）：

```rust
out[index / 4] |= code << ((index % 4) * 2);                    // pack_trits
let code = (bytes[index / 4] >> ((index % 4) * 2)) & 0b11;      // unpack_trits，3 ⇒ Err
```

本文件证的是这条打包链的**往返**，不是"跑过一遍没坏"：

- `unpackAll_packTrits`：打包再整条解包，拿回原序列 + 若干补齐位（解成 `.False`）；
- `unpackTrits_packTrits` ★：按 `count = |xs|` 截断后**逐位还原**；
- `packTrits_length_spec`：`n` 个 trit 恰好 `ceil(n/4)` 字节（写成两侧不等式，不用除法）；
- `pack4_lt`：打包结果一定装得进 `u8`（Rust 侧是 `u8`，模型用 `Nat`）。

负结果/边界（本仓规矩：负结果与正结果同样是结论）：

- `unpackByte_three` / `unpackTrits_three`：2-bit 值 `3` 解不出来——"3 非法"的机器判定版；
- `unpackByte_pack4`：打包**永远**不写出 3（`Trit` 让 Rust 的 `_ => 3` 分支不可达）；
- 尾部补齐位只在未被读到的槽位里：读到 `count` 位就停，不校验垃圾位（与 Rust 一致）。

`bias` 走的是同一条函数（`unpack_trits(bias_slice, rows)`），所以本条往返直接覆盖它。

零依赖：只用 Lean 核心库。
-/

import TritFormal.WSP
import Init.RCases
import Init.Omega
import Init.NotationExtra

namespace TritFormal
namespace WSP

/-! ## 2-bit 编码 -/

/-- 与 `pack_trits` 的 `match value` 一致：`-1 → 0`、`0 → 1`、`+1 → 2`。
Rust 的 `_ => 3` 分支在 `Trit` 类型上不可达（只有三个构造子）。 -/
def tritCode (t : Trit) : Nat :=
  match t with
  | .False => 0
  | .Unknown => 1
  | .True => 2

/-- 与 `unpack_trits` 的 `match code` 一致：`0 → -1`、`1 → 0`、`2 → +1`、`3 → none`。 -/
def codeTrit : Nat → Option Trit
  | 0 => some .False
  | 1 => some .Unknown
  | 2 => some .True
  | _ => none

/-- `tritCode` 只产出 `0/1/2`：打包永远写不出非法的 3。 -/
theorem tritCode_le (t : Trit) : tritCode t ≤ 2 := by
  cases t <;> decide

/-- 一个字节装四个 trit（低位在前，与 `index % 4` 一致）。 -/
def pack4 (a b c d : Trit) : Nat :=
  tritCode a + 4 * tritCode b + 16 * tritCode c + 64 * tritCode d

/-- **打包结果一定装得进 `u8`**：上界 `2 + 4·2 + 16·2 + 64·2 = 134 < 256`，
Rust 的 `out[index / 4] |= …` 永不溢出。 -/
theorem pack4_lt (a b c d : Trit) : pack4 a b c d < 256 := by
  have ha := tritCode_le a
  have hb := tritCode_le b
  have hc := tritCode_le c
  have hd := tritCode_le d
  unfold pack4
  omega

/-- 拆一个字节成四个槽位。`% 4` 把高位垃圾挡在 `0..3`，与 Rust 的 `& 0b11` 同效。 -/
def unpackByte (n : Nat) : Option (List Trit) :=
  match codeTrit (n % 4), codeTrit ((n / 4) % 4), codeTrit ((n / 16) % 4),
      codeTrit ((n / 64) % 4) with
  | some a, some b, some c, some d => some [a, b, c, d]
  | _, _, _, _ => none

/-- 单字节往返。 -/
theorem unpackByte_pack4 (a b c d : Trit) :
    unpackByte (pack4 a b c d) = some [a, b, c, d] := by
  cases a <;> cases b <;> cases c <;> cases d <;> decide

/-! ## 整条序列 -/

/-- 与 `pack_trits` 同一形状：四个一组打包，不足四个用 `.False` 补齐
（补齐位的 2-bit 码是 0，与 Rust 的 `vec![0u8; …]` 初值一致）。 -/
def packTrits : List Trit → List Nat
  | [] => []
  | [a] => [pack4 a .False .False .False]
  | [a, b] => [pack4 a b .False .False]
  | [a, b, c] => [pack4 a b c .False]
  | a :: b :: c :: d :: t => pack4 a b c d :: packTrits t

/-- 把整条字节流摊成 trit（每字节四个，补齐位也会被解出来）。 -/
def unpackAll : List Nat → Option (List Trit)
  | [] => some []
  | b :: bs =>
      match unpackByte b, unpackAll bs with
      | some ts, some rest => some (ts ++ rest)
      | _, _ => none

/-- `unpack_trits(bytes, count)` 的模型：整条摊开后按 `count` 截断。
Rust 只读前 `count` 个槽位，尾部补齐位里的垃圾不解——这里同样只截断、不校验。 -/
def unpackTrits (bytes : List Nat) (count : Nat) : Option (List Trit) :=
  (unpackAll bytes).map (fun ts => ts.take count)

/-- 打包结果的字节数：`n` 个 trit 恰好 `ceil(n/4)` 字节。
用两侧不等式写，避免在零依赖环境里跟 `Nat.div` 的引理缠斗：
`n ≤ 4k` 与 `4k < n + 4` 合起来就是 `k = ceil(n/4)`。 -/
theorem packTrits_length_spec (xs : List Trit) :
    xs.length ≤ 4 * (packTrits xs).length ∧ 4 * (packTrits xs).length < xs.length + 4 := by
  match xs with
  | [] => decide
  | [a] => cases a <;> decide
  | [a, b] => cases a <;> cases b <;> decide
  | [a, b, c] => cases a <;> cases b <;> cases c <;> decide
  | a :: b :: c :: d :: t =>
      obtain ⟨hlo, hhi⟩ := packTrits_length_spec t
      simp only [packTrits, List.length_cons]
      constructor <;> omega

/-- **整条往返**：打包再解包，拿回原序列加若干补齐位（补齐位解成 `.False`）。 -/
theorem unpackAll_packTrits (xs : List Trit) :
    ∃ p, unpackAll (packTrits xs) = some (xs ++ List.replicate p .False) := by
  match xs with
  | [] => exact ⟨0, by simp [packTrits, unpackAll]⟩
  | [a] => exact ⟨3, by simp [packTrits, unpackAll, unpackByte_pack4]⟩
  | [a, b] => exact ⟨2, by simp [packTrits, unpackAll, unpackByte_pack4]⟩
  | [a, b, c] => exact ⟨1, by simp [packTrits, unpackAll, unpackByte_pack4]⟩
  | a :: b :: c :: d :: t =>
      obtain ⟨p, hp⟩ := unpackAll_packTrits t
      exact ⟨p, by simp [packTrits, unpackAll, unpackByte_pack4, hp]⟩

/-- 截断到原长度就丢掉补齐位。 -/
theorem take_append_replicate (xs : List Trit) (p : Nat) :
    (xs ++ List.replicate p (Ternary.False)).take xs.length = xs := by
  induction xs with
  | nil => simp
  | cons a t ih => simp [ih]

/-- **往返主定理**：对**任意**长度（不要求 4 的倍数）逐位还原。

这是 `from_wsp2` 解出 `trits` / `bias` 后 `Layer::with_scales` 能拿到原权重的依据；
`bias` 用同一条函数（`unpack_trits(bias_slice, rows)`），一并覆盖。 -/
theorem unpackTrits_packTrits (xs : List Trit) :
    unpackTrits (packTrits xs) xs.length = some xs := by
  obtain ⟨p, hp⟩ := unpackAll_packTrits xs
  unfold unpackTrits
  rw [hp]
  show some ((xs ++ List.replicate p (Ternary.False)).take xs.length) = some xs
  rw [take_append_replicate]

/-! ## 负结果与主库实测点 -/

/-- 2-bit 值 3 解不出来：对应 `Error::InvalidTrit(3)`。 -/
theorem unpackByte_three : unpackByte 3 = none := by decide

/-- 整条链上 3 同样解不出来（第一个槽位就是 3）。 -/
theorem unpackTrits_three : unpackTrits [3] 1 = none := by decide

/-- 主库编码的实测点：`[+1, 0, -1, +1]` 打成 `2 + 4·1 + 16·0 + 64·2 = 134`。
与 `pack_trits` 的移位写法逐位对齐（`code << (index%4)*2` 的或）。 -/
theorem pack_example : packTrits [.True, .Unknown, .False, .True] = [134] := by decide

end WSP
end TritFormal

-- @proof-triple positive: packTrits_length_spec
-- @proof-triple negative: unpackAll_packTrits
-- @proof-triple hardened: tritCode_le
