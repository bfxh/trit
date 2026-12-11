//! 生成 `lean/TritFormal/WspVectors.lean`：把 Rust 侧 `trit-wspace` 的真实编辑结果
//! 变成 Lean 能 `decide` 的向量。
//!
//! 用法：`cargo run --quiet --locked -p trit-wspace --example lean_vectors`
//! （`scripts/wsp_lean_align.py` 调用；`--write` 时把输出写回 Lean 文件）。
//!
//! 三段：
//! - 单编辑（`Case`）：一条 `SetTrit` + 一条 `SetBias`，Lean 用
//!   `WspCore.WLayer.setTrit` 重算；
//! - 补丁（`PatchCase`）：多条 `SetTrit`，Rust `Patch::apply` 先整批校验再逐条写，
//!   任何一条越界整批报错；Lean 用 `WspPatch.applyAll` 重算；
//! - 前向（`NetCase`）：两层网络真跑 `Net::new` / `Net::forward`，Lean 用
//!   `WspNet.WNet.forward` 重算（含输入长度不对即 `none`）。
//!
//! 生成器按段拆在 `examples/lean_vectors/` 里，避免单文件越过模块预算。

#[path = "lean_vectors/model.rs"]
mod model;
#[path = "lean_vectors/net.rs"]
mod net;
#[path = "lean_vectors/patch.rs"]
mod patch;
#[path = "lean_vectors/patch_cases.rs"]
mod patch_cases;
#[path = "lean_vectors/single.rs"]
mod single;

fn main() {
    let (wide, narrow) = single::fixtures();
    let (net_l1, net_l2) = net::fixtures();
    let single_cases = single::cases(&wide, &narrow);
    let sign_rows = single::sign_rows(&[-9, -1, 0, 1, 4, 127, -128]);
    let patch_cases = patch_cases::cases(&wide, &narrow);
    let net_cases = net::cases(&net_l1, &net_l2);
    let mut out = String::from(
        "/-\n自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`\n\
         来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply`）\n-/\n\
         import TritFormal.WspCore\nimport TritFormal.WspPatch\nimport TritFormal.WspNet\n\nnamespace WspVectors\n\nopen WTrit\n\n",
    );
    out.push_str(&single::render(&single_cases, &sign_rows));
    out.push_str(&patch::render(&patch_cases));
    out.push_str(&net::render(&net_cases));
    out.push_str(
        "\n/-- 补丁事务与 Rust 一致：越界整批 `none`，在界整批写成功。 -/\n\
         theorem patch_agree : patchCases.all PatchCase.agree = true := by decide\n\n\
         /-- 前向与 Rust 一致：逐层 `sign(Σ w·x + b)`，长度不对即 `none`。 -/\n\
         theorem net_agree : netCases.all NetCase.agree = true := by decide\n\n\
         /-- 模型与 Rust 向量逐条一致：`decide` 穷举这些有限用例。 -/\n\
         theorem vectors_agree : cases.all Case.agree = true := by decide\n\n\
         /-- `signOf` 的整数读数与 Rust `sign_of` 一致。 -/\n\
         theorem sign_agree :\n    \
         signCases.all (fun (n, r) => WTrit.toInt (WTrit.signOf n) == r) = true := by\n  decide\n\n\
         end WspVectors",
    );
    print!("{out}");
}
