use super::*;
use crate::convert::{rgba_to_ttx2, ttx2_to_rgba};

#[test]
fn png_ttx_png_roundtrip_through_real_files() {
    let dir = std::env::temp_dir().join("trit-texture-png-test");
    std::fs::create_dir_all(&dir).unwrap();
    let image = RgbaImage {
        width: 16,
        height: 16,
        rgba: (0..16 * 16 * 4).map(|i| (i % 251) as u8).collect(),
    };
    let png_path = dir.join("src.png");
    save_png_rgba(&png_path, &image).unwrap();
    assert_eq!(load_png_rgba(&png_path).unwrap(), image);

    let ttx_path = dir.join("out.ttx");
    std::fs::write(&ttx_path, rgba_to_ttx2(&image.rgba, 16, 16).unwrap()).unwrap();
    let back = ttx2_to_rgba(&std::fs::read(&ttx_path).unwrap()).unwrap();
    let back_png = dir.join("back.png");
    save_png_rgba(&back_png, &back).unwrap();
    // TTX 解码结果二次写读 PNG 无损。
    assert_eq!(load_png_rgba(&back_png).unwrap(), back);
}

#[test]
fn grayscale_png_expands_to_rgba() {
    let dir = std::env::temp_dir().join("trit-texture-gray-test");
    std::fs::create_dir_all(&dir).unwrap();
    let p = dir.join("gray.png");
    let file = File::create(&p).unwrap();
    let mut enc = png::Encoder::new(std::io::BufWriter::new(file), 4, 2);
    enc.set_color(png::ColorType::Grayscale);
    enc.set_depth(png::BitDepth::Eight);
    let mut w = enc.write_header().unwrap();
    w.write_image_data(&[0, 64, 128, 255, 10, 20, 30, 40])
        .unwrap();
    drop(w);
    let img = load_png_rgba(&p).unwrap();
    assert_eq!((img.width, img.height), (4, 2));
    assert_eq!(&img.rgba[0..4], &[0, 0, 0, 255]);
    assert_eq!(&img.rgba[4..8], &[64, 64, 64, 255]);
    assert_eq!(&img.rgba[28..32], &[40, 40, 40, 255]);
}

#[test]
fn huge_ihdr_is_rejected_before_allocation() {
    // 68 字节：IHDR 30000×30000 RGBA，IDAT 只压缩了一个像素。
    const HUGE_PNG: &[u8] = &[
        0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0x00, 0x00, 0x00, 0x0d, 0x49, 0x48, 0x44,
        0x52, 0x00, 0x00, 0x75, 0x30, 0x00, 0x00, 0x75, 0x30, 0x08, 0x06, 0x00, 0x00, 0x00, 0x66,
        0x27, 0xf8, 0xba, 0x00, 0x00, 0x00, 0x0b, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9c, 0x63, 0x60,
        0x00, 0x02, 0x00, 0x00, 0x05, 0x00, 0x01, 0x7a, 0x5e, 0xab, 0x3f, 0x00, 0x00, 0x00, 0x00,
        0x49, 0x45, 0x4e, 0x44, 0xae, 0x42, 0x60, 0x82,
    ];
    let dir = std::env::temp_dir().join("trit-texture-png-huge-test");
    std::fs::create_dir_all(&dir).unwrap();
    let p = dir.join("huge.png");
    std::fs::write(&p, HUGE_PNG).unwrap();
    let err = load_png_rgba(&p).unwrap_err().to_string();
    assert!(err.contains("超过上限"), "{err}");
}
