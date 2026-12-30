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


static void gen_masks_fast(const Hist& h, int n, MaskList& out) {
    uint16_t tmp[1024];
    int len = 1;
    tmp[0] = 0;
    for (int i = 0; i < n; ++i) {
        int same = -1;
        for (int j = i - 1; j >= 0; --j) {
            if (h[j] == h[i]) { same = j; break; }
        }
        int old = len;
        for (int k = 0; k < old; ++k) {
            uint16_t prefix = tmp[k];
            int limit = same < 0 ? 3 : ((prefix >> (2 * same)) & 3);
            for (int local = 1; local <= limit; ++local) {
                tmp[len++] = static_cast<uint16_t>(prefix | (local << (2 * i)));
            }
        }
    }
    out.len = len - 1;
    for (int k = 1; k < len; ++k) out.m[k - 1] = tmp[k];
}


static bool separable_depth1(const Instance& inst, const State& s) {
    uint16_t ys[243], ns[243];
    int yn = 0, nn = 0;
    uint64_t a[4] = {s.w[0] & inst.YES.w[0], s.w[1] & inst.YES.w[1],
                     s.w[2] & inst.YES.w[2], s.w[3] & inst.YES.w[3]};
    for (int w = 0; w < 4; ++w) {
        uint64_t v = a[w];
        while (v) {
            int b = __builtin_ctzll(v);
            ys[yn++] = inst.xs[w * 64 + b];
            v &= v - 1;
        }
    }
    uint64_t c[4] = {s.w[0] & inst.NO.w[0], s.w[1] & inst.NO.w[1],
                     s.w[2] & inst.NO.w[2], s.w[3] & inst.NO.w[3]};
    for (int w = 0; w < 4; ++w) {
        uint64_t v = c[w];
        while (v) {
            int b = __builtin_ctzll(v);
            ns[nn++] = inst.xs[w * 64 + b];
            v &= v - 1;
        }
    }
    int bits = 2 * inst.n;
    uint16_t bv[16] = {};
    uint8_t br[16] = {};
    for (int i = 0; i < yn; ++i) {
        for (int j = 0; j < nn; ++j) {
            uint16_t v = ys[i] ^ ns[j];
            uint8_t rhs = 1;
            bool inserted = false;
            for (int p = bits - 1; p >= 0; --p) {
                if (((v >> p) & 1) == 0) continue;
                if (bv[p]) { v ^= bv[p]; rhs ^= br[p]; }
                else { bv[p] = v; br[p] = rhs; inserted = true; break; }
            }
            if (!inserted && rhs) return false;
        }
    }
    return true;
}

struct CurveSolver {
    Instance& inst;
    ValueMemo memo;
    int top_k = 0;
    long long expanded = 0;
    long long leaf_calls = 0;
    long long by_depth[8] = {};
    long long d1_masks = 0, d1_size = 0, d1_consistent = 0;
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
        ++by_depth[depth];

        MaskList masks;
        gen_masks_fast(hist, inst.n, masks);
        int best = maj;
        if (depth == 1) {
            d1_masks += masks.len;
            bool sep = separable_depth1(inst, s);
            if (sep) {
                ++d1_consistent;
                memo.put(key, static_cast<uint16_t>(size));
                return size;
            }
            int ty = popc_and(s, inst.YES);
            int tn = size - ty;
            for (int mi = 0; mi < masks.len; ++mi) {
                if (timeout) return best;
                uint16_t m = masks.m[mi];
                if (m >= inst.cuts.size()) continue;
                State a = sand(s, inst.cuts[m]);
                int ca = popc(a);
                if (ca == 0 || ca == size) continue;
                int ya = popc_and(a, inst.YES);
                int na = ca - ya;
                int yb = ty - ya;
                int nb = tn - na;
                int hits = (ya > na ? ya : na) + (yb > nb ? yb : nb);
                if (hits > best) best = hits;
                if (best == size || (!sep && best == size - 1)) break;
            }
        } else {
            for (int mi = 0; mi < masks.len; ++mi) {
                if (timeout) return best;
                uint16_t m = masks.m[mi];
                if (m >= inst.cuts.size()) continue;
                State a = sand(s, inst.cuts[m]);
                if (empty_state(a)) continue;
                int ca = popc(a);
                if (ca == size) continue;
                State b = sandnot(s, a);
                Hist next = hist_advance(hist, inst.n, m);
                int hits = best_value(a, depth - 1, next) + best_value(b, depth - 1, next);
                if (hits > best) best = hits;
                if (best == size) break;
            }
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
    std::printf("d1 states=%lld avg_size=%.2f avg_masks=%.2f separable=%lld%c", solver.by_depth[1], solver.by_depth[1] ? double(solver.d1_size)/solver.by_depth[1] : 0.0, solver.by_depth[1] ? double(solver.d1_masks)/solver.by_depth[1] : 0.0, solver.d1_consistent, 10);
    std::printf("by_depth:");
    for (int i = 0; i < 7; ++i) std::printf(" %d=%lld", i, solver.by_depth[i]);
    std::printf("%s", "\n");
    std::printf("n=%d curve=", n);
    for (size_t i = 0; i < hits.size(); ++i) std::printf("%s%d", i ? "," : "", hits[i]);
    std::printf(" total_seconds=%.3f expanded=%lld memo=%zu\n",
        std::chrono::duration_cast<std::chrono::milliseconds>(
            std::chrono::steady_clock::now() - t0).count() / 1000.0,
        solver.expanded, solver.memo.used);
    return 0;
}
