//! `direct.c` 的固定片段：运算符表与代数名。

use trit_core::Algebra;
mod slot;
mod table;
pub(super) use slot::var;
pub(super) use table::push_table;
pub(super) fn neg(inner: String) -> String {
    inner
        .strip_prefix('-')
        .map_or_else(|| format!("-{inner}"), |rest| rest.to_string())
}
pub(super) fn alg_tag(alg: Algebra) -> &'static str {
    match alg {
        Algebra::Kleene => "K3",
        Algebra::Lukasiewicz => "L3",
        Algebra::Bochvar => "B3",
    }
}
