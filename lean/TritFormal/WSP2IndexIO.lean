/-
trit-formal / WSP2IndexIO.lean

`crates/trit-wspace/src/wsp2/index_io.rs` 中 `BlockIndex::read_layer_io` /
`BlockIndex::read_rows_io` 的 `Read + Seek` 流式读取模型。

模型边界：

- 读取器抽象为固定字节流 `List Nat`：`read_at(offset, len)` 对应 `sliceBytes`，
  seek 到末尾得到 `bytes.length`；`checkSourceIO` 与 `check_source_io` 一样比较
  长度、尾部 8 字节校验和，并按 R67 核对源文件头与各层真实层头（`checkSourceHeader`），
  入口同样经 `layerAccess` 做布局锚定与层几何校验；
- `readLayerIO` 建模 `read_layer_io` 的字段读取顺序与 `Layer::with_scales` /
  `with_bias_f32` 重建：整层读取按 `bias_f32_offset`（而非 `has_bias_f32`）决定是否
  附加 `bias_f32`，与 Rust 一致；`with_bias_f32([])` 清空幅度并成功返回；
- `readRowsIO` 建模行范围 checked add、整层走 `read_layer_io`、其余逐块
  `findBlock` / `readBlockIO` 拼接，再按 `has_bias_f32` 决定是否调用
  `with_bias_f32`；
- 只建模逻辑读写行为；`Read` / `Seek` 的 I/O 错误、`vec![0u8; len]` 分配失败与
  `usize -> u64` 在 64-bit 下的转换不单独建模；错误类型塌缩为 `Option`。
-/

import TritFormal.WSP2Geom
import TritFormal.WSP2Scan
import TritFormal.WSP2IndexRead
import TritFormal.WSPF32Bits

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace Wsp2IndexIO

open Wsp2Geom
open Wsp2Scan
open Wsp2IndexRead

/-- 流式源检查：`seek(End(0))` 得到长度，比较长度与尾部 8 字节校验和，并核对
源文件头 / 各层真实层头（与内存 `checkSource` 的接受集合一致）。 -/
def checkSourceIO (idx : ScanIndex) (bytes : List Nat) : Bool :=
  decide (bytes.length = idx.sourceBytes) &&
  decide (8 ≤ bytes.length) &&
  decide (ofLeBytes (tail8 bytes) = idx.sourceChecksum) &&
  checkSourceHeader idx bytes

theorem checkSourceIO_eq_checkSource (idx : ScanIndex) (bytes : List Nat) :
    checkSourceIO idx bytes = checkSource idx bytes := rfl

/-- `read_at(reader, offset, len)`：定位后读 `len` 字节；越界或偏移相加溢出返回 `none`。 -/
def readAt (bytes : List Nat) (offset len : Nat) : Option (List Nat) :=
  sliceBytes bytes offset len

/-- `Layer::with_scales` 的构造检查，返回尚未附加 `bias_f32` 的层。 -/
def withScalesLayer (rows cols : Nat) (trits : List Trit) (bias : List Trit)
    (scales : List Nat) : Option ReadLayer :=
  if rows = 0 ∨ cols = 0 then none
  else if trits.length ≠ rows * cols then none
  else if bias.length ≠ rows then none
  else if scales.length ≠ rows then none
  else if !scales.all (fun b => F32Bits.checkScale (bits32 b)) then none
  else some { rows := rows, cols := cols, hasBiasF := false
            , trits := trits, bias := bias, scales := scales, biasF := [] }

/-- `Layer::with_bias_f32`：空表清空幅度并成功；非空要求长度等于行数且全部有限。 -/
def withBiasF (layer : ReadLayer) (bits : List Nat) : Option ReadLayer :=
  if bits.isEmpty then
    some { layer with hasBiasF := false, biasF := [] }
  else if bits.length ≠ layer.rows then none
  else if !bits.all (fun b => F32Bits.isFiniteb (bits32 b)) then none
  else
    some { layer with hasBiasF := true, biasF := bits }

/-- `BlockIndex::read_layer_io`：取层、流式源检查、读 trits/bias/scales、重建层，
再按 `bias_f32_offset` 读并附加幅度。 -/
def readLayerIO (idx : ScanIndex) (bytes : List Nat) (layer : Nat) : Option ReadLayer :=
  match layerAccess idx layer with
  | none => none
  | some info =>
      if !checkSourceIO idx bytes then none
      else
        match mulChecked info.rows info.cols with
        | none => none
        | some elems =>
            match readAt bytes info.tritsOffset (divCeil4 elems) with
            | none => none
            | some rawTrits =>
                match unpackTrits rawTrits elems with
                | none => none
                | some trits =>
                    match readAt bytes info.biasOffset (divCeil4 info.rows) with
                    | none => none
                    | some rawBias =>
                        match unpackTrits rawBias info.rows with
                        | none => none
                        | some bias =>
                            match readF32s bytes info.scalesOffset info.rows with
                            | none => none
                            | some scales =>
                                match withScalesLayer info.rows info.cols trits bias scales with
                                | none => none
                                | some base =>
                                    match info.biasFOffset with
                                    | none => some base
                                    | some offset =>
                                        match readF32s bytes offset info.rows with
                                        | none => none
                                        | some bits => withBiasF base bits

/-- `read_rows_io` 的块内读取：trits 用相对块起点的行号，bias/scales/bias_f32
用全层行号；其余与 `read_block_raw` 相同。 -/
def readBlockIO (bytes : List Nat) (info : GeomLayer) (block : GeomBlock)
    (row take : Nat) : Option RowsRaw :=
  match addChecked row take with
  | none => none
  | some rowEnd =>
      if take = 0 ∨ row < block.rowStart ∨ rowEnd > block.rowEnd then none
      else
        let relativeStart := row - block.rowStart
        let relativeEnd := relativeStart + take
        match mulChecked relativeStart info.cols, mulChecked relativeEnd info.cols with
        | some tritStart, some tritEnd =>
            let first := tritStart / 4
            let last := divCeil4 tritEnd
            if last > block.tritsLen then none
            else
              match addChecked block.tritsOffset first with
              | none => none
              | some tritOff =>
                  match readAt bytes tritOff (last - first) with
                  | none => none
                  | some rawTrits =>
                      match unpackSlice rawTrits (tritStart % 4) (tritEnd - tritStart) with
                      | none => none
                      | some trits =>
                          let biasPrefix := row % 4
                          let biasFirst := row / 4
                          let biasLast := divCeil4 rowEnd
                          match addChecked info.biasOffset biasFirst with
                          | none => none
                          | some biasOff =>
                              match readAt bytes biasOff (biasLast - biasFirst) with
                              | none => none
                              | some rawBias =>
                                  match unpackSlice rawBias biasPrefix take with
                                  | none => none
                                  | some bias =>
                                      match mulChecked row 4 with
                                      | none => none
                                      | some rowBytes =>
                                          match addChecked info.scalesOffset rowBytes with
                                          | none => none
                                          | some scalesOff =>
                                              match readF32s bytes scalesOff take with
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
                                                          match readF32s bytes biasFOff take with
                                                          | none => none
                                                          | some biasF =>
                                                              some { trits := trits
                                                                   , bias := bias
                                                                   , scales := scales
                                                                   , biasF := biasF }
        | _, _ => none

/-- `read_rows_io` 的逐块循环。 -/
def readRowsIOLoop (bytes : List Nat) (info : GeomLayer) (endRow : Nat) :
    Nat → Nat → RowsRaw → Option RowsRaw
  | 0, row, acc => if row < endRow then none else some acc
  | fuel + 1, row, acc =>
      if row < endRow then
        match findBlock row info.rowBlocks with
        | none => none
        | some block =>
            let take := min (block.rowEnd - row) (endRow - row)
            match readBlockIO bytes info block row take with
            | none => none
            | some raw =>
                readRowsIOLoop bytes info endRow fuel (row + take) (acc.append raw)
      else some acc

/-- `BlockIndex::read_rows_io`：取层、检查行范围、流式源检查；整层走
`readLayerIO`，其余逐块拼接后重建并可选附加 `bias_f32`。 -/
def readRowsIO (idx : ScanIndex) (bytes : List Nat) (layer rowStart rows : Nat) :
    Option ReadLayer :=
  match layerAccess idx layer with
  | none => none
  | some info =>
      match addChecked rowStart rows with
      | none => none
      | some endRow =>
          if rows = 0 ∨ endRow > info.rows then none
          else if !checkSourceIO idx bytes then none
          else if rowStart = 0 ∧ rows = info.rows then
            readLayerIO idx bytes layer
          else
            match readRowsIOLoop bytes info endRow (endRow - rowStart) rowStart RowsRaw.empty with
            | none => none
            | some raw =>
                match withScalesLayer rows info.cols raw.trits raw.bias raw.scales with
                | none => none
                | some base =>
                    if info.hasBiasF then withBiasF base raw.biasF else some base


/-- 当请求覆盖整层、行数合法且源检查通过时，`readRowsIO` 走 `readLayerIO` 分支。 -/
theorem readRowsIO_full_eq_readLayerIO
    (idx : ScanIndex) (bytes : List Nat) (layer : Nat) (info : GeomLayer)
    (hLayer : layerAccess idx layer = some info)
    (hRows : info.rows ≠ 0) (hBound : info.rows < usizeBound)
    (hSource : checkSourceIO idx bytes = true) :
    readRowsIO idx bytes layer 0 info.rows = readLayerIO idx bytes layer := by
  unfold readRowsIO
  rw [hLayer]
  have hadd : addChecked 0 info.rows = some info.rows := by
    unfold addChecked
    simp [hBound]
  rw [hadd]
  simp [hRows, hSource]

theorem checkSourceIO_nil_ne_true (idx : ScanIndex) : checkSourceIO idx [] ≠ true := by
  simp [checkSourceIO]

-- @proof-triple positive: checkSourceIO_eq_checkSource
-- @proof-triple negative: checkSourceIO_nil_ne_true
-- @proof-triple hardened: readRowsIO_full_eq_readLayerIO

end Wsp2IndexIO
end WSP
end TritFormal