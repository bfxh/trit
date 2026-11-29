use super::*;

#[test]
fn saturation_keeps_the_truth_table_of_equiv_xor_chain() {
    let dir = scratch("equiv-xor");
    let (stderr, code) = build(&dir, "saturated", &[]);
    assert_eq!(code, 0, "默认饱和必须能构建：{stderr}");
    let (stderr, code) = build(&dir, "raw", &["--egraph-rounds", "0"]);
    assert_eq!(code, 0, "关掉饱和必须能构建：{stderr}");

    let saturated = fs::read(dir.join("saturated-out/truth.csv")).expect("读 truth.csv");
    let raw = fs::read(dir.join("raw-out/truth.csv")).expect("读 truth.csv");
    assert_eq!(saturated, raw, "饱和后的真值表必须与不饱和逐字节一致");

    let manifest: serde_json::Value = serde_json::from_str(
        &fs::read_to_string(dir.join("saturated-out/build.json")).expect("读 build.json"),
    )
    .expect("build.json 应是合法 JSON");
    assert_eq!(
        manifest["verified"]["equivalent"], true,
        "manifest={manifest}"
    );
    assert_eq!(
        manifest["verified"]["egraph"]["saturated"], true,
        "manifest={manifest}"
    );
}
