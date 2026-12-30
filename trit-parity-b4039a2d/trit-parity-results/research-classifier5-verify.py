#!/usr/bin/env python3
import hashlib
import itertools
import json
import re
from pathlib import Path

ROOT = Path("E:/tmp/trit-parity-research-20261222")
DIGITS = [0, 1, 2]
ENC = {0: 0, 1: 1, 2: 2}


def apply_aff(a, b, t, x):
    out = t
    if x & 1:
        out ^= a
    if x & 2:
        out ^= b
    return out


def affine_tables():
    maps = {}
    for p in itertools.permutations(DIGITS):
        found = None
        for a in range(4):
            for b in range(4):
                if a == 0 or b == 0 or a == b:
                    continue
                for t in range(4):
                    if all(apply_aff(a, b, t, ENC[d]) == ENC[p[d]] for d in DIGITS):
                        found = (a, b, t)
                        break
                if found:
                    break
            if found:
                break
        assert found is not None
        assert all(
            apply_aff(found[0], found[1], found[2], ENC[d]) == ENC[p[d]]
            for d in DIGITS
        )
        maps[p] = found
    return maps


def legal_inputs(n=5):
    xs = []
    ys = []
    for ds in itertools.product(DIGITS, repeat=n):
        x = 0
        for i, d in enumerate(ds):
            x |= d << (2 * i)
        xs.append(x)
        ys.append(1 if sum(ds) % 3 == 0 else 0)
    return xs, ys


def parse_certificate(path):
    for line in path.read_text().splitlines():
        if line.startswith("certificate="):
            return json.loads(line[len("certificate="):])
    raise AssertionError("certificate line missing")


def run_tree(node, x):
    if node[0] == "leaf":
        return node[1]
    mask = node[1]
    if (x & mask).bit_count() & 1:
        return run_tree(node[2], x)
    return run_tree(node[3], x)


def tree_depth(node):
    if node[0] == "leaf":
        return 0
    return 1 + max(tree_depth(node[2]), tree_depth(node[3]))


def verify():
    out = {}
    xs, ys = legal_inputs()
    tree = parse_certificate(ROOT / "n5_depth6.out")
    assert tree_depth(tree) <= 6
    bad = [(x, y, run_tree(tree, x)) for x, y in zip(xs, ys) if run_tree(tree, x) != y]
    assert not bad, bad[:3]
    out["depth6_certificate"] = {
        "inputs": len(xs),
        "correct": len(xs),
        "depth": tree_depth(tree),
        "verified": True,
        "certificate_sha256": hashlib.sha256(
            json.dumps(tree, separators=(",", ":")).encode()
        ).hexdigest(),
    }

    maps = affine_tables()
    all_ps = list(itertools.permutations(DIGITS))
    good = []
    for ps in itertools.product(all_ps, repeat=5):
        ok = True
        for ds in itertools.product(DIGITS, repeat=5):
            before = sum(ds) % 3 == 0
            after = sum(p[d] for p, d in zip(ps, ds)) % 3 == 0
            if before != after:
                ok = False
                break
        if ok:
            lins = tuple(maps[p] for p in ps)
            for i, p in enumerate(ps):
                a0, a1, t = lins[i]
                assert all(
                    apply_aff(a0, a1, t, ENC[d]) == ENC[p[d]] for d in DIGITS
                )
            good.append(lins)
    assert len(good) == 162
    out["color_preserving_local_permutations"] = {
        "total_tuples": 6**5,
        "accepted": len(good),
        "all_preserve_target": True,
    }

    def local_perm(mask, lin):
        res = 0
        for i in range(5):
            m = (mask >> (2 * i)) & 3
            a, b, _ = lin[i]
            y = ((m & a).bit_count() & 1) | (((m & b).bit_count() & 1) << 1)
            res |= y << (2 * i)
        return res

    gens = []
    for lin in good:
        gens.append(lambda mask, lin=lin: local_perm(mask, lin))

    def swap_adj(mask, i):
        x = (mask >> (2 * i)) & 3
        y = (mask >> (2 * i + 2)) & 3
        mask &= ~((3 << (2 * i)) | (3 << (2 * i + 2)))
        return mask | (y << (2 * i)) | (x << (2 * i + 2))

    for i in range(4):
        gens.append(lambda mask, i=i: swap_adj(mask, i))

    seen = set()
    orbits = []
    for start in range(1, 1 << 10):
        if start in seen:
            continue
        stack = [start]
        seen.add(start)
        orb = []
        while stack:
            cur = stack.pop()
            orb.append(cur)
            for g in gens:
                nxt = g(cur)
                if nxt not in seen:
                    seen.add(nxt)
                    stack.append(nxt)
        orbits.append(sorted(orb))
    orbits.sort(key=lambda o: min(o))
    reps = [min(o) for o in orbits]
    assert seen == set(range(1, 1 << 10))
    assert reps == [1, 5, 21, 85, 341, 342]
    out["root_mask_orbits"] = {
        "group": "color-preserving local affine permutations (162) semidirect S5, order 19440",
        "mask_count": len(seen),
        "orbit_count": len(orbits),
        "orbit_sizes": [len(o) for o in orbits],
        "representatives": reps,
        "orbits_cover_all_nonzero_masks": True,
    }

    root_results = {}
    for r in reps:
        text = (ROOT / f"root_{r}.out").read_text().strip()
        assert "result=NONE" in text
        assert "timeout=0" in text
        assert "limit_hit=0" in text
        root_results[str(r)] = text
    out["exact_depth5_root_refutations"] = root_results
    out["exact_depth5_conclusion"] = (
        "every nonzero query mask is equivalent under the verified color-preserving "
        "group to one of six root representatives; exhaustive symmetry-reduced search "
        "reports no depth-5 tree for each representative with timeout=0 and limit_hit=0; "
        "therefore minimum exact classifier depth for n=5 residue 0 is 6"
    )
    text = json.dumps(out, indent=2, ensure_ascii=False) + "\n"
    (ROOT / "classifier5-verification.json").write_text(text)
    print(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(verify())
