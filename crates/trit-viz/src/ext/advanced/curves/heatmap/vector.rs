use super::Heatmap;
use super::contour::ContourLayer;
pub(super) use super::layers_render::{collect_layer_segments, draw_layers};
use crate::Color;
use crate::ext::DataError;

/// 叠加在 [`Heatmap`] 上的二维向量场图层。
///
/// 向量分量按热力图的 `rows × cols` 网格行主序排列，与热力图数据一一对应；
/// 坐标为数据坐标（受 [`Heatmap::with_extent`] 控制）。分量或采样缺测（NaN/Inf）
/// 时跳过对应箭头或终止流线。
#[derive(Debug, Clone, PartialEq)]
pub enum HeatmapLayer {
    /// 按规则网格抽样的矢量箭头层。
    Quiver(QuiverLayer),
    /// 从种子点积分得到的流线层。
    Streamlines(StreamlineLayer),
    /// 在热力图网格上提取的等值线层。
    Contours(ContourLayer),
}

impl From<QuiverLayer> for HeatmapLayer {
    fn from(layer: QuiverLayer) -> Self {
        Self::Quiver(layer)
    }
}

impl From<StreamlineLayer> for HeatmapLayer {
    fn from(layer: StreamlineLayer) -> Self {
        Self::Streamlines(layer)
    }
}

impl From<ContourLayer> for HeatmapLayer {
    fn from(layer: ContourLayer) -> Self {
        Self::Contours(layer)
    }
}

/// 热力图上的 quiver 箭头图层。
///
/// 每个网格单元的向量从单元中心 `(x + scale * u, y + scale * v)` 画出，`scale`
/// 以数据坐标为单位；`stride` 控制每隔多少行/列采样一个箭头。
#[derive(Debug, Clone, PartialEq)]
pub struct QuiverLayer {
    /// 行主序 x 方向向量分量，长度必须等于热力图 `rows × cols`。
    pub u: Vec<f64>,
    /// 行主序 y 方向向量分量，长度必须等于热力图 `rows × cols`。
    pub v: Vec<f64>,
    /// 行列采样步长，必须大于 0。
    pub stride: usize,
    /// 数据坐标下的箭头缩放系数，必须为有限正数。
    pub scale: f64,
    /// 箭头颜色（直通 RGBA8，可带透明度）。
    pub color: Color,
    /// 箭杆线宽（像素），至少按 1 绘制。
    pub line_width: u16,
    /// 箭头端帽长度（像素），必须为有限正数。
    pub head_size: f64,
}

impl QuiverLayer {
    /// 用与热力图同形状的行主序向量场创建箭头图层。
    pub fn new(u: Vec<f64>, v: Vec<f64>) -> Result<Self, DataError> {
        if u.is_empty() || u.len() != v.len() {
            return Err(DataError::new(
                "quiver u and v must have the same non-zero length",
            ));
        }
        Ok(Self {
            u,
            v,
            stride: 1,
            scale: 1.0,
            color: [240, 244, 250, 230],
            line_width: 1,
            head_size: 6.0,
        })
    }

    /// 设置行列采样步长；步长为 0 返回错误。
    pub fn with_stride(mut self, stride: usize) -> Result<Self, DataError> {
        if stride == 0 {
            return Err(DataError::new("quiver stride must be positive"));
        }
        self.stride = stride;
        Ok(self)
    }

    /// 设置数据坐标下的箭头缩放系数；必须为有限正数。
    pub fn with_scale(mut self, scale: f64) -> Result<Self, DataError> {
        if !scale.is_finite() || scale <= 0.0 {
            return Err(DataError::new("quiver scale must be finite and positive"));
        }
        self.scale = scale;
        Ok(self)
    }

    /// 设置箭头颜色。
    pub fn with_color(mut self, color: Color) -> Self {
        self.color = color;
        self
    }

    /// 设置箭杆线宽。
    pub fn with_line_width(mut self, width: u16) -> Self {
        self.line_width = width;
        self
    }

    /// 设置箭头端帽长度（像素）；必须为有限正数。
    pub fn with_head_size(mut self, size: f64) -> Result<Self, DataError> {
        if !size.is_finite() || size <= 0.0 {
            return Err(DataError::new(
                "quiver head size must be finite and positive",
            ));
        }
        self.head_size = size;
        Ok(self)
    }

    fn validate(&self, expected: usize) -> Result<(), DataError> {
        if self.u.len() != expected || self.v.len() != expected {
            return Err(DataError::new(
                "quiver field length does not match heatmap grid",
            ));
        }
        if self.stride == 0 || !self.scale.is_finite() || self.scale <= 0.0 {
            return Err(DataError::new(
                "quiver stride and scale must be finite and positive",
            ));
        }
        if !self.head_size.is_finite() || self.head_size <= 0.0 {
            return Err(DataError::new(
                "quiver head size must be finite and positive",
            ));
        }
        if self
            .u
            .iter()
            .zip(&self.v)
            .all(|(u, v)| !u.is_finite() || !v.is_finite())
        {
            return Err(DataError::new("quiver field needs a finite vector"));
        }
        Ok(())
    }
}

/// 热力图上的流线图层。
///
/// 种子位置为数据坐标；积分在像素空间进行，`step` 是每步步长（像素），方向由
/// 双线性插值后的向量场换算到像素空间并归一化。遇到缺测、零向量或离开绘图区即停止。
#[derive(Debug, Clone, PartialEq)]
pub struct StreamlineLayer {
    /// 行主序 x 方向向量分量，长度必须等于热力图 `rows × cols`。
    pub u: Vec<f64>,
    /// 行主序 y 方向向量分量，长度必须等于热力图 `rows × cols`。
    pub v: Vec<f64>,
    /// 流线种子点的数据坐标。
    pub seeds: Vec<[f64; 2]>,
    /// 每步步长（像素），必须为有限正数。
    pub step: f64,
    /// 每条流线最大步数，范围为 1..=10000。
    pub max_steps: usize,
    /// 流线颜色（直通 RGBA8，可带透明度）。
    pub color: Color,
    /// 流线线宽（像素），至少按 1 绘制。
    pub line_width: u16,
}

impl StreamlineLayer {
    /// 用同形状向量场和种子点创建流线图层。
    pub fn new(u: Vec<f64>, v: Vec<f64>, seeds: Vec<[f64; 2]>) -> Result<Self, DataError> {
        if u.is_empty() || u.len() != v.len() {
            return Err(DataError::new(
                "streamline u and v must have the same non-zero length",
            ));
        }
        if seeds.is_empty() {
            return Err(DataError::new("streamline needs at least one seed"));
        }
        if seeds.iter().flatten().any(|value| !value.is_finite()) {
            return Err(DataError::new("streamline seeds must be finite"));
        }
        Ok(Self {
            u,
            v,
            seeds,
            step: 4.0,
            max_steps: 128,
            color: [255, 214, 102, 240],
            line_width: 1,
        })
    }

    /// 设置像素步长；必须为有限正数。
    pub fn with_step(mut self, step: f64) -> Result<Self, DataError> {
        if !step.is_finite() || step <= 0.0 {
            return Err(DataError::new(
                "streamline step must be finite and positive",
            ));
        }
        self.step = step;
        Ok(self)
    }

    /// 设置每条流线最大步数；必须在 1..=10000。
    pub fn with_max_steps(mut self, max_steps: usize) -> Result<Self, DataError> {
        if max_steps == 0 || max_steps > 10_000 {
            return Err(DataError::new("streamline max steps must be in 1..=10000"));
        }
        self.max_steps = max_steps;
        Ok(self)
    }

    /// 设置流线颜色。
    pub fn with_color(mut self, color: Color) -> Self {
        self.color = color;
        self
    }

    /// 设置流线线宽。
    pub fn with_line_width(mut self, width: u16) -> Self {
        self.line_width = width;
        self
    }

    fn validate(&self, expected: usize) -> Result<(), DataError> {
        if self.u.len() != expected || self.v.len() != expected {
            return Err(DataError::new(
                "streamline field length does not match heatmap grid",
            ));
        }
        if self.seeds.is_empty() || self.seeds.iter().flatten().any(|value| !value.is_finite()) {
            return Err(DataError::new("streamline seeds must be finite"));
        }
        if !self.step.is_finite() || self.step <= 0.0 {
            return Err(DataError::new(
                "streamline step must be finite and positive",
            ));
        }
        if self.max_steps == 0 || self.max_steps > 10_000 {
            return Err(DataError::new("streamline max steps must be in 1..=10000"));
        }
        if self
            .u
            .iter()
            .zip(&self.v)
            .all(|(u, v)| !u.is_finite() || !v.is_finite())
        {
            return Err(DataError::new("streamline field needs a finite vector"));
        }
        Ok(())
    }
}

impl Heatmap {
    /// 追加一个向量场图层。
    pub fn with_layer(mut self, layer: impl Into<HeatmapLayer>) -> Self {
        self.layers.push(layer.into());
        self
    }

    /// 查看已添加的向量场图层。
    pub fn layers(&self) -> &[HeatmapLayer] {
        &self.layers
    }

    /// 追加一个 quiver 箭头图层。
    pub fn with_quiver(self, layer: QuiverLayer) -> Self {
        self.with_layer(layer)
    }

    /// 追加一个流线图层。
    pub fn with_streamlines(self, layer: StreamlineLayer) -> Self {
        self.with_layer(layer)
    }

    pub(super) fn validate_layers(&self, extent: (f64, f64, f64, f64)) -> Result<(), DataError> {
        let expected = self
            .rows
            .checked_mul(self.cols)
            .ok_or_else(|| DataError::new("heatmap dimensions overflow"))?;
        let (x_min, x_max, y_bottom, y_top) = extent;
        let (y_lo, y_hi) = if y_bottom < y_top {
            (y_bottom, y_top)
        } else {
            (y_top, y_bottom)
        };
        for layer in &self.layers {
            match layer {
                HeatmapLayer::Quiver(quiver) => quiver.validate(expected)?,
                HeatmapLayer::Contours(contours) => contours.validate()?,
                HeatmapLayer::Streamlines(streamlines) => {
                    streamlines.validate(expected)?;
                    for seed in &streamlines.seeds {
                        if seed[0] < x_min || seed[0] > x_max || seed[1] < y_lo || seed[1] > y_hi {
                            return Err(DataError::new(
                                "streamline seed must lie within the heatmap extent",
                            ));
                        }
                    }
                }
            }
        }
        Ok(())
    }
}
