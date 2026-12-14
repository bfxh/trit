//! ML-DSA-65 归档签名（FIPS 204）：给 attestation 再加一层后量子签名。
//!
//! 为什么不是把 HMAC 换掉：HMAC 的信任根是共享 PSK——签名者与验证者必须
//! 持同一个秘密，而且这把秘密一旦泄漏，**历史** attestation 全部可伪造。
//! ML-DSA-65 是非对称的：私钥只用来签，公钥可以公开分发，所以 PSK 泄漏之后
//! 已经归档的历史签名仍然独立可验。两层签名覆盖的是同一串 payload 字节，
//! 谁也没被谁替代。
//!
//! 边界（诚实）：这只管 attestation 归档，不是证书链 PQC——公共 CA 还不签发
//! ML-DSA 证书（TLS 那层见 [`crate::tls`]）。ML-DSA-65 签名 3309 字节，
//! 比 HMAC 的 32 字节大两个量级，所以只在需要长期留证的地方开。

use crate::attest::{attest, Attestation};
use crate::dag::ImmuneDag;
use ml_dsa::signature::SignatureEncoding;
use ml_dsa::{KeyInit, Keypair, MlDsa65, Signature, SigningKey, VerifyingKey};
/// 算法标识：既写进 [`PqSignature::alg`]，也做 `key_id` 前缀（消费方据此选钥）。
pub const PQ_ALG: &str = "ml-dsa-65";
/// `key_id` 前缀，与 [`PQ_ALG`] 同源。
pub const PQ_KEY_ID_PREFIX: &str = "ml-dsa-65:";
/// FIPS 204 的上下文串：签名与验签必须同值，换了它两边对不上。
const PQ_CONTEXT: &[u8] = b"trit-immune/attest/v1";

/// ML-DSA-65 签名（3309 字节）。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PqSignature {
    /// 算法标识，恒为 [`PQ_ALG`]；验签时先核这一项。
    pub alg: String,
    /// 带算法前缀的密钥标识（`ml-dsa-65:<name>`），不含密钥本体。
    pub key_id: String,
    /// 签名的十六进制小写（3309 字节 → 6618 字符）。
    pub signature: String,
}

/// 双签 attestation：HMAC 的 statement 原样保留，外加一层 ML-DSA-65。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PqAttestation {
    /// HMAC 那一层（payload + signature + key_id），字段语义不变。
    pub statement: Attestation,
    /// ML-DSA-65 那一层。
    pub pq: PqSignature,
}

/// 从 32 字节种子确定性地派生密钥对（测试与离线归档用，不碰系统熵源）。
///
/// 种子即私钥：调用方负责保管，泄漏等价于私钥泄漏。
pub fn key_from_seed(seed: [u8; 32]) -> (SigningKey<MlDsa65>, VerifyingKey<MlDsa65>) {
    let sk = SigningKey::<MlDsa65>::new(&seed.into());
    let vk = sk.verifying_key();
    (sk, vk)
}

/// 公钥的十六进制小写（1952 字节 → 3904 字符），用于分发与留档（crate 内暂无调用点）。
#[allow(dead_code)]
pub fn verifying_key_hex(vk: &VerifyingKey<MlDsa65>) -> String {
    to_hex(vk.encode().as_slice())
}

/// 双签：先按原路径产 HMAC statement，再对整个 payload 签 ML-DSA-65。
///
/// `hmac_key_id` 与 `pq_key_id` 各自都会带上算法前缀（后者由本层加）。
pub fn attest_pq(
    dag: &ImmuneDag,
    author: &str,
    product: &str,
    hmac_key: &[u8],
    hmac_key_id: &str,
    sk: &SigningKey<MlDsa65>,
    pq_key_id: &str,
) -> PqAttestation {
    let statement = attest(dag, author, product, hmac_key, hmac_key_id);
    let signature = sk
        .expanded_key()
        .sign_deterministic(statement.payload.as_bytes(), PQ_CONTEXT)
        .expect("ML-DSA 签名对任意长度输入都成立");
    PqAttestation {
        pq: PqSignature {
            alg: PQ_ALG.to_string(),
            key_id: format!("{PQ_KEY_ID_PREFIX}{pq_key_id}"),
            signature: to_hex(signature.to_bytes().as_slice()),
        },
        statement,
    }
}

/// 只验 ML-DSA-65 那层：算法标识、`key_id` 前缀、签名三者都过才为真。
///
/// 这一支**不碰 PSK**——历史归档的复核只要公钥。
pub fn verify_pq(att: &PqAttestation, vk: &VerifyingKey<MlDsa65>) -> bool {
    if att.pq.alg != PQ_ALG || !att.pq.key_id.starts_with(PQ_KEY_ID_PREFIX) {
        return false;
    }
    let Some(raw) = from_hex(&att.pq.signature) else {
        return false;
    };
    let Ok(sig) = Signature::<MlDsa65>::try_from(raw.as_slice()) else {
        return false;
    };
    vk.verify_with_context(att.statement.payload.as_bytes(), PQ_CONTEXT, &sig)
}

/// 两层都验：PSK 那一层要 `hmac_key`，归档那一层要公钥。
pub fn verify_all(att: &PqAttestation, hmac_key: &[u8], vk: &VerifyingKey<MlDsa65>) -> bool {
    crate::attest::verify(&att.statement, hmac_key) && verify_pq(att, vk)
}

fn to_hex(bytes: &[u8]) -> String {
    let mut s = String::with_capacity(bytes.len() * 2);
    for b in bytes {
        s.push_str(&format!("{b:02x}"));
    }
    s
}
fn from_hex(text: &str) -> Option<Vec<u8>> {
    if !text.len().is_multiple_of(2) {
        return None;
    }
    let bytes = text.as_bytes();
    let mut out = Vec::with_capacity(bytes.len() / 2);
    for pair in bytes.chunks(2) {
        let hi = (pair[0] as char).to_digit(16)?;
        let lo = (pair[1] as char).to_digit(16)?;
        out.push((hi * 16 + lo) as u8);
    }
    Some(out)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::dag::{NodeId, NodeKind};
    use crate::trit::Trit;

    fn sample_dag() -> ImmuneDag {
        let mut dag = ImmuneDag::root("lib");
        let a = dag.spawn(NodeId(0), NodeKind::Delta, "TRI001-SQLi");
        dag.record(a, Trit::Vulnerable, None, "打穿");
        let b = dag.spawn(NodeId(0), NodeKind::Delta, "TRI002-路径遍历");
        dag.record(b, Trit::Hardened, None, "转义完备");
        dag
    }

    fn keys() -> (SigningKey<MlDsa65>, VerifyingKey<MlDsa65>) {
        key_from_seed([7u8; 32])
    }

    #[test]
    fn double_sign_verifies_with_both_layers() {
        let dag = sample_dag();
        let (sk, vk) = keys();
        let att = attest_pq(&dag, "red-team", "my-lib", b"psk-1", "k1", &sk, "arch-2026");
        assert_eq!(att.pq.alg, PQ_ALG);
        assert_eq!(att.pq.key_id, "ml-dsa-65:arch-2026");
        assert_eq!(att.pq.signature.len(), 6618, "ML-DSA-65 签名 3309 字节");
        assert!(verify_pq(&att, &vk), "对公钥应通过");
        assert!(verify_all(&att, b"psk-1", &vk), "两层都应通过");
        assert!(!verify_all(&att, b"wrong-psk", &vk), "PSK 错，整体拒绝");
    }

    #[test]
    fn psk_leak_does_not_break_the_archive() {
        let dag = sample_dag();
        let (sk, vk) = keys();
        let att = attest_pq(&dag, "red-team", "my-lib", b"psk-1", "k1", &sk, "a");
        // PSK 泄漏后攻击者能重签 HMAC，但 ML-DSA 那一层他签不出来：
        // 只验归档层仍然为真，说明历史不依赖 PSK 的保密性。
        assert!(verify_pq(&att, &vk));
        assert!(!verify_all(&att, b"leaked-psk", &vk));
    }

    #[test]
    fn tampered_payload_fails_the_archive_layer() {
        let dag = sample_dag();
        let (sk, vk) = keys();
        let mut att = attest_pq(&dag, "red-team", "my-lib", b"k", "k1", &sk, "a");
        att.statement.payload = att.statement.payload.replace("verified", "affected");
        assert!(!verify_pq(&att, &vk), "payload 改了归档签名必须失效");
    }

    #[test]
    fn forged_algorithm_tags_are_rejected() {
        let dag = sample_dag();
        let (sk, vk) = keys();
        let mut att = attest_pq(&dag, "red-team", "my-lib", b"k", "k1", &sk, "a");
        // 算法标识与 key_id 前缀是选择公钥的依据，不能由签名随行文自行声明。
        att.pq.alg = "rsa-pkcs1".to_string();
        assert!(!verify_pq(&att, &vk), "换了算法标识必须拒绝");
        att.pq.alg = PQ_ALG.to_string();
        att.pq.key_id = "arch:a".to_string();
        assert!(!verify_pq(&att, &vk), "key_id 缺算法前缀必须拒绝");
    }

    #[test]
    fn wrong_key_or_truncated_hex_is_rejected() {
        let dag = sample_dag();
        let (sk, _vk) = keys();
        let att = attest_pq(&dag, "red-team", "my-lib", b"k", "k1", &sk, "a");
        let (_, other) = key_from_seed([9u8; 32]);
        assert!(!verify_pq(&att, &other), "另一把公钥拒绝");
        let mut truncated = att.clone();
        truncated.pq.signature.truncate(6617);
        assert!(!verify_pq(&truncated, &_vk), "奇长度 hex 必须拒绝");
        let mut garbage = att;
        garbage.pq.signature = "zz".repeat(3309);
        assert!(!verify_pq(&garbage, &_vk), "非 hex 必须拒绝");
    }

    #[test]
    fn seed_is_deterministic_and_public_key_hex_is_stable() {
        let (sk1, vk1) = key_from_seed([3u8; 32]);
        let (sk2, vk2) = key_from_seed([3u8; 32]);
        assert_eq!(
            verifying_key_hex(&vk1),
            verifying_key_hex(&vk2),
            "同种子必须同公钥"
        );
        assert_eq!(
            verifying_key_hex(&vk1).len(),
            3904,
            "ML-DSA-65 公钥 1952 字节"
        );
        let dag = sample_dag();
        let a = attest_pq(&dag, "r", "p", b"k", "i", &sk1, "a");
        let b = attest_pq(&dag, "r", "p", b"k", "i", &sk2, "a");
        assert_eq!(a.pq.signature, b.pq.signature, "确定性签名必须逐字节一致");
        assert!(verify_pq(&a, &vk1));
        assert!(verify_pq(&b, &vk2));
    }
}
