use crate::model::lean_trits;
use trit_wspace::{Layer, Net, Trit};

/// 一层 `(权重, 偏置, scale 位模式)` 快照。
fn layer_snap(l: &Layer) -> (Vec<Trit>, Vec<Trit>, Vec<u32>) {
    let b: Vec<Trit> = (0..l.rows())
        .map(|r| l.bias_trit(r).expect("row in range"))
        .collect();
    let s: Vec<u32> = l.scales().iter().map(|scale| scale.to_bits()).collect();
    (l.trits().to_vec(), b, s)
}

/// 整网快照：逐层 `(权重, 偏置, scale 位模式)`。
pub type NetSnap = Vec<(Vec<Trit>, Vec<Trit>, Vec<u32>)>;

/// 整网快照。
pub fn snap(net: &Net) -> NetSnap {
    net.layers().iter().map(layer_snap).collect()
}

/// 快照 → Lean 列表字面量。
fn list(ss: &[(Vec<Trit>, Vec<Trit>, Vec<u32>)]) -> String {
    let rows: Vec<String> = ss
        .iter()
        .map(|(w, b, s)| {
            let bits: Vec<String> = s.iter().map(|bits| format!("{bits}")).collect();
            format!(
                "({}, {}, [{}])",
                lean_trits(w),
                lean_trits(b),
                bits.join(", ")
            )
        })
        .collect();
    format!("[{}]", rows.join(", "))
}

/// `Option<快照>` → `some [...]` / `none`。
pub fn option(v: &Option<NetSnap>) -> String {
    match v {
        Some(ss) => format!("some {}", list(ss)),
        None => "none".to_string(),
    }
}
