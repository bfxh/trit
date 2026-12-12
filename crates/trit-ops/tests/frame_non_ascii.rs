//! ECC 轨迹帧的 `hex` 字段来自不可信输入，非 ASCII 必须在切片前拒绝（#1005）。
//!
//! 修复前只检查字节长度是否为偶数；`汉汉汉a` 的 UTF-8 字节长度是 10，
//! `payload_len=1` 时能通过长度校验，随后 `&hex[0..2]` 落在 `汉` 的
//! 0..3 字节内部，触发 `byte index 2 is not a char boundary` panic。

use trit_ops::frame::{FrameReject, FrameResult, decode_line};

#[test]
fn non_ascii_hex_is_rejected_without_panic() {
    let line = "TRE1 G11 1 汉汉汉a";
    assert!(matches!(
        decode_line(line),
        FrameResult::Rejected(FrameReject::Malformed)
    ));
}
