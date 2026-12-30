//! 大规模构建矩阵：随机表达式用独立 oracle 逐行对拍，再覆盖线程、代价模型、
//! 产物组合、缓存键与解码回环。这里不依赖 `trb` 私有模块，CSV 是外部可观察契约。

mod common;

use std::fs;
use std::path::Path;

use common::{
    blob_path, build_json, out_dir, output_hash, run_json, run_raw, scratch, write_source,
};
use trit_core::Parser;
use trit_core::value::Ternary;
use trit_eval::eval::{Assignment, eval};

fn ternary_i8(value: Ternary) -> i8 {
    match value {
        Ternary::False => -1,
        Ternary::Unknown => 0,
        Ternary::True => 1,
    }
}

fn parse_i8(text: &str) -> i8 {
    match text {
        "-1" => -1,
        "0" => 0,
        "1" => 1,
        other => panic!("非法真值 {other:?}"),
    }
}

fn oracle(expression: &str, algebra: trit_core::Algebra) -> (Vec<String>, Vec<i8>) {
    let expr = Parser::parse(expression).expect("oracle 解析");
    let vars = expr.variables();
    let count = 3usize.pow(vars.len() as u32);
    let mut values = Vec::with_capacity(count);
    for code in 0..count {
        let mut rest = code;
        let mut assignment = Assignment::new();
        for var in &vars {
            let digit = rest % 3;
            rest /= 3;
            assignment.set(
                var.clone(),
                match digit {
                    0 => Ternary::False,
                    1 => Ternary::Unknown,
                    _ => Ternary::True,
                },
            );
        }
        values.push(ternary_i8(eval(&expr, &assignment, algebra)));
    }
    (vars, values)
}

fn csv_table(path: &Path) -> (Vec<String>, Vec<i8>) {
    let text = fs::read_to_string(path).expect("读 truth.csv");
    let mut lines = text.lines();
    let header = lines.next().expect("CSV 表头");
    let fields: Vec<&str> = header.split(',').collect();
    assert!(fields.len() >= 2, "CSV 表头 {header:?}");
    assert_eq!(fields[0], "code");
    assert_eq!(fields[fields.len() - 1], "verdict");
    let vars = fields[1..fields.len() - 1]
        .iter()
        .map(|name| (*name).to_string())
        .collect::<Vec<_>>();
    let mut verdicts = Vec::new();
    for (index, line) in lines.enumerate() {
        let row: Vec<&str> = line.split(',').collect();
        assert_eq!(row.len(), vars.len() + 2, "CSV 行列数 {line:?}");
        assert_eq!(row[0].parse::<usize>().expect("code"), index, "{line:?}");
        verdicts.push(parse_i8(row[row.len() - 1]));
    }
    (vars, verdicts)
}

fn case_rng(seed: u64) -> Rng {
    Rng(seed)
}

struct Rng(u64);

impl Rng {
    fn next(&mut self) -> u64 {
        let mut x = self.0;
        x ^= x >> 12;
        x ^= x << 25;
        x ^= x >> 27;
        self.0 = x;
        x.wrapping_mul(0x2545_f491_4f6c_dd1d)
    }

    fn pick<'a>(&mut self, items: &'a [&'a str]) -> &'a str {
        items[(self.next() as usize) % items.len()]
    }
}

fn gen_expr(rng: &mut Rng, depth: usize, vars: &[&str]) -> String {
    if depth == 0 {
        return if rng.next().is_multiple_of(8) {
            "1".to_string()
        } else {
            rng.pick(vars).to_string()
        };
    }
    match rng.next() % 8 {
        0 => format!("!({})", gen_expr(rng, depth - 1, vars)),
        1 => format!(
            "({} & {})",
            gen_expr(rng, depth - 1, vars),
            gen_expr(rng, depth - 1, vars)
        ),
        2 => format!(
            "({} | {})",
            gen_expr(rng, depth - 1, vars),
            gen_expr(rng, depth - 1, vars)
        ),
        3 => format!(
            "({} ^ {})",
            gen_expr(rng, depth - 1, vars),
            gen_expr(rng, depth - 1, vars)
        ),
        4 => format!(
            "({} => {})",
            gen_expr(rng, depth - 1, vars),
            gen_expr(rng, depth - 1, vars)
        ),
        5 => format!(
            "({} <=> {})",
            gen_expr(rng, depth - 1, vars),
            gen_expr(rng, depth - 1, vars)
        ),
        6 => format!(
            "({} & {} & {})",
            gen_expr(rng, depth - 1, vars),
            gen_expr(rng, depth - 1, vars),
            gen_expr(rng, depth - 1, vars)
        ),
        _ => format!(
            "({} | !({}))",
            gen_expr(rng, depth - 1, vars),
            gen_expr(rng, depth - 1, vars)
        ),
    }
}

fn run_full_build(source: &Path, out: &Path, algebra: &str, extra: &[&str]) -> serde_json::Value {
    let mut args = vec![
        source.to_str().unwrap().to_string(),
        "--out".to_string(),
        out.to_str().unwrap().to_string(),
        "--algebra".to_string(),
        algebra.to_string(),
        "--full".to_string(),
    ];
    args.extend(extra.iter().map(|arg| arg.to_string()));
    let borrowed = args.iter().map(String::as_str).collect::<Vec<_>>();
    let (manifest, stderr, code) = run_json(&borrowed);
    assert_eq!(code, 0, "构建失败: {stderr}\n{manifest}");
    assert_eq!(manifest["cached"], false, "{manifest}");
    manifest
}

#[test]
fn random_expressions_match_independent_oracle_across_all_algebras() {
    let dir = scratch("oracle-matrix");
    let mut rng = case_rng(0x9e37_79b9_7f4a_7c15);
    let vars = ["a", "b", "c"];
    let algebras = ["kleene", "lukasiewicz", "bochvar"];
    let mut total_rows = 0usize;

    for case_index in 0..18 {
        let depth = 1 + case_index % 3;
        let expression = gen_expr(&mut rng, depth, &vars);
        for algebra in algebras {
            let source = write_source(
                &dir,
                &format!("case-{case_index}"),
                &format!("{expression}\n"),
            );
            let out = out_dir(&dir, &format!("case-{case_index}-{algebra}"));
            let extra = [
                "--threads",
                match case_index % 3 {
                    0 => "1",
                    1 => "2",
                    _ => "4",
                },
                "--cost",
                if case_index % 2 == 0 {
                    "nodes"
                } else {
                    "gates"
                },
            ];
            let manifest = run_full_build(&source, &out, algebra, &extra);
            let (oracle_vars, oracle_values) = oracle(
                &expression,
                trit_core::Algebra::parse(algebra).expect("algebra"),
            );
            let (csv_vars, csv_values) = csv_table(&out.join("truth.csv"));
            assert_eq!(csv_vars, oracle_vars, "{expression} @ {algebra}");
            assert_eq!(
                manifest["options"]["variables"],
                serde_json::json!(oracle_vars),
                "{expression} @ {algebra}"
            );
            assert_eq!(
                manifest["options"]["assignments"],
                oracle_values.len(),
                "{expression} @ {algebra}"
            );
            assert_eq!(oracle_values, csv_values, "{expression} @ {algebra}");
            total_rows += csv_values.len();
            assert!(
                out.join("truth.tritbin").is_file(),
                "{expression} @ {algebra}"
            );
            assert!(out.join("lookup.c").is_file(), "{expression} @ {algebra}");
        }
    }
    eprintln!("oracle matrix: 54 builds, {total_rows} verdict rows verified");
}

#[test]
fn thread_count_and_thread_zero_do_not_change_output_bytes() {
    let dir = scratch("threads");
    let cases = [
        "a & b",
        "a ^ b | c",
        "!((a | b) & (c => a))",
        "a <=> b",
        "a & b & c",
    ];
    for (index, expression) in cases.into_iter().enumerate() {
        let source = write_source(
            &dir,
            &format!("threads-{index}"),
            &format!("{expression}\n"),
        );
        let one = out_dir(&dir, &format!("threads-{index}-one"));
        let many = out_dir(&dir, &format!("threads-{index}-many"));
        let zero = out_dir(&dir, &format!("threads-{index}-zero"));
        run_full_build(&source, &one, "kleene", &["--threads", "1"]);
        run_full_build(&source, &many, "kleene", &["--threads", "8"]);
        run_full_build(&source, &zero, "kleene", &["--threads", "0"]);
        for name in ["truth.tritbin", "truth.csv", "lookup.c"] {
            assert_eq!(
                fs::read(one.join(name)).unwrap(),
                fs::read(many.join(name)).unwrap(),
                "{expression}: 线程数改变了 {name}"
            );
            assert_eq!(
                fs::read(one.join(name)).unwrap(),
                fs::read(zero.join(name)).unwrap(),
                "{expression}: threads=0 改变了 {name}"
            );
        }
    }
}

#[test]
fn cost_model_and_egraph_budget_preserve_truth_table() {
    let dir = scratch("cost");
    let expression = "(a => b) <=> (!b | c)";
    let source = write_source(&dir, "cost", &format!("{expression}\n"));
    let baseline = out_dir(&dir, "baseline");
    run_full_build(
        &source,
        &baseline,
        "kleene",
        &["--cost", "nodes", "--egraph-rounds", "64"],
    );
    for (name, extra) in [
        ("gates", ["--cost", "gates", "--egraph-rounds", "64"]),
        ("short", ["--cost", "nodes", "--egraph-rounds", "4"]),
        ("limit", ["--cost", "gates", "--egraph-node-limit", "32"]),
    ] {
        let out = out_dir(&dir, name);
        run_full_build(&source, &out, "kleene", &extra);
        for artifact in ["truth.tritbin", "truth.csv"] {
            assert_eq!(
                fs::read(baseline.join(artifact)).unwrap(),
                fs::read(out.join(artifact)).unwrap(),
                "{name}: 代价/轮数/节点上限改变了 {artifact}"
            );
        }
    }
}

#[test]
fn artifact_profiles_have_exact_expected_file_sets() {
    let dir = scratch("profiles");
    let source = write_source(&dir, "profiles", "a & b\n");

    let lean = out_dir(&dir, "lean");
    run_build_default(&source, &lean);
    assert_files(
        &lean,
        &["expr.txt", "truth.tritbin", "build.json"],
        &["truth.csv", "lookup.c", "design.v"],
    );

    let full = out_dir(&dir, "full");
    run_build(&source, &full, &["--full"]);
    assert_files(
        &full,
        &[
            "expr.txt",
            "truth.csv",
            "truth.tritbin",
            "lookup.c",
            "build.json",
        ],
        &["design.v", "direct.c"],
    );

    let compact = out_dir(&dir, "compact");
    run_build(&source, &compact, &["--compact"]);
    assert_files(
        &compact,
        &["expr.txt", "truth.tritbin", "build.json"],
        &["truth.csv", "lookup.c"],
    );

    let verilog = out_dir(&dir, "verilog");
    run_build(&source, &verilog, &["--emit-verilog"]);
    assert_files(
        &verilog,
        &["design.v", "truth.csv", "lookup.c"],
        &["direct.c"],
    );

    let gpu = out_dir(&dir, "gpu");
    run_build(&source, &gpu, &["--emit-gpu"]);
    assert_files(
        &gpu,
        &["truth.wgsl", "truth.gpu.bin", "truth_gpu.json", "truth.csv"],
        &["design.v"],
    );

    let direct = out_dir(&dir, "direct");
    run_build(&source, &direct, &["--backend", "direct"]);
    assert_files(&direct, &["direct.c", "truth.csv"], &["lookup.c"]);

    let both = out_dir(&dir, "both");
    run_build(&source, &both, &["--backend", "both"]);
    assert_files(&both, &["direct.c", "lookup.c", "truth.csv"], &["design.v"]);
}

fn run_build_default(source: &Path, out: &Path) {
    let (manifest, stderr, code) =
        run_json(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}\n{manifest}");
}

fn run_build(source: &Path, out: &Path, extra: &[&str]) {
    let mut args = vec![
        source.to_str().unwrap().to_string(),
        "--out".to_string(),
        out.to_str().unwrap().to_string(),
    ];
    args.extend(extra.iter().map(|arg| arg.to_string()));
    let borrowed = args.iter().map(String::as_str).collect::<Vec<_>>();
    let (manifest, stderr, code) = run_json(&borrowed);
    assert_eq!(code, 0, "{stderr}\n{manifest}");
}

fn assert_files(out: &Path, required: &[&str], absent: &[&str]) {
    for name in required {
        assert!(out.join(name).is_file(), "缺少 {name} in {}", out.display());
    }
    for name in absent {
        assert!(
            !out.join(name).exists(),
            "不应存在 {name} in {}",
            out.display()
        );
    }
}

#[test]
fn decode_round_trip_reproduces_full_table_and_lookup() {
    let dir = scratch("decode");
    let source = write_source(&dir, "decode", "a & b | !c\n");
    let original = out_dir(&dir, "original");
    run_build(&source, &original, &["--full"]);
    let decoded = out_dir(&dir, "decoded");
    let (manifest, stderr, code) = run_json(&[
        "--decode",
        original.join("truth.tritbin").to_str().unwrap(),
        "--out",
        decoded.to_str().unwrap(),
    ]);
    assert_eq!(code, 0, "{stderr}\n{manifest}");
    assert_eq!(manifest["mode"], "decode");
    assert_eq!(
        fs::read(original.join("truth.csv")).unwrap(),
        fs::read(decoded.join("truth.csv")).unwrap()
    );
    assert_eq!(
        fs::read(original.join("lookup.c")).unwrap(),
        fs::read(decoded.join("lookup.c")).unwrap()
    );
}

#[test]
fn source_paths_do_not_split_identical_builds() {
    let dir = scratch("source-path");
    let one = write_source(&dir, "one", "a & b\n");
    let two = dir.join("two.tri");
    fs::write(&two, "a & b\n").unwrap();
    let first = out_dir(&dir, "first");
    let second = out_dir(&dir, "second");
    run_build_default(&one, &first);
    run_build_default(&two, &second);
    let a = build_json(&first);
    let b = build_json(&second);
    assert_eq!(a["source"]["hash"], b["source"]["hash"]);
    assert_eq!(a["options"], b["options"]);
    assert_eq!(a["outputs"], b["outputs"]);
}

#[test]
fn cache_key_ignores_tri_only_and_thread_switches_but_tracks_output_options() {
    let dir = scratch("keys");
    let source = write_source(&dir, "keys", "a & b\n");
    let out = out_dir(&dir, "keys");
    run_build_default(&source, &out);
    assert_eq!(build_json(&out)["cached"], false);

    let cached_cases = vec![
        vec![
            "--threads",
            "8",
            "--jobs",
            "1",
            "--expect",
            "a & b",
            "--output",
            "y",
        ],
        vec!["--threads", "1"],
    ];
    for extra in cached_cases {
        let mut args = vec![source.to_str().unwrap(), "--out", out.to_str().unwrap()];
        args.extend(extra.iter().copied());
        let (stdout, stderr, code) = run_raw(&args);
        assert_eq!(code, 0, "{stderr}");
        assert!(stdout.contains("\"cached\":true"), "{extra:?}: {stdout}");
    }

    let rebuild_cases = vec![
        vec!["--cost", "gates"],
        vec!["--backend", "direct"],
        vec!["--algebra", "lukasiewicz"],
    ];
    for extra in rebuild_cases {
        let mut args = vec![source.to_str().unwrap(), "--out", out.to_str().unwrap()];
        args.extend(extra.iter().copied());
        let (stdout, stderr, code) = run_raw(&args);
        assert_eq!(code, 0, "{stderr}");
        assert!(stdout.contains("\"cached\":false"), "{extra:?}: {stdout}");
    }
    assert!(common::manifests(&out).len() >= 4);
}

#[test]
fn force_rebuild_keeps_one_manifest_and_refreshes_outputs() {
    let dir = scratch("force");
    let source = write_source(&dir, "force", "a & b\n");
    let out = out_dir(&dir, "force");
    run_build_default(&source, &out);
    let before = fs::read(out.join("truth.tritbin")).unwrap();
    let (stdout, stderr, code) = run_raw(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--force",
    ]);
    assert_eq!(code, 0, "{stderr}");
    assert!(stdout.contains("\"cached\":false"), "{stdout}");
    assert_eq!(fs::read(out.join("truth.tritbin")).unwrap(), before);
    assert_eq!(common::manifests(&out).len(), 1);
}

#[test]
fn variable_count_over_build_limit_is_rejected() {
    let dir = scratch("vars-limit");
    let vars = [
        "a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m",
    ];
    let source = write_source(&dir, "too-many", &format!("{}\n", vars.join(" & ")));
    let out = out_dir(&dir, "too-many");
    let (stdout, stderr, code) = run_raw(&[
        source.to_str().unwrap(),
        "--out",
        out.to_str().unwrap(),
        "--full",
    ]);
    assert_ne!(code, 0, "{stdout}");
    assert!(stderr.contains("变量数 13 超过"), "{stderr}");
    assert!(!out.join("build.json").exists(), "失败不得留下 build.json");
}

#[test]
fn every_algebra_emits_all_three_verdict_values_for_a_single_variable() {
    let dir = scratch("verdicts");
    let source = write_source(&dir, "a", "a\n");
    for algebra in ["kleene", "lukasiewicz", "bochvar"] {
        let out = out_dir(&dir, algebra);
        run_full_build(&source, &out, algebra, &[]);
        let (_, values) = csv_table(&out.join("truth.csv"));
        assert_eq!(values, vec![-1, 0, 1], "{algebra}");
        let manifest = build_json(&out);
        assert_eq!(manifest["options"]["algebra"], algebra);
        assert_eq!(manifest["options"]["assignments"], 3);
    }
}

#[test]
fn table_direct_and_both_backends_agree_on_canonical_artifacts() {
    let dir = scratch("backends");
    let source = write_source(&dir, "backends", "((a => b) <=> c) ^ !d\n");
    let table = out_dir(&dir, "table");
    let direct = out_dir(&dir, "direct");
    let both = out_dir(&dir, "both");
    run_build(&source, &table, &["--backend", "table", "--full"]);
    run_build(&source, &direct, &["--backend", "direct"]);
    run_build(&source, &both, &["--backend", "both"]);
    for artifact in ["truth.tritbin", "truth.csv"] {
        assert_eq!(
            fs::read(table.join(artifact)).unwrap(),
            fs::read(direct.join(artifact)).unwrap(),
            "direct 改变了 {artifact}"
        );
        assert_eq!(
            fs::read(table.join(artifact)).unwrap(),
            fs::read(both.join(artifact)).unwrap(),
            "both 改变了 {artifact}"
        );
    }
    assert!(table.join("lookup.c").is_file());
    assert!(!table.join("direct.c").exists());
    assert!(direct.join("direct.c").is_file());
    assert!(!direct.join("lookup.c").exists());
    assert!(both.join("lookup.c").is_file());
    assert!(both.join("direct.c").is_file());
}

#[test]
fn missing_or_truncated_tritbin_is_reported_stably() {
    let dir = scratch("blob-shape");
    let source = write_source(&dir, "blob", "a & b\n");
    let out = out_dir(&dir, "blob");
    run_build_default(&source, &out);
    let manifest = build_json(&out);
    let hash = output_hash(&manifest, "truth.tritbin");
    let path = blob_path(&out, &hash).expect("truth.tritbin blob");
    fs::write(&path, b"broken").unwrap();
    fs::remove_file(out.join("truth.tritbin")).unwrap();
    let (stdout, stderr, code) =
        run_raw(&[source.to_str().unwrap(), "--out", out.to_str().unwrap()]);
    assert_eq!(code, 0, "{stderr}");
    assert!(
        stdout.contains("\"cached\":false"),
        "坏 blob 必须 miss: {stdout}"
    );
    assert!(fs::metadata(out.join("truth.tritbin")).unwrap().len() > 20);
}
