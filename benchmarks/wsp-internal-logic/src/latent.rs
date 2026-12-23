//! 隐空间四个最小实验（E1–E4）的复算入口：`--latent`。
//!
//! 对应 `docs/research/WSP-LATENT-SPACE.md` 的 E1–E4：
//! - E1：合成 QAT 参数潜空间 + 可选真实 MiniLM 6 层 query.weight 复算；
//! - E2：激活隐空间 census（隐藏类、预激活参与率、状态确定性、最小坐标子集）；
//! - E3：合成编辑几何 + 同稀疏度随机基线 + 可训练小网络任务向量；
//! - E4：离散码本条件生成 toy 的手写对照 + 可训练三值生成器。
//!
//! 这是有界实验读数，不把 E1 的合成小层、E3 的小网络训练或 E4 的 toy 外推到 f32 大模型。

mod e1;
mod e2;
mod e3;
mod e4;
mod util;

/// `--latent` 入口：带 `--real` 时走真实 MiniLM 复算，否则跑合成/训练 E1–E4。
pub fn dispatch(args: &[String]) {
    if args.iter().any(|a| a == "--real") {
        demo_real();
    } else {
        demo();
    }
}

/// `--latent`：依次打印 E1–E4 读数。
pub fn demo() {
    e1::synthetic();
    e2::census();
    e3::synthetic();
    e3::trained_tasks();
    e4::demo();
}

/// `--latent --real`：从 `TRIT_MINILM_SAFETENSORS` 读取真实 MiniLM 权重做 E1 复算。
pub fn demo_real() {
    let path = std::env::var("TRIT_MINILM_SAFETENSORS")
        .expect("请设 TRIT_MINILM_SAFETENSORS 指向 all-MiniLM-L6-v2 的 model.safetensors");
    e1::real(&path);
}
