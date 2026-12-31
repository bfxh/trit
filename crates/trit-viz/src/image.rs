use crate::error::{Error, bytes};
use trit_ui::Color;

/// 行主序预乘 RGBA8 图像，与 [`trit_ui::rasterize`] 的输出格式相同。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Image {
    /// 图像宽度。
    pub width: u16,
    /// 图像高度。
    pub height: u16,
    /// 长度为 `width × height × 4` 的预乘 RGBA8 像素。
    pub rgba: Vec<u8>,
}

impl Image {
    /// 分配一张以 `background` 填充的图像。背景先按直通 RGBA8 转为预乘。
    pub fn new(width: u16, height: u16, background: Color) -> Result<Self, Error> {
        let size = bytes(width, height)?;
        let mut rgba = Vec::new();
        rgba.try_reserve_exact(size).map_err(|_| Error::TooLarge)?;
        rgba.resize(size, 0);
        let mut image = Self {
            width,
            height,
            rgba,
        };
        image.reset(background);
        Ok(image)
    }

    /// 把另一张同尺寸的预乘 RGBA8 图层 source-over 到当前图像之上。
    pub fn composite_over(&mut self, layer: &[u8]) -> Result<(), Error> {
        let expected = bytes(self.width, self.height)?;
        if self.rgba.len() != expected || layer.len() != expected {
            return Err(Error::Size);
        }
        let rgba = self.rgba.as_chunks_mut::<4>().0;
        let source = layer.as_chunks::<4>().0;
        for (dst, src) in rgba.iter_mut().zip(source) {
            let src_a = u32::from(src[3]);
            let keep = 255 - src_a;
            for (d, s) in dst.iter_mut().zip(src.iter().take(3)) {
                *d = (u32::from(*s) + scale_255(u32::from(*d), keep)).min(255) as u8;
            }
            dst[3] = (src_a + scale_255(u32::from(dst[3]), keep)).min(255) as u8;
        }
        Ok(())
    }

    /// 读取坐标为 `(x, y)` 的预乘 RGBA8 像素；越界返回 `None`。
    pub fn pixel(&self, x: u16, y: u16) -> Option<Color> {
        if x >= self.width || y >= self.height {
            return None;
        }
        let offset = 4 * (usize::from(y) * usize::from(self.width) + usize::from(x));
        let slice = self.rgba.get(offset..offset + 4)?;
        Some([slice[0], slice[1], slice[2], slice[3]])
    }

    pub(crate) fn reset(&mut self, background: Color) {
        let premultiplied = premultiply(background);
        for pixel in self.rgba.as_chunks_mut::<4>().0 {
            pixel.copy_from_slice(&premultiplied);
        }
    }
}

pub(crate) fn premultiply(color: Color) -> Color {
    let alpha = u32::from(color[3]);
    [
        scale_255(u32::from(color[0]), alpha) as u8,
        scale_255(u32::from(color[1]), alpha) as u8,
        scale_255(u32::from(color[2]), alpha) as u8,
        color[3],
    ]
}

fn scale_255(value: u32, factor: u32) -> u32 {
    (value * factor + 127) / 255
}
