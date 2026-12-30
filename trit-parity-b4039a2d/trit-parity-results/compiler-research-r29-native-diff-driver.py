import pathlib
import sys
import subprocess
import random
import json

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import mir_alloc_proto as m

sys.stdout.reconfigure(encoding="utf-8")


def tup(o):
    if isinstance(o, list):
        return tuple(tup(x) for x in o)
    return o


sp = json.loads((m.DATA_DIR / "special_const_tokens.json").read_text())
m.SPECIAL_CONSTS = [
    (tup(sp["ALIGN8_FULL"]), ("constAlign8",)),
    (tup(sp["ZRV_FULL"]), ("prod3", ("ptrConst", m.DANGLING_U64_PTR), ("constN", 0), ("constUnit",))),
    (tup(sp["ZTR_FULL"]), ("prod1", ("en0", 0))),
]

funcs = []
for k, fid in [("and", m.FID_AND), ("or", m.FID_OR), ("repl", m.FID_REPL)]:
    raw = (m.DATA_DIR / f"{k}.mir").read_text()
    f = m.parse_mir_alloc_codes(fid, [m.trim_n([ord(c) for c in s]) for s in raw.split("\n")])
    assert f is not None
    funcs.append(f)
prog = funcs

rng = random.Random(424242)
cases = []
lens = [0, 1, 2, 3, 63, 64, 65, 66, 127, 128, 129, 191, 192, 193, 255, 256, 257, 511, 512, 513]


def mk_t(l, style):
    out = []
    for i in range(l):
        if style == 0:
            out.append(0)
        elif style == 1:
            out.append(1)
        elif style == 2:
            out.append(2)
        elif style == 3:
            out.append(i % 3)
        elif style == 4:
            out.append(1 if (i % 64 == (l % 64)) and l % 64 != 0 else (2 if i % 5 == 0 else 0))
        else:
            out.append(rng.choice([0, 1, 2]))
    return out


for op in (0, 1):
    for alg in (0, 1, 2):
        for l in lens:
            for (b1, b2) in [(0, 0), (1, 0), (2, 2), (0, 2), (1, 1)]:
                t1 = mk_t(l, (l + alg + b1) % 6)
                t2 = mk_t(l, (l * 3 + alg + b2) % 6)
                cases.append((op, alg, l, l, b1, b2, t1, t2))
        for k in range(24):
            l1 = rng.randint(0, 700)
            l2 = l1 if k < 20 else (l1 + rng.choice([1, 5, 64])) % 701
            b1 = rng.choice([0, 1, 2])
            b2 = rng.choice([0, 1, 2])
            cases.append((op, alg, l1, l2, b1, b2, mk_t(l1, 5), mk_t(l2, 5)))

print("Generated native diff cases:", len(cases))

ev_dir = m.DATA_DIR
in_win = ev_dir / "native_diff_in.txt"
out_win = ev_dir / "native_diff_out.txt"
with in_win.open("w", encoding="utf-8", newline="\n") as f:
    for (op, alg, l1, l2, b1, b2, t1, t2) in cases:
        f.write(" ".join(str(x) for x in [op, alg, l1, l2, b1, b2] + t1 + t2) + "\n")

cmd = (
    'unset RUSTC_WRAPPER; '
    'export RUSTUP_HOME=/mnt/e/tmp/trit-parity-tools-20261222/rustup '
    'CARGO_HOME=/mnt/e/tmp/trit-parity-tools-20261222/cargo; '
    'export PATH=$CARGO_HOME/bin:$PATH; '
    'export CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/r29-native-target; '
    'cd /tmp && cargo --config \'build.rustc-wrapper=""\' run --release --manifest-path /mnt/e/tmp/trit-parity-tools-20261222/r29-evidence/r29-miri-ws/Cargo.toml '
    '--bin assign_dump -- /mnt/d/tmp/trit-parity-tools-20261222/r29-miralloc/native_diff_in.txt '
    '/mnt/d/tmp/trit-parity-tools-20261222/r29-miralloc/native_diff_out.txt'
)
p = subprocess.run(["wsl", "-e", "bash", "-lc", cmd], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=300)
print("WSL rc:", p.returncode)
print("stdout tail:", p.stdout[-1000:])
print("stderr tail:", p.stderr[-1500:])
assert p.returncode == 0, p.stderr[-1500:]

out_lines = [l for l in out_win.read_text().splitlines() if l.strip()]
assert len(out_lines) == len(cases), (len(out_lines), len(cases))


def pack_from_ternary(vals):
    l = len(vals)
    need = (l + 63) // 64
    ones = [0] * need
    unk = [0] * need
    any_u = False
    for i, t in enumerate(vals):
        if t == 1:
            ones[i // 64] |= (1 << (i % 64))
        elif t == 2:
            unk[i // 64] |= (1 << (i % 64))
            any_u = True
    return ones, (unk if any_u else None)


def pack_from_bools(vals):
    l = len(vals)
    need = (l + 63) // 64
    ones = [0] * need
    for i, t in enumerate(vals):
        if t == 1:
            ones[i // 64] |= (1 << (i % 64))
    return ones, None


def pack_from_binary_max(l):
    need = (l + 63) // 64
    ones = [m.MASK] * need
    if need > 0:
        ones[-1] &= m.spec_last_mask(l)
    return ones, None


mismatches = 0
checked = 0
n_ok_runs = 0
n_err_runs = 0
for idx, (case, oline) in enumerate(zip(cases, out_lines)):
    op, alg, l1, l2, b1, b2, t1, t2 = case
    parts = oline.split()
    nat_status = parts[0]
    nat_l = int(parts[1])
    nat_r = int(parts[2])
    nat_selflen = int(parts[3])
    nat_ones = [] if parts[4] == "-" else [int(x, 16) for x in parts[4].split(",")]
    nat_utag = int(parts[5])
    nat_unk = None if nat_utag == 0 else ([] if parts[6] == "-" else [int(x, 16) for x in parts[6].split(",")])

    ones1, u1 = (pack_from_ternary(t1) if b1 == 0 else (pack_from_bools(t1) if b1 == 1 else pack_from_binary_max(l1)))
    ones2, u2 = (pack_from_ternary(t2) if b2 == 0 else (pack_from_bools(t2) if b2 == 1 else pack_from_binary_max(l2)))

    s0, args, meta = m.make_init_s_and_args(l1, ones1, u1, None, l2, ones2, u2, None, alg)
    fid = m.FID_OR if op == 1 else m.FID_AND
    res = m.eval_fn(prog, 20000 + 300 * len(ones1), fid, s0, args)
    assert res[0] == "ok", (idx, case[:6], res[0])
    _, rv, s_fin = res
    tri_fin = m.lookup_l(s_fin[m.S_MEM], meta["T_SELF"])
    sim_len = tri_fin[1][0][1]
    ones_hdr = tri_fin[1][1]
    ones_sim_len = ones_hdr[1][1][1]
    ones_ptr = ones_hdr[1][0][1][0][1][0][1][0]
    sim_ones = [m.lookup_l(s_fin[m.S_MEM], ones_ptr + 8 * j)[1] for j in range(ones_sim_len)]
    u_hdr = tri_fin[1][2]
    if u_hdr[1] is None:
        sim_u = None
    else:
        upc = m.vec_ptr_cap(u_hdr[1])
        ulen = u_hdr[1][1][1][1]
        sim_u = [m.lookup_l(s_fin[m.S_MEM], upc[0] + 8 * j)[1] for j in range(ulen)]

    if l1 != l2:
        ok_sim = (rv == ("en", 1, [("prod", [("u", l1), ("u", l2)])]))
        exp_status = "ERR"
    else:
        ok_sim = (rv == ("en", 0, [("prod", [])]))
        exp_status = "OK"
    assert ok_sim, f"case {idx} rv mismatch {rv} vs {exp_status}"

    match_ok = (nat_status == exp_status and nat_l == (0 if l1 == l2 else l1) and nat_r == (0 if l1 == l2 else l2)
                and nat_selflen == l1 and sim_len == l1 and sim_ones == nat_ones and sim_u == nat_unk)
    if not match_ok:
        mismatches += 1
        if mismatches <= 5:
            print("MISMATCH", idx, nat_status, exp_status, nat_ones[:5], sim_ones[:5], nat_unk, sim_u)
    if nat_status == "OK":
        n_ok_runs += 1
    else:
        n_err_runs += 1
    checked += 1

log_txt = (
    f"NATIVE DIFFERENTIAL VS MirAlloc PYTHON INTERPRETER: cases={len(cases)} ok_cases={n_ok_runs} shape_err_cases={n_err_runs} checked={checked} mismatches={mismatches}\n"
    f"Compared native unmodified Rust TriVec::and_assign / TriVec::or_assign (nightly-2026-11-25, --release) against MirAlloc execution on real parsed unmodified th1000 MIR slices (and.mir/or.mir/repl.mir).\n"
    f"Checked fields: Result Ok/Err + ShapeError left/right, self.len, full self.ones() word slice, self.unknowns() None/Some tag and full word slice.\n"
    f"WSL cargo run rc={p.returncode}; native stdout: {p.stdout.strip().splitlines()[-1] if p.stdout.strip() else ''}\n"
    f"NATIVE_DIFF_MIRALLOC_ALL_MATCH={1 if mismatches == 0 else 0}\n"
)
(m.DATA_DIR / "native_diff_miralloc.log").write_text(log_txt, encoding="utf-8", newline="\n")
(m.DATA_DIR / "native_diff_stderr.log").write_text(p.stderr, encoding="utf-8", newline="\n")
print(log_txt)
assert mismatches == 0
