use super::Plot3D;
use crate::{ColorMap, DataError, Mesh, Vertex3, Volume, VolumeRenderMode};

/// 世界坐标系中沿某一轴提取的体数据切片定义。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct VolumeSlice {
    /// 切片法向轴：`0` 为 X、`1` 为 Y、`2` 为 Z。
    pub axis: usize,
    /// 切片所在的世界坐标（沿 `axis` 轴）。
    pub position: f64,
}

impl VolumeSlice {
    /// 构造切片定义；轴必须为 0/1/2，位置必须有限。
    pub fn new(axis: usize, position: f64) -> Result<Self, DataError> {
        if axis >= 3 {
            return Err(DataError::new("volume slice axis must be 0, 1 or 2"));
        }
        if !position.is_finite() {
            return Err(DataError::new("volume slice position must be finite"));
        }
        Ok(Self { axis, position })
    }

    /// 按给定体数据、色图和可选值域生成切片网格。
    ///
    /// 切片位置可落在网格采样之间，沿法向轴做线性插值；`range` 为 `None` 时使用体数据
    /// 全局有限值域。
    pub fn mesh(
        &self,
        volume: &Volume,
        map: &ColorMap,
        range: Option<(f64, f64)>,
    ) -> Result<Mesh, DataError> {
        volume.validate()?;
        let (min, max) = volume.world_bounds()?;
        if self.position < min[self.axis] || self.position > max[self.axis] {
            return Err(DataError::new(
                "slice position is outside the volume extent",
            ));
        }
        let (low, high) = match range {
            Some((low, high)) => {
                if !low.is_finite() || !high.is_finite() || low >= high {
                    return Err(DataError::new(
                        "slice color range must be finite with min < max",
                    ));
                }
                (low, high)
            }
            None => data_range(&volume.values),
        };
        let coordinate = (self.position - volume.origin[self.axis]) / volume.spacing[self.axis];
        let first = (coordinate.floor() as usize).min(volume.dims[self.axis] - 1);
        let second = (first + 1).min(volume.dims[self.axis] - 1);
        let fraction = (coordinate - first as f64).clamp(0.0, 1.0);
        let (u, v) = match self.axis {
            0 => (1, 2),
            1 => (0, 2),
            _ => (0, 1),
        };
        let nu = volume.dims[u];
        let nv = volume.dims[v];
        let mut vertices = Vec::with_capacity(nu * nv);
        for iv in 0..nv {
            for iu in 0..nu {
                let mut grid = [0_usize; 3];
                grid[self.axis] = first;
                grid[u] = iu;
                grid[v] = iv;
                let a = grid_value(volume, grid);
                grid[self.axis] = second;
                let b = grid_value(volume, grid);
                let value = a + (b - a) * fraction;
                let color = map.sample(normalize(value, low, high));
                let mut world = [0.0; 3];
                for axis_index in 0..3 {
                    world[axis_index] = volume.origin[axis_index]
                        + grid[axis_index] as f64 * volume.spacing[axis_index];
                }
                world[self.axis] = self.position;
                vertices.push(Vertex3::new(world, color));
            }
        }
        let mut indices = Vec::with_capacity((nu - 1) * (nv - 1) * 6);
        for iv in 0..nv - 1 {
            for iu in 0..nu - 1 {
                let a = (iv * nu + iu) as u32;
                let b = a + 1;
                let c = a + nu as u32;
                let d = c + 1;
                indices.extend_from_slice(&[a, b, c, b, d, c]);
            }
        }
        Mesh::new(vertices, indices).map_err(|error| DataError::new(error.to_string()))
    }
}

impl Volume {
    /// 返回体数据的世界坐标包围盒 `(min, max)`。
    pub fn world_bounds(&self) -> Result<([f64; 3], [f64; 3]), DataError> {
        self.validate()?;
        let min = self.origin;
        let mut max = self.origin;
        for axis in 0..3 {
            max[axis] += self.spacing[axis] * (self.dims[axis] - 1) as f64;
        }
        Ok((min, max))
    }

    /// 提取垂直于 `axis` 轴、位于世界坐标 `position` 的切片网格。
    ///
    /// 切片位置可落在网格采样之间，沿法向轴做线性插值；顶点颜色按体数据全局值域映射。
    pub fn slice_at(&self, axis: usize, position: f64, map: &ColorMap) -> Result<Mesh, DataError> {
        self.slice_at_range(axis, position, map, None)
    }

    /// 同 [`Volume::slice_at`]，但可用 `range` 显式指定颜色映射值域。
    pub fn slice_at_range(
        &self,
        axis: usize,
        position: f64,
        map: &ColorMap,
        range: Option<(f64, f64)>,
    ) -> Result<Mesh, DataError> {
        VolumeSlice::new(axis, position)?.mesh(self, map, range)
    }
}

impl Plot3D {
    /// 添加一个世界坐标切片平面到场景；按当前色图与值域生成网格并开启色条。
    ///
    /// 需要先用 [`Plot3D::with_volume`] 或 [`Plot3D::new_volume`] 设置体数据；色图与值域
    /// 在调用本方法时生效。
    pub fn with_slice(mut self, axis: usize, position: f64) -> Result<Self, DataError> {
        let volume = self
            .volume
            .as_ref()
            .ok_or_else(|| DataError::new("plot3d slice requires a volume"))?;
        let range = self.color_range.or(self.volume_options.value_range);
        let mesh = VolumeSlice::new(axis, position)?.mesh(volume, &self.color_map, range)?;
        self.scene.add_mesh(mesh);
        self.colorbar = true;
        Ok(self)
    }

    /// 在 `center` 处为 X、Y、Z 三轴各添加一个正交切片平面，并开启色条。
    pub fn with_orthoslices(mut self, center: [f64; 3]) -> Result<Self, DataError> {
        for (axis, &position) in center.iter().enumerate() {
            self = self.with_slice(axis, position)?;
        }
        Ok(self)
    }

    /// 设置是否渲染体数据本身；关闭后仍保留体数据用于切片与自动坐标轴。
    pub fn with_volume_rendering(mut self, show: bool) -> Self {
        if show {
            if self.volume_options.mode == VolumeRenderMode::Disabled {
                self.volume_options.mode = VolumeRenderMode::Composite;
            }
        } else {
            self.volume_options.mode = VolumeRenderMode::Disabled;
        }
        self
    }
}

fn grid_value(volume: &Volume, grid: [usize; 3]) -> f64 {
    let index = grid[0] + volume.dims[0] * (grid[1] + volume.dims[1] * grid[2]);
    volume.values[index]
}

pub(super) fn data_range(values: &[f64]) -> (f64, f64) {
    let mut low = f64::INFINITY;
    let mut high = f64::NEG_INFINITY;
    for &value in values {
        low = low.min(value);
        high = high.max(value);
    }
    (low, high)
}

pub(super) fn normalize(value: f64, low: f64, high: f64) -> f64 {
    if high <= low {
        0.5
    } else {
        (value - low) / (high - low)
    }
}
