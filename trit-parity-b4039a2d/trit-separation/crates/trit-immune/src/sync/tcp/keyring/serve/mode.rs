//! 帧认证形态：明文 / 单 PSK / 密钥环。三种共用一条处理路径，差别只在签名用哪把钥。

use super::*;

/// 帧认证形态。`Open` 是不认证（只用于内网/本地回环）。
#[derive(Clone, Copy)]
pub enum Mode<'a> {
    /// 明文帧，不做认证。
    Open,
    /// 单 PSK 帧认证（[`crate::auth`]）。
    Psk(&'a [u8]),
    /// 密钥环：帧里带 `KEYID`，轮换期能验退役钥签的帧。
    Ring(&'a keys::KeyRing),
}

impl Mode<'_> {
    /// 签一帧（明文形态原样返回）。客户端与服务端共用。
    pub(crate) fn sign(&self, frame: &str) -> io::Result<String> {
        match self {
            Mode::Open => Ok(frame.to_string()),
            Mode::Psk(k) => {
                sign_frame(frame, k).map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))
            }
            Mode::Ring(r) => r
                .sign_frame(frame)
                .map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e)),
        }
    }

    /// 验一帧并解出 [`LogFrame`]（明文形态直接解析）。
    pub(crate) fn verify(&self, frame: &str) -> io::Result<LogFrame> {
        match self {
            Mode::Open => parse_frame(frame),
            Mode::Psk(k) => verify_frame(frame, k),
            Mode::Ring(r) => r.verify_frame(frame),
        }
        .map_err(|e| io::Error::new(io::ErrorKind::InvalidData, e))
    }
}
