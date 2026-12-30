//! 后量子 TLS provider：X25519MLKEM768（ML-KEM-768 与 X25519 的混合组）排在第一位。
//!
//! 为什么不用 `ring` 的默认 provider：默认只做 X25519/ECDHE，属于「现在存、以后解」的
//! 目标；ML-KEM 是 FIPS 203 标准化的格基 KEM，Shor 算法对它无效。对端不支持 ML-KEM 时
//! rustls 按 `kx_groups` 顺序回落到 X25519、P-256、P-384，不会因此握手失败。
//!
//! 为什么返回 provider 而不是 `install_default`：进程级默认 provider 只能装一次，
//! 库里替调用方做主是越权；只影响 `tls` 建出来的配置。

use std::sync::Arc;

pub(super) fn provider() -> Arc<rustls::crypto::CryptoProvider> {
    Arc::new(rustls_pq_rustcrypto::provider())
}
