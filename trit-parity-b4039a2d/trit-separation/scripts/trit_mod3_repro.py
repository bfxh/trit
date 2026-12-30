#!/usr/bin/env python3
"""复算 TritMod3.lean「和 mod 3」F₂/F₃ 分离定理的数值读数（n = 1..4）。

输入：n 个 trit 的双轨表示（2n 个布尔位，a 轨 +1、b 轨 2，非法码 (1,1) 按 0 延拓），
函数 f_c(a,b) = [ (card a + 2·card b) mod 3 == c ]。
输出：每个 c 的 F₂ ANF 次数、非零小项数、满单项（Möbius 满系数）与 W_c(n) 的奇偶。

用法：python3 scripts/trit_mod3_repro.py
对拍：lean/TritFormal/TritMod3.lean 里的 valEq_full_coeff / valEq_sparsity_ge。
"""
from __future__ import annotations


def anf(truth: list[int], m: int) -> list[int]:
    """Möbius 变换：truth 按变量掩码索引，返回 ANF 系数（F₂）。"""
    a = truth[:]
    for i in range(m):
        bit = 1 << i
        for mask in range(1 << m):
            if mask & bit:
                a[mask] ^= a[mask ^ bit]
    return a


def popcount(x: int) -> int:
    return bin(x).count("1")


def main() -> None:
    print("n c degree monomials W parity anf_full slice_nonzero")
    for n in range(1, 5):
        m = 2 * n
        full = (1 << m) - 1
        for c in range(3):
            truth = []
            for mask in range(1 << m):
                a = mask & ((1 << n) - 1)
                b = mask >> n
                truth.append(1 if (popcount(a) + 2 * popcount(b)) % 3 == c else 0)
            coeff = anf(truth, m)
            nz = [mask for mask, v in enumerate(coeff) if v]
            deg = max(popcount(mask) for mask in nz) if nz else 0
            W = sum(truth)
            # 切片 Sb = ∅：只看 b 轨为 0 的系数（mask < 2^n）
            slice_nz = sum(1 for mask in nz if mask < (1 << n))
            print(n, c, deg, len(nz), W, W % 2, coeff[full], slice_nz)
            # 自检：与文档里的闭式一致
            if c in (1, 2):
                assert deg == 2 * n, (n, c, deg)
                assert len(nz) == 2 * (4 ** n - 1) // 3, (n, c, len(nz))
                assert coeff[full] == 1
            else:
                assert deg == 2 * n - 1, (n, c, deg)
                assert len(nz) == (2 * 4 ** n + 1) // 3, (n, c, len(nz))
                assert coeff[full] == 0
            if n >= 1:
                assert W % 2 == (0 if c == 0 else 1)


if __name__ == "__main__":
    main()
