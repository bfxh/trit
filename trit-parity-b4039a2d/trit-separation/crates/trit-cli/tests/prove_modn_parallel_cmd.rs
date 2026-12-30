//! 多模数并行展开：结论与「第一个不成立的模数」都按模数顺序定，不随线程完成顺序漂移。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn the_first_failing_modulus_is_the_lowest_index() {
    // `(x+1)^3 + 3` 在 mod 3 下差 3（≡ 0，成立），mod 5 与 mod 7 下不成立。结论该落在
    // 第一个不成立的模数上，且与它在命令行里的位置一致，不随三个线程谁先跑完而变。
    let cases = [
        ("3,5", "Z/5Z"),
        ("5,3", "Z/5Z"),
        ("3,7", "Z/7Z"),
        ("7,3", "Z/7Z"),
    ];
    for (moduli, ring) in cases {
        let (stdout, stderr, code) =
            bin::run(&["prove", "--mod-n", moduli, "(x+1)^3", "(x+1)^3 + 3"]);
        let text = format!("{stdout}{stderr}");
        assert_eq!(code, 2, "证伪该退出 2：moduli={moduli} {text}");
        assert!(text.contains(ring), "moduli={moduli} 期望 {ring}: {text}");
        assert!(!text.contains("整数恒等"), "moduli={moduli}: {text}");
    }
}

#[test]
fn proven_tables_come_out_in_modulus_order() {
    let args = [
        "prove",
        "--mod-n",
        "3,5,7",
        "(x+1)^3",
        "x^3 + 3*x^2 + 3*x + 1",
    ];
    let (stdout, stderr, code) = bin::run(&args);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    let three = stdout.find("模 3").expect("模 3 那一行");
    let five = stdout.find("模 5").expect("模 5 那一行");
    let seven = stdout.find("模 7").expect("模 7 那一行");
    assert!(three < five && five < seven, "输出顺序不对: {stdout}");
}
