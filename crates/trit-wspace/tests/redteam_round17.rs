//! 第十七轮红队回归 R67–R70：WSP2 索引文件布局锚定、WSP4 原始长度绝对上限、
//! WSP4 隐藏尾随位流与清单逐片元数据核对。
use std::fmt::Write as _;
use std::io::Cursor;
use serde_json::{Value, json};
use trit_wspace::wsp2::{BlockIndex, LayerIndex, RowBlock};
use trit_wspace::wsp4::{from_wsp4, huffman_decode, huffman_encode, to_wsp4};
use trit_wspace::{AuditLog, Layer, Net, ShardManifest, to_wsp2};
fn fnv(bytes: &[u8]) -> u64 {
    bytes.iter().fold(0xcbf2_9ce4_8422_2325_u64, |hash, &byte| {
        (hash ^ u64::from(byte)).wrapping_mul(0x0000_0100_0000_01b3)
    })
}
fn reseal(bytes: &mut [u8]) {
    let (end, sum) = (bytes.len() - 8, fnv(&bytes[..bytes.len() - 8]));
    bytes[end..].copy_from_slice(&sum.to_le_bytes());
}
fn one_by_one_net() -> Net {
    let layer = Layer::with_scales(1, 1, &[1], &[0], vec![0.5]).expect("layer");
    Net::new(vec![layer.with_bias_f32(vec![0.25]).expect("bias")]).expect("net")
}
#[test]
fn r67_wsp2_index_anchor_rejects_forged_header_offsets() {
    let net = one_by_one_net();
    let bytes = to_wsp2(&net).expect("wsp2");
    let index = BlockIndex::scan(&bytes).expect("scan");
    let mut forged = index.to_json();
    let layer = &mut forged["layers"][0];
    layer["cols"] = json!(52);
    layer["layer_offset"] = json!(7);
    layer["scales_offset"] = json!(8);
    layer["has_bias_f32"] = json!(false);
    layer["bias_f32_offset"] = Value::Null;
    layer["trits_offset"] = json!(12);
    layer["bias_offset"] = json!(25);
    layer["end_offset"] = json!(26);
    layer["row_blocks"] = json!([{
        "row_start": 0,
        "row_end": 1,
        "trits_offset": 12,
        "trits_len": 13,
    }]);
    let error = BlockIndex::from_json(&forged).expect_err("伪造头偏移索引必须被布局锚定拒绝");
    assert!(
        error.to_string().contains("索引") || error.to_string().contains("WSP2"),
        "{error}"
    );
    let info = LayerIndex {
        index: 0,
        rows: 1,
        cols: 1,
        has_bias_f32: false,
        layer_offset: 0,
        scales_offset: 1,
        bias_f32_offset: None,
        trits_offset: 5,
        bias_offset: 6,
        end_offset: 7,
        row_blocks: vec![RowBlock {
            row_start: 0,
            row_end: 1,
            trits_offset: 5,
            trits_len: 1,
        }],
    };
    let manual = BlockIndex {
        source_bytes: bytes.len(),
        source_checksum: u64::from_le_bytes(bytes[bytes.len() - 8..].try_into().expect("8")),
        block_rows: 64,
        layers: vec![info],
    };
    assert!(
        manual.read_layer(&bytes, 0).is_err(),
        "手工索引同样不能把文件头当权重解码"
    );
    let mut cursor = Cursor::new(&bytes);
    assert!(manual.read_layer_io(&mut cursor, 0).is_err());
    let mut bad_source = bytes.clone();
    bad_source[7..11].copy_from_slice(&2u32.to_le_bytes());
    assert!(
        index.read_layer(&bad_source, 0).is_err(),
        "索引与源文件真实层头不符必须拒绝"
    );
    let mut cursor = Cursor::new(&bad_source);
    assert!(index.read_layer_io(&mut cursor, 0).is_err());
}
#[test]
fn r68_wsp4_raw_len_has_absolute_allocation_cap() {
    let huge = 256 * 1024 * 1024 + 1;
    let error = huffman_decode(&vec![0u8; 256], huge).expect_err("超大原始长度必须先被绝对上限拒绝");
    assert!(error.to_string().contains("原始长度"), "{error}");
    let mut bytes = Vec::new();
    bytes.extend_from_slice(b"WSP4");
    bytes.push(1);
    bytes.push(1);
    bytes.extend_from_slice(&u64::try_from(huge).expect("u64").to_le_bytes());
    bytes.extend_from_slice(&[0u8; 256]);
    let sum = fnv(&bytes);
    bytes.extend_from_slice(&sum.to_le_bytes());
    let error = from_wsp4(&bytes).expect_err("容器级 raw_len 也应命中同一上限");
    assert!(error.to_string().contains("原始长度"), "{error}");
}
#[test]
fn r69_wsp4_rejects_hidden_trailing_bitstream() {
    let packed = huffman_encode(&[42u8; 5]).expect("huffman");
    assert_eq!(huffman_decode(&packed, 5).expect("decode"), vec![42; 5]);
    let mut padding = packed.clone();
    *padding.last_mut().expect("bitstream") |= 1;
    let error = huffman_decode(&padding, 5).expect_err("非零填充位必须被拒绝");
    assert!(error.to_string().contains("填充"), "{error}");
    let mut extra = packed.clone();
    extra.push(0);
    let error = huffman_decode(&extra, 5).expect_err("尾随字节必须被拒绝");
    assert!(error.to_string().contains("尾部"), "{error}");
    let mut empty = huffman_encode(&[]).expect("empty huffman");
    assert_eq!(empty.len(), 256);
    empty.push(1);
    assert!(
        huffman_decode(&empty, 0).is_err(),
        "空码表也不得携带隐藏尾随位流"
    );
    let uniform = Net::new(vec![
        Layer::new(64, 64, &[1; 4096], &[0; 64]).expect("uniform layer"),
    ])
    .expect("uniform net");
    let mut bytes = to_wsp4(&uniform).expect("wsp4");
    assert_eq!(bytes[5], 1, "均匀网络应命中 Huffman method=1");
    let payload_end = bytes.len() - 8;
    bytes.insert(payload_end, 0xAA);
    reseal(&mut bytes);
    let error = from_wsp4(&bytes).expect_err("WSP4 容器不得携带隐藏尾随字节");
    assert!(error.to_string().contains("尾部"), "{error}");
}
fn sample_log() -> AuditLog {
    let mut text = String::new();
    for index in 0..3 {
        writeln!(
            text,
            r#"{{"v":1,"seq":{index},"name":"","before":"0000000000000000","after":"0000000000000000","applied":false,"rolled_back":false,"cost":{{}},"patch":{{"version":1,"edits":[]}},"prev":"0000000000000000","chain":"0000000000000000"}}"#
        )
        .expect("写日志行");
    }
    let mut log = AuditLog::from_jsonl(&text).expect("parse log");
    log.recompute_chain();
    log
}
#[test]
fn r70_manifest_verifies_every_shard_metadata_field() {
    let log = sample_log();
    let shards = log.into_shards(2).expect("split");
    let texts: Vec<String> = shards.to_texts();
    assert_eq!(texts.len(), 2);
    let manifest = ShardManifest::of(&shards);
    manifest.verify_texts(&texts).expect("合法清单必须通过");
    let mut bad_head = manifest.clone();
    bad_head.shards[0].head ^= 1;
    let error = bad_head.verify_texts(&texts).expect_err("中间分片 head 被改应拒绝");
    assert!(error.to_string().contains("不符"), "{error}");
    let mut bad_seq = manifest.clone();
    bad_seq.shards[1].first_seq += 1;
    let error = bad_seq.verify_texts(&texts).expect_err("first_seq 不连续应拒绝");
    assert!(error.to_string().contains("first_seq"), "{error}");
    #[rustfmt::skip] let mut bad_count = manifest.clone(); bad_count.shards[0].count += 1;
    bad_count.shards[1].count -= 1;
    bad_count.shards[1].first_seq += 1;
    let error = bad_count.verify_texts(&texts).expect_err("分片计数与文本头不符应拒绝");
    assert!(error.to_string().contains("不符"), "{error}");
    let mut bad_shard = manifest;
    bad_shard.shards[0].shard = 1;
    let error = bad_shard.verify_texts(&texts).expect_err("分片序号错位应拒绝");
    assert!(error.to_string().contains("shard"), "{error}");
}
