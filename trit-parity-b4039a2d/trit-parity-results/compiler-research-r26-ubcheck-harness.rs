use trit_orig::value::Ternary as OT;
use trit_orig::TriVec as OV;
use trit_rw::value::Ternary as RT;
use trit_rw::TriVec as RV;

struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 {
        let mut x = self.0;
        x ^= x >> 12;
        x ^= x << 25;
        x ^= x >> 27;
        self.0 = x;
        x.wrapping_mul(2685821657736338717)
    }
    fn below(&mut self, n: usize) -> usize {
        (self.next() % (n as u64)) as usize
    }
}

fn edge_len(rng: &mut Rng) -> usize {
    match rng.below(16) {
        0 => 0,
        1 => 1,
        2 => 63,
        3 => 64,
        4 => 65,
        5 => 127,
        6 => 128,
        7 => 129,
        _ => rng.below(260),
    }
}

fn to_o(c: u8) -> OT {
    match c {
        0 => OT::False,
        1 => OT::True,
        _ => OT::Unknown,
    }
}
fn to_r(c: u8) -> RT {
    match c {
        0 => RT::False,
        1 => RT::True,
        _ => RT::Unknown,
    }
}

fn main() {
    let mut rng = Rng(0x2026_1225_c26c_2626);
    let mut cases: u64 = 0;
    let mut with_unknowns_some = 0u64;
    let mut with_unknowns_none = 0u64;
    for _ in 0..2_000_000u64 {
        let len = edge_len(&mut rng);
        let codes: Vec<u8> = (0..len).map(|_| rng.below(3) as u8).collect();
        let t_o: Vec<OT> = codes.iter().map(|&c| to_o(c)).collect();
        let t_r: Vec<RT> = codes.iter().map(|&c| to_r(c)).collect();
        let v_o = OV::from_ternary(&t_o);
        let v_r = RV::from_ternary(&t_r);
        let c_orig = v_o.count_unknowns();
        let c_rw = v_r.count_unknowns();
        let c_slice_o = v_o.unknowns().map_or(0, |p| p.iter().map(|w| w.count_ones() as usize).sum());
        let c_slice_r = v_r.unknowns().map_or(0, |p| p.iter().map(|w| w.count_ones() as usize).sum());
        if c_orig != c_rw || c_orig != c_slice_o || c_rw != c_slice_r {
            eprintln!("MISMATCH len={len} c_orig={c_orig} c_rw={c_rw} c_slice_o={c_slice_o} c_slice_r={c_slice_r}");
            std::process::exit(1);
        }
        let c_logic = (0..v_o.len()).filter(|&i| v_o.get(i) == OT::Unknown).count();
        if c_orig != c_logic {
            eprintln!("LOGICAL MISMATCH len={len} c_orig={c_orig} c_logic={c_logic}");
            std::process::exit(1);
        }
        if v_o.unknowns().is_some() { with_unknowns_some += 1; } else { with_unknowns_none += 1; }
        cases += 1;
    }
    println!("R26_UBCHECK_CROSS_CRATE_COUNT_PASS cases={} unknowns_some={} unknowns_none={}", cases, with_unknowns_some, with_unknowns_none);
}
