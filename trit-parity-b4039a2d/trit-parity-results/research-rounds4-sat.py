#!/usr/bin/env python3
import argparse
import itertools
import subprocess
import time
from pathlib import Path

CADICAL = "/home/lbx13/.elan/toolchains/leanprover--lean4---v4.36.0/bin/cadical"
OUT = Path("/mnt/e/tmp/trit-parity-research-20261222")


class Cnf:
    def __init__(self):
        self.nv = 1
        self.clauses = []

    def new(self):
        v = self.nv
        self.nv += 1
        return v

    def add(self, *lits):
        self.clauses.append(tuple(lits))

    def xor_eq(self, out, a, b):
        self.add(-out, a, b)
        self.add(-out, -a, -b)
        self.add(out, -a, b)
        self.add(out, a, -b)

    def xor_chain(self, out, variables):
        if not variables:
            self.add(-out)
            return
        if len(variables) == 1:
            a = variables[0]
            self.add(-out, a)
            self.add(out, -a)
            return
        cur = variables[0]
        for i, b in enumerate(variables[1:]):
            nxt = out if i == len(variables) - 2 else self.new()
            self.xor_eq(nxt, cur, b)
            cur = nxt


def build(n, cost, q1, root_mask):
    xs = []
    ys = []
    for ds in itertools.product(range(3), repeat=n):
        x = 0
        for i, d in enumerate(ds):
            x |= d << (2 * i)
        xs.append(x)
        ys.append(sum(ds) % 3)
    q2 = cost - q1
    width = 2 * n
    cnf = Cnf()
    first = [[cnf.new() for _ in range(width)] for _ in range(q1)]
    second = [
        [[cnf.new() for _ in range(width)] for _ in range(q2)]
        for _ in range(1 << q1)
    ]
    # Fix the first query to a root-reduction representative.
    for b in range(width):
        lit = first[0][b]
        cnf.add(lit if (root_mask >> b) & 1 else -lit)
    # First-round parity variables.
    p1 = [[0] * len(xs) for _ in range(q1)]
    for j in range(q1):
        for i, x in enumerate(xs):
            p = cnf.new()
            p1[j][i] = p
            cnf.xor_chain(p, [first[j][b] for b in range(width) if (x >> b) & 1])
    # Second-round parity variables per cell and difference.
    p2 = []
    for cell in range(1 << q1):
        by_diff = {}
        for d in range(1, 1 << width):
            arr = []
            for j in range(q2):
                p = cnf.new()
                arr.append(p)
                cnf.xor_chain(
                    p, [second[cell][j][b] for b in range(width) if (d >> b) & 1]
                )
            by_diff[d] = arr
        p2.append(by_diff)
    # For every differently-colored pair and every first-round cell:
    # if both inputs have that first-round answer, some second-round query separates them.
    pair_count = 0
    for i in range(len(xs)):
        for k in range(i + 1, len(xs)):
            if ys[i] == ys[k]:
                continue
            pair_count += 1
            d = xs[i] ^ xs[k]
            for cell in range(1 << q1):
                clause = []
                for j in range(q1):
                    bit = (cell >> j) & 1
                    if bit:
                        clause.extend((-p1[j][i], -p1[j][k]))
                    else:
                        clause.extend((p1[j][i], p1[j][k]))
                clause.extend(p2[cell][d])
                cnf.add(*clause)
    return cnf, xs, ys, first, second, p1, p2, pair_count


def parse_model(stdout):
    vals = {}
    for line in stdout.splitlines():
        if line.startswith("v "):
            for tok in line.split()[1:]:
                x = int(tok)
                if x:
                    vals[abs(x)] = x > 0
    return vals


def verify(n, cost, q1, root_mask, xs, ys, first, second, vals):
    q2 = cost - q1
    def bits(vs):
        m = 0
        for b, v in enumerate(vs):
            if vals.get(v, False):
                m |= 1 << b
        return m
    first_masks = [bits(first[j]) for j in range(q1)]
    if first_masks[0] != root_mask:
        return False, "root mask mismatch"
    cells = {}
    for x, y in zip(xs, ys):
        ans = sum(((x & first_masks[j]).bit_count() & 1) << j for j in range(q1))
        cells.setdefault(ans, []).append((x, y))
    second_masks = {}
    for ans, points in cells.items():
        masks = [bits(second[ans][j]) for j in range(q2)]
        second_masks[ans] = masks
        for a in range(len(points)):
            for b in range(a + 1, len(points)):
                x, y = points[a]
                xp, yp = points[b]
                if y != yp and not any(((x ^ xp) & m).bit_count() & 1 for m in masks):
                    return False, f"not separated in cell {ans}"
    return True, (first_masks, second_masks)


def run_one(n, cost, q1, root_mask, timeout):
    t0 = time.time()
    cnf, xs, ys, first, second, p1, p2, pairs = build(n, cost, q1, root_mask)
    name = f"rounds_n{n}_c{cost}_q1{q1}_r{root_mask}"
    path = OUT / (name + ".cnf")
    with path.open("w") as f:
        f.write(f"p cnf {cnf.nv - 1} {len(cnf.clauses)}\n")
        for cl in cnf.clauses:
            f.write(" ".join(map(str, cl)) + " 0\n")
    try:
        proc = subprocess.run([CADICAL, "--quiet", str(path)], capture_output=True, text=True, timeout=timeout)
        code = proc.returncode
        out = proc.stdout
    except subprocess.TimeoutExpired:
        print(f"{name}: TIMEOUT {timeout}s vars={cnf.nv-1} clauses={len(cnf.clauses)} pairs={pairs} build+run={time.time()-t0:.2f}s")
        return None
    info = {"name": name, "exit": code, "vars": cnf.nv - 1, "clauses": len(cnf.clauses), "seconds": round(time.time() - t0, 3)}
    if code == 10:
        vals = parse_model(out)
        ok, result = verify(n, cost, q1, root_mask, xs, ys, first, second, vals)
        info["verified"] = ok
        info["result"] = result
    print(info, flush=True)
    return code == 10 and info.get("verified", False), info


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--n", type=int, required=True)
    ap.add_argument("--cost", type=int, required=True)
    ap.add_argument("--q1", type=int, required=True)
    ap.add_argument("--root", type=lambda x: int(x, 0), required=True)
    ap.add_argument("--timeout", type=int, default=30)
    args = ap.parse_args()
    run_one(args.n, args.cost, args.q1, args.root, args.timeout)


if __name__ == "__main__":
    main()
