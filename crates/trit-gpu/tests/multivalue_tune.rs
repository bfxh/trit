//! 多值内核设备档案缓存：trit-gpu-id 指纹 + 候选选择 + 文本/落盘往返。
#![cfg(feature = "gpu")]

use std::path::PathBuf;

use trit_gpu::device_id;
use trit_gpu::multivalue::{B4Op, MultiValueGpu, ValueMode};
use trit_gpu::wf32_tune_state::multivalue_tune::{
    MvKernel, MvTuneCache, MvTuneRecord, MvWorkload, candidates, decide, pick_measured,
    profile_fingerprint, profile_fingerprint_id,
};

#[test]
fn device_profile_fingerprint_is_stable_and_distinct() {
    let a = profile_fingerprint_id("pci:0000:81:00.0");
    let b = profile_fingerprint_id("pci:0000:81:00.0");
    let c = profile_fingerprint_id("uuid:8680677d060000000002000000000000");
    assert_eq!(a, b);
    assert_ne!(a, c);
    assert_ne!(a, 0);
    if let Some(dev) = device_id::scan()
        .physical
        .into_iter()
        .find(|d| d.is_discrete)
    {
        assert_eq!(profile_fingerprint(&dev), profile_fingerprint_id(&dev.id));
    }
}

#[test]
fn multivalue_cache_selects_candidates_by_device_profile() {
    let gpu = MultiValueGpu::new().expect("多值缓存测试需要 GPU adapter");
    let inv = device_id::scan();
    let dev = inv
        .physical
        .iter()
        .find(|d| d.is_discrete)
        .or_else(|| inv.physical.first())
        .expect("至少一张物理 GPU");
    let fp = profile_fingerprint(dev);
    let workload = MvWorkload {
        op: B4Op::And,
        mode: ValueMode::Belnap4,
        elems: 64,
    };
    let supported = candidates(&gpu);
    if gpu.uses_raw_resident() {
        assert_eq!(
            supported,
            vec![MvKernel::RawResident, MvKernel::WgpuPipeline]
        );
        assert_eq!(
            decide(&gpu, dev, workload, &MvTuneCache::new()),
            MvKernel::RawResident
        );
    } else {
        assert_eq!(supported, vec![MvKernel::WgpuPipeline]);
        assert_eq!(
            decide(&gpu, dev, workload, &MvTuneCache::new()),
            MvKernel::WgpuPipeline
        );
    }

    let mut cache = MvTuneCache::new();
    assert!(cache.is_empty());
    let rec = MvTuneRecord {
        fingerprint: fp,
        op: workload.op,
        mode: workload.mode,
        elems: workload.elems,
        kernel: MvKernel::WgpuPipeline,
        median_us: 12.3456,
        reps: 5,
        reason: "measured".into(),
    };
    cache.record(rec);
    assert_eq!(cache.len(), 1);
    assert_eq!(cache.lookup(fp, workload), Some(MvKernel::WgpuPipeline));
    assert_eq!(cache.lookup(fp + 1, workload), None);
    assert_eq!(decide(&gpu, dev, workload, &cache), MvKernel::WgpuPipeline);

    let text = cache.to_text();
    assert!(text.starts_with("v1|"));
    let back = MvTuneCache::from_text(&format!("garbage\nv9|bad\n{text}"));
    assert_eq!(back.len(), 1);
    assert_eq!(back.lookup(fp, workload), Some(MvKernel::WgpuPipeline));
    assert!(back.to_text().contains("12.3456|5|measured"));

    let path: PathBuf =
        std::env::temp_dir().join(format!("trit_mv_tune_cache_{}.txt", std::process::id()));
    cache.save_to(&path).expect("save mv tune cache");
    let loaded = MvTuneCache::load(&path);
    assert_eq!(loaded.lookup(fp, workload), Some(MvKernel::WgpuPipeline));
    let _ = std::fs::remove_file(&path);

    assert_eq!(
        pick_measured(
            &[
                (MvKernel::RawResident, 12.0),
                (MvKernel::WgpuPipeline, 10.0)
            ],
            &[MvKernel::RawResident, MvKernel::WgpuPipeline],
        ),
        Some(MvKernel::WgpuPipeline)
    );
    assert_eq!(
        pick_measured(
            &[(MvKernel::RawResident, 1.0), (MvKernel::WgpuPipeline, 10.0)],
            &[MvKernel::WgpuPipeline],
        ),
        Some(MvKernel::WgpuPipeline)
    );
    assert_eq!(
        pick_measured(
            &[(MvKernel::WgpuPipeline, f64::NAN)],
            &[MvKernel::WgpuPipeline]
        ),
        None
    );
}
