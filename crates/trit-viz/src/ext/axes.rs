use trit_ui::Frame;

use crate::ext::DataError;
use crate::ext::overlay::{format_number, paint_text};
use crate::math::Vec3;
use crate::{Camera, Color, LineBatch, Vertex3};

const GRID_COLOR: Color = [62, 72, 88, 255];
const TEXT_COLOR: Color = [210, 218, 230, 255];
const AXIS_COLORS: [Color; 3] = [[255, 84, 84, 255], [84, 230, 120, 255], [88, 156, 255, 255]];

/// 三维坐标轴与网格生成器：线性刻度、盒状边框、三面网格和屏幕空间刻度标签。
#[derive(Debug, Clone, PartialEq)]
pub struct Axes3D {
    min: [f64; 3],
    max: [f64; 3],
    ticks: [usize; 3],
    labels: [String; 3],
}

impl Axes3D {
    /// 由世界坐标包围盒构造坐标轴；默认每轴 4 个刻度区间，标签为 `X`、`Y`、`Z`。
    pub fn new(min: [f64; 3], max: [f64; 3]) -> Result<Self, DataError> {
        let axes = Self {
            min,
            max,
            ticks: [4, 4, 4],
            labels: ["X".to_owned(), "Y".to_owned(), "Z".to_owned()],
        };
        axes.validate()?;
        Ok(axes)
    }

    /// 设置每个轴的刻度区间数；每个轴必须在 `1..=32`。
    pub fn with_ticks(mut self, ticks: [usize; 3]) -> Result<Self, DataError> {
        self.ticks = ticks;
        self.validate()?;
        Ok(self)
    }

    /// 设置三个轴的标题文字。
    pub fn with_labels(mut self, labels: [&str; 3]) -> Self {
        self.labels = [
            labels[0].to_owned(),
            labels[1].to_owned(),
            labels[2].to_owned(),
        ];
        self
    }

    /// 世界坐标下界。
    pub fn min(&self) -> [f64; 3] {
        self.min
    }

    /// 世界坐标上界。
    pub fn max(&self) -> [f64; 3] {
        self.max
    }

    /// 每轴刻度区间数。
    pub fn ticks(&self) -> [usize; 3] {
        self.ticks
    }

    /// 三个轴的标题。
    pub fn labels(&self) -> [&str; 3] {
        [&self.labels[0], &self.labels[1], &self.labels[2]]
    }

    /// 返回指定轴（0=X、1=Y、2=Z）的等距刻度值，含两端点。
    pub fn tick_values(&self, axis: usize) -> Result<Vec<f64>, DataError> {
        self.validate()?;
        if axis >= 3 {
            return Err(DataError::new("axis must be 0, 1 or 2"));
        }
        let count = self.ticks[axis];
        let min = self.min[axis];
        let max = self.max[axis];
        Ok((0..=count)
            .map(|index| min + (max - min) * index as f64 / count as f64)
            .collect())
    }

    /// 生成坐标轴、刻度短线、盒状边框和三面背景网格的线段批次（线宽 1，可调用方调大）。
    pub fn lines(&self) -> Result<LineBatch, DataError> {
        self.validate()?;
        let mut vertices = Vec::new();
        let mut indices = Vec::new();
        let min = self.min;
        let max = self.max;
        let mut segment = |a: [f64; 3], b: [f64; 3], color: Color| {
            let base = vertices.len() as u32;
            vertices.push(Vertex3::new(a, color));
            vertices.push(Vertex3::new(b, color));
            indices.push(base);
            indices.push(base + 1);
        };

        for axis in 0..3 {
            let mut end = min;
            end[axis] = max[axis];
            segment(min, end, AXIS_COLORS[axis]);
        }

        let (x0, y0, z0) = (min[0], min[1], min[2]);
        let (x1, y1, z1) = (max[0], max[1], max[2]);
        for (a, b) in [
            ([x1, y0, z0], [x1, y1, z0]),
            ([x0, y1, z0], [x1, y1, z0]),
            ([x1, y0, z0], [x1, y0, z1]),
            ([x0, y0, z1], [x1, y0, z1]),
            ([x0, y1, z0], [x0, y1, z1]),
            ([x0, y0, z1], [x0, y1, z1]),
            ([x1, y1, z0], [x1, y1, z1]),
            ([x1, y0, z1], [x1, y1, z1]),
            ([x0, y1, z1], [x1, y1, z1]),
        ] {
            segment(a, b, GRID_COLOR);
        }

        let span = (0..3)
            .map(|axis| max[axis] - min[axis])
            .fold(0.0_f64, f64::max);
        let tick_len = span * 0.02;
        for axis in 0..3 {
            for value in self.tick_values(axis)? {
                let mut a = min;
                a[axis] = value;
                let mut b = a;
                let mark_axis = match axis {
                    0 => 1,
                    1 => 0,
                    _ => 0,
                };
                b[mark_axis] -= tick_len;
                segment(a, b, AXIS_COLORS[axis]);
            }
        }

        let grid_axis = |axis: usize| -> Result<Vec<f64>, DataError> {
            let count = self.ticks[axis];
            (1..count)
                .map(|index| {
                    let fraction = index as f64 / count as f64;
                    Ok(self.min[axis] + (self.max[axis] - self.min[axis]) * fraction)
                })
                .collect()
        };
        let xs = grid_axis(0)?;
        let ys = grid_axis(1)?;
        let zs = grid_axis(2)?;
        for &value in &ys {
            segment([x0, value, z0], [x1, value, z0], GRID_COLOR);
        }
        for &value in &xs {
            segment([value, y0, z0], [value, y1, z0], GRID_COLOR);
        }
        for &value in &ys {
            segment([x0, value, z0], [x0, value, z1], GRID_COLOR);
        }
        for &value in &zs {
            segment([x0, y0, value], [x0, y1, value], GRID_COLOR);
        }
        for &value in &xs {
            segment([value, y0, z0], [value, y0, z1], GRID_COLOR);
        }
        for &value in &zs {
            segment([x0, y0, value], [x1, y0, value], GRID_COLOR);
        }

        LineBatch::new(vertices, indices, 1).map_err(|error| DataError::new(error.to_string()))
    }

    /// 把刻度值与轴标题投影成屏幕空间文字层；视口外的点自动跳过。
    pub fn overlay(&self, camera: &Camera, width: u16, height: u16) -> Result<Frame, DataError> {
        self.validate()?;
        if width == 0 || height == 0 {
            return Err(DataError::new("axes overlay needs a non-empty viewport"));
        }
        let mut frame = Frame::new(width, height);
        for axis in 0..3 {
            let color = AXIS_COLORS[axis];
            for value in self.tick_values(axis)? {
                let mut point = self.min;
                point[axis] = value;
                let Some([sx, sy]) = project(camera, point, width, height) else {
                    continue;
                };
                let text = format_number(value);
                let text_width = i32::from(trit_ui::font::measure(&text, 1).0);
                let (x, y) = match axis {
                    0 => (sx + 3.0, sy + 3.0),
                    1 => (sx - f64::from(text_width) - 3.0, sy - 3.0),
                    _ => (sx - f64::from(text_width) - 3.0, sy + 3.0),
                };
                paint_text(
                    &mut frame,
                    x.round() as i32,
                    y.round() as i32,
                    1,
                    TEXT_COLOR,
                    &text,
                );
            }
            let mut endpoint = self.min;
            endpoint[axis] = self.max[axis];
            if let Some([sx, sy]) = project(camera, endpoint, width, height) {
                let title = &self.labels[axis];
                let title_width = i32::from(trit_ui::font::measure(title, 1).0);
                let (x, y) = match axis {
                    0 => (sx + 5.0, sy + 5.0),
                    1 => (sx - f64::from(title_width) - 5.0, sy - 12.0),
                    _ => (sx + 5.0, sy + 5.0),
                };
                paint_text(
                    &mut frame,
                    x.round() as i32,
                    y.round() as i32,
                    1,
                    color,
                    title,
                );
            }
        }
        Ok(frame)
    }

    fn validate(&self) -> Result<(), DataError> {
        for axis in 0..3 {
            if !self.min[axis].is_finite() || !self.max[axis].is_finite() {
                return Err(DataError::new("axes bounds must be finite"));
            }
            if self.max[axis] <= self.min[axis] {
                return Err(DataError::new("axes max must be greater than min"));
            }
            if self.ticks[axis] == 0 || self.ticks[axis] > 32 {
                return Err(DataError::new("axis tick intervals must be in 1..=32"));
            }
        }
        Ok(())
    }
}

fn project(camera: &Camera, point: [f64; 3], width: u16, height: u16) -> Option<[f64; 2]> {
    let aspect = f64::from(width) / f64::from(height);
    let [x, y, z, w] = camera
        .view_projection(aspect)
        .transform_point(Vec3::from_array(point));
    if !x.is_finite() || !y.is_finite() || !z.is_finite() || !w.is_finite() || w <= 0.0 {
        return None;
    }
    let ndc = [x / w, y / w, z / w];
    if ndc[0].abs() > 1.0 || ndc[1].abs() > 1.0 || !(0.0..=1.0).contains(&ndc[2]) {
        return None;
    }
    Some([
        (ndc[0] * 0.5 + 0.5) * f64::from(width),
        (1.0 - (ndc[1] * 0.5 + 0.5)) * f64::from(height),
    ])
}
