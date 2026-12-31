use crate::Color;
use crate::ext::DataError;

/// 连续标量色图：一组按位置递增的直通 RGBA8 色标，段内线性插值。
#[derive(Debug, Clone, PartialEq)]
pub struct ColorMap {
    stops: Vec<(f64, Color)>,
}

impl ColorMap {
    /// 由 `(位置, 颜色)` 色标构造色图；位置必须有限、位于 `[0, 1]` 且严格递增。
    pub fn new(stops: Vec<(f64, Color)>) -> Result<Self, DataError> {
        if stops.len() < 2 {
            return Err(DataError::new("color map needs at least two stops"));
        }
        for pair in stops.windows(2) {
            if !pair[0].0.is_finite()
                || !pair[1].0.is_finite()
                || pair[0].0 < 0.0
                || pair[1].0 > 1.0
                || pair[0].0 >= pair[1].0
            {
                return Err(DataError::new(
                    "color map stops must be finite, increasing and inside [0, 1]",
                ));
            }
        }
        Ok(Self { stops })
    }

    /// 类似 Viridis 的连续色图（深紫 → 蓝绿 → 黄）。
    pub fn viridis() -> Self {
        Self::builtin(&[
            (0.0, [68, 1, 84, 255]),
            (0.25, [59, 82, 139, 255]),
            (0.5, [33, 145, 140, 255]),
            (0.75, [94, 201, 98, 255]),
            (1.0, [253, 231, 37, 255]),
        ])
    }

    /// 蓝-白-红的发散色图，适合显示正负偏差。
    pub fn coolwarm() -> Self {
        Self::builtin(&[
            (0.0, [59, 76, 192, 255]),
            (0.5, [221, 221, 221, 255]),
            (1.0, [180, 4, 38, 255]),
        ])
    }

    /// 黑到白的灰度色图。
    pub fn grayscale() -> Self {
        Self::builtin(&[(0.0, [0, 0, 0, 255]), (1.0, [255, 255, 255, 255])])
    }

    /// 在 `t` 处采样；`t` 会夹到 `[0, 1]`，NaN 按 0 处理。
    pub fn sample(&self, t: f64) -> Color {
        let t = if t.is_nan() { 0.0 } else { t.clamp(0.0, 1.0) };
        let first = self.stops[0];
        if t <= first.0 {
            return first.1;
        }
        for pair in self.stops.windows(2) {
            let (a_pos, a) = pair[0];
            let (b_pos, b) = pair[1];
            if t <= b_pos {
                let u = (t - a_pos) / (b_pos - a_pos);
                return [
                    lerp_channel(a[0], b[0], u),
                    lerp_channel(a[1], b[1], u),
                    lerp_channel(a[2], b[2], u),
                    lerp_channel(a[3], b[3], u),
                ];
            }
        }
        self.stops[self.stops.len() - 1].1
    }

    fn builtin(stops: &[(f64, Color)]) -> Self {
        Self {
            stops: stops.to_vec(),
        }
    }
}

fn lerp_channel(a: u8, b: u8, u: f64) -> u8 {
    (f64::from(a) + (f64::from(b) - f64::from(a)) * u).round() as u8
}
