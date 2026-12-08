// 生成 RTL 仿真/综合用的 packed-tryte 向量。
// 用法：cargo run -p trit-embedded --example gen_rtl_vectors --release -- rtl/vectors
use std::fs;
use std::path::{Path, PathBuf};

use trit_core::pack::Packed5;
use trit_core::value::Ternary;

fn ternary(value: i8) -> Ternary {
    match value {
        -1 => Ternary::False,
        0 => Ternary::Unknown,
        _ => Ternary::True,
    }
}

fn pack_group(values: &[i8]) -> u8 {
    let mut digits = [Ternary::Unknown; 5];
    for (slot, &value) in values.iter().enumerate() {
        digits[slot] = ternary(value);
    }
    Packed5::from_digits(digits).as_byte()
}

fn pack_row(row: &[i8], gpr: usize, out: &mut Vec<u8>) {
    for group in 0..gpr {
        let start = group * 5;
        let end = (start + 5).min(row.len());
        out.push(pack_group(&row[start..end]));
    }
}

fn generate(rows: usize, cols: usize, dir: &Path, with_expected: bool) {
    fs::create_dir_all(dir).unwrap();
    let gpr = cols.div_ceil(5);
    let mut state = 0x1234_5678u32;

    let mut weights = vec![0i8; rows * cols];
    for value in &mut weights {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 16) % 3) as i8 - 1;
    }
    let mut x = vec![0i8; cols];
    for value in &mut x {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 16) % 3) as i8 - 1;
    }

    let mut packed = Vec::with_capacity(rows * gpr);
    for row in 0..rows {
        pack_row(&weights[row * cols..(row + 1) * cols], gpr, &mut packed);
    }

    let hex_bytes = |bytes: &[u8]| {
        bytes
            .iter()
            .map(|byte| format!("{byte:02x}"))
            .collect::<Vec<_>>()
            .join("\n")
            + "\n"
    };

    fs::write(dir.join("weights.hex"), hex_bytes(&packed)).unwrap();
    let x_packed = {
        let mut out = Vec::new();
        pack_row(&x, gpr, &mut out);
        out
    };
    fs::write(dir.join("x.hex"), hex_bytes(&x_packed)).unwrap();

    if with_expected {
        let mut expected = Vec::with_capacity(rows);
        for row in 0..rows {
            let mut sum = 0i32;
            for col in 0..cols {
                sum += i32::from(weights[row * cols + col]) * i32::from(x[col]);
            }
            expected.push(format!("{:08x}", sum as u32));
        }
        fs::write(dir.join("y.hex"), expected.join("\n") + "\n").unwrap();
    }

    println!(
        "generated {}x{} gpr={} weights={} bytes x={} bytes -> {}",
        rows,
        cols,
        gpr,
        rows * gpr,
        gpr,
        dir.display()
    );
}

fn main() {
    let root = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "rtl/vectors".to_owned());
    let root = PathBuf::from(root);
    generate(8, 10, &root.join("small"), true);
    generate(384, 384, &root.join("big"), true);
}
