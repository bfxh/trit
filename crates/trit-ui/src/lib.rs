#![doc = include_str!("../README.md")]
#![forbid(unsafe_code)]
#![deny(missing_docs)]
mod fixed;
pub mod number;
pub use fixed::Q16;
pub mod gpu;
mod raster;
pub use raster::{RasterError, rasterize, rasterize_into};
/// 直通 RGBA8，光栅输出才使用预乘 alpha。
pub type Color = [u8; 4];

/// 左闭右开、上闭下开的像素矩形。
#[derive(Debug, Copy, Clone, Default, PartialEq, Eq)]
pub struct Rect {
    /// 左边界。
    pub x: i32,
    /// 上边界。
    pub y: i32,
    /// 宽。
    pub w: u16,
    /// 高。
    pub h: u16,
}

impl Rect {
    /// 创建矩形。
    pub const fn new(x: i32, y: i32, w: u16, h: u16) -> Self {
        Self { x, y, w, h }
    }

    /// 是否包含指定像素。
    pub fn contains(self, x: i32, y: i32) -> bool {
        x >= self.x
            && y >= self.y
            && x.abs_diff(self.x) < self.w.into()
            && y.abs_diff(self.y) < self.h.into()
    }

    /// 至少一边长度为零。
    pub fn empty(self) -> bool {
        self.w == 0 || self.h == 0
    }

    /// 两矩形的交。使用宽中间值，允许最右边缘超出 i32。
    pub fn intersect(self, other: Self) -> Self {
        fn axis(a: i32, b: i32, la: u16, lb: u16) -> (i32, u16) {
            let start = a.max(b);
            let end = (i64::from(a) + i64::from(la)).min(i64::from(b) + i64::from(lb));
            (start, (end - i64::from(start)).max(0) as u16)
        }
        let (x, w) = axis(self.x, other.x, self.w, other.w);
        let (y, h) = axis(self.y, other.y, self.h, other.h);
        Self { x, y, w, h }
    }

    pub(crate) fn inset(self, n: u16) -> Self {
        let dx = n.min(self.w / 2);
        let dy = n.min(self.h / 2);
        let both = n.saturating_mul(2);
        Self::new(
            self.x.saturating_add(dx.into()),
            self.y.saturating_add(dy.into()),
            self.w.saturating_sub(both),
            self.h.saturating_sub(both),
        )
    }
}

/// 显示列表的采样方式。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Kind {
    /// 圆角实心矩形。
    Solid,
    /// 3×5 字形掩码。
    Glyph,
}

/// CPU 与 GPU 共用的唯一绘制单元。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Quad {
    /// 原始矩形，裁剪不改变采样坐标。
    pub bounds: Rect,
    /// 继承的矩形裁剪。
    pub clip: Rect,
    /// 未预乘颜色。
    pub color: Color,
    /// 圆角半径，渲染时限制在短边的一半。
    pub radius: u16,
    /// 采样方式。
    pub kind: Kind,
    /// 低 15 位为行主序字形，左上角是位 0。其余位无损保留。
    pub mask: u64,
}

impl Quad {
    /// 创建实心矩形。
    pub fn solid(bounds: Rect, clip: Rect, color: Color, radius: u16) -> Self {
        Self {
            bounds,
            clip,
            color,
            radius,
            kind: Kind::Solid,
            mask: 0,
        }
    }

    /// 创建填满矩形的单个字形。
    pub fn glyph(bounds: Rect, clip: Rect, color: Color, mask: u64) -> Self {
        Self {
            bounds,
            clip,
            color,
            mask,
            kind: Kind::Glyph,
            radius: 0,
        }
    }
}

/// 从后向前按画家顺序叠加的显示列表。背景初始透明。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Frame {
    /// 输出宽度。
    pub width: u16,
    /// 输出高度。
    pub height: u16,
    /// 依次绘制的矩形。
    pub quads: Vec<Quad>,
}

impl Frame {
    /// 空帧。
    pub fn new(width: u16, height: u16) -> Self {
        Self {
            width,
            height,
            quads: Vec::new(),
        }
    }
    /// 视口裁剪区域。
    pub fn viewport(&self) -> Rect {
        Rect::new(0, 0, self.width, self.height)
    }
}
pub mod font;
pub mod scene;
mod style;
mod ui;
pub use style::{Align, Direction, Justify, Palette, Style};
pub use ui::{Accessible, Event, EventKind, Input, Key, Node, NodeId, Role, State, Ui};
