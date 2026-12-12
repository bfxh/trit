//! 方案的数据面：一个双线性算法就是一张 `(m, n, k, terms)` 表。
//!
//! 每项 `(u, v, w)` 对应三个线性组合与一个标量乘：
//! `α = ⟨u, A⟩ · ⟨v, B⟩`，然后 `C += α · w`。`u` 是 `m×n`、`v` 是 `n×k`、
//! `w` 是 `m×k`，都按行主序摊平。验证器只信这张表，不信生成它的模型或论文。

use serde_json::Value;
use thiserror::Error;

use crate::rat::{Rat, RatError};

/// 维度上限：超过这个尺寸的恒等式检查不该由一个 CLI 顺手跑完。
pub const MAX_DIMENSION: usize = 64;
/// 项数上限（rank）。
pub const MAX_TERMS: usize = 8192;

/// 方案错误。
#[derive(Debug, Error)]
pub enum TensorError {
    /// JSON 语法或结构错误。
    #[error("JSON 解析失败：{0}")]
    Json(#[from] serde_json::Error),
    /// 形状不一致。
    #[error("形状非法：{0}")]
    Shape(String),
    /// 系数不是整数或 `a/b`。
    #[error("系数非法：{0}")]
    Coefficient(String),
    /// 有理数运算溢出。
    #[error("有理数溢出（{0}）；请把该方案拆小或约分后重试")]
    Overflow(&'static str),
    /// 规模超出验证预算。
    #[error("规模超出验证预算：{0}")]
    TooLarge(String),
    /// 读文件失败。
    #[error("读取失败：{0}")]
    Io(#[from] std::io::Error),
}

impl From<RatError> for TensorError {
    fn from(error: RatError) -> Self {
        Self::Coefficient(error.to_string())
    }
}

/// 一个秩一项：三条线性组合。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Term {
    /// `m×n` 的 A 侧系数，行主序。
    pub u: Vec<Rat>,
    /// `n×k` 的 B 侧系数，行主序。
    pub v: Vec<Rat>,
    /// `m×k` 的 C 侧系数，行主序。
    pub w: Vec<Rat>,
}

/// 一个双线性矩阵乘法方案。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Scheme {
    /// A 的行数，也是 C 的行数。
    pub m: usize,
    /// A 的列数，也是 B 的行数（内积维）。
    pub n: usize,
    /// B 的列数，也是 C 的列数。
    pub k: usize,
    /// 秩一项列表；长度就是乘法个数。
    pub terms: Vec<Term>,
}

impl Scheme {
    /// 构造并检查形状。
    pub fn new(m: usize, n: usize, k: usize, terms: Vec<Term>) -> Result<Self, TensorError> {
        check_dimensions(m, n, k)?;
        if terms.is_empty() {
            return Err(TensorError::Shape("terms 不能为空".to_owned()));
        }
        if terms.len() > MAX_TERMS {
            return Err(TensorError::TooLarge(format!(
                "项数 {} 超过上限 {MAX_TERMS}",
                terms.len()
            )));
        }
        for (index, term) in terms.iter().enumerate() {
            if term.u.len() != m * n {
                return Err(TensorError::Shape(format!(
                    "第 {index} 项的 u 长度 {}，应为 {}",
                    term.u.len(),
                    m * n
                )));
            }
            if term.v.len() != n * k {
                return Err(TensorError::Shape(format!(
                    "第 {index} 项的 v 长度 {}，应为 {}",
                    term.v.len(),
                    n * k
                )));
            }
            if term.w.len() != m * k {
                return Err(TensorError::Shape(format!(
                    "第 {index} 项的 w 长度 {}，应为 {}",
                    term.w.len(),
                    m * k
                )));
            }
        }
        Ok(Self { m, n, k, terms })
    }

    /// 从 JSON 文本构造。系数只收整数与 `"a/b"` 字符串，不收小数。
    pub fn from_json(text: &str) -> Result<Self, TensorError> {
        let root: Value = serde_json::from_str(text)?;
        let m = dimension(&root, "m")?;
        let n = dimension(&root, "n")?;
        let k = dimension(&root, "k")?;
        let items = root
            .get("terms")
            .and_then(Value::as_array)
            .ok_or_else(|| TensorError::Shape("缺少 terms 数组".to_owned()))?;
        let mut terms = Vec::with_capacity(items.len());
        for (index, item) in items.iter().enumerate() {
            let u = coefficients(item, "u", m * n, index)?;
            let v = coefficients(item, "v", n * k, index)?;
            let w = coefficients(item, "w", m * k, index)?;
            terms.push(Term { u, v, w });
        }
        Self::new(m, n, k, terms)
    }

    /// 乘法个数（rank）。
    #[must_use]
    pub fn rank(&self) -> usize {
        self.terms.len()
    }

    /// 朴素乘法的乘法个数。
    #[must_use]
    pub fn naive_rank(&self) -> usize {
        self.m * self.n * self.k
    }

    /// 张量积复合：`self ⊗ other`，尺寸相乘、项数相乘。
    ///
    /// 这是把 2×2 的 Strassen 抬到 4×4、8×8 的标准手段，也拿来当验证器的
    /// 规模测试：49 项、343 项都要逐三元组过一遍。
    pub fn kron(&self, other: &Self) -> Result<Self, TensorError> {
        let m = self
            .m
            .checked_mul(other.m)
            .ok_or(TensorError::Overflow("复合后的行数"))?;
        let n = self
            .n
            .checked_mul(other.n)
            .ok_or(TensorError::Overflow("复合后的内积维"))?;
        let k = self
            .k
            .checked_mul(other.k)
            .ok_or(TensorError::Overflow("复合后的列数"))?;
        check_dimensions(m, n, k)?;
        let count = self
            .rank()
            .checked_mul(other.rank())
            .ok_or(TensorError::TooLarge("复合后的项数溢出".to_owned()))?;
        if count > MAX_TERMS {
            return Err(TensorError::TooLarge(format!("复合后的项数 {count}")));
        }
        let mut terms = Vec::with_capacity(count);
        for left in &self.terms {
            for right in &other.terms {
                terms.push(Term {
                    u: block_product(&left.u, self.m, self.n, &right.u, other.m, other.n)?,
                    v: block_product(&left.v, self.n, self.k, &right.v, other.n, other.k)?,
                    w: block_product(&left.w, self.m, self.k, &right.w, other.m, other.k)?,
                });
            }
        }
        Self::new(m, n, k, terms)
    }
}

/// 分块外积：`out[(i1·h+i2), (j1·w+j2)] = left[i1, j1] · right[i2, j2]`。
fn block_product(
    left: &[Rat],
    rows: usize,
    cols: usize,
    right: &[Rat],
    small_rows: usize,
    small_cols: usize,
) -> Result<Vec<Rat>, TensorError> {
    let out_rows = rows * small_rows;
    let out_cols = cols * small_cols;
    let mut out = vec![Rat::ZERO; out_rows * out_cols];
    for i1 in 0..rows {
        for j1 in 0..cols {
            let lhs = left[i1 * cols + j1];
            if lhs.is_zero() {
                continue;
            }
            for i2 in 0..small_rows {
                for j2 in 0..small_cols {
                    let rhs = right[i2 * small_cols + j2];
                    if rhs.is_zero() {
                        continue;
                    }
                    let value = lhs
                        .checked_mul(rhs)
                        .ok_or(TensorError::Overflow("复合系数"))?;
                    out[(i1 * small_rows + i2) * out_cols + (j1 * small_cols + j2)] = value;
                }
            }
        }
    }
    Ok(out)
}

fn check_dimensions(m: usize, n: usize, k: usize) -> Result<(), TensorError> {
    for (name, value) in [("m", m), ("n", n), ("k", k)] {
        if value == 0 || value > MAX_DIMENSION {
            return Err(TensorError::Shape(format!(
                "{name} = {value}，要求 1..={MAX_DIMENSION}"
            )));
        }
    }
    Ok(())
}

fn dimension(root: &Value, key: &str) -> Result<usize, TensorError> {
    let raw = root
        .get(key)
        .and_then(Value::as_u64)
        .ok_or_else(|| TensorError::Shape(format!("缺少整数 {key}")))?;
    usize::try_from(raw).map_err(|_| TensorError::Shape(format!("{key} 超出 usize")))
}

fn coefficients(
    item: &Value,
    key: &str,
    expected: usize,
    index: usize,
) -> Result<Vec<Rat>, TensorError> {
    let items = item
        .get(key)
        .and_then(Value::as_array)
        .ok_or_else(|| TensorError::Shape(format!("第 {index} 项缺少 {key} 数组")))?;
    if items.len() != expected {
        return Err(TensorError::Shape(format!(
            "第 {index} 项的 {key} 长度 {}，应为 {expected}",
            items.len()
        )));
    }
    items
        .iter()
        .map(|value| match value {
            Value::Number(number) => {
                let raw = number.as_i64().ok_or_else(|| {
                    TensorError::Coefficient(format!("第 {index} 项 {key} 有非整数：{number}"))
                })?;
                Ok(Rat::new(i128::from(raw), 1)?)
            }
            Value::String(text) => Ok(Rat::parse(text)?),
            other => Err(TensorError::Coefficient(format!(
                "第 {index} 项 {key} 有非法字面量：{other}"
            ))),
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    const STRASSEN: &str = include_str!("../schemes/strassen_2x2x2.json");
    const NAIVE: &str = include_str!("../schemes/naive_2x2x2.json");

    #[test]
    fn parses_samples() {
        let strassen = Scheme::from_json(STRASSEN).expect("样例合法");
        assert_eq!((strassen.m, strassen.n, strassen.k), (2, 2, 2));
        assert_eq!(strassen.rank(), 7);
        let naive = Scheme::from_json(NAIVE).expect("样例合法");
        assert_eq!(naive.rank(), 8);
    }

    #[test]
    fn rejects_bad_shapes_and_floats() {
        let bad_len = r#"{"m":2,"n":2,"k":2,"terms":[{"u":[1],"v":[1,0,0,0],"w":[1,0,0,0]}]}"#;
        assert!(matches!(
            Scheme::from_json(bad_len),
            Err(TensorError::Shape(_))
        ));
        let float = r#"{"m":1,"n":1,"k":1,"terms":[{"u":[0.5],"v":[1],"w":[1]}]}"#;
        assert!(matches!(
            Scheme::from_json(float),
            Err(TensorError::Coefficient(_))
        ));
        let empty = r#"{"m":1,"n":1,"k":1,"terms":[]}"#;
        assert!(matches!(
            Scheme::from_json(empty),
            Err(TensorError::Shape(_))
        ));
    }

    #[test]
    fn kron_doubles_the_size() {
        let strassen = Scheme::from_json(STRASSEN).expect("样例合法");
        let square = strassen.kron(&strassen).expect("复合合法");
        assert_eq!((square.m, square.n, square.k), (4, 4, 4));
        assert_eq!(square.rank(), 49);
    }
}
