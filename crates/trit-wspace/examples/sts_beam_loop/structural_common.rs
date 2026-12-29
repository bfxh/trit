//! block/lowrank 训练共用的线程映射与残差感知预激活。

use crate::search::Ctx;

pub(crate) fn par_map<T: Send>(total: usize, f: impl Fn(usize, usize) -> T + Sync) -> Vec<T> {
    let threads = std::thread::available_parallelism()
        .map_or(1, |n| n.get())
        .min(16);
    let chunk = total.div_ceil(threads).max(1);
    std::thread::scope(|scope| {
        let mut handles = Vec::new();
        let mut start = 0;
        while start < total {
            let end = (start + chunk).min(total);
            let fref = &f;
            handles.push(scope.spawn(move || fref(start, end)));
            start = end;
        }
        handles
            .into_iter()
            .map(|h| h.join().expect("structural worker"))
            .collect()
    })
}

/// 当前层预激活 `W x + b`；残差层再加跳连输入 `x`。
pub(crate) fn pre_base(
    ctx: &Ctx,
    w: &[i8],
    bias: &[i8],
    xi: &[Vec<i8>],
    d: usize,
    residual: bool,
) -> Vec<f32> {
    let ns = ctx.tr_pairs.len() * 2;
    let skip = i32::from(residual as u8);
    let parts = par_map(ns, |s0, s1| {
        let mut out = vec![0f32; (s1 - s0) * d];
        for s in s0..s1 {
            let pair = ctx.tr_pairs[s / 2];
            let sent = if s % 2 == 0 { pair.0 } else { pair.1 };
            let x = &xi[sent];
            for row in 0..d {
                let wr = &w[row * d..(row + 1) * d];
                let mut acc = i32::from(bias[row]) + skip * i32::from(x[row]);
                for col in 0..d {
                    acc += i32::from(x[col]) * i32::from(wr[col]);
                }
                out[(s - s0) * d + row] = acc as f32;
            }
        }
        out
    });
    let mut out = Vec::with_capacity(ns * d);
    for part in parts {
        out.extend_from_slice(&part);
    }
    out
}
