use super::*;

#[test]
fn bit_parallel_build_keeps_row_order() {
    let dir = scratch("order");
    let (stdout, stderr, code) = build(&dir, "two", "a & b", &[]);
    assert_eq!(code, 0, "{stderr}");
    assert_eq!(manifest(&stdout)["options"]["assignments"], 9);
    let csv = fs::read_to_string(dir.join("two-out/truth.csv")).unwrap();
    // 行序必须是 code 0..8，列序 a,b，最后一列是 -1/0/1。
    let rows: Vec<&str> = csv.lines().skip(1).collect();
    assert_eq!(rows.len(), 9);
    assert_eq!(rows[0], "0,-1,-1,-1");
    assert_eq!(rows[4], "4,0,0,0");
    assert_eq!(rows[8], "8,1,1,1");
    let _ = fs::remove_dir_all(&dir);
}
