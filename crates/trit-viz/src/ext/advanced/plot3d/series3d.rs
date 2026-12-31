use crate::ext::advanced::npy::NpyArray;
use crate::ext::advanced::volume_render::TransferFunction;
use crate::ext::{ColorMap, DataError};
use crate::{Axes3D, Color, LineBatch, Mesh, Plot3D, PointBatch, Scene3D, Vertex3, Volume};

/// X/Z 平面上的规则网格曲面，标量高度沿 Y 轴。
///
/// `x` 映射到世界 X 轴，`y` 映射到世界 Z 轴，`height` 映射到世界 Y 轴（与
/// `trit-viz` 的 Y-up 相机一致）。`height` 按行主序存放，第 `row` 行第 `col` 列对应
/// `height[row * x.len() + col]`。
#[derive(Debug, Clone, PartialEq)]
pub struct Surface3D {
    /// 列坐标（世界 X），长度至少为 2 且严格递增。
    pub x: Vec<f64>,
    /// 行坐标（世界 Z），长度至少为 2 且严格递增。
    pub y: Vec<f64>,
    /// 高度（世界 Y），行主序且长度等于 `x.len() * y.len()`。
    pub height: Vec<f64>,
    /// 高度到颜色的映射。
    pub color_map: ColorMap,
    /// 显式高度值域；`None` 时从有限高度自动推导。
    pub value_range: Option<(f64, f64)>,
}

impl Surface3D {
    /// 由坐标轴向量和行主序高度矩阵构造曲面。
    ///
    /// `x`、`y` 必须至少各有 2 个有限且严格递增的坐标；`height` 长度必须等于
    /// `x.len() * y.len()` 且全部有限。
    pub fn new(x: Vec<f64>, y: Vec<f64>, height: Vec<f64>) -> Result<Self, DataError> {
        let surface = Self {
            x,
            y,
            height,
            color_map: ColorMap::viridis(),
            value_range: None,
        };
        surface.validate()?;
        Ok(surface)
    }

    /// 从二维 [`NpyArray`] 构造曲面。
    ///
    /// 形状为 `(rows, cols)` 的数组按行主序映射到高度矩阵，坐标取整数下标
    /// `x = 0..cols`、`y = 0..rows`；非二维数组返回错误。
    pub fn from_npy(array: &NpyArray) -> Result<Self, DataError> {
        let shape = array.shape();
        if shape.len() != 2 {
            return Err(DataError::new(format!(
                "surface needs a two-dimensional NPY array, got shape {shape:?}"
            )));
        }
        let (rows, cols) = (shape[0], shape[1]);
        if rows < 2 || cols < 2 {
            return Err(DataError::new(
                "surface NPY array must have at least 2 rows and 2 columns",
            ));
        }
        let x = (0..cols).map(|index| index as f64).collect();
        let y = (0..rows).map(|index| index as f64).collect();
        Self::new(x, y, array.data().to_vec())
    }

    /// 在矩形区域上采样 `f(x, y)` 生成 `cols × rows` 规则网格曲面。
    ///
    /// 两个范围都要求有限且起点小于终点；`cols`、`rows` 至少为 2。
    pub fn from_fn<F>(
        x_range: (f64, f64),
        y_range: (f64, f64),
        cols: usize,
        rows: usize,
        f: F,
    ) -> Result<Self, DataError>
    where
        F: Fn(f64, f64) -> f64,
    {
        validate_range(x_range, "surface x range")?;
        validate_range(y_range, "surface y range")?;
        if cols < 2 || rows < 2 {
            return Err(DataError::new(
                "surface needs at least 2 columns and 2 rows",
            ));
        }
        let x: Vec<f64> = (0..cols)
            .map(|index| x_range.0 + (x_range.1 - x_range.0) * index as f64 / (cols - 1) as f64)
            .collect();
        let y: Vec<f64> = (0..rows)
            .map(|index| y_range.0 + (y_range.1 - y_range.0) * index as f64 / (rows - 1) as f64)
            .collect();
        let mut height = Vec::with_capacity(cols * rows);
        for &row_y in &y {
            for &column_x in &x {
                height.push(f(column_x, row_y));
            }
        }
        Self::new(x, y, height)
    }

    /// 设置色图。
    pub fn with_color_map(mut self, color_map: ColorMap) -> Self {
        self.color_map = color_map;
        self
    }

    /// 设置显式高度值域；要求有限且 `min < max`。
    pub fn with_range(mut self, min: f64, max: f64) -> Result<Self, DataError> {
        validate_range((min, max), "surface value range")?;
        self.value_range = Some((min, max));
        Ok(self)
    }

    /// 返回高度值域；显式值域优先，否则按有限高度自动推导。
    ///
    /// 常量高度会围绕该值扩展一个对称区间，保证返回值始终满足 `min < max`。
    pub fn value_range(&self) -> Result<(f64, f64), DataError> {
        self.validate()?;
        if let Some(range) = self.value_range {
            return Ok(range);
        }
        let mut low = f64::INFINITY;
        let mut high = f64::NEG_INFINITY;
        for &value in &self.height {
            low = low.min(value);
            high = high.max(value);
        }
        if high > low {
            return Ok((low, high));
        }
        let pad = if low == 0.0 {
            1.0
        } else {
            (low.abs() * 0.1).max(0.5)
        };
        Ok((low - pad, high + pad))
    }

    /// 返回曲面在世界坐标中的包围盒 `(min, max)`。
    pub fn bounds(&self) -> Result<([f64; 3], [f64; 3]), DataError> {
        self.validate()?;
        let height_low = self.height.iter().copied().fold(f64::INFINITY, f64::min);
        let height_high = self
            .height
            .iter()
            .copied()
            .fold(f64::NEG_INFINITY, f64::max);
        Ok((
            [self.x[0], height_low, self.y[0]],
            [
                self.x[self.x.len() - 1],
                height_high,
                self.y[self.y.len() - 1],
            ],
        ))
    }

    /// 生成带高度色图的三角网格；三角面朝上（绕序为 +Y）。
    pub fn mesh(&self) -> Result<Mesh, DataError> {
        self.validate()?;
        let (low, high) = self.value_range()?;
        let cols = self.x.len();
        let rows = self.y.len();
        let mut vertices = Vec::with_capacity(cols * rows);
        for row in 0..rows {
            for col in 0..cols {
                let height = self.height[row * cols + col];
                let t = (height - low) / (high - low);
                vertices.push(Vertex3::new(
                    [self.x[col], height, self.y[row]],
                    self.color_map.sample(t),
                ));
            }
        }
        let mut indices = Vec::with_capacity((rows - 1) * (cols - 1) * 6);
        for row in 0..rows - 1 {
            for col in 0..cols - 1 {
                let a = (row * cols + col) as u32;
                let b = a + 1;
                let c = a + cols as u32;
                let d = c + 1;
                indices.extend_from_slice(&[a, c, b, b, c, d]);
            }
        }
        Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))
    }

    fn validate(&self) -> Result<(), DataError> {
        if self.x.len() < 2 || self.y.len() < 2 {
            return Err(DataError::new(
                "surface needs at least 2 rows and 2 columns",
            ));
        }
        validate_axis(&self.x, "surface x")?;
        validate_axis(&self.y, "surface y")?;
        let expected = self
            .x
            .len()
            .checked_mul(self.y.len())
            .ok_or_else(|| DataError::new("surface dimensions overflow"))?;
        if self.height.len() != expected {
            return Err(DataError::new(format!(
                "surface has {} heights, expected {expected}",
                self.height.len()
            )));
        }
        if !self.height.iter().all(|value| value.is_finite()) {
            return Err(DataError::new("surface heights must be finite"));
        }
        if let Some(range) = self.value_range {
            validate_range(range, "surface value range")?;
        }
        Ok(())
    }
}

impl Plot3D {
    /// 添加 [`Surface3D`] 曲面，并同步色图、色条值域和体渲染传递函数。
    pub fn with_surface(mut self, surface: Surface3D) -> Result<Self, DataError> {
        let range = surface.value_range()?;
        let mesh = surface.mesh()?;
        self.scene.add_mesh(mesh);
        self.color_map = surface.color_map.clone();
        self.color_range = Some(range);
        self.volume_options.transfer = TransferFunction::from_color_map(&self.color_map, 200);
        Ok(self)
    }

    /// 添加一组同色三维散点；点位必须有限、非空，半径必须大于 0。
    pub fn with_points(
        mut self,
        points: &[[f64; 3]],
        color: Color,
        radius: u16,
    ) -> Result<Self, DataError> {
        if points.is_empty() {
            return Err(DataError::new("plot3d points must not be empty"));
        }
        if radius == 0 {
            return Err(DataError::new("plot3d point radius must be positive"));
        }
        validate_points(points, "plot3d points")?;
        self.scene
            .add_points(PointBatch::uniform(points, color, radius));
        Ok(self)
    }

    /// 添加一条三维折线；至少需要 2 个有限点，线宽必须大于 0。
    pub fn with_curve(
        mut self,
        points: &[[f64; 3]],
        color: Color,
        width: u16,
    ) -> Result<Self, DataError> {
        if points.len() < 2 {
            return Err(DataError::new("plot3d curve needs at least 2 points"));
        }
        if width == 0 {
            return Err(DataError::new("plot3d curve width must be positive"));
        }
        validate_points(points, "plot3d curve")?;
        let vertices = points
            .iter()
            .map(|&point| Vertex3::new(point, color))
            .collect();
        self.scene.add_lines(LineBatch::polyline(vertices, width));
        Ok(self)
    }

    /// 按当前几何与体数据的并集包围盒生成三维坐标轴，并加 5% 边距。
    ///
    /// 空场景返回错误；某一轴跨度为 0 时会扩展到非零区间，保证坐标轴合法。
    pub fn with_auto_axes(mut self, labels: [&str; 3]) -> Result<Self, DataError> {
        self.scene
            .validate()
            .map_err(|error| DataError::new(error.to_string()))?;
        if let Some(volume) = &self.volume {
            volume.validate()?;
        }
        let (mut min, mut max) = data_bounds(&self.scene, self.volume.as_ref())
            .ok_or_else(|| DataError::new("plot3d auto axes needs geometry or volume data"))?;
        for axis in 0..3 {
            let span = max[axis] - min[axis];
            let pad = if span > 1e-12 {
                span * 0.05
            } else {
                (min[axis].abs() * 0.05).max(0.5)
            };
            min[axis] -= pad;
            max[axis] += pad;
        }
        self.axes = Some(Axes3D::new(min, max)?.with_labels(labels));
        Ok(self)
    }
}

fn validate_range(range: (f64, f64), what: &str) -> Result<(), DataError> {
    if !range.0.is_finite() || !range.1.is_finite() || range.0 >= range.1 {
        return Err(DataError::new(format!(
            "{what} must be finite with min < max"
        )));
    }
    Ok(())
}

fn validate_axis(values: &[f64], what: &str) -> Result<(), DataError> {
    if !values.iter().all(|value| value.is_finite()) {
        return Err(DataError::new(format!("{what} coordinates must be finite")));
    }
    for pair in values.windows(2) {
        if pair[0] >= pair[1] {
            return Err(DataError::new(format!(
                "{what} coordinates must be strictly increasing"
            )));
        }
    }
    Ok(())
}

fn validate_points(points: &[[f64; 3]], what: &str) -> Result<(), DataError> {
    if points
        .iter()
        .all(|point| point.iter().all(|value| value.is_finite()))
    {
        Ok(())
    } else {
        Err(DataError::new(format!("{what} must be finite")))
    }
}

fn extend_bounds(min: &mut [f64; 3], max: &mut [f64; 3], point: [f64; 3]) {
    for axis in 0..3 {
        min[axis] = min[axis].min(point[axis]);
        max[axis] = max[axis].max(point[axis]);
    }
}

fn data_bounds(scene: &Scene3D, volume: Option<&Volume>) -> Option<([f64; 3], [f64; 3])> {
    let mut min = [f64::INFINITY; 3];
    let mut max = [f64::NEG_INFINITY; 3];
    let mut found = false;
    for batch in &scene.points {
        for vertex in &batch.vertices {
            extend_bounds(&mut min, &mut max, vertex.position);
            found = true;
        }
    }
    for batch in &scene.lines {
        for vertex in &batch.vertices {
            extend_bounds(&mut min, &mut max, vertex.position);
            found = true;
        }
    }
    for mesh in &scene.meshes {
        for vertex in &mesh.vertices {
            extend_bounds(&mut min, &mut max, vertex.position);
            found = true;
        }
    }
    if let Some(volume) = volume {
        let low = volume.origin;
        let mut high = [0.0; 3];
        for axis in 0..3 {
            high[axis] =
                volume.origin[axis] + volume.spacing[axis] * (volume.dims[axis] - 1) as f64;
        }
        extend_bounds(&mut min, &mut max, low);
        extend_bounds(&mut min, &mut max, high);
        found = true;
    }
    found.then_some((min, max))
}
