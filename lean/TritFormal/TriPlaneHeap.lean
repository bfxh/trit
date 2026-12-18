/-
trit-formal / TriPlaneHeap.lean

**`TriVec` 的 `Vec<u64>` 堆布局**：对应 `crates/trit-core/src/bulk.rs` 的
`TriVec { len, ones: Vec<u64>, unknowns: Option<Vec<u64>> }`。

`TriPlaneWord` 已把单个 `u64` 建模为 `BitVec 64`；本文件在其上补堆布局：

- `WordVec = List Word64`：`Vec<u64>` 的不可变字列表；
- `heapWordAt` / `heapBitAt`：按字号 / 全局 bit 号读出，越界为 0 / `false`；
- `heapBitAt_mul_add`：`64 * w + j`（`j < 64`）退化为第 `w` 字的第 `j` 位；
- `HeapVec`：`len` + `ones` 字列表 + 可选 `unknowns` 字列表；
- `HeapVec.get` / `get?`：`TriVec::get` / `try_get` 的有效位读出口径；
- `HeapVec.WellFormed`：两条字列表都恰好覆盖 `wordCount len`；
- `HeapVec.toPacked`：按 `len` 掩码后嵌入既有的 `Packed`，并证有效位读出
  `toPacked_get` 与堆布局 `get` 一致、尾部位 `toPacked_get_padded` 为 `False`。

边界：字列表不可变，本文件不建模 `Vec` 的容量 / 重新分配、`push` / `truncate`、
`last_mask` 的原地修改与 `&mut self` 的别名/借用；`try_set` 的纯函数写入、
`unknowns` 惰性分配与写后读见 `TriPlaneSetAt`。`toPacked` 用 `i < len` 的掩码
表达尾部清零，而不是建模 `last_mask` 的写回。
-/

import TritFormal.TriPlaneWord

namespace TriPlane

/-- `Vec<u64>` 的不可变字列表模型。 -/
abbrev WordVec := List Word64

/-- 取第 `w` 个字；越界返回 0（对应 Rust 的索引前提由 `w < words` 保证）。 -/
def heapWordAt (p : WordVec) (w : Nat) : Word64 :=
  (p[w]?).getD 0

/-- 按全局 bit 位置读出字列表的位；字越界或位越界时返回 `false`。 -/
def heapBitAt (p : WordVec) (i : Nat) : Bool :=
  match p[i / 64]? with
  | some w => w.getLsbD (i % 64)
  | none => false

theorem heapBitAt_mul_add (p : WordVec) (w j : Nat) (hw : w < p.length) (hj : j < 64) :
    heapBitAt p (64 * w + j) = (p[w]).getLsbD j := by
  unfold heapBitAt
  rw [Nat.mul_add_div (by decide : 0 < 64) w j, Nat.div_eq_of_lt hj,
    Nat.mul_add_mod 64 w j, Nat.mod_eq_of_lt hj, Nat.add_zero,
    List.getElem?_eq_getElem hw]

theorem heapWordAt_of_lt (p : WordVec) (w : Nat) (hw : w < p.length) :
    heapWordAt p w = p[w] := by
  simp [heapWordAt, List.getElem?_eq_getElem hw]

theorem heapWordAt_of_ge (p : WordVec) (w : Nat) (hw : p.length ≤ w) :
    heapWordAt p w = 0 := by
  simp [heapWordAt, List.getElem?_eq_none hw]

/-- `TriVec` 的 `Vec<u64>` 堆布局：`len` + `ones` 字列表 + 可选的 `unknowns` 字列表。 -/
structure HeapVec where
  /-- 逻辑长度。 -/
  len : Nat
  /-- 真平面字列表。 -/
  ones : WordVec
  /-- 未知平面字列表；`none` 表示纯二值。 -/
  unknowns : Option WordVec

namespace HeapVec

/-- `Option` 字列表第 `i` 位；`none` 按全零处理。 -/
def optionBit (p : Option WordVec) (i : Nat) : Bool :=
  match p with
  | none => false
  | some q => heapBitAt q i

/-- `ones` 平面第 `i` 位。 -/
def onesBit (h : HeapVec) (i : Nat) : Bool :=
  heapBitAt h.ones i

/-- `unknowns` 平面第 `i` 位；`none` 时按全零处理。 -/
def unknownBit (h : HeapVec) (i : Nat) : Bool :=
  optionBit h.unknowns i

/-- 读出第 `i` 位：未知优先，其次真，最后假（`TriVec::get`）。 -/
def get (h : HeapVec) (i : Nat) : Ternary :=
  if h.unknownBit i then .Unknown
  else if h.onesBit i then .True
  else .False

/-- 越界检查版 `get`：`i < len` 才返回 `some`。 -/
def get? (h : HeapVec) (i : Nat) : Option Ternary :=
  if i < h.len then some (h.get i) else none

/-- 字数：Rust `TriVec::words()` 返回 `ones.len()`。 -/
def words (h : HeapVec) : Nat :=
  h.ones.length

/-- 堆布局良构：两条字列表都恰好覆盖 `wordCount len` 个字。 -/
def WellFormed (h : HeapVec) : Prop :=
  h.ones.length = wordCount h.len ∧
    (∀ p, h.unknowns = some p → p.length = wordCount h.len)

/-- 把堆布局按 `len` 掩码后嵌入 `Packed`；尾部字/位一律读 `false`。 -/
def toPacked (h : HeapVec) : Packed :=
  { len := h.len
    ones := fun i => if i < h.len then h.onesBit i else false
    unknowns := fun i => if i < h.len then h.unknownBit i else false
    ones_padded := by
      intro i hi
      simp [Nat.not_lt_of_ge hi]
    unknowns_padded := by
      intro i hi
      simp [Nat.not_lt_of_ge hi] }

theorem words_eq_wordCount (h : HeapVec) (hw : h.WellFormed) :
    h.words = wordCount h.len :=
  hw.1

theorem get?_of_lt (h : HeapVec) (i : Nat) (hi : i < h.len) :
    h.get? i = some (h.get i) := by
  simp [get?, hi]

theorem get?_of_ge (h : HeapVec) (i : Nat) (hi : h.len ≤ i) :
    h.get? i = none := by
  simp [get?, Nat.not_lt_of_ge hi]

/-- 堆布局的有效位读出与嵌入 `Packed` 后的读出相等。 -/
theorem toPacked_get (h : HeapVec) (i : Nat) (hi : i < h.len) :
    (h.toPacked).get i = h.get i := by
  simp [toPacked, Packed.get, HeapVec.get, hi]

/-- 堆布局的尾部位在嵌入 `Packed` 后读出为 `False`。 -/
theorem toPacked_get_padded (h : HeapVec) (i : Nat) (hi : h.len ≤ i) :
    (h.toPacked).get i = .False := by
  simp [toPacked, Packed.get, Nat.not_lt_of_ge hi]

theorem toPacked_len (h : HeapVec) : (h.toPacked).len = h.len := rfl

end HeapVec


end TriPlane

-- @proof-triple positive: words_eq_wordCount
-- @proof-triple negative: toPacked_get_padded
-- @proof-triple hardened: heapBitAt_mul_add
