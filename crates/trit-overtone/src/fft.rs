//! Small radix-2 FFT used for the 2048-point spectral front end.

use std::f32::consts::PI;

#[derive(Clone, Copy, Default)]
pub struct C {
    pub re: f32,
    pub im: f32,
}

impl C {
    pub fn new(re: f32, im: f32) -> Self {
        Self { re, im }
    }
    pub fn add(self, o: Self) -> Self {
        Self::new(self.re + o.re, self.im + o.im)
    }
    pub fn sub(self, o: Self) -> Self {
        Self::new(self.re - o.re, self.im - o.im)
    }
    pub fn mul(self, o: Self) -> Self {
        Self::new(
            self.re * o.re - self.im * o.im,
            self.re * o.im + self.im * o.re,
        )
    }
    pub fn conj(self) -> Self {
        Self::new(self.re, -self.im)
    }
}

pub struct Fft {
    n: usize,
    rev: Vec<usize>,
    tw: Vec<C>,
}

impl Fft {
    pub fn new(n: usize) -> Self {
        assert!(n.is_power_of_two(), "FFT size must be a power of two");
        let bits = n.trailing_zeros();
        let mut rev = vec![0usize; n];
        for i in 1..n {
            rev[i] = (rev[i >> 1] >> 1) | ((i & 1) << (bits - 1));
        }
        let mut tw = Vec::with_capacity(n / 2);
        for k in 0..n / 2 {
            let a = 2.0 * PI * k as f32 / n as f32;
            tw.push(C::new(a.cos(), -a.sin()));
        }
        Self { n, rev, tw }
    }

    pub fn forward(&self, buf: &mut [C]) {
        self.run(buf, false);
    }

    pub fn inverse(&self, buf: &mut [C]) {
        self.run(buf, true);
        let scale = 1.0 / self.n as f32;
        for x in buf.iter_mut() {
            x.re *= scale;
            x.im *= scale;
        }
    }

    fn run(&self, buf: &mut [C], inverse: bool) {
        let n = self.n;
        assert_eq!(buf.len(), n);
        for i in 0..n {
            let j = self.rev[i];
            if i < j {
                buf.swap(i, j);
            }
        }
        let mut len = 2;
        while len <= n {
            let half = len / 2;
            let step = n / len;
            for base in (0..n).step_by(len) {
                for j in 0..half {
                    let mut w = self.tw[j * step];
                    if inverse {
                        w = w.conj();
                    }
                    let t = w.mul(buf[base + j + half]);
                    let u = buf[base + j];
                    buf[base + j] = u.add(t);
                    buf[base + j + half] = u.sub(t);
                }
            }
            len *= 2;
        }
    }
}