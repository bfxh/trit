//! 第十三轮红队回归 R51–R54：WSPM 单层契约、自引用 bias、method 元数据与二次方去重。

use trit_wspace::wspm::{self, ModelItem};
use trit_wspace::{Layer, Net, to_wsp2};

fn fnv(bytes: &[u8]) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

fn plain() -> Net {
    Net::new(vec![Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("单层")]).expect("单层网")
}

fn two_layer() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("第一层"),
        Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("第二层"),
    ])
    .expect("两层网")
}

fn build_wspm(name: &str, method: u8, rows: usize, cols: usize, blob: &[u8]) -> Vec<u8> {
    let name = name.as_bytes();
    let offset = 10 + 2 + name.len() + 38;
    let mut out = Vec::new();
    out.extend_from_slice(b"WSPM");
    out.push(1);
    out.push(0);
    out.extend_from_slice(&1u32.to_le_bytes());
    out.extend_from_slice(&(name.len() as u16).to_le_bytes());
    out.extend_from_slice(name);
    out.push(method);
    out.push(0);
    out.extend_from_slice(&u32::MAX.to_le_bytes());
    out.extend_from_slice(&(rows as u64).to_le_bytes());
    out.extend_from_slice(&(cols as u64).to_le_bytes());
    out.extend_from_slice(&(offset as u64).to_le_bytes());
    out.extend_from_slice(&(blob.len() as u64).to_le_bytes());
    out.extend_from_slice(blob);
    let checksum = fnv(&out);
    out.extend_from_slice(&checksum.to_le_bytes());
    out
}

#[test]
fn r51_wspm_enforces_single_layer_entries() {
    let single = plain();
    let ok = [ModelItem {
        name: "ok",
        vector: false,
        bias: None,
        net: &single,
    }];
    let packed = wspm::pack(&ok, "wsp2").expect("单层打包");
    let decoded = wspm::unpack(&packed.bytes).expect("单层解包");
    assert_eq!(decoded.nets[0].layers().len(), 1);

    let multi = two_layer();
    let bad = [ModelItem {
        name: "multi",
        vector: false,
        bias: None,
        net: &multi,
    }];
    let error = wspm::pack(&bad, "wsp2").err().expect("多层网打包必须被拒绝");
    assert!(error.to_string().contains("不是单层网络"), "{error}");

    let blob = to_wsp2(&multi).expect("多层 WSP2");
    let container = build_wspm("multi", 0, 2, 2, &blob);
    let error = wspm::unpack(&container).err().expect("多层 blob 解包必须被拒绝");
    assert!(error.to_string().contains("不是单层网络"), "{error}");
}

#[test]
fn r52_wspm_pack_rejects_self_bias_like_unpack() {
    let net = plain();
    let self_ref = [ModelItem {
        name: "self",
        vector: false,
        bias: Some("self"),
        net: &net,
    }];
    let error = wspm::pack(&self_ref, "wsp2").err().expect("自引用 bias 打包必须被拒绝");
    assert!(error.to_string().contains("引用了自己"), "{error}");

    let line = Net::zeros(&[1, 1]).expect("1×1 向量");
    let items = [
        ModelItem {
            name: "a",
            vector: true,
            bias: None,
            net: &line,
        },
        ModelItem {
            name: "b",
            vector: true,
            bias: Some("a"),
            net: &line,
        },
    ];
    let packed = wspm::pack(&items, "wsp2").expect("跨条目 bias");
    let decoded = wspm::unpack(&packed.bytes).expect("解包");
    assert_eq!(decoded.entries[1].bias, Some(0));
}

#[test]
fn r53_wspm_unpack_rejects_forged_method_metadata() {
    let net = plain();
    let blob = to_wsp2(&net).expect("WSP2");
    let good = build_wspm("w", 0, 2, 2, &blob);
    assert!(wspm::unpack(&good).is_ok(), "合法 method 应可解包");
    let forged = build_wspm("w", 2, 2, 2, &blob);
    let error = wspm::unpack(&forged).err().expect("伪造 method 必须被拒绝");
    assert!(error.to_string().contains("method"), "{error}");
}

#[test]
fn r54_wspm_large_unique_table_roundtrips() {
    let net = Net::zeros(&[1, 1]).expect("1×1 向量");
    let count = 4096usize;
    let names: Vec<String> = (0..=count).map(|index| format!("t{index}")).collect();
    let items: Vec<ModelItem<'_>> = (0..count)
        .map(|index| ModelItem {
            name: &names[index],
            vector: true,
            bias: Some(names[(index + 1) % count].as_str()),
            net: &net,
        })
        .collect();
    let packed = wspm::pack(&items, "wsp2").expect("大表打包");
    let decoded = wspm::unpack(&packed.bytes).expect("大表解包");
    assert_eq!(decoded.entries.len(), count);
    assert_eq!(decoded.entries[0].bias, Some(1));
    assert_eq!(decoded.entries[count - 1].bias, Some(0));
}