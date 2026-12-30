#![allow(dead_code)]
mod templates_gen;
use templates_gen::{P0_TMPL, P1_TMPL, P2_TMPL, PANIC_TMPL};

use std::cell::{Cell, RefCell};
use std::mem::{align_of, offset_of, size_of};
use std::panic::{self, AssertUnwindSafe};
use trit_core_orig::algebra::Algebra as OrigAlg;
use trit_core_orig::value::Ternary as OrigT;
use trit_core_orig::TriVec as OrigVec;
use trit_core_assign_adapt::algebra::Algebra as AsgAlg;
use trit_core_assign_adapt::value::Ternary as AsgT;
use trit_core_assign_adapt::TriVec as AsgVec;
use trit_core_count_adapt::value::Ternary as CntT;
use trit_core_count_adapt::TriVec as CntVec;

macro_rules! check {
    ($cond:expr, $($arg:tt)*) => {
        if !$cond {
            eprintln!("MISMATCH at line {}: {}", line!(), format!($($arg)*));
            std::process::exit(1);
        }
    };
}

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

// ---- Direct ports of Lean model functions (StdRichFmtProofs) ----

fn m_option_as_ref<T>(o: &Option<T>) -> Option<&T> { o.as_ref() }
// Pure value ports of the concrete models (models are mathematical functions on Option/Result):
fn m_option_map_or<T, U>(o: &Option<T>, d: U, f: impl FnOnce(&T) -> U) -> U {
    match o { None => d, Some(x) => f(x) }
}
fn m_option_is_none_or<T>(o: &Option<T>, f: impl FnOnce(&T) -> bool) -> bool {
    match o { None => true, Some(x) => f(x) }
}
fn m_result_unwrap_or_else<T: Clone, E>(r: &Result<T, E>, f: impl FnOnce(&E) -> T) -> T {
    match r { Ok(v) => (*v).clone(), Err(e) => f(e) }
}
// Model ports preserving explicit closure evaluation (so call counts can be checked):
fn m_map_or_calls<T, U>(o: &Option<T>, d: U, calls: usize, f: impl Fn(&T, usize) -> (U, usize)) -> (U, usize) {
    match o {
        None => (d, calls),
        Some(x) => f(x, calls + 1),
    }
}

fn m_slice_iter_all_aux<T>(rest: &[T], calls: usize, pred: &impl Fn(&T) -> bool) -> (bool, usize) {
    if rest.is_empty() {
        (true, calls)
    } else if pred(&rest[0]) {
        m_slice_iter_all_aux(&rest[1..], calls + 1, pred)
    } else {
        (false, calls + 1)
    }
}

fn m_popcount64(x: u64) -> u64 {
    let mut acc = 0u64;
    for i in 0..64 {
        if (x >> i) & 1 == 1 { acc += 1; }
    }
    acc
}

struct LastMutModel {
    orig: Vec<u64>,
}
impl LastMutModel {
    fn read(&self) -> Option<u64> { self.orig.last().copied() }
    fn back(&self, opt: Option<u64>) -> Vec<u64> {
        match opt {
            None => self.orig.clone(),
            Some(y) => {
                let mut l = self.orig.clone();
                let idx = l.len() - 1;
                l[idx] = y;
                l
            }
        }
    }
}

// ---- Direct port of Lean RichFmt model (StdRichFmtProofs) ----

fn nat_digits10(n: usize) -> Vec<u8> {
    if n < 10 { vec![n as u8] } else {
        let mut v = nat_digits10(n / 10);
        v.push((n % 10) as u8);
        v
    }
}
fn m_dec_bytes(n: usize) -> Vec<u8> {
    nat_digits10(n).into_iter().map(|d| d + 48).collect()
}

#[derive(Clone, Debug, PartialEq)]
enum MItem {
    Lit(Vec<u8>),
    Arg,
}

fn parse_rich_fuel(mut fuel: usize, bs: &[u8], mut acc: Vec<MItem>) -> Option<Vec<MItem>> {
    let mut cur = bs;
    loop {
        if cur.is_empty() {
            acc.reverse();
            return Some(acc);
        }
        if fuel == 0 { return None; }
        let b = cur[0];
        let rest = &cur[1..];
        fuel -= 1;
        if b as usize == 192 {
            acc.insert(0, MItem::Arg);
            cur = rest;
        } else {
            let l = b as usize;
            if l <= rest.len() {
                acc.insert(0, MItem::Lit(rest[..l].to_vec()));
                cur = &rest[l..];
            } else {
                return None;
            }
        }
    }
}
fn parse_rich(bs: &[u8]) -> Option<Vec<MItem>> {
    parse_rich_fuel(bs.len(), bs, Vec::new())
}

fn render_items(items: &[MItem], args: &[Vec<u8>]) -> Option<(Vec<u8>, Vec<Vec<u8>>)> {
    if items.is_empty() {
        return Some((Vec::new(), args.to_vec()));
    }
    match &items[0] {
        MItem::Lit(bs) => {
            let (mut out, rest) = render_items(&items[1..], args)?;
            let mut res = bs.clone();
            res.append(&mut out);
            Some((res, rest))
        }
        MItem::Arg => {
            if args.is_empty() { return None; }
            let (mut out, rest) = render_items(&items[1..], &args[1..])?;
            let mut res = args[0].clone();
            res.append(&mut out);
            Some((res, rest))
        }
    }
}

fn m_rich_args_new(tmpl: &[u8], args: &[Vec<u8>]) -> Vec<u8> {
    let items = parse_rich(tmpl).expect("template parse");
    let (out, rest) = render_items(&items, args).expect("render");
    assert!(rest.is_empty(), "extra args left");
    out
}

#[derive(Clone, Copy, Debug)]
enum MErr {
    P0(usize, usize, usize),
    P1(usize, usize),
    P2(usize, usize),
}

fn m_rich_expected(e: &MErr) -> Vec<u8> {
    match *e {
        MErr::P0(a, b, c) => m_rich_args_new(P0_TMPL, &[m_dec_bytes(a), m_dec_bytes(b), m_dec_bytes(c)]),
        MErr::P1(a, b) => m_rich_args_new(P1_TMPL, &[m_dec_bytes(a), m_dec_bytes(b)]),
        MErr::P2(a, b) => m_rich_args_new(P2_TMPL, &[m_dec_bytes(a), m_dec_bytes(b)]),
    }
}

fn m_panic_msg(e: &MErr) -> Vec<u8> {
    let a = m_rich_expected(e); // richNewDisplay richTriVecErrorDisplay e -> formatted bytes of e
    m_rich_args_new(PANIC_TMPL, &[a]) // richArgsNew on exact "{e}" bytecode [192, 0]
}

fn orig_err(e: &MErr) -> trit_core_orig::bulk::TriVecError {
    match *e {
        MErr::P0(len, need, actual) => trit_core_orig::bulk::TriVecError::PlaneTooSmall { len, need, actual },
        MErr::P1(index, len) => trit_core_orig::bulk::TriVecError::IndexOutOfRange { index, len },
        MErr::P2(word, words) => trit_core_orig::bulk::TriVecError::WordOutOfRange { word, words },
    }
}

// ---- Pure reference functions for bulk.rs operations ----

fn ref_last_mask(len: usize) -> u64 {
    match len % 64 { 0 => u64::MAX, r => (1u64 << r) - 1 }
}
fn ref_mask_of(word: usize, len: usize, last: u64) -> u64 {
    let words = len.div_ceil(64);
    if word + 1 == words { last } else { u64::MAX }
}

#[derive(Clone, Copy, PartialEq, Eq, Debug)]
enum AlgCode { Kleene = 0, Lukasiewicz = 1, Bochvar = 2 }

fn ref_assign(spec_is_or: bool, len: usize, ones: &mut Vec<u64>, unk: &mut Option<Vec<u64>>, o_len: usize, o_ones: &[u64], o_unk: &Option<Vec<u64>>, alg: AlgCode) -> Result<(), (usize, usize)> {
    if len != o_len { return Err((len, o_len)); }
    let mask = ref_last_mask(len);
    let both_binary = unk.is_none() && o_unk.is_none();
    let mut new_unknowns: Option<Vec<u64>> = if both_binary { None } else { Some(Vec::new()) };
    for w in 0..ones.len() {
        let o1 = ones[w];
        let o2 = o_ones[w];
        let x1 = unk.as_ref().map_or(0, |p| p[w]);
        let x2 = o_unk.as_ref().map_or(0, |p| p[w]);
        let m = ref_mask_of(w, len, mask);
        let (o, x) = match alg {
            AlgCode::Bochvar => {
                let x_out = (x1 | x2) & m;
                if !spec_is_or { ((o1 & o2) & !x_out & m, x_out) } else { ((o1 | o2) & !x_out & m, x_out) }
            }
            AlgCode::Kleene | AlgCode::Lukasiewicz => {
                let f1 = !o1 & !x1;
                let f2 = !o2 & !x2;
                let o_out = if !spec_is_or { (o1 & o2) & m } else { (o1 | o2) & m };
                let f_out = if !spec_is_or { (f1 | f2) & m } else { (f1 & f2) & m };
                (o_out, !(o_out | f_out) & m)
            }
        };
        ones[w] = o;
        if let Some(pl) = &mut new_unknowns { pl.push(x); }
    }
    match new_unknowns {
        Some(planes) => {
            if planes.iter().all(|&w| w == 0) { *unk = None; } else { *unk = Some(planes); }
        }
        None => *unk = None,
    }
    Ok(())
}

// Pure index/writeback loop implementing enumerateIterMut* adapter semantics on ones slice
fn ref_not_adapter(ones: &mut Vec<u64>, len: usize, unk: &Option<Vec<u64>>) {
    let mask = ref_last_mask(len);
    let iter_slice_len = ones.len();
    let mut iter_i = 0usize; // models IterMut cursor i
    let mut count = 0usize;  // models Enumerate.count
    while iter_i < iter_slice_len {
        let idx = iter_i; // captured yielded index (models enumerateIterMutBack captured idx)
        let x_old = ones[idx];
        let x_u = unk.as_ref().map_or(0, |planes| planes[idx]);
        iter_i += 1;
        count += 1;
        let new_val = !(x_old | x_u) & ref_mask_of(idx, len, mask);
        // enumerateIterMutBack idx (some (opt_index_tag, new_val)): writes at captured idx, ignores opt_index_tag
        let opt_index_tag = if count % 2 == 0 { count.wrapping_add(12345) } else { 0 }; // deliberately wrong tag half the time
        let _ = opt_index_tag;
        ones[idx] = new_val;
    }
}

fn t_from_code_orig(c: u8) -> OrigT {
    match c % 3 { 0 => OrigT::False, 1 => OrigT::True, _ => OrigT::Unknown }
}
fn t_from_code_asg(c: u8) -> AsgT {
    match c % 3 { 0 => AsgT::False, 1 => AsgT::True, _ => AsgT::Unknown }
}
fn t_from_code_cnt(c: u8) -> CntT {
    match c % 3 { 0 => CntT::False, 1 => CntT::True, _ => CntT::Unknown }
}

fn snapshot_orig(v: &OrigVec) -> (usize, Vec<u64>, Option<Vec<u64>>) {
    (v.len(), v.ones().to_vec(), v.unknowns().map(|s| s.to_vec()))
}
fn snapshot_asg(v: &AsgVec) -> (usize, Vec<u64>, Option<Vec<u64>>) {
    (v.len(), v.ones().to_vec(), v.unknowns().map(|s| s.to_vec()))
}

fn edge_len(rng: &mut Rng) -> usize {
    const EDGES: &[usize] = &[0, 1, 2, 3, 63, 64, 65, 66, 126, 127, 128, 129, 255, 256, 257, 511, 512, 1023, 1024, 1025, 4095];
    if rng.below(2) == 0 { EDGES[rng.below(EDGES.len())] } else { rng.below(2049) }
}
fn gen_codes(rng: &mut Rng, len: usize) -> Vec<u8> {
    let density_mode = rng.below(5);
    (0..len).map(|_| {
        let r = rng.below(100);
        match density_mode {
            0 => { let _ = r; 0 } // no Unknown -> None unknowns
            1 => if r < 5 { 2 } else { rng.below(2) as u8 }, // sparse Unknown
            2 => if r < 50 { 2 } else { rng.below(2) as u8 },
            3 => if r < 85 { 2 } else { rng.below(2) as u8 },
            _ => (r % 3) as u8,
        }
    }).collect()
}
fn boundary_usize(rng: &mut Rng) -> usize {
    const B: &[usize] = &[0, 1, 2, 9, 10, 11, 63, 64, 65, 99, 100, 999, 1000, 65535, 65536, usize::MAX - 2, usize::MAX - 1, usize::MAX, usize::MAX / 2];
    match rng.below(4) {
        0 => B[rng.below(B.len())],
        1 => rng.next() as usize,
        2 => rng.below(1_000_000) * rng.below(1_000_000),
        _ => (rng.next() as u64).wrapping_mul(0x9e3779b97f4a7c15) as usize,
    }
}

thread_local! {
    static PANIC_MSG: RefCell<String> = const { RefCell::new(String::new()) };
}

fn main() {
    let seed: u64 = 0x20261225_deadbeef;
    let mut rng = Rng(seed);
    println!("HARNESS_START seed=0x{:x} rustc_nightly=1.102.0-nightly", seed);

    // Section A1: count_ones vs popcount64 model
    let mut n_pop = 0u64;
    for i in 0..3_000_000u64 {
        let x = match i % 5 {
            0 => 0,
            1 => u64::MAX,
            2 => 0xAAAAAAAAAAAAAAAA,
            3 => 0x5555555555555555,
            _ => rng.next(),
        };
        check!(x.count_ones() as u64 == m_popcount64(x), "count_ones mismatch x={}", x);
        check!(m_popcount64(x) <= 64, "popcount bound");
        n_pop += 1;
    }
    // Also verify LLVM-equivalent intrinsic path explicitly via std::intrinsics-free count_ones
    println!("SECTION_A_count_ones PASS cases={}", n_pop);

    // Section A2: Option/Result lazy model ports and closure call counts
    let mut n_opt = 0u64;
    for _ in 0..2_000_000u64 {
        let o: Option<u64> = if rng.below(2) == 0 { None } else { Some(rng.next()) };
        let d = rng.next();
        let fmul = 3u64;
        // real map_or with call counter
        let rc = Cell::new(0usize);
        let real_map_or = o.map_or(d, |x| { rc.set(rc.get() + 1); x.wrapping_mul(fmul) });
        let (m_val, m_calls) = m_map_or_calls(&o, d, 0, |x, c| (x.wrapping_mul(fmul), c));
        check!(real_map_or == m_val, "map_or value");
        check!(rc.get() == m_calls, "map_or calls real={} model={}", rc.get(), m_calls);
        check!(m_calls == if o.is_some() { 1 } else { 0 }, "map_or expected call count");

        let rc2 = Cell::new(0usize);
        let real_ino = o.is_none_or(|x| { rc2.set(rc2.get() + 1); x % 7 == 0 });
        let m_ino = m_option_is_none_or(&o, |x| *x % 7 == 0);
        check!(real_ino == m_ino, "is_none_or value");
        check!(rc2.get() == if o.is_some() { 1 } else { 0 }, "is_none_or calls");
        check!(o.is_none_or(|x| x % 7 == 0) == o.map_or(true, |x| x % 7 == 0), "is_none_or vs map_or true identity on real std");

        let asr_real = o.as_ref().map(|r| *r);
        check!(asr_real == o && m_option_as_ref(&o).copied() == o, "as_ref");

        let r: Result<u64, u64> = if rng.below(2) == 0 { Ok(rng.next()) } else { Err(rng.next()) };
        let rc3 = Cell::new(0usize);
        let real_uoe = r.unwrap_or_else(|e| { rc3.set(rc3.get() + 1); e.wrapping_add(11) });
        let m_uoe = match &r {
            Ok(v) => *v, // never touches closure
            Err(e) => e.wrapping_add(11),
        };
        check!(real_uoe == m_uoe, "unwrap_or_else value");
        check!(rc3.get() == if r.is_err() { 1 } else { 0 }, "unwrap_or_else calls");

        let mut opt_goi: Option<u64> = o;
        let gic = Cell::new(0usize);
        let gv = opt_goi.get_or_insert_with(|| { gic.set(gic.get() + 1); 42 }).to_owned();
        let m_gv = match o { Some(x) => x, None => 42 };
        check!(gv == m_gv, "get_or_insert_with value");
        check!(gic.get() == if o.is_some() { 0 } else { 1 }, "get_or_insert_with lazy calls real={} o={:?}", gic.get(), o);
        check!(opt_goi.is_some(), "get_or_insert_with option some after");
        n_opt += 1;
    }
    println!("SECTION_A_option_result PASS cases={}", n_opt);

    // Section A3: slice Iter::all from arbitrary cursor k vs sliceIterAllModel (drop i).all p
    let mut n_all = 0u64;
    for _ in 0..2_000_000u64 {
        let len = rng.below(70);
        let v: Vec<u64> = (0..len).map(|_| rng.below(6) as u64).collect();
        let k = if len == 0 { 0 } else { rng.below(len + 1) };
        let thresh = rng.below(5) as u64;
        // real slice iter advanced by k
        let mut it = v.iter();
        for _ in 0..k { it.next(); }
        let rc = Cell::new(0usize);
        let real_b = it.all(|w| { rc.set(rc.get() + 1); *w <= thresh });
        // model: sliceIterAllAux on it.slice.val.drop it.i = v.drop(k) with unit state
        let dropped: Vec<u64> = v[k..].to_vec();
        let (mb, mcalls) = m_slice_iter_all_aux(&dropped, 0, &|w: &u64| *w <= thresh);
        check!(real_b == mb, "slice all bool k={} len={}", k, len);
        check!(rc.get() == mcalls, "slice all short-circuit call count real={} model={}", rc.get(), mcalls);
        // Also check List.all equivalence on full remaining slice without early stop
        let list_all = v[k..].iter().all(|w| *w <= thresh);
        check!(mb == list_all, "sliceIterAll equals List.all");
        n_all += 1;
    }
    println!("SECTION_A_slice_iter_all PASS cases={}", n_all);

    // Section A4: Vec.truncate model vs real Vec::truncate
    let mut n_tr = 0u64;
    for _ in 0..2_000_000u64 {
        let len = rng.below(80);
        let v: Vec<u64> = (0..len).map(|_| rng.next()).collect();
        let n = if rng.below(4) == 0 { rng.below(100) } else { rng.below(len + 20) };
        let mut v_real = v.clone();
        v_real.truncate(n);
        let m_val: Vec<u64> = v.iter().take(n).copied().collect();
        check!(v_real == m_val, "truncate val mismatch len={} n={}", len, n);
        check!(v_real.len() == n.min(len), "truncate min length");
        if n >= len { check!(v_real == v, "truncate must not grow or modify when n >= len"); }
        n_tr += 1;
    }
    println!("SECTION_A_vec_truncate PASS cases={}", n_tr);

    // Section A5: slice.last_mut model contract vs real slice::last_mut
    let mut n_lm = 0u64;
    for _ in 0..2_000_000u64 {
        let len = rng.below(70);
        let orig: Vec<u64> = (0..len).map(|_| rng.below(1000) as u64).collect();
        let mode = rng.below(3);
        let y1 = rng.below(10000) as u64;
        let y2 = rng.below(10000) as u64;
        let model = LastMutModel { orig: orig.clone() };
        let mut real_v = orig.clone();
        let expected_read = model.read();
        let model_final: Vec<u64> = match mode {
            0 => {
                // back(None)
                check!(real_v.last_mut().is_none() == (len == 0), "last_mut none iff empty");
                if let Some(mr) = real_v.last_mut() { let _ = mr; } // read-only touch in inner scope? avoid holding borrow
                model.back(None)
            }
            1 => {
                match real_v.last_mut() {
                    None => check!(len == 0, "expected None on empty"),
                    Some(mref) => {
                        check!(*mref == expected_read.unwrap(), "last read value");
                        *mref = y1;
                    }
                }
                model.back(if len == 0 { None } else { Some(y1) })
            }
            _ => {
                match real_v.last_mut() {
                    None => check!(len == 0, "expected None on empty"),
                    Some(mref) => {
                        *mref = y1;
                        *mref = y2; // overwrite same slot via &mut twice (List.set_set)
                    }
                }
                model.back(if len == 0 { None } else { Some(y2) })
            }
        };
        check!(real_v == model_final, "last_mut writeback mismatch len={} mode={}", len, mode);
        check!(real_v.len() == orig.len(), "last_mut length preserved");
        n_lm += 1;
    }
    println!("SECTION_A_slice_last_mut PASS cases={}", n_lm);

    // Section B1: rich fmt model (running Aeneas template bytecode parser) vs real format! on TriVecError
    let mut n_fmt = 0u64;
    for _ in 0..2_000_000u64 {
        let variant = rng.below(3);
        let me = match variant {
            0 => MErr::P0(boundary_usize(&mut rng), boundary_usize(&mut rng), boundary_usize(&mut rng)),
            1 => MErr::P1(boundary_usize(&mut rng), boundary_usize(&mut rng)),
            _ => MErr::P2(boundary_usize(&mut rng), boundary_usize(&mut rng)),
        };
        let real_e = orig_err(&me);
        let real_str = format!("{}", real_e);
        let m_bytes = m_rich_expected(&me);
        check!(real_str.as_bytes() == m_bytes.as_slice(), "fmt string mismatch real={:?} model={:?} e={:?}", String::from_utf8_lossy(real_str.as_bytes()), String::from_utf8_lossy(&m_bytes), me);
        // panic template bytecode [192, 0] through model:
        let m_panic = m_panic_msg(&me);
        check!(m_panic == real_str.as_bytes(), "panic template model mismatch");
        // Also check individual decimal model vs Rust format on 3 numbers per iter
        let nums: Vec<usize> = match &me {
            MErr::P0(a, b, c) => vec![*a, *b, *c],
            MErr::P1(a, b) => vec![*a, *b],
            MErr::P2(a, b) => vec![*a, *b],
        };
        for n in nums {
            check!(m_dec_bytes(n) == format!("{}", n).as_bytes(), "decBytes mismatch n={}", n);
        }
        n_fmt += 1;
    }
    println!("SECTION_B_rich_fmt PASS format_cases={}", n_fmt);

    // Section B2: REAL panic payload strings via catch_unwind on unmodified real methods
    let prev_hook = panic::take_hook();
    panic::set_hook(Box::new(|_| {})); // silent hook; read payload directly from catch_unwind Err box
    let mut n_panic = 0u64;
    for i in 0..300_000u64 {
        let len = rng.below(300);
        let words = len.div_ceil(64);
        let codes: Vec<u8> = (0..len).map(|_| (rng.below(2)) as u8).collect();
        let vals: Vec<OrigT> = codes.iter().map(|&c| t_from_code_orig(c)).collect();
        let v = OrigVec::from_ternary(&vals);
        let me;
        let payload_box: Box<dyn std::any::Any + Send>;
        match i % 3 {
            0 => {
                let w_bad = words + rng.below(50) + boundary_usize(&mut rng).min(1_000_000);
                let r = panic::catch_unwind(AssertUnwindSafe(|| { let _ = v.word(w_bad); }));
                payload_box = r.err().expect("word out of bounds must panic");
                me = MErr::P2(w_bad, words);
            }
            1 => {
                let i_bad = len + rng.below(50) + boundary_usize(&mut rng).min(1_000_000);
                let r = panic::catch_unwind(AssertUnwindSafe(|| { let _ = v.get(i_bad); }));
                payload_box = r.err().expect("get out of bounds must panic");
                me = MErr::P1(i_bad, len);
            }
            _ => {
                let plen = 64 + rng.below(100_000);
                let need = plen.div_ceil(64);
                let actual = rng.below(need);
                let ones_short = vec![0u64; actual];
                let r = panic::catch_unwind(AssertUnwindSafe(|| { let _ = OrigVec::from_binary(ones_short, plen); }));
                payload_box = r.err().expect("from_binary too small must panic");
                me = MErr::P0(plen, need, actual);
            }
        }
        let caught: String = match payload_box.downcast::<String>() {
            Ok(s) => *s,
            Err(b) => match b.downcast::<&'static str>() {
                Ok(s) => (*s).to_string(),
                Err(_) => "<non-string-payload>".to_string(),
            },
        };
        let model_payload = m_panic_msg(&me);
        let direct_err = format!("{}", orig_err(&me));
        check!(caught.as_bytes() == direct_err.as_bytes(), "real panic payload != format!(e): real={:?} expected={:?}", caught, direct_err);
        check!(model_payload == caught.as_bytes(), "rich fmt model panic payload != real panic payload: model={:?} real={:?}", String::from_utf8_lossy(&model_payload), caught);
        n_panic += 1;
    }
    panic::set_hook(prev_hook);
    println!("SECTION_B_real_panic_payloads PASS cases={} (3-way exact byte equality: catch_unwind String payload == real format! == rich model)", n_panic);

    // Section C1: and_assign / or_assign source rewrite differential on real crates + pure spec
    let mut n_and = 0u64;
    let mut n_or = 0u64;
    for it in 0..2_000_000u64 {
        let len = edge_len(&mut rng);
        let olen = if rng.below(7) == 0 { edge_len(&mut rng) } else { len };
        let codes1 = gen_codes(&mut rng, len);
        let codes2 = gen_codes(&mut rng, olen);
        let alg_idx = (it % 3) as usize;
        let is_or = (it % 6) >= 3;

        let t1o: Vec<OrigT> = codes1.iter().map(|&c| t_from_code_orig(c)).collect();
        let t2o: Vec<OrigT> = codes2.iter().map(|&c| t_from_code_orig(c)).collect();
        let t1a: Vec<AsgT> = codes1.iter().map(|&c| t_from_code_asg(c)).collect();
        let t2a: Vec<AsgT> = codes2.iter().map(|&c| t_from_code_asg(c)).collect();

        let mut v_orig = OrigVec::from_ternary(&t1o);
        let other_orig = OrigVec::from_ternary(&t2o);
        let mut v_adapt = AsgVec::from_ternary(&t1a);
        let other_adapt = AsgVec::from_ternary(&t2a);

        let alg_o = match alg_idx { 0 => OrigAlg::Kleene, 1 => OrigAlg::Lukasiewicz, _ => OrigAlg::Bochvar };
        let alg_a = match alg_idx { 0 => AsgAlg::Kleene, 1 => AsgAlg::Lukasiewicz, _ => AsgAlg::Bochvar };
        let alg_c = match alg_idx { 0 => AlgCode::Kleene, 1 => AlgCode::Lukasiewicz, _ => AlgCode::Bochvar };

        let r_orig = if !is_or { v_orig.and_assign(&other_orig, alg_o) } else { v_orig.or_assign(&other_orig, alg_o) };
        let r_adapt = if !is_or { v_adapt.and_assign(&other_adapt, alg_a) } else { v_adapt.or_assign(&other_adapt, alg_a) };
        let map_res = |r: &Result<(), trit_core_orig::bulk::ShapeError>| -> Result<(), (usize, usize)> {
            r.as_ref().map_err(|e| (e.left, e.right)).map(|_| ())
        };
        let map_res_a = |r: &Result<(), trit_core_assign_adapt::bulk::ShapeError>| -> Result<(), (usize, usize)> {
            r.as_ref().map_err(|e| (e.left, e.right)).map(|_| ())
        };

        // Reference computed from independent clean pre-state constructed from same codes:
        let pre_orig = OrigVec::from_ternary(&t1o);
        let pre_other = OrigVec::from_ternary(&t2o);
        let mut ref_o = pre_orig.ones().to_vec();
        let mut ref_u = pre_orig.unknowns().map(|s| s.to_vec());
        let o_ones = pre_other.ones().to_vec();
        let o_u = pre_other.unknowns().map(|s| s.to_vec());
        let r_ref = ref_assign(is_or, len, &mut ref_o, &mut ref_u, olen, &o_ones, &o_u, alg_c);

        let snap_o = snapshot_orig(&v_orig);
        let snap_a = snapshot_asg(&v_adapt);
        check!(map_res(&r_orig) == map_res_a(&r_adapt), "assign result mismatch is_or={} it={}", is_or, it);
        check!(map_res(&r_orig) == r_ref, "assign result vs spec mismatch is_or={} it={}", is_or, it);
        check!(snap_o == snap_a, "assign physical state mismatch orig vs adapted is_or={} it={}", is_or, it);
        check!(snap_o.0 == len && snap_o.1 == ref_o && snap_o.2 == ref_u, "assign physical state vs spec mismatch is_or={} it={}", is_or, it);
        if is_or { n_or += 1; } else { n_and += 1; }
    }
    println!("SECTION_C_assign_rewrite PASS and_cases={} or_cases={}", n_and, n_or);

    // Section C2: count_unknowns loop rewrite differential
    let mut n_cnt = 0u64;
    for _ in 0..2_000_000u64 {
        let len = edge_len(&mut rng);
        let codes = gen_codes(&mut rng, len);
        let t_o: Vec<OrigT> = codes.iter().map(|&c| t_from_code_orig(c)).collect();
        let t_c: Vec<CntT> = codes.iter().map(|&c| t_from_code_cnt(c)).collect();
        let v_o = OrigVec::from_ternary(&t_o);
        let v_c = CntVec::from_ternary(&t_c);
        let c_orig = v_o.count_unknowns();
        let c_adapt = v_c.count_unknowns();
        let c_slice_sum = v_o.unknowns().map_or(0, |p| p.iter().map(|w| w.count_ones() as usize).sum());
        let c_logical = (0..v_o.len()).filter(|&i| v_o.get(i) == OrigT::Unknown).count();
        check!(c_orig == c_adapt, "count_unknowns orig vs loop rewrite mismatch len={}", len);
        check!(c_orig == c_slice_sum, "count_unknowns vs slice popcount sum mismatch");
        check!(c_orig == c_logical, "count_unknowns vs logical Unknown count mismatch (TailZero expected)");
        n_cnt += 1;
    }
    println!("SECTION_C_count_unknowns PASS cases={}", n_cnt);

    // Section C3: not (real IterMut::next on slice::IterMut) vs enumerateIterMut* adapter loop reference
    let mut n_not = 0u64;
    for _ in 0..2_000_000u64 {
        let len = edge_len(&mut rng);
        let codes = gen_codes(&mut rng, len);
        let t_o: Vec<OrigT> = codes.iter().map(|&c| t_from_code_orig(c)).collect();
        let mut v_real = OrigVec::from_ternary(&t_o);
        v_real.not();
        let mut ones_m = snapshot_pre_ones(&codes);
        let unk_m: Option<Vec<u64>> = compute_pre_unk(&codes);
        ref_not_adapter(&mut ones_m, len, &unk_m);
        check!(v_real.ones() == ones_m.as_slice(), "not IterMut vs adapter loop ones mismatch len={}", len);
        check!(v_real.unknowns().map(|s| s.to_vec()) == unk_m, "not unknowns unchanged");
        check!(v_real.len() == len, "not len preserved");
        n_not += 1;
    }
    println!("SECTION_C_not_itermut PASS cases={}", n_not);

    // Section D: ABI sizes/aligns/offsets from real rustc on this target
    #[repr(C)] struct CS1 { a: u8, b: u64, c: u16 }
    #[repr(C)] struct CS2 { a: u64, b: u8, c: u64 }
    #[repr(C)] struct CS3 { a: u32, b: u128, c: u8 }
    println!("ABI_REPR_C S1 {} {} {} {} {}", size_of::<CS1>(), align_of::<CS1>(), offset_of!(CS1, a), offset_of!(CS1, b), offset_of!(CS1, c));
    println!("ABI_REPR_C S2 {} {} {} {} {}", size_of::<CS2>(), align_of::<CS2>(), offset_of!(CS2, a), offset_of!(CS2, b), offset_of!(CS2, c));
    println!("ABI_REPR_C S3 {} {} {} {} {}", size_of::<CS3>(), align_of::<CS3>(), offset_of!(CS3, a), offset_of!(CS3, b), offset_of!(CS3, c));
    println!("ABI_OBS BitPlane {} {}", size_of::<trit_core_orig::bits::BitPlane>(), align_of::<trit_core_orig::bits::BitPlane>());
    println!("ABI_OBS TriBit {} {}", size_of::<trit_core_orig::bits::TriBit>(), align_of::<trit_core_orig::bits::TriBit>());
    println!("ABI_OBS Ternary {} {}", size_of::<OrigT>(), align_of::<OrigT>());
    println!("ABI_OBS Algebra {} {}", size_of::<OrigAlg>(), align_of::<OrigAlg>());
    println!("ABI_OBS ShapeError {} {}", size_of::<trit_core_orig::bulk::ShapeError>(), align_of::<trit_core_orig::bulk::ShapeError>());
    println!("ABI_OBS TriVecError {} {}", size_of::<trit_core_orig::bulk::TriVecError>(), align_of::<trit_core_orig::bulk::TriVecError>());
    println!("ABI_OBS TriVec {} {}", size_of::<OrigVec>(), align_of::<OrigVec>());
    println!("ABI_OBS u64 {} {} usize {} {} bool {} {}", size_of::<u64>(), align_of::<u64>(), size_of::<usize>(), align_of::<usize>(), size_of::<bool>(), align_of::<bool>());
    println!("HARNESS_ALL_PASS");
}

fn snapshot_pre_ones(codes: &[u8]) -> Vec<u64> {
    let v = OrigVec::from_ternary(&codes.iter().map(|&c| t_from_code_orig(c)).collect::<Vec<_>>());
    v.ones().to_vec()
}
fn compute_pre_unk(codes: &[u8]) -> Option<Vec<u64>> {
    let v = OrigVec::from_ternary(&codes.iter().map(|&c| t_from_code_orig(c)).collect::<Vec<_>>());
    v.unknowns().map(|s| s.to_vec())
}
