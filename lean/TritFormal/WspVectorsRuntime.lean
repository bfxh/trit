/-
自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`
来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply` / `Journal::undo` / `plan::verify_plan`）
-/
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

section Wsp2GeomVectors

open TritFormal.WSP
open TritFormal.WSP.Wsp2Geom

structure GeomCase where
  name : String
  index : GeomIndex
  expected : Bool
  deriving DecidableEq

def GeomCase.agree (c : GeomCase) : Bool :=
  decide (check c.index = c.expected)

/-- Rust 真跑 `BlockIndex::from_json`（先做字段检查，再走 `geom::check`）得到的用例表。 -/
def geomCases : List GeomCase := [
  { name := "valid_two_layers_biasf",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := true },
  { name := "overlap_layers",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 628, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "scales_offset_shift",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 17, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "bias_f32_end_shift",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 17, biasFOffset := some 297, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "trits_bias_offset_shift",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 612, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "bias_end_offset_shift",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 630, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "end_beyond_source",
    index := { sourceBytes := 681, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "row_block_start_gap",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 65, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "row_block_end_past_rows",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 71, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "row_block_missing_tail",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "row_block_before_trits",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 575, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "row_block_past_trits",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 1032 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "single_block_split",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 70, tritsOffset := 576, tritsLen := 35 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := true },
  { name := "row_block_offset_formula",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 577, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "row_block_zero_rows",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 0, tritsOffset := 576, tritsLen := 1 }, { rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "rows_mul_overflow",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 9223372036854775807, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false },
  { name := "cols_mul_overflow",
    index := { sourceBytes := 690, layers := [{ index := 0, rows := 70, cols := 9223372036854775807, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 296, tritsOffset := 576, biasOffset := 611, endOffset := 629, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 576, tritsLen := 32 }, { rowStart := 64, rowEnd := 70, tritsOffset := 608, tritsLen := 3 }] }, { index := 1, rows := 2, cols := 70, hasBiasF := false, layerOffset := 629, scalesOffset := 638, biasFOffset := none, tritsOffset := 646, biasOffset := 681, endOffset := 682, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 646, tritsLen := 35 }] }] },
    expected := false }
]

/-- 索引几何校验与 Rust 逐例一致：合法索引接受，越界/重叠/行块缺口拒绝。 -/
theorem geom_accept_agree : geomCases.all GeomCase.agree = true := by decide

end Wsp2GeomVectors

section Wsp2ScanVectors

open TritFormal.WSP
open TritFormal.WSP.Wsp2Scan

structure ScanCase where
  name : String
  bytes : List Nat
  expected : Option ScanIndex
  deriving DecidableEq

def ScanCase.agree (c : ScanCase) : Bool :=
  decide (scan c.bytes = c.expected)

/-- Rust 真跑 `BlockIndex::scan` 得到的扫描用例表。 -/
def scanCases : List ScanCase := [
  { name := "valid_two_layers",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 213, 73, 8, 166, 188, 15, 61, 35],
    expected := some { sourceBytes := 49, sourceChecksum := 2539203067820657109, blockRows := 64, layers := [{ index := 0, rows := 2, cols := 2, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 24, biasOffset := 25, endOffset := 26, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 24, tritsLen := 1 }] }, { index := 1, rows := 1, cols := 2, hasBiasF := false, layerOffset := 26, scalesOffset := 35, biasFOffset := none, tritsOffset := 39, biasOffset := 40, endOffset := 41, rowBlocks := [{ rowStart := 0, rowEnd := 1, tritsOffset := 39, tritsLen := 1 }] }] } },
  { name := "valid_bias_f32",
    bytes := [87, 83, 80, 50, 2, 1, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 0, 63, 0, 0, 192, 63, 36, 6, 2, 246, 120, 154, 215, 225, 25, 37],
    expected := some { sourceBytes := 42, sourceChecksum := 2673416169946936834, blockRows := 64, layers := [{ index := 0, rows := 2, cols := 2, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := some 24, tritsOffset := 32, biasOffset := 33, endOffset := 34, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 32, tritsLen := 1 }] }] } },
  { name := "valid_multi_blocks",
    bytes := [87, 83, 80, 50, 2, 1, 0, 65, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 1, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 26, 202, 13, 195, 30, 208, 82, 232],
    expected := some { sourceBytes := 318, sourceChecksum := 16740671595429612058, blockRows := 64, layers := [{ index := 0, rows := 65, cols := 1, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 276, biasOffset := 293, endOffset := 310, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 276, tritsLen := 16 }, { rowStart := 64, rowEnd := 65, tritsOffset := 292, tritsLen := 1 }] }] } },
  { name := "valid_version_one",
    bytes := [87, 83, 80, 50, 1, 1, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 128, 63, 0, 0, 128, 63, 85, 5, 151, 65, 145, 15, 115, 98, 21, 216],
    expected := some { sourceBytes := 33, sourceChecksum := 15570459533025296791, blockRows := 64, layers := [{ index := 0, rows := 2, cols := 2, hasBiasF := false, layerOffset := 7, scalesOffset := 15, biasFOffset := none, tritsOffset := 23, biasOffset := 24, endOffset := 25, rowBlocks := [{ rowStart := 0, rowEnd := 2, tritsOffset := 23, tritsLen := 1 }] }] } },
  { name := "too_short",
    bytes := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
    expected := none },
  { name := "bad_checksum",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 213, 73, 8, 166, 188, 15, 61, 34],
    expected := none },
  { name := "bad_magic",
    bytes := [168, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 216, 60, 31, 153, 206, 190, 174, 26],
    expected := none },
  { name := "bad_version",
    bytes := [87, 83, 80, 50, 3, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 166, 32, 241, 89, 162, 243, 226, 21],
    expected := none },
  { name := "zero_layers",
    bytes := [87, 83, 80, 50, 2, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 163, 23, 189, 244, 138, 128, 164, 231],
    expected := none },
  { name := "too_many_layers",
    bytes := [87, 83, 80, 50, 2, 1, 16, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 154, 133, 194, 19, 100, 199, 224, 42],
    expected := none },
  { name := "empty_rows",
    bytes := [87, 83, 80, 50, 2, 2, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 83, 2, 229, 236, 181, 61, 168, 20],
    expected := none },
  { name := "empty_cols",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 179, 243, 183, 102, 206, 129, 232, 245],
    expected := none },
  { name := "unknown_flags_2",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 83, 80, 55, 255, 9, 220, 183, 32],
    expected := none },
  { name := "unknown_flags_255",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 255, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 70, 124, 206, 174, 99, 33, 221, 194],
    expected := none },
  { name := "allocation_guard_rows",
    bytes := [87, 83, 80, 50, 2, 2, 0, 232, 3, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 246, 24, 41, 253, 173, 156, 84, 173],
    expected := none },
  { name := "truncated_trits",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 133, 142, 31, 228, 160, 50, 178, 87],
    expected := none },
  { name := "extra_tail",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 0, 239, 116, 21, 32, 142, 146, 11, 233],
    expected := none },
  { name := "bias_flag_without_bytes",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 60, 124, 221, 61, 50, 244, 232, 54],
    expected := none },
  { name := "version_one_with_flags",
    bytes := [87, 83, 80, 50, 1, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 36, 6, 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 4, 2, 156, 19, 1, 213, 250, 248, 114, 104],
    expected := none },
  { name := "truncated_scales",
    bytes := [87, 83, 80, 50, 2, 2, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 128, 62, 107, 76, 86, 156, 204, 205, 210, 101],
    expected := none }
]

set_option maxRecDepth 100000 in
/-- WSP2 扫描结果与 Rust 逐例一致：合法字节得到索引，截断/坏头/越界拒绝。 -/
theorem scan_agree : scanCases.all ScanCase.agree = true := by decide

end Wsp2ScanVectors

section Wsp2IndexReadVectors

open TritFormal.WSP.Wsp2Scan
open TritFormal.WSP.Wsp2IndexRead

inductive ReadOp where
| readLayer (layer : Nat)
| readRows (layer rowStart rows : Nat)
deriving DecidableEq

def ReadOp.run (idx : ScanIndex) (bytes : List Nat) : ReadOp → Option ReadLayer
| .readLayer layer => TritFormal.WSP.Wsp2IndexRead.readLayer idx bytes layer
| .readRows layer rowStart rows => TritFormal.WSP.Wsp2IndexRead.readRows idx bytes layer rowStart rows

structure ReadCase where
name : String
index : ScanIndex
bytes : List Nat
op : ReadOp
expected : Option ReadLayer
deriving DecidableEq

def ReadCase.agree (c : ReadCase) : Bool :=
decide (c.op.run c.index c.bytes = c.expected)

/-- Rust 真跑 `BlockIndex::read_layer` / `read_rows` 得到的读取用例表。 -/
def readCases : List ReadCase := [
  { name := "small_layer0",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readLayer 0,
    expected := some { rows := 5, cols := 4, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown], bias := [.True, .Unknown, .False, .True, .Unknown], scales := [1048576000, 1056964608, 1061158912, 1065353216, 1067450368], biasF := [] } },
  { name := "small_layer1_bias_f32",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readLayer 1,
    expected := some { rows := 3, cols := 5, hasBiasF := true, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False], scales := [1048576000, 1056964608, 1061158912], biasF := [1056964608, 1069547520, 1075838976] } },
  { name := "small_layer_out_of_range",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readLayer 2,
    expected := none },
  { name := "small_rows_full",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 0 0 5,
    expected := some { rows := 5, cols := 4, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown], bias := [.True, .Unknown, .False, .True, .Unknown], scales := [1048576000, 1056964608, 1061158912, 1065353216, 1067450368], biasF := [] } },
  { name := "small_rows_prefix",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 1 1 2,
    expected := some { rows := 2, cols := 5, hasBiasF := true, trits := [.True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.Unknown, .False], scales := [1056964608, 1061158912], biasF := [1069547520, 1075838976] } },
  { name := "small_rows_zero",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 0 2 0,
    expected := none },
  { name := "small_rows_past_end",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 0 4 2,
    expected := none },
  { name := "small_rows_bad_layer",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 2 0 1,
    expected := none },
  { name := "small_read_layer_bad_len",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93],
    op := .readLayer 0,
    expected := none },
  { name := "small_read_layer_bad_tail",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 51],
    op := .readLayer 0,
    expected := none },
  { name := "small_read_rows_bad_tail",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 51],
    op := .readRows 0 0 2,
    expected := none },
  { name := "small_read_layer_bad_trit",
    index := { sourceBytes := 89, sourceChecksum := 2054438127642674312, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 255, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 136, 4, 41, 155, 151, 212, 130, 28],
    op := .readLayer 0,
    expected := none },
  { name := "small_read_rows_bad_trit",
    index := { sourceBytes := 89, sourceChecksum := 2054438127642674312, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 255, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 136, 4, 41, 155, 151, 212, 130, 28],
    op := .readRows 0 0 1,
    expected := none },
  { name := "small_read_layer_bad_scale",
    index := { sourceBytes := 89, sourceChecksum := 511917008113786624, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 192, 127, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 0, 95, 26, 127, 206, 177, 26, 7],
    op := .readLayer 0,
    expected := none },
  { name := "small_read_layer_bad_bias_f32",
    index := { sourceBytes := 89, sourceChecksum := 9842915121048775509, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 127, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 85, 235, 110, 16, 39, 15, 153, 136],
    op := .readLayer 1,
    expected := none },
  { name := "multi_layer_read_layer",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readLayer 0,
    expected := some { rows := 66, cols := 3, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False], scales := [1048576000, 1056964608, 1061158912, 1065353216, 1067450368, 1069547520, 1071644672, 1073741824, 1074790400, 1075838976, 1076887552, 1077936128, 1078984704, 1080033280, 1081081856, 1082130432, 1082654720, 1083179008, 1083703296, 1084227584, 1084751872, 1085276160, 1085800448, 1086324736, 1086849024, 1087373312, 1087897600, 1088421888, 1088946176, 1089470464, 1089994752, 1090519040, 1090781184, 1091043328, 1091305472, 1091567616, 1091829760, 1092091904, 1092354048, 1092616192, 1092878336, 1093140480, 1093402624, 1093664768, 1093926912, 1094189056, 1094451200, 1094713344, 1094975488, 1095237632, 1095499776, 1095761920, 1096024064, 1096286208, 1096548352, 1096810496, 1097072640, 1097334784, 1097596928, 1097859072, 1098121216, 1098383360, 1098645504, 1098907648, 1099038720, 1099169792], biasF := [] } },
  { name := "multi_layer_rows_full",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readRows 0 0 66,
    expected := some { rows := 66, cols := 3, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False], scales := [1048576000, 1056964608, 1061158912, 1065353216, 1067450368, 1069547520, 1071644672, 1073741824, 1074790400, 1075838976, 1076887552, 1077936128, 1078984704, 1080033280, 1081081856, 1082130432, 1082654720, 1083179008, 1083703296, 1084227584, 1084751872, 1085276160, 1085800448, 1086324736, 1086849024, 1087373312, 1087897600, 1088421888, 1088946176, 1089470464, 1089994752, 1090519040, 1090781184, 1091043328, 1091305472, 1091567616, 1091829760, 1092091904, 1092354048, 1092616192, 1092878336, 1093140480, 1093402624, 1093664768, 1093926912, 1094189056, 1094451200, 1094713344, 1094975488, 1095237632, 1095499776, 1095761920, 1096024064, 1096286208, 1096548352, 1096810496, 1097072640, 1097334784, 1097596928, 1097859072, 1098121216, 1098383360, 1098645504, 1098907648, 1099038720, 1099169792], biasF := [] } },
  { name := "multi_layer_rows_within_block",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readRows 0 3 4,
    expected := some { rows := 4, cols := 3, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False, .True], scales := [1065353216, 1067450368, 1069547520, 1071644672], biasF := [] } },
  { name := "multi_layer_rows_span_blocks",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readRows 0 61 6,
    expected := none },
  { name := "multi_layer_rows_second_block",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readRows 0 64 1,
    expected := some { rows := 1, cols := 3, hasBiasF := false, trits := [.False, .Unknown, .True], bias := [.Unknown], scales := [1099038720], biasF := [] } }
]

set_option maxRecDepth 200000 in
/-- WSP2 索引读取与 Rust 逐例一致：整层/跨块/前缀读取逐字段相同，坏源/坏块/非法数值拒绝。 -/
theorem index_read_agree : readCases.all ReadCase.agree = true := by decide

end Wsp2IndexReadVectors

section Wsp2IndexIOVectors

open TritFormal.WSP.Wsp2Scan
open TritFormal.WSP.Wsp2IndexRead
open TritFormal.WSP.Wsp2IndexIO

inductive IOO where
| readLayer (layer : Nat)
| readRows (layer rowStart rows : Nat)
deriving DecidableEq

def IOO.run (idx : ScanIndex) (bytes : List Nat) : IOO → Option ReadLayer
| .readLayer layer => TritFormal.WSP.Wsp2IndexIO.readLayerIO idx bytes layer
| .readRows layer rowStart rows => TritFormal.WSP.Wsp2IndexIO.readRowsIO idx bytes layer rowStart rows

structure IOCase where
name : String
index : ScanIndex
bytes : List Nat
op : IOO
expected : Option ReadLayer
deriving DecidableEq

def IOCase.agree (c : IOCase) : Bool :=
decide (c.op.run c.index c.bytes = c.expected)

/-- Rust 真跑 `BlockIndex::read_layer_io` / `read_rows_io` 得到的读取用例表。 -/
def ioCases : List IOCase := [
  { name := "small_layer0",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readLayer 0,
    expected := some { rows := 5, cols := 4, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown], bias := [.True, .Unknown, .False, .True, .Unknown], scales := [1048576000, 1056964608, 1061158912, 1065353216, 1067450368], biasF := [] } },
  { name := "small_layer1_bias_f32",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readLayer 1,
    expected := some { rows := 3, cols := 5, hasBiasF := true, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False], scales := [1048576000, 1056964608, 1061158912], biasF := [1056964608, 1069547520, 1075838976] } },
  { name := "small_layer_out_of_range",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readLayer 2,
    expected := none },
  { name := "small_rows_full",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 0 0 5,
    expected := some { rows := 5, cols := 4, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown], bias := [.True, .Unknown, .False, .True, .Unknown], scales := [1048576000, 1056964608, 1061158912, 1065353216, 1067450368], biasF := [] } },
  { name := "small_rows_prefix",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 1 1 2,
    expected := some { rows := 2, cols := 5, hasBiasF := true, trits := [.True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.Unknown, .False], scales := [1056964608, 1061158912], biasF := [1069547520, 1075838976] } },
  { name := "small_rows_zero",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 0 2 0,
    expected := none },
  { name := "small_rows_past_end",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 0 4 2,
    expected := none },
  { name := "small_rows_bad_layer",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 2 0 1,
    expected := none },
  { name := "small_read_layer_bad_len",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93],
    op := .readLayer 0,
    expected := none },
  { name := "small_read_layer_bad_tail",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 51],
    op := .readLayer 0,
    expected := none },
  { name := "small_read_rows_bad_tail",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 51],
    op := .readRows 0 0 2,
    expected := none },
  { name := "small_read_layer_bad_trit",
    index := { sourceBytes := 89, sourceChecksum := 2054438127642674312, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 255, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 136, 4, 41, 155, 151, 212, 130, 28],
    op := .readLayer 0,
    expected := none },
  { name := "small_read_rows_bad_trit",
    index := { sourceBytes := 89, sourceChecksum := 2054438127642674312, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 255, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 136, 4, 41, 155, 151, 212, 130, 28],
    op := .readRows 0 0 1,
    expected := none },
  { name := "small_read_layer_bad_scale",
    index := { sourceBytes := 89, sourceChecksum := 511917008113786624, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 192, 127, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 0, 95, 26, 127, 206, 177, 26, 7],
    op := .readLayer 0,
    expected := none },
  { name := "small_read_layer_bad_bias_f32",
    index := { sourceBytes := 89, sourceChecksum := 9842915121048775509, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 127, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 85, 235, 110, 16, 39, 15, 153, 136],
    op := .readLayer 1,
    expected := none },
  { name := "multi_layer_read_layer",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readLayer 0,
    expected := some { rows := 66, cols := 3, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False], scales := [1048576000, 1056964608, 1061158912, 1065353216, 1067450368, 1069547520, 1071644672, 1073741824, 1074790400, 1075838976, 1076887552, 1077936128, 1078984704, 1080033280, 1081081856, 1082130432, 1082654720, 1083179008, 1083703296, 1084227584, 1084751872, 1085276160, 1085800448, 1086324736, 1086849024, 1087373312, 1087897600, 1088421888, 1088946176, 1089470464, 1089994752, 1090519040, 1090781184, 1091043328, 1091305472, 1091567616, 1091829760, 1092091904, 1092354048, 1092616192, 1092878336, 1093140480, 1093402624, 1093664768, 1093926912, 1094189056, 1094451200, 1094713344, 1094975488, 1095237632, 1095499776, 1095761920, 1096024064, 1096286208, 1096548352, 1096810496, 1097072640, 1097334784, 1097596928, 1097859072, 1098121216, 1098383360, 1098645504, 1098907648, 1099038720, 1099169792], biasF := [] } },
  { name := "multi_layer_rows_full",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readRows 0 0 66,
    expected := some { rows := 66, cols := 3, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False, .True, .Unknown, .False], scales := [1048576000, 1056964608, 1061158912, 1065353216, 1067450368, 1069547520, 1071644672, 1073741824, 1074790400, 1075838976, 1076887552, 1077936128, 1078984704, 1080033280, 1081081856, 1082130432, 1082654720, 1083179008, 1083703296, 1084227584, 1084751872, 1085276160, 1085800448, 1086324736, 1086849024, 1087373312, 1087897600, 1088421888, 1088946176, 1089470464, 1089994752, 1090519040, 1090781184, 1091043328, 1091305472, 1091567616, 1091829760, 1092091904, 1092354048, 1092616192, 1092878336, 1093140480, 1093402624, 1093664768, 1093926912, 1094189056, 1094451200, 1094713344, 1094975488, 1095237632, 1095499776, 1095761920, 1096024064, 1096286208, 1096548352, 1096810496, 1097072640, 1097334784, 1097596928, 1097859072, 1098121216, 1098383360, 1098645504, 1098907648, 1099038720, 1099169792], biasF := [] } },
  { name := "multi_layer_rows_within_block",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readRows 0 3 4,
    expected := some { rows := 4, cols := 3, hasBiasF := false, trits := [.False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True, .False, .Unknown, .True], bias := [.True, .Unknown, .False, .True], scales := [1065353216, 1067450368, 1069547520, 1071644672], biasF := [] } },
  { name := "multi_layer_rows_span_blocks",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readRows 0 61 6,
    expected := none },
  { name := "multi_layer_rows_second_block",
    index := { sourceBytes := 355, sourceChecksum := 4450924580911461435, blockRows := 64, layers := [{ index := 0, rows := 66, cols := 3, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 280, biasOffset := 330, endOffset := 347, rowBlocks := [{ rowStart := 0, rowEnd := 64, tritsOffset := 280, tritsLen := 48 }, { rowStart := 64, rowEnd := 66, tritsOffset := 328, tritsLen := 2 }] }] },
    bytes := [87, 83, 80, 50, 2, 1, 0, 66, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 0, 0, 192, 63, 0, 0, 224, 63, 0, 0, 0, 64, 0, 0, 16, 64, 0, 0, 32, 64, 0, 0, 48, 64, 0, 0, 64, 64, 0, 0, 80, 64, 0, 0, 96, 64, 0, 0, 112, 64, 0, 0, 128, 64, 0, 0, 136, 64, 0, 0, 144, 64, 0, 0, 152, 64, 0, 0, 160, 64, 0, 0, 168, 64, 0, 0, 176, 64, 0, 0, 184, 64, 0, 0, 192, 64, 0, 0, 200, 64, 0, 0, 208, 64, 0, 0, 216, 64, 0, 0, 224, 64, 0, 0, 232, 64, 0, 0, 240, 64, 0, 0, 248, 64, 0, 0, 0, 65, 0, 0, 4, 65, 0, 0, 8, 65, 0, 0, 12, 65, 0, 0, 16, 65, 0, 0, 20, 65, 0, 0, 24, 65, 0, 0, 28, 65, 0, 0, 32, 65, 0, 0, 36, 65, 0, 0, 40, 65, 0, 0, 44, 65, 0, 0, 48, 65, 0, 0, 52, 65, 0, 0, 56, 65, 0, 0, 60, 65, 0, 0, 64, 65, 0, 0, 68, 65, 0, 0, 72, 65, 0, 0, 76, 65, 0, 0, 80, 65, 0, 0, 84, 65, 0, 0, 88, 65, 0, 0, 92, 65, 0, 0, 96, 65, 0, 0, 100, 65, 0, 0, 104, 65, 0, 0, 108, 65, 0, 0, 112, 65, 0, 0, 116, 65, 0, 0, 120, 65, 0, 0, 124, 65, 0, 0, 128, 65, 0, 0, 130, 65, 0, 0, 132, 65, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 73, 146, 36, 9, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 97, 24, 134, 1, 59, 52, 72, 7, 83, 220, 196, 61],
    op := .readRows 0 64 1,
    expected := some { rows := 1, cols := 3, hasBiasF := false, trits := [.False, .Unknown, .True], bias := [.Unknown], scales := [1099038720], biasF := [] } },
  { name := "inconsistent_offset_some_flag_false_layer",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := false, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readLayer 1,
    expected := none },
  { name := "inconsistent_offset_some_flag_false_rows",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := false, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := false, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 1 1 2,
    expected := none },
  { name := "inconsistent_flag_true_offset_none_layer",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readLayer 0,
    expected := none },
  { name := "inconsistent_flag_true_offset_none_rows",
    index := { sourceBytes := 89, sourceChecksum := 3629127253915104405, blockRows := 64, layers := [{ index := 0, rows := 5, cols := 4, hasBiasF := true, layerOffset := 7, scalesOffset := 16, biasFOffset := none, tritsOffset := 36, biasOffset := 41, endOffset := 43, rowBlocks := [{ rowStart := 0, rowEnd := 5, tritsOffset := 36, tritsLen := 5 }] }, { index := 1, rows := 3, cols := 5, hasBiasF := true, layerOffset := 43, scalesOffset := 52, biasFOffset := some 64, tritsOffset := 76, biasOffset := 80, endOffset := 81, rowBlocks := [{ rowStart := 0, rowEnd := 3, tritsOffset := 76, tritsLen := 4 }] }] },
    bytes := [87, 83, 80, 50, 2, 2, 0, 5, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 128, 63, 0, 0, 160, 63, 36, 73, 146, 36, 73, 134, 1, 3, 0, 0, 0, 5, 0, 0, 0, 1, 0, 0, 128, 62, 0, 0, 0, 63, 0, 0, 64, 63, 0, 0, 0, 63, 0, 0, 192, 63, 0, 0, 32, 64, 36, 73, 146, 36, 6, 149, 116, 76, 110, 2, 64, 93, 50],
    op := .readRows 0 1 2,
    expected := none }
]

set_option maxRecDepth 200000 in
/-- WSP2 索引读取与 Rust 逐例一致：整层/跨块/前缀读取逐字段相同，坏源/坏块/非法数值拒绝。 -/
theorem index_io_agree : ioCases.all IOCase.agree = true := by decide

end Wsp2IndexIOVectors

section ProgramVectors

open TritFormal.WSP
open TritFormal.WSP.ProgramModel

structure ProgramRunCase where
  name : String
  initialSig : Nat
  readBefore : Bool
  beforeOk : Bool
  applyOk : Bool
  afterOk : Bool
  changedSig : Nat
  outcome : ProgramRun
  deriving DecidableEq

def ProgramRunCase.agree (c : ProgramRunCase) : Bool :=
  decide (runProgram { signature := c.initialSig }
    { readBefore := c.readBefore, beforeOk := c.beforeOk, applyOk := c.applyOk,
      afterOk := c.afterOk, changedSignature := c.changedSig } = c.outcome)

def programRunCases : List ProgramRunCase := [
  { name := "program_before_blocked", initialSig := 10565135468733683509, readBefore := true, beforeOk := false, applyOk := false, afterOk := false, changedSig := 0, outcome := ProgramRun.ok ({ applied := false, rolledBack := false, beforeOk := false, afterOk := false, beforeSignature := 10565135468733683509, changedSignature := 10565135468733683509, finalSignature := 10565135468733683509 }) { signature := 10565135468733683509 } },
  { name := "program_apply_error", initialSig := 10565135468733683509, readBefore := true, beforeOk := true, applyOk := false, afterOk := false, changedSig := 0, outcome := ProgramRun.error { signature := 10565135468733683509 } },
  { name := "program_after_failed_rollback", initialSig := 10565135468733683509, readBefore := true, beforeOk := true, applyOk := true, afterOk := false, changedSig := 2045019484368058675, outcome := ProgramRun.ok ({ applied := true, rolledBack := true, beforeOk := true, afterOk := false, beforeSignature := 10565135468733683509, changedSignature := 2045019484368058675, finalSignature := 10565135468733683509 }) { signature := 10565135468733683509 } },
  { name := "program_after_success", initialSig := 10565135468733683509, readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSig := 2045019484368058675, outcome := ProgramRun.ok ({ applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 10565135468733683509, changedSignature := 2045019484368058675, finalSignature := 2045019484368058675 }) { signature := 2045019484368058675 } },
  { name := "program_no_conditions", initialSig := 10565135468733683509, readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSig := 2045019484368058675, outcome := ProgramRun.ok ({ applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 10565135468733683509, changedSignature := 2045019484368058675, finalSignature := 2045019484368058675 }) { signature := 2045019484368058675 } },
  { name := "program_before_and_after_success", initialSig := 2045019484368058675, readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSig := 10565135468733683509, outcome := ProgramRun.ok ({ applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 2045019484368058675, changedSignature := 10565135468733683509, finalSignature := 10565135468733683509 }) { signature := 10565135468733683509 } },
  { name := "program_read_error", initialSig := 0, readBefore := false, beforeOk := false, applyOk := false, afterOk := false, changedSig := 0, outcome := ProgramRun.error { signature := 0 } }
]

theorem program_run_agree : programRunCases.all ProgramRunCase.agree = true := by decide

structure ScriptRunCase where
  name : String
  initialSig : Nat
  script : ScriptModel
  outcome : ScriptRun
  deriving DecidableEq

def ScriptRunCase.agree (c : ScriptRunCase) : Bool :=
  decide (runScript c.script { signature := c.initialSig } = c.outcome)

def scriptRunCases : List ScriptRunCase := [
  { name := "script_step_success", initialSig := 10565135468733683509, script := (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 2045019484368058675 }), outcome := ScriptRun.ok (ScriptReportModel.step { applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 10565135468733683509, changedSignature := 2045019484368058675, finalSignature := 2045019484368058675 }) { signature := 2045019484368058675 } },
  { name := "script_sequence_atomic_success", initialSig := 10565135468733683509, script := (ScriptModel.sequence true [(ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 2045019484368058675 }), (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 10565135468733683509 })]), outcome := ScriptRun.ok (ScriptReportModel.sequence true [(ScriptReportModel.step { applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 10565135468733683509, changedSignature := 2045019484368058675, finalSignature := 2045019484368058675 }), (ScriptReportModel.step { applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 2045019484368058675, changedSignature := 10565135468733683509, finalSignature := 10565135468733683509 })] false 10565135468733683509) { signature := 10565135468733683509 } },
  { name := "script_sequence_atomic_rollback", initialSig := 10565135468733683509, script := (ScriptModel.sequence true [(ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 2045019484368058675 }), (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := false, changedSignature := 10565135468733683509 })]), outcome := ScriptRun.ok (ScriptReportModel.sequence true [(ScriptReportModel.step { applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 10565135468733683509, changedSignature := 2045019484368058675, finalSignature := 2045019484368058675 }), (ScriptReportModel.step { applied := true, rolledBack := true, beforeOk := true, afterOk := false, beforeSignature := 2045019484368058675, changedSignature := 10565135468733683509, finalSignature := 2045019484368058675 })] true 10565135468733683509) { signature := 10565135468733683509 } },
  { name := "script_sequence_non_atomic_keeps", initialSig := 10565135468733683509, script := (ScriptModel.sequence false [(ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 2045019484368058675 }), (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := false, changedSignature := 10565135468733683509 })]), outcome := ScriptRun.ok (ScriptReportModel.sequence false [(ScriptReportModel.step { applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 10565135468733683509, changedSignature := 2045019484368058675, finalSignature := 2045019484368058675 }), (ScriptReportModel.step { applied := true, rolledBack := true, beforeOk := true, afterOk := false, beforeSignature := 2045019484368058675, changedSignature := 10565135468733683509, finalSignature := 2045019484368058675 })] false 2045019484368058675) { signature := 2045019484368058675 } },
  { name := "script_outer_continues_after_inner_non_atomic_failure", initialSig := 10565135468733683509, script := (ScriptModel.sequence true [(ScriptModel.sequence false [(ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 2045019484368058675 }), (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := false, changedSignature := 10565135468733683509 })]), (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 10565135468733683509 })]), outcome := ScriptRun.ok (ScriptReportModel.sequence true [(ScriptReportModel.sequence false [(ScriptReportModel.step { applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 10565135468733683509, changedSignature := 2045019484368058675, finalSignature := 2045019484368058675 }), (ScriptReportModel.step { applied := true, rolledBack := true, beforeOk := true, afterOk := false, beforeSignature := 2045019484368058675, changedSignature := 10565135468733683509, finalSignature := 2045019484368058675 })] false 2045019484368058675), (ScriptReportModel.step { applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 2045019484368058675, changedSignature := 10565135468733683509, finalSignature := 10565135468733683509 })] false 10565135468733683509) { signature := 10565135468733683509 } },
  { name := "script_when_matched", initialSig := 2045019484368058675, script := (ScriptModel.when true true (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 10565135468733683509 }) (some (ScriptModel.step { readBefore := false, beforeOk := false, applyOk := false, afterOk := false, changedSignature := 0 }))), outcome := ScriptRun.ok (ScriptReportModel.when true (some (ScriptReportModel.step { applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 2045019484368058675, changedSignature := 10565135468733683509, finalSignature := 10565135468733683509 })) 10565135468733683509) { signature := 10565135468733683509 } },
  { name := "script_when_otherwise", initialSig := 10565135468733683509, script := (ScriptModel.when true false (ScriptModel.step { readBefore := false, beforeOk := false, applyOk := false, afterOk := false, changedSignature := 0 }) (some (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 2045019484368058675 }))), outcome := ScriptRun.ok (ScriptReportModel.when false (some (ScriptReportModel.step { applied := true, rolledBack := false, beforeOk := true, afterOk := true, beforeSignature := 10565135468733683509, changedSignature := 2045019484368058675, finalSignature := 2045019484368058675 })) 2045019484368058675) { signature := 2045019484368058675 } },
  { name := "script_when_unmatched_none", initialSig := 2045019484368058675, script := (ScriptModel.when true false (ScriptModel.step { readBefore := false, beforeOk := false, applyOk := false, afterOk := false, changedSignature := 0 }) none), outcome := ScriptRun.ok (ScriptReportModel.when false none 2045019484368058675) { signature := 2045019484368058675 } },
  { name := "script_sequence_atomic_error_rolls_back", initialSig := 10565135468733683509, script := (ScriptModel.sequence true [(ScriptModel.step { readBefore := true, beforeOk := true, applyOk := true, afterOk := true, changedSignature := 2045019484368058675 }), (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := false, afterOk := false, changedSignature := 0 }), (ScriptModel.step { readBefore := false, beforeOk := false, applyOk := false, afterOk := false, changedSignature := 0 })]), outcome := ScriptRun.error { signature := 10565135468733683509 } },
  { name := "script_when_then_error", initialSig := 10565135468733683509, script := (ScriptModel.when true true (ScriptModel.step { readBefore := true, beforeOk := true, applyOk := false, afterOk := false, changedSignature := 0 }) none), outcome := ScriptRun.error { signature := 10565135468733683509 } }
]

theorem script_run_agree : scriptRunCases.all ScriptRunCase.agree = true := by decide

end ProgramVectors

section NetF32Vectors

open TritFormal.WSP
open TritFormal.WSP.NetF32

structure NfScalesCase where
name : String
rows : Nat
cols : Nat
trits : List Trit
bias : List Trit
scales : List UInt32
accepted : Bool
deriving DecidableEq

def NfScalesCase.agree (c : NfScalesCase) : Bool :=
(withScalesF c.rows c.cols c.trits c.bias c.scales).isSome == c.accepted

/-- Rust `Layer::with_scales` 的构造门用例。 -/
def nfScalesCases : List NfScalesCase := [
  { name := "valid_basic", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], accepted := true },
  { name := "rows_zero", rows := 0, cols := 2, trits := [], bias := [], scales := [], accepted := false },
  { name := "cols_zero", rows := 2, cols := 0, trits := [], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], accepted := false },
  { name := "trits_short", rows := 2, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], accepted := false },
  { name := "trits_long", rows := 2, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], accepted := false },
  { name := "bias_short", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216, 1056964608], accepted := false },
  { name := "bias_long", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True, Ternary.False], scales := [1065353216, 1056964608], accepted := false },
  { name := "scales_short", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216], accepted := false },
  { name := "scales_long", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1065353216, 1073741824], accepted := false },
  { name := "scale_zero", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [0], accepted := false },
  { name := "scale_neg_zero", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2147483648], accepted := false },
  { name := "scale_negative", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [3212836864], accepted := false },
  { name := "scale_inf", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2139095040], accepted := false },
  { name := "scale_neg_inf", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [4286578688], accepted := false },
  { name := "scale_qnan", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2143289344], accepted := false },
  { name := "scale_snan", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2139095041], accepted := false },
  { name := "scale_neg_nan", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [4290772992], accepted := false },
  { name := "scale_min_subnormal", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1], accepted := true },
  { name := "scale_max_finite", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2139095039], accepted := true },
  { name := "scale_one", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], accepted := true },
  { name := "scale_neg_tiny", rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [2147483649], accepted := false }
]

theorem nf_scales_agree : nfScalesCases.all NfScalesCase.agree = true := by decide

structure NfBiasCase where
name : String
rows : Nat
cols : Nat
trits : List Trit
bias : List Trit
scales : List UInt32
initial : List UInt32
values : List UInt32
expected : Option (List UInt32)
deriving DecidableEq

def NfBiasCase.startLayer (c : NfBiasCase) : LayerF :=
{ rows := c.rows, cols := c.cols, trits := c.trits, bias := c.bias
, scales := c.scales, biasF := c.initial, resid := false }

def NfBiasCase.agree (c : NfBiasCase) : Bool :=
((withBiasF32F c.startLayer c.values).map (fun l => l.biasF)) == c.expected

/-- Rust `Layer::with_bias_f32` 的写入 / 清空 / 拒绝用例。 -/
def nfBiasCases : List NfBiasCase := [
  { name := "set_valid", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1048576000, 3204448256], expected := some [1048576000, 3204448256] },
  { name := "set_zero_and_neg_zero", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [0, 2147483648], expected := some [0, 2147483648] },
  { name := "set_subnormal_and_max", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1, 2139095039], expected := some [1, 2139095039] },
  { name := "clear_already_empty", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [], expected := some [] },
  { name := "clear_existing", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [1048576000, 3204448256], values := [], expected := some [] },
  { name := "replace_existing", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [1048576000, 3204448256], values := [1069547520, 1075838976], expected := some [1069547520, 1075838976] },
  { name := "len_short", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1048576000], expected := none },
  { name := "len_long", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1048576000, 3204448256, 1065353216], expected := none },
  { name := "nan", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [1048576000, 2143289344], expected := none },
  { name := "inf", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [2139095040, 3204448256], expected := none },
  { name := "neg_inf", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [1048576000, 3204448256], values := [3204448256, 4286578688], expected := none },
  { name := "neg_nan", rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1056964608], initial := [], values := [4290772992, 0], expected := none }
]

theorem nf_bias_f32_agree : nfBiasCases.all NfBiasCase.agree = true := by decide

structure NfSignCase where
bits : UInt32
expected : Trit
deriving DecidableEq

def NfSignCase.agree (c : NfSignCase) : Bool := signF32 c.bits == c.expected

/-- `sign_f32` 对 -0.0 / NaN / ±∞ / subnormal / 有限非零的位模式判定。 -/
def nfSignCases : List NfSignCase := [
  { bits := 2147483648, expected := Ternary.Unknown },
  { bits := 0, expected := Ternary.Unknown },
  { bits := 2143289344, expected := Ternary.Unknown },
  { bits := 2139095041, expected := Ternary.Unknown },
  { bits := 4290772992, expected := Ternary.Unknown },
  { bits := 4286578689, expected := Ternary.Unknown },
  { bits := 2139095040, expected := Ternary.True },
  { bits := 4286578688, expected := Ternary.False },
  { bits := 1, expected := Ternary.True },
  { bits := 2147483649, expected := Ternary.False },
  { bits := 8388607, expected := Ternary.True },
  { bits := 2155872255, expected := Ternary.False },
  { bits := 8388608, expected := Ternary.True },
  { bits := 2155872256, expected := Ternary.False },
  { bits := 2139095039, expected := Ternary.True },
  { bits := 4286578687, expected := Ternary.False },
  { bits := 1065353216, expected := Ternary.True },
  { bits := 3212836864, expected := Ternary.False }
]

theorem nf_sign_f32_agree : nfSignCases.all NfSignCase.agree = true := by decide

structure NfReadoutCase where
name : String
layers : List LayerF
input : List UInt32
expected : Option (List UInt32)
deriving DecidableEq

def NfReadoutCase.agree (c : NfReadoutCase) : Bool :=
readoutF c.layers c.input == c.expected

/-- Rust `Net::readout` 的 f32 乘加 / 符号判决 / `raw_trit` 逐位用例。 -/
def nfReadoutCases : List NfReadoutCase := [
  { name := "single_layer_raw",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := false }],
    input := [1036831949, 1045220557],
    expected := some [1055286887, 3192704205] },
  { name := "single_layer_sequential_rounding",
    layers := [{ rows := 1, cols := 3, trits := [Ternary.True, Ternary.True, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1266679808, 1065353216, 1065353216],
    expected := some [1266679808] },
  { name := "single_layer_scale_roundtrip",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.True], scales := [1036831949], biasF := [], resid := false }],
    input := [1079194419],
    expected := some [1054615799] },
  { name := "single_layer_subnormal_scale",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1], biasF := [], resid := false }],
    input := [1056964608, 1069547520, 1077936128],
    expected := none },
  { name := "single_layer_overflow_inf",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.True], scales := [2139095039], biasF := [], resid := false }],
    input := [1073741824],
    expected := some [2139095040] },
  { name := "two_layer_with_bias_f32",
    layers := [{ rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1073741824], biasF := [1048576000, 3204448256], resid := false }],
    input := [1056964608, 3217031168, 1073741824],
    expected := some [1069547520, 3235905536] },
  { name := "two_layer_input_short",
    layers := [{ rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1073741824], biasF := [1048576000, 3204448256], resid := false }],
    input := [1056964608, 3217031168],
    expected := none },
  { name := "two_layer_input_long",
    layers := [{ rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1073741824], biasF := [1048576000, 3204448256], resid := false }],
    input := [1056964608, 3217031168, 1073741824, 0],
    expected := none },
  { name := "three_layer_sign_activate_raw_trit",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.True, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1069547520], biasF := [], resid := false }, { rows := 3, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.True, Ternary.False], scales := [1065353216, 1048576000, 1073741824], biasF := [], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.True, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1040187392], biasF := [], resid := false }],
    input := [1036831949, 3215353446],
    expected := some [1065353216, 0] },
  { name := "three_layer_negative_hidden",
    layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.True, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1069547520], biasF := [], resid := false }, { rows := 3, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.True, Ternary.False], scales := [1065353216, 1048576000, 1073741824], biasF := [], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.True, Ternary.Unknown, Ternary.True, Ternary.False], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1040187392], biasF := [], resid := false }],
    input := [3229614080, 3192704205],
    expected := some [3212836864, 1048576000] },
  { name := "bound_neg_zero",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2147483648],
    expected := some [0] },
  { name := "bound_pos_zero",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [0],
    expected := some [0] },
  { name := "bound_qnan",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2143289344],
    expected := some [0] },
  { name := "bound_snan",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2139095041],
    expected := some [0] },
  { name := "bound_neg_nan",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [4290772992],
    expected := some [0] },
  { name := "bound_pos_inf",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2139095040],
    expected := some [1065353216] },
  { name := "bound_neg_inf",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [4286578688],
    expected := some [3212836864] },
  { name := "bound_min_subnormal",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1],
    expected := some [1065353216] },
  { name := "bound_neg_min_subnormal",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2147483649],
    expected := some [3212836864] },
  { name := "bound_max_finite",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2139095039],
    expected := some [1065353216] },
  { name := "bound_neg_max_finite",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [4286578687],
    expected := some [3212836864] },
  { name := "bound_one",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1065353216],
    expected := some [1065353216] },
  { name := "bound_neg_one",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [3212836864],
    expected := some [3212836864] },
  { name := "first_layer_underflow_to_zero",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1056964608],
    expected := some [0] },
  { name := "first_layer_tie_even_to_pos",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1069547520],
    expected := some [1065353216] },
  { name := "first_layer_overflow_to_pos",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.True], scales := [2139095039], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [1073741824],
    expected := some [1065353216] },
  { name := "first_layer_nan_is_zero",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    input := [2143289344],
    expected := some [0] },
  { name := "residual_flags_ignored_by_readout",
    layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := true }, { rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := true }],
    input := [3221225472],
    expected := some [3212836864] }
]

set_option maxRecDepth 200000 in
theorem nf_readout_agree : nfReadoutCases.all NfReadoutCase.agree = true := by decide

structure NfPermuteCase where
name : String
layers : List LayerF
layer : Nat
perm : List Nat
expected : Option (List LayerF)
deriving DecidableEq

def NfPermuteCase.agree (c : NfPermuteCase) : Bool :=
permuteRowsF c.layers c.layer c.perm == c.expected

/-- Rust `Net::permute_rows` 的成功置换与拒绝路径用例。 -/
def nfPermuteCases : List NfPermuteCase := [
  { name := "two_layer_perm_3", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 1], expected := some [{ rows := 3, cols := 3, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.False, Ternary.True, Ternary.Unknown], scales := [1073741824, 1056964608, 1067450368], biasF := [1065353216, 1048576000, 3204448256], resid := false }, { rows := 2, cols := 3, trits := [Ternary.False, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.False, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }] },
  { name := "two_layer_identity_perm", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [0, 1, 2], expected := some [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }] },
  { name := "three_layer_perm_last_hidden", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1069547520, 1048576000], biasF := [1073741824, 3221225472], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }], layer := 1, perm := [1, 0], expected := some [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 2, cols := 2, trits := [Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False], bias := [Ternary.Unknown, Ternary.True], scales := [1048576000, 1069547520], biasF := [3221225472, 1073741824], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }] },
  { name := "residual_target_rejected", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [], resid := true }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 1], expected := none },
  { name := "residual_next_rejected", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1065353216, 1065353216, 1065353216], biasF := [], resid := false }, { rows := 3, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.Unknown, Ternary.Unknown], scales := [1065353216, 1065353216, 1065353216], biasF := [], resid := true }, { rows := 1, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 1], expected := none },
  { name := "residual_hidden_rejected", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1065353216, 1065353216, 1065353216], biasF := [], resid := false }, { rows := 3, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True], bias := [Ternary.Unknown, Ternary.Unknown, Ternary.Unknown], scales := [1065353216, 1065353216, 1065353216], biasF := [], resid := true }, { rows := 1, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }], layer := 1, perm := [2, 0, 1], expected := none },
  { name := "output_layer_rejected", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 1, perm := [1, 0], expected := none },
  { name := "single_layer_output_rejected", layers := [{ rows := 1, cols := 1, trits := [Ternary.True], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }], layer := 0, perm := [0], expected := none },
  { name := "layer_out_of_bounds", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 2, perm := [0], expected := none },
  { name := "perm_too_short", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0], expected := none },
  { name := "perm_too_long", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 1, 0], expected := none },
  { name := "perm_duplicate", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 2, 1], expected := none },
  { name := "perm_out_of_range", layers := [{ rows := 3, cols := 3, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown, Ternary.False], scales := [1056964608, 1067450368, 1073741824], biasF := [1048576000, 3204448256, 1065353216], resid := false }, { rows := 2, cols := 3, trits := [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.False, Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1061158912, 1065353216], biasF := [], resid := false }], layer := 0, perm := [2, 0, 3], expected := none }
]

/-- Rust `Net::state_hash` 的 FNV-1a 64 数值用例：每个用例按 ≤12 字节分块，
每块单独 `decide`，再用 `fnvBytes_append` 拼回整条哈希（避开 kernel 对
45 字节以上 Nat 折叠的递归深度限制）。 -/

theorem nf_hash_0 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = 8189561772960380888 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 16017767204982922434 := by decide
  have e3 : fnvBytes 16017767204982922434 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 597588948365403644 := by decide
  have e4 : fnvBytes 597588948365403644 [1, 255, 0] = 8189561772960380888 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_1 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1077936128, 1040187392], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1048576000], biasF := [], resid := false }] = 8189561772960380888 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1077936128, 1040187392], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1048576000], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 16017767204982922434 := by decide
  have e3 : fnvBytes 16017767204982922434 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 597588948365403644 := by decide
  have e4 : fnvBytes 597588948365403644 [1, 255, 0] = 8189561772960380888 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_2 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [1048576000, 3204448256], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [1077936128], resid := false }] = 8189561772960380888 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [1048576000, 3204448256], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [1077936128], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 16017767204982922434 := by decide
  have e3 : fnvBytes 16017767204982922434 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 597588948365403644 := by decide
  have e4 : fnvBytes 597588948365403644 [1, 255, 0] = 8189561772960380888 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_3 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = 7284854023248387261 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 255, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0, 1, 1, 255, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0, 1, 1, 255, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 255, 0, 1, 1, 255, 1, 0, 0, 0, 0] = 18374080464465602053 := by decide
  have e3 : fnvBytes 18374080464465602053 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 13082709443062134095 := by decide
  have e4 : fnvBytes 13082709443062134095 [1, 255, 0] = 7284854023248387261 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_4 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = 7841834554492566886 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.True, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := false }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [0, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 15774041751631023852 := by decide
  have e3 : fnvBytes 15774041751631023852 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 3436105841286421842 := by decide
  have e4 : fnvBytes 3436105841286421842 [1, 255, 0] = 7841834554492566886 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_5 : stateHash [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := true }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = 14422521057472319691 := by
  have hb : stateBytes [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.Unknown], scales := [1056964608, 1065353216], biasF := [], resid := true }, { rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1073741824], biasF := [], resid := false }] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [1, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] ++ [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] ++ [1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [2, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0] = 18372821751542406357 := by decide
  have e1 : fnvBytes 18372821751542406357 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 8005980463586106247 := by decide
  have e2 : fnvBytes 8005980463586106247 [1, 1, 255, 0, 1, 1, 0, 1, 0, 0, 0, 0] = 11725248505816082095 := by decide
  have e3 : fnvBytes 11725248505816082095 [0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0] = 5471944473740423973 := by decide
  have e4 : fnvBytes 5471944473740423973 [1, 255, 0] = 14422521057472319691 := by decide
  rw [e0, e1, e2, e3, e4]

theorem nf_hash_6 : stateHash [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }] = 9569602557161128299 := by
  have hb : stateBytes [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }] = [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] := by decide
  rw [stateHash, hb]
  have hsplit : [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 1, 255, 0] = [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0] ++ [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] ++ [0, 1, 255, 0] := by decide
  rw [hsplit]
  simp only [fnvBytes_append]
  have e0 : fnvBytes 14695981039346656037 [1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0] = 18383369606874523765 := by decide
  have e1 : fnvBytes 18383369606874523765 [0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0] = 16725870342094316839 := by decide
  have e2 : fnvBytes 16725870342094316839 [0, 1, 255, 0] = 9569602557161128299 := by decide
  rw [e0, e1, e2]

end NetF32Vectors

section NetRestVectors

open TritFormal.WSP
open TritFormal.WSP.NetF32
open TritFormal.WSP.NetRest

structure NfAccessCase where
name : String
layer : LayerF
biasF : List UInt32
scales : List UInt32
resid : Bool
restored : List UInt32
restoredLayer : LayerF
residualized : LayerF
deriving DecidableEq

def NfAccessCase.agree (c : NfAccessCase) : Bool :=
biasF32 c.layer == c.biasF && layerScales c.layer == c.scales &&
isResidualF c.layer == c.resid &&
restoreBiasF32 c.layer c.restored == c.restoredLayer &&
residualF c.layer == c.residualized

/-- Rust `Layer::bias_f32` / `scales` / `restore_bias_f32` / `residual` 用例。 -/
def nfAccessCases : List NfAccessCase := [
  { name := "access_no_bias", layer := { rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := false }, biasF := [], scales := [1056964608, 1048576000], resid := false, restored := [0, 0], restoredLayer := { rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [0, 0], resid := false }, residualized := { rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1056964608, 1048576000], biasF := [], resid := true } },
  { name := "access_with_bias", layer := { rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1073741824], biasF := [1048576000, 3204448256], resid := false }, biasF := [1048576000, 3204448256], scales := [1065353216, 1073741824], resid := false, restored := [1069547520, 3222274048], restoredLayer := { rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1073741824], biasF := [1069547520, 3222274048], resid := false }, residualized := { rows := 2, cols := 2, trits := [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.True], bias := [Ternary.Unknown, Ternary.True], scales := [1065353216, 1073741824], biasF := [1048576000, 3204448256], resid := true } },
  { name := "access_already_resid", layer := { rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.True], scales := [1056964608], biasF := [1077936128], resid := true }, biasF := [1077936128], scales := [1056964608], resid := true, restored := [1073741824], restoredLayer := { rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.True], scales := [1056964608], biasF := [1073741824], resid := true }, residualized := { rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.True], scales := [1056964608], biasF := [1077936128], resid := true } }
]

theorem nf_access_agree : nfAccessCases.all NfAccessCase.agree = true := by decide

structure NfAreaCase where
name : String
rows : Nat
cols : Nat
expected : AreaOutcome
deriving DecidableEq

def NfAreaCase.agree (c : NfAreaCase) : Bool :=
checkedAreaF c.rows c.cols == c.expected

/-- Rust `net/shape.rs::checked_area` 的零维 / 合法 / 64 位溢出用例。 -/
def nfAreaCases : List NfAreaCase := [
  { name := "area_rows_zero", rows := 0, cols := 2, expected := AreaOutcome.empty },
  { name := "area_cols_zero", rows := 2, cols := 0, expected := AreaOutcome.empty },
  { name := "area_both_zero", rows := 0, cols := 0, expected := AreaOutcome.empty },
  { name := "area_one", rows := 1, cols := 1, expected := AreaOutcome.ok 1 },
  { name := "area_two_by_three", rows := 2, cols := 3, expected := AreaOutcome.ok 6 },
  { name := "area_overflow_max_two", rows := 18446744073709551615, cols := 2, expected := AreaOutcome.overflow },
  { name := "area_large_ok", rows := 65536, cols := 65536, expected := AreaOutcome.ok 4294967296 },
  { name := "area_max_by_one", rows := 18446744073709551615, cols := 1, expected := AreaOutcome.ok 18446744073709551615 }
]

theorem nf_area_agree : nfAreaCases.all NfAreaCase.agree = true := by decide

structure NfForwardCase where
name : String
layers : List LayerF
input : List Trit
expected : Option (List Trit)
deriving DecidableEq

def NfForwardCase.agree (c : NfForwardCase) : Bool :=
forwardF c.layers c.input == c.expected

/-- Rust `Net::forward` 的残差跳连同形 / 异形 / 长度错误 / 双层路径。 -/
def nfForwardCases : List NfForwardCase := [
  { name := "fwd_single_plain", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := false }], input := [Ternary.True, Ternary.False], expected := some [Ternary.True, Ternary.False] },
  { name := "fwd_single_resid_same", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := true }], input := [Ternary.True, Ternary.False], expected := some [Ternary.True, Ternary.False] },
  { name := "fwd_single_resid_shape_none", layers := [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.True], scales := [1065353216], biasF := [], resid := true }], input := [Ternary.True, Ternary.False], expected := none },
  { name := "fwd_single_plain_shape_ok", layers := [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.False], bias := [Ternary.True], scales := [1065353216], biasF := [], resid := false }], input := [Ternary.True, Ternary.False], expected := some [Ternary.True] },
  { name := "fwd_two_layer_resid_middle", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := true }, { rows := 2, cols := 2, trits := [Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1056964608, 1065353216], biasF := [], resid := false }], input := [Ternary.False, Ternary.True], expected := some [Ternary.Unknown, Ternary.True] },
  { name := "fwd_two_layer_plain", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := false }, { rows := 2, cols := 2, trits := [Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown, Ternary.True], scales := [1056964608, 1065353216], biasF := [], resid := false }], input := [Ternary.False, Ternary.True], expected := some [Ternary.False, Ternary.True] },
  { name := "fwd_input_len_bad", layers := [{ rows := 2, cols := 2, trits := [Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True], bias := [Ternary.True, Ternary.False], scales := [1065353216, 1056964608], biasF := [], resid := true }], input := [Ternary.True], expected := none }
]

theorem nf_forward_agree : nfForwardCases.all NfForwardCase.agree = true := by decide

end NetRestVectors

section RepairSearchVectors

open TritFormal.WSP
open TritFormal.WSP.NetF32
open TritFormal.WSP.RepairSearch

structure RepairSearchCase where
name : String
net : List LayerF
oracle : List ProbeEntry
opts : ROpts
expected : Option RRepair
deriving DecidableEq

def RepairSearchCase.agree (c : RepairSearchCase) : Bool :=
repairModel c.net c.oracle c.opts == c.expected

/-- Rust `repair` 搜索控制流（候选 / scope / 剪枝 / 半径 1、2 / 束搜索 / keep）用例；
Oracle loss 与 energy 由 Rust 真跑取表，Lean 做 f32 位 `total_cmp` 排序。 -/
def repairSearchCases : List RepairSearchCase := [
  { name := "bfs_distance1",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 8, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True], beforeLoss := 6, afterLoss := 0, evaluated := 2 } },
  { name := "bfs_distance2",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 13 } },
  { name := "bfs_budget_exhausted",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 1, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := none },
    expected := none },
  { name := "zero_loss_keep_ok",
    net := [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1118167596 }, { key := 10341220026436533901, loss := 6, energy := 1116392645 }, { key := 9569652035184397794, loss := 4, energy := 1111213144 }, { key := 9457877891845510671, loss := 9, energy := 1120718021 }, { key := 10217933986612900918, loss := 6, energy := 1116316550 }, { key := 9593295933232716513, loss := 6, energy := 1115999429 }, { key := 9459003791752609510, loss := 7, energy := 1118167596 }, { key := 10216808086705802079, loss := 6, energy := 1116392645 }, { key := 9594421833139815352, loss := 4, energy := 1111213144 }, { key := 9675184270490550425, loss := 8, energy := 1119300653 }, { key := 10341080388459751104, loss := 6, energy := 1116203773 }, { key := 9569602557161128299, loss := 4, energy := 1110857818 }, { key := 9458041719078114110, loss := 6, energy := 1116465917 }, { key := 10217682198450040599, loss := 6, energy := 1115978219 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1119300653 }, { key := 10216725623333686254, loss := 6, energy := 1116203773 }, { key := 9594473510186341269, loss := 4, energy := 1110857818 }, { key := 9675183170978922214, loss := 7, energy := 1118167596 }, { key := 10341081487971379315, loss := 6, energy := 1116392645 }, { key := 9569601457649500088, loss := 4, energy := 1111213144 }, { key := 9458042818589742321, loss := 9, energy := 1120718021 }, { key := 10217681098938412388, loss := 6, energy := 1116316550 }, { key := 9593518034581615135, loss := 6, energy := 1115999429 }, { key := 9458997194682840244, loss := 7, energy := 1118167596 }, { key := 10216726722845314465, loss := 6, energy := 1116392645 }, { key := 9594472410674713058, loss := 4, energy := 1111213144 }],
    opts := { maxEdits := 8, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := some [{ key := 9675176573909152948, loss := 7, energy := 0 }, { key := 10341220026436533901, loss := 6, energy := 0 }, { key := 9569652035184397794, loss := 4, energy := 0 }, { key := 9457877891845510671, loss := 9, energy := 0 }, { key := 10217933986612900918, loss := 6, energy := 0 }, { key := 9593295933232716513, loss := 6, energy := 0 }, { key := 9459003791752609510, loss := 7, energy := 0 }, { key := 10216808086705802079, loss := 6, energy := 0 }, { key := 9594421833139815352, loss := 4, energy := 0 }, { key := 9675184270490550425, loss := 8, energy := 0 }, { key := 10341080388459751104, loss := 6, energy := 0 }, { key := 9569602557161128299, loss := 4, energy := 0 }, { key := 9458041719078114110, loss := 6, energy := 0 }, { key := 10217682198450040599, loss := 6, energy := 0 }, { key := 9593516935069986924, loss := 0, energy := 0 }, { key := 9458998294194468455, loss := 8, energy := 0 }, { key := 10216725623333686254, loss := 6, energy := 0 }, { key := 9594473510186341269, loss := 4, energy := 0 }, { key := 9675183170978922214, loss := 7, energy := 0 }, { key := 10341081487971379315, loss := 6, energy := 0 }, { key := 9569601457649500088, loss := 4, energy := 0 }, { key := 9458042818589742321, loss := 9, energy := 0 }, { key := 10217681098938412388, loss := 6, energy := 0 }, { key := 9593518034581615135, loss := 6, energy := 0 }, { key := 9458997194682840244, loss := 7, energy := 0 }, { key := 10216726722845314465, loss := 6, energy := 0 }, { key := 9594472410674713058, loss := 4, energy := 0 }] },
    expected := some { patch := [], beforeLoss := 0, afterLoss := 0, evaluated := 0 } },
  { name := "zero_loss_keep_reject",
    net := [{ rows := 1, cols := 2, trits := [Ternary.True, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1100690196 }, { key := 9569652035184397794, loss := 4, energy := 1099401393 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1099117332 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1101836469 }, { key := 10341080388459751104, loss := 6, energy := 1099934709 }, { key := 9569602557161128299, loss := 4, energy := 1098473833 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1099032493 }, { key := 9593516935069986924, loss := 0, energy := 1096767465 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1098473833 }, { key := 9675183170978922214, loss := 7, energy := 1102547121 }, { key := 10341081487971379315, loss := 6, energy := 1100690196 }, { key := 9569601457649500088, loss := 4, energy := 1099401393 }, { key := 9458042818589742321, loss := 9, energy := 1102263060 }, { key := 10217681098938412388, loss := 6, energy := 1100385816 }, { key := 9593518034581615135, loss := 6, energy := 1099117332 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1100690196 }, { key := 9594472410674713058, loss := 4, energy := 1099401393 }],
    opts := { maxEdits := 8, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := some [{ key := 9675176573909152948, loss := 0, energy := 0 }, { key := 10341220026436533901, loss := 1, energy := 0 }, { key := 9569652035184397794, loss := 1, energy := 0 }, { key := 9457877891845510671, loss := 0, energy := 0 }, { key := 10217933986612900918, loss := 0, energy := 0 }, { key := 9593295933232716513, loss := 1, energy := 0 }, { key := 9459003791752609510, loss := 0, energy := 0 }, { key := 10216808086705802079, loss := 0, energy := 0 }, { key := 9594421833139815352, loss := 0, energy := 0 }, { key := 9675184270490550425, loss := 1, energy := 0 }, { key := 10341080388459751104, loss := 1, energy := 0 }, { key := 9569602557161128299, loss := 1, energy := 0 }, { key := 9458041719078114110, loss := 0, energy := 0 }, { key := 10217682198450040599, loss := 1, energy := 0 }, { key := 9593516935069986924, loss := 1, energy := 0 }, { key := 9458998294194468455, loss := 0, energy := 0 }, { key := 10216725623333686254, loss := 0, energy := 0 }, { key := 9594473510186341269, loss := 1, energy := 0 }, { key := 9675183170978922214, loss := 1, energy := 0 }, { key := 10341081487971379315, loss := 1, energy := 0 }, { key := 9569601457649500088, loss := 1, energy := 0 }, { key := 9458042818589742321, loss := 1, energy := 0 }, { key := 10217681098938412388, loss := 1, energy := 0 }, { key := 9593518034581615135, loss := 1, energy := 0 }, { key := 9458997194682840244, loss := 0, energy := 0 }, { key := 10216726722845314465, loss := 1, energy := 0 }, { key := 9594472410674713058, loss := 1, energy := 0 }] },
    expected := none },
  { name := "max_edits_zero",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 0, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 200000, scope := none, rowOps := false, keepTable := none },
    expected := none },
  { name := "heuristic_radius1",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.False], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 1, energy := 1067981071 }, { key := 10341220026436533901, loss := 1, energy := 1060204706 }, { key := 9569652035184397794, loss := 0, energy := 1050698811 }, { key := 9457877891845510671, loss := 1, energy := 1074274182 }, { key := 10217933986612900918, loss := 1, energy := 1067981071 }, { key := 9593295933232716513, loss := 1, energy := 1060204706 }, { key := 9459003791752609510, loss := 1, energy := 1078139916 }, { key := 10216808086705802079, loss := 1, energy := 1074274182 }, { key := 9594421833139815352, loss := 1, energy := 1067981071 }, { key := 9675184270490550425, loss := 1, energy := 1060204706 }, { key := 10341080388459751104, loss := 0, energy := 1050698811 }, { key := 9569602557161128299, loss := 0, energy := 1040316504 }, { key := 9458041719078114110, loss := 1, energy := 1067981071 }, { key := 10217682198450040599, loss := 1, energy := 1060204706 }, { key := 9593516935069986924, loss := 0, energy := 1050698811 }, { key := 9458998294194468455, loss := 1, energy := 1074274182 }, { key := 10216725623333686254, loss := 1, energy := 1067981071 }, { key := 9594473510186341269, loss := 1, energy := 1060204706 }, { key := 9675183170978922214, loss := 0, energy := 1050698811 }, { key := 10341081487971379315, loss := 0, energy := 1040316504 }, { key := 9569601457649500088, loss := 0, energy := 1028064012 }, { key := 9458042818589742321, loss := 1, energy := 1060204706 }, { key := 10217681098938412388, loss := 0, energy := 1050698811 }, { key := 9593518034581615135, loss := 0, energy := 1040316504 }, { key := 9458997194682840244, loss := 1, energy := 1067981071 }, { key := 10216726722845314465, loss := 1, energy := 1060204706 }, { key := 9594472410674713058, loss := 0, energy := 1050698811 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.Unknown], beforeLoss := 1, afterLoss := 0, evaluated := 1 } },
  { name := "heuristic_radius2",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 13 } },
  { name := "heuristic_radius1_none",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 1, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := none },
  { name := "heuristic_skip_pairs_beam_depth2",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 0, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 9 } },
  { name := "beam_width_one_depth3",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.False], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 3, beamWidth := 1, exhaustivePairs := 0, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown, .setTrit 0 0 1 Ternary.Unknown], beforeLoss := 7, afterLoss := 0, evaluated := 12 } },
  { name := "beam_depth3",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.False], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 3, beamWidth := 64, exhaustivePairs := 0, exhaustiveStates := 0, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown, .setTrit 0 0 1 Ternary.Unknown], beforeLoss := 7, afterLoss := 0, evaluated := 19 } },
  { name := "scope_order_radius2",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := some [.setBias 0 0 Ternary.Unknown, .setTrit 0 0 0 Ternary.True], rowOps := false, keepTable := none },
    expected := some { patch := [.setBias 0 0 Ternary.Unknown, .setTrit 0 0 0 Ternary.True], beforeLoss := 9, afterLoss := 0, evaluated := 3 } },
  { name := "scope_row_negate",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.Unknown], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 1, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := some [.setTrit 0 0 0 Ternary.Unknown], rowOps := true, keepTable := none },
    expected := some { patch := [.negateRow 0 0], beforeLoss := 6, afterLoss := 0, evaluated := 2 } },
  { name := "scope_row_swap",
    net := [{ rows := 2, cols := 1, trits := [Ternary.False, Ternary.True], bias := [Ternary.Unknown, Ternary.Unknown], scales := [1065353216, 1065353216], biasF := [], resid := false }],
    oracle := [{ key := 221513930059990993, loss := 3, energy := 1086883894 }, { key := 10299446705208461142, loss := 3, energy := 1084380903 }, { key := 13742448571932437479, loss := 3, energy := 1082689590 }, { key := 9266541900591641968, loss := 3, energy := 1088575207 }, { key := 6842537062197294571, loss := 3, energy := 1086072215 }, { key := 13839628914456770394, loss := 3, energy := 1084380902 }, { key := 10038109891843778075, loss := 3, energy := 1090798619 }, { key := 6070969070945158464, loss := 3, energy := 1088575206 }, { key := 14121430446135481861, loss := 3, energy := 1086883894 }, { key := 411791014354018034, loss := 3, energy := 1085177527 }, { key := 10484094289967183213, loss := 3, energy := 1082576472 }, { key := 13515579740658738908, loss := 2, energy := 1079836012 }, { key := 9225446553983764307, loss := 3, energy := 1086868840 }, { key := 6807071215124721880, loss := 3, energy := 1084267784 }, { key := 13725913023843193705, loss := 2, energy := 1082674535 }, { key := 9849521657410304680, loss := 3, energy := 1089371831 }, { key := 6182996111698181507, loss := 3, energy := 1086770775 }, { key := 14349988127269734078, loss := 3, energy := 1085177527 }, { key := 411228064400563227, loss := 3, energy := 1086883894 }, { key := 10485220189874282052, loss := 2, energy := 1084380903 }, { key := 13514453840751640069, loss := 2, energy := 1082689590 }, { key := 9226009503937219114, loss := 3, energy := 1088575207 }, { key := 6805945315217623041, loss := 2, energy := 1086072215 }, { key := 13727038923750292544, loss := 2, energy := 1084380903 }, { key := 9848395757503205841, loss := 3, energy := 1090798619 }, { key := 6183559061651636314, loss := 3, energy := 1088575207 }, { key := 14349425177316279271, loss := 3, energy := 1086883894 }, { key := 221559010036747644, loss := 3, energy := 1085177527 }, { key := 10299546760766628343, loss := 2, energy := 1082674535 }, { key := 13742172594513756518, loss := 2, energy := 1079836013 }, { key := 9266364879219499997, loss := 3, energy := 1086770775 }, { key := 6842305065243742050, loss := 3, energy := 1084267784 }, { key := 13839772950480066035, loss := 3, energy := 1082576471 }, { key := 10037842710518122802, loss := 3, energy := 1089371831 }, { key := 6070827233945119245, loss := 3, energy := 1086868839 }, { key := 14121484322205264200, loss := 3, energy := 1085177526 }, { key := 411917458191262299, loss := 2, energy := 1083471160 }, { key := 10484165758223016928, loss := 2, energy := 1079609777 }, { key := 13515464291937776753, loss := 0, energy := 1076423278 }, { key := 9225232149216263162, loss := 2, energy := 1085064408 }, { key := 6806911785938631285, loss := 2, energy := 1082463353 }, { key := 13725940511633898980, loss := 2, energy := 1079609776 }, { key := 9849397412596316837, loss := 2, energy := 1087665464 }, { key := 6182746522558577610, loss := 2, energy := 1085064408 }, { key := 14350105775013952655, loss := 2, energy := 1083471159 }, { key := 410960883074907954, loss := 3, energy := 1085177526 }, { key := 10485122333339371273, loss := 2, energy := 1082674534 }, { key := 13514507716821422408, loss := 2, energy := 1079836013 }, { key := 9226188724332617507, loss := 3, energy := 1086770775 }, { key := 6805955210822276940, loss := 3, energy := 1084267784 }, { key := 13726897086750253325, loss := 3, energy := 1082576471 }, { key := 9848440837479962492, loss := 3, energy := 1089371831 }, { key := 6183703097674931955, loss := 3, energy := 1086868839 }, { key := 14349149199897598310, loss := 3, energy := 1085177527 }, { key := 221560109548375855, loss := 3, energy := 1086883894 }, { key := 10299545661255000132, loss := 2, energy := 1084380902 }, { key := 13742173694025384729, loss := 2, energy := 1082689589 }, { key := 9266363779707871786, loss := 3, energy := 1088575207 }, { key := 6842306164755370261, loss := 2, energy := 1086072215 }, { key := 13839771850968437824, loss := 2, energy := 1084380902 }, { key := 10037843810029751013, loss := 3, energy := 1090798619 }, { key := 6070826134433491034, loss := 3, energy := 1088575207 }, { key := 14121485421716892411, loss := 3, energy := 1086883894 }, { key := 411916358679634088, loss := 3, energy := 1085177527 }, { key := 10484166857734645139, loss := 3, energy := 1082576471 }, { key := 13515463192426148542, loss := 2, energy := 1079836012 }, { key := 9225233248727891373, loss := 3, energy := 1086868840 }, { key := 6806910686427003074, loss := 3, energy := 1084267784 }, { key := 13725941611145527191, loss := 2, energy := 1082674534 }, { key := 9849396313084688626, loss := 3, energy := 1089371831 }, { key := 6182747622070205821, loss := 3, energy := 1086770776 }, { key := 14350104675502324444, loss := 3, energy := 1085177526 }, { key := 410961982586536165, loss := 3, energy := 1086883894 }, { key := 10485121233827743062, loss := 3, energy := 1084380902 }, { key := 13514508816333050619, loss := 3, energy := 1082689590 }, { key := 9226187624820989296, loss := 3, energy := 1088575206 }, { key := 6805956310333905151, loss := 3, energy := 1086072215 }, { key := 13726895987238625114, loss := 3, energy := 1084380903 }, { key := 9848441936991590703, loss := 3, energy := 1090798619 }, { key := 6183701998163303744, loss := 3, energy := 1088575207 }, { key := 14349150299409226521, loss := 3, energy := 1086883894 }],
    opts := { maxEdits := 1, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := some [.setTrit 0 0 0 Ternary.Unknown], rowOps := true, keepTable := none },
    expected := some { patch := [.swapRows 0 0 1], beforeLoss := 2, afterLoss := 0, evaluated := 3 } },
  { name := "threshold_bfs_27",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 27, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 13 } },
  { name := "threshold_heuristic_26",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 26, scope := none, rowOps := false, keepTable := none },
    expected := some { patch := [.setTrit 0 0 0 Ternary.True, .setBias 0 0 Ternary.Unknown], beforeLoss := 9, afterLoss := 0, evaluated := 13 } },
  { name := "empty_scope_none",
    net := [{ rows := 1, cols := 2, trits := [Ternary.False, Ternary.Unknown], bias := [Ternary.False], scales := [1065353216], biasF := [], resid := false }],
    oracle := [{ key := 9675176573909152948, loss := 7, energy := 1095700834 }, { key := 10341220026436533901, loss := 6, energy := 1091986984 }, { key := 9569652035184397794, loss := 4, energy := 1088299716 }, { key := 9457877891845510671, loss := 9, energy := 1095132714 }, { key := 10217933986612900918, loss := 6, energy := 1091378225 }, { key := 9593295933232716513, loss := 6, energy := 1087163472 }, { key := 9459003791752609510, loss := 7, energy := 1095700834 }, { key := 10216808086705802079, loss := 6, energy := 1091986984 }, { key := 9594421833139815352, loss := 4, energy := 1088299715 }, { key := 9675184270490550425, loss := 8, energy := 1094279530 }, { key := 10341080388459751104, loss := 6, energy := 1090432979 }, { key := 9569602557161128299, loss := 4, energy := 1085457106 }, { key := 9458041719078114110, loss := 6, energy := 1092573161 }, { key := 10217682198450040599, loss := 6, energy := 1086824117 }, { key := 9593516935069986924, loss := 0, energy := 1081958309 }, { key := 9458998294194468455, loss := 8, energy := 1094279529 }, { key := 10216725623333686254, loss := 6, energy := 1090432980 }, { key := 9594473510186341269, loss := 4, energy := 1085457106 }, { key := 9675183170978922214, loss := 7, energy := 1095700834 }, { key := 10341081487971379315, loss := 6, energy := 1091986984 }, { key := 9569601457649500088, loss := 4, energy := 1088299715 }, { key := 9458042818589742321, loss := 9, energy := 1095132712 }, { key := 10217681098938412388, loss := 6, energy := 1091378225 }, { key := 9593518034581615135, loss := 6, energy := 1087163474 }, { key := 9458997194682840244, loss := 7, energy := 1095700834 }, { key := 10216726722845314465, loss := 6, energy := 1091986984 }, { key := 9594472410674713058, loss := 4, energy := 1088299716 }],
    opts := { maxEdits := 2, beamWidth := 64, exhaustivePairs := 20000, exhaustiveStates := 0, scope := some [], rowOps := false, keepTable := none },
    expected := none }
]

set_option maxRecDepth 200000 in
theorem repair_search_agree : repairSearchCases.all RepairSearchCase.agree = true := by decide

end RepairSearchVectors

section WeightProgramVectors

open TritFormal.WSP
open TritFormal.WSP.WeightProgram

structure LevelSatisfiesCase where
  name : String
  level : CertificateLevel
  required : CertificateLevel
  expected : Bool
  deriving DecidableEq

def LevelSatisfiesCase.agree (c : LevelSatisfiesCase) : Bool :=
  decide (c.level.satisfies c.required = c.expected)

def levelSatisfiesCases : List LevelSatisfiesCase := [
  { name := "exact_satisfies_exact", level := CertificateLevel.exact, required := CertificateLevel.exact, expected := true },
  { name := "exact_satisfies_local", level := CertificateLevel.exact, required := CertificateLevel.local, expected := true },
  { name := "exact_satisfies_empirical", level := CertificateLevel.exact, required := CertificateLevel.empirical, expected := true },
  { name := "local_satisfies_exact", level := CertificateLevel.local, required := CertificateLevel.exact, expected := false },
  { name := "local_satisfies_local", level := CertificateLevel.local, required := CertificateLevel.local, expected := true },
  { name := "local_satisfies_empirical", level := CertificateLevel.local, required := CertificateLevel.empirical, expected := true },
  { name := "empirical_satisfies_exact", level := CertificateLevel.empirical, required := CertificateLevel.exact, expected := false },
  { name := "empirical_satisfies_local", level := CertificateLevel.empirical, required := CertificateLevel.local, expected := false },
  { name := "empirical_satisfies_empirical", level := CertificateLevel.empirical, required := CertificateLevel.empirical, expected := true }
]

structure ProgramLevelCase where
  name : String
  steps : List StepKind
  expected : CertificateLevel
  deriving DecidableEq

def ProgramLevelCase.agree (c : ProgramLevelCase) : Bool :=
  decide (programLevel c.steps = c.expected)

def programLevelCases : List ProgramLevelCase := [
  { name := "empty", steps := [], expected := CertificateLevel.exact },
  { name := "gauge_only", steps := [StepKind.gauge], expected := CertificateLevel.exact },
  { name := "readout_only", steps := [StepKind.readoutEdit], expected := CertificateLevel.local },
  { name := "low_rank_only", steps := [StepKind.lowRankGate], expected := CertificateLevel.empirical },
  { name := "gauge_plus_readout", steps := [StepKind.gauge, StepKind.readoutEdit], expected := CertificateLevel.local },
  { name := "gauge_plus_gate", steps := [StepKind.gauge, StepKind.lowRankGate], expected := CertificateLevel.empirical },
  { name := "all_three", steps := [StepKind.gauge, StepKind.readoutEdit, StepKind.lowRankGate], expected := CertificateLevel.empirical }
]

structure PolicyCase where
  name : String
  require : CertificateLevel
  hasProbe : Bool
  rule : ProbeRule
  expected : Policy
  deriving DecidableEq

def PolicyCase.agree (c : PolicyCase) : Bool :=
  decide (({ require := c.require, hasProbe := c.hasProbe, rule := c.rule } : Policy) = c.expected)

def policyCases : List PolicyCase := [
  { name := "policy_exact", require := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, expected := Policy.exact },
  { name := "policy_local", require := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, expected := Policy.local },
  { name := "policy_empirical", require := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, expected := Policy.empirical }
]

structure AcceptanceCase where
  name : String
  applyOk : Bool
  level : CertificateLevel
  hasProbe : Bool
  rule : ProbeRule
  forwardEqual : Bool
  lossBefore : Option Nat
  lossAfter : Option Nat
  require : CertificateLevel
  expected : ProgramOutcome
  deriving DecidableEq

def AcceptanceCase.agree (c : AcceptanceCase) : Bool :=
  decide (acceptanceModel c.applyOk c.level c.hasProbe c.rule c.forwardEqual
    c.lossBefore c.lossAfter c.require = c.expected)

def acceptanceCases : List AcceptanceCase := [
  { name := "gauge_exact_no_probe", applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, expected := ProgramOutcome.accepted },
  { name := "gauge_exact_with_probe", applyOk := true, level := CertificateLevel.exact, hasProbe := true, rule := ProbeRule.equal, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.exact, expected := ProgramOutcome.accepted },
  { name := "gauge_local_requirement", applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.accepted },
  { name := "gauge_invalid_step_error", applyOk := false, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, expected := ProgramOutcome.error },
  { name := "empty_program_exact", applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, expected := ProgramOutcome.accepted },
  { name := "readout_local_no_probe", applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.accepted },
  { name := "readout_exact_policy_rejected", applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, expected := ProgramOutcome.rejectedSome },
  { name := "readout_local_probe_regression", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.local, expected := ProgramOutcome.rejectedNone },
  { name := "readout_local_probe_nonregression", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 2), require := CertificateLevel.local, expected := ProgramOutcome.accepted },
  { name := "readout_local_probe_forward_equal", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.local, expected := ProgramOutcome.accepted },
  { name := "readout_exact_probe_forward_changed", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.equal, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.exact, expected := ProgramOutcome.rejectedNone },
  { name := "readout_custom_exact_nonregression", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.exact, expected := ProgramOutcome.rejectedSome },
  { name := "readout_custom_empirical_no_probe", applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.empirical, expected := ProgramOutcome.accepted },
  { name := "readout_out_of_bounds_error", applyOk := false, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.error },
  { name := "readout_probe_dimension_mismatch_error", applyOk := false, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.error },
  { name := "gate_empirical_improves", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.empirical, expected := ProgramOutcome.accepted },
  { name := "gate_empirical_no_improvement", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.empirical, expected := ProgramOutcome.rejectedNone },
  { name := "gate_empirical_probe_regresses", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.empirical, expected := ProgramOutcome.rejectedNone },
  { name := "gate_local_no_probe", applyOk := true, level := CertificateLevel.empirical, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.rejectedNone },
  { name := "gate_local_with_probe_rejected_level", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.local, expected := ProgramOutcome.rejectedSome },
  { name := "mixed_program_weakest_level", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.empirical, expected := ProgramOutcome.accepted },
  { name := "gate_empty_rows_error", applyOk := false, level := CertificateLevel.empirical, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, expected := ProgramOutcome.error }
]

theorem level_satisfies_agree : levelSatisfiesCases.all LevelSatisfiesCase.agree = true := by decide

theorem program_level_agree : programLevelCases.all ProgramLevelCase.agree = true := by decide

theorem policy_default_agree : policyCases.all PolicyCase.agree = true := by decide

theorem acceptance_agree : acceptanceCases.all AcceptanceCase.agree = true := by decide

end WeightProgramVectors

section WeightProgramTxVectors

open TritFormal.WSP
open TritFormal.WSP.WeightProgram

structure ReportCase where
  name : String
  applyOk : Bool
  level : CertificateLevel
  hasProbe : Bool
  rule : ProbeRule
  forwardEqual : Bool
  lossBefore : Option Nat
  lossAfter : Option Nat
  require : CertificateLevel
  outcome : ProgramOutcome
  hasReport : Bool
  accepted : Bool
  committed : Bool
  rolledBack : Bool
  hasCertificate : Bool
  finalEqualsBefore : Bool
  finalEqualsCandidate : Bool
  deriving DecidableEq

def ReportCase.agree (c : ReportCase) : Bool :=
  let outcome := acceptanceModel c.applyOk c.level c.hasProbe c.rule c.forwardEqual
    c.lossBefore c.lossAfter c.require
  let report := reportModel outcome
  let finalOk :=
    match outcome with
    | .accepted => c.finalEqualsCandidate
    | _ => c.finalEqualsBefore
  decide (c.outcome = outcome) &&
    decide (c.hasReport = report.hasReport) &&
    decide (c.accepted = report.accepted) &&
    decide (c.committed = report.committed) &&
    decide (c.rolledBack = report.rolledBack) &&
    decide (c.hasCertificate = report.hasCertificate) &&
    finalOk

def reportCases : List ReportCase := [
  { name := "gauge_exact_no_probe", applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := true },
  { name := "gauge_exact_with_probe", applyOk := true, level := CertificateLevel.exact, hasProbe := true, rule := ProbeRule.equal, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.exact, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { name := "gauge_local_requirement", applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := true },
  { name := "gauge_invalid_step_error", applyOk := false, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, outcome := ProgramOutcome.error, hasReport := false, accepted := false, committed := false, rolledBack := false, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "empty_program_exact", applyOk := true, level := CertificateLevel.exact, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := true },
  { name := "readout_local_no_probe", applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { name := "readout_exact_policy_rejected", applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.exact, outcome := ProgramOutcome.rejectedSome, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "readout_local_probe_regression", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.local, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "readout_local_probe_nonregression", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 2), require := CertificateLevel.local, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { name := "readout_local_probe_forward_equal", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.local, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { name := "readout_exact_probe_forward_changed", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.equal, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.exact, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "readout_custom_exact_nonregression", applyOk := true, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.exact, outcome := ProgramOutcome.rejectedSome, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "readout_custom_empirical_no_probe", applyOk := true, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.equal, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.empirical, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { name := "readout_out_of_bounds_error", applyOk := false, level := CertificateLevel.local, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.error, hasReport := false, accepted := false, committed := false, rolledBack := false, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "readout_probe_dimension_mismatch_error", applyOk := false, level := CertificateLevel.local, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.error, hasReport := false, accepted := false, committed := false, rolledBack := false, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "gate_empirical_improves", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.empirical, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { name := "gate_empirical_no_improvement", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := true, lossBefore := (some 0), lossAfter := (some 0), require := CertificateLevel.empirical, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := true },
  { name := "gate_empirical_probe_regresses", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 0), lossAfter := (some 2), require := CertificateLevel.empirical, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "gate_local_no_probe", applyOk := true, level := CertificateLevel.empirical, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.rejectedNone, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "gate_local_with_probe_rejected_level", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.local, outcome := ProgramOutcome.rejectedSome, hasReport := true, accepted := false, committed := false, rolledBack := true, hasCertificate := true, finalEqualsBefore := true, finalEqualsCandidate := false },
  { name := "mixed_program_weakest_level", applyOk := true, level := CertificateLevel.empirical, hasProbe := true, rule := ProbeRule.improvement, forwardEqual := false, lossBefore := (some 2), lossAfter := (some 0), require := CertificateLevel.empirical, outcome := ProgramOutcome.accepted, hasReport := true, accepted := true, committed := true, rolledBack := false, hasCertificate := true, finalEqualsBefore := false, finalEqualsCandidate := true },
  { name := "gate_empty_rows_error", applyOk := false, level := CertificateLevel.empirical, hasProbe := false, rule := ProbeRule.nonRegression, forwardEqual := false, lossBefore := none, lossAfter := none, require := CertificateLevel.local, outcome := ProgramOutcome.error, hasReport := false, accepted := false, committed := false, rolledBack := false, hasCertificate := false, finalEqualsBefore := true, finalEqualsCandidate := false }
]

theorem report_agree : reportCases.all ReportCase.agree = true := by decide

end WeightProgramTxVectors

section WeightProgramCertVectors

open TritFormal.WSP
open TritFormal.WSP.WeightProgram

structure CertCase where
  name : String
  sealOk : Bool
  level : CertificateLevel
  programLevel : CertificateLevel
  programDigestOk : Bool
  beforeDigestOk : Bool
  afterDigestOk : Bool
  forwardBefore : Bool
  forwardAfter : Bool
  lossBefore : Bool
  lossAfter : Bool
  forwardEqual : Bool
  lossEqual : Bool
  lossDeclined : Bool
  reason : VerifyReason
  deriving DecidableEq

def CertCase.agree (c : CertCase) : Bool :=
  let facts : CertificateFacts :=
    { sealOk := c.sealOk, level := c.level, programLevel := c.programLevel,
      programDigestOk := c.programDigestOk, beforeDigestOk := c.beforeDigestOk,
      afterDigestOk := c.afterDigestOk, forwardBefore := c.forwardBefore,
      forwardAfter := c.forwardAfter, lossBefore := c.lossBefore,
      lossAfter := c.lossAfter, forwardEqual := c.forwardEqual, lossEqual := c.lossEqual, lossDeclined := c.lossDeclined }
  decide (verifyReason facts = c.reason)

def certCases : List CertCase := [
  { name := "gauge_exact_no_probe", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.ok },
  { name := "gauge_exact_with_probe", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := true, forwardAfter := true, lossBefore := true, lossAfter := true, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.ok },
  { name := "readout_local_no_probe", sealOk := true, level := CertificateLevel.local, programLevel := CertificateLevel.local, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.ok },
  { name := "readout_local_probe_nonregression", sealOk := true, level := CertificateLevel.local, programLevel := CertificateLevel.local, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := true, forwardAfter := true, lossBefore := true, lossAfter := true, forwardEqual := false, lossEqual := true, lossDeclined := false, reason := VerifyReason.ok },
  { name := "gate_empirical_improves", sealOk := true, level := CertificateLevel.empirical, programLevel := CertificateLevel.empirical, programDigestOk := true, beforeDigestOk := true, afterDigestOk := true, forwardBefore := true, forwardAfter := true, lossBefore := true, lossAfter := true, forwardEqual := false, lossEqual := false, lossDeclined := true, reason := VerifyReason.ok },
  { name := "seal_mismatch", sealOk := false, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := false, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.sealMismatch },
  { name := "level_mismatch", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.local, programDigestOk := false, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.levelMismatch },
  { name := "program_digest_mismatch", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := false, beforeDigestOk := true, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.programDigestMismatch },
  { name := "before_digest_mismatch", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := true, beforeDigestOk := false, afterDigestOk := true, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.beforeDigestMismatch },
  { name := "after_digest_mismatch", sealOk := true, level := CertificateLevel.exact, programLevel := CertificateLevel.exact, programDigestOk := true, beforeDigestOk := true, afterDigestOk := false, forwardBefore := false, forwardAfter := false, lossBefore := false, lossAfter := false, forwardEqual := true, lossEqual := true, lossDeclined := false, reason := VerifyReason.afterDigestMismatch }
]

theorem certificate_verify_agree : certCases.all CertCase.agree = true := by decide

end WeightProgramCertVectors

section WeightProgramEditVectors

open TritFormal.WSP
open TritFormal.WSP.WeightProgram

def layerRowsAt (net : WLayers) (i : Nat) : Nat :=
  match net[i]? with | some L => L.rows | none => 0

def layerColsAt (net : WLayers) (i : Nat) : Nat :=
  match net[i]? with | some L => L.cols | none => 0

def layerWAt (net : WLayers) (i : Nat) : List WTrit :=
  match net[i]? with | some L => L.w | none => []

def readoutFixture : WLayers := [
  { rows := 2, cols := 2, w := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero],
    b := [WTrit.zero, WTrit.zero], scales := [0x3F800000, 0x3F800000] },
  { rows := 2, cols := 2, w := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.pos],
    b := [WTrit.zero, WTrit.zero], scales := [0x3F800000, 0x3F800000] }
]

structure ReadoutCase where
  name : String
  cls : Nat
  feat : Nat
  to : WTrit
  ok : Bool
  rows0 : Nat
  cols0 : Nat
  w0 : List WTrit
  rows1 : Nat
  cols1 : Nat
  w1 : List WTrit
  deriving DecidableEq

def ReadoutCase.agree (c : ReadoutCase) : Bool :=
  match applyReadout readoutFixture c.cls c.feat c.to with
  | none => !c.ok
  | some net' =>
      c.ok && decide (net'.length = 2) &&
        decide (layerRowsAt net' 0 = c.rows0) &&
        decide (layerColsAt net' 0 = c.cols0) &&
        decide (layerWAt net' 0 = c.w0) &&
        decide (layerRowsAt net' 1 = c.rows1) &&
        decide (layerColsAt net' 1 = c.cols1) &&
        decide (layerWAt net' 1 = c.w1)

def readoutCases : List ReadoutCase := [
  { name := "readout_in_bounds_0", cls := 0, feat := 0, to := WTrit.neg, ok := true, rows0 := 2, cols0 := 2, w0 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero], rows1 := 2, cols1 := 2, w1 := [WTrit.neg, WTrit.zero, WTrit.neg, WTrit.pos] },
  { name := "readout_in_bounds_1", cls := 1, feat := 1, to := WTrit.pos, ok := true, rows0 := 2, cols0 := 2, w0 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero], rows1 := 2, cols1 := 2, w1 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.pos] },
  { name := "readout_in_bounds_2", cls := 1, feat := 0, to := WTrit.zero, ok := true, rows0 := 2, cols0 := 2, w0 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero], rows1 := 2, cols1 := 2, w1 := [WTrit.pos, WTrit.zero, WTrit.zero, WTrit.pos] },
  { name := "readout_class_oob", cls := 2, feat := 0, to := WTrit.neg, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "readout_feature_oob", cls := 0, feat := 2, to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] }
]

theorem readout_edit_agree : readoutCases.all ReadoutCase.agree = true := by decide

def gateFixture : WLayers := [
  { rows := 3, cols := 2, w := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero, WTrit.zero, WTrit.pos],
    b := [WTrit.zero, WTrit.zero, WTrit.zero], scales := [0x3F800000, 0x3F800000, 0x3F800000] },
  { rows := 1, cols := 3, w := [WTrit.pos, WTrit.zero, WTrit.neg],
    b := [WTrit.zero], scales := [0x3F800000] }
]

structure GateCase where
  name : String
  layer : Nat
  rows : List Nat
  cols : List Nat
  to : WTrit
  ok : Bool
  rows0 : Nat
  cols0 : Nat
  w0 : List WTrit
  rows1 : Nat
  cols1 : Nat
  w1 : List WTrit
  deriving DecidableEq

def GateCase.agree (c : GateCase) : Bool :=
  match applyGate gateFixture c.layer c.rows c.cols c.to with
  | none => !c.ok
  | some net' =>
      c.ok && decide (net'.length = 2) &&
        decide (layerRowsAt net' 0 = c.rows0) &&
        decide (layerColsAt net' 0 = c.cols0) &&
        decide (layerWAt net' 0 = c.w0) &&
        decide (layerRowsAt net' 1 = c.rows1) &&
        decide (layerColsAt net' 1 = c.cols1) &&
        decide (layerWAt net' 1 = c.w1)

def gateCases : List GateCase := [
  { name := "gate_rows_0_2_cols_0_1", layer := 0, rows := [0, 2], cols := [0, 1], to := WTrit.neg, ok := true, rows0 := 3, cols0 := 2, w0 := [WTrit.neg, WTrit.neg, WTrit.neg, WTrit.zero, WTrit.neg, WTrit.neg], rows1 := 1, cols1 := 3, w1 := [WTrit.pos, WTrit.zero, WTrit.neg] },
  { name := "gate_duplicate_rows_cols", layer := 0, rows := [0, 0, 2], cols := [1, 1], to := WTrit.pos, ok := true, rows0 := 3, cols0 := 2, w0 := [WTrit.pos, WTrit.pos, WTrit.neg, WTrit.zero, WTrit.zero, WTrit.pos], rows1 := 1, cols1 := 3, w1 := [WTrit.pos, WTrit.zero, WTrit.neg] },
  { name := "gate_output_layer", layer := 1, rows := [0], cols := [1, 2], to := WTrit.neg, ok := true, rows0 := 3, cols0 := 2, w0 := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero, WTrit.zero, WTrit.pos], rows1 := 1, cols1 := 3, w1 := [WTrit.pos, WTrit.neg, WTrit.neg] },
  { name := "gate_empty_rows", layer := 0, rows := [], cols := [0], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "gate_empty_cols", layer := 0, rows := [0], cols := [], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "gate_row_oob", layer := 0, rows := [3], cols := [0], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "gate_col_oob", layer := 0, rows := [0], cols := [2], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] },
  { name := "gate_layer_oob", layer := 2, rows := [0], cols := [0], to := WTrit.pos, ok := false, rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] }
]

theorem gate_edit_agree : gateCases.all GateCase.agree = true := by decide

end WeightProgramEditVectors

end WspVectors
