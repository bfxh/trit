use super::Heatmap;
use crate::ext::DataError;
use crate::image::premultiply;
use crate::{Color, Image};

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

struct PlotArea {
    left: f64,
    top: f64,
    right: f64,
    bottom: f64,
    x_min: f64,
    x_max: f64,
    y_bottom: f64,
    y_top: f64,
    cols: usize,
    rows: usize,
}

impl PlotArea {
    fn map_point(&self, x: f64, y: f64) -> (f64, f64) {
        let px =
            self.left + (x - self.x_min) / (self.x_max - self.x_min) * (self.right - self.left);
        let norm = (y - self.y_bottom) / (self.y_top - self.y_bottom);
        let py = self.top + (1.0 - norm) * (self.bottom - self.top);
        (px, py)
    }

    fn sample(&self, u: &[f64], v: &[f64], px: f64, py: f64) -> Option<(f64, f64)> {
        let w = (self.right - self.left).max(1.0);
        let h = (self.bottom - self.top).max(1.0);
        let col_f = ((px - self.left) / w * self.cols as f64) - 0.5;
        let row_f = ((py - self.top) / h * self.rows as f64) - 0.5;
        let col_f = col_f.clamp(0.0, (self.cols - 1) as f64);
        let row_f = row_f.clamp(0.0, (self.rows - 1) as f64);
        let c0 = col_f.floor() as usize;
        let r0 = row_f.floor() as usize;
        let c1 = (c0 + 1).min(self.cols - 1);
        let r1 = (r0 + 1).min(self.rows - 1);
        let tx = col_f - c0 as f64;
        let ty = row_f - r0 as f64;
        let corners = [
            (r0 * self.cols + c0, (1.0 - tx) * (1.0 - ty)),
            (r0 * self.cols + c1, tx * (1.0 - ty)),
            (r1 * self.cols + c0, (1.0 - tx) * ty),
            (r1 * self.cols + c1, tx * ty),
        ];
        let mut sampled_u = 0.0;
        let mut sampled_v = 0.0;
        for (index, weight) in corners {
            if weight == 0.0 {
                continue;
            }
            let (cu, cv) = (u[index], v[index]);
            if !cu.is_finite() || !cv.is_finite() {
                return None;
            }
            sampled_u += cu * weight;
            sampled_v += cv * weight;
        }
        Some((sampled_u, sampled_v))
    }
}

pub(super) fn draw_layers(
    image: &mut Image,
    heatmap: &Heatmap,
    left: i32,
    top: i32,
    plot_w: i32,
    plot_h: i32,
    extent: (f64, f64, f64, f64),
) {
    if heatmap.layers.is_empty() {
        return;
    }
    let area = PlotArea {
        left: f64::from(left),
        top: f64::from(top),
        right: f64::from(left + plot_w - 1),
        bottom: f64::from(top + plot_h - 1),
        x_min: extent.0,
        x_max: extent.1,
        y_bottom: extent.2,
        y_top: extent.3,
        cols: heatmap.cols,
        rows: heatmap.rows,
    };
    for layer in &heatmap.layers {
        match layer {
            HeatmapLayer::Quiver(quiver) => draw_quiver(image, &area, quiver),
            HeatmapLayer::Streamlines(streamlines) => draw_streamlines(image, &area, streamlines),
        }
    }
}

fn draw_quiver(image: &mut Image, area: &PlotArea, layer: &QuiverLayer) {
    for row in (0..area.rows).step_by(layer.stride) {
        let fy = (row as f64 + 0.5) / area.rows as f64;
        for col in (0..area.cols).step_by(layer.stride) {
            let index = row * area.cols + col;
            let (u, v) = (layer.u[index], layer.v[index]);
            if !u.is_finite() || !v.is_finite() {
                continue;
            }
            let fx = (col as f64 + 0.5) / area.cols as f64;
            let x = area.x_min + fx * (area.x_max - area.x_min);
            let y = area.y_bottom + (1.0 - fy) * (area.y_top - area.y_bottom);
            let tip_x = x + u * layer.scale;
            let tip_y = y + v * layer.scale;
            let (x0, y0) = area.map_point(x, y);
            let (x1, y1) = area.map_point(tip_x, tip_y);
            let dx = x1 - x0;
            let dy = y1 - y0;
            let length = (dx * dx + dy * dy).sqrt();
            if length < 0.25 {
                continue;
            }
            draw_line(image, area, x0, y0, x1, y1, layer.color, layer.line_width);
            if length >= 2.0 {
                let head = layer.head_size.min(length * 0.75);
                let ux = dx / length;
                let uy = dy / length;
                let base_x = x1 - ux * head;
                let base_y = y1 - uy * head;
                let wing = head * 0.45;
                draw_line(
                    image,
                    area,
                    x1,
                    y1,
                    base_x - uy * wing,
                    base_y + ux * wing,
                    layer.color,
                    layer.line_width,
                );
                draw_line(
                    image,
                    area,
                    x1,
                    y1,
                    base_x + uy * wing,
                    base_y - ux * wing,
                    layer.color,
                    layer.line_width,
                );
            }
        }
    }
}

fn draw_streamlines(image: &mut Image, area: &PlotArea, layer: &StreamlineLayer) {
    let scale_x = (area.right - area.left).max(1.0) / (area.x_max - area.x_min);
    let scale_y = -(area.bottom - area.top).max(1.0) / (area.y_top - area.y_bottom);
    for seed in &layer.seeds {
        let mut px = area.map_point(seed[0], seed[1]).0;
        let mut py = area.map_point(seed[0], seed[1]).1;
        let mut points = vec![(px, py)];
        for _ in 0..layer.max_steps {
            let Some((u, v)) = area.sample(&layer.u, &layer.v, px, py) else {
                break;
            };
            let dx = u * scale_x;
            let dy = v * scale_y;
            let length = (dx * dx + dy * dy).sqrt();
            if !length.is_finite() || length <= 1e-12 {
                break;
            }
            px += dx / length * layer.step;
            py += dy / length * layer.step;
            if px < area.left || px > area.right || py < area.top || py > area.bottom {
                break;
            }
            points.push((px, py));
        }
        for pair in points.windows(2) {
            draw_line(
                image,
                area,
                pair[0].0,
                pair[0].1,
                pair[1].0,
                pair[1].1,
                layer.color,
                layer.line_width,
            );
        }
    }
}

#[allow(clippy::too_many_arguments)]
fn draw_line(
    image: &mut Image,
    area: &PlotArea,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
    color: Color,
    width: u16,
) {
    let Some((ax, ay, bx, by)) = clip_segment(area, x0, y0, x1, y1) else {
        return;
    };
    let dx = bx - ax;
    let dy = by - ay;
    let steps = dx.abs().max(dy.abs()).ceil() as i32;
    let size = i32::from(width.max(1));
    let offset = size / 2;
    if steps <= 0 {
        stamp(
            image,
            area,
            ax.round() as i32,
            ay.round() as i32,
            color,
            size,
            offset,
        );
        return;
    }
    for step in 0..=steps {
        let t = f64::from(step) / f64::from(steps);
        stamp(
            image,
            area,
            (ax + dx * t).round() as i32,
            (ay + dy * t).round() as i32,
            color,
            size,
            offset,
        );
    }
}

fn clip_segment(
    area: &PlotArea,
    x0: f64,
    y0: f64,
    x1: f64,
    y1: f64,
) -> Option<(f64, f64, f64, f64)> {
    let dx = x1 - x0;
    let dy = y1 - y0;
    let mut t0 = 0.0_f64;
    let mut t1 = 1.0_f64;
    let bounds = [
        (-dx, x0 - area.left),
        (dx, area.right - x0),
        (-dy, y0 - area.top),
        (dy, area.bottom - y0),
    ];
    for (p, q) in bounds {
        if p.abs() < f64::EPSILON {
            if q < 0.0 {
                return None;
            }
            continue;
        }
        let r = q / p;
        if p < 0.0 {
            if r > t1 {
                return None;
            }
            if r > t0 {
                t0 = r;
            }
        } else {
            if r < t0 {
                return None;
            }
            if r < t1 {
                t1 = r;
            }
        }
    }
    (t0 <= t1).then_some((x0 + t0 * dx, y0 + t0 * dy, x0 + t1 * dx, y0 + t1 * dy))
}

fn stamp(image: &mut Image, area: &PlotArea, x: i32, y: i32, color: Color, size: i32, offset: i32) {
    for dy in -offset..size - offset {
        for dx in -offset..size - offset {
            let px = x + dx;
            let py = y + dy;
            if f64::from(px) < area.left
                || f64::from(px) > area.right
                || f64::from(py) < area.top
                || f64::from(py) > area.bottom
            {
                continue;
            }
            blend_pixel(image, px, py, color);
        }
    }
}

fn blend_pixel(image: &mut Image, x: i32, y: i32, color: Color) {
    if x < 0 || y < 0 || x >= i32::from(image.width) || y >= i32::from(image.height) {
        return;
    }
    let alpha = u32::from(color[3]);
    if alpha == 0 {
        return;
    }
    let source = premultiply(color);
    let keep = 255 - alpha;
    let offset = 4 * (y as usize * usize::from(image.width) + x as usize);
    let pixel = &mut image.rgba[offset..offset + 4];
    for channel in 0..3 {
        let under = (u32::from(pixel[channel]) * keep + 127) / 255;
        pixel[channel] = (u32::from(source[channel]) + under).min(255) as u8;
    }
    let under_alpha = (u32::from(pixel[3]) * keep + 127) / 255;
    pixel[3] = (alpha + under_alpha).min(255) as u8;
}
