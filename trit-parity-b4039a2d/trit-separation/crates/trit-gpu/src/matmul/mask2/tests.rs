use super::*;

// An address-model test, not a performance counter or a substitute for GPU readback.
fn slot(line: usize, w: usize) -> usize {
    (line << 4) | (w ^ (line & 15))
}
#[test]
fn k16_destinations_bijection_and_per_instruction_banks() {
    let mut a = [0u8; 256];
    let mut b = [0u8; 512];
    for warp in 0..2 {
        for step in 0..4 {
            let mut banks = [0u8; 32];
            for lane in 0..32 {
                let tid = warp * 32 + lane;
                let line = (tid >> 4) + 4 * step;
                let w = tid & 15;
                let t = slot(line, w);
                let t16 = slot(line + 16, w);
                assert_eq!(t % 32, t16 % 32); // separate store instructions
                banks[t % 32] += 1;
                a[t] += 1;
                b[t] += 1;
                b[t16] += 1;
            }
            assert_eq!(banks, [1; 32]);
        }
        for w in 0..16 {
            // One scalar load: repeats of the very same address are broadcasts.
            for (axis, d) in [(0, 0), (0, 8), (1, 0), (1, 8), (1, 16), (1, 24)] {
                let mut banks = [None; 32];
                for lane in 0..32 {
                    let tid = 32 * warp + lane;
                    let line = if axis == 0 { tid / 8 } else { tid % 8 };
                    let idx = slot(line, w) ^ ((d << 4) | (d & 15));
                    assert_eq!(idx, slot(line + d, w));
                    if let Some(prev) = banks[idx % 32].replace(idx) {
                        assert_eq!(prev, idx);
                    }
                }
            }
        }
    }
    assert_eq!(a, [1; 256]);
    assert_eq!(b, [1; 512]);
}

#[test]
fn slab_timing_pairs_are_adjacent_and_fifth_round_is_counterbalanced() {
    let mut first = [0; 4];
    for r in 0..SAMPLES {
        for mirror in [false, true] {
            let row = std::array::from_fn::<_, 4, _>(|i| {
                SLAB_ORDER[r % 4][if mirror { 3 - i } else { i }]
            });
            let mut sorted = row;
            sorted.sort();
            assert_eq!(sorted, [0, 1, 2, 3]);
            for pair in row.as_chunks::<2>().0 {
                assert_eq!(pair[0] / 2, pair[1] / 2);
                first[pair[0]] += 1;
            }
        }
    }
    assert_eq!(first, [SAMPLES; 4]);
}

#[test]
#[ignore = "requires Vulkan; run explicitly, absence is an error"]
fn k16_runs_on_a_device_requested_with_only_six_kib_shared() {
    let g = pollster::block_on(async {
        let mut desc = wgpu::InstanceDescriptor::new_without_display_handle();
        desc.backends = wgpu::Backends::VULKAN;
        let instance = wgpu::Instance::new(desc);
        let adapter = instance
            .request_adapter(&wgpu::RequestAdapterOptions::default())
            .await
            .expect("Vulkan adapter");
        let info = adapter.get_info();
        let mut limits = adapter.limits();
        assert!(limits.max_compute_workgroup_storage_size >= 6144);
        limits.max_compute_workgroup_storage_size = 6144;
        let (device, queue) = adapter
            .request_device(&wgpu::DeviceDescriptor {
                required_limits: limits,
                required_features: wgpu::Features::empty(),
                ..Default::default()
            })
            .await
            .expect("device with a 6144-byte per-WG limit");
        TrialDevice(Gpu {
            info,
            device,
            queue,
            usage: wgpu::BufferUsages::STORAGE,
        })
    });
    assert_eq!(g.limits().max_compute_workgroup_storage_size, 6144);
    let inp = Inputs::generate(17, 1025, 33); // final one-word slice contributes
    let err = g
        .plan(&inp, &[Kernel::Mask2])
        .err()
        .expect("12 KiB plan must not fit");
    assert!(err.contains("12288 shared bytes"));
    let kinds = [Kernel::Mask2K16, Kernel::Mask2K16Split2];
    let p = g.plan(&inp, &kinds).unwrap();
    for k in kinds {
        assert_eq!(p.run_checked(k).unwrap().len(), inp.m * inp.n);
    }
    eprintln!(
        "{} / {:?}: K16 and K16 S2 exact at 6144 B; K32 rejected",
        g.info().name,
        g.info().backend
    );
}
