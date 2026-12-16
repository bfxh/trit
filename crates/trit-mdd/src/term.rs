//! 变量与指数向量：多变量多项式的公共词表。
//!
//! 变量是定长的，不做 `Vec<u16>`：多项式乘法是这条链上最热的循环，`Vec` 会让每次
//! 取指数都多一次指针跳转；八个 `u16` 是 16 字节，正好是一个 SIMD 寄存器的宽度。
//! 没用到的高维槽恒为 0，所以三维式子的行为和以前逐字一致。

/// 变量个数。指数向量是定长数组，八个维度一起参与运算；没用到的槽恒为 0。
pub const VAR_COUNT: usize = 8;

/// 变量名，按 `Var` 的下标排列。
const VAR_NAMES: [&str; VAR_COUNT] = ["x", "y", "z", "w", "u", "v", "p", "q"];

/// 变量下标：`0 = x`、`1 = y`、`2 = z`、`3 = w`、`4 = u`、`5 = v`、`6 = p`、`7 = q`。
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct Var(pub u8);

impl Var {
    /// `x`。
    pub const X: Self = Self(0);
    /// `y`。
    pub const Y: Self = Self(1);
    /// `z`。
    pub const Z: Self = Self(2);

    /// 从小写单字母变量名解析；不是变量名就是 `None`。
    pub fn from_name(name: u8) -> Option<Self> {
        VAR_NAMES
            .iter()
            .position(|&known| known.as_bytes()[0] == name)
            .map(|index| Self(index as u8))
    }

    /// 变量名。
    pub fn name(self) -> &'static str {
        VAR_NAMES.get(usize::from(self.0)).copied().unwrap_or("?")
    }
}

/// 单项式的指数向量（低维在前，`[x, y, z, w, u, v, p, q]`）。
pub type Term = [u16; VAR_COUNT];

/// 把指数向量印成 `x^2*y` 这样；零指数与一次幂都省略。
pub fn fmt_term(term: &Term) -> String {
    let mut out = String::new();
    for (index, &exp) in term.iter().enumerate() {
        if exp == 0 {
            continue;
        }
        let name = VAR_NAMES.get(index).copied().unwrap_or("?");
        if !out.is_empty() {
            out.push('*');
        }
        match exp {
            1 => out.push_str(name),
            _ => {
                out.push_str(name);
                out.push('^');
                out.push_str(&exp.to_string());
            }
        }
    }
    if out.is_empty() {
        out.push('1');
    }
    out
}

/// 证书与序列化里一项要写几个指数：裁到最高非零维，至少 3 个。
///
/// 三维式子的输出和以前逐字一致（仍是 `[x, y, z]` 三个数），四维以上才多写。
pub fn term_axes(term: &Term) -> usize {
    term.iter()
        .rposition(|&exp| exp != 0)
        .map_or(3, |last| (last + 1).max(3))
}
