//! `trit attest pq sign|verify`：把 ML-DSA-65 归档层从库里搬到运维手上。
//!
//! 证词落成**纯文本 JSON**（全部字段都是字符串），归档、diff、贴 issue 都直读，
//! 不为这一件事引 serde。公钥单独用 `-k` 落一份 `.hex`，Verifier 只需要它。

use super::{CliError, DEFAULT_LEDGER};
use std::path::PathBuf;
use trit_immune::attest::pq::{verifying_key_hex, vk_from_hex};
use trit_immune::attest::{
    attest_pq, key_from_seed, verify_all, verify_pq, PqAttestation, PqSignature,
};
use trit_immune::{json, Journal};

const SCHEMA: &str = "trit-immune/pq-attestation/v1";

pub(super) fn dispatch(args: &[String]) -> Result<(), CliError> {
    match (args.first(), args.get(1)) {
        (Some(pq), Some(sub)) if pq == "pq" => match sub.as_str() {
            "sign" => pq_sign(&args[2..]),
            "verify" => pq_verify(&args[2..]),
            _ => Err(CliError::Usage("attest pq 需要 sign 或 verify".into())),
        },
        _ => Err(CliError::Usage(
            "attest 下的子命令只有 pq（sign|verify）".into(),
        )),
    }
}

/// 全部参数都是 `--flag 值` 形式，两两消费；没有位置参数。
struct Flags {
    map: Vec<(String, String)>,
}

impl Flags {
    fn parse(args: &[String]) -> Result<Self, CliError> {
        let mut map = Vec::new();
        for pair in args.chunks(2) {
            let [k, v] = pair else {
                return Err(CliError::Usage(format!("{} 缺值", pair[0])));
            };
            map.push((k.clone(), v.clone()));
        }
        Ok(Self { map })
    }
    fn get(&self, name: &str) -> Option<&str> {
        self.map
            .iter()
            .find(|(k, _)| k == name)
            .map(|(_, v)| v.as_str())
    }
    /// 取值并去掉首尾空白（贴 hex 时最容易带换行）。
    fn need(&self, name: &str) -> Result<String, CliError> {
        self.get(name)
            .map(|v| v.trim().to_string())
            .ok_or_else(|| CliError::Usage(format!("缺参数 {name}")))
    }
}

fn pq_sign(args: &[String]) -> Result<(), CliError> {
    let f = Flags::parse(args)?;
    let ledger = PathBuf::from(f.get("-f").unwrap_or(DEFAULT_LEDGER));
    let author = f.need("--author")?;
    let product = f.need("--product")?;
    let psk = hex_bytes(&f.need("--psk-hex")?, "PSK")?;
    let seed = hex_bytes(&f.need("--seed-hex")?, "种子")?;
    let seed: [u8; 32] = seed
        .as_slice()
        .try_into()
        .map_err(|_| CliError::Usage("--seed-hex 必须是 32 字节（64 个 hex 字符）".into()))?;
    let pq_id = f.get("--pq-id").unwrap_or("default").to_string();
    let psk_id = f.get("--psk-id").unwrap_or("psk").to_string();
    let out = f.get("-o").map(PathBuf::from);

    let j = Journal::open_as(&ledger, 0)
        .map_err(|e| CliError::Runtime(format!("打开账本 {} 失败：{e}", ledger.display())))?;
    let dag = j.into_dag().map_err(|e| CliError::Runtime(e.to_string()))?;
    let (sk, vk) = key_from_seed(seed);
    let att = attest_pq(&dag, &author, &product, &psk, &psk_id, &sk, &pq_id);

    let text = render(&att);
    match out {
        Some(path) => {
            trit_fsguard::save::write(&path, &text, "证词")
                .map_err(|e| CliError::Runtime(format!("写 {} 失败：{e}", path.display())))?;
            println!("证词：{}（{} 字节）", path.display(), text.len());
        }
        None => print!("{text}"),
    }
    let vk_hex = verifying_key_hex(&vk);
    if let Some(path) = f.get("-k") {
        trit_fsguard::save::write(std::path::Path::new(path), format!("{vk_hex}\n"), "公钥")
            .map_err(|e| CliError::Runtime(format!("写 {path} 失败：{e}")))?;
        println!("公钥：{path}");
    }
    println!("公钥指纹：{}", &vk_hex[..16]);
    Ok(())
}

fn pq_verify(args: &[String]) -> Result<(), CliError> {
    let Some((ledger, rest)) = args.split_first() else {
        return Err(CliError::Usage("attest pq verify 需要证词文件".into()));
    };
    let f = Flags::parse(rest)?;
    let text = std::fs::read_to_string(ledger)
        .map_err(|e| CliError::Runtime(format!("读 {ledger} 失败：{e}")))?;
    let att = parse(&text)?;
    let vk_hex = match f.get("--vk-file") {
        Some(path) => std::fs::read_to_string(path)
            .map_err(|e| CliError::Runtime(format!("读 {path} 失败：{e}")))?,
        None => f.need("--vk-hex")?,
    };
    let vk = vk_from_hex(vk_hex.trim()).map_err(CliError::Runtime)?;

    // 给了 PSK 就两层一起验（历史归档复核）；没给就只验归档层。
    let ok = match f.get("--psk-hex") {
        Some(hex) => verify_all(&att, &hex_bytes(hex.trim(), "PSK")?, &vk),
        None => {
            println!("（只验归档层：{}）", att.pq.alg);
            verify_pq(&att, &vk)
        }
    };
    if !ok {
        return Err(CliError::Runtime("验签失败".into()));
    }
    println!("验签通过：{}", att.pq.key_id);
    Ok(())
}

fn render(att: &PqAttestation) -> String {
    format!(
        "{{\n  \"schema\": {},\n  \"statement\": {{\n    \"payload\": {},\n    \"signature\": {},\n    \"key_id\": {}\n  }},\n  \"pq\": {{\n    \"alg\": {},\n    \"key_id\": {},\n    \"signature\": {}\n  }}\n}}\n",
        json::json_escape(SCHEMA),
        json::json_escape(&att.statement.payload),
        json::json_escape(&att.statement.signature),
        json::json_escape(&att.statement.key_id),
        json::json_escape(&att.pq.alg),
        json::json_escape(&att.pq.key_id),
        json::json_escape(&att.pq.signature),
    )
}

fn parse(text: &str) -> Result<PqAttestation, CliError> {
    let root = json::parse(text).map_err(|e| CliError::Runtime(format!("证词不是 JSON：{e}")))?;
    let bad = |what: &str| CliError::Runtime(format!("证词缺字段 {what}"));
    let st = root.get("statement").ok_or_else(|| bad("statement"))?;
    let pq = root.get("pq").ok_or_else(|| bad("pq"))?;
    let s = |j: &json::Json, k: &str| {
        j.get(k)
            .and_then(|v| v.as_str())
            .map(str::to_string)
            .ok_or_else(|| bad(k))
    };
    let statement = trit_immune::attest::Attestation {
        payload: s(st, "payload")?,
        signature: s(st, "signature")?,
        key_id: s(st, "key_id")?,
    };
    let pq_sig = PqSignature {
        alg: s(pq, "alg")?,
        key_id: s(pq, "key_id")?,
        signature: s(pq, "signature")?,
    };
    Ok(PqAttestation {
        statement,
        pq: pq_sig,
    })
}

pub(super) fn hex_bytes(text: &str, what: &str) -> Result<Vec<u8>, CliError> {
    let bad = || CliError::Usage(format!("{what} 不是合法 hex：{text}"));
    if !text.len().is_multiple_of(2) {
        return Err(bad());
    }
    text.as_bytes()
        .chunks(2)
        .map(|pair| {
            let hi = (pair[0] as char).to_digit(16)?;
            let lo = (pair[1] as char).to_digit(16)?;
            Some((hi * 16 + lo) as u8)
        })
        .collect::<Option<Vec<u8>>>()
        .ok_or_else(bad)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample() -> PqAttestation {
        PqAttestation {
            statement: trit_immune::attest::Attestation {
                payload: "{\n  \"_type\": \"x\",\n  \"predicate\": {\"note\": \"含 \"引号\" 与 \\\\ 反斜杠\"}\n}\n"
                    .to_string(),
                signature: "ab".repeat(32),
                key_id: "k1".to_string(),
            },
            pq: PqSignature {
                alg: "ml-dsa-65".to_string(),
                key_id: "ml-dsa-65:default".to_string(),
                signature: "cd".repeat(3309),
            },
        }
    }

    #[test]
    fn render_parse_roundtrip_keeps_payload_verbatim() {
        let att = sample();
        let back = parse(&render(&att)).expect("自家渲染必须自家能解");
        assert_eq!(back, att, "往返不能改一个字节（payload 里含换行与引号）");
    }

    #[test]
    fn truncated_json_is_rejected_not_silently_empty() {
        let text = render(&sample());
        let cut = &text[..text.len() / 2];
        assert!(parse(cut).is_err(), "半截证词必须报错");
        assert!(parse("{}").is_err(), "缺 statement/pq 必须报错");
    }

    #[test]
    fn hex_bytes_is_strict() {
        assert_eq!(hex_bytes("0aFF", "x").unwrap(), vec![0x0a, 0xff]);
        assert!(hex_bytes("abc", "x").is_err(), "奇数长度拒绝");
        assert!(hex_bytes("zz", "x").is_err(), "非 hex 拒绝");
    }

    #[test]
    fn dangling_flag_is_a_usage_error() {
        let args = vec!["--author".to_string()];
        assert!(Flags::parse(&args).is_err(), "缺值必须报用法错误");
    }
}
