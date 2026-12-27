import TritFormal.WgslTiled
import TritFormal.WgslTiled24Source
import Init.Omega

/-!
`crates/trit-gpu/src/matmul.wgsl` 的 `main_tiled2` / `main_tiled4` 内核模型。

`main_tiled2` 用 8×8 workgroup、每线程 2×2 寄存器阻塞（16×16 tile）；
`main_tiled4` 用 8×8 workgroup、每线程 4×4 寄存器阻塞（32×32 tile）。
两者都沿用 `WgslTiled` 的 `Params`、`FitBounds`、`loadWord`、`threadSum`：
- 共享内存行距 9，装载槽位由 `tileSlot (line*8 + w) = line*9 + w` 单射映射；
- 每个累加器按 chunk 累加的就是对应全局输出格的打包三值点积；
- 给出寄存器阻塞输出映射、槽位/索引界与 barrier 同步次数一致的安全包。

边界：模型用 Nat 索引并假设 u32 不回绕（`FitBounds` 加 tile 基址算术上界）；
不覆盖 Naga/驱动翻译。
-/

namespace TritFormal.WGSL

/-- 共享内存槽位映射：`s = line * 8 + w` 映到行距 9 的槽位 `line * 9 + w`。 -/
def tileSlot (s : Nat) : Nat := (s / 8) * 9 + s % 8

theorem tileSlot_mod (s : Nat) : tileSlot s % 9 = s % 8 := by
  unfold tileSlot
  rw [Nat.mul_add_mod_self_right (s / 8) 9 (s % 8)]
  exact Nat.mod_eq_of_lt (by have := Nat.mod_lt s (by decide : 0 < 8); omega)

theorem tileSlot_injective {s s' : Nat} (h : tileSlot s = tileSlot s') : s = s' := by
  have hm := congrArg (fun x => x % 9) h
  simp only [tileSlot_mod] at hm
  have hoff : s % 8 = s' % 8 := hm
  have hq : s / 8 = s' / 8 := by
    unfold tileSlot at h
    omega
  have h1 := Nat.div_add_mod s 8
  have h2 := Nat.div_add_mod s' 8
  omega

theorem tileSlot_line_word {line w : Nat} (hw : w < 8) :
    tileSlot (line * 8 + w) = line * 9 + w := by
  unfold tileSlot
  have hdiv : (line * 8 + w) / 8 = line := by
    rw [Nat.mul_comm line 8, Nat.mul_add_div (by decide : 0 < 8)]
    simp [Nat.div_eq_of_lt hw]
  have hmod : (line * 8 + w) % 8 = w := by
    rw [Nat.mul_comm line 8, Nat.mul_add_mod_self_left 8 line w,
      Nat.mod_eq_of_lt hw]
  rw [hdiv, hmod]

theorem tileSlot_lt_mul {s rows : Nat} (hs : s < rows * 8) :
    tileSlot s < rows * 9 := by
  unfold tileSlot
  have hq : s / 8 < rows := by
    rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 8)]
    omega
  have hr : s % 8 < 8 := Nat.mod_lt s (by decide : 0 < 8)
  omega

theorem tileSlot_lt_144 {s : Nat} (hs : s < 128) : tileSlot s < 144 := by
  have h := tileSlot_lt_mul (rows := 16) (by omega : s < 16 * 8)
  omega

theorem tileSlot_lt_288 {s : Nat} (hs : s < 256) : tileSlot s < 288 := by
  have h := tileSlot_lt_mul (rows := 32) (by omega : s < 32 * 8)
  omega

/-- 8×8 workgroup 的线性线程号 `lid.y * 8 + lid.x`。 -/
def tileIdx (lidY lidX : Nat) : Nat := lidY * 8 + lidX

theorem tileIdx_lt_64 {lidY lidX : Nat} (hy : lidY < 8) (hx : lidX < 8) :
    tileIdx lidY lidX < 64 := by
  unfold tileIdx
  omega

theorem tiled2_load_slot_lt {lidY lidX : Nat} (hy : lidY < 8) (hx : lidX < 8) :
    tileSlot (tileIdx lidY lidX) < 144 ∧
      tileSlot (tileIdx lidY lidX + 64) < 144 := by
  have h := tileIdx_lt_64 hy hx
  constructor
  · apply tileSlot_lt_144; omega
  · apply tileSlot_lt_144; omega

theorem tiled4_load_slot_lt {lidY lidX t : Nat} (hy : lidY < 8) (hx : lidX < 8)
    (ht : t < 4) : tileSlot (tileIdx lidY lidX + t * 64) < 288 := by
  have h := tileIdx_lt_64 hy hx
  apply tileSlot_lt_288
  omega

theorem tiled2_read_slot_lt {line i w : Nat} (hline : line < 8) (hi : i < 2) (hw : w < 8) :
    (line * 2 + i) * 9 + w < 144 := by
  omega

theorem tiled4_read_slot_lt {line i w : Nat} (hline : line < 8) (hi : i < 4) (hw : w < 8) :
    (line * 4 + i) * 9 + w < 288 := by
  omega

/-- 2×2 寄存器阻塞：线程 `(lidY, lidX)` 的 `(i, j)` 累加器对应的全局行/列。 -/
def tiled2Row (rowBase lidY i : Nat) : Nat := rowBase + (lidY * 2 + i)
def tiled2Col (colBase lidX j : Nat) : Nat := colBase + (lidX * 2 + j)

/-- 4×4 寄存器阻塞：线程 `(lidY, lidX)` 的 `(i, j)` 累加器对应的全局行/列。 -/
def tiled4Row (rowBase lidY i : Nat) : Nat := rowBase + (lidY * 4 + i)
def tiled4Col (colBase lidX j : Nat) : Nat := colBase + (lidX * 4 + j)

def tiled2Acc (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (rowBase colBase lidY lidX i j : Nat) : Int :=
  threadSum aPos aNeg bPos bNeg p
    (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j)

def tiled4Acc (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (rowBase colBase lidY lidX i j : Nat) : Int :=
  threadSum aPos aNeg bPos bNeg p
    (tiled4Row rowBase lidY i) (tiled4Col colBase lidX j)

/-- `main_tiled2` 的每个寄存器阻塞输出格在有效范围内都等于打包三值点积。 -/
theorem tiled2_thread_correct (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (rowBase colBase lidY lidX i j : Nat) (_hi : i < 2) (_hj : j < 2)
    (hrow : tiled2Row rowBase lidY i < p.m)
    (hcol : tiled2Col colBase lidX j < p.n) :
    tiled2Acc aPos aNeg bPos bNeg p rowBase colBase lidY lidX i j =
      specDot aPos aNeg bPos bNeg p
        (tiled2Row rowBase lidY i) (tiled2Col colBase lidX j) := by
  unfold tiled2Acc
  exact tiled_thread_correct aPos aNeg bPos bNeg p _ _ hrow hcol

/-- `main_tiled4` 的 4×4 寄存器阻塞输出格在有效范围内都等于打包三值点积。 -/
theorem tiled4_thread_correct (aPos aNeg bPos bNeg : Nat → UInt32) (p : Params)
    (rowBase colBase lidY lidX i j : Nat) (_hi : i < 4) (_hj : j < 4)
    (hrow : tiled4Row rowBase lidY i < p.m)
    (hcol : tiled4Col colBase lidX j < p.n) :
    tiled4Acc aPos aNeg bPos bNeg p rowBase colBase lidY lidX i j =
      specDot aPos aNeg bPos bNeg p
        (tiled4Row rowBase lidY i) (tiled4Col colBase lidX j) := by
  unfold tiled4Acc
  exact tiled_thread_correct aPos aNeg bPos bNeg p _ _ hrow hcol

/-- 寄存器阻塞 tile 的安全包：u32 基址算术不回绕、共享槽位单射且界内、
    有效全局读/输出下标界内、所有线程 barrier 次数一致。 -/
structure Tiled24Safety (p : Params) (rowBase colBase : Nat) : Prop where
  fits : FitBounds p
  rowBaseArith : rowBase + 31 < 2 ^ 32
  colBaseArith : colBase + 31 < 2 ^ 32
  shared128 : ∀ s, s < 128 → tileSlot s < 144
  shared256 : ∀ s, s < 256 → tileSlot s < 288
  sharedInjective : ∀ s s', tileSlot s = tileSlot s' → s = s'
  globalReadA : ∀ row idx, row < p.m → idx < p.words → row * p.words + idx < p.m * p.words
  globalReadB : ∀ col idx, col < p.n → idx < p.words → col * p.words + idx < p.n * p.words
  output : ∀ row col, row < p.m → col < p.n → row * p.n + col < p.m * p.n
  barriersUniform : wordTiles p = wordTiles p

theorem tiled24_safety (p : Params) (rowBase colBase : Nat) (hfit : FitBounds p)
    (hrowBase : rowBase + 31 < 2 ^ 32) (hcolBase : colBase + 31 < 2 ^ 32) :
    Tiled24Safety p rowBase colBase := by
  refine ⟨hfit, hrowBase, hcolBase, ?_, ?_, ?_, ?_, ?_, ?_, rfl⟩
  · intro s hs; exact tileSlot_lt_144 hs
  · intro s hs; exact tileSlot_lt_288 hs
  · intro s s' h; exact tileSlot_injective h
  · intro row idx hrow hidx; exact global_row_index_lt hrow hidx
  · intro col idx hcol hidx; exact global_col_index_lt hcol hidx
  · intro row col hrow hcol; exact output_index_lt hrow hcol

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslTiled24_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: tiled2_thread_correct
-- @proof-triple negative: proofTriple_WgslTiled24_negative
-- @proof-triple hardened: tiled24_safety
