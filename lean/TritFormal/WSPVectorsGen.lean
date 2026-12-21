/-
trit-formal / WSPVectorsGen.lean

**生成物，不要手改。** 生成器：`cargo run -q -p trit-wspace --example lean_vectors`；
比对：`python scripts/wsp_lean_align.py`（带 `--write` 重新落盘）。

每条定理都是主库 `Net::forward` 在**全域输入**上的实测输出；`by decide` 由 Lean 内核
重算一遍。主库前向一改，生成物就对不上，脚本判红。
-/

import TritFormal.WSP
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace Vectors

def refXor : Net where
  layers := [{ rows := 2, cols := 2, w := [[.False, .False], [.False, .False]], b := [.False, .True], s := [1, 1] },
    { rows := 1, cols := 2, w := [[.False, .True]], b := [.False], s := [1] }]

theorem refXor_case_0 : Net.forward refXor [.False, .False] = [.False] := by decide
theorem refXor_case_1 : Net.forward refXor [.False, .Unknown] = [.Unknown] := by decide
theorem refXor_case_2 : Net.forward refXor [.False, .True] = [.True] := by decide
theorem refXor_case_3 : Net.forward refXor [.Unknown, .False] = [.Unknown] := by decide
theorem refXor_case_4 : Net.forward refXor [.Unknown, .Unknown] = [.True] := by decide
theorem refXor_case_5 : Net.forward refXor [.Unknown, .True] = [.Unknown] := by decide
theorem refXor_case_6 : Net.forward refXor [.True, .False] = [.True] := by decide
theorem refXor_case_7 : Net.forward refXor [.True, .Unknown] = [.Unknown] := by decide
theorem refXor_case_8 : Net.forward refXor [.True, .True] = [.False] := by decide

def refMixed : Net where
  layers := [{ rows := 3, cols := 3, w := [[.True, .Unknown, .False], [.False, .True, .Unknown], [.Unknown, .False, .True]], b := [.Unknown, .True, .False], s := [1, 1, 1] },
    { rows := 2, cols := 3, w := [[.True, .Unknown, .False], [.False, .True, .True]], b := [.Unknown, .False], s := [1, 1] }]

theorem refMixed_case_0 : Net.forward refMixed [.False, .False, .False] = [.True, .False] := by decide
theorem refMixed_case_1 : Net.forward refMixed [.False, .False, .Unknown] = [.False, .True] := by decide
theorem refMixed_case_2 : Net.forward refMixed [.False, .False, .True] = [.False, .True] := by decide
theorem refMixed_case_3 : Net.forward refMixed [.False, .Unknown, .False] = [.True, .False] := by decide
theorem refMixed_case_4 : Net.forward refMixed [.False, .Unknown, .Unknown] = [.Unknown, .Unknown] := by decide
theorem refMixed_case_5 : Net.forward refMixed [.False, .Unknown, .True] = [.False, .True] := by decide
theorem refMixed_case_6 : Net.forward refMixed [.False, .True, .False] = [.True, .False] := by decide
theorem refMixed_case_7 : Net.forward refMixed [.False, .True, .Unknown] = [.Unknown, .Unknown] := by decide
theorem refMixed_case_8 : Net.forward refMixed [.False, .True, .True] = [.Unknown, .Unknown] := by decide
theorem refMixed_case_9 : Net.forward refMixed [.Unknown, .False, .False] = [.True, .False] := by decide
theorem refMixed_case_10 : Net.forward refMixed [.Unknown, .False, .Unknown] = [.Unknown, .False] := by decide
theorem refMixed_case_11 : Net.forward refMixed [.Unknown, .False, .True] = [.False, .True] := by decide
theorem refMixed_case_12 : Net.forward refMixed [.Unknown, .Unknown, .False] = [.True, .False] := by decide
theorem refMixed_case_13 : Net.forward refMixed [.Unknown, .Unknown, .Unknown] = [.True, .False] := by decide
theorem refMixed_case_14 : Net.forward refMixed [.Unknown, .Unknown, .True] = [.False, .True] := by decide
theorem refMixed_case_15 : Net.forward refMixed [.Unknown, .True, .False] = [.True, .False] := by decide
theorem refMixed_case_16 : Net.forward refMixed [.Unknown, .True, .Unknown] = [.True, .False] := by decide
theorem refMixed_case_17 : Net.forward refMixed [.Unknown, .True, .True] = [.Unknown, .Unknown] := by decide
theorem refMixed_case_18 : Net.forward refMixed [.True, .False, .False] = [.True, .False] := by decide
theorem refMixed_case_19 : Net.forward refMixed [.True, .False, .Unknown] = [.True, .False] := by decide
theorem refMixed_case_20 : Net.forward refMixed [.True, .False, .True] = [.False, .False] := by decide
theorem refMixed_case_21 : Net.forward refMixed [.True, .Unknown, .False] = [.True, .False] := by decide
theorem refMixed_case_22 : Net.forward refMixed [.True, .Unknown, .Unknown] = [.True, .False] := by decide
theorem refMixed_case_23 : Net.forward refMixed [.True, .Unknown, .True] = [.Unknown, .False] := by decide
theorem refMixed_case_24 : Net.forward refMixed [.True, .True, .False] = [.True, .False] := by decide
theorem refMixed_case_25 : Net.forward refMixed [.True, .True, .Unknown] = [.True, .False] := by decide
theorem refMixed_case_26 : Net.forward refMixed [.True, .True, .True] = [.True, .False] := by decide

end Vectors
end WSP
end TritFormal
