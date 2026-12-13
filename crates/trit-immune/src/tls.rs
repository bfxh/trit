//! TLS 传输层（`tls` feature flag 启用，默认关闭保持零依赖）。
//!
//! 生产部署推荐：**反向代理（nginx/caddy）终结 TLS**，内核只看到明文 TCP + HMAC。
//! 本模块供**不经代理的直连场景**使用（内网点对点同步）。
//!
//! 证书：生产用 CA 签发证书；测试用 `generate_self_signed` 自签。
//! 密钥交换走后量子混合组 X25519MLKEM768（见 [`provider`]）；证书签名仍是 ECDSA，
//! 公共 CA 尚未签发 ML-DSA 证书，签名侧迁移另立一件。
#![cfg(feature = "tls")]

use std::sync::Arc;

mod provider;
#[cfg(test)]
mod tests;
mod verify;

use provider::provider;
use verify::SkipVerify;

/// TLS 配置：证书路径 + 私钥路径。
#[derive(Debug, Clone)]
pub struct TlsConfig {
    pub cert_path: String,
    pub key_path: String,
}

/// 生成自签名证书（测试/开发用；生产用 CA 签发）。
pub fn generate_self_signed(hostname: &str) -> Result<(String, String), String> {
    let cert = rcgen::generate_simple_self_signed(vec![hostname.to_string()])
        .map_err(|e| format!("证书生成失败：{e}"))?;
    Ok((cert.cert.pem(), cert.key_pair.serialize_pem()))
}

/// 创建 rustls 服务端配置（TLS 1.3 + 后量子 provider）。
pub fn server_config(cert_pem: &str, key_pem: &str) -> Result<rustls::ServerConfig, String> {
    let mut certs = Vec::new();
    for chunk in rustls_pemfile::certs(&mut cert_pem.as_bytes()) {
        certs.push(chunk.map_err(|e| format!("证书解析失败：{e}"))?);
    }
    let key = rustls_pemfile::private_key(&mut key_pem.as_bytes())
        .map_err(|e| format!("私钥解析失败：{e}"))?
        .ok_or("私钥为空")?;
    let config = rustls::ServerConfig::builder_with_provider(provider())
        .with_protocol_versions(&[&rustls::version::TLS13])
        .map_err(|e| format!("TLS 版本配置失败：{e}"))?
        .with_no_client_auth()
        .with_single_cert(certs, key)
        .map_err(|e| format!("服务端 TLS 配置失败：{e}"))?;
    Ok(config)
}

/// 创建 rustls 客户端配置（信任自签证书或跳过校验——仅测试用）。
pub fn client_config_skip_verify() -> Result<rustls::ClientConfig, String> {
    let config = rustls::ClientConfig::builder_with_provider(provider())
        .with_protocol_versions(&[&rustls::version::TLS13])
        .map_err(|e| format!("TLS 版本配置失败：{e}"))?
        .dangerous()
        .with_custom_certificate_verifier(Arc::new(SkipVerify))
        .with_no_client_auth();
    Ok(config)
}
