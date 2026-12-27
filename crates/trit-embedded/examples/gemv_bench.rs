//! tryte GEMV 主机侧基准。
//!
//! ```text
//! cargo run -p trit-embedded --example gemv_bench --release -- 384 384 200
//! ```
//!
//! 输出一列 CSV 字段，便于记录到 `docs/engineering/HARDWARE-H1.md` 的实测表：
//! `rows,cols,gpr,table_kb,pack_us,build_us,gemv_us,gmac_per_s,checksum`

use std::time::Instant;

use trit_embedded::{Shape, build_tables_f32, gemv_f32, pack_rows_i8};

fn main() {
    let mut args = std::env::args().skip(1);
    let rows = args.next().and_then(|v| v.parse().ok()).unwrap_or(384);
    let cols = args.next().and_then(|v| v.parse().ok()).unwrap_or(384);
    let iters = args.next().and_then(|v| v.parse().ok()).unwrap_or(200);

    let shape = Shape::new(rows, cols).expect("形状");
    let mut weights = vec![0i8; rows * cols];
    let mut x = vec![0.0f32; cols];
    let mut state = 0x1234_5678u32;
    for value in &mut weights {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 16) % 3) as i8 - 1;
    }
    for value in &mut x {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 8) as f32 / 16_777_216.0) * 2.0 - 1.0;
    }

    let t0 = Instant::now();
    let mut packed = vec![0u8; shape.weights_len()];
    pack_rows_i8(&weights, &shape, &mut packed).expect("打包");
    let pack_us = t0.elapsed().as_secs_f64() * 1e6;

    let mut tables = vec![0.0f32; shape.table_len()];
    let t1 = Instant::now();
    build_tables_f32(&shape, &x, &mut tables).expect("建表");
    let build_us = t1.elapsed().as_secs_f64() * 1e6;

    let mut out = vec![0.0f32; rows];
    // 预热，避免第一次缺页/page fault 混进读数。
    for _ in 0..3 {
        gemv_f32(&shape, &packed, &tables, &mut out).expect("gemv");
    }

    let t2 = Instant::now();
    for _ in 0..iters {
        gemv_f32(&shape, &packed, &tables, &mut out).expect("gemv");
    }
    let gemv_us = t2.elapsed().as_secs_f64() * 1e6 / iters as f64;

    let macs = rows as f64 * cols as f64;
    let gmac_per_s = macs / (gemv_us / 1e6) / 1e9;
    let checksum: f32 = out.iter().sum();

    println!(
        "rows={rows},cols={cols},gpr={},table_kb={:.1},pack_us={pack_us:.1},build_us={build_us:.1},gemv_us={gemv_us:.2},gmac_per_s={gmac_per_s:.3},checksum={checksum:.6}",
        shape.gpr(),
        shape.table_bytes_f32() as f64 / 1024.0
    );
}
