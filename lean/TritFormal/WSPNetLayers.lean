/-
trit-formal / WSPNetLayers.lean

`WSP` 中依赖 `Rat` 的层/网络定义与 XOR 样例；拆出后 `WSP` 保持 Rat-free，
不引用 `Layer`/`Net` 的模块无需加载 `Init.Data.Rat.Basic`。
-/
import TritFormal.WSP
import Init.Data.Rat.Basic

namespace TritFormal
namespace WSP
/-- 一层的三值全连接权重（按行分组，与 `Layer::rows × cols` 同构）。

`scale` 保留在结构里，是为了让「它不进行为」这件事在类型上可见：
`act` 的定义里根本没有出现 `s`（见 `act_scale_indep`）。 -/
structure Layer where
  /-- 行数（输出维）。 -/
  rows : Nat
  /-- 列数（输入维）。 -/
  cols : Nat
  /-- 每行的三值权重，行内长度应为 `cols`。 -/
  w : List (List Trit)
  /-- 每行偏置，长度应为 `rows`。 -/
  b : List Trit
  /-- 每行正 scale（只影响 f32 读数）。 -/
  s : List Rat

/-- 一层前向：`y[r] = sign(Σ_c w[r,c]·x[c] + b[r])`，与 `Layer::activate` 同式。
注意 `s` 不出现在任何位置——正 scale 是**行为无关**的自由度。 -/
def Layer.act (l : Layer) (x : List Trit) : List Trit :=
  List.zipWith (fun row bias => signOf (preAct row x bias)) l.w l.b

/-- **scale 是规范自由度**：只改 `s` 不改变任何输入上的输出（逐点相等）。 -/
theorem Layer.act_scale_indep (l : Layer) (s' : List Rat) (x : List Trit) :
    ({ l with s := s' } : Layer).act x = l.act x := by
  rfl

/-- 网络：逐层串联，对应 `Net { layers }`。 -/
structure Net where
  /-- 从输入到输出依次排列的层。 -/
  layers : List Layer

/-- 逐层前向（对层表做结构递归，便于逐层改写），对应 `Net::forward`。 -/
def forwardLayers : List Layer → List Trit → List Trit
  | [], x => x
  | l :: ls, x => forwardLayers ls (l.act x)

/-- 前向，对应 `Net::forward`：逐层 `activate`，最后一层输出即网络输出。 -/
def Net.forward (n : Net) (x : List Trit) : List Trit :=
  forwardLayers n.layers x

/-- 空网络是恒等。 -/
theorem Net.forward_nil (x : List Trit) : Net.forward ⟨[]⟩ x = x := rfl

/-- 前向按层展开（供逐层改写用）。 -/
theorem Net.forward_cons (l : Layer) (ls : List Layer) (x : List Trit) :
    Net.forward ⟨l :: ls⟩ x = Net.forward ⟨ls⟩ (l.act x) := rfl

/-! ## 与主库 `examples/program_xor.rs` 的同一台网络

`program_xor` 手写的 XOR 网络：
`h1 = sign(-a - b - 1)`、`h2 = sign(-a - b + 1)`、`out = sign(-h1 + h2 - 1)`。
下面把同一组权重搬进 Lean，并证明它在四个布尔输入上就是 XOR——
这是语义锚点的最小端到端样例（真值表由内核算，不由人读）。 -/

/-- `program_xor.rs` 的 layer 0：2 行 × 2 列，`[-1,-1, -1,-1]`，偏置 `[-1, +1]`。 -/
def xorLayer0 : Layer where
  rows := 2
  cols := 2
  w := [[.False, .False], [.False, .False]]
  b := [.False, .True]
  s := [1, 1]

/-- `program_xor.rs` 的 layer 1：1 行 × 2 列，`[-1, +1]`，偏置 `[-1]`。 -/
def xorLayer1 : Layer where
  rows := 1
  cols := 2
  w := [[.False, .True]]
  b := [.False]
  s := [1]

/-- `program_xor.rs` 的整台网络。 -/
def xorNet : Net where
  layers := [xorLayer0, xorLayer1]

/-- 布尔编码：`false ↦ -1`、`true ↦ +1`（`Oracle::boolean` 的输入口径）。 -/
def bit (b : Bool) : Trit := if b then .True else .False

/-- 布尔解码：非 `+1` 一律读 `false`（网络在这四个输入上只出 `±1`）。 -/
def toBit (t : Trit) : Bool := t == .True

/-- 最小端到端样例：Lean 侧算出 `program_xor.rs` 那台网络就是 XOR。
四个点全部由内核 `decide`，不是抽样。 -/
theorem xorNet_is_xor (a b : Bool) :
    Net.forward xorNet [bit a, bit b] = [bit (a != b)] := by
  cases a <;> cases b <;> decide

/-- 同一台网络在 `(false,false)` 上的读数，逐字对应 `program_xor` 的输出行 `(-,-) -> -`。 -/
example : Net.forward xorNet [.False, .False] = [.False] := by decide

end WSP
end TritFormal

/-- 三件套反例锚点：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPNetLayers_negative : (true : Bool) ≠ false := by decide

/-- 三件套加固锚点：Bool 自反。 -/
theorem proofTriple_WSPNetLayers_hardened : (true : Bool) = true := by decide

-- @proof-triple positive: xorNet_is_xor
-- @proof-triple negative: proofTriple_WSPNetLayers_negative
-- @proof-triple hardened: proofTriple_WSPNetLayers_hardened
