use super::super::Heatmap;
use super::ContourLayer;
use crate::{Color, DataError};

impl Heatmap {
    /// 追加一个等值线图层。
    pub fn with_contour(self, layer: ContourLayer) -> Self {
        self.with_layer(layer)
    }

    /// 用数值列表与颜色创建并追加等值线图层。
    pub fn with_contours(self, levels: Vec<f64>, color: Color) -> Result<Self, DataError> {
        Ok(self.with_contour(ContourLayer::new(levels, color)?))
    }
}
