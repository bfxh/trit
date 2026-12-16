//! GGUF `tensor_count` 分配前上限（#766）。

use trit_export::{Error, read};

fn header(tensor_count: u64) -> Vec<u8> {
    let mut out = b"GGUF".to_vec();
    out.extend_from_slice(&3u32.to_le_bytes());
    out.extend_from_slice(&tensor_count.to_le_bytes());
    out.extend_from_slice(&0u64.to_le_bytes());
    out
}

#[test]
fn rejects_tensor_count_over_cap_before_allocation() {
    let bytes = header(100_001);
    assert!(matches!(read(&bytes), Err(Error::TooManyTensors(100_001))));
}

#[test]
fn rejects_extreme_counts_without_panicking() {
    for count in [0x7fff_ffff_ffff_ffffu64, u64::MAX] {
        assert!(read(&header(count)).is_err(), "count={count:#x}");
    }
}
