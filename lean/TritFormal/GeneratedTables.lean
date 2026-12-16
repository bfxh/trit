/-
trit-formal / GeneratedTables.lean

**自动生成，禁止手改**：由 `scripts/lean_align.py --write` 从
`crates/trit-core` 的 `Algebra` 表重新生成；`python3 scripts/lean_align.py`
在 CI/本地核对生成文件与当前 Rust 实现逐格一致。

每个 `example` 的左侧是 Lean 定义，右侧是 Rust 实现的期望值；
两侧不一致时 `lake build` 直接失败。
-/

import TritFormal.Trit
import TritFormal.K3
import TritFormal.L3
import TritFormal.B3

example :
    [K3.kand Ternary.False Ternary.False,
     K3.kand Ternary.False Ternary.Unknown,
     K3.kand Ternary.False Ternary.True,
     K3.kand Ternary.Unknown Ternary.False,
     K3.kand Ternary.Unknown Ternary.Unknown,
     K3.kand Ternary.Unknown Ternary.True,
     K3.kand Ternary.True Ternary.False,
     K3.kand Ternary.True Ternary.Unknown,
     K3.kand Ternary.True Ternary.True] =
    [Ternary.False, Ternary.False, Ternary.False, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.False, Ternary.Unknown, Ternary.True] := by decide

example :
    [K3.kor Ternary.False Ternary.False,
     K3.kor Ternary.False Ternary.Unknown,
     K3.kor Ternary.False Ternary.True,
     K3.kor Ternary.Unknown Ternary.False,
     K3.kor Ternary.Unknown Ternary.Unknown,
     K3.kor Ternary.Unknown Ternary.True,
     K3.kor Ternary.True Ternary.False,
     K3.kor Ternary.True Ternary.Unknown,
     K3.kor Ternary.True Ternary.True] =
    [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.True, Ternary.True] := by decide

example :
    [K3.kxor Ternary.False Ternary.False,
     K3.kxor Ternary.False Ternary.Unknown,
     K3.kxor Ternary.False Ternary.True,
     K3.kxor Ternary.Unknown Ternary.False,
     K3.kxor Ternary.Unknown Ternary.Unknown,
     K3.kxor Ternary.Unknown Ternary.True,
     K3.kxor Ternary.True Ternary.False,
     K3.kxor Ternary.True Ternary.Unknown,
     K3.kxor Ternary.True Ternary.True] =
    [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.False] := by decide

example :
    [K3.kstrongAdd Ternary.False Ternary.False,
     K3.kstrongAdd Ternary.False Ternary.Unknown,
     K3.kstrongAdd Ternary.False Ternary.True,
     K3.kstrongAdd Ternary.Unknown Ternary.False,
     K3.kstrongAdd Ternary.Unknown Ternary.Unknown,
     K3.kstrongAdd Ternary.Unknown Ternary.True,
     K3.kstrongAdd Ternary.True Ternary.False,
     K3.kstrongAdd Ternary.True Ternary.Unknown,
     K3.kstrongAdd Ternary.True Ternary.True] =
    [Ternary.False, Ternary.Unknown, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.False, Ternary.Unknown, Ternary.True] := by decide

example :
    [K3.kimp Ternary.False Ternary.False,
     K3.kimp Ternary.False Ternary.Unknown,
     K3.kimp Ternary.False Ternary.True,
     K3.kimp Ternary.Unknown Ternary.False,
     K3.kimp Ternary.Unknown Ternary.Unknown,
     K3.kimp Ternary.Unknown Ternary.True,
     K3.kimp Ternary.True Ternary.False,
     K3.kimp Ternary.True Ternary.Unknown,
     K3.kimp Ternary.True Ternary.True] =
    [Ternary.True, Ternary.True, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True] := by decide

example :
    [K3.keq Ternary.False Ternary.False,
     K3.keq Ternary.False Ternary.Unknown,
     K3.keq Ternary.False Ternary.True,
     K3.keq Ternary.Unknown Ternary.False,
     K3.keq Ternary.Unknown Ternary.Unknown,
     K3.keq Ternary.Unknown Ternary.True,
     K3.keq Ternary.True Ternary.False,
     K3.keq Ternary.True Ternary.Unknown,
     K3.keq Ternary.True Ternary.True] =
    [Ternary.True, Ternary.Unknown, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.False, Ternary.Unknown, Ternary.True] := by decide

example :
    [L3.strongAdd Ternary.False Ternary.False,
     L3.strongAdd Ternary.False Ternary.Unknown,
     L3.strongAdd Ternary.False Ternary.True,
     L3.strongAdd Ternary.Unknown Ternary.False,
     L3.strongAdd Ternary.Unknown Ternary.Unknown,
     L3.strongAdd Ternary.Unknown Ternary.True,
     L3.strongAdd Ternary.True Ternary.False,
     L3.strongAdd Ternary.True Ternary.Unknown,
     L3.strongAdd Ternary.True Ternary.True] =
    [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.True, Ternary.True, Ternary.True] := by decide

example :
    [L3.strongAnd Ternary.False Ternary.False,
     L3.strongAnd Ternary.False Ternary.Unknown,
     L3.strongAnd Ternary.False Ternary.True,
     L3.strongAnd Ternary.Unknown Ternary.False,
     L3.strongAnd Ternary.Unknown Ternary.Unknown,
     L3.strongAnd Ternary.Unknown Ternary.True,
     L3.strongAnd Ternary.True Ternary.False,
     L3.strongAnd Ternary.True Ternary.Unknown,
     L3.strongAnd Ternary.True Ternary.True] =
    [Ternary.False, Ternary.False, Ternary.False, Ternary.False, Ternary.False, Ternary.Unknown, Ternary.False, Ternary.Unknown, Ternary.True] := by decide

example :
    [L3.imp Ternary.False Ternary.False,
     L3.imp Ternary.False Ternary.Unknown,
     L3.imp Ternary.False Ternary.True,
     L3.imp Ternary.Unknown Ternary.False,
     L3.imp Ternary.Unknown Ternary.Unknown,
     L3.imp Ternary.Unknown Ternary.True,
     L3.imp Ternary.True Ternary.False,
     L3.imp Ternary.True Ternary.Unknown,
     L3.imp Ternary.True Ternary.True] =
    [Ternary.True, Ternary.True, Ternary.True, Ternary.Unknown, Ternary.True, Ternary.True, Ternary.False, Ternary.Unknown, Ternary.True] := by decide

example :
    [B3.band Ternary.False Ternary.False,
     B3.band Ternary.False Ternary.Unknown,
     B3.band Ternary.False Ternary.True,
     B3.band Ternary.Unknown Ternary.False,
     B3.band Ternary.Unknown Ternary.Unknown,
     B3.band Ternary.Unknown Ternary.True,
     B3.band Ternary.True Ternary.False,
     B3.band Ternary.True Ternary.Unknown,
     B3.band Ternary.True Ternary.True] =
    [Ternary.False, Ternary.Unknown, Ternary.False, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.False, Ternary.Unknown, Ternary.True] := by decide

example :
    [B3.bor Ternary.False Ternary.False,
     B3.bor Ternary.False Ternary.Unknown,
     B3.bor Ternary.False Ternary.True,
     B3.bor Ternary.Unknown Ternary.False,
     B3.bor Ternary.Unknown Ternary.Unknown,
     B3.bor Ternary.Unknown Ternary.True,
     B3.bor Ternary.True Ternary.False,
     B3.bor Ternary.True Ternary.Unknown,
     B3.bor Ternary.True Ternary.True] =
    [Ternary.False, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.True] := by decide

example :
    [B3.bimp Ternary.False Ternary.False,
     B3.bimp Ternary.False Ternary.Unknown,
     B3.bimp Ternary.False Ternary.True,
     B3.bimp Ternary.Unknown Ternary.False,
     B3.bimp Ternary.Unknown Ternary.Unknown,
     B3.bimp Ternary.Unknown Ternary.True,
     B3.bimp Ternary.True Ternary.False,
     B3.bimp Ternary.True Ternary.Unknown,
     B3.bimp Ternary.True Ternary.True] =
    [Ternary.True, Ternary.Unknown, Ternary.True, Ternary.Unknown, Ternary.Unknown, Ternary.Unknown, Ternary.False, Ternary.Unknown, Ternary.True] := by decide

example : [Ternary.knot Ternary.False, Ternary.knot Ternary.Unknown, Ternary.knot Ternary.True] = [Ternary.True, Ternary.Unknown, Ternary.False] := by decide
