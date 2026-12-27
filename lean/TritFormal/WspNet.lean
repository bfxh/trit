/-
trit-formal / WspNet.lean

`trit-wspace` 的前馈面：`Net::new` 的相邻层检查与 `Layer::activate` 的三值前向。

模型范围（如实）：

- `WChain`：层链良构，逐对 `前.rows = 后.cols`，对应 `Net::new` 里
  `pair[0].rows != pair[1].cols` 的拒绝；
- `WNet`：头层 + 尾链 + 良构证明，对应 `Net { layers }`（至少一层）；
- `activate`：`out[r] = sign(Σ w·x + b)`，行主序取权重、`i32` 累加后取符号，
  对应 `Layer::activate`；
- `runLayers` / `forward`：逐层应用，输入长度必须等于首层 `cols`，
  对应 `Net::forward` 的形状检查；
- `forwardBatch`：逐行 `forward`，任一行失败整批 `none`，对应 `Net::forward_batch`
  的 `map(forward).collect()`；`forwardBatch_eq_mapM` 把它与 `mapM id` 对齐。

证明了什么：

- `runLayers_length`：链良构 + 输入长度对 ⇒ 每层输出长度等于该层 `rows`，
  整链输出长度等于末层 `rows`。这条就是“相邻层首尾相接”在运行时的兑现；
- `activate_length`：一层输出正好 `rows` 个；
- `activate_getElem?`：第 `r` 行输出就是 `sign(Σ w·x + b)` 的符号；
- `forwardBatch_length`：批量成功时输出行数等于输入行数；
- `forwardBatch_eq_mapM`：批量就是逐行 `forward` 的 `mapM`，不吞行、不重排；
- `no_chain_of_mismatch`：相邻层形状对不上时不存在良构链——`Net::new` 的拒绝
  不是“运行时报错”，而是类型层面就没有这个对象。

覆盖边界：`Layer::raw` / `readout` 的 f32 读数、`pre_activations`、`scales`
不进模型（`activate` 本身不含 scale，Rust 侧另有 `scale_gauge_is_behavioral_noop`
钉住规范自由度）；`net.rs` 因此仍留在 `.github/lean-pending.txt`，等 f32 读数
口径补齐再搬清单。本文件只证明三值前向这一条主路径。
-/

import Init.Data.List.Nat.Range
import Init.Data.List.Monadic
import TritFormal.WspPatch
import Init.RCases
import Init.NotationExtra

/-- 一层权重在行 `r` 上的 `cols` 个权重（行主序切片）。 -/
def rowW (L : WLayer) (r : Nat) : List WTrit :=
  (L.w.drop (r * L.cols)).take L.cols

/-- 三值点积的整数读数：`Σ w·x`。 -/
def dot (ws xs : List WTrit) : Int :=
  (ws.zipWith (fun w x => w.toInt * x.toInt) xs).sum

/-- 行 `r` 的 pre-activation：偏置 + 点积（`Layer::activate` 的 `acc`）。 -/
def preAct (L : WLayer) (x : List WTrit) (r : Nat) : Int :=
  (L.b[r]?.map WTrit.toInt).getD 0 + dot (rowW L r) x

/-- 行 `r` 的输出：`sign(acc)`。 -/
def actRow (L : WLayer) (x : List WTrit) (r : Nat) : WTrit :=
  WTrit.signOf (preAct L x r)

/-- 一层的三值前向：`rows` 个 `sign(Σ w·x + b)`。 -/
def activate (L : WLayer) (x : List WTrit) : List WTrit :=
  (List.range L.rows).map (actRow L x)

/-- 一层的输出行数。 -/
theorem activate_length (L : WLayer) (x : List WTrit) :
    (activate L x).length = L.rows := by
  simp [activate]

/-- 第 `r` 行输出就是 `sign(preAct)`。 -/
theorem activate_getElem? {L : WLayer} {x : List WTrit} {r : Nat} (hr : r < L.rows) :
    (activate L x)[r]? = some (actRow L x r) := by
  simp [activate, hr]

/-- 层链良构：逐对 `前.rows = 后.cols`（`Net::new` 的相邻层检查）。 -/
inductive WChain : WLayer → List WLayer → Prop
  /-- 只有一层：没有相邻对要检查。 -/
  | nil (L : WLayer) : WChain L []
  /-- 头两层相接，其余递归。 -/
  | cons {L L' : WLayer} {ls : List WLayer}
      (h : L.rows = L'.cols) (t : WChain L' ls) : WChain L (L' :: ls)

/-- 链的输出行数：末层的 `rows`。 -/
def outRows : WLayer → List WLayer → Nat
  | L, [] => L.rows
  | _, L' :: ls => outRows L' ls

/-- 逐层应用；任一层输入长度不对就 `none`（`Net::forward` 的形状检查）。 -/
def runLayers : List WLayer → List WTrit → Option (List WTrit)
  | [], x => some x
  | L :: ls, x =>
      if x.length = L.cols then runLayers ls (activate L x) else none

/-- 良构网络：头层 + 尾链。至少一层由结构本身保证。 -/
structure WNet where
  /-- 首层（紧邻输入）。 -/
  head : WLayer
  /-- 其余层，按输入→输出排列。 -/
  tail : List WLayer
  /-- 相邻层首尾相接。 -/
  chain : WChain head tail

namespace WNet

/-- 输出维度：末层 `rows`。 -/
def outDim (net : WNet) : Nat := outRows net.head net.tail

/-- 三值前向：先查输入长度，再逐层应用。 -/
def forward (net : WNet) (x : List WTrit) : Option (List WTrit) :=
  if x.length = net.head.cols then runLayers (net.head :: net.tail) x else none

/-- 批量前向：逐行 `forward`，任一行失败整批 `none`（`Net::forward_batch` 的 collect）。 -/
def forwardBatch (net : WNet) : List (List WTrit) → Option (List (List WTrit))
  | [] => some []
  | x :: xs =>
      (net.forward x).bind (fun y => (net.forwardBatch xs).map (fun ys => y :: ys))

/-- 批量成功时输出行数等于输入行数。 -/
theorem forwardBatch_length {net : WNet} {xs : List (List WTrit)} {ys : List (List WTrit)}
    (h : net.forwardBatch xs = some ys) : ys.length = xs.length := by
  induction xs generalizing ys with
  | nil =>
      simp [forwardBatch] at h
      subst h
      rfl
  | cons x xs ih =>
      simp only [forwardBatch] at h
      cases hf : net.forward x with
      | none => simp [hf] at h
      | some y =>
          simp only [hf, Option.bind_some] at h
          cases hb : net.forwardBatch xs with
          | none => simp [hb] at h
          | some ys' =>
              simp only [hb, Option.map_some, Option.some.injEq] at h
              subst h
              simp [ih hb]

/-- 批量前向就是逐行 `forward` 的 `mapM`：逐条对应，任一行失败整批失败。 -/
theorem forwardBatch_eq_mapM (net : WNet) (xs : List (List WTrit)) :
    net.forwardBatch xs = (xs.map net.forward).mapM id := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
      simp [forwardBatch, List.mapM_cons, ih, Option.map_eq_bind, Function.comp_def]

end WNet

/-- 链良构 + 输入长度对 ⇒ 整链输出长度等于末层 `rows`。 -/
theorem runLayers_length {L : WLayer} {ls : List WLayer} (hc : WChain L ls)
    {x : List WTrit} (hx : x.length = L.cols) :
    ∃ y, runLayers (L :: ls) x = some y ∧ y.length = outRows L ls := by
  induction hc generalizing x with
  | nil L =>
      refine ⟨activate L x, ?_, ?_⟩
      · simp [runLayers, hx]
      · simpa [outRows] using activate_length L x
  | @cons L L' ls hrow _ ih =>
      have hx' : (activate L x).length = L'.cols := by
        rw [activate_length, hrow]
      obtain ⟨y, hy, hlen⟩ := ih hx'
      refine ⟨y, ?_, ?_⟩
      · have step : runLayers (L :: L' :: ls) x
            = runLayers (L' :: ls) (activate L x) := by
          simp [runLayers, hx]
        rw [step]
        exact hy
      · simpa [outRows] using hlen

/-- 网络前向：形状对 ⇒ 输出长度等于 `outDim`。 -/
theorem forward_length (net : WNet) {x : List WTrit} (hx : x.length = net.head.cols) :
    ∃ y, net.forward x = some y ∧ y.length = net.outDim := by
  unfold WNet.forward WNet.outDim
  simp only [hx, ite_true]
  exact runLayers_length net.chain hx

/-- 相邻层形状对不上时不存在良构链：`Net::new` 的拒绝在类型层面就成立。 -/
theorem no_chain_of_mismatch {L L' : WLayer} {ls : List WLayer}
    (h : L.rows ≠ L'.cols) : ¬ WChain L (L' :: ls) := by
  intro hc
  cases hc with
  | cons hrow _ => exact h hrow

-- @proof-triple positive: forwardBatch_eq_mapM
-- @proof-triple negative: no_chain_of_mismatch
-- @proof-triple hardened: activate_length
