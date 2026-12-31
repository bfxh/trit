use crate::camera::Camera;
use crate::error::{Error, bytes, pixels};
use crate::image::Image;
use trit_ui::{Color, RasterError, Ui};

/// 带颜色的三维顶点。位置使用世界坐标，颜色为直通 RGBA8。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Vertex3 {
    /// 世界坐标 `[x, y, z]`。
    pub position: [f64; 3],
    /// 直通 RGBA8 颜色。
    pub color: Color,
}

impl Vertex3 {
    /// 构造顶点。
    pub const fn new(position: [f64; 3], color: Color) -> Self {
        Self { position, color }
    }
}

/// 大小统一的点批次。每个点绘制为屏幕空间圆盘。
#[derive(Debug, Clone, PartialEq)]
pub struct PointBatch {
    /// 点顶点。
    pub vertices: Vec<Vertex3>,
    /// 屏幕空间半径（像素）；像素中心落在半径内即被覆盖，0 表示不绘制。
    pub radius: u16,
}

impl PointBatch {
    /// 由已有顶点和半径构造。
    pub fn new(vertices: Vec<Vertex3>, radius: u16) -> Self {
        Self { vertices, radius }
    }

    /// 用同一颜色和半径批量构造点。
    pub fn uniform(positions: &[[f64; 3]], color: Color, radius: u16) -> Self {
        let vertices = positions
            .iter()
            .map(|&position| Vertex3::new(position, color))
            .collect();
        Self { vertices, radius }
    }
}

/// 线段批次；`indices` 每两个下标组成一条线段。
#[derive(Debug, Clone, PartialEq)]
pub struct LineBatch {
    /// 线段端点池。
    pub vertices: Vec<Vertex3>,
    /// 成对索引，长度为偶数。
    pub indices: Vec<u32>,
    /// 线宽（像素）；0 表示不绘制。
    pub width: u16,
}

impl LineBatch {
    /// 校验顶点和索引后构造线段批次。独立批次使用 `batch = 0` 报告索引错误。
    pub fn new(vertices: Vec<Vertex3>, indices: Vec<u32>, width: u16) -> Result<Self, Error> {
        validate_vertices(&vertices)?;
        validate_indices(&indices, vertices.len(), 2, 0)?;
        Ok(Self {
            vertices,
            indices,
            width,
        })
    }

    /// 构造单条线段。
    pub fn segment(a: Vertex3, b: Vertex3, width: u16) -> Self {
        Self {
            vertices: vec![a, b],
            indices: vec![0, 1],
            width,
        }
    }

    /// 构造折线：相邻顶点依次连成线段。
    pub fn polyline(vertices: Vec<Vertex3>, width: u16) -> Self {
        let mut indices = Vec::new();
        for index in 0..vertices.len().saturating_sub(1) {
            indices.push(index as u32);
            indices.push((index + 1) as u32);
        }
        Self {
            vertices,
            indices,
            width,
        }
    }
}

/// 三角网格；`indices` 每三个下标组成一个三角形，不做背面剔除。
#[derive(Debug, Clone, PartialEq)]
pub struct Mesh {
    /// 网格顶点池。
    pub vertices: Vec<Vertex3>,
    /// 三角形索引，长度为 3 的倍数。
    pub indices: Vec<u32>,
}

impl Mesh {
    /// 校验顶点、索引范围和三角形数量后构造网格。
    pub fn new(vertices: Vec<Vertex3>, indices: Vec<u32>) -> Result<Self, Error> {
        validate_vertices(&vertices)?;
        validate_indices(&indices, vertices.len(), 3, 0)?;
        Ok(Self { vertices, indices })
    }
}

/// 一张 3D 场景：点、线和三角网格共享相机、背景与 z-buffer。
#[derive(Debug, Clone, PartialEq)]
pub struct Scene3D {
    /// 输出宽度（像素），必须大于 0。
    pub width: u16,
    /// 输出高度（像素），必须大于 0。
    pub height: u16,
    /// 观察相机。
    pub camera: Camera,
    /// 直通 RGBA8 背景色，默认不透明黑。
    pub background: Color,
    /// 点批次。
    pub points: Vec<PointBatch>,
    /// 线段批次。
    pub lines: Vec<LineBatch>,
    /// 三角网格。
    pub meshes: Vec<Mesh>,
}

impl Scene3D {
    /// 创建指定尺寸、相机和默认背景（不透明黑）的空场景。
    pub fn new(width: u16, height: u16, camera: Camera) -> Result<Self, Error> {
        pixels(width, height)?;
        Ok(Self {
            width,
            height,
            camera,
            background: [0, 0, 0, 255],
            points: Vec::new(),
            lines: Vec::new(),
            meshes: Vec::new(),
        })
    }

    /// 追加一个点批次。
    pub fn add_points(&mut self, batch: PointBatch) -> &mut Self {
        self.points.push(batch);
        self
    }

    /// 追加一个线段批次。
    pub fn add_lines(&mut self, batch: LineBatch) -> &mut Self {
        self.lines.push(batch);
        self
    }

    /// 追加一个三角网格。
    pub fn add_mesh(&mut self, mesh: Mesh) -> &mut Self {
        self.meshes.push(mesh);
        self
    }

    /// 用 CPU 光栅化生成新图像。
    pub fn render_cpu(&self) -> Result<Image, Error> {
        let mut image = Image::new(self.width, self.height, [0, 0, 0, 0])?;
        self.render_cpu_into(&mut image)?;
        Ok(image)
    }

    /// 把场景绘制进调用者提供的图像；图像尺寸必须与场景一致。
    pub fn render_cpu_into(&self, image: &mut Image) -> Result<(), Error> {
        let expected = bytes(self.width, self.height)?;
        if image.width != self.width || image.height != self.height || image.rgba.len() != expected
        {
            return Err(Error::Size);
        }
        self.validate()?;
        image.reset(self.background);
        crate::raster::render(self, image)
    }

    /// 先渲染 3D 场景，再把 [`Ui`] 的 2D 帧以 source-over 合成到最上层。
    ///
    /// `ui` 的视口尺寸必须与场景一致，否则返回 [`Error::Size`]。
    pub fn render_cpu_with_hud(&mut self, ui: &mut Ui) -> Result<Image, Error> {
        let mut image = self.render_cpu()?;
        let frame = ui.frame();
        if frame.width != self.width || frame.height != self.height {
            return Err(Error::Size);
        }
        let layer = trit_ui::rasterize(&frame).map_err(|error| match error {
            RasterError::Size => Error::Size,
            RasterError::TooLarge => Error::TooLarge,
        })?;
        image.composite_over(&layer)?;
        Ok(image)
    }

    pub(crate) fn validate(&self) -> Result<(), Error> {
        bytes(self.width, self.height)?;
        for batch in &self.points {
            validate_vertices(&batch.vertices)?;
        }
        for (index, batch) in self.lines.iter().enumerate() {
            validate_vertices(&batch.vertices)?;
            validate_indices(&batch.indices, batch.vertices.len(), 2, index)?;
        }
        for (index, mesh) in self.meshes.iter().enumerate() {
            validate_vertices(&mesh.vertices)?;
            validate_indices(&mesh.indices, mesh.vertices.len(), 3, index)?;
        }
        Ok(())
    }
}

fn validate_vertices(vertices: &[Vertex3]) -> Result<(), Error> {
    if vertices
        .iter()
        .all(|vertex| vertex.position.iter().all(|value| value.is_finite()))
    {
        Ok(())
    } else {
        Err(Error::NonFinite)
    }
}

fn validate_indices(
    indices: &[u32],
    vertex_count: usize,
    stride: usize,
    batch: usize,
) -> Result<(), Error> {
    if !indices.len().is_multiple_of(stride) {
        return Err(Error::Topology {
            len: indices.len(),
            stride,
        });
    }
    for &index in indices {
        if (index as usize) >= vertex_count {
            return Err(Error::IndexOutOfRange { batch, index });
        }
    }
    Ok(())
}
