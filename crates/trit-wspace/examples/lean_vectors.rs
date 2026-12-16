//! 生成 `WspVectors.lean`：把 Rust 侧 `trit-wspace` 的真实编辑结果变成 Lean 能 `decide` 的向量；生成器按段拆在 `examples/lean_vectors/` 里，避免单文件越过模块预算。
#[path = "lean_vectors/choices.rs"]
mod choices;
#[path = "lean_vectors/extras.rs"]
mod extras;
#[path = "lean_vectors/f32_journal.rs"]
mod f32_journal;
#[path = "lean_vectors/journal.rs"]
mod journal;
#[path = "lean_vectors/journal_cases.rs"]
mod journal_cases;
#[path = "lean_vectors/journal_scale_cases.rs"]
mod journal_scale_cases;
#[path = "lean_vectors/model.rs"]
mod model;
#[path = "lean_vectors/net.rs"]
mod net;
#[path = "lean_vectors/patch.rs"]
mod patch;
#[path = "lean_vectors/patch_cases.rs"]
mod patch_cases;
#[path = "lean_vectors/scaffold.rs"]
mod scaffold;
#[path = "lean_vectors/single.rs"]
mod single;
fn main() {
    let ((wide, narrow), (net_l1, net_l2)) = (single::fixtures(), net::fixtures());
    let sign_rows = single::sign_rows(&[-9, -1, 0, 1, 4, 127, -128]);
    let journal_cases = journal_cases::cases(&wide, &narrow)
        .into_iter()
        .chain(journal_scale_cases::cases(&wide))
        .collect::<Vec<_>>();
    let mut out = scaffold::head();
    out.push_str(&single::render(&single::cases(&wide, &narrow), &sign_rows));
    out.push_str(&patch::render(&patch_cases::cases(&wide, &narrow)));
    out.push_str(&f32_journal::render_all(&journal_cases, &net_l1, &net_l2));
    out.push_str(&net::render(&net::cases(&net_l1, &net_l2)));
    out.push_str(&scaffold::tail());
    print!("{out}");
}
