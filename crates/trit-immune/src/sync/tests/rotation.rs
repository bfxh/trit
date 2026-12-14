//! PSK 轮换测试：带 key id 的签名、退役钥过渡期、id 篡改与未知 id。

use super::super::*;
use super::sd;

const NEW: &[u8] = &[7u8; 32];
const OLD: &[u8] = &[8u8; 32];

fn frame() -> (String, Vec<Stamped>) {
    let stamps = vec![sd(
        0,
        100,
        0,
        Delta::Root {
            title: "main".into(),
        },
    )];
    (encode_frame(2, &stamps), stamps)
}

#[test]
fn signed_frame_carries_key_id_and_verifies() {
    let ring = keys::KeyRing::new(NEW.to_vec()).expect("ring");
    let (unsigned, stamps) = frame();
    let signed = ring.sign_frame(&unsigned).expect("sign");
    let id_line = signed.lines().nth(2).expect("KEYID 行");
    assert_eq!(
        id_line,
        format!("KEYID\t{}", keys::key_id_hex(NEW)),
        "KEYID 必须是主钥指纹"
    );
    let f = ring.verify_frame(&signed).expect("verify");
    assert_eq!(f.writer, 2);
    assert_eq!(f.stamped, stamps);
}

#[test]
fn retired_key_frames_still_verify_during_rotation() {
    let old_ring = keys::KeyRing::new(OLD.to_vec()).expect("old ring");
    let (unsigned, _) = frame();
    let old_signed = old_ring.sign_frame(&unsigned).expect("old sign");
    let rotating = keys::KeyRing::new(NEW.to_vec())
        .expect("new ring")
        .retire(OLD.to_vec())
        .expect("retire");
    assert!(
        rotating.verify_frame(&old_signed).is_ok(),
        "轮换期旧钥帧必须还能验"
    );
}

#[test]
fn key_id_is_covered_by_hmac_not_trusted() {
    // 用新钥签，再把 KEYID 改成旧钥指纹：环里找得到旧钥，但 HMAC 对不上 ⇒ 拒绝。
    let ring = keys::KeyRing::new(NEW.to_vec())
        .expect("new ring")
        .retire(OLD.to_vec())
        .expect("retire");
    let (unsigned, _) = frame();
    let signed = ring.sign_frame(&unsigned).expect("sign");
    let forged = signed.replace(
        keys::key_id_hex(NEW).as_str(),
        keys::key_id_hex(OLD).as_str(),
    );
    let err = ring.verify_frame(&forged).unwrap_err();
    assert!(err.contains("HMAC"), "KEYID 在 MAC 内，改它必须红：{err}");
}

#[test]
fn unknown_key_id_is_rejected() {
    let ring = keys::KeyRing::new(NEW.to_vec()).expect("ring");
    let (unsigned, _) = frame();
    let signed = ring.sign_frame(&unsigned).expect("sign");
    let unknown = keys::key_id_hex(&[9u8; 32]);
    let forged = signed.replace(keys::key_id_hex(NEW).as_str(), unknown.as_str());
    let err = ring.verify_frame(&forged).unwrap_err();
    assert!(err.contains("不在环上"), "未知 id 要直接拒：{err}");
}

#[test]
fn short_keys_are_refused_by_the_ring() {
    assert!(keys::KeyRing::new(b"short".to_vec()).is_err(), "主钥下限");
    let ring = keys::KeyRing::new(NEW.to_vec()).expect("ring");
    assert!(ring.retire(b"short".to_vec()).is_err(), "退役钥也下限");
}
