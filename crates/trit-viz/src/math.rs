use std::ops::{Add, Div, Mul, Neg, Sub};

/// 右手系三维向量，使用 `f64` 保证跨平台确定性。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Vec3 {
    /// X 分量。
    pub x: f64,
    /// Y 分量。
    pub y: f64,
    /// Z 分量。
    pub z: f64,
}

impl Vec3 {
    /// 由三个分量构造向量。
    pub const fn new(x: f64, y: f64, z: f64) -> Self {
        Self { x, y, z }
    }

    /// 由数组构造向量。
    pub const fn from_array(v: [f64; 3]) -> Self {
        Self {
            x: v[0],
            y: v[1],
            z: v[2],
        }
    }

    /// 转成 `[x, y, z]`。
    pub const fn to_array(self) -> [f64; 3] {
        [self.x, self.y, self.z]
    }

    /// 内积。
    pub fn dot(self, other: Self) -> f64 {
        self.x * other.x + self.y * other.y + self.z * other.z
    }

    /// 叉积。
    pub fn cross(self, other: Self) -> Self {
        Self {
            x: self.y * other.z - self.z * other.y,
            y: self.z * other.x - self.x * other.z,
            z: self.x * other.y - self.y * other.x,
        }
    }

    /// 长度平方。
    pub fn length_squared(self) -> f64 {
        self.dot(self)
    }

    /// 欧氏长度。
    pub fn length(self) -> f64 {
        self.length_squared().sqrt()
    }

    /// 单位化；零向量或非有限向量返回 `None`。
    pub fn normalized(self) -> Option<Self> {
        let length = self.length();
        if !length.is_finite() || length == 0.0 {
            return None;
        }
        Some(self / length)
    }

    /// 三个分量是否全为有限数。
    pub fn is_finite(self) -> bool {
        self.x.is_finite() && self.y.is_finite() && self.z.is_finite()
    }
}

impl From<[f64; 3]> for Vec3 {
    fn from(value: [f64; 3]) -> Self {
        Self::from_array(value)
    }
}

impl From<Vec3> for [f64; 3] {
    fn from(value: Vec3) -> Self {
        value.to_array()
    }
}

impl Add for Vec3 {
    type Output = Self;
    fn add(self, rhs: Self) -> Self {
        Self::new(self.x + rhs.x, self.y + rhs.y, self.z + rhs.z)
    }
}

impl Sub for Vec3 {
    type Output = Self;
    fn sub(self, rhs: Self) -> Self {
        Self::new(self.x - rhs.x, self.y - rhs.y, self.z - rhs.z)
    }
}

impl Neg for Vec3 {
    type Output = Self;
    fn neg(self) -> Self {
        Self::new(-self.x, -self.y, -self.z)
    }
}

impl Mul<f64> for Vec3 {
    type Output = Self;
    fn mul(self, rhs: f64) -> Self {
        Self::new(self.x * rhs, self.y * rhs, self.z * rhs)
    }
}

impl Div<f64> for Vec3 {
    type Output = Self;
    fn div(self, rhs: f64) -> Self {
        Self::new(self.x / rhs, self.y / rhs, self.z / rhs)
    }
}

/// 行主序 4×4 齐次矩阵。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Mat4 {
    rows: [[f64; 4]; 4],
}

impl Mat4 {
    /// 单位矩阵。
    pub const IDENTITY: Self = Self {
        rows: [
            [1.0, 0.0, 0.0, 0.0],
            [0.0, 1.0, 0.0, 0.0],
            [0.0, 0.0, 1.0, 0.0],
            [0.0, 0.0, 0.0, 1.0],
        ],
    };

    /// 由行主序数组构造矩阵。
    pub const fn from_rows(rows: [[f64; 4]; 4]) -> Self {
        Self { rows }
    }

    /// 左乘齐次列向量。
    pub fn transform_homogeneous(self, v: [f64; 4]) -> [f64; 4] {
        let mut out = [0.0; 4];
        for (slot, row) in out.iter_mut().zip(self.rows) {
            *slot = row[0] * v[0] + row[1] * v[1] + row[2] * v[2] + row[3] * v[3];
        }
        out
    }

    /// 左乘点（等价于齐次坐标 `[x, y, z, 1]`），返回 `[x, y, z, w]`。
    pub fn transform_point(self, point: Vec3) -> [f64; 4] {
        self.transform_homogeneous([point.x, point.y, point.z, 1.0])
    }
}

impl Mul for Mat4 {
    type Output = Self;

    fn mul(self, rhs: Self) -> Self {
        let mut rows = [[0.0; 4]; 4];
        for (out_row, left_row) in rows.iter_mut().zip(self.rows) {
            for j in 0..4 {
                out_row[j] = left_row[0] * rhs.rows[0][j]
                    + left_row[1] * rhs.rows[1][j]
                    + left_row[2] * rhs.rows[2][j]
                    + left_row[3] * rhs.rows[3][j];
            }
        }
        Self { rows }
    }
}
