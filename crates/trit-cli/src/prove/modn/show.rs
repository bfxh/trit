//! 判定结果的文字形态：项少就整串列出来，项多只报规模。

mod json;

use trit_mdd::ModPoly;

pub(crate) use json::terms_json;

pub(crate) fn describe(poly: &ModPoly) -> String {
    let (d, n) = (poly.total_degree().unwrap_or(0), poly.term_count());
    if n > 8 {
        return format!("共 {n} 项，总次数 {d}");
    }
    format!("{poly}（{n} 项，总次数 {d}）")
}
