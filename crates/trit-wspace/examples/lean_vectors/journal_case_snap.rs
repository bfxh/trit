use super::Snap;
use trit_wspace::{Layer, Net, Trit};

/// 单层网络的第 0 层。
fn layer(net: &Net) -> &Layer {
    net.layer(0).expect("单层网络")
}

/// 整层 `(权重, 偏置, scale 位模式)` 快照。
pub fn snap(net: &Net) -> Snap {
    let l = layer(net);
    let b = (0..l.rows()).map(|r| l.bias_trit(r).expect("row in range"));
    let s = l.scales().iter().map(|scale| scale.to_bits());
    (l.trits().to_vec(), b.collect(), s.collect())
}

/// `Option<Vec<Trit>>` → `some [...]` / `none`。
pub fn option(v: Option<&Vec<Trit>>) -> String {
    match v {
        Some(ts) => format!("some {}", list(ts)),
        None => "none".to_string(),
    }
}

/// `Option<Vec<u32>>` → `some [...]` / `none`。
pub fn option_bits(v: Option<&Vec<u32>>) -> String {
    match v {
        Some(bits) => {
            let body: Vec<String> = bits.iter().map(|bits| format!("{bits}")).collect();
            format!("some [{}]", body.join(", "))
        }
        None => "none".to_string(),
    }
}

/// 三值列表 → Lean 字面量。
fn list(ts: &[Trit]) -> String {
    let body: Vec<&str> = ts.iter().map(|&t| crate::model::lean_trit(t)).collect();
    format!("[{}]", body.join(", "))
}
