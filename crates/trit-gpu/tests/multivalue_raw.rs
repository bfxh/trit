//! `MultiValueGpu` 挂接 `trit-gpu-raw` 常驻命令缓冲的验收：
//! 容量跨调用复用、增长后可回落、与 wgpu 兜底路径逐元素一致。

#![cfg(feature = "gpu")]

use trit_belnap::B4;
use trit_gpu::device_id;
use trit_gpu::multivalue::{
    B4Op, ChainOp, MultiValueGpu, ValueMode, reference_b4, reference_chain,
};
use trit_mv::{Chain, TNorm};

#[test]
fn raw_resident_path_reuses_capacity_and_grows_on_demand() {
    let Some(gpu) = MultiValueGpu::new() else {
        println!("没有可用 GPU，跳过");
        return;
    };
    if !gpu.uses_raw_resident() {
        println!("非 Vulkan 平台，跳过常驻路径断言");
        return;
    }
    let a: Vec<B4> = (0..70)
        .map(|i| [B4::N, B4::F, B4::T, B4::B][i % 4])
        .collect();
    let b: Vec<B4> = (0..70)
        .map(|i| [B4::T, B4::B, B4::N, B4::F][i % 4])
        .collect();
    let want: Vec<B4> = a
        .iter()
        .zip(&b)
        .map(|(&x, &y)| reference_b4(B4Op::And, ValueMode::Belnap4, x, y))
        .collect();
    for _ in 0..3 {
        assert_eq!(
            gpu.b4_apply(B4Op::And, ValueMode::Belnap4, &a, &b).unwrap(),
            want
        );
    }
    let (b4_words, counts_words, _) = gpu.raw_capacities().unwrap();
    assert_eq!(b4_words, 64, "70 元素 = 3 字，首次规划取 64 字下限");
    assert_eq!(counts_words, 0, "未调用 counts 前不应创建它的规划");

    // 超过 64 字（2048 元素）后容量按 2 的幂增长到 128。
    let big: Vec<B4> = (0..2050)
        .map(|i| [B4::T, B4::F, B4::B, B4::N][i % 4])
        .collect();
    assert_eq!(
        gpu.b4_apply(B4Op::Not, ValueMode::Belnap4, &big, &[])
            .unwrap(),
        big.iter()
            .map(|&x| reference_b4(B4Op::Not, ValueMode::Belnap4, x, x))
            .collect::<Vec<_>>()
    );
    let (b4_words, _, _) = gpu.raw_capacities().unwrap();
    assert_eq!(b4_words, 128, "2050 元素 = 65 字，应增长到 128 字");
    assert_eq!(
        gpu.b4_apply(B4Op::And, ValueMode::Belnap4, &a, &b).unwrap(),
        want
    );
    assert_eq!(
        gpu.raw_capacities().unwrap().0,
        128,
        "回落到小批量后不应缩小或重建容量规划"
    );

    assert_eq!(
        gpu.b4_counts(&[B4::N, B4::F, B4::T, B4::B]),
        trit_gpu::multivalue::count_b4(&[B4::N, B4::F, B4::T, B4::B])
    );
    let (_, counts_words, _) = gpu.raw_capacities().unwrap();
    assert_eq!(counts_words, 64);
    let chain = Chain::new(4).unwrap();
    let ca = vec![0u32, 1, 2, 3, 4];
    let cb = vec![4u32, 3, 2, 1, 0];
    let got = gpu
        .chain_apply(chain, ChainOp::TNorm, TNorm::Lukasiewicz, &ca, &cb)
        .unwrap();
    let want_chain: Vec<u32> = ca
        .iter()
        .zip(&cb)
        .map(|(&x, &y)| reference_chain(chain, ChainOp::TNorm, TNorm::Lukasiewicz, x, y).unwrap())
        .collect();
    assert_eq!(got, want_chain);
    let (_, _, chain_elems) = gpu.raw_capacities().unwrap();
    assert_eq!(chain_elems, 64);
}

#[test]
fn raw_and_fallback_wgpu_paths_agree() {
    let Ok(opened) = device_id::open(0, wgpu::Features::empty()) else {
        println!("没有可用 GPU，跳过");
        return;
    };
    let raw_device = opened.device.clone();
    let raw_queue = opened.queue.clone();
    let raw = MultiValueGpu::from_opened(opened);
    if !raw.uses_raw_resident() {
        println!("非 Vulkan 平台，跳过路径对照");
        return;
    }
    let fallback = MultiValueGpu::from_device(raw_device, raw_queue);
    let a = vec![B4::N, B4::F, B4::T, B4::B, B4::T, B4::N];
    let b = vec![B4::B, B4::N, B4::T, B4::F, B4::F, B4::T];
    for op in [B4Op::And, B4Op::Xor, B4Op::Implies, B4Op::Conflation] {
        assert_eq!(
            raw.b4_apply(op, ValueMode::Belnap4, &a, &b).unwrap(),
            fallback.b4_apply(op, ValueMode::Belnap4, &a, &b).unwrap(),
            "op={op:?}"
        );
    }
    assert_eq!(raw.b4_counts(&a), fallback.b4_counts(&a));
    let chain = Chain::new(3).unwrap();
    let ca = vec![0u32, 1, 2, 3, 2, 1];
    let cb = vec![3u32, 2, 1, 0, 3, 1];
    for op in [ChainOp::Neg, ChainOp::TNorm, ChainOp::Residuum] {
        assert_eq!(
            raw.chain_apply(chain, op, TNorm::Minimum, &ca, &cb)
                .unwrap(),
            fallback
                .chain_apply(chain, op, TNorm::Minimum, &ca, &cb)
                .unwrap(),
            "op={op:?}"
        );
    }
}
