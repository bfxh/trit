//! 上帝对象的职责面棘轮（`docs/specs/FRONTIER.md` §1.3 的机器可判部分）。
//!
//! `scripts/module_budget.py` 只管**行数**；行数只是代理指标。这里补另一维：
//! 单类型的职责面——`pub struct/enum` 的 pub 字段数、`impl` 的 `pub fn` 数。
//!
//! 台账 `scripts/god_object_surface.json`：键 `<相对路径>::type|impl::<名字>`，值是该类型
//! 当前职责面（同一类型的多个 impl 块**累加**，不能靠拆 impl 块绕过）。规则与行数棘轮
//! 同口径：**只减不增**；新类型首次登记不得高于 `limit`。
//!
//! 已知边界（如实）：只统计词法清洗后的**块第一层**成员，宏生成的成员看不见；
//! 块内嵌套项不计入外层类型。它拦的是"明显膨胀"，不是完备的语义/职责分析。

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

const SURFACE_MANIFEST: &str = "scripts/god_object_surface.json";
const SURFACE_LIMIT: usize = 16;

#[path = "god_object_surface/manifest.rs"]
mod manifest;
#[path = "god_object_surface/scan.rs"]
mod scan;

fn repo_root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .and_then(Path::parent)
        .expect("crates/<crate> 之上应有仓库根")
        .to_path_buf()
}

fn read_manifest(root: &Path) -> (usize, BTreeMap<String, usize>) {
    manifest::read_manifest(root)
}

#[test]
fn surface_never_grows_past_ratchet() {
    let root = repo_root();
    let (limit, caps) = read_manifest(&root);
    let actual = scan::scan_surface(&root);
    let mut problems = Vec::new();
    for (key, count) in &actual {
        match caps.get(key) {
            Some(cap) => {
                if count > cap {
                    problems.push(format!(
                        "GREW: {key} {count} > 台账上限 {cap}（拆职责，别抬台账）"
                    ));
                }
            }
            None => {
                if *count > limit {
                    problems.push(format!(
                        "OVER: {key} {count} > 预算 {limit} 且未登记 —— 先拆"
                    ));
                } else {
                    problems.push(format!(
                        "UNCAPPED: {key} {count} 不在台账（跑 --update 登记）"
                    ));
                }
            }
        }
    }
    assert!(
        problems.is_empty(),
        "职责面棘轮判红：{}",
        problems.join("; ")
    );
}

#[test]
fn scan_counts_only_first_level_pub_members() {
    // 反证：门禁的计数器必须真的数对，否则它只是文档。
    let source = "\
pub struct Demo {
    pub a: u8,
    pub b: u8,
    hidden: u8,
}

impl Demo {
    pub fn one(&self) {}
    fn private(&self) {}
    pub async fn two(&self) {}
    pub(crate) fn scoped(&self) {}
}
";
    let mut caps = BTreeMap::new();
    scan::scan_file("demo.rs", source, &mut caps);
    assert_eq!(caps["demo.rs::type::Demo"], 2, "只数 pub 字段");
    assert_eq!(
        caps["demo.rs::impl::Demo"], 2,
        "只数 pub fn（pub(crate) 不算）"
    );
}

#[test]
fn scan_handles_generics_traits_and_neutral_names() {
    let source = "\
impl<T> Holder<T> {
    pub fn get(&self) {}
}
impl std::fmt::Display for Holder<u8> {
    fn fmt(&self) {}
}
pub enum Mode {
    A,
    B,
}
";
    let mut caps = BTreeMap::new();
    scan::scan_file("demo.rs", source, &mut caps);
    assert_eq!(caps["demo.rs::impl::Holder"], 1, "泛型 impl 取类型名");
    assert_eq!(
        caps["demo.rs::impl::Holder"], 1,
        "trait impl 取 for 之后的类型名"
    );
    assert_eq!(caps["demo.rs::type::Mode"], 0, "enum 变体不是 pub 字段");
}

#[test]
fn nested_pub_items_do_not_count_toward_the_outer_type() {
    let source = "\
pub struct Outer {
    pub field: u8,
}
impl Outer {
    pub fn run(&self) {
        let inner = Inner { value: 1 };
        let _ = inner.value;
    }
}
struct Inner {
    value: u8,
}
";
    let mut caps = BTreeMap::new();
    scan::scan_file("demo.rs", source, &mut caps);
    assert_eq!(caps["demo.rs::type::Outer"], 1);
    assert_eq!(caps["demo.rs::impl::Outer"], 1, "只数 impl 第一层的 pub fn");
}

#[test]
fn comments_and_literals_do_not_break_brace_depth() {
    // 反证：`}` 写在注释/字符串里时，旧版直接数字符会把 impl 深度提前归零，
    // 后面 4 个方法全部漏扫。清洗后必须仍然数到 4。
    let source = r###"
pub struct Demo {
    pub a: u8,
}

const NOISE: &str = "}";
const RAW: &str = r#"{"}"#;

unsafe impl Sync for Demo {}

impl Demo {
    // }
    /* { nested /* } */ */
    pub const fn one() -> &'static str { "}" }
    pub async fn two(&self) {}
    pub unsafe fn three(&self) {}
    pub extern "C" fn four() {}
    pub(crate) fn scoped(&self) {}
    pub fn five(&self) {
        let _ = "}";
        let _ = '"';
    }
}
"###;
    let mut caps = BTreeMap::new();
    scan::scan_file("demo.rs", source, &mut caps);
    assert_eq!(caps["demo.rs::type::Demo"], 1, "字段数不因字面量漂移");
    assert_eq!(
        caps["demo.rs::impl::Demo"], 5,
        "const/async/unsafe/extern pub fn 都计入，注释和字符串里的花括号不截断块"
    );
}

#[test]
fn impl_blocks_of_the_same_type_are_summed_not_maxed() {
    // 反证：拆成两个 impl 块不能把职责面从 2 游戏成 1。
    let source = "\
pub struct Split;
impl Split {
    pub fn a(&self) {}
}
impl Split {
    pub fn b(&self) {}
}
";
    let mut caps = BTreeMap::new();
    scan::scan_file("demo.rs", source, &mut caps);
    assert_eq!(caps["demo.rs::impl::Split"], 2, "多个 impl 块按类型累加");
}

/// 台账生成器（不参与常规测试）：
/// `cargo test -p trit-policy --test god_object_surface -- --ignored --exact dump_surface_json --nocapture`
#[test]
#[ignore = "台账生成器，人工运行"]
fn dump_surface_json() {
    let root = repo_root();
    let caps = scan::scan_surface(&root);
    let mut object = serde_json::Map::new();
    for (key, count) in &caps {
        object.insert(key.clone(), serde_json::json!(count));
    }
    let payload = serde_json::json!({
        "schema": 1,
        "limit": SURFACE_LIMIT,
        "note": "单类型职责面棘轮：key = <相对路径>::type|impl::<名字>，value = pub 字段数（struct/enum）或同一类型所有 impl 块的 pub fn 总数（词法清洗后计数）。只减不增；新类型首次登记不得高于 limit。",
        "caps": object,
    });
    println!("{}", serde_json::to_string_pretty(&payload).unwrap());
}
