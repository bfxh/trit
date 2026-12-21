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
import TritFormal.WSPWeightProgram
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
