/-
trit-formal / WSP2IndexJson.lean

`crates/trit-wspace/src/wsp2/index.rs` 中 `BlockIndex::to_json` /
`BlockIndex::from_json`（以及 `LayerIndex::from_json` / `RowBlock::from_json`）的
索引 JSON 模型。

模型边界：

- 输入是**已解析的 JSON 值** `JsonVal`（null/bool/非负整数/字符串/数组/对象），
  不建模 `serde_json` 的文本词法、转义、浮点数/负数语法与重复键保留策略；
  对象字段用 `get` 按名字查找；
- 建模 `from_json` 的全部结构校验：magic = `WSP2-IDX`、version = 1、`block_rows ≠ 0`、
  `layers` 非空且层号连续、每层 `rows/cols ≠ 0`、`has_bias_f32` 与
  `bias_f32_offset` 一致（可选字段缺失、非数字或 null 视为 none）、偏移严格递增、
  `row_blocks` 非空且连续覆盖 `0..rows`、每块 `trits_offset/trits_len` 与层
  `rows/cols` 的写侧公式一致，最后调用 `Wsp2Geom.check` 做区间几何校验；
- `usize::try_from(u64)` 在 64-bit 下恒成功，模型以 `Nat` 表示且拒绝 ≥ `2^64`
  的数字（`usizeBound`）；`trits_offset + first` 等简单加法按写侧 `Nat` 加法处理；
- `toJson` 按 `serde_json::Map`（BTreeMap）的键字典序构造对象，输出与 Rust
  `BlockIndex::to_json` 的 `Value` 逐字段一致；错误类型塌缩为 `Option`。
-/

import Init.Data.String.Legacy
import Init.Data.String.Csimp
import TritFormal.WSP2Geom
import TritFormal.WSP2Scan
import Init.RCases

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace Wsp2IndexJson

open Wsp2Geom
open Wsp2Scan

/-- 已解析的 JSON 值：数字只保留非负整数（与索引字段的 `u64` 用途一致）。 -/
inductive JsonVal where
  | null
  | bool (b : Bool)
  | num (n : Nat)
  | str (s : String)
  | arr (xs : List JsonVal)
  | obj (fields : List (String × JsonVal))
deriving Repr

namespace JsonVal

/-- 按字段名取对象成员（对应 `Value::get` 的字符串键形式）。 -/
def get (v : JsonVal) (key : String) : Option JsonVal :=
  match v with
  | .obj fields => (fields.find? (fun pair => pair.1 == key)).map Prod.snd
  | _ => none

end JsonVal

/-- `Value::as_u64` / `usize::try_from` 在 64-bit 下的结果：仅非负且小于 `2^64`
的数字通过。 -/
def JsonVal.asNat? : JsonVal → Option Nat
  | .num n => if n < usizeBound then some n else none
  | _ => none

/-- `usize_field(value, name)`：取字段并当作 `usize`。 -/
def usizeField (v : JsonVal) (name : String) : Option Nat :=
  match v.get name with
  | some j => j.asNat?
  | none => none

/-- 取布尔字段（`value.get(name).and_then(Value::as_bool)`）。 -/
def boolField (v : JsonVal) (name : String) : Option Bool :=
  match v.get name with
  | some (.bool b) => some b
  | _ => none

/-- 取字符串字段（`value.get(name).and_then(Value::as_str)`）。 -/
def strField (v : JsonVal) (name : String) : Option String :=
  match v.get name with
  | some (.str s) => some s
  | _ => none

/-- 取数组字段（`value.get(name).and_then(Value::as_array)`）。 -/
def arrayField (v : JsonVal) (name : String) : Option (List JsonVal) :=
  match v.get name with
  | some (.arr xs) => some xs
  | _ => none

/-- `RowBlock::from_json`：四个 `usize` 字段、`row_start < row_end` 且
`trits_len ≠ 0`。 -/
def rowBlockFromJson (v : JsonVal) : Option GeomBlock :=
  match usizeField v "row_start", usizeField v "row_end",
      usizeField v "trits_offset", usizeField v "trits_len" with
  | some rowStart, some rowEnd, some tritsOffset, some tritsLen =>
      if rowStart ≥ rowEnd ∨ tritsLen = 0 then none
      else some { rowStart := rowStart, rowEnd := rowEnd
                , tritsOffset := tritsOffset, tritsLen := tritsLen }
  | _, _, _, _ => none

/-- 逐块解析 `row_blocks`：每块合法、首尾连续覆盖 `0..rows`，保序返回。 -/
def parseBlocks (rows : Nat) : List JsonVal → Nat → List GeomBlock → Option (List GeomBlock)
  | [], expected, acc => if expected = rows then some acc.reverse else none
  | entry :: rest, expected, acc =>
      match rowBlockFromJson entry with
      | none => none
      | some block =>
          if block.rowStart ≠ expected then none
          else parseBlocks rows rest block.rowEnd (block :: acc)

/-- 每块 `trits_offset = 层 trits_offset + floor(row_start*cols/4)` 且
`trits_len = ceil(row_end*cols/4) - floor(row_start*cols/4)`（乘法 checked）。 -/
def blocksFormulaOk (cols tritsOffset : Nat) : List GeomBlock → Bool
  | [] => true
  | block :: rest =>
      match mulChecked block.rowStart cols, mulChecked block.rowEnd cols with
      | some startElems, some endElems =>
          let first := startElems / 4
          let last := divCeil4 endElems
          decide (block.tritsOffset = tritsOffset + first ∧
                  block.tritsLen = last - first) &&
          blocksFormulaOk cols tritsOffset rest
      | _, _ => false

/-- `LayerIndex::from_json` 的全部字段检查与行块重建。 -/
def layerFromJson (v : JsonVal) : Option GeomLayer := do
  let index ← usizeField v "index"
  let rows ← usizeField v "rows"
  let cols ← usizeField v "cols"
  let hasBiasF ← boolField v "has_bias_f32"
  let layerOffset ← usizeField v "layer_offset"
  let scalesOffset ← usizeField v "scales_offset"
  let biasFOffset := usizeField v "bias_f32_offset"
  let tritsOffset ← usizeField v "trits_offset"
  let biasOffset ← usizeField v "bias_offset"
  let endOffset ← usizeField v "end_offset"
  let entries ← arrayField v "row_blocks"
  if rows = 0 ∨ cols = 0 then none
  else if hasBiasF ≠ biasFOffset.isSome then none
  else if !(layerOffset < scalesOffset ∧
      scalesOffset ≤ biasFOffset.getD tritsOffset ∧
      biasFOffset.getD tritsOffset ≤ tritsOffset ∧
      tritsOffset < biasOffset ∧ biasOffset < endOffset) then none
  else if entries.isEmpty then none
  else
    match parseBlocks rows entries 0 [] with
    | none => none
    | some blocks =>
        if blocksFormulaOk cols tritsOffset blocks then
          some { index := index, rows := rows, cols := cols, hasBiasF := hasBiasF
               , layerOffset := layerOffset, scalesOffset := scalesOffset
               , biasFOffset := biasFOffset, tritsOffset := tritsOffset
               , biasOffset := biasOffset, endOffset := endOffset
               , rowBlocks := blocks }
        else none

/-- 逐层解析并要求层号与数组下标连续一致（对应 `for (index, entry) in
entries.iter().enumerate()` 中的 `info.index != index` 检查）。 -/
def parseLayers : List JsonVal → Nat → List GeomLayer → Option (List GeomLayer)
  | [], _, acc => some acc.reverse
  | entry :: rest, expectedIndex, acc =>
      match layerFromJson entry with
      | none => none
      | some layer =>
          if layer.index ≠ expectedIndex then none
          else parseLayers rest (expectedIndex + 1) (layer :: acc)

/-- `BlockIndex::from_json`：顶层字段检查、逐层解析、层号连续检查与最终
`geom::check` 几何校验。 -/
def indexFromJson (v : JsonVal) : Option ScanIndex := do
  let magic ← strField v "magic"
  if magic ≠ "WSP2-IDX" then none else
  let version ← usizeField v "version"
  if version ≠ 1 then none else
  let sourceBytes ← usizeField v "source_bytes"
  let sourceChecksum ← usizeField v "source_checksum"
  let blockRows ← usizeField v "block_rows"
  if blockRows = 0 then none else
  let entries ← arrayField v "layers"
  if entries.isEmpty || 4096 < entries.length then none else
  match parseLayers entries 0 [] with
  | none => none
  | some layers =>
      if Wsp2Geom.check { sourceBytes := sourceBytes, layers := layers } then
        some { sourceBytes := sourceBytes, sourceChecksum := sourceChecksum
             , blockRows := blockRows, layers := layers }
      else none

/-- `RowBlock::to_json`（字段按 `serde_json::Map` 的字典序）。 -/
def blockToJson (block : GeomBlock) : JsonVal :=
  .obj [ ("row_end", .num block.rowEnd)
       , ("row_start", .num block.rowStart)
       , ("trits_len", .num block.tritsLen)
       , ("trits_offset", .num block.tritsOffset) ]

/-- `LayerIndex::to_json`（字段按字典序）。 -/
def layerToJson (layer : GeomLayer) : JsonVal :=
  .obj [ ("bias_f32_offset", match layer.biasFOffset with
                              | some offset => .num offset
                              | none => .null)
       , ("bias_offset", .num layer.biasOffset)
       , ("cols", .num layer.cols)
       , ("end_offset", .num layer.endOffset)
       , ("has_bias_f32", .bool layer.hasBiasF)
       , ("index", .num layer.index)
       , ("layer_offset", .num layer.layerOffset)
       , ("row_blocks", .arr (layer.rowBlocks.map blockToJson))
       , ("rows", .num layer.rows)
       , ("scales_offset", .num layer.scalesOffset)
       , ("trits_offset", .num layer.tritsOffset) ]

/-- `BlockIndex::to_json`（字段按字典序）。 -/
def toJson (idx : ScanIndex) : JsonVal :=
  .obj [ ("block_rows", .num idx.blockRows)
       , ("layers", .arr (idx.layers.map layerToJson))
       , ("magic", .str "WSP2-IDX")
       , ("source_bytes", .num idx.sourceBytes)
       , ("source_checksum", .num idx.sourceChecksum)
       , ("version", .num 1) ]


/-- `rowBlockFromJson` 成功时行区间非空且 `trits_len ≠ 0`。 -/
theorem rowBlockFromJson_range (v : JsonVal) (b : GeomBlock)
    (h : rowBlockFromJson v = some b) : b.rowStart < b.rowEnd ∧ b.tritsLen ≠ 0 := by
  unfold rowBlockFromJson at h
  split at h <;> simp at *
  rcases h with ⟨⟨hlt, hne⟩, hEq⟩
  rw [← hEq]
  exact ⟨hlt, hne⟩

/-- `toJson` 的顶层字段投影与 Rust `json!` 字段一致。 -/
theorem toJson_get_magic (idx : ScanIndex) :
    (toJson idx).get "magic" = some (.str "WSP2-IDX") := by
  simp [toJson, JsonVal.get]

theorem toJson_get_version (idx : ScanIndex) :
    (toJson idx).get "version" = some (.num 1) := by
  simp [toJson, JsonVal.get]

theorem toJson_get_block_rows (idx : ScanIndex) :
    (toJson idx).get "block_rows" = some (.num idx.blockRows) := by
  simp [toJson, JsonVal.get]

theorem toJson_get_source_bytes (idx : ScanIndex) :
    (toJson idx).get "source_bytes" = some (.num idx.sourceBytes) := by
  simp [toJson, JsonVal.get]

theorem toJson_get_source_checksum (idx : ScanIndex) :
    (toJson idx).get "source_checksum" = some (.num idx.sourceChecksum) := by
  simp [toJson, JsonVal.get]

/-- `LayerIndex::to_json` 的字段投影（含 `bias_f32_offset` 的 null / 数字编码）。 -/
theorem layerToJson_get_fields (layer : GeomLayer) :
    (layerToJson layer).get "index" = some (.num layer.index) ∧
    (layerToJson layer).get "rows" = some (.num layer.rows) ∧
    (layerToJson layer).get "cols" = some (.num layer.cols) ∧
    (layerToJson layer).get "has_bias_f32" = some (.bool layer.hasBiasF) ∧
    (layerToJson layer).get "bias_f32_offset" =
      some (match layer.biasFOffset with | some off => .num off | none => .null) := by
  simp [layerToJson, JsonVal.get]

/-! JSON 值的紧凑渲染：与 serde_json::Value::to_string 的键序/格式一致，用于向量对拍。 -/
mutual
def renderVal : JsonVal → String
  | .null => "null"
  | .bool b => if b then "true" else "false"
  | .num n => toString n
  | .str s => "\"" ++ s ++ "\""
  | .arr xs => "[" ++ renderList xs ++ "]"
  | .obj fields => "{" ++ renderFields fields ++ "}"
def renderList : List JsonVal → String
  | [] => ""
  | [x] => renderVal x
  | x :: xs => renderVal x ++ "," ++ renderList xs
def renderFields : List (String × JsonVal) → String
  | [] => ""
  | [(key, value)] => "\"" ++ key ++ "\":" ++ renderVal value
  | (key, value) :: rest => "\"" ++ key ++ "\":" ++ renderVal value ++ "," ++ renderFields rest
end

end Wsp2IndexJson
end WSP
-- @proof-triple positive: toJson_get_magic
-- @proof-triple negative: rowBlockFromJson_range
-- @proof-triple hardened: layerToJson_get_fields

end TritFormal