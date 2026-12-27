//! 隐空间最小实验（E1–E5）的复算入口：`--latent`。
//! 对应 `docs/research/WSP-LATENT-SPACE.md`：E1 参数潜空间、E2 激活隐空间、
//! E3 任务向量编辑几何/冲突/语义距离、E4 条件生成 toy 与随机 VAE、E5 隐藏状态商空间审计。
//! 这是有界实验读数，不外推到 f32 大模型。

mod e1;
mod e2;
mod e3;
mod e4;
mod e5;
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
    e5::run();
}

/// `--latent --real`：从 `TRIT_MINILM_SAFETENSORS` 读取真实 MiniLM 权重做 E1 复算。
pub fn demo_real() {
    let path = std::env::var("TRIT_MINILM_SAFETENSORS")
        .expect("请设 TRIT_MINILM_SAFETENSORS 指向 all-MiniLM-L6-v2 的 model.safetensors");
    e1::real(&path);
}
