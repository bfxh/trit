//! 逐颜色格式展开 RGB8；`src` 已按 `pixels * samples` 校验过长度。

use png::ColorType;

pub(super) fn expand(
    color: ColorType,
    palette: Option<&[u8]>,
    src: &[u8],
    out_len: usize,
) -> Result<Vec<u8>, String> {
    let mut rgb = vec![0u8; out_len];
    match color {
        ColorType::Rgb => rgb.copy_from_slice(src),
        ColorType::Rgba => {
            for (px, out) in src
                .as_chunks::<4>()
                .0
                .iter()
                .zip(rgb.as_chunks_mut::<3>().0)
            {
                out.copy_from_slice(&px[..3]);
            }
        }
        ColorType::Grayscale => {
            for (v, out) in src.iter().zip(rgb.as_chunks_mut::<3>().0) {
                out.fill(*v);
            }
        }
        ColorType::GrayscaleAlpha => {
            for (px, out) in src
                .as_chunks::<2>()
                .0
                .iter()
                .zip(rgb.as_chunks_mut::<3>().0)
            {
                out.fill(px[0]);
            }
        }
        ColorType::Indexed => {
            let pal = palette.ok_or("GT 调色板缺失")?;
            for (i, idx) in src.iter().enumerate() {
                let at = (*idx as usize) * 3;
                let p = pal
                    .get(at..at + 3)
                    .ok_or_else(|| format!("GT 调色板缺少索引 {idx}"))?;
                rgb[i * 3..i * 3 + 3].copy_from_slice(p);
            }
        }
    }
    Ok(rgb)
}
