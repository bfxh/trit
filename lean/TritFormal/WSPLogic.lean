/-
trit-formal / WSPLogic.lean

`docs/research/WSP-INTERNAL-LOGIC.md` 的 L-C / L-D 最小锚点：

- L-C：把 `benchmarks/wsp-internal-logic` 的 `at_least_two_ones` 网络原样搬进来，
  同时给出一个**显式三状态 DFA 程序**，并证明在声明域（长度 ≤ 3 的 15 个串）上
  网络输出 = DFA 接受结果。这里只主张**声明域内**的等价，不主张域外。
- L-D：给出 `layerPre` / `netTraces`，把每层的前激活保存成轨迹；
  证明最后一条轨迹取符号就是 `Net.forward` 的输出。再把
  `at_least_two_ones` 的轨迹算成显式状态序列（层 1 的 9 个前激活 + 层 2 的整数分数）。
  另外证明三状态 DFA 下层 1 前激活决定状态：benchmark 用 7 状态前缀树读出的
  `hidden_to_state_conflicts=4` 是域外 `DEAD` 拆状态的伪影，不是本网络的 L-D 障碍。
- L-D 干预：把层 1 的 9 个 hidden 单元替换成任意三值，证尾部真实前激活等于
  显式 `programPre`，输出 = `sign(programPre)`；另有一个具体承重单元和一个
  “hidden 不是输入单射”的负结果。仍只覆盖单案例、单层。

模型边界与 M0 实现一致：输入是 `word::encode` 的 2 维/位置编码（3 位 ⇒ 6 维），
`Pos = 1`、`Neg = 0`、`End` 用 `Zero/Pos` 填充。这里不建模 Rust 的 `Trit::Zero`
逻辑语义，只把它当三值权重/激活值。

零依赖：只用 Lean 核心库。
-/

import TritFormal.WSP
import Init.NotationExtra
import TritFormal.WSPNetLayers
import Init.Omega

namespace TritFormal
namespace WSP
namespace Logic

open Trit

/-! ## 1. 显式程序：二字母 DFA -/

/-- 二字母 DFA。`delta[s] = (δ(s,0), δ(s,1))`；`accept[s]` 是状态 `s` 的接受性。 -/
structure Dfa where
  start : Nat
  accept : List Bool
  delta : List (Nat × Nat)

/-- 良构 DFA：起始状态在界内，且每个状态的两个转移目标都在 `accept.length` 内。
`delta` 的越界默认值是自环 `(q, q)`，所以“状态没有显式 delta”本身不破坏良构性。 -/
def Dfa.WF (d : Dfa) : Prop :=
  d.start < d.accept.length ∧
    ∀ q, q < d.accept.length →
      (d.delta.getD q (q, q)).1 < d.accept.length ∧
      (d.delta.getD q (q, q)).2 < d.accept.length

/-- 走一步；串里的 `Zero` 按 0 处理（声明域里只出现 `Pos`/`Neg`）。 -/
def Dfa.step (d : Dfa) (s : Nat) (t : Trit) : Nat :=
  let p := d.delta.getD s (s, s)
  if t = .True then p.2 else p.1

/-- 读完整个串，返回最终状态。 -/
def Dfa.stateOf (d : Dfa) (w : List Trit) : Nat :=
  w.foldl (fun s t => d.step s t) d.start

/-- 显式程序的判决：最终状态是否接受。 -/
def Dfa.run (d : Dfa) (w : List Trit) : Bool :=
  d.accept.getD (d.stateOf w) false

/-! ## 2. 声明域与编码（对应 `word.rs`） -/

/-- 长度为 `n` 的所有 0/1 串（`Neg` 读 0，`Pos` 读 1）。 -/
def wordsOfLen : Nat → List (List Trit)
  | 0 => [[]]
  | n + 1 =>
      (wordsOfLen n).flatMap fun w => [w ++ [.False], w ++ [.True]]

/-- 长度 `0..=maxLen` 的全部串，顺序与 Rust `word::all_words` 一致。 -/
def allWords (maxLen : Nat) : List (List Trit) :=
  (List.range (maxLen + 1)).flatMap wordsOfLen

/-- `word::encode`：每位置 2 维 `(is_one, is_end)`。 -/
def encode (w : List Trit) (maxLen : Nat) : List Trit :=
  (List.range maxLen).flatMap fun i =>
    match w[i]? with
    | some Ternary.True => [.True, .False]
    | some Ternary.False => [.Unknown, .False]
    | _ => [.Unknown, .True]

/-- 串里 `Pos` 的个数（参考语言「至少 2 个 1」）。 -/
def countPos (w : List Trit) : Nat :=
  w.countP fun t => t == .True

/-! ## 3. `at_least_two_ones` 的网络与 DFA -/

/-- `cases.rs::at_least_two_ones` 的层 1，原样 9×6。 -/
def atLeastTwoOnesLayer0 : Layer where
  rows := 9
  cols := 6
  w :=
    [ [.True, .Unknown, .Unknown, .Unknown, .Unknown, .Unknown],
      [.True, .Unknown, .Unknown, .Unknown, .Unknown, .Unknown],
      [.Unknown, .Unknown, .True, .Unknown, .Unknown, .Unknown],
      [.Unknown, .Unknown, .True, .Unknown, .Unknown, .Unknown],
      [.Unknown, .Unknown, .Unknown, .Unknown, .True, .Unknown],
      [.Unknown, .Unknown, .Unknown, .Unknown, .True, .Unknown],
      [.Unknown, .Unknown, .Unknown, .Unknown, .Unknown, .Unknown],
      [.Unknown, .Unknown, .Unknown, .Unknown, .Unknown, .Unknown],
      [.Unknown, .Unknown, .Unknown, .Unknown, .Unknown, .Unknown] ]
  b := [.Unknown, .Unknown, .Unknown, .Unknown, .Unknown, .Unknown, .True, .True, .True]
  s := List.replicate 9 1

/-- 层 2：前 6 项 +1、后 3 项 −1 ⇒ `sign(2·#1 − 3)`。 -/
def atLeastTwoOnesLayer1 : Layer where
  rows := 1
  cols := 9
  w := [[.True, .True, .True, .True, .True, .True, .False, .False, .False]]
  b := [.Unknown]
  s := [1]

/-- `at_least_two_ones` 的两层网络。 -/
def atLeastTwoOnesNet : Net := ⟨[atLeastTwoOnesLayer0, atLeastTwoOnesLayer1]⟩

/-- 网络输出按整数编码，便于在有限域上直接 `decide`（不用三值 `BEq`）。 -/
def netOutputBit (n : Net) (x : List Trit) : List Int :=
  (n.forward x).map fun t => if t = .True then 1 else 0

/-- 显式程序：计数到 2 后饱和的三状态 DFA。
状态 0/1/2 分别表示「已见 0/1/≥2 个 1」。 -/
def atLeastTwoOnesDfa : Dfa where
  start := 0
  accept := [false, false, true]
  delta := [(0, 1), (1, 2), (2, 2)]

/-- 三状态见证：接受集正好 3 个条目。 -/
theorem atLeastTwoOnesDfa_accept_length : atLeastTwoOnesDfa.accept.length = 3 := rfl

/-- 三状态见证：转移表正好 3 个状态。 -/
theorem atLeastTwoOnesDfa_delta_length : atLeastTwoOnesDfa.delta.length = 3 := rfl

/-- 参考语言：至少 2 个 1。 -/
def atLeastTwoOnesLang (w : List Trit) : Bool :=
  decide (2 ≤ countPos w)

/-- L-C 锚点：在声明域（长度 ≤ 3）上，网络输出 = 显式 DFA 的接受结果。 -/
theorem atLeastTwoOnes_net_eq_dfa :
    ∀ w ∈ allWords 3,
      netOutputBit atLeastTwoOnesNet (encode w 3) =
        [if atLeastTwoOnesDfa.run w then 1 else 0] := by
  decide

/-- 显式 DFA 与参考语言在声明域上一致。 -/
theorem atLeastTwoOnes_dfa_eq_lang :
    ∀ w ∈ allWords 3, atLeastTwoOnesDfa.run w = atLeastTwoOnesLang w := by
  decide

/-- 合起来：网络输出等于参考语言（M0 的 `net_vs_dfa` / `dfa_vs_ref` 两条判据）。 -/
theorem atLeastTwoOnes_net_eq_lang :
    ∀ w ∈ allWords 3,
      netOutputBit atLeastTwoOnesNet (encode w 3) =
        [if atLeastTwoOnesLang w then 1 else 0] := by
  intro w hw
  rw [atLeastTwoOnes_net_eq_dfa w hw, atLeastTwoOnes_dfa_eq_lang w hw]

/-! ## 4. L-D：前激活轨迹 -/

/-- 一层的前激活（整数，不取符号），对应 Rust `pre_activations` 的单层输出。 -/
def layerPre (l : Layer) (x : List Trit) : List Int :=
  List.zipWith (fun row bias => preAct row x bias) l.w l.b

/-- 逐层轨迹：每层的前激活列表，按层序排列。 -/
def forwardTraces : List Layer → List Trit → List (List Int)
  | [], _ => []
  | l :: ls, x => layerPre l x :: forwardTraces ls (l.act x)

/-- 网络轨迹。 -/
def netTraces (n : Net) (x : List Trit) : List (List Int) :=
  forwardTraces n.layers x

/-- 单层：取符号的前激活就是 `Layer.act`。 -/
theorem layer_act_eq_sign_pre (l : Layer) (x : List Trit) :
    l.act x = (layerPre l x).map signOf := by
  simp [Layer.act, layerPre, List.map_zipWith]

/-- 非空网络的最后一条轨迹取符号，就是整网输出。 -/
theorem forwardTraces_last_eq (ls : List Layer) (x : List Trit) (h : ls ≠ []) :
    (forwardTraces ls x).getLast?.map (List.map signOf) = some (forwardLayers ls x) := by
  induction ls generalizing x with
  | nil => contradiction
  | cons l ls ih =>
      cases ls with
      | nil =>
          simp [forwardTraces, forwardLayers, layer_act_eq_sign_pre]
      | cons l' ls' =>
          have htail : (l' :: ls') ≠ [] := by simp
          simpa [forwardTraces, forwardLayers, List.getLast?_cons_cons]
            using ih (l.act x) htail

/-- 网络级 L-D 接口：最后一条轨迹取符号 = `Net.forward`。 -/
theorem net_forward_eq_trace_last (n : Net) (x : List Trit) (h : n.layers ≠ []) :
    (netTraces n x).getLast?.map (List.map signOf) = some (n.forward x) := by
  simpa [netTraces, Net.forward] using forwardTraces_last_eq n.layers x h

/-- 层 1 的 9 个前激活：6 个 `is_one` 复制 + 3 个常量 1。 -/
def expectedLayer0Pre (w : List Trit) : List Int :=
  let bit (i : Nat) : Int := if w.getD i .False == .True then 1 else 0
  [bit 0, bit 0, bit 1, bit 1, bit 2, bit 2, 1, 1, 1]

/-- 层 2 的唯一前激活：`2·#1 − 3`。 -/
def expectedLayer1Pre (w : List Trit) : List Int :=
  [2 * (countPos w : Int) - 3]

/-- 声明域上的完整轨迹（层 1 的 9 个整数 + 层 2 的 1 个整数）。 -/
def expectedTrace (w : List Trit) : List (List Int) :=
  [expectedLayer0Pre w, expectedLayer1Pre w]

/-- L-D 锚点：`at_least_two_ones` 在声明域上的轨迹就是上面这组显式整数。 -/
theorem atLeastTwoOnes_traces :
    ∀ w ∈ allWords 3,
      netTraces atLeastTwoOnesNet (encode w 3) = expectedTrace w := by
  decide

/-- **三状态** DFA 下，层 1 前激活决定状态：同一 `hidden` 不会落到两个 DFA 状态。 
这与 benchmark 用 7 状态前缀树读出的 `hidden_to_state_conflicts=4` 相反；后者是
域外 `DEAD` 把“剩余长度”拆进状态造成的。 -/
theorem atLeastTwoOnes_hidden_determines_state :
    ∀ w₁ ∈ allWords 3, ∀ w₂ ∈ allWords 3,
      expectedLayer0Pre w₁ = expectedLayer0Pre w₂ →
        atLeastTwoOnesDfa.stateOf w₁ = atLeastTwoOnesDfa.stateOf w₂ := by
  decide

/-- 同一结论的**实际**版本：直接比较层 1 在编码输入上的前激活，不经过
`expectedLayer0Pre` 中转。 -/
theorem atLeastTwoOnes_layer0_determines_state :
    ∀ w₁ ∈ allWords 3, ∀ w₂ ∈ allWords 3,
      layerPre atLeastTwoOnesLayer0 (encode w₁ 3) =
        layerPre atLeastTwoOnesLayer0 (encode w₂ 3) →
          atLeastTwoOnesDfa.stateOf w₁ = atLeastTwoOnesDfa.stateOf w₂ := by
  decide

/-- 声明域确实是 15 个串（长度 0..=3）。 -/
theorem allWords_three_length : (allWords 3).length = 15 := by
  decide

/-- 声明域里 15 个串互不相同。 -/
theorem allWords_three_nodup : (allWords 3).Nodup := by
  decide

/-- 轨迹的最后一层符号 = 网络输出（具体锚点，直接由上面的通式得到）。 -/
theorem atLeastTwoOnes_forward_eq_trace :
    ∀ w ∈ allWords 3,
      (netTraces atLeastTwoOnesNet (encode w 3)).getLast?.map (List.map signOf) =
        some (atLeastTwoOnesNet.forward (encode w 3)) := by
  intro w hw
  exact net_forward_eq_trace_last atLeastTwoOnesNet (encode w 3) (by decide)

/-! ## 5. L-D 干预：替换层 1 单元后尾部重算

这一节把 benchmark `intervene` 的语义抬成 Lean 对象：保存层 1 的 9 个
激活，替换其中一个单元，再让层 2（尾部网络）重算。`programPre` 是显式
程序对 hidden 的整数读数；`tailPre` 是层 2 的真实前激活。两者相等这条
定理，就是“干预后的输出由显式程序决定”的锚点。 -/

/-- 层 1 的 9 个激活（取符号后的 hidden）。 -/
def hiddenOf (w : List Trit) : List Trit :=
  (layerPre atLeastTwoOnesLayer0 (encode w 3)).map signOf

/-- 只跑层 2 的尾部网络。 -/
def tailOut (h : List Trit) : List Trit := atLeastTwoOnesLayer1.act h

/-- 层 2 的真实前激活（单行）。 -/
def tailPre (h : List Trit) : Int :=
  preAct (atLeastTwoOnesLayer1.w.getD 0 []) h (atLeastTwoOnesLayer1.b.getD 0 .False)

/-- 显式程序对 hidden 的读数：前 6 个 `+1`、后 3 个 `−1`。 -/
def programPre (h : List Trit) : Int :=
  ((h.take 6).map (fun t => t.toInt)).sum -
    ((h.drop 6).map (fun t => t.toInt)).sum

/-- 声明域里层 1 每个位置可能出现的三个值。 -/
def allTrits : List Trit := [.False, .Unknown, .True]

/-- 把第 `i` 个单元替换成 `v`；越界时原样返回。 -/
def replaceAt : List Trit → Nat → Trit → List Trit
  | [], _, _ => []
  | _ :: xs, 0, v => v :: xs
  | x :: xs, n + 1, v => x :: replaceAt xs n v

/-- 尾部层的输出 = 单个前激活取符号。 -/
theorem tailOut_eq_sign (h : List Trit) :
    tailOut h = [signOf (tailPre h)] := by
  simp [tailOut, tailPre, Layer.act, atLeastTwoOnesLayer1]

/-- 原网络前向 = 先取 hidden，再跑尾部层。 -/
theorem atLeastTwoOnes_forward_eq_hidden (w : List Trit) :
    atLeastTwoOnesNet.forward (encode w 3) = tailOut (hiddenOf w) := by
  simp [atLeastTwoOnesNet, Net.forward, forwardLayers, hiddenOf, tailOut,
    layer_act_eq_sign_pre]

/-- 原 hidden 的显式程序读数 = `2·#1 − 3`。 -/
theorem atLeastTwoOnes_programPre_hidden :
    ∀ w ∈ allWords 3, programPre (hiddenOf w) = 2 * (countPos w : Int) - 3 := by
  decide

theorem replaceAt_length (h : List Trit) (n : Nat) (v : Trit) :
    (replaceAt h n v).length = h.length := by
  induction h generalizing n with
  | nil => rfl
  | cons x xs ih =>
      cases n with
      | zero => rfl
      | succ n => simp [replaceAt, ih]

theorem hiddenOf_length (w : List Trit) : (hiddenOf w).length = 9 := by
  simp [hiddenOf, layerPre, atLeastTwoOnesLayer0, List.zipWith]

theorem tailPre_eq_programPre_of_length (h : List Trit) (hh : h.length = 9) :
    tailPre h = programPre h := by
  match h, hh with
  | [a, b, c, d, e, f, g, h₁, i], _ =>
      simp [tailPre, programPre, preAct, atLeastTwoOnesLayer1, Trit.toInt,
        List.zipWith, List.take, List.drop]
      omega

/-- **干预锚点**：在声明域内替换任意一个层 1 单元（三值），尾部真实前激活
都等于显式程序的 `programPre` 读数。 -/
theorem atLeastTwoOnes_tailPre_eq_program :
    ∀ w ∈ allWords 3, ∀ i ∈ List.range 9, ∀ v ∈ allTrits,
      tailPre (replaceAt (hiddenOf w) i v) =
        programPre (replaceAt (hiddenOf w) i v) := by
  intro w _ i _ v _
  apply tailPre_eq_programPre_of_length
  rw [replaceAt_length, hiddenOf_length]

/-- 干预后的输出：`sign(programPre(替换后的 hidden))`。 -/
theorem atLeastTwoOnes_intervention_output :
    ∀ w ∈ allWords 3, ∀ i ∈ List.range 9, ∀ v ∈ allTrits,
      tailOut (replaceAt (hiddenOf w) i v) =
        [signOf (programPre (replaceAt (hiddenOf w) i v))] := by
  intro w hw i hi v hv
  rw [tailOut_eq_sign, atLeastTwoOnes_tailPre_eq_program w hw i hi v hv]

/-- 原 hidden 直接给出的输出符号（`#1 ≥ 2` 读 `True`，否则 `False`）。 -/
theorem atLeastTwoOnes_tailOut_hidden :
    ∀ w ∈ allWords 3,
      tailOut (hiddenOf w) =
        [if atLeastTwoOnesDfa.run w then .True else .False] := by
  decide

/-- 交换整条 hidden：把源串 `w₁` 的 hidden 接到目标串 `w₂` 的尾部，
输出只由源串的显式程序决定，与 `w₂` 无关。 -/
theorem atLeastTwoOnes_interchange :
    ∀ w₁ ∈ allWords 3, ∀ w₂ ∈ allWords 3,
      tailOut (hiddenOf w₁) =
        [if atLeastTwoOnesDfa.run w₁ then .True else .False] := by
  intro w₁ h₁ _w₂ _h₂
  exact atLeastTwoOnes_tailOut_hidden w₁ h₁

/-- **负结果**：hidden 不是输入的单射；`[]` 和 `[False]` 共享同一条 hidden。
这对应 benchmark 的 15 个串 → 8 个 hidden 类；L-D 的映射必然是商映射，不是逐串恢复。 -/
theorem atLeastTwoOnes_hidden_not_injective :
    ∃ w₁ w₂, w₁ ∈ allWords 3 ∧ w₂ ∈ allWords 3 ∧ w₁ ≠ w₂ ∧
      hiddenOf w₁ = hiddenOf w₂ := by
  refine ⟨[], [.False], ?_, ?_, ?_, ?_⟩ <;> decide

/-- **具体承重**：`[True, True]` 的层 1 第 0 个单元从 `+1` 改成 `−1`，
尾部输出从 `True`（接受）翻成 `False`（拒绝）。这个单元不是装饰。 -/
theorem atLeastTwoOnes_unit0_load_bearing :
    tailOut (replaceAt (hiddenOf [.True, .True]) 0 .False) = [.False] ∧
      tailOut (hiddenOf [.True, .True]) = [.True] := by
  constructor <;> decide

end Logic
end WSP
end TritFormal


-- @proof-triple positive: atLeastTwoOnes_forward_eq_trace
-- @proof-triple negative: atLeastTwoOnes_hidden_not_injective
-- @proof-triple hardened: atLeastTwoOnes_net_eq_dfa
