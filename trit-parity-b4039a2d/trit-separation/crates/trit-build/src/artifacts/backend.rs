//! 产物后端与 direct lowering 的入口类型。

use anyhow::{Result, bail};
use trit_circuit::Circuit;

/// 产物后端：`table` 只出 `lookup.c`，`direct` 只出 `direct.c`，`both` 两份都出。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) enum Backend {
    Table,
    Direct,
    Both,
}

/// `direct.c` 的两条 lowering 入口：`.tri` 表达式，或 Verilog 组合网表。
pub(crate) enum DirectSource<'a> {
    Expr(&'a trit_core::Expr),
    Netlist {
        circuit: &'a Circuit,
        output: &'a str,
    },
}

impl Backend {
    pub(crate) fn parse(name: &str) -> Result<Self> {
        match name {
            "table" => Ok(Self::Table),
            "direct" => Ok(Self::Direct),
            "both" => Ok(Self::Both),
            other => bail!("未知的产物后端 {other:?}，可选：table / direct / both"),
        }
    }

    pub(crate) fn name(self) -> &'static str {
        match self {
            Self::Table => "table",
            Self::Direct => "direct",
            Self::Both => "both",
        }
    }

    pub(crate) const fn emits_table(self) -> bool {
        matches!(self, Self::Table | Self::Both)
    }

    pub(crate) const fn emits_direct(self) -> bool {
        matches!(self, Self::Direct | Self::Both)
    }
}
