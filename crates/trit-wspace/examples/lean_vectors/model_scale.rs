use super::{LayerSpec, lean_trits};
use trit_wspace::Trit;

impl LayerSpec {
    /// 夹具 scale：逐行 `1.0, 2.0, …`，保证正、有限且可区分。
    pub fn scales(&self) -> Vec<f32> {
        (0..self.rows).map(|row| 1.0 + row as f32).collect()
    }

    /// scale 的 f32 位模式（Lean 侧用 `UInt32` 逐位比较）。
    pub fn scale_bits(&self) -> Vec<u32> {
        self.scales().iter().map(|scale| scale.to_bits()).collect()
    }

    /// Lean 的 scale 列表字面量。
    pub fn scales_lit(&self) -> String {
        let bits: Vec<String> = self
            .scale_bits()
            .iter()
            .map(|bits| format!("{bits}"))
            .collect();
        format!("[{}]", bits.join(", "))
    }

    /// Lean 记录字面量：`{ rows := …, cols := …, w := …, b := …, scales := … }`。
    pub fn record(&self) -> String {
        format!(
            "{{ {}, {}, scales := {} }}",
            self.shape(),
            self.body(),
            self.scales_lit()
        )
    }

    /// 形状字段。
    pub fn shape(&self) -> String {
        format!("rows := {}, cols := {}", self.rows, self.cols)
    }

    /// 权重/偏置字段。
    pub fn body(&self) -> String {
        let w: Vec<Trit> = self.w.iter().map(|&v| Trit::from_i8(v).unwrap()).collect();
        let b: Vec<Trit> = self.b.iter().map(|&v| Trit::from_i8(v).unwrap()).collect();
        format!("w := {}, b := {}", lean_trits(&w), lean_trits(&b))
    }
}
