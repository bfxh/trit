//! 固定扇出 dense trie 与稀疏/压缩 trie（ART、Patricia）的同轮对照。
//!
//! 同一组键：前 N 个插入、2N 个探针（N 命中 + N 未命中）；每个 build 轮次新建并插入，
//! 查询轮次只走探针。字节口径与 `trie_bench` 一致（实际使用池长度，不含 Vec 预留容量）。

use std::time::Instant;

use crate::sparse_trie::{ArtTrie, PatriciaTrie};
use crate::trie::{Trie, plan};

const SIZES: &[usize] = &[1 << 10, 1 << 12, 1 << 14, 1 << 16, 1 << 18, 1 << 20];
const MAX_TRIE_BYTES: usize = 1024 * 1024 * 1024;

fn build_rounds_for(n: usize) -> usize {
    match n {
        0..=4096 => 11,
        4097..=65_536 => 7,
        65_537..=262_144 => 5,
        _ => 3,
    }
}

fn query_rounds_for(n: usize) -> usize {
    match n {
        0..=4096 => 15,
        4097..=65_536 => 11,
        65_537..=262_144 => 7,
        _ => 5,
    }
}

fn mix(mut x: u32) -> u32 {
    x ^= x >> 16;
    x = x.wrapping_mul(0x7feb_352d);
    x ^= x >> 15;
    x = x.wrapping_mul(0x846c_a68b);
    x ^ (x >> 16)
}

fn median(samples: &mut [f64]) -> f64 {
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    samples[samples.len() / 2]
}

trait MapLike {
    fn insert(&mut self, key: u32);
    fn contains(&self, key: u32) -> bool;
    fn node_count(&self) -> usize;
    fn bytes(&self) -> usize;
}

impl MapLike for Trie {
    fn insert(&mut self, key: u32) {
        Trie::insert(self, key);
    }

    fn contains(&self, key: u32) -> bool {
        Trie::contains(self, key)
    }

    fn node_count(&self) -> usize {
        Trie::node_count(self)
    }

    fn bytes(&self) -> usize {
        Trie::bytes(self)
    }
}

impl MapLike for ArtTrie {
    fn insert(&mut self, key: u32) {
        ArtTrie::insert(self, key);
    }

    fn contains(&self, key: u32) -> bool {
        ArtTrie::contains(self, key)
    }

    fn node_count(&self) -> usize {
        ArtTrie::node_count(self)
    }

    fn bytes(&self) -> usize {
        ArtTrie::bytes(self)
    }
}

impl MapLike for PatriciaTrie {
    fn insert(&mut self, key: u32) {
        PatriciaTrie::insert(self, key);
    }

    fn contains(&self, key: u32) -> bool {
        PatriciaTrie::contains(self, key)
    }

    fn node_count(&self) -> usize {
        PatriciaTrie::node_count(self)
    }

    fn bytes(&self) -> usize {
        PatriciaTrie::bytes(self)
    }
}

fn measure<T: MapLike>(
    variant: &str,
    n: usize,
    keys: &[u32],
    probes: &[u32],
    build_rounds: usize,
    query_rounds: usize,
    make: impl Fn() -> T,
) {
    // 预热点：先建一次丢一次、再走一遍探针，把分配器/页表/分支预测进入稳态。
    {
        let mut warm = make();
        for &key in keys {
            warm.insert(key);
        }
        let mut hits = 0usize;
        for &key in probes {
            hits += usize::from(warm.contains(key));
        }
        assert_eq!(hits, n, "预热点命中数应等于键数: n={n} {variant}");
    }
    let mut build_samples = Vec::with_capacity(build_rounds);
    let mut built: Option<T> = None;
    for _ in 0..build_rounds {
        let start = Instant::now();
        let mut map = make();
        for &key in keys {
            map.insert(key);
        }
        build_samples.push(start.elapsed().as_secs_f64() * 1e6);
        built = Some(map);
    }
    let map = built.expect("至少建一次");
    let nodes = map.node_count();
    let bytes = map.bytes();
    let mut hits = 0usize;
    for &key in probes {
        hits += usize::from(map.contains(key));
    }
    assert_eq!(hits, n, "命中数应等于键数: n={n} {variant}");
    let mut query_samples = Vec::with_capacity(query_rounds);
    for _ in 0..query_rounds {
        let start = Instant::now();
        let mut round_hits = 0usize;
        for &key in probes {
            if map.contains(key) {
                round_hits += 1;
            }
        }
        query_samples.push(start.elapsed().as_secs_f64() * 1e6);
        hits = round_hits;
    }
    assert_eq!(hits, n, "查询轮命中数应等于键数: n={n} {variant}");
    let build_med = median(&mut build_samples);
    let query_med = median(&mut query_samples);
    println!(
        "trie_compare n={n} variant={variant} nodes={nodes} bytes={bytes} build_us={build_med:.2} query_us={query_med:.2} query_ns={:.2} build_ns_per_key={:.1} bytes_per_key={:.1}",
        query_med * 1000.0 / (2 * n) as f64,
        build_med * 1000.0 / n as f64,
        bytes as f64 / n as f64
    );
}

pub fn run(only: Option<usize>) {
    println!(
        "== TRIE dense vs sparse/compressed (n, variant, nodes, bytes, build_us, query_us, query_ns) =="
    );
    for &n in SIZES.iter().filter(|&&n| only.is_none_or(|want| want == n)) {
        let all_keys: Vec<u32> = (0..2 * n).map(|i| mix(i as u32)).collect();
        let keys = &all_keys[..n];
        let probes = &all_keys;
        let build_rounds = build_rounds_for(n);
        let query_rounds = query_rounds_for(n);

        let p4 = plan(n, 4);
        measure(
            "dense4",
            n,
            keys,
            probes,
            build_rounds,
            query_rounds,
            || Trie::new(p4.clone()),
        );
        let p8 = plan(n, 8);
        let estimated_bytes = p8.slots.saturating_mul(4);
        if estimated_bytes > MAX_TRIE_BYTES {
            println!(
                "skip_trie_compare n={n} variant=dense8 radix={} depth={} est_bytes={estimated_bytes}",
                p8.radix, p8.depth
            );
        } else {
            measure(
                "dense8",
                n,
                keys,
                probes,
                build_rounds,
                query_rounds,
                || Trie::new(p8.clone()),
            );
        }
        measure(
            "art",
            n,
            keys,
            probes,
            build_rounds,
            query_rounds,
            ArtTrie::new,
        );
        measure(
            "patricia",
            n,
            keys,
            probes,
            build_rounds,
            query_rounds,
            PatriciaTrie::new,
        );
    }
}
