/-
trit-formal / WSP2Geom.lean

`crates/trit-wspace/src/wsp2/geom.rs` 的 WSP2 块索引区间几何内核。

Rust 侧对外部索引 JSON 做两件事：

1. `check_layer` 按写侧字节公式重算一层各段 `[offset, offset+len)`，校验长度等式、
   段间相邻、层终点不越 `source_bytes`、行块连续覆盖 `0..rows` 且块区间落在本层 trits 内；
2. `check` 对所有层跑 `check_layer`，再要求相邻层 `prev.end_offset ≤ next.layer_offset`。

本文件把这两个函数落成 `checkLayer` / `check`，并证明：

- `blocksOk_sound`：行块校验通过 ⇒ 行块链从 `0` 开始、首尾相接、`row_end ≤ rows`、
  每块 `trits` 区间在层 trits 区内（含 `usize` 加法不溢出），末块覆盖到 `rows`；
- `checkLayer_sound`：层校验通过 ⇒ 所有长度乘法/偏移加法都是 `checked_*` 成功值、
  `scales → [bias_f32] → trits → bias → end` 逐段相接、`end_offset ≤ source_bytes`、
  行块链覆盖 `0..rows`；
- `layersOk_sound`：`check` 的逐层部分等价于对列表每个元素 `checkLayer = true`；
- `check_sound`：整份索引通过 ⇒ 每层通过且相邻层区间不重叠（`check_consecutive_nonoverlap`）。

模型边界（与 Rust 的差异，如实登记）：

- 模型用 `Nat` 表示 `usize`；`mulChecked` / `addChecked` 对应 64-bit `usize`
  的 `checked_mul` / `checked_add`（溢出条件写成 `≥ 2^64`）；其他输入字段由
  `BlockIndex::from_json` 的字段解析与 `usize_field` 负责，不在本内核内；
- `scales` 与 `bias_f32` 长度都按 `rows * 4` 计算，模型复用同一个 `scalesLen`；
- Rust 在 `check_layer` 里不读 `has_bias_f32`，只看 `bias_f32_offset` 是否为 `Some`，
  模型同样如此（`hasBiasF` 字段只为向量数据完整保留）；
- 错误分类塌缩成 `Bool`/`false`，只关心接受或拒绝，不保留 `Error::Wire` 文案。
-/

import TritFormal.WSPPack
import Init.RCases
import Init.Omega
import Init.NotationExtra

namespace TritFormal
namespace WSP
namespace Wsp2Geom

/-- 一个 64-bit `usize` 能表示的最大值加一。 -/
def usizeBound : Nat := 2 ^ 64

/-- 64-bit 无符号 `checked_mul`：乘积越过 `usize::MAX` 就失败。 -/
def mulChecked (a b : Nat) : Option Nat :=
  if a * b < usizeBound then some (a * b) else none

/-- 64-bit 无符号 `checked_add`：和越过 `usize::MAX` 就失败。 -/
def addChecked (a b : Nat) : Option Nat :=
  if a + b < usizeBound then some (a + b) else none

/-- `n.div_ceil(4)`；WSP2 2-bit 打包的字节数。 -/
def divCeil4 (n : Nat) : Nat := (n + 3) / 4

/-- 一层的行块索引（`RowBlock`）。 -/
structure GeomBlock where
  rowStart : Nat
  rowEnd : Nat
  tritsOffset : Nat
  tritsLen : Nat
deriving Repr, DecidableEq

/-- 一层的偏移与行块表（`LayerIndex`）。 -/
structure GeomLayer where
  index : Nat
  rows : Nat
  cols : Nat
  hasBiasF : Bool
  layerOffset : Nat
  scalesOffset : Nat
  biasFOffset : Option Nat
  tritsOffset : Nat
  biasOffset : Nat
  endOffset : Nat
  rowBlocks : List GeomBlock
deriving Repr, DecidableEq

/-- WSP2 块索引（`BlockIndex` 的几何部分）。 -/
structure GeomIndex where
  sourceBytes : Nat
  layers : List GeomLayer
deriving Repr, DecidableEq

/-- 行块的 trits 偏移/长度必须符合写侧公式：
`trits_offset = 层 trits_offset + floor(row_start*cols/4)`，
`trits_len = ceil(row_end*cols/4) - floor(row_start*cols/4)`，且 `row_start < row_end`。 -/
def blockFormulaOk (l : GeomLayer) (b : GeomBlock) : Bool :=
  match mulChecked b.rowStart l.cols, mulChecked b.rowEnd l.cols with
  | some startElems, some endElems =>
      let first := startElems / 4
      let last := divCeil4 endElems
      match addChecked l.tritsOffset first with
      | none => false
      | some wantOffset =>
          decide (b.rowStart < b.rowEnd ∧
                  b.tritsOffset = wantOffset ∧
                  b.tritsLen = last - first)
  | _, _ => false

/-- `check_layer` 的行块循环：从 `expected` 开始检查行块覆盖、trits 区间与
写侧偏移/长度公式。末尾要求 `expected = rows`（覆盖完整个 `0..rows`）。 -/
def blocksOk (l : GeomLayer) (tritsEnd : Nat) : List GeomBlock → Nat → Bool
  | [], expected => decide (expected = l.rows)
  | b :: bs, expected =>
      decide (b.rowStart = expected ∧ b.rowEnd ≤ l.rows) &&
      (match addChecked b.tritsOffset b.tritsLen with
       | none => false
       | some blockEnd =>
           (decide (l.tritsOffset ≤ b.tritsOffset ∧ blockEnd ≤ tritsEnd) &&
            blockFormulaOk l b) &&
           blocksOk l tritsEnd bs b.rowEnd)

/-- `geom::check_layer`：一层各段长度等式、段间相接、层终点不越界与行块覆盖。 -/
def checkLayer (l : GeomLayer) (sourceBytes : Nat) : Bool :=
  match mulChecked l.rows 4, mulChecked l.rows l.cols with
  | some scalesLen, some tritElems =>
      let tritBytes := divCeil4 tritElems
      let biasBytes := divCeil4 l.rows
      match addChecked l.scalesOffset scalesLen with
      | none => false
      | some scalesEnd =>
          (scalesEnd == l.biasFOffset.getD l.tritsOffset) &&
          (match l.biasFOffset with
           | none => true
           | some bf =>
               match addChecked bf scalesLen with
               | none => false
               | some biasFEnd => biasFEnd == l.tritsOffset) &&
          (match addChecked l.tritsOffset tritBytes with
           | none => false
           | some tritsEnd =>
               (tritsEnd == l.biasOffset) &&
               (match addChecked l.biasOffset biasBytes with
                | none => false
                | some biasEnd =>
                    (biasEnd == l.endOffset) &&
                    decide (l.endOffset ≤ sourceBytes) &&
                    blocksOk l tritsEnd l.rowBlocks 0))
  | _, _ => false

/-- 相邻层不重叠：`prev.end_offset ≤ next.layer_offset`（恰好相接放行）。 -/
def noOverlap : List GeomLayer → Bool
  | [] => true
  | [_] => true
  | a :: b :: rest => decide (a.endOffset ≤ b.layerOffset) && noOverlap (b :: rest)

/-- `geom::check` 的完整接受判定。 -/
def check (idx : GeomIndex) : Bool :=
  idx.layers.all (fun l => checkLayer l idx.sourceBytes) && noOverlap idx.layers

/-! ## 行块链 -/

/-- 行块校验通过所断言的链关系：从 `expected` 开始，逐块首尾相接，
`row_end ≤ rows`，`trits` 区间在本层 trits 区且不溢出，并符合写侧
偏移/长度公式，末尾覆盖到 `rows`。 -/
inductive BlocksChain (l : GeomLayer) (tritsEnd : Nat) :
    List GeomBlock → Nat → Prop
  /-- 没有行块时，只有 `expected = rows` 才算覆盖完成。 -/
  | nil : BlocksChain l tritsEnd [] l.rows
  /-- 一个行块：行起点相接、行终点不超 rows、trits 区间在界且加法不溢出、
  偏移/长度公式成立。 -/
  | cons {b : GeomBlock} {bs : List GeomBlock} {expected blockEnd : Nat}
      (hstart : b.rowStart = expected)
      (hend : b.rowEnd ≤ l.rows)
      (hadd : addChecked b.tritsOffset b.tritsLen = some blockEnd)
      (hlo : l.tritsOffset ≤ b.tritsOffset)
      (hhi : blockEnd ≤ tritsEnd)
      (hformula : blockFormulaOk l b = true)
      (hrest : BlocksChain l tritsEnd bs b.rowEnd) :
      BlocksChain l tritsEnd (b :: bs) expected

/-- `blocksOk = true` ⇒ 行块链成立。 -/
theorem blocksOk_sound (l : GeomLayer) (tritsEnd : Nat) :
    ∀ (bs : List GeomBlock) (expected : Nat),
      blocksOk l tritsEnd bs expected = true →
        BlocksChain l tritsEnd bs expected
  | [], expected, h => by
      rw [blocksOk] at h
      simp only [decide_eq_true_eq] at h
      subst h
      exact BlocksChain.nil
  | b :: bs, expected, h => by
      rw [blocksOk] at h
      simp only [Bool.and_eq_true, decide_eq_true_eq] at h
      obtain ⟨⟨hstart, hend⟩, htail⟩ := h
      cases hb : addChecked b.tritsOffset b.tritsLen with
      | none => simp [hb] at htail
      | some blockEnd =>
          simp only [hb, Bool.and_eq_true, decide_eq_true_eq] at htail
          obtain ⟨⟨⟨hlo, hhi⟩, hformula⟩, hrest⟩ := htail
          exact BlocksChain.cons hstart hend hb hlo hhi hformula
            (blocksOk_sound l tritsEnd bs b.rowEnd hrest)

/-- 行块校验通过 ⇒ 每块都满足写侧 trits 偏移/长度公式。 -/
theorem blocksOk_formula_sound (l : GeomLayer) (tritsEnd : Nat) :
    ∀ (bs : List GeomBlock) (expected : Nat),
      blocksOk l tritsEnd bs expected = true →
        ∀ b ∈ bs, blockFormulaOk l b = true := by
  intro bs
  induction bs with
  | nil => intro expected _ b hb; simp at hb
  | cons b0 rest ih =>
      intro expected h b hb
      rw [blocksOk] at h
      simp only [Bool.and_eq_true, decide_eq_true_eq] at h
      obtain ⟨_, htail⟩ := h
      cases hbadd : addChecked b0.tritsOffset b0.tritsLen with
      | none => simp [hbadd] at htail
      | some blockEnd =>
          simp only [hbadd, Bool.and_eq_true] at htail
          rcases List.mem_cons.mp hb with h1 | h2
          · subst h1
            exact htail.1.2
          · exact ih b0.rowEnd htail.2 b h2

/-- 行块链的每一块都满足行区间与 trits 区间约束。 -/
theorem blocksChain_mem_bounds {l : GeomLayer} {tritsEnd : Nat} :
    ∀ {bs : List GeomBlock} {expected : Nat},
      BlocksChain l tritsEnd bs expected →
        ∀ b ∈ bs,
          b.rowEnd ≤ l.rows ∧
          l.tritsOffset ≤ b.tritsOffset ∧
          ∃ e, addChecked b.tritsOffset b.tritsLen = some e ∧ e ≤ tritsEnd
  | [], expected, _, b, hb => by simp at hb
  | b0 :: bs, expected, hc, b, hb => by
      cases hc with
      | cons hstart hend hadd hlo hhi _hformula hrest =>
          rcases List.mem_cons.mp hb with h1 | h2
          · subst h1
            refine ⟨hend, hlo, ?_⟩
            exact ⟨_, hadd, hhi⟩
          · exact blocksChain_mem_bounds hrest b h2

/-- 行块校验通过时，非零行数不允许空行块表（空表只能覆盖 `rows = 0`）。 -/
theorem blocksOk_nonempty_of_rows_pos {l : GeomLayer} {tritsEnd : Nat}
    (hrows : 0 < l.rows) (h : blocksOk l tritsEnd [] 0 = true) : False := by
  rw [blocksOk] at h
  simp only [decide_eq_true_eq] at h
  omega

/-- 行块列表的第一个块必须从 `0` 开始。 -/
theorem blocksOk_first_start {l : GeomLayer} {tritsEnd : Nat} {b : GeomBlock}
    {bs : List GeomBlock} (h : blocksOk l tritsEnd (b :: bs) 0 = true) :
    b.rowStart = 0 := by
  rw [blocksOk] at h
  simp only [Bool.and_eq_true, decide_eq_true_eq] at h
  exact h.1.1

/-! ## 层几何 -/

/-- `checkLayer = true` 的完整几何结论。 -/
theorem checkLayer_sound {l : GeomLayer} {sourceBytes : Nat}
    (h : checkLayer l sourceBytes = true) :
    ∃ scalesLen tritElems tritsEnd biasEnd,
      mulChecked l.rows 4 = some scalesLen ∧
      mulChecked l.rows l.cols = some tritElems ∧
      (∃ scalesEnd, addChecked l.scalesOffset scalesLen = some scalesEnd ∧
        scalesEnd = l.biasFOffset.getD l.tritsOffset) ∧
      (∀ bf, l.biasFOffset = some bf →
        addChecked bf scalesLen = some l.tritsOffset) ∧
      addChecked l.tritsOffset (divCeil4 tritElems) = some tritsEnd ∧
      tritsEnd = l.biasOffset ∧
      addChecked l.biasOffset (divCeil4 l.rows) = some biasEnd ∧
      biasEnd = l.endOffset ∧
      l.endOffset ≤ sourceBytes ∧
      blocksOk l tritsEnd l.rowBlocks 0 = true := by
  unfold checkLayer at h
  cases hmul : mulChecked l.rows 4 with
  | none => simp [hmul] at h
  | some scalesLen =>
      cases hmul2 : mulChecked l.rows l.cols with
      | none => simp [hmul, hmul2] at h
      | some tritElems =>
          simp only [hmul, hmul2] at h
          cases hadd : addChecked l.scalesOffset scalesLen with
          | none => simp [hadd] at h
          | some scalesEnd =>
              simp only [hadd] at h
              cases hbf : l.biasFOffset with
              | none =>
                  simp only [hbf] at h
                  cases ht : addChecked l.tritsOffset (divCeil4 tritElems) with
                  | none => simp [ht] at h
                  | some tritsEnd =>
                      simp only [ht] at h
                      cases hb : addChecked l.biasOffset (divCeil4 l.rows) with
                      | none => simp [hb] at h
                      | some biasEnd =>
                          simp only [hb, Bool.and_eq_true, beq_iff_eq,
                            decide_eq_true_eq] at h
                          rcases h with ⟨⟨hscales, _⟩, htrits, ⟨⟨hend, hsrc⟩, hblocks⟩⟩
                          refine ⟨scalesLen, tritElems, tritsEnd, biasEnd,
                            rfl, rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
                          · exact ⟨scalesEnd, hadd, by simpa [hbf] using hscales⟩
                          · intro bf hbf'; simp at hbf'
                          · exact ht
                          · exact htrits
                          · rfl
                          · exact hend
                          · exact hsrc
                          · exact hblocks
              | some bf =>
                  simp only [hbf] at h
                  cases hbfAdd : addChecked bf scalesLen with
                  | none => simp [hbfAdd] at h
                  | some biasFEnd =>
                      simp only [hbfAdd] at h
                      cases ht : addChecked l.tritsOffset (divCeil4 tritElems) with
                      | none => simp [ht] at h
                      | some tritsEnd =>
                          simp only [ht] at h
                          cases hb : addChecked l.biasOffset (divCeil4 l.rows) with
                          | none => simp [hb] at h
                          | some biasEnd =>
                              simp only [hb, Bool.and_eq_true, beq_iff_eq,
                                decide_eq_true_eq] at h
                              rcases h with ⟨⟨hscales, hbiasf⟩, htrits, ⟨⟨hend, hsrc⟩, hblocks⟩⟩
                              refine ⟨scalesLen, tritElems, tritsEnd, biasEnd,
                                rfl, rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
                              · exact ⟨scalesEnd, hadd, by simpa [hbf] using hscales⟩
                              · intro bf' hbf'
                                rw [Option.some.injEq] at hbf'
                                subst hbf'
                                simpa [hbiasf] using hbfAdd
                              · exact ht
                              · exact htrits
                              · rfl
                              · exact hend
                              · exact hsrc
                              · exact hblocks

/-- 层校验通过 ⇒ `end_offset` 不越 `source_bytes`。 -/
theorem checkLayer_end_le_source {l : GeomLayer} {sourceBytes : Nat}
    (h : checkLayer l sourceBytes = true) : l.endOffset ≤ sourceBytes := by
  obtain ⟨_, _, _, _, _, _, _, _, _, _, _, _, hle, _⟩ := checkLayer_sound h
  exact hle

/-- 层校验通过 ⇒ 行块表从 `0` 开始连续覆盖到 `rows`，且每块落在本层 trits 区。 -/
theorem checkLayer_blocks_sound {l : GeomLayer} {sourceBytes : Nat}
    (h : checkLayer l sourceBytes = true) :
    blocksOk l l.biasOffset l.rowBlocks 0 = true ∧
    ∀ b ∈ l.rowBlocks,
      b.rowEnd ≤ l.rows ∧
      l.tritsOffset ≤ b.tritsOffset ∧
      ∃ e, addChecked b.tritsOffset b.tritsLen = some e ∧ e ≤ l.biasOffset := by
  obtain ⟨_, _, tritsEnd, biasEnd, _, _, _, _, htrits, hbiasOff,
    hbiasEnd, _, hsrc, hblocks⟩ := checkLayer_sound h
  have hb : l.biasOffset = tritsEnd := hbiasOff.symm
  refine ⟨?_, ?_⟩
  · simpa [hb] using hblocks
  · intro b hbmem
    have hchain := blocksOk_sound l tritsEnd l.rowBlocks 0 hblocks
    have hbnd := blocksChain_mem_bounds hchain b hbmem
    refine ⟨hbnd.1, hbnd.2.1, ?_⟩
    obtain ⟨e, he, hle⟩ := hbnd.2.2
    exact ⟨e, he, by simpa [hb] using hle⟩

/-! ## 整份索引 -/

/-- 列表逐层校验。 -/
def layersOk (sourceBytes : Nat) : List GeomLayer → Bool
  | [] => true
  | l :: ls => checkLayer l sourceBytes && layersOk sourceBytes ls

theorem layersOk_sound {sourceBytes : Nat} :
    ∀ {ls : List GeomLayer}, layersOk sourceBytes ls = true →
      ∀ l ∈ ls, checkLayer l sourceBytes = true
  | [], _, l, hl => by simp at hl
  | l0 :: ls, h, l, hl => by
      rw [layersOk] at h
      simp only [Bool.and_eq_true] at h
      rcases List.mem_cons.mp hl with h1 | h2
      · subst h1; exact h.1
      · exact layersOk_sound h.2 l h2

/-- 相邻层不重叠关系。 -/
inductive NoOverlap : List GeomLayer → Prop
  | nil : NoOverlap []
  | single (a : GeomLayer) : NoOverlap [a]
  | cons {a b : GeomLayer} {rest : List GeomLayer}
      (hgap : a.endOffset ≤ b.layerOffset) (hrest : NoOverlap (b :: rest)) :
      NoOverlap (a :: b :: rest)

theorem noOverlap_sound : ∀ {ls : List GeomLayer}, noOverlap ls = true → NoOverlap ls
  | [], _ => NoOverlap.nil
  | [a], _ => NoOverlap.single a
  | a :: b :: rest, h => by
      rw [noOverlap] at h
      simp only [Bool.and_eq_true, decide_eq_true_eq] at h
      exact NoOverlap.cons h.1 (noOverlap_sound h.2)

/-- `check` 的 `all` 部分就是逐层 `layersOk`。 -/
theorem all_layers_eq_layersOk (sourceBytes : Nat) :
    ∀ ls : List GeomLayer,
      ls.all (fun l => checkLayer l sourceBytes) = layersOk sourceBytes ls
  | [] => rfl
  | l :: ls => by
      simp only [List.all_cons, layersOk]
      rw [all_layers_eq_layersOk sourceBytes ls]

/-- **整份索引通过校验**：每层几何都通过，且相邻层区间不重叠。 -/
theorem check_sound {idx : GeomIndex} (h : check idx = true) :
    (∀ l ∈ idx.layers, checkLayer l idx.sourceBytes = true) ∧ NoOverlap idx.layers := by
  unfold check at h
  simp only [Bool.and_eq_true] at h
  rw [all_layers_eq_layersOk] at h
  exact ⟨layersOk_sound h.1, noOverlap_sound h.2⟩

/-- **相邻层不重叠**：整份索引通过时，任意相邻两层满足 `prev.end ≤ next.start`。 -/
theorem check_consecutive_nonoverlap {idx : GeomIndex} (h : check idx = true) :
    ∀ {a b : GeomLayer} {rest : List GeomLayer},
      idx.layers = a :: b :: rest → a.endOffset ≤ b.layerOffset := by
  intro a b rest hl
  have hno := (check_sound h).2
  rw [hl] at hno
  cases hno with
  | cons hgap _ => exact hgap

/-- **逐层终点不越源文件**：整份索引通过时，每层 `end_offset ≤ source_bytes`。 -/
theorem check_end_le_source {idx : GeomIndex} (h : check idx = true) {l : GeomLayer}
    (hl : l ∈ idx.layers) : l.endOffset ≤ idx.sourceBytes :=
  checkLayer_end_le_source ((check_sound h).1 l hl)

/-- **行块覆盖**：整份索引通过时，每层行块表覆盖 `0..rows` 且不越本层 trits 区。 -/
theorem check_blocks_sound {idx : GeomIndex} (h : check idx = true) {l : GeomLayer}
    (hl : l ∈ idx.layers) :
    blocksOk l l.biasOffset l.rowBlocks 0 = true ∧
    ∀ b ∈ l.rowBlocks,
      b.rowEnd ≤ l.rows ∧
      l.tritsOffset ≤ b.tritsOffset ∧
      ∃ e, addChecked b.tritsOffset b.tritsLen = some e ∧ e ≤ l.biasOffset :=
  checkLayer_blocks_sound ((check_sound h).1 l hl)

/-- 去掉列表头后，剩余相邻层仍保持不重叠。 -/
theorem noOverlap_tail : ∀ {a : GeomLayer} {ls : List GeomLayer},
    NoOverlap (a :: ls) → NoOverlap ls
  | _, [], _ => NoOverlap.nil
  | _, [b], _ => NoOverlap.single b
  | _, b :: c :: rest, h => by
      cases h with
      | cons _ hrest => exact hrest

/-- 前缀不影响后缀内部的不重叠关系。 -/
theorem noOverlap_append : ∀ {pre suffix : List GeomLayer},
    NoOverlap (pre ++ suffix) → NoOverlap suffix
  | [], suffix, h => by simpa using h
  | _ :: p, suffix, h => by
      apply noOverlap_append (pre := p)
      exact noOverlap_tail h

/-- 负结果：相邻层起点小于上一层终点时，整份索引必须拒绝。 -/
theorem check_false_of_overlap {idx : GeomIndex} {pre rest : List GeomLayer}
    {a b : GeomLayer} (hl : idx.layers = pre ++ a :: b :: rest)
    (hover : b.layerOffset < a.endOffset) : check idx = false := by
  by_cases hc : check idx = true
  · have hno := (check_sound hc).2
    have hsub : NoOverlap (a :: b :: rest) := by
      apply noOverlap_append (pre := pre)
      simpa [hl] using hno
    cases hsub with
    | cons hgap _ => omega
  · simpa using hc

end Wsp2Geom
end WSP
-- @proof-triple positive: check_sound
-- @proof-triple negative: checkLayer_sound
-- @proof-triple hardened: check_false_of_overlap

end TritFormal
