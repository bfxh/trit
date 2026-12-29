use trit_ui::Frame;

use crate::ext::overlay::composite_frame;
use crate::{Error, Image, Scene3D};

/// 光栅化抗锯齿模式。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub enum Antialias {
    /// 单采样，像素中心命中；与旧版逐位一致。
    #[default]
    None,
    /// 2×2 超采样后按预乘 RGBA 做箱式下采样。
    Supersample2,
}

/// 渲染质量选项：抗锯齿、背面剔除与显示列表叠加。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct RenderOptions {
    /// 抗锯齿模式。
    pub antialias: Antialias,
    /// 是否按顶点逆时针绕序剔除背面三角形（默认关闭）。
    pub cull_backfaces: bool,
}

impl Default for RenderOptions {
    fn default() -> Self {
        Self {
            antialias: Antialias::None,
            cull_backfaces: false,
        }
    }
}

impl RenderOptions {
    /// 默认选项：无抗锯齿、不剔除背面。
    pub fn new() -> Self {
        Self::default()
    }

    /// 设置抗锯齿模式。
    pub fn with_antialias(mut self, antialias: Antialias) -> Self {
        self.antialias = antialias;
        self
    }

    /// 设置是否做背面剔除。
    pub fn with_backface_culling(mut self, enabled: bool) -> Self {
        self.cull_backfaces = enabled;
        self
    }

    /// 按选项渲染到新图像。
    pub fn render(&self, scene: &Scene3D) -> Result<Image, Error> {
        let mut image = Image::new(scene.width, scene.height, [0, 0, 0, 0])?;
        self.render_into(scene, &mut image)?;
        Ok(image)
    }

    /// 按选项渲染到调用者提供的图像；尺寸必须与场景一致。
    pub fn render_into(&self, scene: &Scene3D, image: &mut Image) -> Result<(), Error> {
        if image.width != scene.width || image.height != scene.height {
            return Err(Error::Size);
        }
        let expected = crate::error::bytes(scene.width, scene.height)?;
        if image.rgba.len() != expected {
            return Err(Error::Size);
        }
        scene.validate()?;
        image.reset(scene.background);
        match self.antialias {
            Antialias::None => {
                crate::raster::render_with(scene, image, 1, self.cull_backfaces)?;
            }
            Antialias::Supersample2 => {
                let width = scene.width.checked_mul(2).ok_or(Error::TooLarge)?;
                let height = scene.height.checked_mul(2).ok_or(Error::TooLarge)?;
                let mut high = Image::new(width, height, scene.background)?;
                crate::raster::render_with(scene, &mut high, 2, self.cull_backfaces)?;
                downsample(&high, image);
            }
        }
        Ok(())
    }

    /// 渲染 3D 场景后叠加一张同尺寸的 `trit-ui` 显示列表。
    pub fn render_with_frame(&self, scene: &Scene3D, frame: &Frame) -> Result<Image, Error> {
        let mut image = self.render(scene)?;
        composite_frame(&mut image, frame)?;
        Ok(image)
    }
}

fn downsample(high: &Image, low: &mut Image) {
    let width = usize::from(low.width);
    let height = usize::from(low.height);
    let high_width = usize::from(high.width);
    for y in 0..height {
        for x in 0..width {
            let mut sum = [0_u32; 4];
            for dy in 0..2 {
                for dx in 0..2 {
                    let offset = 4 * ((2 * y + dy) * high_width + (2 * x + dx));
                    for (channel, total) in sum.iter_mut().enumerate() {
                        *total += u32::from(high.rgba[offset + channel]);
                    }
                }
            }
            let offset = 4 * (y * width + x);
            for (channel, total) in sum.iter().enumerate() {
                low.rgba[offset + channel] = ((total + 2) / 4) as u8;
            }
        }
    }
}
