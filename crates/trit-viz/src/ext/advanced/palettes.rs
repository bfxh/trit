use crate::ext::{ColorMap, DataError};

/// 内置科学色图预设。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ColorMapPreset {
    /// 类似 Viridis 的感知均匀色图。
    Viridis,
    /// 蓝-白-红的发散色图。
    Coolwarm,
    /// 黑到白的灰度色图。
    Grayscale,
    /// Plasma 色图。
    Plasma,
    /// Inferno 色图。
    Inferno,
    /// Magma 色图。
    Magma,
    /// Turbo 彩虹色图。
    Turbo,
}

impl ColorMapPreset {
    /// 构造对应色图。
    pub fn build(self) -> ColorMap {
        match self {
            Self::Viridis => ColorMap::viridis(),
            Self::Coolwarm => ColorMap::coolwarm(),
            Self::Grayscale => ColorMap::grayscale(),
            Self::Plasma => ColorMap::new(plasma_stops()).unwrap_or_else(|_| ColorMap::grayscale()),
            Self::Inferno => {
                ColorMap::new(inferno_stops()).unwrap_or_else(|_| ColorMap::grayscale())
            }
            Self::Magma => ColorMap::new(magma_stops()).unwrap_or_else(|_| ColorMap::grayscale()),
            Self::Turbo => ColorMap::new(turbo_stops()).unwrap_or_else(|_| ColorMap::grayscale()),
        }
    }

    /// 预设名称。
    pub fn name(self) -> &'static str {
        match self {
            Self::Viridis => "viridis",
            Self::Coolwarm => "coolwarm",
            Self::Grayscale => "grayscale",
            Self::Plasma => "plasma",
            Self::Inferno => "inferno",
            Self::Magma => "magma",
            Self::Turbo => "turbo",
        }
    }

    /// 列出全部内置预设。
    pub fn all() -> &'static [ColorMapPreset] {
        &[
            Self::Viridis,
            Self::Coolwarm,
            Self::Grayscale,
            Self::Plasma,
            Self::Inferno,
            Self::Magma,
            Self::Turbo,
        ]
    }
}

impl From<ColorMapPreset> for ColorMap {
    fn from(preset: ColorMapPreset) -> Self {
        preset.build()
    }
}

/// 按预设名称查找色图；未知名称返回错误。
pub fn color_map_from_name(name: &str) -> Result<ColorMap, DataError> {
    let normalized = name.trim().to_ascii_lowercase();
    ColorMapPreset::all()
        .iter()
        .copied()
        .find(|preset| preset.name() == normalized)
        .map(ColorMapPreset::build)
        .ok_or_else(|| DataError::new(format!("unknown color map {name:?}")))
}

fn plasma_stops() -> Vec<(f64, [u8; 4])> {
    vec![
        (0.0, [13, 8, 135, 255]),
        (0.125, [75, 3, 161, 255]),
        (0.25, [126, 3, 168, 255]),
        (0.375, [168, 34, 150, 255]),
        (0.5, [204, 71, 120, 255]),
        (0.625, [229, 107, 93, 255]),
        (0.75, [248, 149, 64, 255]),
        (0.875, [253, 195, 40, 255]),
        (1.0, [240, 249, 33, 255]),
    ]
}

fn inferno_stops() -> Vec<(f64, [u8; 4])> {
    vec![
        (0.0, [0, 0, 4, 255]),
        (0.125, [22, 11, 57, 255]),
        (0.25, [66, 10, 104, 255]),
        (0.375, [106, 23, 110, 255]),
        (0.5, [147, 38, 103, 255]),
        (0.625, [188, 55, 84, 255]),
        (0.75, [221, 81, 58, 255]),
        (0.875, [243, 120, 25, 255]),
        (1.0, [252, 255, 164, 255]),
    ]
}

fn magma_stops() -> Vec<(f64, [u8; 4])> {
    vec![
        (0.0, [0, 0, 4, 255]),
        (0.125, [20, 14, 54, 255]),
        (0.25, [59, 15, 112, 255]),
        (0.375, [100, 26, 128, 255]),
        (0.5, [140, 41, 129, 255]),
        (0.625, [183, 55, 121, 255]),
        (0.75, [222, 73, 104, 255]),
        (0.875, [249, 121, 94, 255]),
        (1.0, [252, 253, 191, 255]),
    ]
}

fn turbo_stops() -> Vec<(f64, [u8; 4])> {
    vec![
        (0.0, [48, 18, 59, 255]),
        (0.125, [65, 69, 171, 255]),
        (0.25, [70, 134, 251, 255]),
        (0.375, [39, 183, 236, 255]),
        (0.5, [26, 228, 182, 255]),
        (0.625, [75, 246, 110, 255]),
        (0.75, [163, 244, 39, 255]),
        (0.875, [233, 196, 36, 255]),
        (1.0, [122, 4, 3, 255]),
    ]
}
