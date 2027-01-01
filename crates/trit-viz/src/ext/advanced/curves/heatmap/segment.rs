use crate::Color;

pub(super) struct LayerSegment {
    pub(super) x0: f64,
    pub(super) y0: f64,
    pub(super) x1: f64,
    pub(super) y1: f64,
    pub(super) color: Color,
    pub(super) width: u16,
}
