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

/-- 一条 `SetTrit` + 一条 `SetBias` 的 Rust 侧结果。`none` 表示越界被拒。 -/
structure Case where
  /-- 用例名。 -/
  name : String
  /-- 行数。 -/
  rows : Nat
  /-- 列数。 -/
  cols : Nat
  /-- 权重，行主序。 -/
  w : List WTrit
  /-- 偏置。 -/
  b : List WTrit
  /-- 权重行号。 -/
  row : Nat
  /-- 权重列号。 -/
  col : Nat
  /-- 目标权重。 -/
  to : WTrit
  /-- Rust 侧写权重后的整层权重。 -/
  expectedW : Option (List WTrit)
  /-- 偏置行号。 -/
  biasRow : Nat
  /-- 目标偏置。 -/
  biasTo : WTrit
  /-- Rust 侧写偏置后的整层偏置。 -/
  expectedB : Option (List WTrit)
  deriving DecidableEq, Repr

/-- Lean 模型重算，与 Rust 期望逐字段比。 -/
def Case.agree (c : Case) : Bool :=
  let L : WLayer := { rows := c.rows, cols := c.cols, w := c.w, b := c.b }
  (c.expectedW == (L.setTrit c.row c.col c.to).map (fun L' => L'.w)) &&
  (c.expectedB == (L.setBias c.biasRow c.biasTo).map (fun L' => L'.b))

/-- Rust 侧 `Trit::sign_of` 的整数读数：`(输入, 输出的 i8)`。 -/
def signCases : List (Int × Int) := [(-9, -1), (-1, -1), (0, 0), (1, 1), (4, 1), (127, 1), (-128, -1)]

/-- Rust 侧跑出来的用例。 -/
def cases : List Case := [
  { name := "set_trit_corner", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    row := 0, col := 0, to := .pos,
    expectedW := some [.pos, .zero, .pos, .pos, .neg, .zero],
    biasRow := 0, biasTo := .neg, expectedB := some [.neg, .pos] },
  { name := "set_trit_inner", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    row := 1, col := 2, to := .neg,
    expectedW := some [.neg, .zero, .pos, .pos, .neg, .neg],
    biasRow := 1, biasTo := .zero, expectedB := some [.zero, .zero] },
  { name := "set_trit_col_oob", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    row := 0, col := 3, to := .pos,
    expectedW := none,
    biasRow := 0, biasTo := .pos, expectedB := some [.pos, .pos] },
  { name := "set_trit_row_oob", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    row := 2, col := 0, to := .pos,
    expectedW := none,
    biasRow := 2, biasTo := .pos, expectedB := none },
  { name := "set_trit_narrow", rows := 3, cols := 1, w := [.pos, .neg, .zero], b := [.neg, .zero, .pos],
    row := 2, col := 0, to := .pos,
    expectedW := some [.pos, .neg, .pos],
    biasRow := 0, biasTo := .pos, expectedB := some [.pos, .zero, .pos] }
]

/-- 一条补丁（多条 `SetTrit` 顺序应用）在 Rust 侧的结果。
`none` 表示整批被拒：任何一条越界都不写，不存在半改状态。 -/
structure PatchCase where
  /-- 用例名。 -/
  name : String
  /-- 行数。 -/
  rows : Nat
  /-- 列数。 -/
  cols : Nat
  /-- 权重，行主序。 -/
  w : List WTrit
  /-- 偏置。 -/
  b : List WTrit
  /-- 补丁内容，按应用顺序。 -/
  edits : List (Nat × Nat × WTrit)
  /-- Rust 侧整批应用后的整层权重。 -/
  expectedW : Option (List WTrit)
  deriving DecidableEq, Repr

/-- Lean `WspPatch.applyAll` 重算整批结果，与 Rust 逐条比。 -/
def PatchCase.agree (c : PatchCase) : Bool :=
  let L : WLayer := { rows := c.rows, cols := c.cols, w := c.w, b := c.b }
  let es : List TritEdit := c.edits.map (fun ⟨row, col, to⟩ => { row := row, col := col, to := to })
  c.expectedW == (applyAll L es).map (fun L' => L'.w)

/-- Rust 侧跑出来的补丁用例。 -/
def patchCases : List PatchCase := [
  { name := "patch_two_hits", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    edits := [(0, 0, .pos), (1, 2, .neg)],
    expectedW := some [.pos, .zero, .pos, .pos, .neg, .neg] },
  { name := "patch_same_cell", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    edits := [(0, 1, .pos), (0, 1, .neg)],
    expectedW := some [.neg, .neg, .pos, .pos, .neg, .zero] },
  { name := "patch_oob_second", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    edits := [(0, 0, .neg), (0, 3, .pos)],
    expectedW := none },
  { name := "patch_oob_first", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    edits := [(5, 0, .pos), (0, 0, .neg)],
    expectedW := none },
  { name := "patch_oob_middle", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    edits := [(0, 0, .pos), (3, 0, .zero), (1, 1, .neg)],
    expectedW := none },
  { name := "patch_empty", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos],
    edits := [],
    expectedW := some [.neg, .zero, .pos, .pos, .neg, .zero] },
  { name := "patch_narrow_full", rows := 3, cols := 1, w := [.pos, .neg, .zero], b := [.neg, .zero, .pos],
    edits := [(0, 0, .neg), (1, 0, .zero), (2, 0, .pos)],
    expectedW := some [.neg, .zero, .pos] },
  { name := "patch_narrow_oob", rows := 3, cols := 1, w := [.pos, .neg, .zero], b := [.neg, .zero, .pos],
    edits := [(2, 0, .pos), (2, 1, .pos)],
    expectedW := none }
]

/-- 一次补丁的 Rust 实跑：应用后的权重/偏置/scale 与 `Journal::undo` 之后的快照。
被拒时全部 `none`（整批校验失败，没有日志可撤）。 -/
structure JournalCase where
  /-- 用例名。 -/
  name : String
  /-- 行数。 -/
  rows : Nat
  /-- 列数。 -/
  cols : Nat
  /-- 权重，行主序。 -/
  w : List WTrit
  /-- 偏置。 -/
  b : List WTrit
  /-- scale 的 f32 位模式。 -/
  scales : List UInt32
  /-- 补丁内容，按应用顺序。 -/
  edits : List WEdit
  /-- Rust 侧应用后的整层权重。 -/
  afterW : Option (List WTrit)
  /-- Rust 侧应用后的整层偏置。 -/
  afterB : Option (List WTrit)
  /-- Rust 侧应用后的整层 scale。 -/
  afterS : Option (List UInt32)
  /-- Rust 侧撤销后的整层权重（应等于原 `w`）。 -/
  revertW : Option (List WTrit)
  /-- Rust 侧撤销后的整层偏置（应等于原 `b`）。 -/
  revertB : Option (List WTrit)
  /-- Rust 侧撤销后的整层 scale（应等于原 `scales`）。 -/
  revertS : Option (List UInt32)
  deriving DecidableEq, Repr

/-- Lean 重算日志并逆序撤销，与 Rust 实跑逐条比：应用结果、撤销结果都要一致。 -/
def JournalCase.agree (c : JournalCase) : Bool :=
  let L : WLayer := { rows := c.rows, cols := c.cols, w := c.w, b := c.b, scales := c.scales }
  match applyAllWJ L c.edits with
  | none =>
      c.afterW == none && c.afterB == none && c.afterS == none &&
        c.revertW == none && c.revertB == none && c.revertS == none
  | some p =>
      c.afterW == some p.1.w && c.afterB == some p.1.b && c.afterS == some p.1.scales &&
        c.revertW == some L.w && c.revertB == some L.b && c.revertS == some L.scales &&
        (applyAllW p.1 p.2.reverse).map (fun L0 => (L0.w, L0.b, L0.scales)) ==
          some (L.w, L.b, L.scales)

/-- Rust 侧跑出来的撤销用例。 -/
def journalCases : List JournalCase := [
  { name := "journal_two", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos], scales := [1065353216, 1073741824],
    edits := [.trit 0 0 .pos, .trit 1 2 .neg],
    afterW := some [.pos, .zero, .pos, .pos, .neg, .neg], afterB := some [.zero, .pos], afterS := some [1065353216, 1073741824],
    revertW := some [.neg, .zero, .pos, .pos, .neg, .zero], revertB := some [.zero, .pos], revertS := some [1065353216, 1073741824] },
  { name := "journal_same", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos], scales := [1065353216, 1073741824],
    edits := [.trit 0 1 .pos, .trit 0 1 .neg],
    afterW := some [.neg, .neg, .pos, .pos, .neg, .zero], afterB := some [.zero, .pos], afterS := some [1065353216, 1073741824],
    revertW := some [.neg, .zero, .pos, .pos, .neg, .zero], revertB := some [.zero, .pos], revertS := some [1065353216, 1073741824] },
  { name := "journal_bias", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos], scales := [1065353216, 1073741824],
    edits := [.bias 0 .neg, .bias 1 .pos],
    afterW := some [.neg, .zero, .pos, .pos, .neg, .zero], afterB := some [.neg, .pos], afterS := some [1065353216, 1073741824],
    revertW := some [.neg, .zero, .pos, .pos, .neg, .zero], revertB := some [.zero, .pos], revertS := some [1065353216, 1073741824] },
  { name := "journal_mixed", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos], scales := [1065353216, 1073741824],
    edits := [.trit 0 0 .neg, .bias 1 .pos],
    afterW := some [.neg, .zero, .pos, .pos, .neg, .zero], afterB := some [.zero, .pos], afterS := some [1065353216, 1073741824],
    revertW := some [.neg, .zero, .pos, .pos, .neg, .zero], revertB := some [.zero, .pos], revertS := some [1065353216, 1073741824] },
  { name := "journal_oob", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos], scales := [1065353216, 1073741824],
    edits := [.trit 0 3 .pos],
    afterW := none, afterB := none, afterS := none,
    revertW := none, revertB := none, revertS := none },
  { name := "journal_empty", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos], scales := [1065353216, 1073741824],
    edits := [],
    afterW := some [.neg, .zero, .pos, .pos, .neg, .zero], afterB := some [.zero, .pos], afterS := some [1065353216, 1073741824],
    revertW := some [.neg, .zero, .pos, .pos, .neg, .zero], revertB := some [.zero, .pos], revertS := some [1065353216, 1073741824] },
  { name := "journal_narrow", rows := 3, cols := 1, w := [.pos, .neg, .zero], b := [.neg, .zero, .pos], scales := [1065353216, 1073741824, 1077936128],
    edits := [.trit 0 0 .neg, .bias 1 .zero, .trit 2 0 .pos],
    afterW := some [.neg, .neg, .pos], afterB := some [.neg, .zero, .pos], afterS := some [1065353216, 1073741824, 1077936128],
    revertW := some [.pos, .neg, .zero], revertB := some [.neg, .zero, .pos], revertS := some [1065353216, 1073741824, 1077936128] },
  { name := "journal_scale", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos], scales := [1065353216, 1073741824],
    edits := [.setScale 0 1077936128, .setScale 1 1056964608],
    afterW := some [.neg, .zero, .pos, .pos, .neg, .zero], afterB := some [.zero, .pos], afterS := some [1077936128, 1056964608],
    revertW := some [.neg, .zero, .pos, .pos, .neg, .zero], revertB := some [.zero, .pos], revertS := some [1065353216, 1073741824] },
  { name := "journal_scale_bad", rows := 2, cols := 3, w := [.neg, .zero, .pos, .pos, .neg, .zero], b := [.zero, .pos], scales := [1065353216, 1073741824],
    edits := [.setScale 0 2143289344],
    afterW := none, afterB := none, afterS := none,
    revertW := none, revertB := none, revertS := none }
]

/-- 多层撤销用例：`Edit.layer` 真定位，整网快照在 `Journal::undo` 后逐层比对。
被拒时全部 `none`（整批校验失败，没有日志可撤）。 -/
structure NetJournalCase where
  /-- 用例名。 -/
  name : String
  /-- 首层。 -/
  l1 : WLayer
  /-- 次层。 -/
  l2 : WLayer
  /-- 补丁内容：`(layer, 编辑)`，按应用顺序。 -/
  edits : List (Nat × WEdit)
  /-- Rust 侧应用后的整网快照。 -/
  after : Option (List (List WTrit × List WTrit × List UInt32))
  /-- Rust 侧撤销后的整网快照（应等于原网络）。 -/
  revert : Option (List (List WTrit × List WTrit × List UInt32))
  deriving DecidableEq, Repr

/-- 两层装成层表。 -/
def NetJournalCase.net (c : NetJournalCase) : WLayers := [c.l1, c.l2]

/-- 整网快照视图：逐层 `(权重, 偏置, scale)`。 -/
def NetJournalCase.view (n : WLayers) : List (List WTrit × List WTrit × List UInt32) :=
  n.map (fun L => (L.w, L.b, L.scales))

/-- Lean 重算跨层日志并逆序撤销，与 Rust 实跑逐层比。 -/
def NetJournalCase.agree (c : NetJournalCase) : Bool :=
  let net := c.net
  match applyAllNJ net c.edits with
  | none => c.after == none && c.revert == none
  | some p =>
      c.after == some (NetJournalCase.view p.1) &&
        c.revert == some (NetJournalCase.view net) &&
        (applyAllN p.1 p.2.reverse).map NetJournalCase.view == some (NetJournalCase.view net)

/-- Rust 侧跑出来的多层撤销用例。 -/
def netJournalCases : List NetJournalCase := [
  { name := "net_journal_two_layers",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(0, .trit 0 0 .neg), (1, .trit 0 1 .pos)],
    after := some [([.neg, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .pos], [.zero], [1065353216])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])] },
  { name := "net_journal_same_cell",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(1, .trit 0 0 .pos), (1, .trit 0 0 .neg)],
    after := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.neg, .neg], [.zero], [1065353216])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])] },
  { name := "net_journal_bias",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(0, .bias 0 .pos), (1, .bias 0 .neg)],
    after := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.pos, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.neg], [1065353216])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])] },
  { name := "net_journal_negate",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(0, .negateRow 1), (1, .negateRow 0)],
    after := some [([.pos, .neg, .zero, .pos, .zero, .neg], [.neg, .neg], [1065353216, 1073741824]), ([.neg, .pos], [.zero], [1065353216])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])] },
  { name := "net_journal_swap",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(0, .swapRows 0 1), (1, .swapRows 0 0)],
    after := some [([.neg, .zero, .pos, .pos, .neg, .zero], [.pos, .neg], [1073741824, 1065353216]), ([.pos, .neg], [.zero], [1065353216])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])] },
  { name := "net_journal_scale",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(0, .setScale 0 1077936128), (1, .setScale 0 1056964608)],
    after := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1077936128, 1073741824]), ([.pos, .neg], [.zero], [1056964608])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])] },
  { name := "net_journal_scale_swap",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(0, .swapRows 0 1), (0, .setScale 0 1082130432)],
    after := some [([.neg, .zero, .pos, .pos, .neg, .zero], [.pos, .neg], [1082130432, 1065353216]), ([.pos, .neg], [.zero], [1065353216])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])] },
  { name := "net_journal_scale_bad",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(0, .setScale 0 2139095040)],
    after := none, revert := none },
  { name := "net_journal_tile",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(0, .setTile 0 1 1 2 [.pos, .neg]), (1, .fillTile 0 1 0 2 .neg)],
    after := some [([.pos, .pos, .neg, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.neg, .neg], [.zero], [1065353216])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])] },
  { name := "net_journal_tile_oob",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(0, .setTile 1 2 0 1 [.pos, .neg])],
    after := none, revert := none },
  { name := "net_journal_layer_oob",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(2, .trit 0 0 .pos)],
    after := none, revert := none },
  { name := "net_journal_col_oob",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [(1, .trit 0 2 .pos)],
    after := none, revert := none },
  { name := "net_journal_empty",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    edits := [],
    after := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824]), ([.pos, .neg], [.zero], [1065353216])] }
]

/-- 多层撤销与 Rust 一致：跨层应用与逆序撤销后整网快照逐层相同。 -/
theorem net_journal_agree : netJournalCases.all NetJournalCase.agree = true := by decide

/-- 完整层 `WF32Layer` 的撤销用例：应用后与撤销后的 `w` / `b` / `scales` /
`biasF32` 位模式逐项比对，`none` 表示整批被拒。 -/
structure F32JournalCase where
  /-- 用例名。 -/
  name : String
  /-- 行数。 -/
  rows : Nat
  /-- 列数。 -/
  cols : Nat
  /-- 权重，行主序。 -/
  w : List WTrit
  /-- 偏置。 -/
  b : List WTrit
  /-- scale 的 f32 位模式。 -/
  scales : List UInt32
  /-- `bias_f32` 的 32-bit 位模式。 -/
  biasF32 : List UInt32
  /-- 补丁内容，按应用顺序。 -/
  edits : List WEdit
  /-- Rust 侧应用后的整层权重。 -/
  afterW : Option (List WTrit)
  /-- Rust 侧应用后的整层偏置。 -/
  afterB : Option (List WTrit)
  /-- Rust 侧应用后的整层 scale。 -/
  afterS : Option (List UInt32)
  /-- Rust 侧应用后的整层 `biasF32`。 -/
  afterF : Option (List UInt32)
  /-- Rust 侧撤销后的整层权重（应等于原 `w`）。 -/
  revertW : Option (List WTrit)
  /-- Rust 侧撤销后的整层偏置（应等于原 `b`）。 -/
  revertB : Option (List WTrit)
  /-- Rust 侧撤销后的整层 scale（应等于原 `scales`）。 -/
  revertS : Option (List UInt32)
  /-- Rust 侧撤销后的整层 `biasF32`（应等于原 `biasF32`）。 -/
  revertF : Option (List UInt32)
  deriving DecidableEq, Repr

/-- 完整层日志重算：应用、逆序撤销和两端的 `biasF32` 都要一致。 -/
def F32JournalCase.agree (c : F32JournalCase) : Bool :=
  let F : WF32Layer := { base := { rows := c.rows, cols := c.cols, w := c.w, b := c.b, scales := c.scales }, biasF32 := c.biasF32 }
  match applyAllWFJ F c.edits with
  | none =>
      c.afterW == none && c.afterB == none && c.afterS == none && c.afterF == none &&
        c.revertW == none && c.revertB == none && c.revertS == none && c.revertF == none
  | some p =>
      c.afterW == some p.1.base.w && c.afterB == some p.1.base.b &&
      c.afterS == some p.1.base.scales && c.afterF == some p.1.biasF32 &&
      c.revertW == some F.base.w && c.revertB == some F.base.b &&
      c.revertS == some F.base.scales && c.revertF == some F.biasF32 &&
      (applyAllBackWF p.1 p.2.reverse).map (fun F0 => (F0.base.w, F0.base.b, F0.base.scales, F0.biasF32)) ==
        some (F.base.w, F.base.b, F.base.scales, F.biasF32)

/-- Rust 侧跑出来的完整层撤销用例。 -/
def f32JournalCases : List F32JournalCase := [
  { name := "f32_set_bias", rows := 2, cols := 1, w := [.pos, .neg], b := [.pos, .neg], scales := [1069547520, 1075838976], biasF32 := [1048576000, 3208642560],
    edits := [.bias 0 .neg],
    afterW := some [.pos, .neg], afterB := some [.neg, .neg], afterS := some [1069547520, 1075838976], afterF := some [],
    revertW := some [.pos, .neg], revertB := some [.pos, .neg], revertS := some [1069547520, 1075838976], revertF := some [1048576000, 3208642560] },
  { name := "f32_swap_rows", rows := 2, cols := 2, w := [.pos, .neg, .zero, .pos], b := [.pos, .neg], scales := [1069547520, 1075838976], biasF32 := [1048576000, 3208642560],
    edits := [.swapRows 0 1],
    afterW := some [.zero, .pos, .pos, .neg], afterB := some [.neg, .pos], afterS := some [1075838976, 1069547520], afterF := some [3208642560, 1048576000],
    revertW := some [.pos, .neg, .zero, .pos], revertB := some [.pos, .neg], revertS := some [1069547520, 1075838976], revertF := some [1048576000, 3208642560] },
  { name := "f32_mixed_scale_swap_bias", rows := 2, cols := 2, w := [.pos, .neg, .zero, .pos], b := [.pos, .neg], scales := [1069547520, 1075838976], biasF32 := [1048576000, 3208642560],
    edits := [.setScale 0 1065353216, .swapRows 0 1, .bias 1 .pos],
    afterW := some [.zero, .pos, .pos, .neg], afterB := some [.neg, .pos], afterS := some [1075838976, 1065353216], afterF := some [],
    revertW := some [.pos, .neg, .zero, .pos], revertB := some [.pos, .neg], revertS := some [1069547520, 1075838976], revertF := some [1048576000, 3208642560] },
  { name := "f32_reject_bad_scale", rows := 2, cols := 2, w := [.pos, .neg, .zero, .pos], b := [.pos, .neg], scales := [1069547520, 1075838976], biasF32 := [1048576000, 3208642560],
    edits := [.setScale 0 2143289344],
    afterW := none, afterB := none, afterS := none, afterF := none,
    revertW := none, revertB := none, revertS := none, revertF := none }
]

/-- 完整层批量日志与 Rust 一致：七种编辑的应用、逆序撤销和 `biasF32` 都不漂移。 -/
theorem f32_journal_agree : f32JournalCases.all F32JournalCase.agree = true := by decide

/-- 完整层多层撤销用例：`Edit.layer` 真定位，整网快照逐层含 `biasF32`。
被拒时全部 `none`（整批校验失败，没有日志可撤）。 -/
structure F32NetJournalCase where
  /-- 用例名。 -/
  name : String
  /-- 首层（完整层）。 -/
  l1 : WF32Layer
  /-- 次层（完整层）。 -/
  l2 : WF32Layer
  /-- 补丁内容：`(layer, 编辑)`，按应用顺序。 -/
  edits : List (Nat × WEdit)
  /-- Rust 侧应用后的整网快照（逐层含 `biasF32`）。 -/
  after : Option (List (List WTrit × List WTrit × List UInt32 × List UInt32))
  /-- Rust 侧撤销后的整网快照（应等于原网络）。 -/
  revert : Option (List (List WTrit × List WTrit × List UInt32 × List UInt32))
  deriving DecidableEq, Repr

/-- 两层装成完整层表。 -/
def F32NetJournalCase.net (c : F32NetJournalCase) : WFLayers := [c.l1, c.l2]

/-- 整网快照视图：逐层 `(权重, 偏置, scale, biasF32)`。 -/
def F32NetJournalCase.view (n : WFLayers) :
    List (List WTrit × List WTrit × List UInt32 × List UInt32) :=
  n.map (fun F => (F.base.w, F.base.b, F.base.scales, F.biasF32))

/-- Lean 重算完整层跨层日志并逆序撤销，与 Rust 实跑逐层比。 -/
def F32NetJournalCase.agree (c : F32NetJournalCase) : Bool :=
  let net := c.net
  match applyAllNFJ net c.edits with
  | none => c.after == none && c.revert == none
  | some p =>
      c.after == some (F32NetJournalCase.view p.1) &&
        c.revert == some (F32NetJournalCase.view net) &&
        (applyAllBackNF p.1 p.2.reverse).map F32NetJournalCase.view ==
          some (F32NetJournalCase.view net)

/-- Rust 侧跑出来的完整层多层撤销用例。 -/
def f32NetJournalCases : List F32NetJournalCase := [
  { name := "f32_net_bias",
    l1 := { base := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, biasF32 := [1048576000, 3208642560] },
    l2 := { base := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] }, biasF32 := [1056964608] },
    edits := [(0, .bias 0 .pos), (1, .bias 0 .neg)],
    after := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.pos, .pos], [1065353216, 1073741824], []), ([.pos, .neg], [.neg], [1065353216], [])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824], [1048576000, 3208642560]), ([.pos, .neg], [.zero], [1065353216], [1056964608])] },
  { name := "f32_net_swap",
    l1 := { base := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, biasF32 := [1048576000, 3208642560] },
    l2 := { base := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] }, biasF32 := [1056964608] },
    edits := [(0, .swapRows 0 1)],
    after := some [([.neg, .zero, .pos, .pos, .neg, .zero], [.pos, .neg], [1073741824, 1065353216], [3208642560, 1048576000]), ([.pos, .neg], [.zero], [1065353216], [1056964608])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824], [1048576000, 3208642560]), ([.pos, .neg], [.zero], [1065353216], [1056964608])] },
  { name := "f32_net_mixed",
    l1 := { base := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, biasF32 := [1048576000, 3208642560] },
    l2 := { base := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] }, biasF32 := [1056964608] },
    edits := [(0, .setScale 0 1077936128), (0, .swapRows 0 1), (1, .bias 0 .pos)],
    after := some [([.neg, .zero, .pos, .pos, .neg, .zero], [.pos, .neg], [1073741824, 1077936128], [3208642560, 1048576000]), ([.pos, .neg], [.pos], [1065353216], [])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824], [1048576000, 3208642560]), ([.pos, .neg], [.zero], [1065353216], [1056964608])] },
  { name := "f32_net_reject",
    l1 := { base := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, biasF32 := [1048576000, 3208642560] },
    l2 := { base := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] }, biasF32 := [1056964608] },
    edits := [(0, .setScale 0 2143289344)],
    after := none, revert := none },
  { name := "f32_net_layer_oob",
    l1 := { base := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, biasF32 := [1048576000, 3208642560] },
    l2 := { base := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] }, biasF32 := [1056964608] },
    edits := [(2, .bias 0 .pos)],
    after := none, revert := none },
  { name := "f32_net_empty",
    l1 := { base := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] }, biasF32 := [1048576000, 3208642560] },
    l2 := { base := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] }, biasF32 := [1056964608] },
    edits := [],
    after := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824], [1048576000, 3208642560]), ([.pos, .neg], [.zero], [1065353216], [1056964608])], revert := some [([.pos, .neg, .zero, .neg, .zero, .pos], [.neg, .pos], [1065353216, 1073741824], [1048576000, 3208642560]), ([.pos, .neg], [.zero], [1065353216], [1056964608])] }
]

/-- 完整层多层撤销与 Rust 一致：跨层应用与逆序撤销后整网逐层（含 `biasF32`）相同。 -/
theorem f32_net_journal_agree : f32NetJournalCases.all F32NetJournalCase.agree = true := by decide

/-- 两层网络的前向用例：`Net::new` 真检查相接，`forward` 真跑。
输入长度不对时 Rust 返回 `Err`，这里记 `none`。 -/
structure NetCase where
  /-- 用例名。 -/
  name : String
  /-- 首层。 -/
  l1 : WLayer
  /-- 次层。 -/
  l2 : WLayer
  /-- 相邻层相接的证明（`decide` 在字面量上成立）。 -/
  hn : l1.rows = l2.cols
  /-- 输入批次。 -/
  inputs : List (List WTrit)
  /-- 每个输入的 Rust 输出；`none` 表示长度不对。 -/
  expected : List (Option (List WTrit))

/-- 把两层装成良构网络。 -/
def NetCase.net (c : NetCase) : WNet :=
  { head := c.l1, tail := [c.l2], chain := WChain.cons c.hn (WChain.nil c.l2) }

/-- Lean `forward` 重算每个输入，与 Rust 输出逐条比。 -/
def NetCase.agree (c : NetCase) : Bool :=
  c.inputs.map (fun x => c.net.forward x) == c.expected

/-- Rust 侧跑出来的前向用例。 -/
def netCases : List NetCase := [
  { name := "net_two_layers",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] },
    l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    hn := by decide,
    inputs := [[.pos, .pos, .neg], [.neg, .neg, .neg], [.zero, .zero, .zero], [.pos, .neg, .pos]],
    expected := [some [.zero], some [.neg], some [.neg], some [.zero]] },
  { name := "net_input_short",
    l1 := { rows := 2, cols := 3, w := [.pos, .neg, .zero, .neg, .zero, .pos], b := [.neg, .pos], scales := [1065353216, 1073741824] },
    l2 := { rows := 1, cols := 2, w := [.pos, .neg], b := [.zero], scales := [1065353216] },
    hn := by decide,
    inputs := [[.pos]],
    expected := [none] }
]

section PlanVerify

open TritFormal.WSP
open TritFormal.WSP.PlanVerify

/-- 一层夹具（与 Rust `Net::new` 真跑构造）。 -/
structure PlanLayerCase where
  rows : Nat
  cols : Nat
  w : List (List Trit)
  b : List Trit
  resid : Bool
  deriving DecidableEq

/-- 一条 oracle 样本。 -/
structure PlanSampleCase where
  input : List Trit
  output : List Trit
  deriving DecidableEq

/-- 一条行级见证。 -/
structure PlanCheckCase where
  input : List Trit
  target : Trit
  preactivation : Int
  deriving DecidableEq

/-- 一条计划步骤。 -/
structure PlanStepCase where
  layer : Nat
  row : Nat
  beforeW : List Trit
  beforeB : Trit
  afterW : List Trit
  afterB : Trit
  changed : Nat
  checks : List PlanCheckCase
  deriving DecidableEq

/-- 一条补丁编辑。 -/
inductive PlanEditCase where
  | setTrit (layer row col : Nat) (to : Trit)
  | setBias (layer row : Nat) (to : Trit)
  deriving DecidableEq

/-- 一个 `verify_plan` 对拍用例：网络、oracle、计划与 Rust 侧期望结果。 -/
structure PlanCase where
  name : String
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  steps : List PlanStepCase
  patch : List PlanEditCase
  expected : Bool
  deriving DecidableEq

def PlanLayerCase.toLayer (c : PlanLayerCase) : PlanLayer :=
  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, resid := c.resid }

def PlanSampleCase.toSample (c : PlanSampleCase) : Sample :=
  { input := c.input, output := c.output }

def PlanCheckCase.toCheck (c : PlanCheckCase) : RowCheck :=
  { input := c.input, target := c.target, preactivation := c.preactivation }

def PlanStepCase.toStep (c : PlanStepCase) : PlanStep :=
  { layer := c.layer, row := c.row, beforeW := c.beforeW, beforeB := c.beforeB,
    afterW := c.afterW, afterB := c.afterB, changed := c.changed,
    checks := c.checks.map PlanCheckCase.toCheck }

def PlanEditCase.toEdit : PlanEditCase → PlanEdit
  | .setTrit layer row col to => .setTrit layer row col to
  | .setBias layer row to => .setBias layer row to

def PlanCase.toNet (c : PlanCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def PlanCase.toPlan (c : PlanCase) : Plan :=
  { steps := c.steps.map PlanStepCase.toStep, patch := c.patch.map PlanEditCase.toEdit }

def PlanCase.toSamples (c : PlanCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

/-- Lean `verifyPlan` 重算，与 Rust `verify_plan` 的期望结果比。 -/
def PlanCase.agree (c : PlanCase) : Bool :=
  decide (verifyPlan c.toNet c.toPlan c.toSamples = c.expected)

/-- Rust 侧真跑 `verify_plan` 得到的用例表。 -/
def planCases : List PlanCase := [
  { name := "accept_empty_exact",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.True] }],
    steps := [],
    patch := [],
    expected := true },
  { name := "accept_weight_edit",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := true },
  { name := "accept_bias_edit",
    layers := [{ rows := 1, cols := 1, w := [[.Unknown]], b := [.False], resid := false }],
    samples := [{ input := [.True], output := [.True] }],
    steps := [{ layer := 0, row := 0, beforeW := [.Unknown], beforeB := .False, afterW := [.Unknown], afterB := .True, changed := 1, checks := [{ input := [.True], target := .True, preactivation := 1 }] }],
    patch := [PlanEditCase.setBias 0 0 .True],
    expected := true },
  { name := "accept_residual_bias",
    layers := [{ rows := 1, cols := 1, w := [[.Unknown]], b := [.False], resid := true }],
    samples := [{ input := [.True], output := [.True] }],
    steps := [{ layer := 0, row := 0, beforeW := [.Unknown], beforeB := .False, afterW := [.Unknown], afterB := .True, changed := 1, checks := [{ input := [.True], target := .True, preactivation := 1 }] }],
    patch := [PlanEditCase.setBias 0 0 .True],
    expected := true },
  { name := "accept_residual_cancel_oracle",
    layers := [{ rows := 1, cols := 1, w := [[.False]], b := [.Unknown], resid := true }],
    samples := [{ input := [.False], output := [.Unknown] }],
    steps := [],
    patch := [],
    expected := true },
  { name := "accept_two_layer_output_edit",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 1, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 1 0 0 .False],
    expected := true },
  { name := "accept_two_layer_hidden_edit",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := true },
  { name := "accept_2x2_row_edit",
    layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .True], resid := false }],
    samples := [{ input := [.True, .Unknown], output := [.False, .True] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True, .Unknown], beforeB := .Unknown, afterW := [.False, .Unknown], afterB := .Unknown, changed := 1, checks := [{ input := [.True, .Unknown], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := true },
  { name := "reject_patch_mismatch",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [],
    expected := false },
  { name := "reject_changed",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 0, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := false },
  { name := "reject_witness_target",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .True, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := false },
  { name := "reject_witness_pre",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := 0 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := false },
  { name := "reject_duplicate_step",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.True] }],
    steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.True], afterB := .Unknown, changed := 0, checks := [{ input := [.True], target := .True, preactivation := 1 }] }, { layer := 0, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.True], afterB := .Unknown, changed := 0, checks := [{ input := [.True], target := .True, preactivation := 1 }] }],
    patch := [],
    expected := false },
  { name := "reject_before_mismatch",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 0, beforeW := [.Unknown], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }] }],
    patch := [PlanEditCase.setTrit 0 0 0 .False],
    expected := false },
  { name := "reject_out_of_range_layer",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 1, row := 0, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [] }],
    patch := [PlanEditCase.setTrit 1 0 0 .False],
    expected := false },
  { name := "reject_out_of_range_row",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [{ layer := 0, row := 1, beforeW := [.True], beforeB := .Unknown, afterW := [.False], afterB := .Unknown, changed := 1, checks := [] }],
    patch := [PlanEditCase.setTrit 0 1 0 .False],
    expected := false },
  { name := "reject_oracle_mismatch",
    layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }],
    samples := [{ input := [.True], output := [.False] }],
    steps := [],
    patch := [],
    expected := false }
]

/-- `verify_plan` 与 Lean `verifyPlan` 逐例一致（含接受与各类篡改拒绝）。 -/
theorem plan_verify_agree : planCases.all PlanCase.agree = true := by decide

end PlanVerify

section GaugeAlign

open TritFormal.WSP
open TritFormal.WSP.PlanGauge

/-- 一层 gauge 夹具（scale / bias_f32 以 32 位模式表示）。 -/
structure GaugeLayerCase where
  rows : Nat
  cols : Nat
  w : List (List Trit)
  b : List Trit
  s : List UInt32
  m : List UInt32
  resid : Bool
  deriving DecidableEq

/-- 一个三值网络夹具。 -/
structure GaugeNetCase where
  inputDim : Nat
  layers : List GaugeLayerCase
  deriving DecidableEq

/-- 一个 `align_gauge` 对拍用例：源网络、目标网络与 Rust 侧真实输出。 -/
structure GaugeCase where
  name : String
  src : GaugeNetCase
  dst : GaugeNetCase
  expected : Option (List SPerm)
  deriving DecidableEq

def GaugeLayerCase.toLayer (c : GaugeLayerCase) : GLayer :=
  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, s := c.s, m := c.m, resid := c.resid }

def GaugeNetCase.toNet (c : GaugeNetCase) : GNet :=
  { inputDim := c.inputDim, layers := c.layers.map GaugeLayerCase.toLayer }

/-- Lean `alignGauge` 与 Rust 的置换表逐条一致；Some 还要过约束与 `verifyAlignment`。 -/
def GaugeCase.agree (c : GaugeCase) : Bool :=
  decide (alignGauge c.src.toNet c.dst.toNet = c.expected) &&
  match c.expected with
  | none => true
  | some qs => constraintsOK c.src.inputDim (c.src.layers.map GaugeLayerCase.toLayer) qs &&
      verifyAlignment c.src.toNet c.dst.toNet qs

/-- Rust 侧真跑 `align_gauge` 得到的用例表。 -/
def gaugeCases : List GaugeCase := [
  { name := "accept_single_identity", src := { inputDim := 1, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 1, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [0], flip := [false] }] },
  { name := "accept_plain_signed", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .True], s := [0x3F800000, 0x40000000], m := [0x3F000000, 0xBFC00000], resid := false }, { rows := 1, cols := 2, w := [[.False, .True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.Unknown, .True], [.True, .Unknown]], b := [.False, .Unknown], s := [0x40000000, 0x3F800000], m := [0x3FC00000, 0x3F000000], resid := false }, { rows := 1, cols := 2, w := [[.False, .False]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [1, 0], flip := [true, false] }, { perm := [0], flip := [false] }] },
  { name := "accept_plain_identity", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .True], s := [0x3F800000, 0x40000000], m := [0x3F000000, 0xBFC00000], resid := false }, { rows := 1, cols := 2, w := [[.False, .True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .True], s := [0x3F800000, 0x40000000], m := [0x3F000000, 0xBFC00000], resid := false }, { rows := 1, cols := 2, w := [[.False, .True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [0, 1], flip := [false, false] }, { perm := [0], flip := [false] }] },
  { name := "accept_residual_identity", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := true }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := true }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [0, 1], flip := [false, false] }, { perm := [0], flip := [false] }] },
  { name := "accept_residual_coupled", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x40000000], m := [0x3E800000, 0xBF400000], resid := false }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .True], s := [0x3F800000, 0x3F800000], m := [0x3F000000, 0x3FC00000], resid := true }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.Unknown, .True], [.False, .Unknown]], b := [.Unknown, .Unknown], s := [0x40000000, 0x3F800000], m := [0xBF400000, 0xBE800000], resid := false }, { rows := 2, cols := 2, w := [[.False, .Unknown], [.Unknown, .True]], b := [.True, .Unknown], s := [0x3F800000, 0x3F800000], m := [0x3FC00000, 0xBF000000], resid := true }, { rows := 1, cols := 2, w := [[.Unknown, .False]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := some [{ perm := [1, 0], flip := [false, true] }, { perm := [1, 0], flip := [false, true] }, { perm := [0], flip := [false] }] },
  { name := "reject_residual_coupling", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := true }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.Unknown, .True], [.True, .Unknown]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := true }, { rows := 1, cols := 2, w := [[.Unknown, .True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := none },
  { name := "reject_scale_mismatch", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x40000000, 0x3F800000], m := [], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := none },
  { name := "reject_bias_f32_mismatch", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [0x3F000000, 0xBFC00000], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [0x3F000000, 0x3FC00000], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, expected := none },
  { name := "reject_output_permutation", src := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }] }, dst := { inputDim := 2, layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }, { rows := 2, cols := 2, w := [[.Unknown, .True], [.True, .Unknown]], b := [.Unknown, .Unknown], s := [0x3F800000, 0x3F800000], m := [], resid := false }] }, expected := none },
  { name := "reject_bias_mismatch", src := { inputDim := 1, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], s := [0x3F800000], m := [], resid := false }] }, dst := { inputDim := 1, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.True], s := [0x3F800000], m := [], resid := false }] }, expected := none }
]

/-- `align_gauge` 与 Lean `alignGauge` 逐例一致（含残差耦合与输出层约束）。 -/
theorem gauge_align_agree : gaugeCases.all GaugeCase.agree = true := by decide

end GaugeAlign

section PlanRow

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow

/-- 一层行探测夹具。 -/
structure RowLayoutCase where
  rows : Nat
  cols : Nat
  w : List (List Trit)
  b : List Trit
  resid : Bool
  deriving DecidableEq

def RowLayoutCase.toLayer (c : RowLayoutCase) : PlanLayer :=
  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, resid := c.resid }

/-- 一条输入→目标约束（对应 Rust `RowConstraint`）。 -/
structure RowConstraintCase where
  input : List Trit
  target : Trit
  deriving DecidableEq

def RowConstraintCase.toConstraint (c : RowConstraintCase) : RowConstraint :=
  { input := c.input, target := c.target }

/-- 一条行级见证（对应 Rust `RowCheck`）。 -/
structure RowCheckCase where
  input : List Trit
  target : Trit
  preactivation : Int
  deriving DecidableEq

def RowCheckCase.toCheck (c : RowCheckCase) : RowCheck :=
  { input := c.input, target := c.target, preactivation := c.preactivation }

/-- `row_preactivation` / `row_output` / `verify_row_checks` 对拍用例。 -/
structure RowProbeCase where
  name : String
  layer : RowLayoutCase
  row : Nat
  weights : List Trit
  bias : Trit
  input : List Trit
  expectedPre : Int
  expectedOut : Trit
  checks : List RowCheckCase
  expectedVerify : Bool
  deriving DecidableEq

/-- Lean 重算三个公开探针，与 Rust 期望逐项一致。 -/
def RowProbeCase.agree (c : RowProbeCase) : Bool :=
  decide (rowPre c.weights c.bias c.input = c.expectedPre) &&
  decide (rowOut c.layer.toLayer c.row c.weights c.bias c.input = c.expectedOut) &&
  decide (verifyRowChecks c.layer.toLayer c.row c.weights c.bias
    (c.checks.map RowCheckCase.toCheck) = c.expectedVerify)

/-- `solve_row` 对拍用例：Rust 输出（无解为 `none`）与穷举参照。 -/
structure RowSolveCase where
  name : String
  layer : RowLayoutCase
  row : Nat
  constraints : List RowConstraintCase
  maxChanges : Nat
  expected : Option (List Trit × Trit × Nat)
  deriving DecidableEq

/-- Lean 穷举参照 `minimalChanges` 与 Rust 结果核验：解的约束、改动数、最小性。 -/
def RowSolveCase.agree (c : RowSolveCase) : Bool :=
  let L := c.layer.toLayer
  let oldW := c.layer.w.getD c.row []
  let oldB := c.layer.b.getD c.row .Unknown
  let cs := c.constraints.map RowConstraintCase.toConstraint
  match c.expected with
  | none => decide (minimalChanges L c.row oldW oldB cs c.maxChanges = none)
  | some (ws, b, k) =>
      rowSatisfies L c.row ws b cs &&
      decide (changedCount oldW ws oldB b = k) &&
      decide (minimalChanges L c.row oldW oldB cs c.maxChanges = some k)

/-- Rust 侧真跑行探针得到的用例表。 -/
def rowProbeCases : List RowProbeCase := [
  { name := "plain_pos_accept", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, weights := [.True, .True], bias := .Unknown, input := [.True, .True], expectedPre := 2, expectedOut := .True, checks := [{ input := [.True, .True], target := .True, preactivation := 2 }], expectedVerify := true },
  { name := "plain_neg_tampered_pre", layer := { rows := 2, cols := 2, w := [[.False, .True], [.Unknown, .False]], b := [.False, .Unknown], resid := false }, row := 1, weights := [.False, .True], bias := .False, input := [.True, .False], expectedPre := -3, expectedOut := .False, checks := [{ input := [.True, .False], target := .False, preactivation := -2 }], expectedVerify := false },
  { name := "residual_skip_zero", layer := { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .False]], b := [.Unknown, .Unknown], resid := true }, row := 1, weights := [.Unknown, .False], bias := .Unknown, input := [.True, .False], expectedPre := 1, expectedOut := .Unknown, checks := [{ input := [.True, .False], target := .Unknown, preactivation := 1 }], expectedVerify := true },
  { name := "plain_wrong_target_rejected", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, weights := [.True, .True], bias := .Unknown, input := [.True, .True], expectedPre := 2, expectedOut := .True, checks := [{ input := [.True, .True], target := .False, preactivation := 2 }], expectedVerify := false }
]

/-- Rust 侧真跑 `solve_row` 得到的用例表。 -/
def rowSolveCases : List RowSolveCase := [
  { name := "solve_two_weight_flip", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True, .True], target := .False }], maxChanges := 3, expected := some ([.False, .False], .Unknown, 2) },
  { name := "solve_conflict_infeasible", layer := { rows := 1, cols := 1, w := [[.Unknown]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True], target := .True }, { input := [.True], target := .False }], maxChanges := 2, expected := none },
  { name := "solve_already_satisfied", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True], target := .True }], maxChanges := 1, expected := some ([.True], .Unknown, 0) },
  { name := "solve_bias_only", layer := { rows := 1, cols := 2, w := [[.Unknown, .Unknown]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.Unknown, .Unknown], target := .True }], maxChanges := 1, expected := some ([.Unknown, .Unknown], .True, 1) },
  { name := "solve_residual_skip_zero", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := true }, row := 0, constraints := [{ input := [.True], target := .Unknown }], maxChanges := 2, expected := some ([.False], .Unknown, 1) },
  { name := "solve_residual_unreachable", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := true }, row := 0, constraints := [{ input := [.False], target := .True }], maxChanges := 2, expected := none },
  { name := "solve_no_constraints", layer := { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.False], resid := false }, row := 0, constraints := [], maxChanges := 2, expected := some ([.True, .Unknown], .False, 0) }
]

/-- 行 pre-activation / 输出 / 记录复核与 Lean 模型逐例一致。 -/
theorem row_probe_agree : rowProbeCases.all RowProbeCase.agree = true := by decide

/-- `solve_row` 的解有效性、最小改动数与无解分类与穷举参照逐例一致。 -/
theorem row_solve_agree : rowSolveCases.all RowSolveCase.agree = true := by decide

end PlanRow

section PlanLift

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanLift

/-- 一个 `plan_edits_detailed` 成功用例：网络、oracle 与 Rust 产出的步骤。 -/
structure LiftSolvedCase where
  name : String
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  steps : List PlanStepCase

def LiftSolvedCase.toNet (c : LiftSolvedCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def LiftSolvedCase.toSamples (c : LiftSolvedCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

def LiftSolvedCase.toSteps (c : LiftSolvedCase) : List PlanStep :=
  c.steps.map PlanStepCase.toStep

def LiftSolvedCase.toPlan (c : LiftSolvedCase) : Plan :=
  { steps := c.toSteps, patch := compilePatch c.toSteps }

/-- Lean 复核门与 `verifyPlan` 重算 Rust 的成功计划。 -/
def LiftSolvedCase.agree (c : LiftSolvedCase) : Bool :=
  decide (planEditsResult c.toNet c.toSamples c.toSteps 0 = some c.toPlan) &&
  decide (verifyPlan c.toNet c.toPlan c.toSamples = true)

/-- 一条从 solved 计划提取的 `makeStep` 对拍用例。 -/
structure LiftStepCase where
  name : String
  layer : PlanLayerCase
  layerIndex : Nat
  row : Nat
  afterW : List Trit
  afterB : Trit
  changed : Nat
  constraints : List RowConstraintCase
  expected : PlanStepCase

/-- Lean `makeStep` 重建出的步骤与 Rust `PlanStep` 逐字段相等。 -/
def LiftStepCase.agree (c : LiftStepCase) : Bool :=
  decide (makeStep c.layer.toLayer c.layerIndex c.row c.afterW c.afterB c.changed
    (c.constraints.map RowConstraintCase.toConstraint) = some c.expected.toStep)

/-- 单层输出行无解用例：Rust 诊断与 `outputConstraints` 穷举参照对照。 -/
structure LiftRowInfeasibleCase where
  name : String
  layer : PlanLayerCase
  samples : List PlanSampleCase
  maxChanges : Nat

def LiftRowInfeasibleCase.toNet (c : LiftRowInfeasibleCase) : PlanNet :=
  { layers := [c.layer.toLayer] }

def LiftRowInfeasibleCase.toSamples (c : LiftRowInfeasibleCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

/-- `planEditsResult` 必须失败，且输出行约束在 `maxChanges` 内无解。 -/
def LiftRowInfeasibleCase.agree (c : LiftRowInfeasibleCase) : Bool :=
  let L := c.layer.toLayer
  let samples := c.toSamples
  let constraints := outputConstraints samples 0
  let oldW := c.layer.w.getD 0 []
  let oldB := c.layer.b.getD 0 .Unknown
  decide (planEditsResult c.toNet samples [] 0 = none) &&
  decide (minimalChanges L 0 oldW oldB constraints c.maxChanges = none)

/-- Rust 侧真跑 `plan_edits_detailed` 得到的成功用例表。 -/
def liftSolvedCases : List LiftSolvedCase := [
  { name := "lift_output_edit_1x1", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.False], resid := false }], samples := [{ input := [.True], output := [.False] },
    { input := [.False], output := [.False] },
    { input := [.Unknown], output := [.False] }], steps := [{ layer := 0, row := 0, beforeW := [.True], beforeB := .False, afterW := [.Unknown], afterB := .False, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }, { input := [.False], target := .False, preactivation := -1 }, { input := [.Unknown], target := .False, preactivation := -1 }] }] },
  { name := "lift_output_already_exact", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.False], resid := false }], samples := [{ input := [.True], output := [.Unknown] },
    { input := [.False], output := [.False] },
    { input := [.Unknown], output := [.False] }], steps := [] },
  { name := "lift_output_edit_two_layer", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.False], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], steps := [{ layer := 1, row := 0, beforeW := [.True, .Unknown], beforeB := .False, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] }] },
  { name := "lift_hidden_row_pushback", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.Unknown] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], steps := [{ layer := 0, row := 1, beforeW := [.Unknown, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 2, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] }] }
]

/-- Rust 计划中每一步的 `makeStep` 对拍表。 -/
def liftStepCases : List LiftStepCase := [
  { name := "lift_output_edit_1x1_step0", layer := { rows := 1, cols := 1, w := [[.True]], b := [.False], resid := false }, layerIndex := 0, row := 0, afterW := [.Unknown], afterB := .False, changed := 1, constraints := [{ input := [.True], target := .False }, { input := [.False], target := .False }, { input := [.Unknown], target := .False }], expected := { layer := 0, row := 0, beforeW := [.True], beforeB := .False, afterW := [.Unknown], afterB := .False, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }, { input := [.False], target := .False, preactivation := -1 }, { input := [.Unknown], target := .False, preactivation := -1 }] } },
  { name := "lift_output_edit_two_layer_step0", layer := { rows := 1, cols := 2, w := [[.True, .Unknown]], b := [.False], resid := false }, layerIndex := 1, row := 0, afterW := [.True, .True], afterB := .False, changed := 1, constraints := [{ input := [.True, .True], target := .True }, { input := [.True, .False], target := .False }, { input := [.False, .True], target := .False }, { input := [.False, .False], target := .False }], expected := { layer := 1, row := 0, beforeW := [.True, .Unknown], beforeB := .False, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] } },
  { name := "lift_hidden_row_pushback_step0", layer := { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, layerIndex := 0, row := 1, afterW := [.True, .True], afterB := .False, changed := 2, constraints := [{ input := [.True, .True], target := .True }, { input := [.True, .False], target := .False }, { input := [.False, .True], target := .False }, { input := [.False, .False], target := .False }], expected := { layer := 0, row := 1, beforeW := [.Unknown, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 2, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] } }
]

/-- Rust 侧真跑失败诊断得到的输出行无解用例表。 -/
def liftRowInfeasibleCases : List LiftRowInfeasibleCase := [
  { name := "lift_row_infeasible_output", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, samples := [{ input := [.True, .True], output := [.False] }], maxChanges := 1 }
]

/-- 计划成功路径的独立复核门与 `verifyPlan` 与 Rust 一致。 -/
theorem lift_solved_agree : liftSolvedCases.all LiftSolvedCase.agree = true := by decide

/-- 计划步骤构造 `makeStep` 的字段、见证与复核与 Rust 逐例一致。 -/
theorem lift_step_agree : liftStepCases.all LiftStepCase.agree = true := by decide

/-- 单层输出行无解：失败门与 `outputConstraints` 穷举参照一致。 -/
theorem lift_row_infeasible_agree : liftRowInfeasibleCases.all LiftRowInfeasibleCase.agree = true := by decide

end PlanLift

section PlanCandidates

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanCandidates

/-- 一个隐藏候选条目：层、行、逐样本目标与评分。 -/
structure CandidateItemCase where
  layer : Nat
  row : Nat
  targets : List Trit
  score : Nat
  deriving DecidableEq

/-- 一组隐藏候选对拍用例。 -/
structure CandidateCase where
  name : String
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  used : List (Nat × Nat)
  maxBranch : Nat
  expected : List CandidateItemCase
  deriving DecidableEq

def CandidateCase.toNet (c : CandidateCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def CandidateCase.toSamples (c : CandidateCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

/-- Lean `hiddenCandidates`（含激活收集、翻转模式、去重、评分、排序截断）与 Rust 一致。 -/
def CandidateCase.agree (c : CandidateCase) : Bool :=
  let net := c.toNet
  let samples := c.toSamples
  let actual := hiddenCandidates net samples (mismatchIndices net samples) c.used c.maxBranch
  let expected := c.expected.map fun e =>
    ({ layer := e.layer, row := e.row, targets := e.targets, score := e.score } : HiddenCandidate)
  decide (actual = expected)

/-- Rust 侧真跑 `hidden_candidates` 得到的候选表。 -/
def candidateCases : List CandidateCase := [
  { name := "candidates_two_layer_all_neg", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], used := [], maxBranch := 64, expected := [{ layer := 0, row := 0, targets := [.True, .False, .False, .False], score := 2 },
    { layer := 0, row := 0, targets := [.False, .False, .True, .False], score := 2 },
    { layer := 0, row := 1, targets := [.True, .False, .False, .False], score := 2 },
    { layer := 0, row := 1, targets := [.False, .True, .False, .False], score := 2 },
    { layer := 0, row := 0, targets := [.False, .True, .False, .False], score := 1 },
    { layer := 0, row := 0, targets := [.True, .True, .True, .False], score := 1 },
    { layer := 0, row := 1, targets := [.False, .False, .True, .False], score := 1 },
    { layer := 0, row := 1, targets := [.True, .True, .True, .False], score := 1 }] },
  { name := "candidates_used_row0_truncated", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], used := [(0, 0)], maxBranch := 3, expected := [{ layer := 0, row := 1, targets := [.True, .False, .False, .False], score := 2 },
    { layer := 0, row := 1, targets := [.False, .True, .False, .False], score := 2 },
    { layer := 0, row := 1, targets := [.False, .False, .True, .False], score := 1 }] },
  { name := "candidates_residual_hidden", layers := [{ rows := 2, cols := 2, w := [[.True, .True], [.True, .False]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.True] }], used := [], maxBranch := 64, expected := [{ layer := 0, row := 0, targets := [.True, .False, .False, .False], score := 3 },
    { layer := 0, row := 0, targets := [.True, .False, .False, .True], score := 3 },
    { layer := 0, row := 0, targets := [.True, .True, .False, .True], score := 2 },
    { layer := 0, row := 1, targets := [.True, .True, .Unknown, .False], score := 2 },
    { layer := 0, row := 1, targets := [.True, .False, .Unknown, .False], score := 2 },
    { layer := 0, row := 1, targets := [.True, .Unknown, .Unknown, .True], score := 2 },
    { layer := 0, row := 1, targets := [.True, .True, .Unknown, .True], score := 2 },
    { layer := 0, row := 1, targets := [.True, .False, .Unknown, .True], score := 2 }] },
  { name := "candidates_three_layers_order", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 2, cols := 2, w := [[.Unknown, .Unknown], [.Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], used := [], maxBranch := 6, expected := [{ layer := 1, row := 0, targets := [.False, .False, .False, .False], score := 4 },
    { layer := 1, row := 1, targets := [.False, .False, .False, .False], score := 4 },
    { layer := 1, row := 0, targets := [.False, .Unknown, .Unknown, .Unknown], score := 1 },
    { layer := 1, row := 0, targets := [.Unknown, .False, .Unknown, .Unknown], score := 1 },
    { layer := 1, row := 0, targets := [.Unknown, .Unknown, .False, .Unknown], score := 1 },
    { layer := 1, row := 0, targets := [.Unknown, .Unknown, .Unknown, .False], score := 1 }] },
  { name := "candidates_single_layer_empty", layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], used := [], maxBranch := 64, expected := [] }
]

/-- 隐藏候选生成与 Lean 模型逐例一致。 -/
theorem candidate_agree : candidateCases.all CandidateCase.agree = true := by decide

end PlanCandidates

section PlanSearch

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanRowSearch
open TritFormal.WSP.PlanSearch

/-- 期望诊断：成功计划步骤表或失败分类 + 节点数 + 失配数。 -/
inductive SearchVerdict where
  | solved (steps : List PlanStepCase) (nodes : Nat)
  | failed (reason : PlanFailureReason) (nodes : Nat) (mismatches : Nat)
  deriving DecidableEq

/-- 一次 `plan_edits_detailed` 搜索对拍用例。 -/
structure SearchCase where
  name : String
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  options : PlanOptions
  expected : SearchVerdict

def SearchCase.toNet (c : SearchCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def SearchCase.toSamples (c : SearchCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

/-- Lean 搜索模型（含独立复核门）与 Rust 结果一致。 -/
def SearchCase.agree (c : SearchCase) : Bool :=
  let actual := planEditsDetailedModel solveRowModel c.toNet c.toSamples c.options
  match c.expected, actual with
  | .solved expectedSteps nodes, .solved plan actualNodes =>
      decide (plan.steps = expectedSteps.map PlanStepCase.toStep) &&
      decide (actualNodes = nodes) &&
      decide (verifyPlan c.toNet plan c.toSamples = true)
  | .failed expectedReason nodes mismatches, .failed failure =>
      decide (failure.reason = expectedReason) &&
      decide (failure.nodes = nodes) &&
      decide (failure.mismatches = mismatches)
  | _, _ => false

/-- Rust 侧真跑 `plan_edits_detailed` 得到的搜索对拍用例表。 -/
def searchCases : List SearchCase := [
  { name := "search_single_solved", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.False], resid := false }], samples := [{ input := [.True], output := [.False] },
    { input := [.False], output := [.False] },
    { input := [.Unknown], output := [.False] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.solved [{ layer := 0, row := 0, beforeW := [.True], beforeB := .False, afterW := [.Unknown], afterB := .False, changed := 1, checks := [{ input := [.True], target := .False, preactivation := -1 }, { input := [.False], target := .False, preactivation := -1 }, { input := [.Unknown], target := .False, preactivation := -1 }] }] 4 },
  { name := "search_single_exact", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True] },
    { input := [.False], output := [.False] },
    { input := [.Unknown], output := [.Unknown] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.solved [] 1 },
  { name := "search_single_infeasible", layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] }], options := { maxRowChanges := 1, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.failed (PlanFailureReason.rowInfeasible 0 0 1) 2 1 },
  { name := "search_row_budget_zero", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.False] }], options := { maxRowChanges := 6, maxRowNodes := 0, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.failed (PlanFailureReason.rowBudgetExhausted 0 0) 0 1 },
  { name := "search_total_budget_zero", layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.False] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 0, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.failed (PlanFailureReason.totalBudgetExhausted) 0 1 },
  { name := "search_two_layer_hidden_exhausted", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := false }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] }], options := { maxRowChanges := 0, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 1 }, expected := SearchVerdict.failed (PlanFailureReason.hiddenCandidatesExhausted 1 0) 2 1 },
  { name := "search_residual_hidden_exhausted", layers := [{ rows := 2, cols := 2, w := [[.True, .True], [.True, .False]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.True] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.failed (PlanFailureReason.hiddenCandidatesExhausted 8 0) 341 2 },
  { name := "search_residual_hidden_solved", layers := [{ rows := 2, cols := 2, w := [[.Unknown, .Unknown], [.Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.Unknown, .Unknown]], b := [.Unknown], resid := false }], samples := [{ input := [.Unknown, .Unknown], output := [.False] },
    { input := [.Unknown, .True], output := [.True] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.solved [{ layer := 0, row := 0, beforeW := [.Unknown, .Unknown], beforeB := .Unknown, afterW := [.Unknown, .False], afterB := .True, changed := 2, checks := [{ input := [.Unknown, .Unknown], target := .True, preactivation := 1 }, { input := [.Unknown, .True], target := .Unknown, preactivation := 0 }] }, { layer := 1, row := 0, beforeW := [.Unknown, .Unknown], beforeB := .Unknown, afterW := [.False, .True], afterB := .Unknown, changed := 2, checks := [{ input := [.True, .Unknown], target := .False, preactivation := -1 }, { input := [.Unknown, .True], target := .True, preactivation := 1 }] }] 20 }
]

/-- 搜索控制流、失败分类与节点预算与 Lean 模型逐例一致。 -/
theorem search_agree : searchCases.all SearchCase.agree = true := by decide

end PlanSearch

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

section PlanSearchDeep

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanSearch

/-- 深层残差网络搜索对拍：残差两层 + 输出层的成功与隐藏候选耗尽。 -/
def deepSearchCases : List SearchCase := [
  { name := "search_deep_residual_solved", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], options := { maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }, expected := SearchVerdict.solved [{ layer := 2, row := 0, beforeW := [.True, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] }] 5 },
  { name := "search_deep_residual_hidden_exhausted", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.False] }], options := { maxRowChanges := 0, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 1 }, expected := SearchVerdict.failed (PlanFailureReason.hiddenCandidatesExhausted 1 0) 2 1 }
]

/-- 深层残差搜索与 Lean 模型逐例一致（含残差前向与复核门）。 -/
theorem deep_search_agree : deepSearchCases.all SearchCase.agree = true := by decide

end PlanSearchDeep

section PlanLiftDeep

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanLift

/-- 深层残差 `plan_edits_detailed` 成功用例。 -/
def deepLiftSolvedCases : List LiftSolvedCase := [
  { name := "lift_deep_residual_output", layers := [{ rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 2, cols := 2, w := [[.True, .Unknown], [.Unknown, .True]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] },
    { input := [.True, .False], output := [.False] },
    { input := [.False, .True], output := [.False] },
    { input := [.False, .False], output := [.False] }], steps := [{ layer := 2, row := 0, beforeW := [.True, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] }] }
]

/-- 深层残差成功计划的 `makeStep` 对拍表。 -/
def deepLiftStepCases : List LiftStepCase := [
  { name := "lift_deep_residual_output_step0", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, layerIndex := 2, row := 0, afterW := [.True, .True], afterB := .False, changed := 1, constraints := [{ input := [.True, .True], target := .True }, { input := [.True, .False], target := .False }, { input := [.False, .True], target := .False }, { input := [.False, .False], target := .False }], expected := { layer := 2, row := 0, beforeW := [.True, .True], beforeB := .Unknown, afterW := [.True, .True], afterB := .False, changed := 1, checks := [{ input := [.True, .True], target := .True, preactivation := 1 }, { input := [.True, .False], target := .False, preactivation := -1 }, { input := [.False, .True], target := .False, preactivation := -1 }, { input := [.False, .False], target := .False, preactivation := -3 }] } }
]

/-- 深层残差计划复核门与 `verifyPlan` 与 Rust 一致。 -/
theorem deep_lift_solved_agree : deepLiftSolvedCases.all LiftSolvedCase.agree = true := by decide

/-- 深层残差步骤 `makeStep` 与 Rust 一致。 -/
theorem deep_lift_step_agree : deepLiftStepCases.all LiftStepCase.agree = true := by decide

end PlanLiftDeep

section PlanErrors

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanErrors

/-- 错误门：`check_arch`、`solve_row` 或 `plan_edits_detailed` 的前置错误。 -/
inductive ErrorGate where
| checkArch
| row
| plan
deriving DecidableEq

structure ErrConstraintCase where
  input : List Trit
deriving DecidableEq

def ErrConstraintCase.toConstraint (c : ErrConstraintCase) : RowConstraint :=
  { input := c.input, target := .Unknown }

/-- 一个错误门对拍用例。 -/
structure PlanErrorCase where
  name : String
  gate : ErrorGate
  layers : List PlanLayerCase
  samples : List PlanSampleCase
  row : Nat
  constraints : List ErrConstraintCase
  expected : Option PlanError
deriving DecidableEq

def PlanErrorCase.toNet (c : PlanErrorCase) : PlanNet :=
  { layers := c.layers.map PlanLayerCase.toLayer }

def PlanErrorCase.toSamples (c : PlanErrorCase) : List Sample :=
  c.samples.map PlanSampleCase.toSample

def PlanErrorCase.result (c : PlanErrorCase) : Option PlanError :=
  match c.gate with
  | .checkArch => checkArch c.toNet c.toSamples
  | .plan => planGate c.toNet c.toSamples
  | .row =>
    match c.layers with
    | [] => none
    | l :: _ => rowError l.toLayer c.row (c.constraints.map ErrConstraintCase.toConstraint)

def PlanErrorCase.agree (c : PlanErrorCase) : Bool :=
  decide (c.result = c.expected)

/-- Rust 侧真跑 `check_arch` / `solve_row` / `plan_edits_detailed` 得到的错误门用例。 -/
def planErrorCases : List PlanErrorCase := [
  { name := "err_arch_input", gate := .checkArch, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True] }], row := 0, constraints := [], expected := some { kind := .inputDim, expected := 1, got := 2 } },
  { name := "err_arch_output", gate := .checkArch, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True, .True] }], row := 0, constraints := [], expected := some { kind := .outputDim, expected := 2, got := 1 } },
  { name := "err_arch_input_before_output", gate := .checkArch, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True, .True] }], row := 0, constraints := [], expected := some { kind := .inputDim, expected := 1, got := 2 } },
  { name := "err_row_out_of_bounds", gate := .row, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] }], row := 1, constraints := [{ input := [.True, .True] }], expected := some { kind := .rowOutOfBounds, expected := 1, got := 1 } },
  { name := "err_row_residual_before_constraint", gate := .row, layers := [{ rows := 2, cols := 3, w := [[.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }], samples := [{ input := [.True, .True, .True], output := [.True, .True] }], row := 0, constraints := [{ input := [.True] }], expected := some { kind := .residual, expected := 2, got := 3 } },
  { name := "err_row_out_of_bounds_before_residual", gate := .row, layers := [{ rows := 2, cols := 3, w := [[.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }], samples := [{ input := [.True, .True, .True], output := [.True, .True] }], row := 2, constraints := [{ input := [.True] }], expected := some { kind := .rowOutOfBounds, expected := 2, got := 2 } },
  { name := "err_row_constraint_input", gate := .row, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] }], row := 0, constraints := [{ input := [.True] }], expected := some { kind := .constraintInput, expected := 2, got := 1 } },
  { name := "err_row_ok", gate := .row, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .True], output := [.True] }], row := 0, constraints := [{ input := [.Unknown, .Unknown] }], expected := none },
  { name := "err_plan_residual_first_layer", gate := .plan, layers := [{ rows := 2, cols := 3, w := [[.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }], samples := [{ input := [.True, .True, .True], output := [.True, .True] }], row := 0, constraints := [], expected := some { kind := .residual, expected := 2, got := 3 } },
  { name := "err_plan_residual_later_layer", gate := .plan, layers := [{ rows := 3, cols := 3, w := [[.True, .Unknown, .Unknown], [.Unknown, .True, .Unknown], [.Unknown, .Unknown, .True]], b := [.Unknown, .Unknown, .Unknown], resid := false }, { rows := 2, cols := 3, w := [[.Unknown, .Unknown, .Unknown], [.Unknown, .Unknown, .Unknown]], b := [.Unknown, .Unknown], resid := true }, { rows := 1, cols := 2, w := [[.Unknown, .Unknown]], b := [.Unknown], resid := false }], samples := [{ input := [.True, .False, .True], output := [.True] }], row := 0, constraints := [], expected := some { kind := .residual, expected := 2, got := 3 } },
  { name := "err_plan_input_mismatch", gate := .plan, layers := [{ rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True] }], row := 0, constraints := [], expected := some { kind := .inputDim, expected := 1, got := 2 } },
  { name := "err_plan_output_mismatch", gate := .plan, layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }], samples := [{ input := [.True], output := [.True, .True] }], row := 0, constraints := [], expected := some { kind := .outputDim, expected := 2, got := 1 } }
]

/-- 形状错误分类、expected/got 与错误门优先级与 Rust 逐例一致。 -/
theorem plan_error_agree : planErrorCases.all PlanErrorCase.agree = true := by decide

end PlanErrors

section PlanTypesVectors

open TritFormal.WSP
open TritFormal.WSP.PlanTypes

/-- `PlanOptions::default` 向量。 -/
structure PlanOptionCase where
  name : String
  maxRowChanges : Nat
  maxRowNodes : Nat
  maxTotalNodes : Nat
  maxHiddenEdits : Nat
  maxBranch : Nat
  deriving DecidableEq

def PlanOptionCase.agree (c : PlanOptionCase) : Bool :=
  let o := defaultPlanOptions
  decide (o.maxRowChanges = c.maxRowChanges && o.maxRowNodes = c.maxRowNodes &&
    o.maxTotalNodes = c.maxTotalNodes && o.maxHiddenEdits = c.maxHiddenEdits &&
    o.maxBranch = c.maxBranch) &&
  decide (defaultPlanOptions = PlanSearch.defaultPlanOptions)

/-- `PlanFailure` 字段与原因分类向量。 -/
structure PlanFailureCase where
  name : String
  reason : PlanFailureReason
  nodes : Nat
  mismatches : Nat
  expected : PlanFailure
  deriving DecidableEq

def PlanFailureCase.agree (c : PlanFailureCase) : Bool :=
  decide (({ reason := c.reason, nodes := c.nodes, mismatches := c.mismatches } : PlanFailure) = c.expected)

def planOptionCases : List PlanOptionCase := [
  { name := "plan_options_default", maxRowChanges := 6, maxRowNodes := 200000, maxTotalNodes := 2000000, maxHiddenEdits := 1, maxBranch := 64 }
]

def planFailureCases : List PlanFailureCase := [
  { name := "failure_empty_network", reason := PlanSearch.PlanFailureReason.emptyNetwork, nodes := 0, mismatches := 1, expected := { reason := PlanSearch.PlanFailureReason.emptyNetwork, nodes := 0, mismatches := 1 } },
  { name := "failure_row_infeasible", reason := PlanSearch.PlanFailureReason.rowInfeasible 1 2 3, nodes := 17, mismatches := 2, expected := { reason := PlanSearch.PlanFailureReason.rowInfeasible 1 2 3, nodes := 17, mismatches := 2 } },
  { name := "failure_row_budget_exhausted", reason := PlanSearch.PlanFailureReason.rowBudgetExhausted 0 4, nodes := 200000, mismatches := 3, expected := { reason := PlanSearch.PlanFailureReason.rowBudgetExhausted 0 4, nodes := 200000, mismatches := 3 } },
  { name := "failure_total_budget_exhausted", reason := PlanSearch.PlanFailureReason.totalBudgetExhausted, nodes := 2000000, mismatches := 1, expected := { reason := PlanSearch.PlanFailureReason.totalBudgetExhausted, nodes := 2000000, mismatches := 1 } },
  { name := "failure_no_hidden_candidates", reason := PlanSearch.PlanFailureReason.noHiddenCandidates, nodes := 9, mismatches := 1, expected := { reason := PlanSearch.PlanFailureReason.noHiddenCandidates, nodes := 9, mismatches := 1 } },
  { name := "failure_hidden_candidates_exhausted", reason := PlanSearch.PlanFailureReason.hiddenCandidatesExhausted 4 2, nodes := 512, mismatches := 5, expected := { reason := PlanSearch.PlanFailureReason.hiddenCandidatesExhausted 4 2, nodes := 512, mismatches := 5 } },
  { name := "failure_verification_failed", reason := PlanSearch.PlanFailureReason.verificationFailed, nodes := 33, mismatches := 0, expected := { reason := PlanSearch.PlanFailureReason.verificationFailed, nodes := 33, mismatches := 0 } }
]

theorem plan_options_agree : planOptionCases.all PlanOptionCase.agree = true := by decide

theorem plan_failure_agree : planFailureCases.all PlanFailureCase.agree = true := by decide

end PlanTypesVectors

section PlanRowSearchVectors

open TritFormal.WSP
open TritFormal.WSP.PlanVerify
open TritFormal.WSP.PlanRow
open TritFormal.WSP.PlanRowSearch

/-- `solve_row` 搜索状态机对拍用例（含精确节点数与预算分类）。 -/
structure RowSearchCase where
  name : String
  layer : PlanLayerCase
  row : Nat
  constraints : List RowConstraintCase
  maxChanges : Nat
  maxNodes : Nat
  expected : RowSolveOutcome
  deriving DecidableEq

def RowSearchCase.agree (c : RowSearchCase) : Bool :=
  let L := c.layer.toLayer
  let actual := solveRowModel L c.row (c.layer.w.getD c.row [])
    (c.layer.b.getD c.row .Unknown)
    (c.constraints.map RowConstraintCase.toConstraint)
    { maxChanges := c.maxChanges, maxNodes := c.maxNodes }
  decide (actual = c.expected) && actual.budgetOk c.maxNodes

def rowSearchCases : List RowSearchCase := [
  { name := "row_search_two_flip", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True, .True], target := .False }], maxChanges := 3, maxNodes := 200000, expected := RowSolveOutcome.solved { newW := [.False, .False], newB := .Unknown, changed := 2, nodes := 5 } },
  { name := "row_search_infeasible", layer := { rows := 1, cols := 1, w := [[.Unknown]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True], target := .True }, { input := [.True], target := .False }], maxChanges := 1, maxNodes := 10000, expected := RowSolveOutcome.infeasible 4 },
  { name := "row_search_budget_one", layer := { rows := 1, cols := 2, w := [[.True, .True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True, .True], target := .False }], maxChanges := 2, maxNodes := 1, expected := RowSolveOutcome.budgetExhausted 1 },
  { name := "row_search_iterative", layer := { rows := 1, cols := 2, w := [[.Unknown, .Unknown]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True, .True], target := .True }, { input := [.False, .False], target := .False }], maxChanges := 2, maxNodes := 100000, expected := RowSolveOutcome.solved { newW := [.True, .Unknown], newB := .Unknown, changed := 1, nodes := 3 } },
  { name := "row_search_residual", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := true }, row := 0, constraints := [{ input := [.True], target := .Unknown }, { input := [.False], target := .Unknown }], maxChanges := 2, maxNodes := 100000, expected := RowSolveOutcome.solved { newW := [.False], newB := .Unknown, changed := 1, nodes := 3 } },
  { name := "row_search_satisfied_zero_changes", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, row := 0, constraints := [{ input := [.True], target := .True }], maxChanges := 0, maxNodes := 100, expected := RowSolveOutcome.solved { newW := [.True], newB := .Unknown, changed := 0, nodes := 1 } },
  { name := "row_search_no_constraints", layer := { rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }, row := 0, constraints := [], maxChanges := 0, maxNodes := 0, expected := RowSolveOutcome.solved { newW := [.True], newB := .Unknown, changed := 0, nodes := 0 } }
]

theorem row_search_agree : rowSearchCases.all RowSearchCase.agree = true := by decide

end PlanRowSearchVectors

/-- 补丁事务与 Rust 一致：越界整批 `none`，在界整批写成功。 -/
theorem patch_agree : patchCases.all PatchCase.agree = true := by decide

/-- 撤销与 Rust 一致：应用结果、逆序撤销后的还原结果逐条相同。 -/
theorem journal_agree : journalCases.all JournalCase.agree = true := by decide

/-- 前向与 Rust 一致：逐层 `sign(Σ w·x + b)`，长度不对即 `none`。 -/
theorem net_agree : netCases.all NetCase.agree = true := by decide

/-- 模型与 Rust 向量逐条一致：`decide` 穷举这些有限用例。 -/
theorem vectors_agree : cases.all Case.agree = true := by decide

/-- `signOf` 的整数读数与 Rust `sign_of` 一致。 -/
theorem sign_agree :
    signCases.all (fun (n, r) => WTrit.toInt (WTrit.signOf n) == r) = true := by
  decide

end WspVectors
