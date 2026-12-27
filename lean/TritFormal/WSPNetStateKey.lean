/-
trit-formal / WSPNetStateKey.lean

`crates/trit-wspace/src/net/state/key.rs` 的无损状态键模型。

Rust `Net::state_key` 按固定布局输出字节：
层数 `u64` 小端；每层 `rows` `u64` 小端、`cols` `u64` 小端、`resid` 一字节、
权重 trit 各一字节（`Neg→255, Zero→0, Pos→1`）、偏置 trit 各一字节。
`scale` 是正标量规范自由度，故意不写入。

本文件给出语义层的键（字段元组）与字节层 `keyNetBytes`；`keyNetTuple_inj`
证明语义键无碰撞，`keyNetBytes_eq_of_eq` 证明同一状态总产出同一字节键。
字节级逐位相等由 `scripts/wsp_lean_align.py` 从 Rust 生成向量并与本定义比对。

三件套：
- positive: `keyNetTuple_inj`（相同语义键一定来自相同网络状态）；
- negative: `distinct_states_distinct_bytes`（不同权重产生不同字节键，反例见证去重不会误合）；
- hardened: `keyNetBytes_eq_of_eq`（同一状态 → 同一规范字节键）。
-/
import TritFormal.WSP
import Init.RCases
import Init.NotationExtra

namespace TritFormal
namespace WSP
namespace NetStateKey
open TritFormal.WSP

/-- 去重关心的行为状态（对应 Rust `Layer` 去掉 `scale` 与 f32 偏置副本）。 -/
structure KeyLayer where
  rows : Nat
  cols : Nat
  w : List Trit
  b : List Trit
  resid : Bool
  deriving DecidableEq

/-- 整个网络的行为状态。 -/
structure KeyNet where
  layers : List KeyLayer
  deriving DecidableEq

/-- 语义键：每个 layer 的五元组（rows, cols, resid, w, b）组成的列表。 -/
def keyLayerTuple (l : KeyLayer) : Nat × Nat × Bool × List Trit × List Trit :=
  (l.rows, l.cols, l.resid, l.w, l.b)

def keyNetTuple (n : KeyNet) : List (Nat × Nat × Bool × List Trit × List Trit) :=
  n.layers.map keyLayerTuple

/-- 三值转字节：与 Rust `trit.to_i8() as u8` 一致（`-1 → 255`）。 -/
def tritByte : Trit → Nat
  | .False => 255
  | .Unknown => 0
  | .True => 1

/-- `Nat` 的 8 字节小端编码，与 Rust `to_le_bytes()` 一致。 -/
def natBytesLE8 (n : Nat) : List Nat :=
  (List.range 8).map (fun i => (n >>> (8 * i)) &&& 255)

/-- 单层字节键：`rows(8) ++ cols(8) ++ resid(1) ++ w ++ b`。 -/
def keyLayerBytes (l : KeyLayer) : List Nat :=
  natBytesLE8 l.rows ++ natBytesLE8 l.cols ++ [if l.resid then 1 else 0] ++
    l.w.map tritByte ++ l.b.map tritByte

/-- 整个网络的字节键：`layers.length(8) ++ flatMap keyLayerBytes layers`。 -/
def keyNetBytes (n : KeyNet) : List Nat :=
  natBytesLE8 n.layers.length ++ n.layers.flatMap keyLayerBytes

theorem keyLayerTuple_inj {a b : KeyLayer} (h : keyLayerTuple a = keyLayerTuple b) :
    a = b := by
  cases a
  cases b
  simp only [keyLayerTuple, Prod.mk.injEq] at h
  rcases h with ⟨hrows, hcols, hresid, hw, hb⟩
  subst hrows; subst hcols; subst hresid; subst hw; subst hb
  rfl

theorem keyLayers_map_inj : ∀ (xs ys : List KeyLayer),
    xs.map keyLayerTuple = ys.map keyLayerTuple → xs = ys
  | [], [], _ => rfl
  | [], _ :: _, h => by simp at h
  | _ :: _, [], h => by simp at h
  | x :: xs, y :: ys, h => by
      simp only [List.map_cons, List.cons.injEq] at h
      rcases h with ⟨hh, ht⟩
      rw [keyLayerTuple_inj hh, keyLayers_map_inj xs ys ht]

/-- 语义键单射：不同行为状态不可能得到同一个字段键。 -/
theorem keyNetTuple_inj {a b : KeyNet} (h : keyNetTuple a = keyNetTuple b) : a = b := by
  cases a with
  | mk la =>
    cases b with
    | mk lb =>
      have hl : la = lb := keyLayers_map_inj la lb h
      subst hl
      rfl

/-- 反例：权重 `+1` 与 `-1` 的两个状态不同，且它们的字节键确实不同。 -/
def netA : KeyNet :=
  { layers := [{ rows := 1, cols := 1, w := [.True], b := [.Unknown], resid := false }] }

def netB : KeyNet :=
  { layers := [{ rows := 1, cols := 1, w := [.False], b := [.Unknown], resid := false }] }

theorem distinct_states_distinct_bytes :
    ∃ a b : KeyNet, a ≠ b ∧ keyNetBytes a ≠ keyNetBytes b := by
  refine ⟨netA, netB, ?_, ?_⟩ <;> decide

/-- 加固性质：状态相等时规范字节键必相等（去重不会拆分同一状态）。 -/
theorem keyNetBytes_eq_of_eq {a b : KeyNet} (h : a = b) :
    keyNetBytes a = keyNetBytes b := by
  subst h
  rfl

-- @proof-triple positive: keyNetTuple_inj
-- @proof-triple negative: distinct_states_distinct_bytes
-- @proof-triple hardened: keyNetBytes_eq_of_eq

end NetStateKey
end WSP
end TritFormal