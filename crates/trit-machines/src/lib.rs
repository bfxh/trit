//! 三值小部件实验层（`publish = false`，不属于稳定 API）：五个独立的小机器，都用三值当一等值：
//!
//! - [`vm`]：三值栈式解释器。`X` 条件会**分叉**而不是猜；结论是「所有路径同值 / 多个可能值 / 截断」。
//! - [`native`]：NTVM-1 原生三值向量机：81-lane 三值寄存器、K3/F3 原生指令、BR3 分支、tryte 编码。
//! - [`ca`]：三值一维元胞自动机（总istic，`3^7 = 2187` 条规则可整片枚举）。
//! - [`snn`]：三值权重脉冲神经元网络（`{-1,0,+1}` 突触、整数膜电位、不应期）。
//! - [`graded`]：`snn` 之上的分级回路——自主搜寻 → 等待 → 双向/散布交流 → 收敛结论。

#![forbid(unsafe_code)]

pub use native::LANES as NATIVE_LANES;

pub mod ca;
pub mod graded;
pub mod native;
pub mod snn;
pub mod vm;
