//! 第十八轮红队回归 R71–R74：分片 oracle 表上限顺序、WSP2 人工索引行块公式、
//! WSPM vector 形状契约与 safetensors 数据区覆盖。

use std::fs;
use std::path::{Path, PathBuf};

use serde_json::{Value, json};
use trit_wspace::wsp2::{BlockIndex, RowBlock};
use trit_wspace::{Layer, Net, ShardedLog, safetensors, to_wsp2, wspm};

fn fnv(bytes: &[u8]) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

fn resign(bytes: &mut [u8]) {
    let checksum = bytes.len() - 8;
    let sum = fnv(&bytes[..checksum]);
    bytes[checksum..].copy_from_slice(&sum.to_le_bytes());
}

#[test]
fn r71_shard_oracle_cap_is_checked_before_validation_and_clone() {
    let header = json!({
        "v": 2,
        "kind": "wspace-shard",
        "shard": 0,
        "first_seq": 0,
        "count": 0,
        "prev": "0000000000000000",
        "head": "0000000000000000",
        "oracle_parent": null,
        "oracles": Value::Array(vec![Value::Null; 65_537]),
        "oracles_digest": "cbf29ce484222325",
    });
    let text = format!("{header}\n");
    let error = ShardedLog::from_texts(&[text]).expect_err("超限 oracle 表应被拒绝");
    assert!(error.to_string().contains("超 oracle 上限"), "{error}");
}

fn index_fixture() -> (Vec<u8>, BlockIndex) {
    let layer = Layer::with_scales(70, 2, &[0i8; 140], &[0i8; 70], vec![1.0; 70])
        .expect("夹具层");
    let bytes = to_wsp2(&Net::new(vec![layer]).expect("单层网")).expect("WSP2");
    let index = BlockIndex::scan(&bytes).expect("扫描索引");
    assert!(index.layers[0].row_blocks.len() >= 2);
    (bytes, index)
}

#[test]
fn r72_manual_index_row_blocks_must_match_formula_and_be_nonempty() {
    let (bytes, index) = index_fixture();

    let mut wrong_offset = index.clone();
    wrong_offset.layers[0].row_blocks[1].trits_offset = wrong_offset.layers[0].trits_offset;
    let error = wrong_offset
        .read_rows(&bytes, 0, 64, 6)
        .expect_err("手工索引的行块偏移公式不符应被拒绝");
    assert!(error.to_string().contains("公式"), "{error}");

    let mut zero_rows = index;
    let trits_offset = zero_rows.layers[0].trits_offset;
    zero_rows.layers[0].row_blocks.insert(
        0,
        RowBlock {
            row_start: 0,
            row_end: 0,
            trits_offset,
            trits_len: 1,
        },
    );
    let error = zero_rows
        .read_layer(&bytes, 0)
        .expect_err("零行空块应被拒绝");
    assert!(error.to_string().contains("未连续覆盖"), "{error}");
}

#[test]
fn r73_wspm_vector_flag_requires_row_one_on_pack_and_unpack() {
    let matrix = Net::zeros(&[1, 2]).expect("2×1 网");
    let error = match wspm::pack(
        &[wspm::ModelItem {
            name: "w",
            vector: true,
            bias: None,
            net: &matrix,
        }],
        "wsp2",
    ) {
        Ok(_) => panic!("vector=true 的 2 行张量应被 pack 拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("vector"), "{error}");

    let packed = wspm::pack(
        &[wspm::ModelItem {
            name: "w",
            vector: false,
            bias: None,
            net: &matrix,
        }],
        "wsp2",
    )
    .expect("合法矩阵打包");
    assert!(wspm::unpack(&packed.bytes).is_ok());
    let mut forged = packed.bytes;
    // header(10) | name_len(2) | name "w"(1) | method(1) | vector(1)
    assert_eq!(forged[14], 0);
    forged[14] = 1;
    resign(&mut forged);
    let error = match wspm::unpack(&forged) {
        Ok(_) => panic!("伪造 vector 标志的容器应被拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("vector"), "{error}");
}

fn temp_dir(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-round18-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("temp dir");
    dir
}

fn raw_safetensors(path: &Path, header: &str, data: &[u8]) {
    let mut header = header.as_bytes().to_vec();
    while !header.len().is_multiple_of(8) {
        header.push(b' ');
    }
    let mut out = Vec::new();
    out.extend_from_slice(&(header.len() as u64).to_le_bytes());
    out.extend_from_slice(&header);
    out.extend_from_slice(data);
    fs::write(path, out).expect("write safetensors");
}

#[test]
fn r74_safetensors_rejects_overlapping_and_uncovered_data() {
    let dir = temp_dir("safetensors");
    let overlap = dir.join("overlap.safetensors");
    raw_safetensors(
        &overlap,
        r#"{"a":{"dtype":"F32","shape":[1,1],"data_offsets":[0,4]},"b":{"dtype":"F32","shape":[1,1],"data_offsets":[0,4]}}"#,
        &[0u8; 4],
    );
    let error = safetensors::list(overlap.to_str().expect("path")).expect_err("重叠区间应被拒绝");
    assert!(error.to_string().contains("重叠"), "{error}");

    let tail = dir.join("tail.safetensors");
    raw_safetensors(
        &tail,
        r#"{"w":{"dtype":"F32","shape":[1,1],"data_offsets":[0,4]}}"#,
        &[0u8; 8],
    );
    let error = safetensors::list(tail.to_str().expect("path")).expect_err("尾部隐藏字节应被拒绝");
    assert!(error.to_string().contains("未覆盖"), "{error}");

    let gap = dir.join("gap.safetensors");
    raw_safetensors(
        &gap,
        r#"{"w":{"dtype":"F32","shape":[1,1],"data_offsets":[4,8]}}"#,
        &[0u8; 8],
    );
    let error = safetensors::list(gap.to_str().expect("path")).expect_err("前导间隙应被拒绝");
    assert!(error.to_string().contains("未覆盖"), "{error}");
}