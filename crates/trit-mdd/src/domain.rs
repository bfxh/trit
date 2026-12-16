//! 分层多进制打包：把变量按块装进决策图的每一层。
//!
//! 经典 BDD 一层一个布尔变量、双导轨三值 BDD 一层一根导轨；MDD 的一层是
//! **一组变量**，层内按混合进制编号，层的分支数 = 组内各变量基数之积：
//!
//! | 组内内容 | 层基数 | 深度 |
//! |---|---|---|
//! | 1 个 trit | 3 | `n` |
//! | 2 个 trit | 9 | `ceil(n/2)` |
//! | 1 个 trit + 1 个 bit | 6 | `ceil(n/2)` |
//! | 2 个 trit + 1 个 bit | 12 | `ceil(n/3)` |
//!
//! 这就是「多进制」在决策图里的字面含义：**用更宽的分支换更浅的深度**。
//!
//! 有两套编号，必须分清：
//!
//! - **层内序号**（`digit`）按混合进制：第 0 个槽位权重 1，依次累乘；槽位取值顺序
//!   用 [`Ternary::index`]（`False = 0, Unknown = 1, True = 2`）。
//! - **全局赋值编号**沿用 [`trit_eval::assignment_index()`]（`False = 0, True = 1,
//!   Unknown = 2`，基 3，第一个变量最低位）。两套编号通过 [`Packing::to_index`] /
//!   [`Packing::from_index`] 转换，任何地方都不混用。

use trit_core::value::Ternary;
use trit_eval::{Assignment, assignment_index, decode_assignment};

/// 单个槽位的基数。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub enum SlotRadix {
    /// 二值位（`0` / `1`）。
    Binary,
    /// 三值位（`0` / `X` / `1`）。
    Ternary,
}

impl SlotRadix {
    /// 该槽位的取值个数。
    pub const fn radix(self) -> u32 {
        match self {
            Self::Binary => 2,
            Self::Ternary => 3,
        }
    }

    /// 槽位内序号 → 取值；二值位没有 `Unknown`。
    pub const fn value(self, digit: u32) -> Option<Ternary> {
        match (self, digit) {
            (Self::Binary, 0) | (Self::Ternary, 0) => Some(Ternary::False),
            (Self::Binary, 1) => Some(Ternary::True),
            (Self::Ternary, 1) => Some(Ternary::Unknown),
            (Self::Ternary, 2) => Some(Ternary::True),
            _ => None,
        }
    }

    /// 取值 → 槽位内序号；`Unknown` 装不进二值位。
    pub const fn digit(self, value: Ternary) -> Option<u32> {
        match (self, value) {
            (Self::Binary, Ternary::Unknown) => None,
            (Self::Ternary, _) => Some(value.index() as u32),
            (Self::Binary, Ternary::False) => Some(0),
            (Self::Binary, Ternary::True) => Some(1),
        }
    }
}

/// 打包错误。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum DomainError {
    /// 变量名重复。
    #[error("变量 {0:?} 重复出现")]
    DuplicateVariable(String),
    /// 二值掩码长度与变量数不一致。
    #[error("二值掩码长度 {mask} 与变量数 {vars} 不一致")]
    MaskLength {
        /// 掩码长度。
        mask: usize,
        /// 变量数。
        vars: usize,
    },
    /// 每层变量数必须为正。
    #[error("每层变量数必须为正")]
    EmptyGroup,
    /// 层序号越界。
    #[error("层序号 {level} 越界（共 {levels} 层）")]
    LevelOutOfRange {
        /// 请求的层。
        level: usize,
        /// 总层数。
        levels: usize,
    },
    /// 层内序号越界。
    #[error("层内序号 {digit} 超出层基数 {radix}")]
    DigitOutOfRange {
        /// 请求的层内序号。
        digit: u32,
        /// 该层基数。
        radix: u32,
    },
    /// 把 `Unknown` 塞进了二值位。
    #[error("二值位不能取 Unknown")]
    UnknownInBinary,
    /// 取值个数与变量数不一致。
    #[error("取值个数 {values} 与变量数 {vars} 不一致")]
    ValueLength {
        /// 取值个数。
        values: usize,
        /// 变量数。
        vars: usize,
    },
}

/// 一层：连续若干变量打包在一起。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Level {
    slots: Vec<SlotRadix>,
    weights: Vec<u32>,
    radix: u32,
}

impl Level {
    fn new(slots: Vec<SlotRadix>) -> Self {
        let mut weights = Vec::with_capacity(slots.len());
        let mut radix = 1u32;
        for slot in &slots {
            weights.push(radix);
            radix = radix.saturating_mul(slot.radix());
        }
        Self {
            slots,
            weights,
            radix,
        }
    }

    /// 层基数（= 该层节点的小孩数）。
    pub const fn radix(&self) -> u32 {
        self.radix
    }

    /// 槽位数。
    pub fn len(&self) -> usize {
        self.slots.len()
    }

    /// 是否没有槽位。
    pub fn is_empty(&self) -> bool {
        self.slots.is_empty()
    }

    /// 槽位基数表。
    pub fn slots(&self) -> &[SlotRadix] {
        &self.slots
    }

    /// 层内序号 → 各槽位取值。
    pub fn decode(&self, digit: u32) -> Result<Vec<Ternary>, DomainError> {
        if digit >= self.radix {
            return Err(DomainError::DigitOutOfRange {
                digit,
                radix: self.radix,
            });
        }
        let mut out = Vec::with_capacity(self.slots.len());
        for (slot, weight) in self.slots.iter().zip(&self.weights) {
            let d = (digit / weight) % slot.radix();
            match slot.value(d) {
                Some(v) => out.push(v),
                None => {
                    return Err(DomainError::DigitOutOfRange {
                        digit,
                        radix: self.radix,
                    });
                }
            }
        }
        Ok(out)
    }

    /// 各槽位取值 → 层内序号；`Unknown` 塞进二值位时报错。
    pub fn encode(&self, values: &[Ternary]) -> Result<u32, DomainError> {
        if values.len() != self.slots.len() {
            return Err(DomainError::ValueLength {
                values: values.len(),
                vars: self.slots.len(),
            });
        }
        let mut digit = 0u32;
        for ((slot, weight), value) in self.slots.iter().zip(&self.weights).zip(values) {
            let d = slot.digit(*value).ok_or(DomainError::UnknownInBinary)?;
            digit += d * weight;
        }
        Ok(digit)
    }

    /// 只取某一槽位的取值。
    pub fn value_of(&self, digit: u32, slot: usize) -> Option<Ternary> {
        if digit >= self.radix {
            return None;
        }
        let s = self.slots.get(slot)?;
        s.value((digit / self.weights[slot]) % s.radix())
    }
}

/// 分层打包方案：变量顺序 + 每层切分 + 每变量基数。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Packing {
    vars: Vec<String>,
    levels: Vec<Level>,
    starts: Vec<usize>,
}

impl Packing {
    /// 全三值、每层 1 个变量（即经典「一层一个 trit」）。
    pub fn ternary(vars: Vec<String>) -> Result<Self, DomainError> {
        Self::new(vars, &[], 1)
    }

    /// 全三值、每层 `group` 个变量（`group = 2` 即 radix 9）。
    pub fn packed(vars: Vec<String>, group: usize) -> Result<Self, DomainError> {
        Self::new(vars, &[], group)
    }

    /// 通用构造：`binary` 标记哪些变量是二值的（空 = 全三值）。
    ///
    /// 层按变量顺序连续切分，每层最多 `group` 个变量；层基数是组内基数之积，
    /// 因此「2 个 trit + 1 个 bit」这种混合层会自然出现（radix 12）。
    pub fn new(vars: Vec<String>, binary: &[bool], group: usize) -> Result<Self, DomainError> {
        if group == 0 {
            return Err(DomainError::EmptyGroup);
        }
        if !binary.is_empty() && binary.len() != vars.len() {
            return Err(DomainError::MaskLength {
                mask: binary.len(),
                vars: vars.len(),
            });
        }
        for (i, name) in vars.iter().enumerate() {
            if vars[..i].iter().any(|other| other == name) {
                return Err(DomainError::DuplicateVariable(name.clone()));
            }
        }
        let mut levels = Vec::new();
        let mut starts = Vec::new();
        for chunk in 0..vars.len().div_ceil(group) {
            let lo = chunk * group;
            let hi = (lo + group).min(vars.len());
            starts.push(lo);
            let slots = (lo..hi)
                .map(|i| {
                    if binary.get(i).copied().unwrap_or(false) {
                        SlotRadix::Binary
                    } else {
                        SlotRadix::Ternary
                    }
                })
                .collect();
            levels.push(Level::new(slots));
        }
        Ok(Self {
            vars,
            levels,
            starts,
        })
    }

    /// 变量表（决策图的变量顺序）。
    pub fn vars(&self) -> &[String] {
        &self.vars
    }

    /// 变量个数。
    pub fn var_count(&self) -> usize {
        self.vars.len()
    }

    /// 层数（= 决策图深度上限）。
    pub fn level_count(&self) -> usize {
        self.levels.len()
    }

    /// 取一层。
    pub fn level(&self, level: usize) -> Result<&Level, DomainError> {
        self.levels.get(level).ok_or(DomainError::LevelOutOfRange {
            level,
            levels: self.levels.len(),
        })
    }

    /// 取一层的基数。
    pub fn radix(&self, level: usize) -> Result<u32, DomainError> {
        Ok(self.level(level)?.radix())
    }

    /// 层覆盖的全局变量区间 `[lo, hi)`。
    pub fn span(&self, level: usize) -> Result<(usize, usize), DomainError> {
        let l = self.level(level)?;
        let lo = self.starts[level];
        Ok((lo, lo + l.len()))
    }

    /// 变量 → `(层, 槽位)`。
    pub fn slot_of(&self, var: usize) -> Option<(usize, usize)> {
        if var >= self.vars.len() {
            return None;
        }
        let level = self.starts.partition_point(|&start| start <= var) - 1;
        Some((level, var - self.starts[level]))
    }

    /// 变量名 → 全局变量下标。
    pub fn var_id(&self, name: &str) -> Option<usize> {
        self.vars.iter().position(|v| v == name)
    }

    /// 全局取值 → 层内序号。
    pub fn digit_at(&self, level: usize, values: &[Ternary]) -> Result<u32, DomainError> {
        let (lo, hi) = self.span(level)?;
        if values.len() != self.vars.len() {
            return Err(DomainError::ValueLength {
                values: values.len(),
                vars: self.vars.len(),
            });
        }
        self.level(level)?.encode(&values[lo..hi])
    }

    /// 各层层内序号 → 全局取值（缺失的层按序号 0 展开）。
    pub fn flatten(&self, digits: &[u32]) -> Result<Vec<Ternary>, DomainError> {
        let mut values = Vec::with_capacity(self.vars.len());
        for (index, level) in self.levels.iter().enumerate() {
            let digit = digits.get(index).copied().unwrap_or(0);
            values.extend(level.decode(digit)?);
        }
        Ok(values)
    }

    /// 全局取值 → [`trit_eval::assignment_index`] 编号。
    pub fn to_index(&self, values: &[Ternary]) -> Option<u64> {
        if values.len() != self.vars.len() {
            return None;
        }
        let mut assignment = Assignment::new();
        for (name, value) in self.vars.iter().zip(values) {
            assignment.set(name.clone(), *value);
        }
        assignment_index(&assignment, &self.vars)
    }

    /// [`trit_eval::assignment_index`] 编号 → 全局取值。
    pub fn from_index(&self, index: u64) -> Vec<Ternary> {
        let assignment = decode_assignment(index, &self.vars);
        self.vars
            .iter()
            .map(|name| assignment.get(name).unwrap_or(Ternary::Unknown))
            .collect()
    }

    /// 整个变量域的赋值个数 `3^n`；溢出 `u64` 时返回 `None`。
    pub fn assignment_count(&self) -> Option<u64> {
        3u64.checked_pow(u32::try_from(self.vars.len()).ok()?)
    }
}

/// 层内序号的基数（供调用方预算分支宽度）。
pub fn level_radix_of(slots: &[SlotRadix]) -> u32 {
    slots
        .iter()
        .fold(1u32, |acc, s| acc.saturating_mul(s.radix()))
}
