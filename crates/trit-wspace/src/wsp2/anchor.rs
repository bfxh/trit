//! WSP2 索引与源文件的布局锚定（R67）。
//!
//! 区间几何只保证层内段长自洽，若不锚定到文件头/层头/校验和尾部，伪造索引
//! 可把 WSP2 头或校验和字节当成 scales/trits 解码。这里把首层起点钉到 7，
//! 要求层头长恰为 8（v1）或 9（v2）、层间首尾相接、末层终点等于 `len - 8`，
//! 并在读源文件前逐层核对真实层头的 `rows/cols/flags`。

use std::io::{Read, Seek, SeekFrom};

use crate::error::{Error, Result};

use super::bytes::read_u32;
use super::index::BlockIndex;

/// 结构锚定：首层、层头长度、层间连续与尾部校验和。
pub(super) fn check_layout(index: &BlockIndex) -> Result<()> {
    if index.source_bytes < 8 {
        return Err(Error::Wire("索引源文件太短，无法容纳 WSP2 校验和".into()));
    }
    let Some(first) = index.layers.first() else {
        return Err(Error::Wire("索引 layers 为空".into()));
    };
    if first.layer_offset != 7 {
        return Err(Error::Wire(format!(
            "索引首层起点 {} 未对齐 WSP2 文件头 7",
            first.layer_offset
        )));
    }
    let mut prev_end: Option<usize> = None;
    for info in &index.layers {
        let header = info
            .scales_offset
            .checked_sub(info.layer_offset)
            .ok_or_else(|| Error::Wire(format!("索引层 {} 层头长度下溢", info.index)))?;
        if header != 8 && header != 9 {
            return Err(Error::Wire(format!(
                "索引层 {} 层头长度 {header} 不合法（应为 8 或 9）",
                info.index
            )));
        }
        if let Some(prev) = prev_end
            && info.layer_offset != prev
        {
            return Err(Error::Wire(format!(
                "索引层 {} 起点 {} 与前层终点 {prev} 不相接",
                info.index, info.layer_offset
            )));
        }
        prev_end = Some(info.end_offset);
    }
    let want_end = index.source_bytes - 8;
    if prev_end != Some(want_end) {
        return Err(Error::Wire(format!(
            "索引末层终点 {:?} 未对齐校验和起点 {want_end}",
            prev_end
        )));
    }
    Ok(())
}

/// 内存源文件锚定：头、逐层真实层头与索引必须一致。
pub(super) fn check_source_header(bytes: &[u8], index: &BlockIndex) -> Result<()> {
    if bytes.len() < 7 || &bytes[..4] != b"WSP2" {
        return Err(Error::Wire("WSP2 magic 或头长度不符".into()));
    }
    let version = bytes[4];
    if version != 1 && version != 2 {
        return Err(Error::Wire(format!("WSP2 版本 {version} 不受支持")));
    }
    let nlayers = usize::from(u16::from_le_bytes([bytes[5], bytes[6]]));
    if nlayers != index.layers.len() {
        return Err(Error::Wire(format!(
            "WSP2 层数 {nlayers} 与索引 {} 不符",
            index.layers.len()
        )));
    }
    let payload_end = bytes
        .len()
        .checked_sub(8)
        .ok_or_else(|| Error::Wire("WSP2 太短".into()))?;
    let mut pos = 7usize;
    for info in &index.layers {
        if info.layer_offset != pos {
            return Err(Error::Wire(format!(
                "索引层 {} 起点 {} 与文件中的 {pos} 不符",
                info.index, info.layer_offset
            )));
        }
        let rows = usize::try_from(read_u32(bytes, &mut pos)?)
            .map_err(|_| Error::Wire("WSP2 行数超出 usize".into()))?;
        let cols = usize::try_from(read_u32(bytes, &mut pos)?)
            .map_err(|_| Error::Wire("WSP2 列数超出 usize".into()))?;
        let flags = if version == 2 {
            let value = *bytes
                .get(pos)
                .ok_or_else(|| Error::Wire("WSP2 层头坐标截断".into()))?;
            pos += 1;
            value
        } else {
            0
        };
        if flags & !1 != 0 {
            return Err(Error::Wire(format!("WSP2 flags {flags:#04x} 含未知位")));
        }
        if rows != info.rows || cols != info.cols || (flags & 1 != 0) != info.has_bias_f32 {
            return Err(Error::Wire(format!(
                "索引层 {} 的 rows/cols/flags 与源文件层头不符",
                info.index
            )));
        }
        if info.scales_offset != pos {
            return Err(Error::Wire(format!(
                "索引层 {} 的 scales_offset {} 与层头后 {} 不符",
                info.index, info.scales_offset, pos
            )));
        }
        pos = info.end_offset;
    }
    if pos != payload_end {
        return Err(Error::Wire(format!(
            "索引层终点 {pos} 与校验和起点 {payload_end} 不符"
        )));
    }
    Ok(())
}

/// 流式源文件锚定：只 seek/read 文件头与各层层头。
pub(super) fn check_source_header_io<R: Read + Seek>(
    reader: &mut R,
    index: &BlockIndex,
) -> Result<()> {
    let mut head = [0u8; 7];
    read_at(reader, 0, &mut head)?;
    if &head[..4] != b"WSP2" {
        return Err(Error::Wire("WSP2 magic 不符".into()));
    }
    let version = head[4];
    if version != 1 && version != 2 {
        return Err(Error::Wire(format!("WSP2 版本 {version} 不受支持")));
    }
    let nlayers = usize::from(u16::from_le_bytes([head[5], head[6]]));
    if nlayers != index.layers.len() {
        return Err(Error::Wire(format!(
            "WSP2 层数 {nlayers} 与索引 {} 不符",
            index.layers.len()
        )));
    }
    let mut pos = 7usize;
    for info in &index.layers {
        if info.layer_offset != pos {
            return Err(Error::Wire(format!(
                "索引层 {} 起点 {} 与文件中应有的 {pos} 不符",
                info.index, info.layer_offset
            )));
        }
        let header_len = info
            .scales_offset
            .checked_sub(info.layer_offset)
            .ok_or_else(|| Error::Wire("索引层头长度下溢".into()))?;
        let expected_len = if version == 2 { 9 } else { 8 };
        if header_len != expected_len {
            return Err(Error::Wire(format!(
                "索引层 {} 层头长度 {header_len} 与 WSP2 v{version} 不符",
                info.index
            )));
        }
        let mut header = [0u8; 9];
        read_at(reader, info.layer_offset, &mut header[..header_len])?;
        let rows = usize::try_from(u32::from_le_bytes(header[0..4].try_into().expect("4")))
            .map_err(|_| Error::Wire("WSP2 行数超出 usize".into()))?;
        let cols = usize::try_from(u32::from_le_bytes(header[4..8].try_into().expect("4")))
            .map_err(|_| Error::Wire("WSP2 列数超出 usize".into()))?;
        let flags = if version == 2 { header[8] } else { 0 };
        if flags & !1 != 0 {
            return Err(Error::Wire(format!("WSP2 flags {flags:#04x} 含未知位")));
        }
        if rows != info.rows || cols != info.cols || (flags & 1 != 0) != info.has_bias_f32 {
            return Err(Error::Wire(format!(
                "索引层 {} 的 rows/cols/flags 与源文件层头不符",
                info.index
            )));
        }
        pos = info.end_offset;
    }
    let payload_end = index
        .source_bytes
        .checked_sub(8)
        .ok_or_else(|| Error::Wire("WSP2 太短".into()))?;
    if pos != payload_end {
        return Err(Error::Wire(format!(
            "索引层终点 {pos} 与校验和起点 {payload_end} 不符"
        )));
    }
    Ok(())
}

fn read_at<R: Read + Seek>(reader: &mut R, offset: usize, buffer: &mut [u8]) -> Result<()> {
    let start = u64::try_from(offset).map_err(|_| Error::Wire("WSP2 偏移超出 u64".into()))?;
    reader
        .seek(SeekFrom::Start(start))
        .map_err(|error| Error::Wire(format!("seek 到 {offset} 失败：{error}")))?;
    reader
        .read_exact(buffer)
        .map_err(|error| Error::Wire(format!("读 WSP2 头失败：{error}")))
}
