use trit_viz::{Image, encode_gif};

struct DecodedFrame {
    delay_cs: u16,
    disposal: u8,
    transparent: Option<u8>,
    indices: Vec<u8>,
    clear_codes: u32,
}

struct DecodedGif {
    width: u16,
    height: u16,
    palette: Vec<[u8; 3]>,
    loop_count: Option<u16>,
    frames: Vec<DecodedFrame>,
}

fn read_u16(bytes: &[u8], pos: usize) -> u16 {
    u16::from_le_bytes([bytes[pos], bytes[pos + 1]])
}

fn read_sub_blocks(bytes: &[u8], pos: &mut usize) -> Vec<u8> {
    let mut data = Vec::new();
    loop {
        let len = bytes[*pos] as usize;
        *pos += 1;
        if len == 0 {
            return data;
        }
        data.extend_from_slice(&bytes[*pos..*pos + len]);
        *pos += len;
    }
}

fn read_code(data: &[u8], bit_pos: &mut usize, width: u8) -> u16 {
    let mut code = 0_u32;
    for bit in 0..usize::from(width) {
        let at = *bit_pos + bit;
        assert!(at / 8 < data.len(), "LZW stream ended before end code");
        code |= u32::from((data[at / 8] >> (at % 8)) & 1) << bit;
    }
    *bit_pos += usize::from(width);
    code as u16
}

fn lzw_decode(min_code_size: u8, data: &[u8], expected: usize) -> (Vec<u8>, u32) {
    assert_eq!(min_code_size, 8);
    let clear = 1_u16 << min_code_size;
    let end = clear + 1;
    let mut dictionary: Vec<Vec<u8>> = (0..clear).map(|value| vec![value as u8]).collect();
    dictionary.resize(usize::from(end) + 1, Vec::new());
    let mut code_width = min_code_size + 1;
    let mut bit_pos = 0_usize;
    let mut previous: Option<Vec<u8>> = None;
    let mut output = Vec::with_capacity(expected);
    let mut clears = 0_u32;
    loop {
        let code = read_code(data, &mut bit_pos, code_width);
        if code == clear {
            clears += 1;
            dictionary.truncate(usize::from(end) + 1);
            code_width = min_code_size + 1;
            previous = None;
            continue;
        }
        if code == end {
            break;
        }
        let entry =
            if usize::from(code) < dictionary.len() && !dictionary[usize::from(code)].is_empty() {
                dictionary[usize::from(code)].clone()
            } else {
                let previous = previous.as_ref().expect("code beyond dictionary");
                let mut entry = previous.clone();
                entry.push(previous[0]);
                entry
            };
        output.extend_from_slice(&entry);
        if let Some(previous) = previous.as_ref()
            && dictionary.len() < 4096
        {
            let mut next = previous.clone();
            next.push(entry[0]);
            dictionary.push(next);
            if dictionary.len() == (1 << code_width) && code_width < 12 {
                code_width += 1;
            }
        }
        previous = Some(entry);
    }
    assert_eq!(output.len(), expected);
    (output, clears)
}

fn decode_gif(bytes: &[u8]) -> DecodedGif {
    assert_eq!(&bytes[..6], b"GIF89a");
    let width = read_u16(bytes, 6);
    let height = read_u16(bytes, 8);
    let flags = bytes[10];
    assert_ne!(flags & 0x80, 0);
    let palette_len = 1_usize << ((flags & 7) + 1);
    let mut pos = 13;
    let mut palette = Vec::with_capacity(palette_len);
    for chunk in bytes[pos..pos + palette_len * 3].as_chunks::<3>().0 {
        palette.push([chunk[0], chunk[1], chunk[2]]);
    }
    pos += palette_len * 3;
    let mut frames = Vec::new();
    let mut loop_count = None;
    let mut pending_delay = None;
    let mut pending_disposal = 0;
    let mut pending_transparent = None;
    loop {
        match bytes[pos] {
            0x3B => break,
            0x21 => {
                let label = bytes[pos + 1];
                pos += 2;
                match label {
                    0xF9 => {
                        assert_eq!(bytes[pos], 4);
                        pos += 1;
                        let packed = bytes[pos];
                        pending_disposal = (packed >> 2) & 7;
                        pending_transparent = ((packed & 1) != 0).then(|| bytes[pos + 3]);
                        pending_delay = Some(read_u16(bytes, pos + 1));
                        pos += 4;
                        assert_eq!(bytes[pos], 0);
                        pos += 1;
                    }
                    0xFF => {
                        let app_len = bytes[pos] as usize;
                        pos += 1;
                        let app = &bytes[pos..pos + app_len];
                        pos += app_len;
                        let data = read_sub_blocks(bytes, &mut pos);
                        if app == b"NETSCAPE2.0" && data.len() >= 3 && data[0] == 1 {
                            loop_count = Some(read_u16(&data, 1));
                        }
                    }
                    _ => {
                        read_sub_blocks(bytes, &mut pos);
                    }
                }
            }
            0x2C => {
                pos += 1;
                assert_eq!(read_u16(bytes, pos), 0);
                assert_eq!(read_u16(bytes, pos + 2), 0);
                let frame_width = read_u16(bytes, pos + 4);
                let frame_height = read_u16(bytes, pos + 6);
                assert_eq!(bytes[pos + 8], 0);
                pos += 9;
                let min_code_size = bytes[pos];
                pos += 1;
                let compressed = read_sub_blocks(bytes, &mut pos);
                let (indices, clear_codes) = lzw_decode(
                    min_code_size,
                    &compressed,
                    usize::from(frame_width) * usize::from(frame_height),
                );
                frames.push(DecodedFrame {
                    delay_cs: pending_delay.take().expect("graphic control extension"),
                    disposal: pending_disposal,
                    transparent: pending_transparent.take(),
                    indices,
                    clear_codes,
                });
                pending_disposal = 0;
            }
            other => panic!("unexpected GIF block 0x{other:02x}"),
        }
    }
    assert_eq!(pos, bytes.len() - 1);
    DecodedGif {
        width,
        height,
        palette,
        loop_count,
        frames,
    }
}

fn solid(width: u16, height: u16, rgba: [u8; 4]) -> Image {
    Image {
        width,
        height,
        rgba: rgba.repeat(usize::from(width) * usize::from(height)),
    }
}

fn max_channel_error(actual: [u8; 3], expected: [u8; 3]) -> u8 {
    actual
        .iter()
        .zip(expected)
        .map(|(&a, e)| a.abs_diff(e))
        .max()
        .unwrap()
}

#[test]
fn gif_encodes_frames_with_loop_delay_and_disposal() {
    let frames = [
        solid(4, 3, [255, 0, 0, 255]),
        solid(4, 3, [0, 255, 0, 255]),
        solid(4, 3, [0, 0, 255, 255]),
    ];
    let bytes = encode_gif(&frames, 7).expect("GIF encoding");
    let gif = decode_gif(&bytes);
    assert_eq!((gif.width, gif.height), (4, 3));
    assert_eq!(gif.loop_count, Some(0));
    assert_eq!(gif.palette.len(), 256);
    assert_eq!(gif.frames.len(), 3);
    for (frame, expected) in gif
        .frames
        .iter()
        .zip([[255, 0, 0], [0, 255, 0], [0, 0, 255]])
    {
        assert_eq!(frame.delay_cs, 7);
        assert_eq!(frame.disposal, 2);
        assert_eq!(frame.transparent, None);
        assert_eq!(frame.indices.len(), 12);
        assert_eq!(gif.palette[frame.indices[0] as usize], expected);
        assert!(frame.indices.iter().all(|&index| index == frame.indices[0]));
        assert_eq!(frame.clear_codes, 1);
    }
}

#[test]
fn gif_marks_alpha_below_half_as_transparent() {
    let frame = Image {
        width: 4,
        height: 1,
        rgba: vec![
            255, 0, 0, 255, // opaque red
            200, 0, 0, 200, // premultiplied red at alpha 200
            50, 0, 0, 50, // below the alpha threshold: transparent
            100, 200, 50, 255,
        ],
    };
    let gif = decode_gif(&encode_gif(&[frame], 5).expect("GIF encoding"));
    let decoded = &gif.frames[0];
    assert_eq!(decoded.transparent, Some(0));
    assert_eq!(decoded.delay_cs, 5);
    assert_eq!(decoded.indices[2], 0);
    assert_ne!(decoded.indices[3], 0);
    assert_eq!(gif.palette[decoded.indices[0] as usize], [255, 0, 0]);
    assert_eq!(gif.palette[decoded.indices[1] as usize], [255, 0, 0]);
    assert_eq!(gif.palette[decoded.indices[3] as usize], [100, 200, 50]);
}

#[test]
fn gif_lzw_handles_long_gradients_and_resets_dictionary() {
    let width = 180_u16;
    let height = 120_u16;
    let mut rgba = Vec::with_capacity(usize::from(width) * usize::from(height) * 4);
    for y in 0..height {
        for x in 0..width {
            let r = (x * 255 / (width - 1)) as u8;
            let g = (y * 255 / (height - 1)) as u8;
            let b = ((x * 7 + y * 13) % 256) as u8;
            rgba.extend_from_slice(&[r, g, b, 255]);
        }
    }
    let frame = Image {
        width,
        height,
        rgba,
    };
    let gif = decode_gif(&encode_gif(std::slice::from_ref(&frame), 10).expect("GIF encoding"));
    let decoded = &gif.frames[0];
    assert_eq!(
        decoded.indices.len(),
        usize::from(width) * usize::from(height)
    );
    assert!(
        decoded.clear_codes >= 1,
        "long stream should reset the dictionary"
    );
    let mut total_error = 0_u32;
    let mut worst_error = 0_u8;
    for (pixel, &index) in frame.rgba.as_chunks::<4>().0.iter().zip(&decoded.indices) {
        let expected = [pixel[0], pixel[1], pixel[2]];
        let actual = gif.palette[index as usize];
        let error = max_channel_error(actual, expected);
        worst_error = worst_error.max(error);
        total_error += u32::from(error);
    }
    let mean_error = f64::from(total_error) / f64::from(decoded.indices.len() as u32);
    assert!(worst_error <= 48, "worst channel error was {worst_error}");
    assert!(mean_error < 24.0, "mean channel error was {mean_error}");
    let first = gif.palette[decoded.indices[0] as usize];
    let last = gif.palette[decoded.indices[decoded.indices.len() - 1] as usize];
    assert!(max_channel_error(first, [0, 0, 0]) <= 48);
    let last_blue = ((179 * 7 + 119 * 13) % 256) as u8;
    assert!(max_channel_error(last, [255, 255, last_blue]) <= 48);
}

#[test]
fn gif_rejects_invalid_frames() {
    assert!(encode_gif(&[], 10).is_err());
    let first = solid(2, 2, [10, 20, 30, 255]);
    let mismatched = solid(3, 2, [10, 20, 30, 255]);
    assert!(encode_gif(&[first.clone(), mismatched], 10).is_err());
    let short = Image {
        width: 2,
        height: 2,
        rgba: vec![0; 4],
    };
    assert!(encode_gif(&[short], 10).is_err());
    let empty = Image {
        width: 0,
        height: 1,
        rgba: Vec::new(),
    };
    assert!(encode_gif(&[empty], 10).is_err());
    let single = decode_gif(&encode_gif(&[first], 0).expect("single frame"));
    assert_eq!(single.frames.len(), 1);
    assert_eq!(single.frames[0].delay_cs, 0);
    assert_eq!(single.frames[0].transparent, None);
}
