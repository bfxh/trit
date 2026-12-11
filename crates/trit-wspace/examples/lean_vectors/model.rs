//! 生成器的公共部分：三值 → Lean 字面量、层夹具。

use trit_wspace::{Layer, Net, Trit};

/// 一个三值 → Lean 构造子（`.neg` / `.zero` / `.pos`）。
pub fn lean_trit(t: Trit) -> &'static str {
    match t {
        Trit::Neg => ".neg",
        Trit::Zero => ".zero",
        Trit::Pos => ".pos",
    }
}

/// 一串三值 → Lean 列表字面量。
pub fn lean_trits(ts: &[Trit]) -> String {
    let body: Vec<&str> = ts.iter().map(|&t| lean_trit(t)).collect();
    format!("[{}]", body.join(", "))
}

/// `Option<Vec<Trit>>` → `some [...]` / `none`。
pub fn option_trits(value: &Option<Vec<Trit>>) -> String {
    match value {
        Some(ts) => format!("some {}", lean_trits(ts)),
        None => "none".to_string(),
    }
}

/// 三值 → `i8`（喂给 `Layer::new`）。
pub fn i8s(ts: &[Trit]) -> Vec<i8> {
    ts.iter().map(|&t| t.to_i8()).collect()
}

/// 一层的固定形状与内容：`(rows, cols, w, b)`。
pub struct LayerSpec {
    pub rows: usize,
    pub cols: usize,
    pub w: Vec<i8>,
    pub b: Vec<i8>,
}

impl LayerSpec {
    /// 单层网络（`SetTrit` / `SetBias` 用例的夹具）。
    pub fn net(&self) -> Net {
        Net::new(vec![self.layer()]).expect("夹具网络必须合法")
    }

    /// 一层。
    pub fn layer(&self) -> Layer {
        Layer::new(self.rows, self.cols, &self.w, &self.b).expect("夹具层必须合法")
    }

    /// Lean 记录字面量：`{ rows := …, cols := …, w := …, b := … }`。
    pub fn record(&self) -> String {
        format!("{{ {}, {} }}", self.shape(), self.body())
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
