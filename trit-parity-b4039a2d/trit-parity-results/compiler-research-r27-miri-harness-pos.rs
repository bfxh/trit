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

fn edge_len(rng: &mut Rng, idx: usize) -> usize {
    const EDGES: [usize; 18] = [0, 1, 2, 3, 4, 5, 7, 8, 15, 16, 31, 32, 63, 64, 65, 127, 128, 129];
    if idx < 360 {
        EDGES[idx % EDGES.len()] + (idx / 18) % 3
    } else {
        match rng.below(12) {
            0 => 0,
            1 => 1,
            2 => 63,
            3 => 64,
            4 => 65,
            _ => rng.below(140),
        }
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

fn run_case(codes: &[u8], stats: &mut (u64, u64)) {
    let t_o: Vec<OT> = codes.iter().map(|&c| to_o(c)).collect();
    let t_r: Vec<RT> = codes.iter().map(|&c| to_r(c)).collect();
    let v_o = OV::from_ternary(&t_o);
    let v_r = RV::from_ternary(&t_r);
    let c_orig = v_o.count_unknowns();
    let c_rw = v_r.count_unknowns();
    let c_slice_o = v_o.unknowns().map_or(0, |p| p.iter().map(|w| w.count_ones() as usize).sum());
    let c_slice_r = v_r.unknowns().map_or(0, |p| p.iter().map(|w| w.count_ones() as usize).sum());
    assert_eq!(c_orig, c_rw, "unmodified vs rewritten count_unknowns mismatch");
    assert_eq!(c_orig, c_slice_o, "unmodified vs slice popcount sum mismatch");
    assert_eq!(c_rw, c_slice_r, "rewrite vs slice popcount sum mismatch");
    let c_logic = (0..v_o.len()).filter(|&i| v_o.get(i) == OT::Unknown).count();
    assert_eq!(c_orig, c_logic, "count_unknowns vs logical Unknown count mismatch");
    if v_o.unknowns().is_some() { stats.0 += 1; } else { stats.1 += 1; }
}

fn main() {
    let mut rng = Rng(0x2026_1225_27a2_27b1);
    let mut stats = (0u64, 0u64);
    let mut n_cases = 0usize;

    // 1. Fixed structured patterns across edge lengths (exercise None and Some unknowns deterministically).
    for &len in &[0usize, 1, 2, 3, 8, 16, 31, 32, 64, 65, 128, 200] {
        let all_f: Vec<u8> = vec![0; len];
        run_case(&all_f, &mut stats); n_cases += 1;
        let all_t: Vec<u8> = vec![1; len];
        run_case(&all_t, &mut stats); n_cases += 1;
        let all_u: Vec<u8> = vec![2; len];
        run_case(&all_u, &mut stats); n_cases += 1;
        let alt_u: Vec<u8> = (0..len).map(|i| if i % 2 == 0 { 2 } else { 0 }).collect();
        run_case(&alt_u, &mut stats); n_cases += 1;
        let alt_u2: Vec<u8> = (0..len).map(|i| if i % 3 == 0 { 2 } else { 1 }).collect();
        run_case(&alt_u2, &mut stats); n_cases += 1;
        // single Unknown at specific positions (first, middle, last, plus all positions for small len)
        if len > 0 {
            for &pos in &[0usize, len / 2, len - 1] {
                let mut v = vec![1u8; len];
                v[pos] = 2;
                run_case(&v, &mut stats); n_cases += 1;
            }
        }
    }

    // 2. Deterministic random codes + skewed unknown probability + edge lengths until total 2000 cases.
    while n_cases < 2000 {
        let len = edge_len(&mut rng, n_cases);
        let skew = rng.below(5);
        let codes: Vec<u8> = (0..len).map(|_| {
            match skew {
                0 => if rng.below(8) == 0 { 2 } else { rng.below(2) as u8 },
                1 => if rng.below(2) == 0 { 2 } else { rng.below(2) as u8 },
                2 => 2,
                3 => 0,
                _ => rng.below(3) as u8,
            }
        }).collect();
        run_case(&codes, &mut stats);
        n_cases += 1;
        if n_cases % 500 == 0 {
            println!("MIRI_POS_PROGRESS cases={}", n_cases);
        }
    }
    assert!(stats.0 > 0 && stats.1 > 0, "both Some and None unknowns branches must be covered");
    println!("MIRI_POS_DIFF_PASS cases={} unknowns_some={} unknowns_none={}", n_cases, stats.0, stats.1);
}
