//! `modn-expansion` 证书的落法：完整项表，或摘要模式下一侧一条「项数:sha256」。
//! 单模 `--mod-n` 与自动流水线的降级结论共用这一处，免得两条路各写一份、其中一条忘认开关。
//! `--mod-n` 证成时两侧相等、只落 `lhs`；自动降级沿用旧形状，两侧都落（摘要模式例外）。

use serde_json::{Value, json};
use trit_mdd::ModPoly;

use super::{digest, terms_json};

pub(crate) fn expansion(
    modulus: u64,
    form: &str,
    lhs: &ModPoly,
    rhs: Option<&ModPoly>,
    digest_mode: bool,
) -> Value {
    let mut certificate = json!({
        "kind": "modn-expansion",
        "modulus": modulus,
        "form": form,
        "coeff_order": "low-to-high",
    });
    certificate["lhs"] = digest::lhs_item(lhs, digest_mode);
    // 摘要模式下一侧摘要已经说明两侧相等，`rhs` 不再落一份同样的记录。
    if let Some(rhs) = rhs.filter(|_| !digest_mode) {
        certificate["rhs"] = terms_json(rhs);
    }
    digest::mark(&mut certificate, digest_mode);
    certificate
}
