//! ECC 帧的 `payload_len` 来自不可信输入，几何计算必须全程 checked（#1004）。
//!
//! 修复前 `payload_len * 6` 会回绕：`(2^64 - 4)/6 = 3074457345618258602`
//! 乘 6 得到 `usize::MAX - 3`，加 6 又回绕成 2；长度校验被绕过，随后
//! `&stream[..payload_trits_len]` 用未回绕的巨量索引切片，越界 panic。

use trit_ops::frame::{FrameReject, FrameResult, decode_line};

#[test]
fn length_multiplication_overflow_is_rejected_without_panic() {
    let line = "TRE1 G11 3074457345618258602 000000";
    assert!(matches!(
        decode_line(line),
        FrameResult::Rejected(FrameReject::Malformed)
    ));
}
