use super::{Compiled, Plane};

fn set_digits(digits: &mut [u8], mut code: usize) {
    for digit in digits.iter_mut() {
        *digit = (code % 3) as u8;
        code /= 3;
    }
}

fn bump_digits(digits: &mut [u8]) {
    for digit in digits.iter_mut() {
        if *digit == 2 {
            *digit = 0;
        } else {
            *digit += 1;
            return;
        }
    }
}

pub(super) fn fill_ternary_planes(
    compiled: &Compiled,
    start: usize,
    rows: usize,
    planes: &mut [Plane],
    digits: &mut [u8],
) {
    for plane in planes.iter_mut() {
        *plane = Plane::default();
    }
    set_digits(digits, start);
    for row in 0..rows {
        let bit = 1u64 << row;
        for (input, digit) in digits.iter().enumerate() {
            let slot = compiled.input_slots[input];
            match digit {
                0 => planes[slot].neg |= bit,
                2 => planes[slot].pos |= bit,
                _ => {}
            }
        }
        bump_digits(digits);
    }
}
