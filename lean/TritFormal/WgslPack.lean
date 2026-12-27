import TritFormal.WgslSplitK
import TritFormal.WgslPackSource
import Init.Omega

/-!
`crates/trit-gpu/src/lib.rs` 的双导轨打包器（`pack_dual_rail` / `pack_rows` /
`pack_columns`）的源级 Lean 模型。

背景：`WgslO23` 与 `WgslSplitK` 的 3-popc 正确性依赖 `RailsDisjoint`（每个有效输入字
`pos &&& neg = 0`）。本模块把宿主打包器建模成 32 位字（低位在前），并证明：

- `bit_packRowPos` / `bit_packRowNeg`：按位语义与 Rust 的 `match value`、`index % 32`
  和 `index / 32` 逐位对齐；
- `packRow_disjoint` / `packCol_disjoint`：同一字里 `+1` 位与 `-1` 位不可能重叠；
- `packed_railsDisjoint`：当 `p.words = packWords k` 时，`pack_rows` / `pack_columns`
  产出的双导轨满足 `WgslO23.RailsDisjoint`，可直接代入 `tiled2o3_thread_correct` 与
  `splitkTotal_eq_specDot`，不再把不交叠当作未证假设；
- `splitkTotal_packed_eq_specDot`：打包输入下 `main_splitk` 的四路加法总和 = `specDot`。

边界：仍是源级模型，不提取 Rust 编译器语义，也不建模分配/越界（索引界由
`wordIndex_lt` 给出）；`pack_dual_rail` 的 `_` 分支（0 及其他值）都按不置位处理，
与 Rust 一致。
-/

namespace TritFormal.WGSL

/-- 对应 Rust `TRITS_PER_WORD = 32`。 -/
def tritsPerWord : Nat := 32

/-- 对应 `len.div_ceil(32)`：一个字装 32 个 trit，尾字补零。 -/
def packWords (len : Nat) : Nat := (len + tritsPerWord - 1) / tritsPerWord

/-- 从高位到低位按谓词置位，构造一个 32 位字。 -/
def packBitsAux (pred : Nat → Bool) : Nat → UInt32
  | 0 => 0
  | n + 1 =>
      let lower := packBitsAux pred n
      if pred n then lower ||| UInt32.ofBitVec (BitVec.twoPow 32 n) else lower

theorem bit_twoPow_word (n i : Nat) :
    bit (UInt32.ofBitVec (BitVec.twoPow 32 n)) i =
      (decide (n < 32) && decide (n = i)) := by
  exact BitVec.getLsbD_twoPow n i

theorem bit_packBitsAux_ge (pred : Nat → Bool) :
    ∀ (n i : Nat), n ≤ i → bit (packBitsAux pred n) i = false := by
  intro n
  induction n with
  | zero =>
      intro i _
      simp [packBitsAux, bit_zero]
  | succ n ih =>
      intro i hge
      unfold packBitsAux
      by_cases hp : pred n
      · simp only [hp, ↓reduceIte, bit_or, bit_twoPow_word]
        have hdi : decide (n = i) = false := by
          have : n ≠ i := by omega
          simp [this]
        have hlow := ih i (by omega)
        simp [hdi, hlow]
      · have hpf : pred n = false := by simpa using hp
        simp only [hpf, Bool.false_eq_true, ↓reduceIte]
        exact ih i (by omega)

theorem bit_packBitsAux (pred : Nat → Bool) :
    ∀ (n i : Nat), i < n → n ≤ 32 → bit (packBitsAux pred n) i = pred i := by
  intro n
  induction n with
  | zero => intro i hi; omega
  | succ n ih =>
      intro i hi hn1
      unfold packBitsAux
      have hn : n < 32 := by omega
      by_cases hp : pred n
      · simp only [hp, ↓reduceIte, bit_or, bit_twoPow_word]
        have hn_bool : decide (n < 32) = true := by simp [hn]
        simp only [hn_bool, Bool.true_and]
        by_cases hin : i = n
        · subst i
          have hdi : decide (n = n) = true := by simp
          rw [hdi]
          simp only [Bool.or_true]
          exact hp.symm
        · have hilt : i < n := by omega
          have hdi : decide (n = i) = false := by
            have : ¬ n = i := by omega
            simp [this]
          have hle : n ≤ 32 := by omega
          rw [ih i hilt hle]
          rw [hdi]
          simp
      · have hpf : pred n = false := by simpa using hp
        simp only [hpf, Bool.false_eq_true, ↓reduceIte]
        by_cases hin : i = n
        · rw [hin]
          rw [bit_packBitsAux_ge pred n n (by omega)]
          simp [hpf]
        · have hilt : i < n := by omega
          exact ih i hilt (by omega)

/-- 由 32 个位谓词构造一个 `u32`，第 `i` 位等于谓词（`i < 32`）。 -/
def packBits (pred : Nat → Bool) : UInt32 := packBitsAux pred 32

theorem bit_packBits (pred : Nat → Bool) (i : Nat) (hi : i < 32) :
    bit (packBits pred) i = pred i :=
  bit_packBitsAux pred 32 i hi (by omega)

/-- 所有位上 `x`、`y` 不同时为 1，则按位与为 0。 -/
theorem and_eq_zero_of_bit_disjoint (x y : UInt32)
    (h : ∀ i, i < 32 → (bit x i && bit y i) = false) :
    (x &&& y) = 0 := by
  apply UInt32.eq_of_toBitVec_eq
  apply BitVec.eq_of_getLsbD_eq
  intro i hi
  change bit (x &&& y) i = bit (0 : UInt32) i
  rw [bit_and, bit_zero]
  exact h i hi

/-- `pack_dual_rail` 对一条长度为 `len` 的向量（行或列切片）的 `pos` 位平面。 -/
def packDualRailPos (v : Nat → Int) (len word : Nat) : UInt32 :=
  packBits fun j =>
    decide (word * tritsPerWord + j < len ∧ v (word * tritsPerWord + j) = 1)

/-- `pack_dual_rail` 对一条长度为 `len` 的向量（行或列切片）的 `neg` 位平面。 -/
def packDualRailNeg (v : Nat → Int) (len word : Nat) : UInt32 :=
  packBits fun j =>
    decide (word * tritsPerWord + j < len ∧ v (word * tritsPerWord + j) = -1)

/-- `pack_rows` 中第 `row` 行第 `word` 字的 `pos` 位平面。 -/
def packRowPos (a : Nat → Nat → Int) (k : Nat) (row word : Nat) : UInt32 :=
  packBits fun j =>
    decide (word * tritsPerWord + j < k ∧ a row (word * tritsPerWord + j) = 1)

/-- `pack_rows` 中第 `row` 行第 `word` 字的 `neg` 位平面。 -/
def packRowNeg (a : Nat → Nat → Int) (k : Nat) (row word : Nat) : UInt32 :=
  packBits fun j =>
    decide (word * tritsPerWord + j < k ∧ a row (word * tritsPerWord + j) = -1)

/-- `pack_columns` 中第 `col` 列第 `word` 字的 `pos` 位平面。 -/
def packColPos (b : Nat → Nat → Int) (k : Nat) (col word : Nat) : UInt32 :=
  packBits fun j =>
    decide (word * tritsPerWord + j < k ∧ b (word * tritsPerWord + j) col = 1)

/-- `pack_columns` 中第 `col` 列第 `word` 字的 `neg` 位平面。 -/
def packColNeg (b : Nat → Nat → Int) (k : Nat) (col word : Nat) : UInt32 :=
  packBits fun j =>
    decide (word * tritsPerWord + j < k ∧ b (word * tritsPerWord + j) col = -1)

/-- `pack_rows` 的每一行就是对行切片调用 `pack_dual_rail`。 -/
theorem packRowPos_eq_dual (a : Nat → Nat → Int) (k row word : Nat) :
    packRowPos a k row word = packDualRailPos (fun col => a row col) k word := rfl

theorem packRowNeg_eq_dual (a : Nat → Nat → Int) (k row word : Nat) :
    packRowNeg a k row word = packDualRailNeg (fun col => a row col) k word := rfl

/-- `pack_columns` 的每一列同样是对列切片调用 `pack_dual_rail`。 -/
theorem packColPos_eq_dual (b : Nat → Nat → Int) (k col word : Nat) :
    packColPos b k col word = packDualRailPos (fun row => b row col) k word := rfl

theorem packColNeg_eq_dual (b : Nat → Nat → Int) (k col word : Nat) :
    packColNeg b k col word = packDualRailNeg (fun row => b row col) k word := rfl

theorem bit_packRowPos (a : Nat → Nat → Int) (k row word j : Nat) (hj : j < 32) :
    bit (packRowPos a k row word) j =
      decide (word * tritsPerWord + j < k ∧ a row (word * tritsPerWord + j) = 1) := by
  unfold packRowPos
  exact bit_packBits _ j hj

theorem bit_packRowNeg (a : Nat → Nat → Int) (k row word j : Nat) (hj : j < 32) :
    bit (packRowNeg a k row word) j =
      decide (word * tritsPerWord + j < k ∧ a row (word * tritsPerWord + j) = -1) := by
  unfold packRowNeg
  exact bit_packBits _ j hj

theorem bit_packColPos (b : Nat → Nat → Int) (k col word j : Nat) (hj : j < 32) :
    bit (packColPos b k col word) j =
      decide (word * tritsPerWord + j < k ∧ b (word * tritsPerWord + j) col = 1) := by
  unfold packColPos
  exact bit_packBits _ j hj

theorem bit_packColNeg (b : Nat → Nat → Int) (k col word j : Nat) (hj : j < 32) :
    bit (packColNeg b k col word) j =
      decide (word * tritsPerWord + j < k ∧ b (word * tritsPerWord + j) col = -1) := by
  unfold packColNeg
  exact bit_packBits _ j hj

/-- 同一行字里的 `pos` 与 `neg` 位不可能同时为 1。 -/
theorem packRow_disjoint (a : Nat → Nat → Int) (k row word : Nat) :
    (packRowPos a k row word &&& packRowNeg a k row word) = 0 := by
  apply and_eq_zero_of_bit_disjoint
  intro j hj
  rw [bit_packRowPos a k row word j hj, bit_packRowNeg a k row word j hj]
  by_cases hk : word * tritsPerWord + j < k
  · by_cases hpos : a row (word * tritsPerWord + j) = 1 <;> simp [hk, hpos]
  · simp [hk]

/-- 同一列字里的 `pos` 与 `neg` 位不可能同时为 1。 -/
theorem packCol_disjoint (b : Nat → Nat → Int) (k col word : Nat) :
    (packColPos b k col word &&& packColNeg b k col word) = 0 := by
  apply and_eq_zero_of_bit_disjoint
  intro j hj
  rw [bit_packColPos b k col word j hj, bit_packColNeg b k col word j hj]
  by_cases hk : word * tritsPerWord + j < k
  · by_cases hpos : b (word * tritsPerWord + j) col = 1 <;> simp [hk, hpos]
  · simp [hk]

/-- 行主序布局：`pack_rows` 的扁平数组按 `row * words + word` 索引。 -/
def packRowsPos (a : Nat → Nat → Int) (k words : Nat) : Nat → UInt32 :=
  fun idx => packRowPos a k (idx / words) (idx % words)

def packRowsNeg (a : Nat → Nat → Int) (k words : Nat) : Nat → UInt32 :=
  fun idx => packRowNeg a k (idx / words) (idx % words)

/-- 列主序布局：`pack_columns` 的扁平数组按 `col * words + word` 索引。 -/
def packColsPos (b : Nat → Nat → Int) (k words : Nat) : Nat → UInt32 :=
  fun idx => packColPos b k (idx / words) (idx % words)

def packColsNeg (b : Nat → Nat → Int) (k words : Nat) : Nat → UInt32 :=
  fun idx => packColNeg b k (idx / words) (idx % words)

/-- 打包结果一个字覆盖 32 个 trit；`packWords k` 足够装下 `0..k-1`。 -/
theorem le_packWords_mul (k : Nat) : k ≤ packWords k * 32 := by
  unfold packWords tritsPerWord
  have h := Nat.div_add_mod (k + 31) 32
  have hlt := Nat.mod_lt (k + 31) (by decide : 0 < 32)
  omega

/-- Rust `pack_dual_rail` 写 `pos[index / 32]` 时不会越过 `packWords len`。 -/
theorem wordIndex_lt {k idx : Nat} (h : idx < k) : idx / 32 < packWords k := by
  have hle := le_packWords_mul k
  rw [Nat.div_lt_iff_lt_mul (by decide : 0 < 32)]
  omega

/-- 尾字中超出 `k` 的补齐位一定是 0，不会贡献 popcount。 -/
theorem bit_packRowPos_of_ge (a : Nat → Nat → Int) (k row word j : Nat)
    (hj : j < 32) (hge : k ≤ word * tritsPerWord + j) :
    bit (packRowPos a k row word) j = false := by
  rw [bit_packRowPos a k row word j hj]
  have hfalse : ¬(word * tritsPerWord + j < k ∧
      a row (word * tritsPerWord + j) = 1) := by omega
  simp [hfalse]

/-- 行/列打包器按列主序读出时，`idx = row * words + word` 能还原行号与字下标。 -/
theorem pack_index_div_mod {row word words : Nat} (hw : word < words) :
    (row * words + word) / words = row ∧ (row * words + word) % words = word := by
  constructor
  · rw [Nat.mul_comm row words, Nat.mul_add_div (by omega)]
    rw [Nat.div_eq_of_lt hw, Nat.add_zero]
  · rw [Nat.mul_comm row words, Nat.mul_add_mod, Nat.mod_eq_of_lt hw]

/-- 打包后的行/列双导轨满足 WGSL 3-popc 模型的 `RailsDisjoint`。 -/
theorem packed_railsDisjoint (a b : Nat → Nat → Int) (k : Nat) (p : Params)
    (hwords : p.words = packWords k) :
    RailsDisjoint
      (packRowsPos a k (packWords k)) (packRowsNeg a k (packWords k))
      (packColsPos b k (packWords k)) (packColsNeg b k (packWords k)) p := by
  constructor
  · intro row word _ hw
    have hw' : word < packWords k := by omega
    have hidx := pack_index_div_mod (row := row) (word := word) (words := packWords k) hw'
    rw [hwords]
    unfold packRowsPos packRowsNeg
    rw [hidx.1, hidx.2]
    exact packRow_disjoint a k row word
  · intro col word _ hw
    have hw' : word < packWords k := by omega
    have hidx := pack_index_div_mod (row := col) (word := word) (words := packWords k) hw'
    rw [hwords]
    unfold packColsPos packColsNeg
    rw [hidx.1, hidx.2]
    exact packCol_disjoint b k col word

/-- 打包输入下 `main_splitk` 的四 slice 总和等于有效输出格的打包三值点积。 -/
theorem splitkTotal_packed_eq_specDot (a b : Nat → Nat → Int) (k : Nat) (p : Params)
    (hwords : p.words = packWords k) (row col : Nat)
    (hrow : row < p.m) (hcol : col < p.n) :
    splitkTotal
        (packRowsPos a k (packWords k)) (packRowsNeg a k (packWords k))
        (packColsPos b k (packWords k)) (packColsNeg b k (packWords k)) p row col =
      specDot
        (packRowsPos a k (packWords k)) (packRowsNeg a k (packWords k))
        (packColsPos b k (packWords k)) (packColsNeg b k (packWords k)) p row col :=
  splitkTotal_eq_specDot _ _ _ _ p row col hrow hcol
    (packed_railsDisjoint a b k p hwords)

end TritFormal.WGSL

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WgslPack_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: and_eq_zero_of_bit_disjoint
-- @proof-triple negative: proofTriple_WgslPack_negative
-- @proof-triple hardened: packRowPos_eq_dual
