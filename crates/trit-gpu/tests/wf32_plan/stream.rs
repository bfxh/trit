#![cfg(not(target_arch = "wasm32"))]

use super::*;

#[test]
fn stream_wraparound_backpressure_and_drain() {
    let Some(gpu) = Wf32Gpu::new() else {
        eprintln!("无 GPU adapter，跳过");
        return;
    };
    let (m, n, k) = (19, 17, 65);
    let (a, ap, an) = trit_rows(m, k, 2);
    let frames: Vec<_> = (0..13).map(|s| activations(n, k, s)).collect();
    let want: Vec<_> = frames.iter().map(|b| cpu_wf32(m, n, k, &a, b)).collect();
    for (depth, kernel) in [
        (1, Wf32Kernel::Scalar),
        (2, Wf32Kernel::Reg4),
        (3, Wf32Kernel::Tiled),
    ] {
        let mut q = gpu
            .plan(m, n, k, &ap, &an, &frames[0])
            .into_stream(depth, Some(kernel));
        let mut out = vec![42.0];
        assert!(!q.try_read_into(&mut out).unwrap());
        assert_eq!(out, [42.0]);
        for (i, b) in frames.iter().enumerate() {
            if i >= depth {
                assert!(!q.try_submit(b));
                assert_eq!(q.pending(), depth);
                if !q.try_read_into(&mut out).unwrap() {
                    assert!(q.wait_into(&mut out).unwrap());
                }
                assert_close(&out, &want[i - depth], "stream frame");
            }
            assert!(q.try_submit(b));
        }
        for expected in &want[frames.len() - depth..] {
            assert!(q.wait_into(&mut out).unwrap());
            assert_close(&out, expected, "drain");
        }
        assert!(!q.wait_into(&mut out).unwrap());
        assert_eq!(q.pending(), 0);
        assert!(q.try_submit(&frames[1])); // drop with an outstanding callback
    }
}
