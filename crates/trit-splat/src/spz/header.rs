//! SPZ 头部预检：在交给 `spz` 分配任何缓冲前限制点数/SH/版本。

use crate::SplatError;
use spz::PackedGaussiansHeader;
use std::io::Read;

/// 业务点数上限。超过即视为不可信资产：`spz` 会按 `num_points` 预分配
/// 多个 `Vec`，负数经 `as usize` 还会变成 `usize::MAX` 触发 capacity overflow。
const MAX_POINTS: i32 = 1_000_000;

/// 解压仅 16 字节头部并校验字段；不触碰 body。
pub(super) fn check(bytes: &[u8]) -> Result<(), SplatError> {
    let mut gz = flate2::read::GzDecoder::new(bytes);
    let mut raw = [0u8; 16];
    gz.read_exact(&mut raw)
        .map_err(|e| SplatError::Spz(format!("SPZ 头部读取失败: {e}")))?;
    let h = PackedGaussiansHeader::read_from(&mut &raw[..])
        .map_err(|e| SplatError::Spz(format!("SPZ 头部解析失败: {e}")))?;
    if h.magic != spz::consts::HEADER_MAGIC {
        return Err(SplatError::Spz("SPZ magic 不是 NGSP".into()));
    }
    if h.version != spz::consts::SUPPORTED_SPZ_VERSION {
        return Err(SplatError::Spz(format!(
            "SPZ 版本 {} 不支持（只支持 3）",
            h.version
        )));
    }
    if h.num_points <= 0 || h.num_points > MAX_POINTS {
        return Err(SplatError::Spz(format!(
            "SPZ num_points={} 超出 1..={MAX_POINTS}",
            h.num_points
        )));
    }
    if h.spherical_harmonics_degree > 3 {
        return Err(SplatError::Spz(format!(
            "SPZ SH degree={} 超出 0..=3",
            h.spherical_harmonics_degree
        )));
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    use flate2::{Compression, write::GzEncoder};
    use std::io::Write;

    fn gzip(num: i32, version: i32, sh: u8) -> Vec<u8> {
        let h = PackedGaussiansHeader {
            num_points: num,
            version,
            spherical_harmonics_degree: sh,
            ..PackedGaussiansHeader::default()
        };
        let mut raw = Vec::new();
        h.serialize_to(&mut raw).unwrap();
        let mut enc = GzEncoder::new(Vec::new(), Compression::default());
        enc.write_all(&raw).unwrap();
        enc.finish().unwrap()
    }

    #[test]
    fn rejects_negative_and_absurd_point_counts() {
        assert!(check(&gzip(-1, 3, 0)).is_err());
        assert!(check(&gzip(i32::MAX, 3, 0)).is_err());
        assert!(check(&gzip(MAX_POINTS + 1, 3, 0)).is_err());
    }

    #[test]
    fn rejects_bad_version_and_sh() {
        assert!(check(&gzip(1, 2, 0)).is_err());
        assert!(check(&gzip(1, 3, 4)).is_err());
    }

    #[test]
    fn accepts_valid_header() {
        assert!(check(&gzip(1, 3, 3)).is_ok());
    }
}
