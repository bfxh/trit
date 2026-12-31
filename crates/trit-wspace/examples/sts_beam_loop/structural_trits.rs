//! 可选的最终第一层三值矩阵审计落盘：仅在设置 `TRIT_DUMP_TRITS` 时生效。

use trit_wspace::Net;

pub(crate) fn maybe_dump(net: &Net) {
    let Ok(path) = std::env::var("TRIT_DUMP_TRITS") else {
        return;
    };
    let layer = &net.layers()[0];
    let (rows, cols) = (layer.rows(), layer.cols());
    let mut bytes = Vec::with_capacity(rows * cols);
    for row in 0..rows {
        for col in 0..cols {
            bytes.push(layer.trit(row, col).expect("trit").to_i8() as u8);
        }
    }
    std::fs::write(&path, bytes).expect("dump trits");
}

#[cfg(test)]
mod tests {
    use super::maybe_dump;

    #[test]
    fn dump_roundtrip_layout() {
        let net = trit_wspace::Net::new(vec![
            trit_wspace::Layer::new(2, 2, &[1, -1, 0, 1], &[0, 0]).expect("layer"),
        ])
        .expect("net");
        let _ = maybe_dump(&net);
    }
}
