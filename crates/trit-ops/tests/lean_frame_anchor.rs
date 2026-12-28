//! `trit-ops::frame` 的代码级锚点：把公开 `encode_line` / `decode_line`
//! 的 tag 解析、线格式长度、畸形行拒绝、Golay/Hamming 单错自愈与 Golay
//! 同块双错拒绝，同 `FrameSpec` / `FrameRefines` 模型对拍。

use trit_ops::gf3::{add, from_digit};
use trit_ops::{decode_line, encode_line, FrameCode, FrameReject, FrameResult, Trytes};

fn hex_encode(bytes: &[u8]) -> String {
    const HEX: &[u8; 16] = b"0123456789abcdef";
    let mut out = String::with_capacity(bytes.len() * 2);
    for &b in bytes {
        out.push(HEX[(b >> 4) as usize] as char);
        out.push(HEX[(b & 0x0f) as usize] as char);
    }
    out
}

fn hex_digit(c: u8) -> Option<u8> {
    match c {
        b'0'..=b'9' => Some(c - b'0'),
        b'a'..=b'f' => Some(c - b'a' + 10),
        b'A'..=b'F' => Some(c - b'A' + 10),
        _ => None,
    }
}

fn hex_decode(s: &str) -> Option<Vec<u8>> {
    let bytes = s.as_bytes();
    if bytes.len() % 2 != 0 {
        return None;
    }
    let mut out = Vec::with_capacity(bytes.len() / 2);
    for pair in bytes.chunks(2) {
        out.push(hex_digit(pair[0])? * 16 + hex_digit(pair[1])?);
    }
    Some(out)
}

fn code_params(code: FrameCode) -> (usize, usize) {
    match code {
        FrameCode::Golay11 => (6, 11),
        FrameCode::Hamming13 => (10, 14),
        FrameCode::Hamming41 => (36, 41),
    }
}

fn corrupt(line: &str, payload_len: usize, code: FrameCode, errors: &[(usize, u8)]) -> FrameResult {
    let parts: Vec<&str> = line.split_whitespace().collect();
    let bytes = hex_decode(parts[3]).expect("测试帧 hex 合法");
    let (k, n) = code_params(code);
    let total = (payload_len * 6 + 6).div_ceil(k) * n;
    let mut trits = Trytes::from_codes(bytes, total)
        .expect("测试帧可解包")
        .to_trits();
    for &(pos, mag) in errors {
        trits[pos] = add(trits[pos], from_digit(mag));
    }
    let repacked = Trytes::from_trits(&trits);
    decode_line(&format!(
        "TRE1 {} {payload_len} {}",
        code.tag(),
        hex_encode(repacked.codes())
    ))
}

#[test]
fn frame_tags_roundtrip_and_malformed_refine_model() {
    let codes = [
        FrameCode::Golay11,
        FrameCode::Hamming13,
        FrameCode::Hamming41,
    ];
    for code in codes {
        assert_eq!(FrameCode::from_tag(code.tag()), Some(code));
    }
    assert_eq!(FrameCode::from_tag("X99"), None);

    for (code, (k, n)) in [
        (FrameCode::Golay11, (6usize, 11usize)),
        (FrameCode::Hamming13, (10, 14)),
        (FrameCode::Hamming41, (36, 41)),
    ] {
        for len in [0usize, 1, 2, 13, 40] {
            let payload: Vec<u8> = (0..len)
                .map(|i| (i as u8).wrapping_mul(37).wrapping_add(11))
                .collect();
            let line = encode_line(code, &payload);
            let parts: Vec<&str> = line.split_whitespace().collect();
            assert_eq!(parts.len(), 4);
            assert_eq!(parts[0], "TRE1");
            assert_eq!(parts[1], code.tag());
            assert_eq!(parts[2], len.to_string());
            let blocks = (len * 6 + 6).div_ceil(k);
            let total = blocks * n;
            let expected_bytes = total.div_ceil(5);
            assert_eq!(parts[3].len(), expected_bytes * 2);
            assert_eq!(decode_line(&line), FrameResult::Clean(payload));
        }
    }

    assert_eq!(
        decode_line("TRE2 G11 1 00"),
        FrameResult::Rejected(FrameReject::Malformed)
    );
    assert_eq!(
        decode_line("TRE1 X99 1 00"),
        FrameResult::Rejected(FrameReject::Malformed)
    );
    assert_eq!(
        decode_line("TRE1 G11 1"),
        FrameResult::Rejected(FrameReject::Malformed)
    );
    assert_eq!(
        decode_line("TRE1 G11 1 0"),
        FrameResult::Rejected(FrameReject::Malformed)
    );
    assert_eq!(
        decode_line("TRE1 G11 1 00 extra"),
        FrameResult::Rejected(FrameReject::Malformed)
    );
}

#[test]
fn frame_single_and_double_error_outcomes_refine_model() {
    let code = FrameCode::Golay11;
    let payload = vec![0x42, 0x99, 0x7f];
    let line = encode_line(code, &payload);
    let n = code_params(code).1;

    let single = corrupt(&line, payload.len(), code, &[(3, 1)]);
    assert_eq!(
        single,
        FrameResult::Healed {
            payload: payload.clone(),
            repairs: 1,
        }
    );

    let cross_block = corrupt(&line, payload.len(), code, &[(3, 1), (2 * n + 5, 2)]);
    assert_eq!(
        cross_block,
        FrameResult::Healed {
            payload: payload.clone(),
            repairs: 2,
        }
    );

    let double_block0 = corrupt(&line, payload.len(), code, &[(1, 1), (4, 2)]);
    assert_eq!(
        double_block0,
        FrameResult::Rejected(FrameReject::DoubleErrorBlock(0))
    );

    let double_block1 = corrupt(&line, payload.len(), code, &[(n + 1, 1), (n + 4, 2)]);
    assert_eq!(
        double_block1,
        FrameResult::Rejected(FrameReject::DoubleErrorBlock(1))
    );

    let hamming = FrameCode::Hamming13;
    let hline = encode_line(hamming, &payload);
    let hsingle = corrupt(&hline, payload.len(), hamming, &[(16, 2)]);
    assert_eq!(
        hsingle,
        FrameResult::Healed {
            payload,
            repairs: 1,
        }
    );
}

#[test]
fn frame_hex_boundaries_match_model() {
    // 大小写十六进制均可解；奇数长度与非 ASCII/非法字符都判 malformed。
    let payload = vec![0x00, 0x0f, 0xf0, 0xff];
    let line = encode_line(FrameCode::Golay11, &payload);
    let parts: Vec<&str> = line.split_whitespace().collect();
    let upper = format!(
        "TRE1 G11 {} {}",
        payload.len(),
        parts[3].to_ascii_uppercase()
    );
    assert_eq!(decode_line(&upper), FrameResult::Clean(payload.clone()));
    assert_eq!(
        decode_line(&format!(
            "TRE1 G11 {} {}",
            payload.len(),
            &parts[3][..parts[3].len() - 1]
        )),
        FrameResult::Rejected(FrameReject::Malformed)
    );
    assert_eq!(
        decode_line("TRE1 G11 1 zz"),
        FrameResult::Rejected(FrameReject::Malformed)
    );
}
