//! 隐藏单元有符号置换的 gauge 对齐（含残差层耦合）。
//!
//! 约定：`SignedPerm` 表示 `y[i] = ± x[perm[i]]`。对每一层 `l`，`layers[l]`
//! 是作用在该层**输出**坐标系上的有符号置换 `Q_l`；输入列坐标由上一层输出
//! `Q_{l-1}` 决定（第 0 层输入固定为恒等）。
//!
//! 普通隐藏层的 `Q_l` 自由；残差层的跳连把输入与输出绑在同一坐标系，
//! 因而强制 `Q_l = Q_{l-1}`；输出层的 `Q` 必须是恒等（行为标签不能置换或取反）。
//! 对齐失败返回 `None`，不修改输入网络。

use crate::error::{Error, Result};
use crate::net::{Layer, Net};
use crate::trit::Trit;

/// 一个带符号置换：目标坐标 `i` 取源坐标 `perm[i]`，`flip[i]` 为真时取反。
#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct SignedPerm {
    perm: Vec<usize>,
    flip: Vec<bool>,
}

impl SignedPerm {
    /// 恒等置换。
    #[must_use]
    pub fn identity(len: usize) -> Self {
        Self {
            perm: (0..len).collect(),
            flip: vec![false; len],
        }
    }

    /// 构造并校验：`perm` 必须是 `0..perm.len()` 的排列，`flip` 与之等长。
    pub fn new(perm: Vec<usize>, flip: Vec<bool>) -> Result<Self> {
        if perm.len() != flip.len() {
            return Err(Error::Wire(format!(
                "signed permutation: perm 长 {} 而 flip 长 {}",
                perm.len(),
                flip.len()
            )));
        }
        let mut seen = vec![false; perm.len()];
        for &slot in &perm {
            if slot >= perm.len() || seen[slot] {
                return Err(Error::Wire(format!(
                    "signed permutation: {:?} 不是 0..{} 的排列",
                    perm,
                    perm.len()
                )));
            }
            seen[slot] = true;
        }
        Ok(Self { perm, flip })
    }

    /// 目标坐标数。
    #[must_use]
    pub fn len(&self) -> usize {
        self.perm.len()
    }

    /// 是否为空置换。
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.perm.is_empty()
    }

    /// 目标坐标 `i` 对应的源坐标。
    #[must_use]
    pub fn perm(&self) -> &[usize] {
        &self.perm
    }

    /// 目标坐标 `i` 是否取反。
    #[must_use]
    pub fn flip(&self) -> &[bool] {
        &self.flip
    }

    /// 是否恒等。
    #[must_use]
    pub fn is_identity(&self) -> bool {
        self.perm.iter().enumerate().all(|(i, &p)| i == p) && self.flip.iter().all(|&f| !f)
    }

    /// 把置换作用到向量：`out[i] = ± input[perm[i]]`。
    pub fn apply_trits(&self, input: &[Trit]) -> Result<Vec<Trit>> {
        if input.len() != self.perm.len() {
            return Err(Error::Shape {
                what: "signed permutation input",
                expected: self.perm.len(),
                got: input.len(),
            });
        }
        Ok(self
            .perm
            .iter()
            .zip(&self.flip)
            .map(|(&src, &flip)| {
                let value = input[src];
                if flip { value.neg() } else { value }
            })
            .collect())
    }

    /// 逆置换。
    #[must_use]
    pub fn inverse(&self) -> Self {
        let len = self.perm.len();
        let mut perm = vec![0usize; len];
        let mut flip = vec![false; len];
        for (target, (&src, &neg)) in self.perm.iter().zip(&self.flip).enumerate() {
            perm[src] = target;
            flip[src] = neg;
        }
        Self { perm, flip }
    }
}

/// 两个同架构网络之间的一族有符号置换 `Q_l`（每层输出坐标）。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct GaugeAlignment {
    layers: Vec<SignedPerm>,
}

impl GaugeAlignment {
    /// 每层的输出置换；`layers.len() == net.depth()`。
    #[must_use]
    pub fn layers(&self) -> &[SignedPerm] {
        &self.layers
    }

    /// 把对齐规则作用到网络：逐层做行列的带符号置换与偏置 / `bias_f32` 同步。
    pub fn apply(&self, net: &Net) -> Result<Net> {
        if self.layers.len() != net.depth() {
            return Err(Error::Wire(format!(
                "gauge alignment 有 {} 层，网络有 {} 层",
                self.layers.len(),
                net.depth()
            )));
        }
        let mut out = Vec::with_capacity(net.depth());
        let mut prev = SignedPerm::identity(net.input_dim());
        for (index, layer) in net.layers().iter().enumerate() {
            let q_out = &self.layers[index];
            out.push(transform_layer(layer, &prev, q_out)?);
            prev = q_out.clone();
        }
        Net::new(out)
    }

    /// 校验这条对齐确实把 `from` 逐字段变成 `to`。
    pub fn verify(&self, from: &Net, to: &Net) -> Result<bool> {
        Ok(self.apply(from)? == *to)
    }
}

/// 在两个同架构网络之间寻找 gauge 对齐；不等价时返回 `None`。
///
/// 残差层强制 `Q_l = Q_{l-1}`，输出层强制 `Q = 恒等`。任何一层对不上就整体失败。
pub fn align_gauge(from: &Net, to: &Net) -> Result<Option<GaugeAlignment>> {
    if from.arch() != to.arch() {
        return Err(Error::ArchMismatch);
    }
    if from.depth() != to.depth() {
        return Ok(None);
    }
    let depth = from.depth();
    let mut layers = Vec::with_capacity(depth);
    let mut prev = SignedPerm::identity(from.input_dim());
    for index in 0..depth {
        let src = from.layer(index).expect("层号来自 depth");
        let dst = to.layer(index).expect("层号来自 depth");
        if src.is_residual() != dst.is_residual() {
            return Ok(None);
        }
        if src.rows() != dst.rows() || src.cols() != dst.cols() {
            return Ok(None);
        }
        if src.is_residual() && src.rows() != src.cols() {
            return Ok(None);
        }
        let is_last = index + 1 == depth;
        if is_last {
            let q_out = SignedPerm::identity(src.rows());
            if src.is_residual() && !prev.is_identity() {
                return Ok(None);
            }
            let transformed = transform_layer(src, &prev, &q_out)?;
            if transformed != *dst {
                return Ok(None);
            }
            layers.push(q_out);
            prev = SignedPerm::identity(src.rows());
        } else if src.is_residual() {
            let q_out = prev.clone();
            if q_out.len() != src.rows() {
                return Ok(None);
            }
            let transformed = transform_layer(src, &prev, &q_out)?;
            if transformed != *dst {
                return Ok(None);
            }
            layers.push(q_out.clone());
            prev = q_out;
        } else {
            let Some(q_out) = match_rows(src, dst, &prev)? else {
                return Ok(None);
            };
            layers.push(q_out.clone());
            prev = q_out;
        }
    }
    Ok(Some(GaugeAlignment { layers }))
}

/// 把源层按输入变换 `q_prev`、输出变换 `q_out` 重写。
fn transform_layer(src: &Layer, q_prev: &SignedPerm, q_out: &SignedPerm) -> Result<Layer> {
    let rows = src.rows();
    let cols = src.cols();
    if q_out.len() != rows {
        return Err(Error::Shape {
            what: "gauge output permutation",
            expected: rows,
            got: q_out.len(),
        });
    }
    if q_prev.len() != cols {
        return Err(Error::Shape {
            what: "gauge input permutation",
            expected: cols,
            got: q_prev.len(),
        });
    }
    let mut trits = Vec::with_capacity(rows * cols);
    let mut bias = Vec::with_capacity(rows);
    let mut scales = Vec::with_capacity(rows);
    let has_mag = !src.bias_f32().is_empty();
    let mut mags = Vec::with_capacity(rows);
    for target_row in 0..rows {
        let src_row = q_out.perm()[target_row];
        let row_flip = q_out.flip()[target_row];
        for target_col in 0..cols {
            let src_col = q_prev.perm()[target_col];
            let value = src.trit(src_row, src_col).ok_or(Error::OutOfBounds {
                layer: 0,
                row: src_row,
                col: src_col,
            })?;
            let neg = row_flip ^ q_prev.flip()[target_col];
            trits.push(if neg { value.neg() } else { value }.to_i8());
        }
        let old_bias = src.bias_trit(src_row).ok_or(Error::OutOfBounds {
            layer: 0,
            row: src_row,
            col: 0,
        })?;
        bias.push(if row_flip { old_bias.neg() } else { old_bias }.to_i8());
        scales.push(src.scale(src_row).ok_or(Error::OutOfBounds {
            layer: 0,
            row: src_row,
            col: 0,
        })?);
        if has_mag {
            let old = src
                .bias_f32()
                .get(src_row)
                .copied()
                .ok_or(Error::OutOfBounds {
                    layer: 0,
                    row: src_row,
                    col: 0,
                })?;
            mags.push(if row_flip { -old } else { old });
        }
    }
    let mut out = Layer::with_scales(rows, cols, &trits, &bias, scales)?;
    if has_mag {
        out = out.with_bias_f32(mags)?;
    }
    if src.is_residual() {
        out = out.residual();
    }
    Ok(out)
}

/// 普通隐藏层：按 `q_prev` 变换输入列后，把源行与目标行做带符号匹配。
fn match_rows(src: &Layer, dst: &Layer, q_prev: &SignedPerm) -> Result<Option<SignedPerm>> {
    let rows = src.rows();
    if dst.rows() != rows || dst.cols() != src.cols() {
        return Ok(None);
    }
    let mut used = vec![false; rows];
    let mut perm = vec![0usize; rows];
    let mut flip = vec![false; rows];
    for target in 0..rows {
        let mut hit = None;
        for (source, &is_used) in used.iter().enumerate() {
            if is_used {
                continue;
            }
            if row_matches(src, source, false, dst, target, q_prev)? {
                hit = Some((source, false));
                break;
            }
            if row_matches(src, source, true, dst, target, q_prev)? {
                hit = Some((source, true));
                break;
            }
        }
        let Some((source, neg)) = hit else {
            return Ok(None);
        };
        used[source] = true;
        perm[target] = source;
        flip[target] = neg;
    }
    Ok(Some(SignedPerm::new(perm, flip)?))
}

fn row_matches(
    src: &Layer,
    src_row: usize,
    row_flip: bool,
    dst: &Layer,
    dst_row: usize,
    q_prev: &SignedPerm,
) -> Result<bool> {
    for (target_col, (&src_col, &col_flip)) in q_prev.perm().iter().zip(q_prev.flip()).enumerate() {
        let a = src.trit(src_row, src_col).ok_or(Error::OutOfBounds {
            layer: 0,
            row: src_row,
            col: src_col,
        })?;
        let b = dst.trit(dst_row, target_col).ok_or(Error::OutOfBounds {
            layer: 0,
            row: dst_row,
            col: target_col,
        })?;
        let a = if row_flip ^ col_flip { a.neg() } else { a };
        if a != b {
            return Ok(false);
        }
    }
    let bias_a = src.bias_trit(src_row).ok_or(Error::OutOfBounds {
        layer: 0,
        row: src_row,
        col: 0,
    })?;
    let bias_b = dst.bias_trit(dst_row).ok_or(Error::OutOfBounds {
        layer: 0,
        row: dst_row,
        col: 0,
    })?;
    let bias_a = if row_flip { bias_a.neg() } else { bias_a };
    if bias_a != bias_b {
        return Ok(false);
    }
    if src.scale(src_row).map(f32::to_bits) != dst.scale(dst_row).map(f32::to_bits) {
        return Ok(false);
    }
    let mag_a = src.bias_f32().get(src_row).copied();
    let mag_b = dst.bias_f32().get(dst_row).copied();
    match (mag_a, mag_b) {
        (Some(a), Some(b)) => {
            let a = if row_flip { -a } else { a };
            Ok(a.to_bits() == b.to_bits())
        }
        (None, None) => Ok(true),
        _ => Ok(false),
    }
}
