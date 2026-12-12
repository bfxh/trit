//! WSP3 的 `raw_len` 绝对上限回归（#1002）。
//!
//! 仅靠 `raw_len ≤ 压缩数据 × 130` 仍允许 16 MB 输入声明 1.04 GB；这里用
//! 刚超过 256 MiB 上限、且能通过展开率检查的声明，断言分配前即拒绝。

use trit_wspace::wsp3::from_wsp3;

fn fnv(bytes: &[u8]) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

fn append_checksum(bytes: &mut Vec<u8>) {
    let checksum = fnv(bytes);
    bytes.extend_from_slice(&checksum.to_le_bytes());
}

#[test]
fn declared_raw_len_above_absolute_cap_is_rejected() {
    const MIB: u64 = 1024 * 1024;
    let raw_len = 256 * MIB + 1;
    // 让声明长度仍落在压缩数据的 130 倍展开上界内，确保命中的是绝对上限。
    let payload_len = usize::try_from(raw_len.div_ceil(130)).unwrap();
    let mut bytes = b"WSP3".to_vec();
    bytes.push(1);
    bytes.extend_from_slice(&raw_len.to_le_bytes());
    bytes.resize(bytes.len() + payload_len, 0);
    append_checksum(&mut bytes);
    let error = from_wsp3(&bytes).unwrap_err().to_string();
    assert!(error.contains("超过上限"), "{error}");
}
