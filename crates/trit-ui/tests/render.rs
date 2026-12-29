use naga::{
    ShaderStage,
    valid::{Capabilities, ValidationFlags, Validator},
};
use trit_ui::{
    Color, Frame, Kind, Quad, RasterError, Rect,
    gpu::{self, Error, STRIDE, WGSL, decode, encode},
    rasterize, rasterize_into,
};

fn pixel(data: &[u8], width: usize, x: usize, y: usize) -> Color {
    let i = 4 * (y * width + x);
    data[i..i + 4].try_into().unwrap()
}

#[test]
fn half_open_intersection_and_overflow() {
    let r = Rect::new(-4, 2, 9, 6);
    assert!(r.contains(-4, 2));
    assert!(r.contains(4, 7));
    assert!(!r.contains(5, 2));
    assert!(!r.contains(4, 8));
    assert_eq!(r.intersect(Rect::new(0, 0, 8, 4)), Rect::new(0, 2, 5, 2));
    let max = Rect::new(i32::MAX, i32::MAX, u16::MAX, 5);
    assert_eq!(max.intersect(max), max);
    assert!(!max.contains(i32::MIN, i32::MIN));
    assert!(r.intersect(max).empty());
}

#[test]
fn source_over_is_premultiplied_and_deterministic() {
    let mut f = Frame::new(3, 1);
    let v = f.viewport();
    f.quads.push(Quad::solid(v, v, [255, 0, 0, 128], 0));
    f.quads
        .push(Quad::solid(Rect::new(1, 0, 1, 1), v, [0, 0, 255, 128], 0));
    f.quads.push(Quad::solid(v, v, [0, 255, 0, 0], 0));
    let mut buf = [255; 12];
    rasterize_into(&f, &mut buf).unwrap();
    assert_eq!(buf, [128, 0, 0, 128, 64, 0, 128, 192, 128, 0, 0, 128]);
    assert_eq!(rasterize(&f).unwrap(), buf);
    assert_eq!(rasterize_into(&f, &mut buf[..8]), Err(RasterError::Size));
    assert_eq!(
        rasterize(&Frame::new(u16::MAX, u16::MAX)),
        Err(RasterError::TooLarge)
    );
    assert!(rasterize(&Frame::new(0, 1)).unwrap().is_empty());
}

#[test]
fn centers_rounding_and_clipped_glyph() {
    let mut f = Frame::new(9, 5);
    f.quads.push(Quad::solid(
        Rect::new(0, 0, 5, 5),
        f.viewport(),
        [255; 4],
        999,
    ));
    f.quads.push(Quad::glyph(
        Rect::new(4, 0, 6, 5),
        Rect::new(5, 1, 4, 4),
        [255; 4],
        1 | (1 << 3) | (1 << 7) | (1 << 14),
    ));
    let bytes = rasterize(&f).unwrap();
    let rows = [".###.", "#####", "#####", "#####", ".###."];
    for (y, line) in rows.iter().enumerate() {
        for (x, ch) in line.bytes().enumerate().take(5) {
            assert_eq!(pixel(&bytes, 9, x, y)[3] == 255, ch == b'#');
        }
    }
    for y in 0..5 {
        for x in 5..9 {
            assert_eq!(
                pixel(&bytes, 9, x, y)[3] > 0,
                matches!((x, y), (5, 1) | (6 | 7, 2) | (8, 4))
            );
        }
    }
    let mut tiny = Frame::new(1, 1);
    tiny.quads.push(Quad::glyph(
        tiny.viewport(),
        tiny.viewport(),
        [255; 4],
        1 << 7,
    ));
    assert_eq!(rasterize(&tiny).unwrap(), vec![255; 4]);
}

#[test]
fn seven_word_lean_fixture() {
    let mut frame = Frame::new(64, 32);
    frame.quads.push(Quad {
        bounds: Rect::new(-2, 3, 9, 15),
        clip: Rect::new(-1, 1, 11, 17),
        color: [17, 34, 51, 68],
        radius: 2,
        kind: Kind::Glyph,
        mask: 0xfedc_ba98_7654_3210,
    });
    let stream = encode(&frame).unwrap();
    assert_eq!(stream.viewport, 0x0020_0040);
    assert_eq!(
        stream.words,
        [
            2400139998, 33615881, 0x44332211, 0x76543210, 0xfedcba98, 2147581951, 1114123
        ]
    );
    assert_eq!(decode(&stream).unwrap(), frame);
}

#[test]
fn display_list_round_trip_and_bytes() {
    let mut f = Frame::new(91, 71);
    let mut state = 0x1234_5678_u32;
    let mut random = || {
        state = state.wrapping_mul(1664525).wrapping_add(1013904223);
        state
    };
    for i in 0..750 {
        let mut rect = || {
            Rect::new(
                (random() % 112) as i32 - 24,
                (random() % 95) as i32 - 20,
                (random() % 75) as u16,
                (random() % 57) as u16,
            )
        };
        f.quads.push(Quad {
            bounds: rect(),
            clip: rect(),
            color: random().to_le_bytes(),
            radius: (random() % 25) as u16,
            kind: if i % 3 == 0 { Kind::Glyph } else { Kind::Solid },
            mask: (u64::from(random()) << 32) | u64::from(random()),
        });
    }
    for (x, y) in [(-20000, 19999), (19999, -20000), (19999, 19999)] {
        f.quads.push(Quad {
            bounds: Rect::new(x, y, 4095, 4095),
            clip: Rect::new(-32768, 32767, 65535, 65535),
            color: [255; 4],
            radius: 255,
            kind: Kind::Glyph,
            mask: u64::MAX,
        });
    }
    let stream = encode(&f).unwrap();
    assert_eq!(stream.words.len(), STRIDE * f.quads.len());
    let back = decode(&stream).unwrap();
    assert_eq!(back, f);
    let pixels = rasterize(&f).unwrap();
    assert!(pixels.iter().any(|&b| b != 0));
    assert_eq!(rasterize(&back).unwrap(), pixels);
    let empty = Frame::new(65535, 0);
    assert_eq!(decode(&encode(&empty).unwrap()).unwrap(), empty);
}

#[test]
fn invalid_stream_and_bounds() {
    let mut frame = Frame::new(5, 5);
    let q = Quad::solid(frame.viewport(), frame.viewport(), [255; 4], 2);
    frame.quads = vec![q, q];
    let mut stream = encode(&frame).unwrap();
    stream.words[STRIDE] = 3_200_000_000;
    assert_eq!(decode(&stream), Err(Error::InvalidWord(1)));
    stream.words.pop();
    assert_eq!(decode(&stream), Err(Error::Length));
    for (bounds, field) in [
        (Rect::new(-20001, 0, 0, 0), "x"),
        (Rect::new(20000, 0, 0, 0), "x"),
        (Rect::new(0, i32::MIN, 0, 0), "y"),
        (Rect::new(0, i32::MAX, 0, 0), "y"),
        (Rect::new(0, 0, 4096, 1), "width"),
        (Rect::new(0, 0, 1, 4096), "height"),
    ] {
        frame.quads[1] = Quad { bounds, ..q };
        assert_eq!(encode(&frame), Err(Error::Range(1, field)));
    }
    frame.quads[1] = Quad { radius: 256, ..q };
    assert_eq!(encode(&frame), Err(Error::Range(1, "radius")));
    frame.quads[1] = Quad {
        clip: Rect::new(-32769, 0, 1, 1),
        ..q
    };
    assert_eq!(encode(&frame), Err(Error::Range(1, "clip.x")));
    frame.quads[1] = Quad {
        clip: Rect::new(0, 32768, 1, 1),
        ..q
    };
    assert_eq!(encode(&frame), Err(Error::Range(1, "clip.y")));
}

#[test]
fn shader_has_both_stages_and_validates_offline() {
    let module =
        naga::front::wgsl::parse_str(WGSL).unwrap_or_else(|e| panic!("{}", e.emit_to_string(WGSL)));
    Validator::new(ValidationFlags::all(), Capabilities::empty())
        .validate(&module)
        .unwrap();
    let stages: Vec<_> = module
        .entry_points
        .iter()
        .map(|e| (e.name.as_str(), e.stage))
        .collect();
    assert_eq!(
        stages,
        [
            ("vs_main", ShaderStage::Vertex),
            ("fs_main", ShaderStage::Fragment)
        ]
    );
    assert_eq!(gpu::STRIDE, 7);
}
