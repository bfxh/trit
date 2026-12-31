//! 多值内核调优缓存：设备档案键取自 `trit-gpu-id` 的稳定 `GpuDevice::id`（FNV-1a 64），
//! 文本行格式、`trit_fsguard` 落盘与“实测命中优先、策略兜底”沿用 `TuneCache` 口径。
//!
//! 行格式：`v1|<fingerprint hex>|<op>|<mode>|<elems>|<kernel>|<median_us>|<reps>|<reason>`。

use std::path::{Path, PathBuf};

use crate::device_id::{self, GpuDevice};
use crate::multivalue::{B4Op, MultiValueGpu, ValueMode};

/// 多值调优缓存版本；格式变化时旧行直接忽略。
pub const MV_TUNE_CACHE_VERSION: u32 = 1;

const FNV_OFFSET: u64 = 0xcbf2_9ce4_8422_2325;
const FNV_PRIME: u64 = 0x0000_0100_0000_01b3;

/// 把稳定设备指纹字符串（如 `pci:0000:81:00.0` / `uuid:...` / `vg:...`）散列成缓存键。
pub fn profile_fingerprint_id(id: &str) -> u64 {
    let mut hash = FNV_OFFSET;
    for byte in id.as_bytes() {
        hash ^= u64::from(*byte);
        hash = hash.wrapping_mul(FNV_PRIME);
    }
    hash
}

/// 由 `trit-gpu-id` 的 `GpuDevice` 计算设备档案缓存键。
pub fn profile_fingerprint(device: &GpuDevice) -> u64 {
    profile_fingerprint_id(&device.id)
}

/// 扫描本机物理卡（独显优先，其次第一张）并返回其档案缓存键。
pub fn current_profile() -> Option<u64> {
    let inventory = device_id::scan();
    inventory
        .physical
        .iter()
        .find(|d| d.is_discrete)
        .or_else(|| inventory.physical.first())
        .map(profile_fingerprint)
}

/// 多值执行候选：Vulkan 原生常驻命令缓冲，或 wgpu 管线兜底。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum MvKernel {
    RawResident,
    WgpuPipeline,
}

impl MvKernel {
    pub fn as_str(self) -> &'static str {
        match self {
            Self::RawResident => "RawResident",
            Self::WgpuPipeline => "WgpuPipeline",
        }
    }

    pub fn parse_name(name: &str) -> Option<Self> {
        match name {
            "RawResident" => Some(Self::RawResident),
            "WgpuPipeline" => Some(Self::WgpuPipeline),
            _ => None,
        }
    }
}

/// 工作负载键：运算 × 值模式 × 元素数。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct MvWorkload {
    pub op: B4Op,
    pub mode: ValueMode,
    pub elems: u32,
}

impl MvWorkload {
    pub fn key(self, fingerprint: u64) -> (u64, &'static str, &'static str, u32) {
        (
            fingerprint,
            op_name(self.op),
            mode_name(self.mode),
            self.elems,
        )
    }
}

/// 一条多值内核实测记录。
#[derive(Clone, Debug, PartialEq)]
pub struct MvTuneRecord {
    pub fingerprint: u64,
    pub op: B4Op,
    pub mode: ValueMode,
    pub elems: u32,
    pub kernel: MvKernel,
    pub median_us: f64,
    pub reps: u32,
    pub reason: String,
}

impl MvTuneRecord {
    pub fn workload(&self) -> MvWorkload {
        MvWorkload {
            op: self.op,
            mode: self.mode,
            elems: self.elems,
        }
    }
}

fn op_name(op: B4Op) -> &'static str {
    match op {
        B4Op::Not => "Not",
        B4Op::And => "And",
        B4Op::Or => "Or",
        B4Op::Implies => "Implies",
        B4Op::Equiv => "Equiv",
        B4Op::Xor => "Xor",
        B4Op::Consensus => "Consensus",
        B4Op::Gullibility => "Gullibility",
        B4Op::Conflation => "Conflation",
    }
}

fn op_from_name(name: &str) -> Option<B4Op> {
    Some(match name {
        "Not" => B4Op::Not,
        "And" => B4Op::And,
        "Or" => B4Op::Or,
        "Implies" => B4Op::Implies,
        "Equiv" => B4Op::Equiv,
        "Xor" => B4Op::Xor,
        "Consensus" => B4Op::Consensus,
        "Gullibility" => B4Op::Gullibility,
        "Conflation" => B4Op::Conflation,
        _ => return None,
    })
}

fn mode_name(mode: ValueMode) -> &'static str {
    match mode {
        ValueMode::Belnap4 => "Belnap4",
        ValueMode::Kleene3 => "Kleene3",
        ValueMode::Classical2 => "Classical2",
    }
}

fn mode_from_name(name: &str) -> Option<ValueMode> {
    Some(match name {
        "Belnap4" => ValueMode::Belnap4,
        "Kleene3" => ValueMode::Kleene3,
        "Classical2" => ValueMode::Classical2,
        _ => return None,
    })
}

/// 当前设备实际可用的多值候选；有 Vulkan 常驻路径时排第一，wgpu 始终作为兜底候选。
pub fn candidates(gpu: &MultiValueGpu) -> Vec<MvKernel> {
    if gpu.uses_raw_resident() {
        vec![MvKernel::RawResident, MvKernel::WgpuPipeline]
    } else {
        vec![MvKernel::WgpuPipeline]
    }
}

/// 从实测毫秒/微秒读数里挑最快且受当前设备支持的候选。
pub fn pick_measured(measured: &[(MvKernel, f64)], supported: &[MvKernel]) -> Option<MvKernel> {
    measured
        .iter()
        .filter(|(k, us)| supported.contains(k) && us.is_finite() && *us >= 0.0)
        .min_by(|a, b| a.1.total_cmp(&b.1))
        .map(|(k, _)| *k)
}

/// 多值调优缓存：同一 `(设备档案, op, mode, elems)` 只保留最新实测行。
#[derive(Clone, Debug, Default)]
pub struct MvTuneCache {
    records: Vec<MvTuneRecord>,
    path: Option<PathBuf>,
}

impl MvTuneCache {
    pub fn new() -> Self {
        Self::default()
    }

    pub fn from_text(text: &str) -> Self {
        let mut cache = Self::default();
        let version = format!("v{MV_TUNE_CACHE_VERSION}");
        for line in text.lines() {
            let parts: Vec<&str> = line.split('|').collect();
            if parts.len() < 8 || parts[0] != version {
                continue;
            }
            let (Some(op), Some(mode), Some(kernel)) = (
                op_from_name(parts[2]),
                mode_from_name(parts[3]),
                MvKernel::parse_name(parts[5]),
            ) else {
                continue;
            };
            let (Ok(fingerprint), Ok(elems), Ok(median_us), Ok(reps)) = (
                u64::from_str_radix(parts[1], 16),
                parts[4].parse::<u32>(),
                parts[6].parse::<f64>(),
                parts[7].parse::<u32>(),
            ) else {
                continue;
            };
            if !median_us.is_finite() || median_us < 0.0 {
                continue;
            }
            cache.records.push(MvTuneRecord {
                fingerprint,
                op,
                mode,
                elems,
                kernel,
                median_us,
                reps,
                reason: parts.get(8).copied().unwrap_or_default().to_owned(),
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

    /// 默认缓存路径：`TRIT_MV_TUNE_CACHE` 环境变量，否则临时目录下 `trit_mv_tune_cache.txt`。
    pub fn default_path() -> PathBuf {
        std::env::var_os("TRIT_MV_TUNE_CACHE")
            .map(PathBuf::from)
            .unwrap_or_else(|| std::env::temp_dir().join("trit_mv_tune_cache.txt"))
    }

    pub fn load_default() -> Self {
        Self::load(&Self::default_path())
    }

    pub fn to_text(&self) -> String {
        let mut out = String::new();
        for r in &self.records {
            out.push_str(&format!(
                "v{MV_TUNE_CACHE_VERSION}|{:016x}|{}|{}|{}|{}|{:.4}|{}|{}\n",
                r.fingerprint,
                op_name(r.op),
                mode_name(r.mode),
                r.elems,
                r.kernel.as_str(),
                r.median_us,
                r.reps,
                r.reason
            ));
        }
        out
    }

    pub fn save_to(&self, path: &Path) -> std::io::Result<()> {
        trit_fsguard::save::write(path, self.to_text(), "多值调优缓存")
            .map_err(std::io::Error::other)
    }

    pub fn len(&self) -> usize {
        self.records.len()
    }

    pub fn is_empty(&self) -> bool {
        self.records.is_empty()
    }

    pub fn lookup(&self, fingerprint: u64, workload: MvWorkload) -> Option<MvKernel> {
        let key = workload.key(fingerprint);
        self.records
            .iter()
            .rev()
            .find(|r| r.workload().key(r.fingerprint) == key)
            .map(|r| r.kernel)
    }

    pub fn record(&mut self, rec: MvTuneRecord) {
        let key = rec.workload().key(rec.fingerprint);
        self.records
            .retain(|r| r.workload().key(r.fingerprint) != key);
        self.records.push(rec);
    }

    pub fn clear(&mut self) {
        self.records.clear();
    }
}

/// 缓存命中且当前设备支持则用实测候选，否则策略默认：有常驻路径选常驻，再退 wgpu。
pub fn decide(
    gpu: &MultiValueGpu,
    device: &GpuDevice,
    workload: MvWorkload,
    cache: &MvTuneCache,
) -> MvKernel {
    let supported = candidates(gpu);
    let fp = profile_fingerprint(device);
    if let Some(kernel) = cache.lookup(fp, workload)
        && supported.contains(&kernel)
    {
        return kernel;
    }
    if supported.contains(&MvKernel::RawResident) {
        MvKernel::RawResident
    } else {
        MvKernel::WgpuPipeline
    }
}
