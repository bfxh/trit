//! 把双线性矩阵乘法方案当**数据**，用精确有理数逐三元组判定真伪。
//!
//! 一个方案就是 `(m, n, k)` 加若干秩一项：`α_s = ⟨u_s, A⟩ · ⟨v_s, B⟩`，
//! `C = Σ_s α_s · w_s`。方案成立，当且仅当对全部六元组 `(i1, j1, j2, l2, i3, l3)` 都有
//! `Σ_s u_s[i1, j1] · v_s[j2, l2] · w_s[i3, l3] == δ(i1, i3)·δ(j1, j2)·δ(l2, l3)`。这个 crate 只做这一件事，外加
//! 把 rank、加法数、系数位宽和递归指数写成可复核的读数。
//!
//! 为什么要有它：论文与模型给出的「新记录」都只是声明，真正能站住的只有显式分解。
//! 判定不该依赖浮点容差，也不该依赖生成者的自证——所以这里全程 `i128` 有理数，
//! 溢出就报错，不给「近似成立」留口子。
//!
//! 边界：只验证**给定**方案——不搜索新方案、不做递归引擎、不碰浮点精度；`trit-gpu` 的三值 matmul 是运行期内核，和这里的「方案证明」是两件事。
//!
//! ```text
//! cargo run -p trit-tensor -- verify crates/trit-tensor/schemes/strassen_2x2x2.json
//! cargo run -p trit-tensor -- self-check
//! ```

#![forbid(unsafe_code)]

pub mod catalog;
pub mod rat;
pub mod scheme;
pub mod verify;

pub use rat::{Rat, RatError};
pub use scheme::{MAX_DIMENSION, MAX_TERMS, Scheme, TensorError, Term};
pub use verify::{BadTriple, Certificate, CertifyError, certify};
