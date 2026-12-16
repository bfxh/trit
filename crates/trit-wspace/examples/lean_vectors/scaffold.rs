//! `WspVectors.lean` 的骨架：文件头（生成标记 + import）与文件尾（各段对齐定理）。
#[path = "plan.rs"]
mod plan;
/// 生成文件头。
pub fn head() -> String {
    String::from(
        "/-\n自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`\n\
         来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply` / `Journal::undo` / `plan::verify_plan`）\n-/\n\
         import TritFormal.WspCore\nimport TritFormal.WspPatch\nimport TritFormal.WspJournal\nimport TritFormal.WspNetJournal\nimport TritFormal.WspNet\nimport TritFormal.WSPPlanVerify\nimport TritFormal.WSPPlanGauge\nimport TritFormal.WSPPlanRow\nimport TritFormal.WSPPlanLift\nimport TritFormal.WSPPlanSearch\nimport TritFormal.WSPPlanCandidates\n\nnamespace WspVectors\n\nopen WTrit\n\n",
    )
}
/// 生成文件尾：每段一条 `decide` 定理。
pub fn tail() -> String {
    plan::render()
        + "\n/-- 补丁事务与 Rust 一致：越界整批 `none`，在界整批写成功。 -/\n\
     theorem patch_agree : patchCases.all PatchCase.agree = true := by decide\n\n\
     /-- 撤销与 Rust 一致：应用结果、逆序撤销后的还原结果逐条相同。 -/\n\
     theorem journal_agree : journalCases.all JournalCase.agree = true := by decide\n\n\
     /-- 前向与 Rust 一致：逐层 `sign(Σ w·x + b)`，长度不对即 `none`。 -/\n\
     theorem net_agree : netCases.all NetCase.agree = true := by decide\n\n\
     /-- 模型与 Rust 向量逐条一致：`decide` 穷举这些有限用例。 -/\n\
     theorem vectors_agree : cases.all Case.agree = true := by decide\n\n\
     /-- `signOf` 的整数读数与 Rust `sign_of` 一致。 -/\n\
     theorem sign_agree :\n    \
     signCases.all (fun (n, r) => WTrit.toInt (WTrit.signOf n) == r) = true := by\n  decide\n\n\
     end WspVectors"
}
