//! 帧认证测试（签名 / 验签 / 篡改 / 短钥），从 `sync/tests.rs` 拆出来控行数。

use super::super::*;
use super::sd;

/// 帧认证 PSK 必须 ≥ 32 字节（Grover 下 256 位才留 128 位）。
const K1: &[u8] = &[1u8; 32];
const K2: &[u8] = &[2u8; 32];

#[test]
fn frame_sign_verify_and_tamper() {
    let stamps = vec![sd(
        0,
        100,
        0,
        Delta::Root {
            title: "main".into(),
        },
    )];
    let unsigned = encode_frame(3, &stamps);
    let signed = sign_frame(&unsigned, K1).expect("sign");
    let f = verify_frame(&signed, K1).expect("verify");
    assert_eq!(f.writer, 3);
    assert_eq!(f.stamped, stamps);

    // 篡改帧体任意一行 → HMAC 拒绝
    let tampered = signed.replace("main", "mane");
    assert!(verify_frame(&tampered, K1).is_err(), "篡改必须被拒绝");
    // 错误密钥 → 拒绝
    assert!(verify_frame(&signed, K2).is_err());
    // 提供密钥即强制认证：缺 AUTH 行的无签帧直接拒绝
    assert!(verify_frame(&unsigned, K1).is_err());
    // 已签名的帧不能再签一次
    assert!(sign_frame(&signed, K1).is_err());
}

#[test]
fn short_psk_is_refused_at_the_gate() {
    let unsigned = encode_frame(1, &[]);
    let err = sign_frame(&unsigned, b"short").unwrap_err();
    assert!(err.contains("太短"), "报错要指向 PSK 下限：{err}");
    let signed = sign_frame(&unsigned, K1).unwrap();
    assert!(verify_frame(&signed, b"short").is_err(), "验签侧也要拦短钥");
}
