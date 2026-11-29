//! GGUF 张量重名必须拒绝，避免同名 weight 双进层链、同名 bias 被后者覆盖（#723）。

use trit_texture::gguf::{GGUF_MAGIC, GgufError, ImportOptions, import_gguf};

fn write_string(out: &mut Vec<u8>, text: &str) {
    out.extend_from_slice(&(text.len() as u64).to_le_bytes());
    out.extend_from_slice(text.as_bytes());
}

fn build(names: &[(&str, &[u64])]) -> Vec<u8> {
    let mut out = Vec::new();
    out.extend_from_slice(&GGUF_MAGIC.to_le_bytes());
    out.extend_from_slice(&3u32.to_le_bytes());
    out.extend_from_slice(&(names.len() as u64).to_le_bytes());
    out.extend_from_slice(&0u64.to_le_bytes());
    let mut offset = 0u64;
    for (name, dims) in names {
        write_string(&mut out, name);
        out.extend_from_slice(&(dims.len() as u32).to_le_bytes());
        for dim in *dims {
            out.extend_from_slice(&dim.to_le_bytes());
        }
        out.extend_from_slice(&0u32.to_le_bytes());
        out.extend_from_slice(&offset.to_le_bytes());
        let elements: u64 = dims.iter().product();
        offset += elements * 4;
    }
    while out.len() % 32 != 0 {
        out.push(0);
    }
    out.resize(out.len() + offset as usize, 0);
    out
}

fn assert_duplicate(bytes: &[u8]) {
    match import_gguf(bytes, &ImportOptions::default()) {
        Err(GgufError::Metadata(message)) => assert!(message.contains("重复"), "{message}"),
        other => panic!("expected duplicate metadata error, got {other:?}"),
    }
}

#[test]
fn duplicate_weight_is_rejected() {
    assert_duplicate(&build(&[("a.weight", &[1, 1]), ("a.weight", &[1, 1])]));
}

#[test]
fn duplicate_bias_is_rejected() {
    assert_duplicate(&build(&[
        ("a.weight", &[1, 1]),
        ("a.bias", &[1]),
        ("a.bias", &[1]),
    ]));
}

#[test]
fn distinct_names_still_import() {
    let bytes = build(&[("a.weight", &[1, 1]), ("a.bias", &[1])]);
    assert!(import_gguf(&bytes, &ImportOptions::default()).is_ok());
}
