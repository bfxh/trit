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

end WspVectors
