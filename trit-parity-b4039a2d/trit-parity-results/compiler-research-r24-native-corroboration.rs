#![allow(dead_code)]

struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }
    fn below(&mut self, n: usize) -> usize {
        (self.next() % (n as u64)) as usize
    }
}

fn main() {
    let mut rng = Rng(0x20261225_c24c24c2);

    // 1. Safe Rust IterMut: multiple &mut items simultaneously live, interleaved non-clobbering writes.
    let mut itermut_cases: u64 = 0;
    for _ in 0..100_000 {
        let n = 1 + rng.below(32);
        let mut s: Vec<u64> = (0..n).map(|_| rng.next()).collect();
        let orig = s.clone();
        let mut refs: Vec<&mut u64> = s.iter_mut().collect();
        assert_eq!(refs.len(), n);
        // Write through simultaneously live handles in arbitrary order (Fisher-Yates permutation).
        let mut order: Vec<usize> = (0..n).collect();
        for i in (1..n).rev() {
            let j = rng.below(i + 1);
            order.swap(i, j);
        }
        for (step, &idx) in order.iter().enumerate() {
            // Use handle `idx` while all other handles in `refs` remain alive.
            *refs[idx] = (*refs[idx]).wrapping_add(1000 + step as u64);
        }
        let mut expected = orig.clone();
        for (step, &idx) in order.iter().enumerate() {
            expected[idx] = expected[idx].wrapping_add(1000 + step as u64);
        }
        drop(refs);
        assert_eq!(s, expected);
        itermut_cases += 1;
    }
    println!("R24_NATIVE_itermut_multi_loan PASS cases={}", itermut_cases);

    // 2. Raw-pointer cursor multi-handle disjoint addresses (no overlapping reference materialization).
    let mut raw_cases: u64 = 0;
    for _ in 0..100_000 {
        let n = 1 + rng.below(32);
        let mut s: Vec<u64> = (0..n).map(|_| rng.next()).collect();
        let orig = s.clone();
        let k = 1 + rng.below(n);
        // Model rawIterCollect: advance cursor k times collecting distinct element addresses.
        let base = s.as_mut_ptr();
        let mut handles: Vec<*mut u64> = Vec::new();
        let mut cur = 0usize;
        for _ in 0..k {
            handles.push(unsafe { base.add(cur) });
            cur += 1;
        }
        assert_eq!(handles.len(), k);
        let mut expected = orig.clone();
        for &h in &handles {
            let v = unsafe { h.read() };
            unsafe { h.write(v.wrapping_mul(3)) };
        }
        // rawIterCollect conses to front so addrs = [k-1, k-2, ..., 0]; all in [0, k) so set is same.
        for a in 0..k {
            expected[a] = orig[a].wrapping_mul(3);
        }
        assert_eq!(s, expected);
        raw_cases += 1;
    }
    println!("R24_NATIVE_raw_cursor_disjoint PASS cases={}", raw_cases);

    // 3. Vec truncate preserves capacity/ptr and subsequent push below capacity is in-place.
    let mut trunc_cases: u64 = 0;
    let mut inplace_after_trunc: u64 = 0;
    let mut trunc_then_grow: u64 = 0;
    for _ in 0..200_000 {
        let len = rng.below(64);
        let extra_cap = rng.below(32);
        let mut v: Vec<u64> = Vec::with_capacity(len + extra_cap);
        for i in 0..len { v.push(i as u64 * 7); }
        let cap0 = v.capacity();
        let ptr0 = v.as_ptr() as usize;
        let n = rng.below(len + 5);
        v.truncate(n);
        assert_eq!(v.capacity(), cap0);
        assert_eq!(v.as_ptr() as usize, ptr0);
        assert_eq!(v.len(), len.min(n));
        let mut exp: Vec<u64> = (0..len.min(n)).map(|i| i as u64 * 7).collect();
        assert_eq!(v, exp);
        let new_elem = rng.next();
        if v.len() < v.capacity() {
            let p_before = v.as_ptr() as usize;
            let cap_before = v.capacity();
            v.push(new_elem);
            exp.push(new_elem);
            assert_eq!(v.as_ptr() as usize, p_before);
            assert_eq!(v.capacity(), cap_before);
            assert_eq!(v, exp);
            inplace_after_trunc += 1;
        } else {
            v.push(new_elem);
            exp.push(new_elem);
            assert_eq!(v, exp);
            assert!(v.capacity() > cap0);
            trunc_then_grow += 1;
        }
        trunc_cases += 1;
    }
    println!("R24_NATIVE_vec_truncate PASS cases={} in_place_push={} grow_push={}", trunc_cases, inplace_after_trunc, trunc_then_grow);

    // 4. Vec push sequence with capacity growth vs logical list model.
    let mut push_cases: u64 = 0;
    let mut in_place_steps: u64 = 0;
    let mut full_at_push_steps: u64 = 0;
    for _ in 0..20_000 {
        let steps = rng.below(80);
        let mut v: Vec<u64> = Vec::new();
        let mut model: Vec<u64> = Vec::new();
        for _ in 0..steps {
            let x = rng.next();
            let len_before = v.len();
            let cap_before = v.capacity();
            let p_before = v.as_ptr() as usize;
            v.push(x);
            model.push(x);
            assert_eq!(v, model);
            if len_before < cap_before {
                assert_eq!(v.as_ptr() as usize, p_before);
                assert_eq!(v.capacity(), cap_before);
                in_place_steps += 1;
            } else {
                assert!(v.capacity() > cap_before);
                full_at_push_steps += 1;
            }
        }
        push_cases += 1;
    }
    println!("R24_NATIVE_vec_push_seq PASS cases={} in_place_steps={} full_at_push_steps={}", push_cases, in_place_steps, full_at_push_steps);

    // 5. std models differential cross-check for the 5 LLVM probes.
    let mut cnt_cases = 0u64;
    for _ in 0..1_000_000 {
        let x = rng.next();
        let pc = x.count_ones();
        let mut manual = 0u32;
        for b in 0..64 { if (x >> b) & 1 == 1 { manual += 1; } }
        assert_eq!(pc, manual);
        cnt_cases += 1;
    }
    println!("R24_NATIVE_count_ones PASS cases={}", cnt_cases);

    let mut opt_cases = 0u64;
    for _ in 0..1_000_000 {
        let is_some = rng.next() & 1 == 1;
        let x = rng.next();
        let o: Option<u64> = if is_some { Some(x) } else { None };
        let d = rng.next();
        let r = o.map_or(d, |v| v.wrapping_mul(3));
        let m = match o { None => d, Some(v) => v.wrapping_mul(3) };
        assert_eq!(r, m);
        let r2 = o.is_none_or(|v| v == 7);
        let m2 = match o { None => true, Some(v) => v == 7 };
        assert_eq!(r2, m2);
        let tag = if is_some { 1u64 } else { 0u64 };
        // LLVM probe select semantics cross-check: tag=0 -> None branch, tag=1 -> Some branch
        let llvm_select_map = if (tag & 1) != 0 { x.wrapping_mul(3) } else { d };
        assert_eq!(llvm_select_map, m);
        let llvm_select_isnoneor = if (tag & 1 ^ 1) != 0 { true } else { x == 7 };
        assert_eq!(llvm_select_isnoneor, m2);
        let e = rng.next();
        let rr: Result<u64, u64> = if is_some { Ok(e) } else { Err(e) };
        let res = rr.unwrap_or_else(|err| err.wrapping_add(1));
        let rmodel = match rr { Ok(v) => v, Err(err) => err.wrapping_add(1) };
        assert_eq!(res, rmodel);
        let rt: u64 = match rr { Ok(v) => v, Err(err) => err.wrapping_add(1) };
        // LLVM add i64 payload tag formula under tag in {0,1} (Ok tag=0, Err tag=1)
        let tag_r: u64 = match rr { Ok(_) => 0, Err(_) => 1 };
        let payload_r: u64 = match rr { Ok(v) => v, Err(err) => err };
        assert_eq!(payload_r.wrapping_add(tag_r), rt);
        opt_cases += 1;
    }
    println!("R24_NATIVE_option_result_select_add PASS cases={}", opt_cases);

    let mut all_cases = 0u64;
    for _ in 0..1_000_000 {
        let n = rng.below(32);
        let mut s: Vec<u64> = Vec::new();
        for _ in 0..n {
            let w = if rng.below(8) == 0 { 0 } else { rng.next() | 1 };
            s.push(w);
        }
        assert_eq!(s.iter().all(|&w| w != 0), s.all_model_ne_zero());
        all_cases += 1;
    }
    println!("R24_NATIVE_slice_all PASS cases={}", all_cases);
    println!("R24_NATIVE_ALL_PASS");
}

trait SliceAllModel {
    fn all_model_ne_zero(&self) -> bool;
}
impl SliceAllModel for Vec<u64> {
    fn all_model_ne_zero(&self) -> bool {
        self.iter().fold(true, |acc, &w| acc && (w != 0))
    }
}
