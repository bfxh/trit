//! e-graph 提取代价与重写选项（从 `egraph.rs` 拆出，避免单文件超过 800 行）。

use super::Op;

/// 提取代价模型：
/// - `nodes`：AST 节点数；
/// - `gates`：门数（变量/常量为 0，蕴含/等价更贵）；
/// - `area`：相对门面积（半单位：NOT=1、AND/OR=2、XOR/IMPLIES=4、EQUIV=6）；
/// - `latency`：最长门级数（叶 0，NOT=1，二元门=1+max(左右)）；`area` 是归一化模型，非硅面积签核。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum CostModel {
    Nodes,
    Gates,
    Area,
    Latency,
}

impl CostModel {
    pub(crate) fn parse(name: &str) -> Option<Self> {
        match name.trim().to_ascii_lowercase().as_str() {
            "nodes" | "node" => Some(Self::Nodes),
            "gates" | "gate" => Some(Self::Gates),
            "area" => Some(Self::Area),
            "latency" | "delay" => Some(Self::Latency),
            _ => None,
        }
    }

    pub(crate) const fn name(self) -> &'static str {
        match self {
            Self::Nodes => "nodes",
            Self::Gates => "gates",
            Self::Area => "area",
            Self::Latency => "latency",
        }
    }

    pub(super) const fn leaf(self) -> u64 {
        match self {
            Self::Nodes => 1,
            Self::Gates | Self::Area | Self::Latency => 0,
        }
    }

    pub(super) const fn op(self, op: Op) -> u64 {
        match self {
            Self::Nodes => 1,
            Self::Gates => match op {
                Op::And | Op::Or => 1,
                Op::Xor | Op::Implies => 2,
                Op::Equiv => 3,
            },
            Self::Area => match op {
                Op::And | Op::Or => 2,
                Op::Xor | Op::Implies => 4,
                Op::Equiv => 6,
            },
            Self::Latency => 1,
        }
    }

    pub(super) const fn not(self) -> u64 {
        match self {
            Self::Nodes => 1,
            Self::Gates | Self::Area | Self::Latency => 1,
        }
    }

    pub(super) fn with_not(self, child: u64) -> u64 {
        child.saturating_add(self.not())
    }

    pub(super) fn with_bin(self, op: Op, left: u64, right: u64) -> u64 {
        match self {
            Self::Latency => left.max(right).saturating_add(1),
            Self::Nodes => left.saturating_add(right).saturating_add(1),
            Self::Gates | Self::Area => left.saturating_add(right).saturating_add(self.op(op)),
        }
    }
}

#[derive(Clone, Copy, Debug)]
pub(crate) struct RewriteOptions {
    /// 最大轮数；通常远早于上限就到达不动点。0 表示不进图。
    pub max_rounds: usize,
    /// e-node 上限（防止病态表达式把内存吃光）。
    pub node_limit: usize,
    pub cost: CostModel,
}

impl Default for RewriteOptions {
    fn default() -> Self {
        Self {
            max_rounds: 64,
            node_limit: 4096,
            cost: CostModel::Nodes,
        }
    }
}

#[derive(Debug)]
pub(crate) struct RewriteReport {
    pub expr: trit_core::Expr,
    pub rules: Vec<&'static str>,
    pub rounds: usize,
    pub e_nodes: usize,
    pub saturated: bool,
    pub cost: u64,
    pub nodes: u64,
}

mod stats;
pub(crate) use stats::expr_stats;
