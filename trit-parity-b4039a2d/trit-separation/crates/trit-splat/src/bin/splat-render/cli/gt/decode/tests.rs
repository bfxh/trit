//! GT PNG 颜色格式回归：灰度、灰度+alpha、RGBA 与调色板都必须解码成 RGB8，且不越界。

use std::fs::File;
use std::path::PathBuf;

use png::{BitDepth, ColorType, Encoder};

use super::decode_gt_rgb;

struct Temp(PathBuf);

impl Drop for Temp {
    fn drop(&mut self) {
        let _ = std::fs::remove_file(&self.0);
    }
}

fn png_file(tag: &str, color: ColorType, palette: Option<&[u8]>, data: &[u8]) -> Temp {
    let path = std::env::temp_dir().join(format!("trit-gt-{tag}-{}.png", std::process::id()));
    let mut enc = Encoder::new(File::create(&path).unwrap(), 2, 2);
    enc.set_color(color);
    enc.set_depth(BitDepth::Eight);
    if let Some(pal) = palette {
        enc.set_palette(pal);
    }
    let mut writer = enc.write_header().unwrap();
    writer.write_image_data(data).unwrap();
    drop(writer);
    Temp(path)
}

#[test]
fn grayscale_is_replicated_to_rgb() {
    let tmp = png_file("gray", ColorType::Grayscale, None, &[0, 64, 128, 255]);
    let f = decode_gt_rgb(&tmp.0).expect("灰度 GT 必须被接受");
    assert_eq!((f.width, f.height), (2, 2));
    assert_eq!(f.rgb, [0, 0, 0, 64, 64, 64, 128, 128, 128, 255, 255, 255]);
}

#[test]
fn grayscale_alpha_ignores_alpha() {
    let data = [10, 255, 20, 0, 30, 128, 40, 255];
    let tmp = png_file("graya", ColorType::GrayscaleAlpha, None, &data);
    let f = decode_gt_rgb(&tmp.0).expect("灰度+alpha GT 必须被接受");
    assert_eq!(f.rgb, [10, 10, 10, 20, 20, 20, 30, 30, 30, 40, 40, 40]);
}

#[test]
fn rgba_ignores_alpha() {
    let data = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16];
    let tmp = png_file("rgba", ColorType::Rgba, None, &data);
    let f = decode_gt_rgb(&tmp.0).expect("RGBA GT 必须被接受");
    assert_eq!(f.rgb, [1, 2, 3, 5, 6, 7, 9, 10, 11, 13, 14, 15]);
}

#[test]
fn indexed_uses_palette() {
    let pal = [255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 0];
    let tmp = png_file("idx", ColorType::Indexed, Some(&pal), &[0, 1, 2, 3]);
    let f = decode_gt_rgb(&tmp.0).expect("调色板 GT 必须被接受");
    assert_eq!(f.rgb, [255, 0, 0, 0, 255, 0, 0, 0, 255, 255, 255, 0]);
}
