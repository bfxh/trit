use trit_viz::{Font, Image, TextAlign, TextStyle, draw_text, write_png};

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR"));
    let latin = Font::load(root.join("tests/fixtures/test_font.ttf"))?;
    let cjk = Font::load(root.join("tests/fixtures/test_cjk.ttf"))?;
    let mut image = Image::new(520, 300, [14, 18, 26, 255])?;
    let white = [236, 240, 248, 255];
    draw_text(
        &mut image,
        &latin,
        20,
        16,
        &TextStyle::new(30, white),
        "Trit-Viz 0123456789",
    );
    draw_text(
        &mut image,
        &latin,
        20,
        62,
        &TextStyle::new(20, [150, 210, 255, 255]),
        "ABCDEFGHIJKLM abcdefghijklm é μ °C α β",
    );
    draw_text(
        &mut image,
        &cjk,
        20,
        96,
        &TextStyle::new(28, [255, 214, 130, 255]),
        "中文测试绘图",
    );
    draw_text(
        &mut image,
        &latin,
        20,
        142,
        &TextStyle::new(15, white).with_wrap_width(300),
        "Greedy wrapping keeps whole words together and falls back to character breaks for long tokens.",
    );
    draw_text(
        &mut image,
        &latin,
        500,
        160,
        &TextStyle::new(18, [130, 240, 170, 255]).with_align(TextAlign::Right),
        "right aligned",
    );
    draw_text(
        &mut image,
        &latin,
        260,
        200,
        &TextStyle::new(18, [255, 160, 160, 255]).with_align(TextAlign::Center),
        "centered",
    );
    draw_text(
        &mut image,
        &latin,
        20,
        200,
        &TextStyle::new(15, [190, 200, 220, 255]),
        "line height\ncustom\nspacing",
    );
    if let Some(path) = std::env::args().nth(1) {
        write_png(&path, &image)?;
        println!("wrote {path}");
    }
    Ok(())
}
