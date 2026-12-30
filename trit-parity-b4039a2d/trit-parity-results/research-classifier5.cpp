#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

struct State {
    uint64_t w[4];
    bool operator==(const State& o) const {
        return w[0] == o.w[0] && w[1] == o.w[1] && w[2] == o.w[2] && w[3] == o.w[3];
    }
    bool operator<(const State& o) const {
        if (w[0] != o.w[0]) return w[0] < o.w[0];
        if (w[1] != o.w[1]) return w[1] < o.w[1];
        if (w[2] != o.w[2]) return w[2] < o.w[2];
        return w[3] < o.w[3];
    }
};

static inline State sand(const State& a, const State& b) {
    return {{a.w[0] & b.w[0], a.w[1] & b.w[1], a.w[2] & b.w[2], a.w[3] & b.w[3]}};
}
static inline State sandnot(const State& a, const State& b) {
    return {{a.w[0] & ~b.w[0], a.w[1] & ~b.w[1], a.w[2] & ~b.w[2], a.w[3] & ~b.w[3]}};
}
static inline State sxor(const State& a, const State& b) {
    return {{a.w[0] ^ b.w[0], a.w[1] ^ b.w[1], a.w[2] ^ b.w[2], a.w[3] ^ b.w[3]}};
}
static inline bool empty_state(const State& a) {
    return (a.w[0] | a.w[1] | a.w[2] | a.w[3]) == 0;
}
static inline int popc(const State& a) {
    return __builtin_popcountll(a.w[0]) + __builtin_popcountll(a.w[1]) +
           __builtin_popcountll(a.w[2]) + __builtin_popcountll(a.w[3]);
}
static inline int popc_and(const State& a, const State& b) {
    return __builtin_popcountll(a.w[0] & b.w[0]) +
           __builtin_popcountll(a.w[1] & b.w[1]) +
           __builtin_popcountll(a.w[2] & b.w[2]) +
           __builtin_popcountll(a.w[3] & b.w[3]);
}
static inline bool bit_in(const State& a, int i) {
    return (a.w[i >> 6] >> (i & 63)) & 1ULL;
}
static inline void set_bit(State& a, int i) {
    a.w[i >> 6] |= 1ULL << (i & 63);
}

struct Tree {
    int color = 0;  // 0/1 leaf, -1 query
    uint16_t mask = 0;
    int left = -1, right = -1;
};

struct Instance {
    int n = 0;
    int N = 0;
    State ALL = {{
        0,
    }};
    State YES = {{
        0,
    }};
    State NO = {{
        0,
    }};
    std::vector<State> cuts;
    std::vector<uint16_t> xs;
    std::vector<Tree> nodes;

    explicit Instance(int n_) : n(n_) {
        N = 1;
        for (int i = 0; i < n; ++i) N *= 3;
        xs.resize(N);
        for (int idx = 0; idx < N; ++idx) {
            int t = idx;
            int x = 0, sum = 0;
            for (int i = 0; i < n; ++i) {
                int d = t % 3;
                t /= 3;
                x |= d << (2 * i);
                sum += d;
            }
            xs[idx] = static_cast<uint16_t>(x);
            set_bit(ALL, idx);
            if (sum % 3 == 0) set_bit(YES, idx);
        }
        NO = sxor(ALL, YES);
        cuts.resize(1 << (2 * n));
        for (int m = 1; m < (1 << (2 * n)); ++m) {
            State c = {{0, 0, 0, 0}};
            for (int idx = 0; idx < N; ++idx) {
                if (__builtin_popcount(static_cast<unsigned>(xs[idx] & m)) & 1) set_bit(c, idx);
            }
            cuts[m] = c;
        }
        nodes.reserve(64);
    }

    inline bool pure(const State& s) const {
        return popc_and(s, YES) == 0 || popc_and(s, NO) == 0;
    }
    inline int err(const State& s) const {
        int y = popc_and(s, YES);
        int z = popc_and(s, NO);
        return y < z ? y : z;
    }
};

static constexpr int MAXN = 5;
using Hist = std::array<uint16_t, MAXN>;

static inline Hist hist_advance(const Hist& h, int n, uint16_t mask) {
    Hist out = h;
    for (int i = 0; i < n; ++i) {
        out[i] = static_cast<uint16_t>(((out[i] << 2) | ((mask >> (2 * i)) & 3)) & 0x0fff);
    }
    return out;
}

struct MaskList {
    uint16_t m[1024];
    int len = 0;
};

static void gen_masks(const Hist& h, int n, MaskList& out) {
    uint16_t tmp[1024];
    int len = 0;
    tmp[len++] = 0;
    for (int i = 0; i < n; ++i) {
        int same = -1;
        for (int j = i - 1; j >= 0; --j) {
            if (h[j] == h[i]) {
                same = j;
                break;
            }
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
    out.len = 0;
    for (int k = 1; k < len; ++k) out.m[out.len++] = tmp[k];
    std::sort(out.m, out.m + out.len);
}

static inline uint64_t splitmix64(uint64_t x) {
    x += 0x9e3779b97f4a7c15ULL;
    x = (x ^ (x >> 30)) * 0xbf58476d1ce4e5b9ULL;
    x = (x ^ (x >> 27)) * 0x94d049bb133111ebULL;
    return x ^ (x >> 31);
}

struct Key {
    uint64_t a, b, c, d;
};

static inline Key make_key(const State& s, int depth) {
    return {s.w[0], s.w[1], s.w[2], s.w[3] | (static_cast<uint64_t>(depth) << 51)};
}
static inline uint64_t hash_key(const Key& k) {
    uint64_t h = splitmix64(k.a);
    h ^= splitmix64(k.b + 0x243f6a8885a308d3ULL);
    h ^= splitmix64(k.c + 0x13198a2e03707344ULL);
    h ^= splitmix64(k.d + 0xa4093822299f31d0ULL);
    return splitmix64(h);
}

struct FailTable {
    std::vector<Key> slots;
    size_t cap = 0;
    size_t mask = 0;
    size_t used = 0;
    size_t max_cap = 0;
    bool limit_hit = false;

    FailTable(int start_pow, int max_pow) {
        cap = size_t(1) << start_pow;
        max_cap = size_t(1) << max_pow;
        slots.assign(cap, Key{0, 0, 0, 0});
        mask = cap - 1;
    }
    bool empty_key(const Key& k) const {
        return (k.a | k.b | k.c | k.d) == 0;
    }
    void grow() {
        if (cap >= max_cap) {
            limit_hit = true;
            return;
        }
        size_t ncap = cap << 1;
        std::vector<Key> nslots(ncap, Key{0, 0, 0, 0});
        size_t nmask = ncap - 1;
        for (const Key& k : slots) {
            if (empty_key(k)) continue;
            size_t p = hash_key(k) & nmask;
            while (!empty_key(nslots[p])) p = (p + 1) & nmask;
            nslots[p] = k;
        }
        slots.swap(nslots);
        cap = ncap;
        mask = nmask;
    }
    bool contains(const Key& k) const {
        size_t p = hash_key(k) & mask;
        while (true) {
            const Key& cur = slots[p];
            if (empty_key(cur)) return false;
            if (cur.a == k.a && cur.b == k.b && cur.c == k.c && cur.d == k.d) return true;
            p = (p + 1) & mask;
        }
    }
    void insert(const Key& k) {
        if ((used + 1) * 10 >= cap * 7) {
            grow();
            if (limit_hit && (used + 1) * 10 >= cap * 8) return;
        }
        size_t p = hash_key(k) & mask;
        while (true) {
            Key& cur = slots[p];
            if (empty_key(cur)) {
                cur = k;
                ++used;
                return;
            }
            if (cur.a == k.a && cur.b == k.b && cur.c == k.c && cur.d == k.d) return;
            p = (p + 1) & mask;
        }
    }
};

struct Split {
    State a, b;
    uint16_t mask;
    int errsum;
    State canon;
};

static inline State canon_state(const State& a, const State& b) {
    return a < b ? a : b;
}

static inline uint64_t hash_state(const State& s) {
    uint64_t h = splitmix64(s.w[0]);
    h ^= splitmix64(s.w[1] + 0x243f6a8885a308d3ULL);
    h ^= splitmix64(s.w[2] + 0x13198a2e03707344ULL);
    h ^= splitmix64(s.w[3] + 0xa4093822299f31d0ULL);
    return splitmix64(h);
}

struct Solver {
    Instance& inst;
    FailTable failed;
    int top_k = 0;
    long long visited = 0;
    long long memo_hits = 0;
    long long nodes_expanded = 0;
    long long time_limit_ms = 0;
    std::chrono::steady_clock::time_point start;
    bool timeout = false;

    Solver(Instance& inst_, int start_pow, int max_pow, int top_k_, long long limit_ms)
        : inst(inst_), failed(start_pow, max_pow), top_k(top_k_), time_limit_ms(limit_ms) {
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

    int make_leaf(const State& s) {
        if (popc_and(s, inst.YES) == 0) {
            inst.nodes.push_back(Tree{0, 0, -1, -1});
        } else {
            inst.nodes.push_back(Tree{1, 0, -1, -1});
        }
        return static_cast<int>(inst.nodes.size()) - 1;
    }

    bool solve_depth1(const State& s, int& node_out) {
        int bits = 2 * inst.n;
        uint16_t bv[16] = {};
        uint8_t br[16] = {};
        uint16_t ylist[256], nlist[256];
        int yn = 0, nn = 0;
        uint64_t yy0 = s.w[0] & inst.YES.w[0], yy1 = s.w[1] & inst.YES.w[1],
                 yy2 = s.w[2] & inst.YES.w[2], yy3 = s.w[3] & inst.YES.w[3];
        uint64_t nn0 = s.w[0] & inst.NO.w[0], nn1 = s.w[1] & inst.NO.w[1],
                 nn2 = s.w[2] & inst.NO.w[2], nn3 = s.w[3] & inst.NO.w[3];
        uint64_t arr[4] = {yy0, yy1, yy2, yy3};
        for (int w = 0; w < 4; ++w) {
            uint64_t v = arr[w];
            while (v) {
                int b = __builtin_ctzll(v);
                ylist[yn++] = inst.xs[w * 64 + b];
                v &= v - 1;
            }
        }
        uint64_t arr2[4] = {nn0, nn1, nn2, nn3};
        for (int w = 0; w < 4; ++w) {
            uint64_t v = arr2[w];
            while (v) {
                int b = __builtin_ctzll(v);
                nlist[nn++] = inst.xs[w * 64 + b];
                v &= v - 1;
            }
        }
        for (int i = 0; i < yn; ++i) {
            for (int j = 0; j < nn; ++j) {
                uint16_t d = ylist[i] ^ nlist[j];
                uint16_t v = d;
                uint8_t rhs = 1;
                for (int p = bits - 1; p >= 0; --p) {
                    if (((v >> p) & 1) == 0) continue;
                    if (bv[p]) {
                        v ^= bv[p];
                        rhs ^= br[p];
                    } else {
                        bv[p] = v;
                        br[p] = rhs;
                        v = 0;
                        rhs = 0;
                        goto next_constraint;
                    }
                }
                if (rhs) return false;
            next_constraint:;
            }
        }
        uint16_t mask = 0;
        for (int p = 0; p < bits; ++p) {
            if (!bv[p]) continue;
            uint8_t val = br[p];
            for (int q = 0; q < p; ++q) {
                if (((bv[p] >> q) & 1) && ((mask >> q) & 1)) val ^= 1;
            }
            if (val) mask |= static_cast<uint16_t>(1u << p);
        }
        if (mask == 0 || mask >= inst.cuts.size()) return false;
        State a = sand(s, inst.cuts[mask]);
        State b = sandnot(s, a);
        if (!inst.pure(a) || !inst.pure(b)) return false;
        int li = make_leaf(a), ri = make_leaf(b);
        inst.nodes.push_back(Tree{-1, mask, li, ri});
        node_out = static_cast<int>(inst.nodes.size()) - 1;
        return true;
    }

    bool solve_state(const State& s, int depth, const Hist& hist, int& node_out) {
        if (timeout) return false;
        ++visited;
        if (inst.pure(s)) {
            node_out = make_leaf(s);
            return true;
        }
        if (depth == 0) return false;
        if (depth == 1) return solve_depth1(s, node_out);
        if ((visited & 0x3ffff) == 0 && timed_out()) return false;

        MaskList masks;
        gen_masks(hist, inst.n, masks);
        Key key = make_key(s, depth);
        if (failed.contains(key)) {
            ++memo_hits;
            return false;
        }
        ++nodes_expanded;

        // Dedup identical unordered splits with a tiny local hash table.
        constexpr int DEDUP_CAP = 2048;
        int16_t dt[DEDUP_CAP];
        std::memset(dt, 0xff, sizeof(dt));
        Split splits[1024];
        int ns = 0;
        for (int mi = 0; mi < masks.len; ++mi) {
            uint16_t m = masks.m[mi];
            if (m >= inst.cuts.size()) continue;
            State a = sand(s, inst.cuts[m]);
            if (empty_state(a) || popc(a) == popc(s)) continue;
            State b = sandnot(s, a);
            State c = canon_state(a, b);
            uint64_t hv = hash_state(c);
            uint32_t p = static_cast<uint32_t>(hv) & (DEDUP_CAP - 1);
            bool dup = false;
            while (dt[p] != -1) {
                if (splits[dt[p]].canon == c) {
                    dup = true;
                    break;
                }
                p = (p + 1) & (DEDUP_CAP - 1);
            }
            if (dup) continue;
            // Table can hold at most 1024 splits; load <= 0.5.
            dt[p] = static_cast<int16_t>(ns);
            splits[ns].a = a;
            splits[ns].b = b;
            splits[ns].mask = m;
            splits[ns].errsum = inst.err(a) + inst.err(b);
            splits[ns].canon = c;
            ++ns;
        }
        // Order by heuristic error; then by mask for determinism.
        int order_limit = ns;
        if (top_k > 0) {
            // partial sort top_k or all if small
            int k = top_k < ns ? top_k : ns;
            std::partial_sort(
                splits, splits + k, splits + ns, [](const Split& x, const Split& y) {
                    if (x.errsum != y.errsum) return x.errsum < y.errsum;
                    return x.mask < y.mask;
                });
            order_limit = k;
        } else {
            std::sort(splits, splits + ns, [](const Split& x, const Split& y) {
                if (x.errsum != y.errsum) return x.errsum < y.errsum;
                return x.mask < y.mask;
            });
        }

        for (int si = 0; si < order_limit; ++si) {
            if (timeout) return false;
            Split& sp = splits[si];
            Hist next = hist_advance(hist, inst.n, sp.mask);
            int ea = inst.err(sp.a), eb = inst.err(sp.b);
            int first_idx = 0;
            State first = sp.a, second = sp.b;
            if (eb > ea) {
                first = sp.b;
                second = sp.a;
                first_idx = 1;
            }
            int lnode = -1, rnode = -1;
            int cfirst = -1, csecond = -1;
            if (!solve_state(first, depth - 1, next, cfirst)) continue;
            if (timed_out()) return false;
            if (!solve_state(second, depth - 1, next, csecond)) continue;
            if (first_idx == 0) {
                lnode = cfirst;
                rnode = csecond;
            } else {
                lnode = csecond;
                rnode = cfirst;
            }
            inst.nodes.push_back(Tree{-1, sp.mask, lnode, rnode});
            node_out = static_cast<int>(inst.nodes.size()) - 1;
            return true;
        }
        if (!timeout && !failed.limit_hit) failed.insert(key);
        return false;
    }
};

static void print_tree(const Instance& inst, int root, std::string& out) {
    const Tree& t = inst.nodes[root];
    if (t.color >= 0) {
        out += "[\"leaf\",";
        out += std::to_string(t.color);
        out += "]";
    } else {
        out += "[\"xor\",";
        out += std::to_string(t.mask);
        out += ",";
        print_tree(inst, t.left, out);
        out += ",";
        print_tree(inst, t.right, out);
        out += "]";
    }
}

int main(int argc, char** argv) {
    int n = 5, depth = 5, top_k = 0, start_pow = 22, max_pow = 25;
    int root_mask = -1;
    long long limit_ms = 0;
    bool verbose = false;
    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        auto next_int = [&]() { return std::atoi(argv[++i]); };
        if (a == "--n") n = next_int();
        else if (a == "--depth") depth = next_int();
        else if (a == "--top") top_k = next_int();
        else if (a == "--start-pow") start_pow = next_int();
        else if (a == "--max-pow") max_pow = next_int();
        else if (a == "--root-mask") root_mask = next_int();
        else if (a == "--time-ms") limit_ms = std::atoll(argv[++i]);
        else if (a == "--verbose") verbose = true;
    }
    Instance inst(n);
    Solver solver(inst, start_pow, max_pow, top_k, limit_ms);
    Hist h{};
    int root = -1;
    auto t0 = std::chrono::steady_clock::now();
    bool ok = false;
    if (root_mask > 0) {
        if (root_mask >= static_cast<int>(inst.cuts.size())) return 2;
        uint16_t m = static_cast<uint16_t>(root_mask);
        State a = sand(inst.ALL, inst.cuts[m]);
        State b = sandnot(inst.ALL, a);
        Hist next = hist_advance(h, n, m);
        int l = -1, r = -1;
        if (solver.solve_state(a, depth - 1, next, l)) {
            if (!solver.timeout && solver.solve_state(b, depth - 1, next, r)) {
                inst.nodes.push_back(Tree{-1, m, l, r});
                root = static_cast<int>(inst.nodes.size()) - 1;
                ok = true;
            }
        }
    } else {
        ok = solver.solve_state(inst.ALL, depth, h, root);
    }
    auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                  std::chrono::steady_clock::now() - t0)
                  .count();
    std::printf(
        "n=%d depth=%d top=%d root_mask=%d result=%s timeout=%d limit_hit=%d seconds=%.3f "
        "visited=%lld expanded=%lld memo_hits=%lld failed=%zu\n",
        n, depth, top_k, root_mask, ok ? "FOUND" : "NONE", solver.timeout ? 1 : 0,
        solver.failed.limit_hit ? 1 : 0, ms / 1000.0, solver.visited, solver.nodes_expanded,
        solver.memo_hits, solver.failed.used);
    if (ok) {
        std::string cert;
        print_tree(inst, root, cert);
        std::printf("certificate=%s\n", cert.c_str());
    }
    return ok ? 0 : (solver.timeout || solver.failed.limit_hit ? 3 : 1);
}
