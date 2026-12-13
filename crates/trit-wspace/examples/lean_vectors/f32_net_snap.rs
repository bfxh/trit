//! 完整层整网快照：逐层 `(权重, 偏置, scale 位模式, bias_f32 位模式)`。
use crate::model::lean_trits;
use trit_wspace::{Net, Trit};

pub type Snap = Vec<(Vec<Trit>, Vec<Trit>, Vec<u32>, Vec<u32>)>;

pub fn snap(net: &Net) -> Snap {
    net.layers()
        .iter()
        .map(|layer| {
            let bias = (0..layer.rows())
                .map(|row| layer.bias_trit(row).expect("row in range"))
                .collect();
            (
                layer.trits().to_vec(),
                bias,
                bits(layer.scales()),
                bits(layer.bias_f32()),
            )
        })
        .collect()
}

fn bits(values: &[f32]) -> Vec<u32> {
    values.iter().map(|value| value.to_bits()).collect()
}

pub(super) fn bits_body(values: &[u32]) -> String {
    values
        .iter()
        .map(|value| format!("{value}"))
        .collect::<Vec<_>>()
        .join(", ")
}

fn snap_lit(snaps: &Snap) -> String {
    let rows: Vec<String> = snaps
        .iter()
        .map(|(w, b, s, f)| {
            format!(
                "({}, {}, [{}], [{}])",
                lean_trits(w),
                lean_trits(b),
                bits_body(s),
                bits_body(f)
            )
        })
        .collect();
    format!("[{}]", rows.join(", "))
}

pub fn option(value: &Option<Snap>) -> String {
    match value {
        Some(snaps) => format!("some {}", snap_lit(snaps)),
        None => "none".to_string(),
    }
}
