use super::*;
use trit_gpu::matmul_wf32_plan::Backend;

#[test]
fn kernel_pick_covers_three_shapes() {
    assert_eq!(Wf32Kernel::pick(16, 16), Wf32Kernel::Tiled);
    assert_eq!(Wf32Kernel::pick(15, 64), Wf32Kernel::Reg4);
    assert_eq!(Wf32Kernel::pick(64, 4), Wf32Kernel::Reg4);
    assert_eq!(Wf32Kernel::pick(64, 3), Wf32Kernel::Scalar);
    assert_eq!(Wf32Kernel::pick(7, 3), Wf32Kernel::Scalar);
}

#[test]
fn adaptive_matches_dense_reference_and_caches_kernel() {
    let Some(gpu) = Wf32Gpu::new() else {
        eprintln!("no adapter");
        return;
    };
    for (m, n, k) in [(7usize, 9, 65), (128, 64, 257), (256, 128, 512)] {
        let mut a = trit_rows(m, k, 5).0;
        if k == 65 {
            a[..k].fill(0);
            a[k..k + 64].fill(0);
            a[k + 64] = -1;
        }
        if k == 512 {
            for (i, v) in a.iter_mut().enumerate() {
                if i % 31 != 0 {
                    *v = 0;
                }
            }
        }
        let (mut pos, neg) = pack_rows(&a, k);
        if k == 65 {
            for word in pos.as_chunks_mut::<3>().0 {
                word[2] |= !1u32;
            }
        }
        let b = activations(n, k, 7);
        let mut route = gpu.adaptive_plan((m, n, k), &pos, &neg, &b, 5);
        let (cpu, device) = route.medians_ms();
        eprintln!(
            "{m}x{n}x{k} CPU {cpu:.6} ms GPU {device:.6} ms {:?} {:?}",
            route.backend(),
            route.gpu_kernel()
        );
        assert_eq!(
            route.backend(),
            if device < cpu {
                Backend::Gpu
            } else {
                Backend::Cpu
            }
        );
        let plan = gpu.plan(m, n, k, &pos, &neg, &b);
        assert_eq!(plan.kernel_for(None), route.gpu_kernel());
        assert_eq!(plan.autotune(0), route.gpu_kernel());
        assert_eq!(
            plan.kernel_for(Some(Wf32Kernel::Scalar)),
            Wf32Kernel::Scalar
        );
        for seed in [7, 13] {
            let b = activations(n, k, seed);
            plan.set_activations(&b);
            let expected = cpu_wf32(m, n, k, &a, &b);
            assert_close(&plan.run(Some(Wf32Kernel::Sparse)), &expected, "sparse");
            assert_close(&plan.run(None), &expected, "tuned");
            assert_close(&route.run(&b), &expected, "adaptive");
        }
    }
}
