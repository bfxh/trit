/-
trit-formal / WSPSkipVectors.lean

**生成物，不要手改。** 生成器：`cargo run -q -p trit-wspace --example lean_vectors -- --skip`；
比对：`python scripts/wsp_lean_align.py`（带 `--write` 重新落盘）。

每条定理都是主库 `Net::forward`（`Layer { resid: true }`）在 3² 全域输入上的实测输出；
`by decide` 由 Lean 内核按 `WSPSkip.lean` 的 `sign(act + x)` 重算一遍。
-/

import TritFormal.WSPSkip
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace SkipConn

def testLayer : Layer :=
  { rows := 2, cols := 2, w := [[.True, .True], [.Unknown, .False]], b := [.False, .True], s := [1, 1] }

def testNet : SkipNet where
  layers := [⟨testLayer, true⟩]

theorem skip_case_0 : SkipNet.forward testNet [.False, .False] = [.False, .Unknown] := by decide
theorem skip_case_1 : SkipNet.forward testNet [.False, .Unknown] = [.False, .True] := by decide
theorem skip_case_2 : SkipNet.forward testNet [.False, .True] = [.False, .True] := by decide
theorem skip_case_3 : SkipNet.forward testNet [.Unknown, .False] = [.False, .Unknown] := by decide
theorem skip_case_4 : SkipNet.forward testNet [.Unknown, .Unknown] = [.False, .True] := by decide
theorem skip_case_5 : SkipNet.forward testNet [.Unknown, .True] = [.Unknown, .True] := by decide
theorem skip_case_6 : SkipNet.forward testNet [.True, .False] = [.Unknown, .Unknown] := by decide
theorem skip_case_7 : SkipNet.forward testNet [.True, .Unknown] = [.True, .True] := by decide
theorem skip_case_8 : SkipNet.forward testNet [.True, .True] = [.True, .True] := by decide
end SkipConn
end WSP
end TritFormal
