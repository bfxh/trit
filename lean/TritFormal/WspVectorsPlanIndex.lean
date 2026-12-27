/-
自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`
来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply` / `Journal::undo` / `plan::verify_plan`）
-/
import TritFormal.WspVectorsPlan
import TritFormal.WspCore
import TritFormal.WspPatch
import TritFormal.WspJournal
import TritFormal.WspNetJournal
import TritFormal.WspNet
import TritFormal.WSPPlanVerify
import TritFormal.WSPPlanGauge
import TritFormal.WSPPlanRow
import TritFormal.WSPPlanLift
import TritFormal.WSPPlanSearch
import TritFormal.WSPPlanCandidates
import TritFormal.WSPPlanRowSearch
import TritFormal.WSPPlanTypes
import TritFormal.WSPWeightProgramSemantics
import TritFormal.WSPProgram
import TritFormal.WSP2Geom
import TritFormal.WSP2Scan
import TritFormal.WSP2IndexRead
import TritFormal.WSP2IndexJson
import TritFormal.WSP2IndexIO
import TritFormal.WSPWire
import TritFormal.WSPNetF32
import TritFormal.WSPNetRest
import TritFormal.WSPRepairSearch
import TritFormal.WSPRepairCore
import TritFormal.WSPGaugeChoiceFast
import TritFormal.WSPPlanErrors
import TritFormal.WSPCanonicalEntry
import TritFormal.WSPNetLayers

namespace WspVectors

open WTrit

section Wsp2IndexJsonVectors

open TritFormal.WSP
open TritFormal.WSP.Wsp2Geom
open TritFormal.WSP.Wsp2Scan
open TritFormal.WSP.Wsp2IndexJson

structure JsonParseCase where
name : String
input : JsonVal
expected : Option ScanIndex

def JsonParseCase.agree (c : JsonParseCase) : Bool :=
decide (indexFromJson c.input = c.expected)

structure JsonRenderCase where
name : String
index : ScanIndex
expected : String
deriving DecidableEq

def JsonRenderCase.agree (c : JsonRenderCase) : Bool :=
decide (renderVal (toJson c.index) = c.expected)

/-- Rust 真跑 `BlockIndex::from_json` 得到的解析用例表。 -/
def jsonParseCases : List JsonParseCase := [
  { name := "valid_base",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := some { sourceBytes := 61, sourceChecksum := 17871565200738956820, blockRows := 64, layers := [{ index := 0, rows := 2, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 24, tritsOffset := 32, biasOffset := 33, endOffset := 34, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 32, tritsLen := 1 }] }, { index := 1, rows := 2, cols := 2, hasBiasF := false, layerOffset := 34, scalesOffset := 43, biasFOffset := none, tritsOffset := 51, biasOffset := 52, endOffset := 53, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 51, tritsLen := 1 }] }] } },
  { name := "extra_unknown_fields",
    input := .obj [("block_rows", .num 64), ("extra", .bool true), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("extra_layer", .arr [.num 1, .num 2]), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("extra_block", .str "x"), ("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := some { sourceBytes := 61, sourceChecksum := 17871565200738956820, blockRows := 64, layers := [{ index := 0, rows := 2, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 24, tritsOffset := 32, biasOffset := 33, endOffset := 34, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 32, tritsLen := 1 }] }, { index := 1, rows := 2, cols := 2, hasBiasF := false, layerOffset := 34, scalesOffset := 43, biasFOffset := none, tritsOffset := 51, biasOffset := 52, endOffset := 53, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 51, tritsLen := 1 }] }] } },
  { name := "bias_offset_wrong_type_no_bias",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .str "bad"), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := some { sourceBytes := 61, sourceChecksum := 17871565200738956820, blockRows := 64, layers := [{ index := 0, rows := 2, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 24, tritsOffset := 32, biasOffset := 33, endOffset := 34, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 32, tritsLen := 1 }] }, { index := 1, rows := 2, cols := 2, hasBiasF := false, layerOffset := 34, scalesOffset := 43, biasFOffset := none, tritsOffset := 51, biasOffset := 52, endOffset := 53, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 51, tritsLen := 1 }] }] } },
  { name := "bias_offset_missing_with_bias",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "bias_offset_string_with_bias",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .str "bad"), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "has_bias_false_with_offset",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .num 10), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "missing_magic",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "wrong_magic",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX2"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "non_string_magic",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .num 1), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "wrong_version",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 2)],
    expected := none },
  { name := "missing_version",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820)],
    expected := none },
  { name := "missing_source_bytes",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "source_bytes_wrong_type",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .str "89"), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "missing_source_checksum",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("version", .num 1)],
    expected := none },
  { name := "block_rows_zero",
    input := .obj [("block_rows", .num 0), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "layers_empty",
    input := .obj [("block_rows", .num 64), ("layers", .arr []), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "layers_wrong_type",
    input := .obj [("block_rows", .num 64), ("layers", .obj []), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "layer_index_gap",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 3), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "layer_rows_zero",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 0), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "layer_cols_zero",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 0), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "has_bias_missing",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "has_bias_wrong_type",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .num 1), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "offset_order_invalid",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 16), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_blocks_missing",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_blocks_empty",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr []), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_blocks_wrong_type",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .str "no"), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_block_missing_field",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_block_range_empty",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 2), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_block_trits_len_zero",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 0), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_blocks_gap",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)], .obj [("row_end", .num 3), ("row_start", .num 2), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_blocks_coverage_short",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 1), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_block_trits_offset_mismatch",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 33)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_block_trits_len_mismatch",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 2), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "row_block_cols_mul_overflow",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 18446744073709551615), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "geometry_layer_overlap",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 16), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 33), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none },
  { name := "geometry_scales_shift",
    input := .obj [("block_rows", .num 64), ("layers", .arr [.obj [("bias_f32_offset", .num 24), ("bias_offset", .num 33), ("cols", .num 2), ("end_offset", .num 34), ("has_bias_f32", .bool true), ("index", .num 0), ("layer_offset", .num 7), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 32)]]), ("rows", .num 2), ("scales_offset", .num 17), ("trits_offset", .num 32)], .obj [("bias_f32_offset", .null), ("bias_offset", .num 52), ("cols", .num 2), ("end_offset", .num 53), ("has_bias_f32", .bool false), ("index", .num 1), ("layer_offset", .num 34), ("row_blocks", .arr [.obj [("row_end", .num 2), ("row_start", .num 0), ("trits_len", .num 1), ("trits_offset", .num 51)]]), ("rows", .num 2), ("scales_offset", .num 43), ("trits_offset", .num 51)]]), ("magic", .str "WSP2-IDX"), ("source_bytes", .num 61), ("source_checksum", .num 17871565200738956820), ("version", .num 1)],
    expected := none }
]

/-- Rust `BlockIndex::to_json()` 的紧凑 JSON 字符串。 -/
def jsonRenderCases : List JsonRenderCase := [
  { name := "base_index",
    index := { sourceBytes := 61, sourceChecksum := 17871565200738956820, blockRows := 64, layers := [{ index := 0, rows := 2, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 24, tritsOffset := 32, biasOffset := 33, endOffset := 34, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 32, tritsLen := 1 }] }, { index := 1, rows := 2, cols := 2, hasBiasF := false, layerOffset := 34, scalesOffset := 43, biasFOffset := none, tritsOffset := 51, biasOffset := 52, endOffset := 53, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 51, tritsLen := 1 }] }] },
    expected := "{\"block_rows\":64,\"layers\":[{\"bias_f32_offset\":24,\"bias_offset\":33,\"cols\":2,\"end_offset\":34,\"has_bias_f32\":true,\"index\":0,\"layer_offset\":7,\"row_blocks\":[{\"row_end\":2,\"row_start\":0,\"trits_len\":1,\"trits_offset\":32}],\"rows\":2,\"scales_offset\":16,\"trits_offset\":32},{\"bias_f32_offset\":null,\"bias_offset\":52,\"cols\":2,\"end_offset\":53,\"has_bias_f32\":false,\"index\":1,\"layer_offset\":34,\"row_blocks\":[{\"row_end\":2,\"row_start\":0,\"trits_len\":1,\"trits_offset\":51}],\"rows\":2,\"scales_offset\":43,\"trits_offset\":51}],\"magic\":\"WSP2-IDX\",\"source_bytes\":61,\"source_checksum\":17871565200738956820,\"version\":1}" }
]

set_option maxRecDepth 200000 in
theorem index_json_parse_agree : jsonParseCases.all JsonParseCase.agree = true := by decide

set_option maxRecDepth 200000 in
theorem index_json_render_agree : jsonRenderCases.all JsonRenderCase.agree = true := by decide

end Wsp2IndexJsonVectors

section Wsp2WireVectors

structure WireEncCase where
name : String
file : TritFormal.WSP.WFile
expected : List Nat
deriving DecidableEq

def WireEncCase.agree (c : WireEncCase) : Bool :=
decide (TritFormal.WSP.toWsp2 c.file = some c.expected)

structure WireDecCase where
name : String
bytes : List Nat
expected : Option TritFormal.WSP.WFile
deriving DecidableEq

def WireDecCase.agree (c : WireDecCase) : Bool :=
decide (TritFormal.WSP.decFile c.bytes = c.expected)

/-- Rust 真跑 `to_wsp2` 的编码用例表（期望字节逐字节来自实现）。 -/
def wireEncCases : List WireEncCase := [
  { name := "single_no_bias",
    file := { layers := [{ rows := 2, cols := 2, scales := [0, 0, 128, 63, 0, 0, 128, 63], biasF := [], trits := [.False, .False, .False, .False], bias := [.False, .True], resid := false }] },
    expected := [87, 83, 80, 50, 2, 1, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 128, 63, 0, 8, 92, 151, 134, 165, 225, 202, 196, 252] },
  { name := "two_layer_with_bias_f32",
    file := { layers := [{ rows := 3, cols := 2, scales := [0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63], biasF := [0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64], trits := [.False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False], resid := false }, { rows := 2, cols := 3, scales := [0, 0, 128, 63, 0, 0, 0, 64], biasF := [], trits := [.False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown], resid := false }] },
    expected := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 123, 210, 116, 31, 194, 251, 232, 145] },
  { name := "padding_rows5",
    file := { layers := [{ rows := 5, cols := 3, scales := [0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63], biasF := [], trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False, .True, .Unknown], resid := false }] },
    expected := [87, 83, 80, 50, 2, 1, 0, 5, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 134, 1, 232, 29, 172, 212, 208, 240, 206, 118] },
  { name := "bias_f32_rows5",
    file := { layers := [{ rows := 5, cols := 2, scales := [0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63], biasF := [0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 192, 63, 0, 0, 0, 64, 0, 0, 32, 64], trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False], bias := [.True, .Unknown, .False, .True, .Unknown], resid := false }] },
    expected := [87, 83, 80, 50, 2, 1, 0, 5, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 192, 63, 0, 0, 0, 64, 0, 0, 32, 64, 36, 73, 2, 134, 1, 9, 2, 203, 234, 245, 244, 160, 30] }
]

/-- Rust 真跑 `from_wsp2` 的解码用例表（成功给出完整 WFile，失败为 none）。 -/
def wireDecCases : List WireDecCase := [
  { name := "valid_two_layer_bias_f32",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 123, 210, 116, 31, 194, 251, 232, 145],
    expected := some { layers := [{ rows := 3, cols := 2, scales := [0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63], biasF := [0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64], trits := [.False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False], resid := false }, { rows := 2, cols := 3, scales := [0, 0, 128, 63, 0, 0, 0, 64], biasF := [], trits := [.False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown], resid := false }] } },
  { name := "valid_single_no_bias",
    bytes := [87, 83, 80, 50, 2, 1, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 128, 63, 0, 8, 92, 151, 134, 165, 225, 202, 196, 252],
    expected := some { layers := [{ rows := 2, cols := 2, scales := [0, 0, 128, 63, 0, 0, 128, 63], biasF := [], trits := [.False, .False, .False, .False], bias := [.False, .True], resid := false }] } },
  { name := "valid_padding_rows5",
    bytes := [87, 83, 80, 50, 2, 1, 0, 5, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 134, 1, 232, 29, 172, 212, 208, 240, 206, 118],
    expected := some { layers := [{ rows := 5, cols := 3, scales := [0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63], biasF := [], trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False, .True, .Unknown], resid := false }] } },
  { name := "valid_bias_f32_rows5",
    bytes := [87, 83, 80, 50, 2, 1, 0, 5, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 192, 63, 0, 0, 0, 64, 0, 0, 32, 64, 36, 73, 2, 134, 1, 9, 2, 203, 234, 245, 244, 160, 30],
    expected := some { layers := [{ rows := 5, cols := 2, scales := [0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63], biasF := [0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 192, 63, 0, 0, 0, 64, 0, 0, 32, 64], trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False], bias := [.True, .Unknown, .False, .True, .Unknown], resid := false }] } },
  { name := "valid_v1",
    bytes := [87, 83, 80, 50, 1, 1, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 128, 63, 0, 0, 128, 63, 0, 8, 173, 185, 184, 14, 115, 131, 22, 215],
    expected := some { layers := [{ rows := 2, cols := 2, scales := [0, 0, 128, 63, 0, 0, 128, 63], biasF := [], trits := [.False, .False, .False, .False], bias := [.False, .True], resid := false }] } },
  { name := "too_short_14",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0],
    expected := none },
  { name := "bad_magic",
    bytes := [86, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 80, 17, 185, 232, 142, 170, 145, 3],
    expected := none },
  { name := "bad_version_3",
    bytes := [87, 83, 80, 50, 3, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 156, 237, 77, 0, 215, 77, 37, 120],
    expected := none },
  { name := "bad_version_0",
    bytes := [87, 83, 80, 50, 0, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 89, 6, 194, 188, 41, 141, 104, 25],
    expected := none },
  { name := "bad_checksum",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 123, 210, 116, 31, 194, 251, 232, 144],
    expected := none },
  { name := "zero_layers",
    bytes := [87, 83, 80, 50, 2, 0, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 161, 181, 104, 26, 110, 12, 151, 111],
    expected := none },
  { name := "layers_4097",
    bytes := [87, 83, 80, 50, 2, 1, 16, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 224, 119, 43, 178, 161, 195, 120, 211],
    expected := none },
  { name := "rows_zero",
    bytes := [87, 83, 80, 50, 2, 2, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 200, 58, 146, 14, 192, 37, 129, 54],
    expected := none },
  { name := "cols_zero",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 17, 2, 127, 201, 71, 7, 255, 150],
    expected := none },
  { name := "allocation_guard_rows_max",
    bytes := [87, 83, 80, 50, 2, 2, 0, 255, 255, 255, 255, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 100, 115, 56, 37, 39, 126, 211, 32],
    expected := none },
  { name := "unknown_flags_2",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 232, 156, 26, 167, 91, 3, 8, 160],
    expected := none },
  { name := "unknown_flags_3",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 241, 109, 194, 188, 252, 213, 12, 182],
    expected := none },
  { name := "flag_bias_without_bias_f32",
    bytes := [87, 83, 80, 50, 2, 1, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 63, 0, 0, 128, 63, 0, 8, 151, 188, 168, 27, 135, 147, 2, 47],
    expected := none },
  { name := "scale_zero",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 181, 0, 161, 174, 128, 29, 168, 252],
    expected := none },
  { name := "scale_neg_zero",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 0, 128, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 53, 181, 208, 203, 26, 182, 25, 254],
    expected := none },
  { name := "scale_nan",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 192, 127, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 242, 216, 15, 217, 95, 162, 164, 215],
    expected := none },
  { name := "scale_negative",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 191, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 114, 1, 242, 208, 180, 93, 230, 62],
    expected := none },
  { name := "scale_inf",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 127, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 178, 122, 131, 253, 209, 13, 136, 240],
    expected := none },
  { name := "bias_f32_nan",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 192, 127, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 251, 200, 144, 134, 208, 23, 240, 111],
    expected := none },
  { name := "bias_f32_inf",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 128, 127, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 59, 245, 47, 44, 167, 152, 98, 138],
    expected := none },
  { name := "bad_trit_code3",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 255, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 250, 197, 239, 44, 174, 144, 144, 222],
    expected := none },
  { name := "bad_bias_code3",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 255, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 200, 208, 47, 121, 20, 141, 90, 161],
    expected := none },
  { name := "truncated_payload",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 31, 184, 212, 114, 133, 0, 16, 214],
    expected := none },
  { name := "trailing_payload_byte",
    bytes := [87, 83, 80, 50, 2, 2, 0, 3, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 128, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 9, 6, 2, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 0, 64, 36, 9, 6, 0, 1, 167, 129, 115, 219, 69, 182, 99],
    expected := none },
  { name := "shape_mismatch",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 63, 0, 0, 128, 63, 0, 8, 1, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 63, 36, 1, 127, 208, 153, 229, 142, 150, 31, 36],
    expected := none }
]

set_option maxRecDepth 200000 in
/-- WSP2 编码与 Rust 逐字节一致：v2、bias_f32、2-bit 补齐全覆盖。 -/
theorem wire_encode_agree : wireEncCases.all WireEncCase.agree = true := by decide

set_option maxRecDepth 200000 in
/-- WSP2 解码与 Rust 逐例一致：v2/v1、坏头/坏校验、护栏、非法位模式与形状拒绝。 -/
theorem wire_decode_agree : wireDecCases.all WireDecCase.agree = true := by decide

end Wsp2WireVectors

section RepairCoreVectors

open TritFormal.WSP
open TritFormal.WSP.NetF32
open TritFormal.WSP.RepairSearch
open TritFormal.WSP.RepairCore

structure RcOptsCase where
maxEdits : Nat
beamWidth : Nat
exhaustivePairs : Nat
exhaustiveStates : Nat
scopeNone : Bool
rowOps : Bool
keepNone : Bool
deriving DecidableEq

def RcOptsCase.agree (c : RcOptsCase) : Bool :=
defaultROpts.maxEdits == c.maxEdits &&
defaultROpts.beamWidth == c.beamWidth &&
defaultROpts.exhaustivePairs == c.exhaustivePairs &&
defaultROpts.exhaustiveStates == c.exhaustiveStates &&
defaultROpts.scope.isNone == c.scopeNone &&
defaultROpts.rowOps == c.rowOps &&
defaultROpts.keepTable.isNone == c.keepNone

/-- Rust `RepairOptions::default()` 的 7 个字段。 -/
def rcOptsCases : List RcOptsCase := [
{ maxEdits := 8, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scopeNone := true, rowOps := false, keepNone := true }
]

theorem rc_opts_agree : rcOptsCases.all RcOptsCase.agree = true := by decide

structure RcSoftplusCase where
name : String
input : UInt32
output : UInt32
passthrough : Bool
deriving DecidableEq

def RcSoftplusCase.agree (c : RcSoftplusCase) : Bool :=
isGtTwenty c.input == c.passthrough &&
softplusBits c.input == c.output

/-- Rust 分段多项式 `softplus` 的直通分支与位模式。 -/
def rcSoftplusCases : List RcSoftplusCase := [
  { name := "sp_zero", input := 0, output := 1060204706, passthrough := false },
  { name := "sp_neg_zero", input := 2147483648, output := 1060204706, passthrough := false },
  { name := "sp_one", input := 1065353216, output := 1067981071, passthrough := false },
  { name := "sp_neg_one", input := 3212836864, output := 1050698811, passthrough := false },
  { name := "sp_four", input := 1082130432, output := 1082168474, passthrough := false },
  { name := "sp_neg_four", input := 3229614080, output := 1016371808, passthrough := false },
  { name := "sp_ten", input := 1092616192, output := 1092616255, passthrough := false },
  { name := "sp_neg_ten", input := 3240099840, output := 947551200, passthrough := false },
  { name := "sp_neg_twenty", input := 3248488448, output := 904689997, passthrough := false },
  { name := "sp_below_neg_twenty", input := 3248488449, output := 0, passthrough := false },
  { name := "sp_twenty", input := 1101004800, output := 1101004801, passthrough := false },
  { name := "sp_above_twenty", input := 1101004801, output := 1101004801, passthrough := true },
  { name := "sp_twenty_five", input := 1103626240, output := 1103626240, passthrough := true },
  { name := "sp_hundred", input := 1120403456, output := 1120403456, passthrough := true },
  { name := "sp_pos_inf", input := 2139095040, output := 2139095040, passthrough := true },
  { name := "sp_neg_inf", input := 4286578688, output := 0, passthrough := false },
  { name := "sp_qnan", input := 2143289344, output := 2143289344, passthrough := false },
  { name := "sp_snan", input := 2139095041, output := 2143289344, passthrough := false },
  { name := "sp_neg_qnan", input := 4290772992, output := 2143289344, passthrough := false },
  { name := "sp_min_subnormal", input := 1, output := 1060204706, passthrough := false },
  { name := "sp_neg_tiny", input := 2147483649, output := 1060204706, passthrough := false },
  { name := "sp_max_finite", input := 2139095039, output := 2139095039, passthrough := true },
  { name := "sp_neg_max_finite", input := 4286578687, output := 0, passthrough := false }
]

set_option maxRecDepth 1000000 in
theorem rc_softplus_agree : rcSoftplusCases.all RcSoftplusCase.agree = true := by decide

structure RcEnergyCase where
name : String
layers : List LayerF
inputs : List (List Trit)
wants : List (List Trit)
keepLoss : Option Nat
expected : Option UInt32
deriving DecidableEq

def RcEnergyCase.agree (c : RcEnergyCase) : Bool :=
energyF c.layers c.inputs c.wants c.keepLoss == c.expected

/-- Rust `repair/energy.rs` 的 readout / target 分支 / 累加 / keep 项用例。 -/
def rcEnergyCases : List RcEnergyCase := [
  { name := "energy_basic_mix",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := false }],
    inputs := [[Ternary.True, Ternary.False], [Ternary.False, Ternary.Unknown]],
    wants := [[Ternary.True, Ternary.Unknown], [Ternary.Unknown, Ternary.False]],
    keepLoss := none,
    expected := some 1075606434 },
  { name := "energy_keep_exact_zero",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := false }],
    inputs := [[Ternary.True, Ternary.False], [Ternary.False, Ternary.Unknown]],
    wants := [[Ternary.True, Ternary.Unknown], [Ternary.Unknown, Ternary.False]],
    keepLoss := some 0,
    expected := some 1075606434 },
  { name := "energy_keep_mismatch",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := false }],
    inputs := [[Ternary.True, Ternary.False], [Ternary.False, Ternary.Unknown]],
    wants := [[Ternary.True, Ternary.Unknown], [Ternary.Unknown, Ternary.False]],
    keepLoss := some 2,
    expected := some 1102286452 },
  { name := "energy_overflow_inf",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.True], scales := [2139095039], biasF := [], resid := false }],
    inputs := [[Ternary.True], [Ternary.False]],
    wants := [[Ternary.False], [Ternary.Unknown]],
    keepLoss := none,
    expected := some 2139095040 },
  { name := "energy_multi_layer",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.True, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1069547520], biasF := [], resid := false }, { rows := 2, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1048576000], biasF := [], resid := false }],
    inputs := [[Ternary.True, Ternary.False]],
    wants := [[Ternary.True, Ternary.Unknown]],
    keepLoss := none,
    expected := some 1065406816 },
  { name := "energy_readout_shape_error",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := false }],
    inputs := [[Ternary.True, Ternary.False, Ternary.Unknown]],
    wants := [[Ternary.True, Ternary.Unknown]],
    keepLoss := none,
    expected := none }
]

set_option maxRecDepth 1000000 in
theorem rc_energy_agree : rcEnergyCases.all RcEnergyCase.agree = true := by decide

end RepairCoreVectors

section GaugeChoices

open TritFormal.WSP
open TritFormal.WSP.CanonicalKey
open TritFormal.WSP.GaugeCandidate
open TritFormal.WSP.GaugeRowTable
open TritFormal.WSP.GaugeChoiceFast

/-- `choices_at_min_layer_key` 对拍层：只含 layerKey 会用到的字段。 -/
structure ChoiceLayerCase where
  rows : Nat
  cols : Nat
  w : List (List Trit)
  b : List Trit

def ChoiceLayerCase.toLayer (c : ChoiceLayerCase) : Layer :=
  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, s := [] }

/-- 单层候选过滤的逐分支读数：行表、allowed 表、kept 与 skipped。 -/
structure ChoiceCase where
  name : String
  layer : ChoiceLayerCase
  rk : List (List Int)
  allowed : List Bool
  kept : List Nat
  skipped : Nat

/-- Lean 行表、预筛表与 `(kept, skipped)` 与 Rust 逐分支一致。 -/
def ChoiceCase.agree (c : ChoiceCase) : Bool :=
  let l := c.layer.toLayer
  decide (rowKeys l = c.rk) &&
  decide (rowAllowedTable l = c.allowed) &&
  decide (choicesAtMinLayerKeyFast l = (c.kept, c.skipped))

/-- Rust 侧真跑 `choices_at_min_layer_key` 得到的逐分支用例表。 -/
def choiceCases : List ChoiceCase := [
  { name := "choices_1x1_pos", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown] }, rk := [[1], [-1]], allowed := [false, true], kept := [1], skipped := 1 },
  { name := "choices_1x2_zero_tie", layer := { rows := 1, cols := 2, w := [[.Unknown, .Unknown]], b := [.Unknown] }, rk := [[0, 0], [0, 0]], allowed := [true, true], kept := [0, 1], skipped := 0 },
  { name := "choices_2x2_duplicate_rows", layer := { rows := 2, cols := 2, w := [[.True, .Unknown], [.True, .Unknown]], b := [.Unknown, .Unknown] }, rk := [[1, 0], [-1, 0], [1, 0], [-1, 0]], allowed := [false, true, false, true], kept := [3, 7], skipped := 6 },
  { name := "choices_2x2_row_bias", layer := { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .True] }, rk := [[1, 0], [-1, 0], [0, 1], [0, -1]], allowed := [false, true, false, false], kept := [3], skipped := 7 },
  { name := "choices_2x3_varied", layer := { rows := 2, cols := 3, w := [[.True, .Unknown, .False], [.Unknown, .True, .True]], b := [.Unknown, .False] }, rk := [[1, 0, -1], [-1, 0, 1], [0, 1, 1], [0, -1, -1]], allowed := [false, true, false, false], kept := [3], skipped := 7 },
  { name := "choices_3x2_duplicate_rows", layer := { rows := 3, cols := 2, w := [[.True, .False], [.Unknown, .Unknown], [.True, .False]], b := [.Unknown, .Unknown, .Unknown] }, rk := [[1, -1], [-1, 1], [0, 0], [0, 0], [1, -1], [-1, 1]], allowed := [false, true, false, false, false, true], kept := [11, 15, 35, 39], skipped := 44 },
  { name := "choices_3x3_zero_all_kept", layer := { rows := 3, cols := 3, w := [[.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown]], b := [.Unknown, .Unknown, .Unknown] }, rk := [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]], allowed := [true, true, true, true, true, true], kept := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47], skipped := 0 }
]

/-- 首行预筛、行表最小值与 kept/skipped 与 Rust 逐例一致。 -/
theorem gauge_choices_agree : choiceCases.all ChoiceCase.agree = true := by decide

end GaugeChoices

end WspVectors
