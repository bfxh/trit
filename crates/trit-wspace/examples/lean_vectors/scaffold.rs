#[rustfmt::skip] #[path = "extras.rs"] mod extras;
#[rustfmt::skip] #[path = "geom.rs"] mod geom;
#[rustfmt::skip] #[path = "index_read.rs"] mod index_read;
#[rustfmt::skip] #[path = "plan.rs"] mod plan;
#[rustfmt::skip] #[path = "program.rs"] mod program;
#[rustfmt::skip] #[path = "scan.rs"] mod scan;
#[rustfmt::skip] #[path = "weight_program.rs"] mod weight_program;
#[rustfmt::skip]
pub fn head() -> String { "/-\n自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`\n来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply` / `Journal::undo` / `plan::verify_plan`）\n-/\nimport TritFormal.WspCore\nimport TritFormal.WspPatch\nimport TritFormal.WspJournal\nimport TritFormal.WspNetJournal\nimport TritFormal.WspNet\nimport TritFormal.WSPPlanVerify\nimport TritFormal.WSPPlanGauge\nimport TritFormal.WSPPlanRow\nimport TritFormal.WSPPlanLift\nimport TritFormal.WSPPlanSearch\nimport TritFormal.WSPPlanCandidates\nimport TritFormal.WSPPlanRowSearch\nimport TritFormal.WSPPlanTypes\nimport TritFormal.WSPWeightProgram\nimport TritFormal.WSPProgram\nimport TritFormal.WSP2Geom\nimport TritFormal.WSP2Scan\nimport TritFormal.WSP2IndexRead\n\nnamespace WspVectors\n\nopen WTrit\n\n".to_string() }
#[rustfmt::skip]
pub fn tail() -> String { plan::render() + &geom::render() + &scan::render() + &index_read::render() + &program::render() + &extras::render() + &weight_program::render() + "\n/-- 补丁事务与 Rust 一致：越界整批 `none`，在界整批写成功。 -/\ntheorem patch_agree : patchCases.all PatchCase.agree = true := by decide\n\n/-- 撤销与 Rust 一致：应用结果、逆序撤销后的还原结果逐条相同。 -/\ntheorem journal_agree : journalCases.all JournalCase.agree = true := by decide\n\n/-- 前向与 Rust 一致：逐层 `sign(Σ w·x + b)`，长度不对即 `none`。 -/\ntheorem net_agree : netCases.all NetCase.agree = true := by decide\n\n/-- 模型与 Rust 向量逐条一致：`decide` 穷举这些有限用例。 -/\ntheorem vectors_agree : cases.all Case.agree = true := by decide\n\n/-- `signOf` 的整数读数与 Rust `sign_of` 一致。 -/\ntheorem sign_agree :\n    signCases.all (fun (n, r) => WTrit.toInt (WTrit.signOf n) == r) = true := by\n  decide\n\nend WspVectors" }
