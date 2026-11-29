//! `trit-build`：三进制构建工具（TTIR-0 → M3）。
//!
//! 做的事情（全部可复算）：
//! 1. 读 `.tri` 表达式或 Verilog 子集（组合逻辑）；
//! 2. 解析 → 化简 → e-graph **饱和重写** → **穷举复核等价**
//!    （不等价就红，绝不产出"优化后"的错件）；
//! 3. 生成产物：
//!    - `expr.txt`：原始/化简后表达式与判定信息；
//!    - `truth.csv`：完整真值表（3^n 行）；
//!    - `truth.tritbin`：`TRB2` v3（5 trit/字节、GF(3) CRC-3、变量名表）；
//!    - `lookup.c`：主机侧查表函数（**执行仍交给 C/Rust 工具链**，这是刻意的边界）；
//!    - `direct.c`：`--backend direct|both` 的直算函数（线性 IR → C，不展开 3ⁿ 表）；
//!    - `design.v`：双导轨 Verilog（K3/Ł3/B3）；
//!    - `design_tb.v` + `expected.mem`：`--verify-hdl` 的 iverilog 自检；
//!    - `truth.wgsl` + `truth.gpu.bin`：`--emit-gpu` 的 WGSL 查表内核；
//! 4. 写 `build.json`（输入/选项/产物哈希/阶段），并按内容哈希做增量缓存。
//!
//! 为什么不是"重写 LLVM"：LLVM 的职责是**二进制**后端的寄存器分配/调度/链接；
//! 三进制真正独有的是语义（K3/Ł3/B3）、X 的传播、基 3 打包与三值校验。
//! 这一层自己做，机器码/链接/OS 仍交给 LLVM/Rust——见 `docs/TERNARY-TOOLCHAIN.md`。
//!
//! 用法：
//! ```text
//! trit-build <source.tri|design.v> [--out DIR] [--algebra k3] [--force] [--check]
//!            [--decode BLOB] [--emit-verilog] [--verify-hdl] [--emit-gpu]
//!            [--backend table|direct|both] [--verify-c]
//!            [--cost nodes|gates] [--threads N]
//! ```
//!
//! 独立 crate（`publish = false`）而不是 `trit-cli` 的子命令：`trit-cli` 是可发布包，
//! 发布图门禁禁止它依赖实验层（`trit-codec`）。

use std::fs;
use std::path::{Path, PathBuf};

mod artifacts;
mod bitplan;
mod build;
mod cache;
mod direct;
mod egraph;
mod gpu;
mod hdl;
mod parallel;
mod rail;
mod schedule;
mod store;
mod trb;
mod verilog;

use anyhow::{Context, Result, bail};
use serde_json::{Value, json};

use parallel::{parse_prefer, run_parallel};
use trit_core::Algebra;
use trit_core::Parser as ExprParser;

use artifacts::Backend;
use build::build_source;
use egraph::{CostModel, RewriteOptions};
use store::ArtifactStore;

fn parse_expr(src: &str) -> Result<trit_core::Expr> {
    ExprParser::parse(src).with_context(|| format!("表达式解析失败：{src}"))
}

fn resolve_algebra(name: &str) -> Result<Algebra> {
    Algebra::parse(name)
        .with_context(|| format!("未知的三值语义 {name:?}，可选：kleene / lukasiewicz / bochvar"))
}

/// 构建工具版本（参与缓存键；产物格式变了就 bump）。
const BUILD_VERSION: u32 = 27;
/// 允许穷举的变量上限（3^12 = 531,441）。
const MAX_BUILD_VARS: u32 = 12;

/// 单次构建的全部选项（`build_source` 的入参）。
pub(crate) struct BuildOptions<'a> {
    pub algebra: Algebra,
    pub force: bool,
    pub output: Option<&'a str>,
    pub expect: Option<&'a str>,
    pub emit_verilog: bool,
    pub verify_hdl: bool,
    pub emit_gpu: bool,
    pub backend: Backend,
    pub verify_c: bool,
    pub compact: bool,
    pub no_cache: bool,
    pub threads: usize,
    pub egraph: RewriteOptions,
}

/// 缓存键：源文本 + 一切会影响产物的选项（线程数不影响结果，不入键）。
///
/// `--output` / `--expect` 在 `.tri` 路径不参与产物（前者只给 Verilog 选主输出，
/// 后者只给 Verilog 做表达式对拍），按源类型归一化，避免同一源生成多份等价缓存。
/// `--verify-c` / `--verify-hdl` 只控制本次是否补跑验证，命中后执行，不参与产物键；
/// `--verify-hdl` 与 `--emit-verilog` 共用 `design.v` 的缓存键。
fn cache_key(source_text: &str, verilog: bool, options: &BuildOptions<'_>) -> String {
    let output_key = if verilog {
        options.output.unwrap_or("-")
    } else {
        "-"
    };
    let expect_key = if verilog {
        options.expect.unwrap_or("-")
    } else {
        "-"
    };
    let emit_verilog_key = options.emit_verilog || options.verify_hdl;
    hex(hash64(
        format!(
            "trit-build/{BUILD_VERSION}\n{}\n{}\n{}\n{}\n{}\n{}\n{}\n{}\n{}\n{}\n{}\n{}",
            alg_name(options.algebra),
            output_key,
            expect_key,
            emit_verilog_key,
            options.emit_gpu,
            options.backend.name(),
            options.compact,
            verilog,
            options.egraph.max_rounds,
            options.egraph.node_limit,
            options.egraph.cost.name(),
            source_text
        )
        .as_bytes(),
    ))
}

/// 解析 `.tri`：忽略空行与 `#` 注释，必须恰好一行表达式。
fn parse_source(text: &str, path: &Path) -> Result<String> {
    let mut expression: Option<String> = None;
    for (line_no, raw) in text.lines().enumerate() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        if expression.is_some() {
            bail!(
                "{}:{}: 一个 .tri 文件只能有一条表达式（多行表达式暂不支持）",
                path.display(),
                line_no + 1
            );
        }
        expression = Some(line.to_string());
    }
    expression.with_context(|| format!("{}: 文件里没有表达式", path.display()))
}

fn hash64(bytes: &[u8]) -> u64 {
    // FNV-1a：稳定、无依赖。只作缓存键/完整性对照，不是密码学散列。
    let mut hash = 0xcbf2_9ce4_8422_2325u64;
    for byte in bytes {
        hash ^= u64::from(*byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

fn hex(hash: u64) -> String {
    format!("{hash:016x}")
}

fn alg_name(alg: Algebra) -> &'static str {
    match alg {
        Algebra::Kleene => "kleene",
        Algebra::Lukasiewicz => "lukasiewicz",
        Algebra::Bochvar => "bochvar",
    }
}

/// 逐赋值穷举：返回按 base-3 编码排好序的输出序列（code 0..3^n）。
///
/// 生产路径走 [`bitplan::table`]（位并行）；这份标量实现保留为**对拍基准**，
/// 位并行的测试拿它当 oracle，两边逐 trit 必须相同。
#[cfg(test)]
fn enumerate(
    expr: &trit_core::Expr,
    vars: &[String],
    alg: Algebra,
) -> Result<Vec<trit_core::value::Ternary>> {
    use trit_core::value::Ternary;

    use trit_eval::eval::{Assignment, eval};
    let count = 3u64
        .checked_pow(vars.len() as u32)
        .context("变量太多，3^n 溢出")?;
    let mut out = Vec::with_capacity(count as usize);
    for code in 0..count {
        let mut rest = code;
        let mut assignment = Assignment::new();
        for var in vars {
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
        out.push(eval(expr, &assignment, alg));
    }
    Ok(out)
}

fn is_verilog(path: &Path) -> bool {
    matches!(
        path.extension().and_then(|e| e.to_str()),
        Some("v") | Some("sv")
    )
}

/// 单文件构建入口。
/// `cmd_build` 的入参：clap 字段直接映射（裸参数会撞 clippy 的 7 参数上限）。
struct BuildRequest<'a> {
    source: &'a str,
    out_dir: &'a str,
    algebra: &'a str,
    force: bool,
    check: bool,
    output: Option<&'a str>,
    expect: Option<&'a str>,
    emit_verilog: bool,
    verify_hdl: bool,
    emit_gpu: bool,
    backend: &'a str,
    verify_c: bool,
    compact: bool,
    no_cache: bool,
    threads: usize,
    egraph_rounds: usize,
    egraph_node_limit: usize,
    cost: &'a str,
}

fn cmd_build(request: BuildRequest<'_>) -> Result<()> {
    let BuildRequest {
        source,
        out_dir,
        algebra,
        force,
        check,
        output,
        expect,
        emit_verilog,
        verify_hdl,
        emit_gpu,
        backend: backend_name,
        verify_c,
        compact,
        no_cache,
        threads,
        egraph_rounds,
        egraph_node_limit,
        cost,
    } = request;
    let alg = resolve_algebra(algebra)?;
    let cost = CostModel::parse(cost)
        .with_context(|| format!("未知代价模型 {cost:?}，可选：nodes / gates"))?;
    let mut backend = Backend::parse(backend_name)?;
    if verify_c {
        backend = Backend::Both;
    }
    let options = BuildOptions {
        algebra: alg,
        force,
        output,
        expect,
        emit_verilog,
        verify_hdl,
        emit_gpu,
        backend,
        verify_c,
        compact,
        no_cache,
        threads,
        egraph: RewriteOptions {
            max_rounds: egraph_rounds,
            node_limit: egraph_node_limit,
            cost,
        },
    };
    let source_path = PathBuf::from(source);
    let out_dir = PathBuf::from(out_dir);
    if check {
        let source_text = fs::read_to_string(&source_path)
            .with_context(|| format!("读 {} 失败", source_path.display()))?;
        let key = cache_key(&source_text, is_verilog(&source_path), &options);
        return check_artifacts(
            &out_dir.join(".trit-cache").join(format!("{key}.json")),
            &out_dir,
            &key,
        );
    }
    let summary = build_source(&source_path, &out_dir, options)?;
    println!("{summary}");
    Ok(())
}

/// 解码 TRB2：校验魔数/长度/名字/CRC，重出 CSV 与 C 查表（不重建 blob）。
fn cmd_decode(blob_path: &Path, out_dir: &Path) -> Result<()> {
    let blob = fs::read(blob_path).with_context(|| format!("读 {} 失败", blob_path.display()))?;
    let (values, vars, alg) = trb::decode(&blob)?;
    let has_names = blob.get(4) == Some(&trb::VERSION);
    fs::create_dir_all(out_dir)
        .with_context(|| format!("创建输出目录 {} 失败", out_dir.display()))?;
    let header = format!(
        "# trit-build decode (TRB2)
# file: {}
# variables: {}
# assignments: {}
# verified: crc3{}",
        blob_path.display(),
        vars.join(","),
        values.len(),
        if has_names { " + names_hash" } else { "" }
    );
    let outputs = artifacts::emit_artifacts(artifacts::EmitRequest {
        out_dir,
        store: &ArtifactStore::for_out(out_dir),
        header: &header,
        vars: &vars,
        values: &values,
        algebra: alg,
        rail: None,
        direct_source: None,
        backend: Backend::Table,
        compact: false,
    })?;
    let manifest = json!({
        "tool": "trit-build",
        "mode": "decode",
        "source": {"path": blob_path.display().to_string(), "kind": "trb2", "bytes": blob.len()},
        "options": {"variables": vars, "assignments": values.len(), "algebra": alg_name(alg)},
        "verified": {"crc3": true, "namesHash": has_names, "trits": values.len()},
        "outputs": outputs,
    });
    fs::write(out_dir.join("build.json"), manifest.to_string())
        .with_context(|| "写 build.json 失败")?;
    println!("{manifest}");
    Ok(())
}

fn persist_summary(manifest_path: &Path, out_dir: &Path, summary: &Value) -> Result<()> {
    fs::write(manifest_path, summary.to_string()).with_context(|| "更新缓存清单失败")?;
    fs::write(out_dir.join("build.json"), summary.to_string())
        .with_context(|| "更新 build.json 失败")?;
    Ok(())
}

fn check_artifacts(manifest_path: &Path, out_dir: &Path, key: &str) -> Result<()> {
    let text = fs::read_to_string(manifest_path)
        .with_context(|| format!("没有缓存清单 {}（先跑一次构建）", manifest_path.display()))?;
    let manifest: Value = serde_json::from_str(&text).context("缓存清单不是合法 JSON")?;
    let outputs = manifest
        .get("outputs")
        .and_then(Value::as_object)
        .context("清单缺少 outputs")?;
    let mut checked = Vec::new();
    let mut bad = Vec::new();
    for (name, info) in outputs {
        let path = out_dir.join(name);
        match fs::read(&path) {
            Ok(bytes) => {
                let expected = info.get("hash").and_then(Value::as_str).unwrap_or("");
                let actual = hex(hash64(&bytes));
                if actual == expected {
                    checked.push(name.clone());
                } else {
                    bad.push(json!({"file": name, "expected": expected, "actual": actual}));
                }
            }
            Err(_) => bad.push(json!({"file": name, "missing": true})),
        }
    }
    let ok = bad.is_empty();
    println!(
        "{}",
        json!({"ok": ok, "key": key, "checked": checked, "bad": bad})
    );
    if !ok {
        bail!("产物校验失败：{} 个文件不一致", bad.len());
    }
    Ok(())
}

#[derive(clap::Parser)]
#[command(
    name = "trit-build",
    version,
    about = "三进制构建工具（M0–M3）：化简 + 饱和重写 + 精确复核 → TRB2/CSV/C/Verilog/WGSL"
)]
struct Cli {
    /// `.tri` 源文件（与 --manifest 二选一）
    source: Option<String>,
    /// 并行清单（JSON：jobs[{name,kind,source|cmd,cwd?,out?}]）
    #[arg(long)]
    manifest: Option<String>,
    /// 输出根目录
    #[arg(long, default_value = "target/trit-build")]
    out: String,
    /// 三值语义：kleene / lukasiewicz / bochvar
    #[arg(long, default_value = "kleene")]
    algebra: String,
    /// 忽略缓存强制重建
    #[arg(long)]
    force: bool,
    /// 只做缓存维护：stats / gc / prune（不构建）
    #[arg(long, value_name = "ACTION")]
    cache: Option<String>,
    /// `--cache prune` 保留的最新 manifest 数
    #[arg(long, value_name = "N", default_value_t = 64)]
    cache_keep: usize,
    /// `--cache top` 列出的最大 blob 数
    #[arg(long, value_name = "N", default_value_t = 10)]
    cache_top: usize,
    /// `--cache prune` 的 blob 存储字节预算；超出后从旧 manifest 开始回收
    #[arg(long, value_name = "BYTES")]
    cache_max_bytes: Option<u64>,
    /// 构建成功后只保留最新 `--cache-keep` 份 manifest，再回收旧 blob；默认关闭
    #[arg(long, conflicts_with_all = ["no_cache", "check"])]
    cache_prune_after: bool,
    /// 只校验已有产物/清单，不重建
    #[arg(long)]
    check: bool,
    /// Verilog 多输出时指定主输出
    #[arg(long)]
    output: Option<String>,
    /// 与表达式链路对拍（例：`--expect "(a & b) | !c"`）
    #[arg(long)]
    expect: Option<String>,
    /// 额外导出双导轨 Verilog（`design.v`，支持 kleene/lukasiewicz/bochvar）
    #[arg(long)]
    emit_verilog: bool,
    /// 生成 testbench 并调用 iverilog/vvp 真仿真（隐含 --emit-verilog）
    #[arg(long)]
    verify_hdl: bool,
    /// 导出 WGSL 查表内核与 2 bit/trit 位平面（`truth.wgsl` / `truth.gpu.bin`）
    #[arg(long)]
    emit_gpu: bool,
    /// C 产物后端：table（`lookup.c` 查表）/ direct（`direct.c` 直算）/ both
    #[arg(long, default_value = "table")]
    backend: String,
    /// 只写规范产物（`expr.txt` + `truth.tritbin` + `build.json`）；这是默认行为
    #[arg(long, conflicts_with = "full")]
    compact: bool,
    /// 一次性构建：只写 `out/`，不写 `.trit-cache`（无缓存命中）
    #[arg(long, conflicts_with = "check")]
    no_cache: bool,
    /// 写全部派生产物（`truth.csv` / `lookup.c` / `direct.c` / `design.v` 等）；默认只写规范产物
    #[arg(long, conflicts_with = "compact")]
    full: bool,
    /// 生成 `direct.c` 并用 cc 逐行对拍 `truth.csv`（隐含 --backend both）
    #[arg(long)]
    verify_c: bool,
    /// 解码 TRB2 产物（`--decode truth.tritbin`），校验 CRC 并重出 CSV/lookup.c
    #[arg(long)]
    decode: Option<String>,
    /// 并行槽位（线程数）
    #[arg(long, default_value_t = 4)]
    jobs: usize,
    /// 单个构建的位并行线程数（0=自动；清单任务固定 1，避免与槽位重叠）
    #[arg(long, default_value_t = 0)]
    threads: usize,
    /// e-graph 提取代价模型：nodes（节点数）/ gates（门数）
    #[arg(long, default_value = "nodes")]
    cost: String,
    /// e-graph 最大轮数（到不动点会提前停）
    #[arg(long, default_value_t = 64)]
    egraph_rounds: usize,
    /// e-graph e-node 上限
    #[arg(long, default_value_t = 4096)]
    egraph_node_limit: usize,
    /// 优先支持的轨：ternary / binary / balanced
    #[arg(long, default_value = "ternary")]
    prefer: String,
    /// 只打印分配方案，不执行
    #[arg(long)]
    dry_run: bool,
}

fn cmd_cache(
    action: &str,
    out_dir: &Path,
    keep: usize,
    top: usize,
    max_bytes: Option<u64>,
) -> Result<()> {
    if max_bytes.is_some() && action != "prune" {
        bail!("--cache-max-bytes 只用于 --cache prune");
    }
    match action {
        "stats" => {
            println!("{}", store::stats(out_dir)?);
            Ok(())
        }
        "gc" => {
            println!("{}", store::gc(out_dir)?);
            Ok(())
        }
        "prune" => {
            println!("{}", store::prune(out_dir, keep, max_bytes)?);
            Ok(())
        }
        "top" => {
            println!("{}", store::top(out_dir, top)?);
            Ok(())
        }
        other => bail!("未知缓存动作 {other:?}，可选：stats / gc / prune / top"),
    }
}

/// 默认只写规范产物；显式派生面（Verilog/GPU/C/后端选择）自动回到 full。
fn effective_compact(cli: &Cli) -> Result<bool> {
    let derived = cli.emit_verilog
        || cli.verify_hdl
        || cli.emit_gpu
        || cli.verify_c
        || cli.backend != "table";
    if cli.full {
        return Ok(false);
    }
    if cli.compact {
        if derived {
            bail!(
                "--compact 不能和 --emit-verilog / --verify-hdl / --emit-gpu / --verify-c / --backend direct|both 同用"
            );
        }
        return Ok(true);
    }
    Ok(!derived)
}

fn main() -> std::process::ExitCode {
    let cli = <Cli as clap::Parser>::parse();
    let result = if let Some(action) = &cli.cache {
        cmd_cache(
            action,
            Path::new(&cli.out),
            cli.cache_keep,
            cli.cache_top,
            cli.cache_max_bytes,
        )
    } else if let Some(blob) = &cli.decode {
        cmd_decode(Path::new(blob), Path::new(&cli.out))
    } else if let Some(manifest) = &cli.manifest {
        parse_prefer(&cli.prefer).and_then(|prefer| {
            run_parallel(
                Path::new(manifest),
                Path::new(&cli.out),
                resolve_algebra(&cli.algebra)?,
                cli.jobs,
                prefer,
                cli.dry_run,
            )
        })
    } else if let Some(source) = &cli.source {
        let built = effective_compact(&cli).and_then(|compact| {
            cmd_build(BuildRequest {
                source,
                out_dir: &cli.out,
                algebra: &cli.algebra,
                force: cli.force,
                check: cli.check,
                output: cli.output.as_deref(),
                expect: cli.expect.as_deref(),
                emit_verilog: cli.emit_verilog,
                verify_hdl: cli.verify_hdl,
                emit_gpu: cli.emit_gpu,
                backend: &cli.backend,
                verify_c: cli.verify_c,
                compact,
                no_cache: cli.no_cache,
                threads: cli.threads,
                egraph_rounds: cli.egraph_rounds,
                egraph_node_limit: cli.egraph_node_limit,
                cost: &cli.cost,
            })
        });
        if built.is_ok()
            && cli.cache_prune_after
            && let Err(error) =
                store::prune(Path::new(&cli.out), cli.cache_keep, cli.cache_max_bytes)
        {
            trit_log::error!("error: {error:#}");
            return std::process::ExitCode::FAILURE;
        }
        built
    } else {
        Err(anyhow::anyhow!(
            "需要 <source.tri> 或 --manifest <jobs.json>"
        ))
    };
    match result {
        Ok(()) => std::process::ExitCode::SUCCESS,
        Err(error) => {
            trit_log::error!("error: {error:#}");
            std::process::ExitCode::FAILURE
        }
    }
}
