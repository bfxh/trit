//! 设备状态感知的 WF32 调优策略。
//!
//! 旧版 `Wf32Gpu::tuning` 只按 `(m, n, k)` 缓存实测结果，与当前设备状态无关：
//! 同一个形状在「显存吃紧 / 深队列 / 训练反向 / 高稀疏 / 低上传带宽」下该选的核并不相同。
//! 这里把设备状态显式建模成 [`DeviceState`]，给出确定性的策略 [`decide`] 与可落盘的
//! 调优缓存 [`TuneCache`]（键 = 设备指纹 + 形状 + 状态桶，行格式 `v1|fp|m|n|k|kernel|ms|reps|reason`）。
//!
//! 策略只决定「先选哪个核 / 读回走同步还是延迟」，正确性由内核本身保证；真机实测用
//! `tests/wf32_tune_state.rs` 对每个决策的网格与核做标量对照。

use std::collections::hash_map::DefaultHasher;
use std::hash::{Hash, Hasher};
use std::path::{Path, PathBuf};

use crate::matmul_wf32::WORKGROUP;
use crate::matmul_wf32_plan::Wf32Kernel;
pub mod multivalue_tune;
/// 缓存行版本；格式变化时旧行直接忽略。
pub const TUNE_CACHE_VERSION: u32 = 1;

/// 影响 WF32 核选择的设备/运行时状态。
#[derive(Clone, Debug, Default, PartialEq, Eq, Hash)]
pub struct DeviceState {
    pub adapter: String,
    pub backend: String,
    pub driver: String,
    pub vendor: u32,
    pub device: u32,
    /// 显存压力（已用占比 0..=100）。
    pub memory_pressure_pct: u8,
    /// 队列里尚未完成的提交数（在飞深度）。
    pub queue_depth: u8,
    /// 上传带宽代理（MB/s，0 = 未知）。
    pub upload_mbps: u32,
    /// 训练路径（需要反向、显存吃紧的概率更高）。
    pub training: bool,
    /// 权重的零 trit 占比（0..=100）。
    pub sparsity_pct: u8,
}

impl DeviceState {
    pub fn new(adapter: &str, backend: &str, driver: &str) -> Self {
        Self {
            adapter: adapter.to_owned(),
            backend: backend.to_owned(),
            driver: driver.to_owned(),
            ..Self::default()
        }
    }

    pub fn with_memory_pressure(mut self, pct: u8) -> Self {
        self.memory_pressure_pct = pct.min(100);
        self
    }

    pub fn with_queue_depth(mut self, depth: u8) -> Self {
        self.queue_depth = depth;
        self
    }

    pub fn with_upload_mbps(mut self, mbps: u32) -> Self {
        self.upload_mbps = mbps;
        self
    }

    pub fn with_training(mut self, training: bool) -> Self {
        self.training = training;
        self
    }

    pub fn with_sparsity(mut self, pct: u8) -> Self {
        self.sparsity_pct = pct.min(100);
        self
    }

    /// 显存压力分桶（每 20% 一档）。
    pub fn memory_bucket(&self) -> u8 {
        self.memory_pressure_pct / 20
    }

    /// 队列深度分桶（≥4 都算深队列）。
    pub fn queue_bucket(&self) -> u8 {
        self.queue_depth.min(4)
    }

    /// 是否处于显存吃紧状态（策略里用来偏向低占用/高复用核）。
    pub fn is_pressured(&self) -> bool {
        self.memory_pressure_pct >= 80
    }

    /// 设备指纹：同一台机器 + 同一驱动 + 同一状态桶才共享调优结果。
    pub fn fingerprint(&self) -> u64 {
        let mut h = DefaultHasher::new();
        self.adapter.hash(&mut h);
        self.backend.hash(&mut h);
        self.driver.hash(&mut h);
        self.vendor.hash(&mut h);
        self.device.hash(&mut h);
        self.memory_bucket().hash(&mut h);
        self.queue_bucket().hash(&mut h);
        ((self.upload_mbps >= 400), self.sparsity_pct / 20).hash(&mut h);
        self.training.hash(&mut h);
        h.finish()
    }

    pub fn fingerprint_hex(&self) -> String {
        format!("v{TUNE_CACHE_VERSION}:{:016x}", self.fingerprint())
    }
}

/// 主机读回策略：`Inline` 立即 `poll` 读回，`Deferred` 先攒在 staging 等下一次同步点。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ReadbackPolicy {
    Inline,
    Deferred,
}

/// 一次调优决策。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Decision {
    pub kernel: Wf32Kernel,
    pub grid: (u32, u32, u32),
    pub readback: ReadbackPolicy,
    pub reason: &'static str,
}

/// 与 `Wf32Kernel::grid` 相同的网格公式（那边是私有的，这边对策略结果复算一份）。
pub fn grid_for(kernel: Wf32Kernel, m: usize, n: usize) -> (u32, u32, u32) {
    match kernel {
        Wf32Kernel::Scalar | Wf32Kernel::Sparse => (((m * n) as u32).div_ceil(WORKGROUP), 1, 1),
        Wf32Kernel::Reg4 => (
            ((m as u32) * (n as u32).div_ceil(4)).div_ceil(WORKGROUP),
            1,
            1,
        ),
        Wf32Kernel::Tiled => ((n as u32).div_ceil(16), (m as u32).div_ceil(16), 1),
    }
}

/// 按设备状态选核。
///
/// 规则顺序（先命中先返回）：
/// 1. 高稀疏（≥85%）且形状够大且不显存吃紧 → `Sparse`（只遍历非零位，省掉零字）；
/// 2. `n < 4` → `Scalar`（Reg4 会浪费 3/4 车道）；
/// 3. 显存吃紧且 `m, n ≥ 16` → `Tiled`（16×16 共享 tile，全局访存最少）；
/// 4. 深队列（≥3）且 `n < 64` → `Reg4`（短派发、并行度大，适合多提交重叠）；
/// 5. `m, n ≥ 16` → `Tiled`；`n ≥ 4` → `Reg4`；否则 `Scalar`。
pub fn decide(m: usize, n: usize, k: usize, st: &DeviceState) -> Decision {
    let _ = k;
    let sparse = st.sparsity_pct >= 85 && n >= 8 && m.saturating_mul(n) >= 64;
    let (kernel, reason) = if sparse && !st.is_pressured() {
        (Wf32Kernel::Sparse, "high_sparsity")
    } else if n < 4 {
        (Wf32Kernel::Scalar, "narrow_n")
    } else if st.is_pressured() && m >= 16 && n >= 16 {
        (Wf32Kernel::Tiled, "memory_pressure_tiled")
    } else if st.queue_depth >= 3 && n < 64 {
        (Wf32Kernel::Reg4, "deep_queue_reg4")
    } else if m >= 16 && n >= 16 {
        (Wf32Kernel::Tiled, "large_tile")
    } else if n >= 4 {
        (Wf32Kernel::Reg4, "reg4_columns")
    } else {
        (Wf32Kernel::Scalar, "scalar_tail")
    };
    let readback =
        if st.training || st.queue_depth >= 2 || (st.upload_mbps > 0 && st.upload_mbps < 400) {
            ReadbackPolicy::Deferred
        } else {
            ReadbackPolicy::Inline
        };
    Decision {
        kernel,
        grid: grid_for(kernel, m, n),
        readback,
        reason,
    }
}

/// 校准候选顺序：按设备状态排序，`decide` 选中的核排第一，其余作为对照。
pub fn candidates(m: usize, n: usize, st: &DeviceState) -> Vec<Wf32Kernel> {
    let first = decide(m, n, 0, st).kernel;
    let mut out = vec![first];
    for k in [
        Wf32Kernel::Tiled,
        Wf32Kernel::Reg4,
        Wf32Kernel::Sparse,
        Wf32Kernel::Scalar,
    ] {
        if !out.contains(&k) && (k != Wf32Kernel::Sparse || st.sparsity_pct >= 40) {
            out.push(k);
        }
    }
    out
}

/// 一条持久化调优记录。
#[derive(Clone, Debug, PartialEq)]
pub struct TuneRecord {
    pub fingerprint: u64,
    pub m: u32,
    pub n: u32,
    pub k: u32,
    pub kernel: Wf32Kernel,
    pub median_ms: f64,
    pub reps: u32,
    pub reason: String,
}

impl TuneRecord {
    pub fn key(&self) -> (u64, u32, u32, u32) {
        (self.fingerprint, self.m, self.n, self.k)
    }
}

fn kernel_name(kernel: Wf32Kernel) -> &'static str {
    match kernel {
        Wf32Kernel::Scalar => "Scalar",
        Wf32Kernel::Reg4 => "Reg4",
        Wf32Kernel::Tiled => "Tiled",
        Wf32Kernel::Sparse => "Sparse",
    }
}

fn kernel_from_name(name: &str) -> Option<Wf32Kernel> {
    match name {
        "Scalar" => Some(Wf32Kernel::Scalar),
        "Reg4" => Some(Wf32Kernel::Reg4),
        "Tiled" => Some(Wf32Kernel::Tiled),
        "Sparse" => Some(Wf32Kernel::Sparse),
        _ => None,
    }
}

/// 文本行格式缓存：每行 `v1|fp|m|n|k|kernel|median_ms|reps|reason`。
#[derive(Clone, Debug, Default)]
pub struct TuneCache {
    records: Vec<TuneRecord>,
    path: Option<PathBuf>,
}

impl TuneCache {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn from_text(text: &str) -> Self {
        let mut cache = Self::default();
        for line in text.lines() {
            let mut parts = line.split('|');
            let (
                Some(ver),
                Some(fp),
                Some(m),
                Some(n),
                Some(k),
                Some(kernel),
                Some(ms),
                Some(reps),
            ) = (
                parts.next(),
                parts.next(),
                parts.next(),
                parts.next(),
                parts.next(),
                parts.next(),
                parts.next(),
                parts.next(),
            )
            else {
                continue;
            };
            if ver != format!("v{TUNE_CACHE_VERSION}") {
                continue;
            }
            let (Ok(fingerprint), Ok(m), Ok(n), Ok(k), Some(kernel), Ok(median_ms), Ok(reps)) = (
                u64::from_str_radix(fp, 16),
                m.parse::<u32>(),
                n.parse::<u32>(),
                k.parse::<u32>(),
                kernel_from_name(kernel),
                ms.parse::<f64>(),
                reps.parse::<u32>(),
            ) else {
                continue;
            };
            cache.records.push(TuneRecord {
                fingerprint,
                m,
                n,
                k,
                kernel,
                median_ms,
                reps,
                reason: parts.next().unwrap_or_default().to_owned(),
            });
        }
        cache
    }

    pub fn load(path: &Path) -> Self {
        let mut cache = std::fs::read_to_string(path)
            .map(|text| Self::from_text(&text))
            .unwrap_or_default();
        cache.path = Some(path.to_path_buf());
        cache
    }

    /// 默认缓存路径：`TRIT_WF32_TUNE_CACHE` 环境变量，否则系统临时目录下固定文件名。
    pub fn default_path() -> PathBuf {
        std::env::var_os("TRIT_WF32_TUNE_CACHE")
            .map(PathBuf::from)
            .unwrap_or_else(|| std::env::temp_dir().join("trit_wf32_tune_cache.txt"))
    }

    pub fn load_default() -> Self {
        Self::load(&Self::default_path())
    }

    pub fn to_text(&self) -> String {
        let mut out = String::new();
        for r in &self.records {
            out.push_str(&format!(
                "v{TUNE_CACHE_VERSION}|{:016x}|{}|{}|{}|{}|{:.4}|{}|{}\n",
                r.fingerprint,
                r.m,
                r.n,
                r.k,
                kernel_name(r.kernel),
                r.median_ms,
                r.reps,
                r.reason
            ));
        }
        out
    }

    pub fn save_to(&self, path: &Path) -> std::io::Result<()> {
        trit_fsguard::save::write(path, self.to_text(), "调优缓存").map_err(std::io::Error::other)
    }

    pub fn save(&self) -> std::io::Result<()> {
        let path = self.path.clone().unwrap_or_else(Self::default_path);
        self.save_to(&path)
    }

    pub fn len(&self) -> usize {
        self.records.len()
    }

    pub fn is_empty(&self) -> bool {
        self.records.is_empty()
    }

    pub fn records(&self) -> &[TuneRecord] {
        &self.records
    }

    pub fn lookup(&self, fingerprint: u64, m: usize, n: usize, k: usize) -> Option<Wf32Kernel> {
        self.records
            .iter()
            .rev()
            .find(|r| {
                r.fingerprint == fingerprint
                    && r.m == m as u32
                    && r.n == n as u32
                    && r.k == k as u32
            })
            .map(|r| r.kernel)
    }

    /// 写入记录；同一 `(fp, m, n, k)` 已存在则覆盖（保持最新实测）。
    pub fn record(&mut self, rec: TuneRecord) {
        self.records.retain(|r| r.key() != rec.key());
        self.records.push(rec);
    }

    pub fn clear(&mut self) {
        self.records.clear();
    }
}

/// 策略 + 缓存：缓存命中用实测最优核，否则用 [`decide`]。
pub fn decide_with_cache(
    m: usize,
    n: usize,
    k: usize,
    st: &DeviceState,
    cache: &TuneCache,
) -> Decision {
    let mut d = decide(m, n, k, st);
    if let Some(kernel) = cache.lookup(st.fingerprint(), m, n, k) {
        d.kernel = kernel;
        d.grid = grid_for(kernel, m, n);
        d.reason = "tune_cache";
    }
    d
}

/// 从一次校准里的实测毫秒数挑最优核（median 最小者）。
pub fn pick_measured(candidates: &[(Wf32Kernel, f64)]) -> Option<Wf32Kernel> {
    candidates
        .iter()
        .filter(|(_, ms)| ms.is_finite() && *ms >= 0.0)
        .min_by(|a, b| a.1.total_cmp(&b.1))
        .map(|(k, _)| *k)
}
