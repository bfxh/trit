//! 最小渲染器：把 TTX 纹理按 UV 网格画成一张 RGBA 图（给 CLI 的 `render` 子命令用）。
//!
//! 存在的意义是**可视化对拍**：同一张纹理用不同采样口径（最近邻 / 双线性 / 三线性 /
//! 自动 LOD）渲出来，肉眼就能看出缩小时的走样与 mip 的作用。逻辑放库里，
//! 不塞进 bin——这样默认测试就能覆盖，不用开 `png` feature。

use crate::sample::{Rect, Sampler, Wrap, lod_from_derivatives};
use crate::ttx2::TtxDocument;
use crate::{
    BLOCK_HEIGHT, BLOCK_WIDTH, TRIT_BLOCK_BYTES, TRIT_PAYLOAD_BYTES, TRITS_PER_BLOCK,
    palette_from_endpoints, unpack_trits,
};
use trit_core::value::Ternary;

/// 采样口径。
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum SampleMode {
    /// 最近邻（只取第 0 级）——缩小一定走样，用来当对照。
    Nearest,
    /// 双线性（只取第 0 级）。
    Bilinear,
    /// 显式 LOD 的三线性。
    Trilinear(f32),
    /// 由屏幕空间导数自动选 LOD（光栅化器的默认）。
    Auto,
    /// 各向异性：沿长轴最多 `taps` 个三线性点平均（`sample_aniso`）。
    Aniso(u32),
}

/// 渲染参数。
#[derive(Clone, Copy, Debug)]
pub struct RenderOptions {
    /// 输出宽（像素）。
    pub width: usize,
    /// 输出高（像素）。
    pub height: usize,
    /// UV 缩放：1.0 = 整张纹理铺满；>1 = 平铺（配合 [`Wrap::Repeat`]）。
    pub tiles: f32,
    /// 采样口径。
    pub mode: SampleMode,
    /// 越界寻址。
    pub wrap: Wrap,
    /// 左半固定用最近邻、右半用 `mode`（并排对拍）。
    pub split: bool,
    /// 只用第 `level` 级（越界夹到最后一集）。
    pub level: usize,
    /// 叠加块边界网格（洋红），用来核对块尺寸/对齐。
    pub overlay_blocks: bool,
    /// 只渲染图集的某个子矩形（第 0 级纹素坐标）；`None` = 整张。
    pub atlas: Option<Rect>,
}

impl Default for RenderOptions {
    fn default() -> Self {
        Self {
            width: 256,
            height: 256,
            tiles: 1.0,
            mode: SampleMode::Auto,
            wrap: Wrap::Clamp,
            split: false,
            level: 0,
            overlay_blocks: false,
            atlas: None,
        }
    }
}

/// 把渲染参数摊平成逐像素的 `(u, v, lod)`——GPU 路径复用同一套公式，避免两边漂移。
///
/// 只有能用**三线性**表达的口径才返回 `Some`：`Nearest` 与 `split` 会返回 `None`
/// （它们不是单次三线性采样，GPU 侧要单独实现，不做静默近似）。
pub type SamplePlan = (usize, usize, Vec<(f32, f32, f32)>);

/// 输出像素数的统一校验：checked 乘法 + 同 crate 的纹理像素上限。
fn checked_pixels(width: usize, height: usize) -> Result<usize, String> {
    let pixels = width
        .checked_mul(height)
        .ok_or_else(|| "输出尺寸溢出".to_string())?;
    if pixels > crate::MAX_TEXTURE_PIXELS {
        return Err(format!(
            "输出 {pixels} 像素，超过上限 {}",
            crate::MAX_TEXTURE_PIXELS
        ));
    }
    Ok(pixels)
}

pub fn plan_points(doc: &TtxDocument, opts: &RenderOptions) -> Option<SamplePlan> {
    let levels = doc.levels()?;
    let base = levels.first()?;
    if opts.width == 0
        || opts.height == 0
        || opts.split
        || matches!(opts.mode, SampleMode::Nearest | SampleMode::Aniso(_))
    {
        return None;
    }
    let (w, h) = (opts.width, opts.height);
    let pixels = checked_pixels(w, h).ok()?;
    let (tiles, du, dv) = (opts.tiles, opts.tiles / w as f32, opts.tiles / h as f32);
    let mut points = Vec::with_capacity(pixels);
    for y in 0..h {
        let v = (y as f32 + 0.5) / h as f32 * tiles;
        for x in 0..w {
            let u = (x as f32 + 0.5) / w as f32 * tiles;
            let lod = match opts.mode {
                SampleMode::Auto => lod_from_derivatives(base.width, base.height, du, 0.0, 0.0, dv),
                SampleMode::Trilinear(lod) => lod,
                SampleMode::Bilinear => 0.0,
                SampleMode::Nearest | SampleMode::Aniso(_) => return None,
            };
            points.push((u, v, lod));
        }
    }
    Some((w, h, points))
}

/// 渲染结果：(宽, 高, RGBA 字节)。
pub fn render(doc: &TtxDocument, opts: &RenderOptions) -> Result<(usize, usize, Vec<u8>), String> {
    let levels = doc.levels().ok_or("不是纹理文档（kind=MOD），无法渲染")?;
    if levels.is_empty() {
        return Err("纹理没有 mip 级".into());
    }
    let level = opts.level.min(levels.len() - 1);
    let active = &levels[level];
    if opts.width == 0 || opts.height == 0 {
        return Err("输出宽高必须 > 0".into());
    }
    let (tiles, w, h) = (opts.tiles, opts.width, opts.height);
    // 屏幕空间导数：一个输出像素跨多少 uv
    let du = tiles / w as f32;
    let dv = tiles / h as f32;
    let _ = (du, dv);
    let pixels = checked_pixels(w, h)?;
    let bytes = pixels
        .checked_mul(4)
        .ok_or_else(|| "输出字节数溢出".to_string())?;
    let mut out = vec![0u8; bytes];
    let mut samplers: Vec<Sampler> = levels
        .iter()
        .enumerate()
        .map(|(index, tex)| {
            let mut sampler = Sampler::with_wrap(tex, opts.wrap);
            // 子矩形按级缩放（每级减半），否则高层 mip 会指到图集外
            sampler.set_rect(opts.atlas.map(|r| r.at_level(index as u32)));
            sampler
        })
        .collect();
    for y in 0..h {
        let v = (y as f32 + 0.5) / h as f32 * tiles;
        for x in 0..w {
            let u = (x as f32 + 0.5) / w as f32 * tiles;
            let use_nearest = opts.mode == SampleMode::Nearest || (opts.split && x * 2 < w);
            let mut pixel = if use_nearest {
                let px = (u * active.width as f32) as i64;
                let py = (v * active.height as f32) as i64;
                samplers[level].texel(px.max(0) as usize, py.max(0) as usize)
            } else {
                match opts.mode {
                    SampleMode::Nearest => unreachable!(),
                    SampleMode::Bilinear => samplers[level].sample_bilinear(u, v),
                    SampleMode::Trilinear(lod) => {
                        trilinear(&mut samplers, u, v, lod).unwrap_or([0, 0, 0, 255])
                    }
                    SampleMode::Auto => {
                        let lod =
                            lod_from_derivatives(active.width, active.height, du, 0.0, 0.0, dv);
                        trilinear(&mut samplers, u, v, lod).unwrap_or([0, 0, 0, 255])
                    }
                    SampleMode::Aniso(taps) => {
                        crate::sample::sample_aniso(doc, u, v, du, 0.0, 0.0, dv, taps, opts.wrap)
                            .unwrap_or([0, 0, 0, 255])
                    }
                }
            };
            if opts.overlay_blocks {
                let tx =
                    ((u * active.width as f32) as i64).rem_euclid(active.width as i64) as usize;
                let ty =
                    ((v * active.height as f32) as i64).rem_euclid(active.height as i64) as usize;
                if tx.is_multiple_of(BLOCK_WIDTH) || ty.is_multiple_of(BLOCK_HEIGHT) {
                    // 半透明洋红：边界要看清，但不能把内容压掉
                    for (c, target) in [255u16, 0, 255].iter().enumerate() {
                        pixel[c] = ((pixel[c] as u16 + target) / 2) as u8;
                    }
                }
            }
            let offset = (y * w + x) * 4;
            out[offset..offset + 4].copy_from_slice(&pixel);
        }
    }
    Ok((w, h, out))
}

/// 有状态采样器的三线性（复用各级的块缓存）。
fn trilinear(samplers: &mut [Sampler], u: f32, v: f32, lod: f32) -> Option<[u8; 4]> {
    if samplers.is_empty() {
        return None;
    }
    let last = (samplers.len() - 1) as f32;
    let lod = if lod.is_nan() {
        0.0
    } else {
        lod.clamp(0.0, last)
    };
    let l0 = lod.floor() as usize;
    let l1 = (l0 + 1).min(samplers.len() - 1);
    let t = lod - l0 as f32;
    let a = samplers[l0].sample_bilinear(u, v);
    if l1 == l0 || t <= 0.0 {
        return Some(a);
    }
    let b = samplers[l1].sample_bilinear(u, v);
    let mut out = [255u8; 4];
    for (c, slot) in out.iter_mut().enumerate().take(3) {
        *slot = (a[c] as f32)
            .mul_add(1.0 - t, b[c] as f32 * t)
            .round_ties_even()
            .clamp(0.0, 255.0) as u8;
    }
    Some(out)
}

/// 一级 mip 的账单。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct LevelStat {
    /// 级下标（0 = 最细）。
    pub level: usize,
    /// 宽（像素）。
    pub width: usize,
    /// 高（像素）。
    pub height: usize,
    /// 块数。
    pub blocks: usize,
    /// 该级块流字节数。
    pub bytes: usize,
    /// 同分辨率 RGBA 字节数。
    pub rgba_bytes: usize,
    /// 载荷里实际用掉的 trit 槽 / 总槽（基-3 打包粒度税）。
    pub payload_used: usize,
    /// 载荷总槽数。
    pub payload_slots: usize,
}

/// 逐级统计（不渲染，纯账单）。
pub fn level_stats(doc: &TtxDocument) -> Result<Vec<LevelStat>, String> {
    let levels = doc.levels().ok_or("不是纹理文档（kind=MOD），无 mip 级")?;
    let mut out = Vec::with_capacity(levels.len());
    for (level, tex) in levels.iter().enumerate() {
        let blocks = tex.blocks.len();
        out.push(LevelStat {
            level,
            width: tex.width,
            height: tex.height,
            blocks,
            bytes: blocks * TRIT_BLOCK_BYTES,
            rgba_bytes: tex.width * tex.height * 4,
            payload_used: TRITS_PER_BLOCK,
            payload_slots: TRIT_PAYLOAD_BYTES * 5,
        });
    }
    Ok(out)
}

/// 调色板跨度直方图：看压缩在**哪类块**上吃亏。
///
/// 跨度 = 块内两端点 `e0`/`e1` 解码后的 RGB 欧氏距离（0..≈441）。跨度大 ⇒ 块内颜色
/// 差异大 ⇒ 3 级调色板要么丢细节（只用 1 个索引）要么端点量化误差大。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PaletteHistogram {
    /// 8 个等宽区间：`[0,56)`、`[56,112)`、…、`[392,448]`。
    pub bins: [usize; 8],
    /// 块内实际用到 1 / 2 / 3 个索引的块数。
    pub index_usage: [usize; 3],
    /// 参与统计的块总数。
    pub blocks: usize,
}

/// 统计第 `level` 级的调色板跨度分布。
pub fn palette_histogram(doc: &TtxDocument, level: usize) -> Result<PaletteHistogram, String> {
    let levels = doc.levels().ok_or("不是纹理文档（kind=MOD），无块可统计")?;
    let tex = levels.get(level).ok_or("mip 级越界")?;
    let mut hist = PaletteHistogram {
        bins: [0; 8],
        index_usage: [0; 3],
        blocks: tex.blocks.len(),
    };
    for block in &tex.blocks {
        let e0 = u16::from_be_bytes([block[0], block[1]]);
        let e1 = u16::from_be_bytes([block[2], block[3]]);
        let palette = palette_from_endpoints(e0, e1);
        let (r0, g0, b0) = palette[0];
        let (r1, g1, b1) = palette[2];
        let dr = f32::from(r0) - f32::from(r1);
        let dg = f32::from(g0) - f32::from(g1);
        let db = f32::from(b0) - f32::from(b1);
        let spread = (dr * dr + dg * dg + db * db).sqrt();
        let bin = ((spread / 56.0) as usize).min(7);
        hist.bins[bin] += 1;

        let mut payload = [0u8; TRIT_PAYLOAD_BYTES];
        payload.copy_from_slice(&block[4..]);
        let trits = unpack_trits(&payload);
        let mut seen = [false; 3];
        for trit in trits.iter() {
            seen[match trit {
                Ternary::False => 0,
                Ternary::Unknown => 1,
                Ternary::True => 2,
            }] = true;
        }
        hist.index_usage[seen.iter().filter(|s| **s).count() - 1] += 1;
    }
    Ok(hist)
}

#[cfg(test)]
mod tests;
