//! 每个实例七个 u32，编解码只依赖标准库。
use crate::{
    Frame, Kind, Quad, Rect,
    number::{pack_word, unpack_word},
};

/// 每个实例的 u32 数，28 字节，无填充。
pub const STRIDE: usize = 7;

const POSITION: [u32; 3] = [40000, 40000, 2];
const EXTENT: [u32; 3] = [4096, 4096, 256];
const CHANNELS: [u32; 4] = [256; 4];
const PAIR: [u32; 2] = [65536; 2];

/// 小端传输时，将每个数按 to_le_bytes 展开。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Stream {
    /// 低半字是宽，高半字是高。
    pub viewport: u32,
    /// 不含头部的连续实例。
    pub words: Vec<u32>,
}

/// 不可表示或损坏的实例。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Error {
    /// 字数不是七的倍数。
    Length,
    /// 字段超出基数表，参数为实例下标和字段名。
    Range(usize, &'static str),
    /// 位置字使用了保留码，参数为实例下标。
    InvalidWord(usize),
    /// 实例数或缓冲区大小超过设备限制。
    DeviceLimit,
}

impl std::fmt::Display for Error {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "invalid UI stream ({self:?})")
    }
}
impl std::error::Error for Error {}

fn biased(value: i32, base: u32, index: usize, field: &'static str) -> Result<u32, Error> {
    let digit = i64::from(value) + i64::from(base / 2);
    if !(0..i64::from(base)).contains(&digit) {
        return Err(Error::Range(index, field));
    }
    Ok(digit as u32)
}

fn pair(a: u16, b: u16) -> u32 {
    pack_word(&[a.into(), b.into()], &PAIR).expect("two 16-bit fields")
}

/// 校验坐标、尺寸、半径和裁剪后打包，任何越界都不截断。
pub fn encode(frame: &Frame) -> Result<Stream, Error> {
    let mut stream = Stream {
        viewport: 0,
        words: Vec::with_capacity(frame.quads.len().saturating_mul(STRIDE)),
    };
    encode_into(frame, &mut stream)?;
    Ok(stream)
}

/// 把帧编码进可复用流；成功后覆盖旧内容并保留 `words` 容量。
pub fn encode_into(frame: &Frame, stream: &mut Stream) -> Result<(), Error> {
    stream.viewport = pair(frame.width, frame.height);
    stream.words.clear();
    stream
        .words
        .reserve(frame.quads.len().saturating_mul(STRIDE));
    for (i, q) in frame.quads.iter().enumerate() {
        let (b, c) = (q.bounds, q.clip);
        let x = biased(b.x, POSITION[0], i, "x")?;
        let y = biased(b.y, POSITION[1], i, "y")?;
        let cx = biased(c.x, PAIR[0], i, "clip.x")?;
        let cy = biased(c.y, PAIR[1], i, "clip.y")?;
        let kind = u32::from(q.kind == Kind::Glyph);
        let size = [u32::from(b.w), u32::from(b.h), u32::from(q.radius)];
        for ((value, base), field) in size
            .into_iter()
            .zip(EXTENT)
            .zip(["width", "height", "radius"])
        {
            if value >= base {
                return Err(Error::Range(i, field));
            }
        }
        stream.words.extend([
            pack_word(&[x, y, kind], &POSITION).expect("checked position"),
            pack_word(&size, &EXTENT).expect("checked extent"),
            pack_word(&q.color.map(u32::from), &CHANNELS).expect("RGBA8"),
            q.mask as u32,
            (q.mask >> 32) as u32,
            pack_word(&[cx, cy], &PAIR).expect("checked clip"),
            pair(c.w, c.h),
        ]);
    }
    Ok(())
}

fn split(word: u32) -> [u16; 2] {
    unpack_word(word, PAIR)
        .expect("full u32 range")
        .map(|v| v as u16)
}

/// 还原唯一的显示列表，拒绝残缺实例和保留码。
pub fn decode(stream: &Stream) -> Result<Frame, Error> {
    if !stream.words.len().is_multiple_of(STRIDE) {
        return Err(Error::Length);
    }
    let [width, height] = split(stream.viewport);
    let mut frame = Frame::new(width, height);
    for (i, w) in stream.words.as_chunks::<STRIDE>().0.iter().enumerate() {
        let [x, y, k] = unpack_word(w[0], POSITION).map_err(|_| Error::InvalidWord(i))?;
        let [bw, bh, radius] = unpack_word(w[1], EXTENT).expect("full u32 range");
        let color = unpack_word(w[2], CHANNELS)
            .expect("full u32 range")
            .map(|v| v as u8);
        let [cx, cy] = split(w[5]);
        let [cw, ch] = split(w[6]);
        frame.quads.push(Quad {
            bounds: Rect::new(x as i32 - 20000, y as i32 - 20000, bw as u16, bh as u16),
            clip: Rect::new(i32::from(cx) - 32768, i32::from(cy) - 32768, cw, ch),
            kind: if k == 0 { Kind::Solid } else { Kind::Glyph },
            radius: radius as u16,
            color,
            mask: u64::from(w[3]) | (u64::from(w[4]) << 32),
        });
    }
    Ok(frame)
}
