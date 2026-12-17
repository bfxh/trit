/-
trit-formal / WSP2IndexRead.lean

`crates/trit-wspace/src/wsp2/index.rs` 中 `BlockIndex::read_layer` /
`BlockIndex::read_rows` 的随机读取模型。

模型边界：

- 索引输入复用 `Wsp2Scan.ScanIndex`（由 `BlockIndex::scan` 得到），读取函数按
  `layer` 取 `GeomLayer`，再用 `checkSource` 做轻量源检查（长度 + 尾部 8 字节校验和），
  不重算整文件 FNV（与 Rust `check_source` 一致）；
- `read_layer` 走 `readRowsRaw(0, info.rows)`；`read_rows` 先检查行范围，整层调用时走
  `read_layer` 分支，其余逐块找 `RowBlock`、按块 `readBlockRaw` 拼接；
- trits / bias 按 2-bit 解码（复用 `WSPPack.unpackTrits`），trits 与 scales / f32 的字节
  读取都用 `sliceBytes` 做 checked 偏移与越界检查；模型中的 `Nat` 对应 `usize`，
  乘法/加法用 `Wsp2Geom` 的 `mulChecked` / `addChecked` 保留 64-bit 溢出拒绝；
- `into_layer` 重建 `ReadLayer`：检查 `Layer::with_scales` 的行/列非零、长度与
  `scale` 位模式合法性（`F32Bits.checkScale`），以及 `with_bias_f32` 的长度与有限性
  （`F32Bits.isFiniteb`）；只保留判定与位模式，不建模 f32 算术；
- 错误类型塌缩成 `Option`；JSON 序列化/反序列化不在本模块内。
-/

import TritFormal.WSP2Geom
import TritFormal.WSP2Scan
import TritFormal.WSPF32Bits

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace Wsp2IndexRead

open Wsp2Geom
open Wsp2Scan

/-- 一行的原始数据（与 Rust `RowsRaw` 对应）：trits/bias 为三值，scales/biasF 为
f32 位模式（`Nat` 形式，范围 `0..2^32`）。 -/
structure RowsRaw where
  trits : List Trit
  bias : List Trit
  scales : List Nat
  biasF : List Nat
deriving DecidableEq

namespace RowsRaw

def empty : RowsRaw :=
  { trits := [], bias := [], scales := [], biasF := [] }

def append (a b : RowsRaw) : RowsRaw :=
  { trits := a.trits ++ b.trits
  , bias := a.bias ++ b.bias
  , scales := a.scales ++ b.scales
  , biasF := a.biasF ++ b.biasF }

end RowsRaw

/-- `read_layer` / `read_rows` 的结果层：只保留与 Lean 模型对拍所需的字段。 -/
structure ReadLayer where
  rows : Nat
  cols : Nat
  hasBiasF : Bool
  trits : List Trit
  bias : List Trit
  scales : List Nat
  biasF : List Nat
deriving DecidableEq

/-- 读 `count` 个小端 u32 位模式（每个占 4 字节）。 -/
def decodeBits : Nat → List Nat → Option (List Nat)
  | 0, _ => some []
  | n + 1, bs =>
      match takeN 4 bs with
      | none => none
      | some (chunk, rest) =>
          match decodeBits n rest with
          | none => none
          | some bits => some (ofLeBytes chunk :: bits)

/-- 受检查的字节切片：`offset + len` 溢出或越过文件尾都返回 `none`。 -/
def sliceBytes (bytes : List Nat) (offset len : Nat) : Option (List Nat) :=
  match addChecked offset len with
  | none => none
  | some stop =>
      if stop ≤ bytes.length then some ((bytes.drop offset).take len) else none

/-- 读取 `count` 个小端 f32 位模式：先检查 `count * 4` 不溢出，再切 `count * 4` 字节。 -/
def readF32s (bytes : List Nat) (offset count : Nat) : Option (List Nat) :=
  match mulChecked count 4 with
  | none => none
  | some len =>
      match sliceBytes bytes offset len with
      | none => none
      | some raw => decodeBits count raw

/-- 取字节流尾部 8 字节（调用处保证长度至少 8）。 -/
def tail8 (bytes : List Nat) : List Nat :=
  (bytes.drop (bytes.length - 8)).take 8

/-- `BlockIndex::check_source`：长度等于索引记录的 `source_bytes`、长度至少 8、
尾部 8 字节小端 u64 等于 `source_checksum`。 -/
def checkSource (idx : ScanIndex) (bytes : List Nat) : Bool :=
  decide (bytes.length = idx.sourceBytes) &&
  decide (8 ≤ bytes.length) &&
  decide (ofLeBytes (tail8 bytes) = idx.sourceChecksum)

/-- 取第 `layer` 层的索引；越界返回 `none`。 -/
def layerAt (idx : ScanIndex) (layer : Nat) : Option GeomLayer :=
  idx.layers[layer]?

/-- 在行块表里找包含第 `row` 行的块。 -/
def findBlock (row : Nat) : List GeomBlock → Option GeomBlock
  | [] => none
  | b :: bs =>
      if row ≥ b.rowStart ∧ row < b.rowEnd then some b else findBlock row bs

/-- 按 2-bit 解包前缀并截取 `delta` 个 trit（对应 Rust 的
`unpacked[prefix..prefix + delta]`）。 -/
def unpackSlice (raw : List Nat) (pre delta : Nat) : Option (List Trit) :=
  match unpackTrits raw (delta + pre) with
  | none => none
  | some ts => some ((ts.drop pre).take delta)

/-- 读一个块内的 `[rowStart, rowStart + rows)`：trits 用相对块起点的行偏移，
bias/scales/bias_f32 用全层行号（与 Rust `read_block_raw` 一致）。 -/
def readBlockRaw (bytes : List Nat) (info : GeomLayer) (block : GeomBlock)
    (rowStart rows : Nat) : Option RowsRaw :=
  match addChecked rowStart rows with
  | none => none
  | some rowEnd =>
      if rows = 0 ∨ rowStart < block.rowStart ∨ rowEnd > block.rowEnd then none
      else
        match mulChecked (rowStart - block.rowStart) info.cols with
        | none => none
        | some tritStart =>
            match mulChecked (rowEnd - block.rowStart) info.cols with
            | none => none
            | some tritEnd =>
                let first := tritStart / 4
                let last := divCeil4 tritEnd
                if last > block.tritsLen then none
                else
                  match addChecked block.tritsOffset first with
                  | none => none
                  | some tritOff =>
                      match sliceBytes bytes tritOff (last - first) with
                      | none => none
                      | some rawTrits =>
                          match unpackSlice rawTrits (tritStart % 4) (tritEnd - tritStart) with
                          | none => none
                          | some trits =>
                              let biasFirst := rowStart / 4
                              let biasLast := divCeil4 rowEnd
                              match addChecked info.biasOffset biasFirst with
                              | none => none
                              | some biasOff =>
                                  match sliceBytes bytes biasOff (biasLast - biasFirst) with
                                  | none => none
                                  | some rawBias =>
                                      match unpackSlice rawBias (rowStart % 4) rows with
                                      | none => none
                                      | some bias =>
                                          match mulChecked rowStart 4 with
                                          | none => none
                                          | some rowBytes =>
                                              match addChecked info.scalesOffset rowBytes with
                                              | none => none
                                              | some scalesOff =>
                                                  match readF32s bytes scalesOff rows with
                                                  | none => none
                                                  | some scales =>
                                                      match info.biasFOffset with
                                                      | none =>
                                                          some { trits := trits, bias := bias
                                                               , scales := scales, biasF := [] }
                                                      | some biasFBase =>
                                                          match addChecked biasFBase rowBytes with
                                                          | none => none
                                                          | some biasFOff =>
                                                              match readF32s bytes biasFOff rows with
                                                              | none => none
                                                              | some biasF =>
                                                                  some { trits := trits
                                                                       , bias := bias
                                                                       , scales := scales
                                                                       , biasF := biasF }

/-- 读全层中的连续行 `[rowStart, rowStart + rows)`（`read_rows_raw`）：trits 用全层
行偏移，一次切出；不逐块拼接。 -/
def readRowsRaw (bytes : List Nat) (info : GeomLayer) (rowStart rows : Nat) :
    Option RowsRaw :=
  match addChecked rowStart rows with
  | none => none
  | some rowEnd =>
      if rows = 0 ∨ rowEnd > info.rows then none
      else
        match mulChecked rowStart info.cols with
        | none => none
        | some tritStart =>
            match mulChecked rowEnd info.cols with
            | none => none
            | some tritEnd =>
                let first := tritStart / 4
                let last := divCeil4 tritEnd
                match addChecked info.tritsOffset first with
                | none => none
                | some tritOff =>
                    match sliceBytes bytes tritOff (last - first) with
                    | none => none
                    | some rawTrits =>
                        match unpackSlice rawTrits (tritStart % 4) (tritEnd - tritStart) with
                        | none => none
                        | some trits =>
                            let biasFirst := rowStart / 4
                            let biasLast := divCeil4 rowEnd
                            match addChecked info.biasOffset biasFirst with
                            | none => none
                            | some biasOff =>
                                match sliceBytes bytes biasOff (biasLast - biasFirst) with
                                | none => none
                                | some rawBias =>
                                    match unpackSlice rawBias (rowStart % 4) rows with
                                    | none => none
                                    | some bias =>
                                        match mulChecked rowStart 4 with
                                        | none => none
                                        | some rowBytes =>
                                            match addChecked info.scalesOffset rowBytes with
                                            | none => none
                                            | some scalesOff =>
                                                match readF32s bytes scalesOff rows with
                                                | none => none
                                                | some scales =>
                                                    match info.biasFOffset with
                                                    | none =>
                                                        some { trits := trits, bias := bias
                                                             , scales := scales, biasF := [] }
                                                    | some biasFBase =>
                                                        match addChecked biasFBase rowBytes with
                                                        | none => none
                                                        | some biasFOff =>
                                                            match readF32s bytes biasFOff rows with
                                                            | none => none
                                                            | some biasF =>
                                                                some { trits := trits
                                                                     , bias := bias
                                                                     , scales := scales
                                                                     , biasF := biasF }

/-- 把位模式转成 `UInt32`（解码结果始终小于 `2^32`）。 -/
def bits32 (b : Nat) : UInt32 := UInt32.ofNat b

/-- `Layer::with_scales` / `Layer::with_bias_f32` 的构造校验与 `ReadLayer` 重建。 -/
def buildLayer (rows : Nat) (info : GeomLayer) (raw : RowsRaw) : Option ReadLayer :=
  if rows = 0 ∨ info.cols = 0 then none
  else if raw.trits.length ≠ rows * info.cols then none
  else if raw.bias.length ≠ rows then none
  else if raw.scales.length ≠ rows then none
  else if !raw.scales.all (fun b => F32Bits.checkScale (bits32 b)) then none
  else if info.hasBiasF then
    if raw.biasF.length ≠ rows then none
    else if !raw.biasF.all (fun b => F32Bits.isFiniteb (bits32 b)) then none
    else some { rows := rows, cols := info.cols, hasBiasF := true
              , trits := raw.trits, bias := raw.bias, scales := raw.scales
              , biasF := raw.biasF }
  else
    some { rows := rows, cols := info.cols, hasBiasF := false
         , trits := raw.trits, bias := raw.bias, scales := raw.scales
         , biasF := [] }

/-- 逐块读取 `[rowStart, endRow)` 的循环；`fuel` 以剩余行数计，每次 `take ≥ 1`。 -/
def readRowsLoop (bytes : List Nat) (info : GeomLayer) (endRow : Nat) :
    Nat → Nat → RowsRaw → Option RowsRaw
  | 0, row, acc => if row < endRow then none else some acc
  | fuel + 1, row, acc =>
      if row < endRow then
        match findBlock row info.rowBlocks with
        | none => none
        | some block =>
            let take := min (block.rowEnd - row) (endRow - row)
            match readBlockRaw bytes info block row take with
            | none => none
            | some raw =>
                readRowsLoop bytes info endRow fuel (row + take) (acc.append raw)
      else some acc

/-- `BlockIndex::read_layer`：取层、检查源、读全层原始数据、重建层。 -/
def readLayer (idx : ScanIndex) (bytes : List Nat) (layer : Nat) : Option ReadLayer :=
  match layerAt idx layer with
  | none => none
  | some info =>
      if checkSource idx bytes then
        match readRowsRaw bytes info 0 info.rows with
        | none => none
        | some raw => buildLayer info.rows info raw
      else none

/-- `BlockIndex::read_rows`：取层、检查行范围、检查源；整层走 `read_layer` 等价路径，
其余逐块拼接后重建层。 -/
def readRows (idx : ScanIndex) (bytes : List Nat) (layer rowStart rows : Nat) :
    Option ReadLayer :=
  match layerAt idx layer with
  | none => none
  | some info =>
      match addChecked rowStart rows with
      | none => none
      | some endRow =>
          if rows = 0 ∨ endRow > info.rows then none
          else if !checkSource idx bytes then none
          else if rowStart = 0 ∧ rows = info.rows then
            match readRowsRaw bytes info 0 info.rows with
            | none => none
            | some raw => buildLayer info.rows info raw
          else
            match readRowsLoop bytes info endRow (endRow - rowStart) rowStart RowsRaw.empty with
            | none => none
            | some raw => buildLayer rows info raw


/-- 构造成功的层保留了请求的行数、索引列数与 `hasBiasF` 标志。 -/
theorem buildLayer_fields {rows : Nat} {info : GeomLayer} {raw : RowsRaw} {layer : ReadLayer}
    (h : buildLayer rows info raw = some layer) :
    layer.rows = rows ∧ layer.cols = info.cols ∧ layer.hasBiasF = info.hasBiasF := by
  unfold buildLayer at h
  by_cases h1 : rows = 0 ∨ info.cols = 0
  · simp [h1] at h
  by_cases h2 : raw.trits.length ≠ rows * info.cols
  · simp [h1, h2] at h
  by_cases h3 : raw.bias.length ≠ rows
  · simp [h1, h2, h3] at h
  by_cases h4 : raw.scales.length ≠ rows
  · simp [h1, h2, h3, h4] at h
  by_cases h5 : (!raw.scales.all (fun b => F32Bits.checkScale (bits32 b))) = true
  · simp [h1, h2, h3, h4, h5] at h
  by_cases h6 : info.hasBiasF = true
  · by_cases h7 : raw.biasF.length ≠ rows
    · simp [h1, h2, h3, h4, h5, h6, h7] at h
    by_cases h8 : (!raw.biasF.all (fun b => F32Bits.isFiniteb (bits32 b))) = true
    · simp [h1, h2, h3, h4, h5, h6, h7, h8] at h
    · simp_all
      cases h
      exact ⟨rfl, rfl, rfl⟩
  · simp_all
    cases h
    exact ⟨rfl, rfl, rfl⟩

/-- 读取整个层（`rowStart = 0, rows = info.rows`）与 `readLayer` 走同一路径。 -/
theorem readRows_full_eq_readLayer (idx : ScanIndex) (bytes : List Nat) (layer : Nat)
    {info : GeomLayer} (hl : layerAt idx layer = some info)
    (hrows : info.rows < usizeBound) (hne : info.rows ≠ 0) :
    readRows idx bytes layer 0 info.rows = readLayer idx bytes layer := by
  unfold readRows readLayer
  rw [hl]
  simp [addChecked, hrows, hne]
  by_cases hc : checkSource idx bytes = true
  · simp [hc]
  · simp [hc]

theorem buildLayer_zero_rows_ne_some (info : GeomLayer) (raw : RowsRaw) (layer : ReadLayer) :
    buildLayer 0 info raw ≠ some layer := by
  simp [buildLayer]

-- @proof-triple positive: buildLayer_fields
-- @proof-triple negative: buildLayer_zero_rows_ne_some
-- @proof-triple hardened: readRows_full_eq_readLayer

end Wsp2IndexRead
end WSP
end TritFormal
