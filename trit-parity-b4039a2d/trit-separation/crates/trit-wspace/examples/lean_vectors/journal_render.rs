//! `JournalCase` 的 Lean 结构与比对定义（与 Rust 侧数据分离，方便压行数）。
/// 渲染 `JournalCase` 结构与用例表。
pub fn render(cases: &[String]) -> String {
    let mut out = String::from(
        "\n/-- 一次补丁的 Rust 实跑：应用后的权重/偏置/scale 与 `Journal::undo` 之后的快照。\n\
         被拒时全部 `none`（整批校验失败，没有日志可撤）。 -/\n\
         structure JournalCase where\n  /-- 用例名。 -/\n  name : String\n  /-- 行数。 -/\n  rows : Nat\n  /-- 列数。 -/\n  cols : Nat\n  /-- 权重，行主序。 -/\n  w : List WTrit\n  /-- 偏置。 -/\n  b : List WTrit\n  /-- scale 的 f32 位模式。 -/\n  scales : List UInt32\n  /-- 补丁内容，按应用顺序。 -/\n  edits : List WEdit\n  /-- Rust 侧应用后的整层权重。 -/\n  afterW : Option (List WTrit)\n  /-- Rust 侧应用后的整层偏置。 -/\n  afterB : Option (List WTrit)\n  /-- Rust 侧应用后的整层 scale。 -/\n  afterS : Option (List UInt32)\n  /-- Rust 侧撤销后的整层权重（应等于原 `w`）。 -/\n  revertW : Option (List WTrit)\n  /-- Rust 侧撤销后的整层偏置（应等于原 `b`）。 -/\n  revertB : Option (List WTrit)\n  /-- Rust 侧撤销后的整层 scale（应等于原 `scales`）。 -/\n  revertS : Option (List UInt32)\n  deriving DecidableEq, Repr\n\n\
         /-- Lean 重算日志并逆序撤销，与 Rust 实跑逐条比：应用结果、撤销结果都要一致。 -/\n\
         def JournalCase.agree (c : JournalCase) : Bool :=\n  \
         let L : WLayer := { rows := c.rows, cols := c.cols, w := c.w, b := c.b, scales := c.scales }\n  \
         match applyAllWJ L c.edits with\n  \
         | none =>\n      \
         c.afterW == none && c.afterB == none && c.afterS == none &&\n        \
         c.revertW == none && c.revertB == none && c.revertS == none\n  \
         | some p =>\n      \
         c.afterW == some p.1.w && c.afterB == some p.1.b && c.afterS == some p.1.scales &&\n        \
         c.revertW == some L.w && c.revertB == some L.b && c.revertS == some L.scales &&\n        \
         (applyAllW p.1 p.2.reverse).map (fun L0 => (L0.w, L0.b, L0.scales)) ==\n          \
         some (L.w, L.b, L.scales)\n\n\
         /-- Rust 侧跑出来的撤销用例。 -/\ndef journalCases : List JournalCase := [\n",
    );
    out.push_str(&format!("{}\n]\n", cases.join(",\n")));
    out
}
