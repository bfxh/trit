#define main classifier5_old_main
#include "classifier5.cpp"
#undef main

struct ValueMemo {
    std::vector<Key> keys;
    std::vector<uint16_t> vals;
    size_t cap = 0, mask = 0, used = 0;

    explicit ValueMemo(int pow2) {
        cap = size_t(1) << pow2;
        mask = cap - 1;
        keys.assign(cap, Key{0, 0, 0, 0});
        vals.assign(cap, 0);
    }
    static bool empty_key(const Key& k) { return (k.a | k.b | k.c | k.d) == 0; }
    void grow() {
        size_t ncap = cap << 1;
        std::vector<Key> nkeys(ncap, Key{0, 0, 0, 0});
        std::vector<uint16_t> nvals(ncap, 0);
        size_t nmask = ncap - 1;
        for (size_t i = 0; i < cap; ++i) {
            if (empty_key(keys[i])) continue;
            size_t p = hash_key(keys[i]) & nmask;
            while (!empty_key(nkeys[p])) p = (p + 1) & nmask;
            nkeys[p] = keys[i];
            nvals[p] = vals[i];
        }
        keys.swap(nkeys);
        vals.swap(nvals);
        cap = ncap;
        mask = nmask;
    }
    bool get(const Key& k, uint16_t& out) const {
        size_t p = hash_key(k) & mask;
        while (true) {
            const Key& cur = keys[p];
            if (empty_key(cur)) return false;
            if (cur.a == k.a && cur.b == k.b && cur.c == k.c && cur.d == k.d) {
                out = vals[p];
                return true;
            }
            p = (p + 1) & mask;
        }
    }
    void put(const Key& k, uint16_t v) {
        if ((used + 1) * 10 >= cap * 7) grow();
        size_t p = hash_key(k) & mask;
        while (true) {
            Key& cur = keys[p];
            if (empty_key(cur)) {
                cur = k;
                vals[p] = v;
                ++used;
                return;
            }
            if (cur.a == k.a && cur.b == k.b && cur.c == k.c && cur.d == k.d) {
                vals[p] = v;
                return;
            }
            p = (p + 1) & mask;
        }
    }
};

static int g_root_mask = -1;

static inline int majority(const Instance& inst, const State& s) {
    int y = popc_and(s, inst.YES);
    int z = popc_and(s, inst.NO);
    return y > z ? y : z;
}

struct CurveSolver {
    Instance& inst;
    ValueMemo memo;
    int top_k = 0;
    long long expanded = 0;
    long long leaf_calls = 0;
    long long time_limit_ms = 0;
    bool timeout = false;
    std::chrono::steady_clock::time_point start;

    CurveSolver(Instance& inst_, int start_pow, int top_k_, long long limit_ms)
        : inst(inst_), memo(start_pow), top_k(top_k_), time_limit_ms(limit_ms) {
        start = std::chrono::steady_clock::now();
    }
    bool timed_out() {
        if (time_limit_ms <= 0) return false;
        auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                      std::chrono::steady_clock::now() - start)
                      .count();
        if (ms >= time_limit_ms) timeout = true;
        return timeout;
    }

    int best_value(const State& s, int depth, const Hist& hist) {
        ++leaf_calls;
        if (timeout) return 0;
        if ((leaf_calls & 0x3ffff) == 0 && timed_out()) return 0;
        int maj = majority(inst, s);
        int size = popc(s);
        if (depth == 0 || maj == size) return maj;
        Key key = make_key(s, depth);
        uint16_t cached = 0;
        if (memo.get(key, cached)) return cached;
        ++expanded;

        MaskList masks;
        gen_masks(hist, inst.n, masks);
        constexpr int DEDUP_CAP = 2048;
        int16_t dt[DEDUP_CAP];
        std::memset(dt, 0xff, sizeof(dt));
        Split splits[1024];
        int ns = 0;
        for (int mi = 0; mi < masks.len; ++mi) {
            uint16_t m = masks.m[mi];
            if (m >= inst.cuts.size()) continue;
            State a = sand(s, inst.cuts[m]);
            if (empty_state(a)) continue;
            int ca = popc(a);
            if (ca == size) continue;
            State b = sandnot(s, a);
            State c = canon_state(a, b);
            uint64_t hv = hash_state(c);
            uint32_t p = static_cast<uint32_t>(hv) & (DEDUP_CAP - 1);
            bool dup = false;
            while (dt[p] != -1) {
                if (splits[dt[p]].canon == c) { dup = true; break; }
                p = (p + 1) & (DEDUP_CAP - 1);
            }
            if (dup) continue;
            dt[p] = static_cast<int16_t>(ns);
            splits[ns].a = a;
            splits[ns].b = b;
            splits[ns].mask = m;
            splits[ns].errsum = inst.err(a) + inst.err(b);
            splits[ns].canon = c;
            ++ns;
        }
        int limit = ns;
        if (top_k > 0 && top_k < ns) {
            std::partial_sort(splits, splits + top_k, splits + ns,
                [](const Split& x, const Split& y) {
                    if (x.errsum != y.errsum) return x.errsum < y.errsum;
                    return x.mask < y.mask;
                });
            limit = top_k;
        }
        int best = maj;
        for (int si = 0; si < limit; ++si) {
            if (timeout) return best;
            Split& sp = splits[si];
            Hist next = hist_advance(hist, inst.n, sp.mask);
            int hits;
            if (depth == 1) {
                hits = majority(inst, sp.a) + majority(inst, sp.b);
            } else {
                int ea = inst.err(sp.a), eb = inst.err(sp.b);
                const State& first = ea >= eb ? sp.a : sp.b;
                const State& second = ea >= eb ? sp.b : sp.a;
                int h1 = best_value(first, depth - 1, next);
                if (timeout) return best;
                int h2 = best_value(second, depth - 1, next);
                hits = h1 + h2;
            }
            if (hits > best) best = hits;
            if (best == size) break;
        }
        memo.put(key, static_cast<uint16_t>(best));
        return best;
    }

    int best_root(int depth) {
        int lead = majority(inst, inst.ALL);
        if (depth == 0 || lead == popc(inst.ALL)) return lead;
        if (inst.n != 5) {
            Hist h{};
            return best_value(inst.ALL, depth, h);
        }
        static const uint16_t reps[6] = {1, 5, 21, 85, 341, 342};
        Hist h{};
        int best = lead;
        int count = g_root_mask > 0 ? 1 : 6;
        for (int ri = 0; ri < count; ++ri) {
            uint16_t m = g_root_mask > 0 ? static_cast<uint16_t>(g_root_mask) : reps[ri];
            State a = sand(inst.ALL, inst.cuts[m]);
            State b = sandnot(inst.ALL, a);
            Hist next = hist_advance(h, inst.n, m);
            int hits = best_value(a, depth - 1, next) + best_value(b, depth - 1, next);
            if (hits > best) best = hits;
            if (best == popc(inst.ALL)) break;
        }
        return best;
    }
};

int main(int argc, char** argv) {
    int n = 5;
    int max_depth = -1;
    int start_depth = 0;
    int top_k = 0;
    int start_pow = 22;
    long long limit_ms = 0;
    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        if (a == "--n") n = std::atoi(argv[++i]);
        else if (a == "--max-depth") max_depth = std::atoi(argv[++i]);
        else if (a == "--start-depth") start_depth = std::atoi(argv[++i]);
        else if (a == "--root-mask") g_root_mask = std::atoi(argv[++i]);
        else if (a == "--top") top_k = std::atoi(argv[++i]);
        else if (a == "--start-pow") start_pow = std::atoi(argv[++i]);
        else if (a == "--time-ms") limit_ms = std::atoll(argv[++i]);
    }
    Instance inst(n);
    CurveSolver solver(inst, start_pow, top_k, limit_ms);
    if (max_depth < 0) max_depth = n + 1;
    std::vector<int> hits;
    auto t0 = std::chrono::steady_clock::now();
    for (int d = start_depth; d <= max_depth; ++d) {
        auto td = std::chrono::steady_clock::now();
        int h = solver.best_root(d);
        auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                      std::chrono::steady_clock::now() - td).count();
        if (solver.timeout) {
            std::printf("n=%d depth=%d TIMEOUT total_expanded=%lld\n", n, d, solver.expanded);
            return 3;
        }
        hits.push_back(h);
        std::printf("n=%d depth=%d hits=%d depth_seconds=%.3f expanded=%lld memo=%zu\n",
            n, d, h, ms / 1000.0, solver.expanded, solver.memo.used);
        std::fflush(stdout);
        if (h == popc(inst.ALL)) break;
    }
    std::printf("n=%d curve=", n);
    for (size_t i = 0; i < hits.size(); ++i) std::printf("%s%d", i ? "," : "", hits[i]);
    std::printf(" total_seconds=%.3f expanded=%lld memo=%zu\n",
        std::chrono::duration_cast<std::chrono::milliseconds>(
            std::chrono::steady_clock::now() - t0).count() / 1000.0,
        solver.expanded, solver.memo.used);
    return 0;
}
