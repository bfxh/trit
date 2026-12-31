use std::f32::consts::PI;

use trit_overtone::fft::{C, Fft};

#[test]
fn fft_roundtrip() {
    let n = 64usize;
    let fft = Fft::new(n);
    let input: Vec<C> = (0..n)
        .map(|i| C::new((2.0 * PI * 3.0 * i as f32 / n as f32).sin(), 0.0))
        .collect();
    let mut buf = input.clone();
    fft.forward(&mut buf);
    let mag3 = (buf[3].re * buf[3].re + buf[3].im * buf[3].im).sqrt();
    assert!(mag3 > 10.0, "bin 3 magnitude {mag3}");
    fft.inverse(&mut buf);
    for (a, b) in input.iter().zip(&buf) {
        assert!((a.re - b.re).abs() < 1e-3, "real mismatch: {} vs {}", a.re, b.re);
        assert!((a.im - b.im).abs() < 1e-3, "imag mismatch: {} vs {}", a.im, b.im);
    }
}