//! 覆盖账本：把「没搜到」与「源没看」分开。
//!
//! 单源的空结果不能当不存在。一个 query 在 arXiv 返回 0，在 OpenAlex 返回 21 万，
//! 两者都可能是真的：差别在索引与匹配口径。账本记录每个适配器是否可达、是否有盲区、
//! 命中了多少条，再给出 `T/F/B/N` 的覆盖裁决。

use trit_belnap::B4;

/// 单个检索适配器的探测结果。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct AdapterReport {
    /// 适配器名（如 `arxiv` / `openalex` / `github`）。
    pub adapter: String,
    /// 命中条数；只用于判断「有没有命中」，不用于估计召回率。
    pub hits: u64,
    /// 是否确认存在盲区（限流、分区、索引缺失、只覆盖子集）。
    pub blind: bool,
    /// 是否探测失败（超时、解析失败、HTTP 非 200）。失败按盲区处理。
    pub error: bool,
}

impl AdapterReport {
    /// 构造一个可达适配器的探测结果。
    pub fn new(adapter: impl Into<String>, hits: u64) -> Self {
        Self {
            adapter: adapter.into(),
            hits,
            blind: false,
            error: false,
        }
    }

    /// 标记盲区。
    pub fn with_blind(mut self, blind: bool) -> Self {
        self.blind = blind;
        self
    }

    /// 标记探测失败。
    pub fn with_error(mut self, error: bool) -> Self {
        self.error = error;
        self
    }

    fn unreachable(&self) -> bool {
        self.blind || self.error
    }
}

/// 覆盖裁决与计数。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Coverage {
    /// 四值裁决。
    pub verdict: B4,
    /// 参与探测的适配器数。
    pub adapters: usize,
    /// 有命中的适配器数。
    pub hit_adapters: usize,
    /// 有盲区或失败的适配器数。
    pub blind_adapters: usize,
    /// 探测失败的适配器数。
    pub error_adapters: usize,
    /// 命中总数（饱和累加）。
    pub total_hits: u64,
}

impl Coverage {
    /// 是否给出了「有 / 无」的确定覆盖结论（`T` 或 `F`）。
    pub const fn is_conclusive(self) -> bool {
        matches!(self.verdict, B4::T | B4::F)
    }
}

/// 判定一次检索的覆盖状态。
///
/// - 没有任何适配器：`N`（没有观测，不是「不存在」）；
/// - 全空且有盲区/失败：`N`；
/// - 全空且所有适配器可达：`F`；
/// - 有命中但有盲区/失败：`B`（部分覆盖，不能外推）；
/// - 有命中、无盲区、至少 2 个适配器命中：`T`；
/// - 有命中、无盲区、只有 1 个适配器命中：`B`（单源不足以称全覆盖）。
pub fn judge_coverage(reports: &[AdapterReport]) -> Coverage {
    let adapters = reports.len();
    let mut total_hits = 0u64;
    let mut hit_adapters = 0usize;
    let mut blind_adapters = 0usize;
    let mut error_adapters = 0usize;

    for report in reports {
        total_hits = total_hits.saturating_add(report.hits);
        if report.hits > 0 {
            hit_adapters += 1;
        }
        if report.unreachable() {
            blind_adapters += 1;
        }
        if report.error {
            error_adapters += 1;
        }
    }

    let verdict = if adapters == 0 || (total_hits == 0 && blind_adapters > 0) {
        B4::N
    } else if total_hits == 0 {
        B4::F
    } else if blind_adapters > 0 {
        B4::B
    } else if hit_adapters >= 2 {
        B4::T
    } else {
        B4::B
    };

    Coverage {
        verdict,
        adapters,
        hit_adapters,
        blind_adapters,
        error_adapters,
        total_hits,
    }
}
