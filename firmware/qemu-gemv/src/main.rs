//! QEMU `netduinoplus2`（STM32F405 / Cortex-M4F，128 KB SRAM）裸机 smoke test。
//!
//! 384×384 三值矩阵：权重 5 trits/byte（29.5 KB），f32 查表 73.1 KB，
//! 激活 1.5 KB，输出 1.5 KB，合计约 105.6 KB，能塞进 M4 的 128 KB SRAM。
//! 权重直接按字节生成（不额外存一份 i8 原始矩阵），对拍时从打包字节反解 trit。
//!
//! 运行：
//! ```text
//! qemu-system-arm -M netduinoplus2 -semihosting -kernel target/thumbv7em-none-eabihf/release/qemu-gemv
//! ```

#![no_std]
#![no_main]

use cortex_m_rt::entry;
use cortex_m_semihosting::{debug, hprintln};
use panic_halt as _;
use trit_core::pack::Packed5;
use trit_core::value::Ternary;
use trit_embedded::{build_tables_f32, gemv_f32, Shape};

const ROWS: usize = 384;
const COLS: usize = 384;
const GPR: usize = (COLS + 4) / 5;
const TABLE_LEN: usize = GPR * 243;

static mut WEIGHTS: [u8; ROWS * GPR] = [0; ROWS * GPR];
static mut X: [f32; COLS] = [0.0; COLS];
static mut TABLES: [f32; TABLE_LEN] = [0.0; TABLE_LEN];
static mut OUT: [f32; ROWS] = [0.0; ROWS];

fn ternary(value: i8) -> Ternary {
    match value {
        -1 => Ternary::False,
        0 => Ternary::Unknown,
        _ => Ternary::True,
    }
}

#[entry]
fn main() -> ! {
    // SAFETY: 裸机单核、程序启动后没有任何其他执行上下文访问这些 static。
    let weights = unsafe { &mut *(&raw mut WEIGHTS) };
    let x = unsafe { &mut *(&raw mut X) };
    let tables = unsafe { &mut *(&raw mut TABLES) };
    let out = unsafe { &mut *(&raw mut OUT) };

    let mut state = 0x1234_5678u32;
    for row in 0..ROWS {
        for group in 0..GPR {
            let start = group * 5;
            let take = (COLS - start).min(5);
            let mut digits = [Ternary::False; 5];
            for slot in 0..take {
                state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
                digits[slot] = ternary(((state >> 16) % 3) as i8 - 1);
            }
            weights[row * GPR + group] = Packed5::from_digits(digits).as_byte();
        }
    }
    for value in x.iter_mut() {
        state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
        *value = ((state >> 8) as f32 / 16_777_216.0) * 2.0 - 1.0;
    }

    let shape = Shape::new(ROWS, COLS).unwrap();
    build_tables_f32(&shape, x, tables).unwrap();

    let mut cp = cortex_m::Peripherals::take().unwrap();
    cp.DWT.enable_cycle_counter();
    // SAFETY: DWT 是内核私有调试单元，单核裸机没有并发写。
    unsafe { cp.DWT.cyccnt.write(0) };
    let start = cp.DWT.cyccnt.read();
    gemv_f32(&shape, weights, tables, out).unwrap();
    let cycles = cp.DWT.cyccnt.read().wrapping_sub(start);

    let mut max_error = 0.0f32;
    for row in 0..ROWS {
        let mut expected = 0.0f32;
        for col in 0..COLS {
            let group = col / 5;
            let slot = col % 5;
            let packed = Packed5::try_new(weights[row * GPR + group]).unwrap();
            let weight = match packed.digit(slot) {
                Ternary::False => -1.0,
                Ternary::Unknown => 0.0,
                Ternary::True => 1.0,
            };
            expected += weight * x[col];
        }
        let error = (out[row] - expected).abs();
        if error > max_error {
            max_error = error;
        }
    }

    hprintln!(
        "qemu-gemv: rows={} cols={} gpr={} table_bytes={} weights_bytes={} mac={} max_err={}",
        ROWS,
        COLS,
        GPR,
        core::mem::size_of_val(tables),
        core::mem::size_of_val(weights),
        ROWS * COLS,
        max_error
    );
    if cycles == 0 {
        hprintln!("qemu-gemv: cycles=n/a (QEMU 未实现 DWT)");
    } else {
        hprintln!(
            "qemu-gemv: cycles={} cycles_per_mac={:.2}",
            cycles,
            cycles as f32 / (ROWS * COLS) as f32
        );
    }

    if max_error <= 1e-4 {
        hprintln!("qemu-gemv: PASS");
        debug::exit(debug::EXIT_SUCCESS);
    } else {
        hprintln!("qemu-gemv: FAIL");
        debug::exit(debug::EXIT_FAILURE);
    }

    loop {}
}
