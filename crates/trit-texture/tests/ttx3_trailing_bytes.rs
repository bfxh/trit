//! TTX3 文件尾残留字节必须在解析期拒绝（#720）。

use trit_texture::TextureError;
use trit_texture::ttx3::{LargeTexture, LevelPolicy, TILE_HEIGHT, TILE_WIDTH, Ttx3Archive};

fn single_level() -> Vec<u8> {
    let mut texture =
        LargeTexture::new(TILE_WIDTH, TILE_HEIGHT, &[LevelPolicy::Capacity]).expect("尺寸合法");
    let rgba: Vec<u8> = (0..TILE_WIDTH * TILE_HEIGHT * 4)
        .map(|index| (index % 251) as u8)
        .collect();
    texture.push_level_rgba(0, &rgba).expect("编码单级 RGBA");
    texture.to_bytes()
}

#[test]
fn trailing_bytes_after_last_level_are_rejected() {
    let mut bytes = single_level();
    bytes.extend(std::iter::repeat_n(0xAB, 4096));
    let error = Ttx3Archive::parse(&bytes).unwrap_err();
    assert!(
        matches!(error, TextureError::Ttx3Level { .. }),
        "尾部残留必须按级链错误拒绝，实得 {error:?}"
    );
}

#[test]
fn exact_file_still_parses() {
    let bytes = single_level();
    assert!(Ttx3Archive::parse(&bytes).is_ok());
}
