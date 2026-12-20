/-
trit-formal / WSP2Scan.lean

`crates/trit-wspace/src/wsp2/index.rs` 中 `BlockIndex::scan` 与 `build_blocks`
的 WSP2 块索引扫描模型。

模型边界：

- `scan` 只做布局扫描与结构校验（magic/版本/校验和/层数/每层长度/尾部无多余字节），
  不解析 scales 数值、不重建 `Layer`，也不检查跨层形状（Rust `BlockIndex::scan` 同样不查）；
  模型先验校验和再查 magic/版本，只改变错误分类出现的先后，不改变接受/拒绝集合；
- 输入 `List Nat` 表示字节流（每个元素 `< 256`，由向量保证）；`rows` / `cols` 由
  `ofLeBytes` 读 4 个小端字节得到，在 64-bit `usize` 下 `rows * cols` 与 `rows * 4`
  不会越过 `usize::MAX`（`rows, cols < 2^32`），所以模型中直接使用 `Nat` 乘法；
- `flags` 仅允许 `0`/`1`（bit0 = `bias_f32`）；版本 1 没有 `flags` 字节（按 0 处理），
  版本 2 读 1 字节；未知版本、未知 flags、0 行/列、层数越界、尾部多余字节均拒绝；
- 行块切分固定 `DEFAULT_BLOCK_ROWS = 64`，块偏移/长度按写侧公式计算：
  `first = (row_start * cols) / 4`、`last = ceil(row_end * cols / 4)`、`len = last - first`；
- 错误类型塌缩成 `Option`；模型输出 `ScanIndex`，保留源字节数、尾部校验和、块大小与
  每层 `GeomLayer`（复用 WSP2Geom 的几何结构），供向量逐字段对拍 `BlockIndex::scan`。
-/

import TritFormal.WSP2Geom
import TritFormal.WSPWire
import Init.RCases
import Init.Omega

namespace TritFormal
namespace WSP
namespace Wsp2Scan

open Wsp2Geom

/-- 与 `DEFAULT_BLOCK_ROWS` 相同的默认行块大小。 -/
def defaultBlockRows : Nat := 64

/-- 与 `MAX_LAYERS` 相同的层数上限。 -/
def maxLayers : Nat := 4096

/-- `BlockIndex::scan` 的返回结构（几何部分复用 `GeomLayer`）。 -/
structure ScanIndex where
  sourceBytes : Nat
  sourceChecksum : Nat
  blockRows : Nat
  layers : List GeomLayer
deriving Repr, DecidableEq

/-- 读 `k` 个小端字节，返回 `(值, 剩余字节)`。 -/
def readLe (bs : List Nat) (k : Nat) : Option (Nat × List Nat) :=
  match takeN k bs with
  | none => none
  | some (raw, rest) => some (ofLeBytes raw, rest)

/-- 从 `start` 开始按 64 行切块；`fuel` 保证结构递归终止。 -/
def buildBlocksFrom (rows cols tritsOffset : Nat) : Nat → Nat → List GeomBlock
  | 0, _ => []
  | fuel + 1, start =>
      if start < rows then
        let stop := min (start + 64) rows
        let first := (start * cols) / 4
        let last := divCeil4 (stop * cols)
        { rowStart := start, rowEnd := stop,
          tritsOffset := tritsOffset + first,
          tritsLen := last - first } ::
          buildBlocksFrom rows cols tritsOffset fuel stop
      else []

/-- 一层的行块表（`build_blocks`）。 -/
def buildBlocks (rows cols tritsOffset : Nat) : List GeomBlock :=
  buildBlocksFrom rows cols tritsOffset rows 0

/-- 扫描一层；`layerOffset` 是该层在完整文件中的起始偏移。 -/
def scanLayer (version index layerOffset : Nat) (bs : List Nat) :
    Option (GeomLayer × List Nat) :=
  match readLe bs 4 with
  | none => none
  | some (rows, r1) =>
    match readLe r1 4 with
    | none => none
    | some (cols, r2) =>
      if rows = 0 ∨ cols = 0 then none
      else if rows * 4 > r2.length + 8 then none
      else
        let flagBytes := if version = 2 then 1 else 0
        let scalesOffset := layerOffset + 8 + flagBytes
        let scalesLen := rows * 4
        let tritBytes := divCeil4 (rows * cols)
        let biasBytes := divCeil4 rows
        match (if version = 2 then takeN 1 r2 else some ([], r2)) with
        | none => none
        | some (flagRaw, r3) =>
          let flags := flagRaw.headD 0
          if flags > 1 then none
          else
            let hasBiasF := flags == 1
            let biasFOffset := if hasBiasF then some (scalesOffset + scalesLen) else none
            let tritsOffset := scalesOffset + scalesLen + (if hasBiasF then scalesLen else 0)
            let biasOffset := tritsOffset + tritBytes
            let endOffset := biasOffset + biasBytes
            match takeN scalesLen r3 with
            | none => none
            | some (_, r4) =>
              match (if hasBiasF then takeN scalesLen r4 else some ([], r4)) with
              | none => none
              | some (_, r5) =>
                match takeN tritBytes r5 with
                | none => none
                | some (_, r6) =>
                  match takeN biasBytes r6 with
                  | none => none
                  | some (_, r7) =>
                    let layer : GeomLayer :=
                      { index := index, rows := rows, cols := cols,
                        hasBiasF := hasBiasF, layerOffset := layerOffset,
                        scalesOffset := scalesOffset, biasFOffset := biasFOffset,
                        tritsOffset := tritsOffset, biasOffset := biasOffset,
                        endOffset := endOffset,
                        rowBlocks := buildBlocks rows cols tritsOffset }
                    some (layer, r7)

/-- 顺序扫描 `n` 层。 -/
def scanLayers (version : Nat) : Nat → Nat → Nat → List Nat →
    Option (List GeomLayer × List Nat)
  | _, 0, _, bs => some ([], bs)
  | index, n + 1, layerOffset, bs =>
      match scanLayer version index layerOffset bs with
      | none => none
      | some (layer, rest) =>
        match scanLayers version (index + 1) n layer.endOffset rest with
        | none => none
        | some (layers, rest') => some (layer :: layers, rest')

/-- `BlockIndex::scan` 的完整接受与索引构造模型。 -/
def scan (bytes : List Nat) : Option ScanIndex :=
  if bytes.length < 15 then none
  else
    let payloadLen := bytes.length - 8
    match takeN payloadLen bytes with
    | none => none
    | some (body, ck) =>
      if ofLeBytes ck ≠ fnv body then none
      else
        match takeN 4 body with
        | none => none
        | some (magic, r1) =>
          if magic ≠ [87, 83, 80, 50] then none
          else
            match takeN 1 r1 with
            | none => none
            | some (vb, r2) =>
              let version := vb.headD 0
              if version ≠ 1 ∧ version ≠ 2 then none
              else
                match takeN 2 r2 with
                | none => none
                | some (nb, r3) =>
                  let nlayers := ofLeBytes nb
                  if nlayers = 0 ∨ nlayers > maxLayers then none
                  else
                    match scanLayers version 0 nlayers 7 r3 with
                    | none => none
                    | some (layers, rest) =>
                      if rest ≠ [] then none
                      else
                        some { sourceBytes := bytes.length,
                               sourceChecksum := ofLeBytes ck,
                               blockRows := defaultBlockRows,
                               layers := layers }

/-! ## 基本结构事实 -/

/-- 行块切分只产生行区间非空、覆盖不越过 `rows` 的块。 -/
theorem buildBlocksFrom_bounds (rows cols tritsOffset : Nat) :
    ∀ (fuel start : Nat),
      (∀ b ∈ buildBlocksFrom rows cols tritsOffset fuel start,
        start ≤ b.rowStart ∧ b.rowStart < b.rowEnd ∧ b.rowEnd ≤ rows) := by
  intro fuel
  induction fuel with
  | zero =>
      intro start b hb
      simp [buildBlocksFrom] at hb
  | succ fuel ih =>
      intro start b hb
      by_cases h : start < rows
      · simp only [buildBlocksFrom, h, ite_true, List.mem_cons] at hb
        rcases hb with hb | hb
        · subst hb
          dsimp only
          exact ⟨by omega, Nat.lt_min.mpr ⟨by omega, h⟩, Nat.min_le_right _ _⟩
        · have hmin_gt : start < min (start + 64) rows :=
            Nat.lt_min.mpr ⟨by omega, h⟩
          have hb' := ih (min (start + 64) rows) b hb
          refine ⟨?_, hb'.2.1, hb'.2.2⟩
          omega
      · simp [buildBlocksFrom, h] at hb

/-- 从 `start` 到终点的连续行块链。 -/
def ChainTo (start : Nat) : List GeomBlock → Nat → Prop
  | [], e => start = e
  | b :: bs, e => b.rowStart = start ∧ ChainTo b.rowEnd bs e

/-- 行块列表从 `start` 连续覆盖到 `rows`（当 `fuel` 足够）。 -/
theorem buildBlocksFrom_chain (rows cols tritsOffset : Nat) :
    ∀ (fuel start : Nat), start ≤ rows → start + fuel ≥ rows →
      ChainTo start (buildBlocksFrom rows cols tritsOffset fuel start) rows := by
  intro fuel
  induction fuel with
  | zero =>
      intro start hle hge
      unfold ChainTo
      simp only [buildBlocksFrom]
      omega
  | succ fuel ih =>
      intro start hle hge
      by_cases hs : start < rows
      · have hstop_le : min (start + 64) rows ≤ rows := Nat.min_le_right _ _
        have hstop_gt : start < min (start + 64) rows :=
          Nat.lt_min.mpr ⟨by omega, hs⟩
        have hge' : min (start + 64) rows + fuel ≥ rows := by omega
        have hrec := ih (min (start + 64) rows) hstop_le hge'
        simp only [buildBlocksFrom, hs, ite_true, ChainTo]
        exact ⟨trivial, hrec⟩
      · unfold ChainTo
        simp only [buildBlocksFrom, hs, ite_false]
        omega

/-- 整层行块链从 0 覆盖到 `rows`。 -/
theorem buildBlocks_chain (rows cols tritsOffset : Nat) :
    ChainTo 0 (buildBlocks rows cols tritsOffset) rows := by
  apply buildBlocksFrom_chain
  · omega
  · omega


/-- 扫描 `n` 层成功时，返回列表长度恰好为 `n`。 -/
theorem scanLayers_length (version : Nat) :
    ∀ (index n layerOffset : Nat) (bs : List Nat)
      (layers : List GeomLayer) (rest : List Nat),
      scanLayers version index n layerOffset bs = some (layers, rest) →
        layers.length = n := by
  intro index n
  induction n generalizing index with
  | zero =>
      intro layerOffset bs layers rest h
      simp only [scanLayers, Option.some.injEq, Prod.mk.injEq] at h
      simp [h.1]
  | succ n ih =>
      intro layerOffset bs layers rest h
      simp only [scanLayers] at h
      cases hl : scanLayer version index layerOffset bs with
      | none => simp [hl] at h
      | some layerRest =>
          obtain ⟨layer, rest1⟩ := layerRest
          simp only [hl] at h
          cases hr : scanLayers version (index + 1) n layer.endOffset rest1 with
          | none => simp [hr] at h
          | some layersRest =>
              obtain ⟨layers', rest'⟩ := layersRest
              simp only [hr, Option.some.injEq, Prod.mk.injEq] at h
              rcases h with ⟨rfl, _⟩
              exact congrArg Nat.succ (ih (index + 1) layer.endOffset rest1 layers' rest' hr)

/-- 长度不足 15 字节的输入一律拒绝。 -/
theorem scan_none_short (bytes : List Nat) (h : bytes.length < 15) :
    scan bytes = none := by
  unfold scan
  simp [h]

theorem scan_nil_ne_some (idx : ScanIndex) : scan [] ≠ some idx := by
  have h := scan_none_short [] (by decide)
  rw [h]
  simp

-- @proof-triple positive: buildBlocksFrom_bounds
-- @proof-triple negative: scan_nil_ne_some
-- @proof-triple hardened: scan_none_short

end Wsp2Scan
end WSP
end TritFormal
