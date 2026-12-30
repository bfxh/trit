use super::*;
use crate::convert::rgba_to_ttx2_mips;
use crate::ttx2::from_ttx2;

fn solid(width: usize, height: usize, rgb: [u8; 3]) -> TtxDocument {
    let mut px = vec![0u8; width * height * 4];
    for chunk in px.as_chunks_mut::<4>().0 {
        chunk[..3].copy_from_slice(&rgb);
        chunk[3] = 255;
    }
    let bytes = rgba_to_ttx2_mips(&px, width, height).expect("encode");
    from_ttx2(&bytes).expect("parse")
}

#[test]
fn solid_texture_renders_solid_in_every_mode() {
    let doc = solid(16, 16, [90, 140, 200]);
    // 期望值要取**解码后**的颜色：RGB565 端点会量化（90,140,200 → 90,142,206）
    let want = {
        let tex = &doc.levels().unwrap()[0];
        crate::sample::texel(tex, 0, 0)
    };
    for mode in [
        SampleMode::Nearest,
        SampleMode::Bilinear,
        SampleMode::Trilinear(0.0),
        SampleMode::Auto,
    ] {
        let opts = RenderOptions {
            width: 32,
            height: 32,
            tiles: 2.0,
            mode,
            wrap: Wrap::Repeat,
            ..RenderOptions::default()
        };
        let (w, h, rgba) = render(&doc, &opts).expect("render");
        assert_eq!((w, h), (32, 32));
        for (i, px) in rgba.as_chunks::<4>().0.iter().enumerate() {
            assert_eq!(
                [px[0], px[1], px[2], px[3]],
                want,
                "mode={mode:?} 第 {i} 个像素应为解码后的纯色"
            );
        }
    }
}

#[test]
fn split_keeps_geometry_and_alpha() {
    let doc = solid(16, 16, [10, 20, 30]);
    let opts = RenderOptions {
        width: 40,
        height: 24,
        tiles: 1.0,
        mode: SampleMode::Auto,
        wrap: Wrap::Clamp,
        split: true,
        ..RenderOptions::default()
    };
    let (w, h, rgba) = render(&doc, &opts).expect("render");
    assert_eq!(w * h * 4, rgba.len());
    assert!(rgba.as_chunks::<4>().0.iter().all(|p| p[3] == 255));
}

#[test]
fn overlay_marks_only_block_boundaries() {
    let doc = solid(16, 16, [90, 140, 200]);
    let want = {
        let tex = &doc.levels().unwrap()[0];
        crate::sample::texel(tex, 1, 1)
    };
    let opts = RenderOptions {
        width: 16,
        height: 16,
        tiles: 1.0,
        mode: SampleMode::Nearest,
        wrap: Wrap::Clamp,
        split: false,
        level: 0,
        overlay_blocks: true,
        ..RenderOptions::default()
    };
    let (_, _, rgba) = render(&doc, &opts).expect("render");
    let pixels: Vec<[u8; 4]> = rgba
        .as_chunks::<4>()
        .0
        .iter()
        .map(|p| [p[0], p[1], p[2], p[3]])
        .collect();
    // 1:1 渲染时，(1,1) 不在块边界上 ⇒ 原样
    assert_eq!(pixels[20 + 1], want);
    // (0,0) 在块边界上 ⇒ 与洋红半混：R/B 抬升、G 压低
    let corner = pixels[0];
    assert!(
        corner[0] > corner[1] && corner[2] > corner[1],
        "边界应为品红偏色：{corner:?}"
    );
    assert_ne!(corner, want);
    assert!(pixels.contains(&want), "块内部的像素不应被覆盖");
}

#[test]
fn level_stats_accounting() {
    let doc = solid(16, 16, [1, 2, 3]);
    let stats = level_stats(&doc).expect("stats");
    assert!(stats.len() >= 2, "mip 链应有多级");
    assert_eq!(stats[0].level, 0);
    assert_eq!((stats[0].width, stats[0].height), (16, 16));
    assert_eq!(
        stats[0].blocks,
        (16 / crate::BLOCK_WIDTH) * (16 / crate::BLOCK_HEIGHT)
    );
    assert_eq!(stats[0].bytes, stats[0].blocks * crate::TRIT_BLOCK_BYTES);
    assert_eq!(stats[0].rgba_bytes, 16 * 16 * 4);
    assert_eq!(stats[0].payload_used, crate::TRITS_PER_BLOCK);
    assert_eq!(stats[0].payload_slots, crate::TRIT_PAYLOAD_BYTES * 5);
    // 每级都在严格变小
    for pair in stats.windows(2) {
        assert!(pair[1].width <= pair[0].width && pair[1].height <= pair[0].height);
        assert!(pair[1].bytes < pair[0].bytes);
    }
}

#[test]
fn histogram_flat_blocks_use_one_index() {
    let doc = solid(16, 16, [40, 80, 120]);
    let hist = palette_histogram(&doc, 0).expect("hist");
    assert_eq!(
        hist.blocks,
        (16 / crate::BLOCK_WIDTH) * (16 / crate::BLOCK_HEIGHT)
    );
    assert_eq!(hist.bins[0], hist.blocks, "纯色块跨度应落在最低档");
    assert_eq!(
        hist.index_usage,
        [hist.blocks, 0, 0],
        "纯色块只该用一个索引"
    );
}

#[test]
fn histogram_gradient_blocks_span_and_use_three() {
    // 水平渐变：每块内 4 级灰度 ⇒ 跨度大、且 3 个索引都会用到
    let (w, h) = (16usize, 16usize);
    let mut px = vec![0u8; w * h * 4];
    for y in 0..h {
        for x in 0..w {
            let o = (y * w + x) * 4;
            let c = (x * 16) as u8;
            px[o] = c;
            px[o + 1] = c;
            px[o + 2] = c;
            px[o + 3] = 255;
        }
    }
    let bytes = rgba_to_ttx2_mips(&px, w, h).expect("encode");
    let doc = from_ttx2(&bytes).expect("parse");
    let hist = palette_histogram(&doc, 0).expect("hist");
    // 块宽 8、渐变步长 16 ⇒ 每块跨度 ≈96·√3 ≈ 166，落在高档而不是零跨度档
    assert_eq!(hist.bins[0], 0, "渐变块不该落在零跨度档：{:?}", hist.bins);
    assert_eq!(
        hist.bins.iter().sum::<usize>(),
        hist.blocks,
        "所有块都要入箱"
    );
    assert!(
        hist.bins.iter().skip(1).any(|&n| n > 0),
        "应有块落在非零跨度档：{:?}",
        hist.bins
    );
    assert!(
        hist.index_usage[2] > 0,
        "应有块用满 3 个索引：{:?}",
        hist.index_usage
    );
}

#[test]
fn rejects_model_documents() {
    let layer = crate::ttx2::TritModelLayer::new(&[vec![0i8; 4]], &[0i8]).expect("layer");
    let doc = TtxDocument::Model(crate::ttx2::TritModel::new(vec![layer]).expect("model"));
    let err = render(&doc, &RenderOptions::default()).unwrap_err();
    assert!(err.contains("kind=MOD"));
}

#[test]
fn render_rejects_size_overflow() {
    let doc = solid(16, 16, [1, 2, 3]);
    let opts = RenderOptions {
        width: usize::MAX / 2 + 1,
        height: 2,
        ..RenderOptions::default()
    };
    let err = render(&doc, &opts).unwrap_err();
    assert!(err.contains("溢出"), "应拒绝溢出尺寸：{err}");
}

#[test]
fn render_rejects_over_pixel_cap() {
    let doc = solid(16, 16, [1, 2, 3]);
    let opts = RenderOptions {
        width: 100_000,
        height: 100_000,
        ..RenderOptions::default()
    };
    let err = render(&doc, &opts).unwrap_err();
    assert!(err.contains("超过上限"), "应拒绝超限尺寸：{err}");
}

#[test]
fn plan_points_rejects_oversized_output() {
    let doc = solid(16, 16, [1, 2, 3]);
    let opts = RenderOptions {
        width: usize::MAX / 2 + 1,
        height: 2,
        ..RenderOptions::default()
    };
    assert!(plan_points(&doc, &opts).is_none());
}
