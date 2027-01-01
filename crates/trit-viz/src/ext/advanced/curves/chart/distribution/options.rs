use super::{BoxSeries, DistributionOrientation, ViolinSeries};

impl BoxSeries {
    /// 设置排布方向。
    pub fn with_orientation(mut self, orientation: DistributionOrientation) -> Self {
        self.orientation = orientation;
        self
    }

    /// 叠加半径至少为 1 的确定性散点。
    pub fn with_points(mut self, radius: u16) -> Self {
        self.show_points = true;
        self.point_radius = radius.max(1);
        self
    }
}

impl ViolinSeries {
    /// 设置排布方向。
    pub fn with_orientation(mut self, orientation: DistributionOrientation) -> Self {
        self.orientation = orientation;
        self
    }

    /// 叠加半径至少为 1 的确定性散点。
    pub fn with_points(mut self, radius: u16) -> Self {
        self.show_points = true;
        self.point_radius = radius.max(1);
        self
    }
}
