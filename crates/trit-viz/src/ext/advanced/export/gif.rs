use std::collections::HashMap;
use std::path::Path;

use trit_fsguard::save;

use super::png::unpremultiply;
use crate::Image;
use crate::ext::DataError;

const TRANSPARENT: u8 = 0;
const MAX_PALETTE: usize = 255;

/// 把一组同尺寸预乘 RGBA8 帧编码为无限循环的 GIF89a 动画。
///
/// GIF 使用全局调色板：最多 255 种不透明颜色，`alpha < 128` 的像素编码为透明索引 0；
/// 其余像素先还原为直通 RGB，再通过中位切分量化到调色板。`delay_cs` 为每帧延迟，
/// 单位为百分之一秒。
pub fn encode_gif(frames: &[Image], delay_cs: u16) -> Result<Vec<u8>, DataError> {
    let Some(first) = frames.first() else {
        return Err(DataError::new("GIF needs at least one frame"));
    };
    let width = first.width;
    let height = first.height;
    if width == 0 || height == 0 {
        return Err(DataError::new("GIF dimensions must be non-zero"));
    }
    let pixels = usize::from(width)
        .checked_mul(usize::from(height))
        .ok_or_else(|| DataError::new("GIF dimensions overflow"))?;
    let expected = pixels
        .checked_mul(4)
        .ok_or_else(|| DataError::new("GIF frame size overflows"))?;
    for frame in frames {
        if frame.width != width || frame.height != height {
            return Err(DataError::new("GIF frames must share the same dimensions"));
        }
        if frame.rgba.len() != expected {
            return Err(DataError::new(
                "GIF frame buffer length does not match dimensions",
            ));
        }
    }
    let palette = build_palette(frames);
    let mut quantizer = Quantizer::new(palette);
    let mut out = Vec::new();
    out.extend_from_slice(b"GIF89a");
    out.extend_from_slice(&width.to_le_bytes());
    out.extend_from_slice(&height.to_le_bytes());
    out.extend_from_slice(&[0xF7, 0, 0]);
    write_color_table(&mut out, &quantizer.palette);
    out.extend_from_slice(&[0x21, 0xFF, 0x0B]);
    out.extend_from_slice(b"NETSCAPE2.0");
    out.extend_from_slice(&[0x03, 0x01, 0x00, 0x00, 0x00]);
    for frame in frames {
        let (indexed, transparent) = index_frame(frame, &mut quantizer)?;
        write_frame(&mut out, &indexed, width, height, delay_cs, transparent);
    }
    out.push(0x3B);
    Ok(out)
}

/// 把一组帧写成无限循环的 GIF 动画文件。
pub fn write_gif(path: impl AsRef<Path>, frames: &[Image], delay_cs: u16) -> Result<(), DataError> {
    let path = path.as_ref();
    let bytes = encode_gif(frames, delay_cs)?;
    save::write(path, bytes, "输出文件").map_err(DataError::new)
}

#[derive(Debug, Clone, Copy)]
struct ColorEntry {
    r: u8,
    g: u8,
    b: u8,
    count: u64,
}

fn build_palette(frames: &[Image]) -> Vec<[u8; 3]> {
    let mut histogram: HashMap<u32, u64> = HashMap::new();
    for frame in frames {
        for pixel in frame.rgba.as_chunks::<4>().0 {
            if pixel[3] < 128 {
                continue;
            }
            let straight = unpremultiply(*pixel);
            let key =
                u32::from(straight[0]) << 16 | u32::from(straight[1]) << 8 | u32::from(straight[2]);
            *histogram.entry(key).or_insert(0) += 1;
        }
    }
    let mut entries: Vec<ColorEntry> = histogram
        .into_iter()
        .map(|(key, count)| ColorEntry {
            r: (key >> 16) as u8,
            g: (key >> 8) as u8,
            b: key as u8,
            count,
        })
        .collect();
    if entries.is_empty() {
        return Vec::new();
    }
    entries.sort_unstable_by_key(|entry| (entry.r, entry.g, entry.b));
    let mut boxes = vec![entries];
    while boxes.len() < MAX_PALETTE {
        let Some(best) = best_box(&boxes) else {
            break;
        };
        let mut entries = boxes[best].clone();
        let channel = widest_channel(&entries);
        entries.sort_unstable_by_key(|entry| match channel {
            0 => entry.r,
            1 => entry.g,
            _ => entry.b,
        });
        let total: u64 = entries.iter().map(|entry| entry.count).sum();
        let mut accumulated = 0_u64;
        let mut split = 1;
        for (index, entry) in entries.iter().enumerate() {
            accumulated += entry.count;
            if accumulated * 2 >= total {
                split = (index + 1).clamp(1, entries.len() - 1);
                break;
            }
        }
        let right = entries.split_off(split);
        boxes[best] = entries;
        boxes.push(right);
    }
    boxes.iter().map(|entries| average_color(entries)).collect()
}

fn best_box(boxes: &[Vec<ColorEntry>]) -> Option<usize> {
    boxes
        .iter()
        .enumerate()
        .filter(|(_, entries)| entries.len() > 1)
        .max_by_key(|(_, entries)| box_priority(entries))
        .map(|(index, _)| index)
}

fn box_priority(entries: &[ColorEntry]) -> u64 {
    let range = u64::from(widest_range(entries));
    let count: u64 = entries.iter().map(|entry| entry.count).sum();
    range * range * count
}

fn widest_range(entries: &[ColorEntry]) -> u8 {
    let (mut min_r, mut max_r) = (u8::MAX, 0_u8);
    let (mut min_g, mut max_g) = (u8::MAX, 0_u8);
    let (mut min_b, mut max_b) = (u8::MAX, 0_u8);
    for entry in entries {
        min_r = min_r.min(entry.r);
        max_r = max_r.max(entry.r);
        min_g = min_g.min(entry.g);
        max_g = max_g.max(entry.g);
        min_b = min_b.min(entry.b);
        max_b = max_b.max(entry.b);
    }
    (max_r - min_r).max(max_g - min_g).max(max_b - min_b)
}

fn widest_channel(entries: &[ColorEntry]) -> u8 {
    let (mut min_r, mut max_r) = (u8::MAX, 0_u8);
    let (mut min_g, mut max_g) = (u8::MAX, 0_u8);
    let (mut min_b, mut max_b) = (u8::MAX, 0_u8);
    for entry in entries {
        min_r = min_r.min(entry.r);
        max_r = max_r.max(entry.r);
        min_g = min_g.min(entry.g);
        max_g = max_g.max(entry.g);
        min_b = min_b.min(entry.b);
        max_b = max_b.max(entry.b);
    }
    let red = max_r - min_r;
    let green = max_g - min_g;
    let blue = max_b - min_b;
    if red >= green && red >= blue {
        0
    } else if green >= blue {
        1
    } else {
        2
    }
}

fn average_color(entries: &[ColorEntry]) -> [u8; 3] {
    let mut total = 0_u64;
    let mut sums = [0_u64; 3];
    for entry in entries {
        total += entry.count;
        sums[0] += u64::from(entry.r) * entry.count;
        sums[1] += u64::from(entry.g) * entry.count;
        sums[2] += u64::from(entry.b) * entry.count;
    }
    if total == 0 {
        return [0, 0, 0];
    }
    [
        (sums[0] / total) as u8,
        (sums[1] / total) as u8,
        (sums[2] / total) as u8,
    ]
}

struct Quantizer {
    palette: Vec<[u8; 3]>,
    cache: HashMap<u32, u8>,
}

impl Quantizer {
    fn new(palette: Vec<[u8; 3]>) -> Self {
        Self {
            palette,
            cache: HashMap::new(),
        }
    }

    fn index(&mut self, color: [u8; 3]) -> u8 {
        let key = u32::from(color[0]) << 16 | u32::from(color[1]) << 8 | u32::from(color[2]);
        if let Some(&cached) = self.cache.get(&key) {
            return cached;
        }
        if self.palette.is_empty() {
            return TRANSPARENT;
        }
        let mut best = 0_usize;
        let mut best_distance = u32::MAX;
        for (index, palette_color) in self.palette.iter().enumerate() {
            let dr = i32::from(color[0]) - i32::from(palette_color[0]);
            let dg = i32::from(color[1]) - i32::from(palette_color[1]);
            let db = i32::from(color[2]) - i32::from(palette_color[2]);
            let distance = (2 * dr * dr + 4 * dg * dg + 3 * db * db) as u32;
            if distance < best_distance {
                best_distance = distance;
                best = index;
                if distance == 0 {
                    break;
                }
            }
        }
        let index = (best + 1) as u8;
        self.cache.insert(key, index);
        index
    }
}

fn index_frame(frame: &Image, quantizer: &mut Quantizer) -> Result<(Vec<u8>, bool), DataError> {
    let pixels = usize::from(frame.width) * usize::from(frame.height);
    let mut indexed = Vec::new();
    indexed
        .try_reserve_exact(pixels)
        .map_err(|_| DataError::new("cannot allocate GIF frame buffer"))?;
    let mut transparent = false;
    for pixel in frame.rgba.as_chunks::<4>().0 {
        if pixel[3] < 128 {
            transparent = true;
            indexed.push(TRANSPARENT);
            continue;
        }
        let straight = unpremultiply(*pixel);
        indexed.push(quantizer.index([straight[0], straight[1], straight[2]]));
    }
    Ok((indexed, transparent))
}

fn write_color_table(out: &mut Vec<u8>, palette: &[[u8; 3]]) {
    out.extend_from_slice(&[0, 0, 0]);
    for color in palette {
        out.extend_from_slice(color);
    }
    let remaining = 256_usize.saturating_sub(1 + palette.len());
    out.resize(out.len() + remaining * 3, 0);
}

fn write_frame(
    out: &mut Vec<u8>,
    indexed: &[u8],
    width: u16,
    height: u16,
    delay_cs: u16,
    transparent: bool,
) {
    let packed = 0x08 | u8::from(transparent);
    out.extend_from_slice(&[0x21, 0xF9, 0x04, packed]);
    out.extend_from_slice(&delay_cs.to_le_bytes());
    out.extend_from_slice(&[TRANSPARENT, 0x00]);
    out.push(0x2C);
    out.extend_from_slice(&[0, 0, 0, 0]);
    out.extend_from_slice(&width.to_le_bytes());
    out.extend_from_slice(&height.to_le_bytes());
    out.push(0);
    write_lzw(out, indexed);
}

struct BitWriter {
    bytes: Vec<u8>,
    bits: u32,
    bit_count: u32,
}

impl BitWriter {
    fn new() -> Self {
        Self {
            bytes: Vec::new(),
            bits: 0,
            bit_count: 0,
        }
    }

    fn write(&mut self, code: u16, width: u8) {
        self.bits |= u32::from(code) << self.bit_count;
        self.bit_count += u32::from(width);
        while self.bit_count >= 8 {
            self.bytes.push((self.bits & 0xFF) as u8);
            self.bits >>= 8;
            self.bit_count -= 8;
        }
    }

    fn finish(mut self) -> Vec<u8> {
        if self.bit_count > 0 {
            self.bytes.push((self.bits & 0xFF) as u8);
        }
        self.bytes
    }
}

fn write_lzw(out: &mut Vec<u8>, indices: &[u8]) {
    const CLEAR: u16 = 256;
    const END: u16 = 257;
    out.push(8);
    let mut writer = BitWriter::new();
    let mut dictionary: HashMap<u32, u16> = HashMap::with_capacity(4096);
    let mut next_code = END + 1;
    let mut code_width = 9_u8;
    writer.write(CLEAR, code_width);
    let Some(&first) = indices.first() else {
        writer.write(END, code_width);
        write_sub_blocks(out, &writer.finish());
        return;
    };
    let mut current = u16::from(first);
    for &pixel in &indices[1..] {
        let key = (u32::from(current) << 8) | u32::from(pixel);
        if let Some(&code) = dictionary.get(&key) {
            current = code;
            continue;
        }
        writer.write(current, code_width);
        if next_code < 4096 {
            dictionary.insert(key, next_code);
            next_code += 1;
            if next_code > (1_u16 << code_width) && code_width < 12 {
                code_width += 1;
            }
        } else {
            writer.write(CLEAR, code_width);
            dictionary.clear();
            next_code = END + 1;
            code_width = 9;
        }
        current = u16::from(pixel);
    }
    writer.write(current, code_width);
    writer.write(END, code_width);
    write_sub_blocks(out, &writer.finish());
}

fn write_sub_blocks(out: &mut Vec<u8>, bytes: &[u8]) {
    for chunk in bytes.chunks(255) {
        out.push(chunk.len() as u8);
        out.extend_from_slice(chunk);
    }
    out.push(0);
}
