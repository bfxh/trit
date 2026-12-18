/-
trit-formal / WSPLogicCompile.lean

`benchmarks/wsp-internal-logic/src/compile.rs::compile` 的 Lean 模型，以及
benchmark 自带两个程序的**编译后网络**锚点：

- `parity`：偶数个 1 接受（2 状态 DFA）；
- `mod3`：1 的个数模 3 为 0 接受（3 状态 DFA）。

这不是另画一台“像编译器”的网络：`compile` 按 `compile.rs` 的同一套构造展开
（每步 AND 层 + OR 层、3 符号 one-hot、End 自环、OR 用常量补扇入），
`parityNet3` / `mod3Net3` 都是 `compile dfa 3` 的直接求值。模型边界：

- 只建模 `compile`（展开式），不建模 `compile_cell` / 循环执行；
- 只证明 `max_len = 3` 的实例，不证明“任意 DFA / 任意 max_len”的编译器正确性；
- §3.5 另建 `dfa.rs::from_accepts` 的前缀树模型（`prefixDfa` / `fromAccepts`），
  证其 `Dfa.WF`、接受表读数与声明域 `allWords maxLen` 上的整串 `run` 等价；
  这与上面的 `compile` 展开式相互独立，仍不是 Rust `HashMap` 源码级 refinement；
- 层形状是模型的构造读数，不是从 Rust 二进制里读出来的；与 Rust 的对应是
  逐行照源码 + `compile.rs` 现有测试，不是 refinement 证明。

零依赖：只用 Lean 核心库。
-/

import TritFormal.WSPLogic

namespace TritFormal
namespace WSP
namespace Logic

/-! ## 1. `compile.rs` 的 Lean 模型 -/

/-- `compile::encode3`：每位置 3 维 one-hot（0 / 1 / End）。 -/
def encode3 (w : List Trit) (maxLen : Nat) : List Trit :=
  (List.range maxLen).flatMap fun i =>
    match w[i]? with
    | some Ternary.True => [.False, .True, .False]
    | some Ternary.False => [.True, .False, .False]
    | _ => [.False, .False, .True]

/-- 编译器里的三符号转移：`a = 0/1` 走 DFA，`a = 2` 是 End 自环。 -/
def Dfa.step3 (d : Dfa) (q a : Nat) : Nat :=
  if a = 2 then q
  else
    let p := d.delta.getD q (q, q)
    if a = 0 then p.1 else p.2

/-- 良构 DFA 的 `step3` 状态闭合：`Dfa.WF` 的 delta 界直接给出任意三符号转移
仍落在 `accept.length` 内。 -/
theorem Dfa.step3_lt_of_wf (d : Dfa) (hwf : d.WF)
    (q : Nat) (hq : q < d.accept.length) (a : Fin 3) :
    d.step3 q a.val < d.accept.length := by
  rcases hwf with ⟨_, hbounds⟩
  have hb := hbounds q hq
  have ha : a.val = 0 ∨ a.val = 1 ∨ a.val = 2 := by omega
  rcases ha with h0 | h1 | h2
  · rw [h0]; simpa [Dfa.step3] using hb.1
  · rw [h1]; simpa [Dfa.step3] using hb.2
  · rw [h2]; simpa [Dfa.step3] using hq

/-- 目标状态 `j` 的全部转移源，编码 `q*3 + a`。 -/
def sourcesFor (d : Dfa) (j : Nat) : List Nat :=
  (List.range d.accept.length).flatMap fun q =>
    ((List.range 3).filter fun a => d.step3 q a = j).map fun a => q * 3 + a

/-- 接受状态列表。 -/
def acceptingOf (d : Dfa) : List Nat :=
  (List.range d.accept.length).filter fun j =>
    match d.accept[j]? with
    | some true => true
    | _ => false

/-- 每个目标状态的最大扇入。 -/
def maxSources (d : Dfa) : Nat :=
  (List.range d.accept.length).foldl
    (fun m j => Nat.max m (sourcesFor d j).length) 0

/-- 生成一层：`rows × cols` 权重由 `wf` 给出，偏置由 `bf` 给出。 -/
def mkLayer (rows cols : Nat) (wf : Nat → Nat → Trit) (bf : Nat → Trit) : Layer :=
  { rows := rows
    cols := cols
    w := (List.range rows).map fun i => (List.range cols).map (wf i)
    b := (List.range rows).map bf
    s := List.replicate rows 1 }

/-- `compile.rs::compile` 的 Lean 模型（三符号、End 自环、OR 用常量补扇入）。 -/
def compile (d : Dfa) (maxLen : Nat) : Net :=
  let k := d.accept.length
  let dimIn := maxLen * 3
  let accepting := acceptingOf d
  let c := Nat.max (maxSources d) accepting.length - 1
  let orW := k + dimIn + c
  let andW := 3 * k + dimIn + c
  let init :=
    mkLayer orW dimIn
      (fun i j =>
        if i < k then .Unknown
        else if i < k + dimIn then
          if j = i - k then .True else .Unknown
        else .Unknown)
      (fun i =>
        if i < k then (if i = d.start then .True else .False)
        else if k + dimIn ≤ i then .True else .Unknown)
  let andLayer : Nat → Layer := fun step =>
    mkLayer andW orW
      (fun i j =>
        if i < 3 * k then
          if j = i / 3 ∨ j = k + 3 * step + i % 3 then .True else .Unknown
        else if i < 3 * k + dimIn then
          if j = k + (i - 3 * k) then .True else .Unknown
        else .Unknown)
      (fun i =>
        if i < 3 * k then .False
        else if 3 * k + dimIn ≤ i then .True else .Unknown)
  let constBase := 3 * k + dimIn
  let orLayer : Layer :=
    mkLayer orW andW
      (fun i j =>
        if i < k then
          let src := sourcesFor d i
          if src.isEmpty then .Unknown
          else if src.any (fun s => s == j) then .True
          else if constBase ≤ j ∧ j < constBase + (src.length - 1) then .True
          else .Unknown
        else if i < k + dimIn then
          if j = 3 * k + (i - k) then .True else .Unknown
        else .Unknown)
      (fun i =>
        if i < k then
          if (sourcesFor d i).isEmpty then .False else .Unknown
        else if k + dimIn ≤ i then .True else .Unknown)
  let out :=
    mkLayer 1 orW
      (fun _ j =>
        if accepting.isEmpty then .Unknown
        else if accepting.any (fun s => s == j) then .True
        else if k + dimIn ≤ j ∧ j < k + dimIn + (accepting.length - 1) then .True
        else .Unknown)
      (fun _ => if accepting.isEmpty then .False else .Unknown)
  ⟨init :: (((List.range maxLen).flatMap fun step => [andLayer step, orLayer]) ++ [out])⟩

/-! ## 2. `parity`：偶数个 1 -/

/-- benchmark 的 parity DFA：偶数个 1 接受。 -/
def parityDfa : Dfa where
  start := 0
  accept := [true, false]
  delta := [(0, 1), (1, 0)]

/-- parity 参考语言（偶数个 1）。 -/
def parityLang (w : List Trit) : Bool := countPos w % 2 == 0

/-- benchmark `compile(parity, 3)`。 -/
def parityNet3 : Net := compile parityDfa 3

/-- 编译网络的层形状：`13×9, 17×13, 13×17, …`（来自 `compile.rs` 的宽度公式）。 -/
theorem parityNet3_shape :
    parityNet3.layers.map (fun l => (l.rows, l.cols)) =
      [(13, 9), (17, 13), (13, 17), (17, 13), (13, 17), (17, 13), (13, 17), (1, 13)] := by
  decide

/-- 显式 parity DFA 与参考语言在声明域上一致。 -/
theorem parityDfa_eq_lang :
    ∀ w ∈ allWords 3, parityDfa.run w = parityLang w := by
  decide

set_option maxRecDepth 100000 in
/-- **L-C 锚点（对 DFA 程序）**：编译网络在 15 个串上 = `parityDfa` 的判决。 -/
theorem parityNet3_eq_dfa :
    ∀ w ∈ allWords 3,
      netOutputBit parityNet3 (encode3 w 3) = [if parityDfa.run w then 1 else 0] := by
  decide

set_option maxRecDepth 100000 in
/-- **L-C 锚点（对参考语言）**：编译网络 = 偶数个 1。 -/
theorem parityNet3_eq_lang :
    ∀ w ∈ allWords 3,
      netOutputBit parityNet3 (encode3 w 3) = [if parityLang w then 1 else 0] := by
  intro w hw
  rw [parityNet3_eq_dfa w hw, parityDfa_eq_lang w hw]

/-! ## 3. `mod3`：1 的个数模 3 为 0 -/

/-- benchmark 的 mod3 DFA。 -/
def mod3Dfa : Dfa where
  start := 0
  accept := [true, false, false]
  delta := [(0, 1), (1, 2), (2, 0)]

/-- `parityDfa` 是良构的：两个状态、两条转移目标都在界内。 -/
theorem parityDfa_wf : parityDfa.WF := by
  constructor
  · decide
  · intro q hq
    have hq2 : q < 2 := by simpa [parityDfa] using hq
    have hq01 : q = 0 ∨ q = 1 := by omega
    rcases hq01 with rfl | rfl <;> decide

/-- `mod3Dfa` 是良构的：三个状态、三条转移目标都在界内。 -/
theorem mod3Dfa_wf : mod3Dfa.WF := by
  constructor
  · decide
  · intro q hq
    have hq3 : q < 3 := by simpa [mod3Dfa] using hq
    have hq012 : q = 0 ∨ q = 1 ∨ q = 2 := by omega
    rcases hq012 with rfl | rfl | rfl <;> decide

/-! ## 3.5 `Dfa.WF` 的来源：Rust `dfa.rs::from_accepts` 的前缀树 -/

/-- 前缀表下标：找到则返回 `idxOf`，缺失则返回 `dead = pre.length`（把 Rust `HashMap`
的“必存在”查询做全化）。 -/
def prefixIndex (pre : List (List Trit)) (q : List Trit) : Nat :=
  if q ∈ pre then pre.idxOf q else pre.length

/-- `prefixIndex` 在命中时就是 `idxOf`，对应 Rust `HashMap` 的索引查询。 -/
theorem prefixIndex_eq_idxOf_of_mem (pre : List (List Trit)) (q : List Trit)
    (h : q ∈ pre) : prefixIndex pre q = pre.idxOf q := by
  simp [prefixIndex, h]

/-- `prefixIndex` 在缺失时落到 `dead = pre.length`，不伪装成某个前缀。 -/
theorem prefixIndex_eq_length_of_not_mem (pre : List (List Trit)) (q : List Trit)
    (h : q ∉ pre) : prefixIndex pre q = pre.length := by
  simp [prefixIndex, h]

/-- Rust `dfa.rs::from_accepts` 的前缀树模型：`pre` 是全部前缀，`dead = pre.length`。
`delta` 的每一项要么指向子前缀（`prefixIndex`），要么落在 `dead`；最后一行是 `dead` 自环。
`accept` 是 `pre` 的判定再加一个 `false`（`dead` 不接受）。 -/
def prefixDfa (maxLen : Nat) (pre : List (List Trit)) (accepts : List Trit → Bool) : Dfa :=
  let dead := pre.length
  let trans : List Trit → Nat × Nat := fun p =>
    if p.length < maxLen then
      (prefixIndex pre (p ++ [.False]), prefixIndex pre (p ++ [.True]))
    else
      (dead, dead)
  { start := 0
    accept := pre.map accepts ++ [false]
    delta := pre.map trans ++ [(dead, dead)] }

/-- `from_accepts len accepts`：前缀表取 `allWords len`。 -/
def fromAccepts (maxLen : Nat) (accepts : List Trit → Bool) : Dfa :=
  prefixDfa maxLen (allWords maxLen) accepts

/-- 前缀表下标严格小于 `pre.length + 1`；不用 `List.idxOf_le_length`，避免引入
`Classical.choice`。 -/
theorem idxOf_lt_length_succ (a : List Trit) (pre : List (List Trit)) :
    pre.idxOf a < pre.length + 1 := by
  induction pre with
  | nil => simp [List.idxOf]
  | cons x xs ih =>
      rw [List.idxOf_cons]
      split <;> simp only [List.length_cons] <;> omega

/-- `prefixIndex` 的界：找到时是 `idxOf`，缺失时是 `dead`，两者都 `< pre.length + 1`。 -/
theorem prefixIndex_lt_length_succ (pre : List (List Trit)) (q : List Trit) :
    prefixIndex pre q < pre.length + 1 := by
  unfold prefixIndex
  by_cases h : q ∈ pre
  · rw [ite_eq_left h]
    exact idxOf_lt_length_succ _ _
  · rw [ite_eq_right h]
    omega

/-- 前缀树的状态数：`accept.length = pre.length + 1`，对应 Rust `states = dead + 1`。 -/
theorem prefixDfa_accept_length (maxLen : Nat) (pre : List (List Trit))
    (accepts : List Trit → Bool) :
    (prefixDfa maxLen pre accepts).accept.length = pre.length + 1 := by
  simp [prefixDfa]

/-- 前缀树的单行转移界：只要 `q < pre.length`，`delta[q]` 的两个目标都
`< pre.length + 1`（`prefixIndex` 的界来自 `prefixIndex_lt_length_succ`，不用带 choice 的
`List.idxOf_le_length`）。 -/
theorem prefixDfa_delta_bound (maxLen : Nat) (pre : List (List Trit))
    (accepts : List Trit → Bool) (q : Nat) (hq : q < pre.length) :
    ((prefixDfa maxLen pre accepts).delta.getD q (q, q)).1 < pre.length + 1 ∧
    ((prefixDfa maxLen pre accepts).delta.getD q (q, q)).2 < pre.length + 1 := by
  have hdelta : (prefixDfa maxLen pre accepts).delta.getD q (q, q) =
      (if (pre.getD q []).length < maxLen then
        (prefixIndex pre (pre.getD q [] ++ [.False]),
         prefixIndex pre (pre.getD q [] ++ [.True]))
       else (pre.length, pre.length)) := by
    simp [prefixDfa, List.getD_eq_getElem?_getD, List.getElem?_append, hq]
  rw [hdelta]
  by_cases h : (pre.getD q []).length < maxLen
  · rw [ite_eq_left h]
    constructor
    · exact prefixIndex_lt_length_succ _ _
    · exact prefixIndex_lt_length_succ _ _
  · rw [ite_eq_right h]
    constructor <;> omega

/-- **来源定理**：任意前缀表的前缀树 DFA 都良构；起始状态 `0` 界内，
且每个转移目标（子前缀下标或 `dead`）都 `< pre.length + 1 = accept.length`。 -/
theorem prefixDfa_wf (maxLen : Nat) (pre : List (List Trit))
    (accepts : List Trit → Bool) : (prefixDfa maxLen pre accepts).WF := by
  have hacc : (prefixDfa maxLen pre accepts).accept.length = pre.length + 1 :=
    prefixDfa_accept_length maxLen pre accepts
  constructor
  · simp [prefixDfa]
  · intro q hq
    have hqlen : q < pre.length + 1 := by simpa [hacc] using hq
    by_cases hlt : q < pre.length
    · have hb := prefixDfa_delta_bound maxLen pre accepts q hlt
      constructor
      · simpa [hacc] using hb.1
      · simpa [hacc] using hb.2
    · have hqeq : q = pre.length := by omega
      subst hqeq
      have hdelta : (prefixDfa maxLen pre accepts).delta.getD pre.length
          (pre.length, pre.length) = (pre.length, pre.length) := by
        simp [prefixDfa, List.getD_eq_getElem?_getD]
      rw [hdelta]
      constructor <;> omega

/-- Rust `from_accepts` 的 Lean 模型满足 `Dfa.WF`。 -/
theorem fromAccepts_wf (maxLen : Nat) (accepts : List Trit → Bool) :
    (fromAccepts maxLen accepts).WF :=
  prefixDfa_wf maxLen (allWords maxLen) accepts

/-- 前缀树单行转移的**精确展开**：`q < pre.length` 时，`delta[q]` 就是
`pre[q]` 的两个子前缀查询；长度到 `maxLen` 后落到 `dead = pre.length`。 -/
theorem prefixDfa_delta_getD (maxLen : Nat) (pre : List (List Trit))
    (accepts : List Trit → Bool) (q : Nat) (hq : q < pre.length) :
    (prefixDfa maxLen pre accepts).delta.getD q (q, q) =
      (let p := pre.getD q []
       if p.length < maxLen then
         (prefixIndex pre (p ++ [.False]), prefixIndex pre (p ++ [.True]))
       else (pre.length, pre.length)) := by
  simp [prefixDfa, List.getElem?_append_left, hq]

/-- 命中前缀时 `idxOf` 严格小于表长；不用带 `Classical.choice` 的
`List.idxOf_lt_length_iff`，改用 choice-free 的 `List.findIdx_lt_length_of_exists`。 -/
theorem idxOf_lt_length_of_mem (a : List Trit) (pre : List (List Trit))
    (h : a ∈ pre) : pre.idxOf a < pre.length := by
  unfold List.idxOf
  apply List.findIdx_lt_length_of_exists
  exact ⟨a, h, by simp⟩

/-- 前缀树的接受表**精确读数**：命中前缀 `w ∈ pre` 时，`accept[prefixIndex pre w]`
就是 `accepts w`；不是只证明长度对。 -/
theorem prefixDfa_accept_getD (maxLen : Nat) (pre : List (List Trit))
    (accepts : List Trit → Bool) (w : List Trit) (hw : w ∈ pre) :
    (prefixDfa maxLen pre accepts).accept.getD (prefixIndex pre w) false =
      accepts w := by
  have hidx : pre.idxOf w < pre.length := idxOf_lt_length_of_mem w pre hw
  rw [prefixIndex_eq_idxOf_of_mem pre w hw]
  simp [prefixDfa, List.getElem?_append_left, hidx,
    List.getElem_idxOf (xs := pre) (x := w) hidx]

/-- `dead` 状态一律不接受，对应 Rust `accept` 末尾的 `false`。 -/
theorem prefixDfa_dead_false (maxLen : Nat) (pre : List (List Trit))
    (accepts : List Trit → Bool) :
    (prefixDfa maxLen pre accepts).accept.getD pre.length false = false := by
  simp [prefixDfa]

/-- `from_accepts maxLen accepts` 在声明域 `allWords maxLen` 上的接受表逐词相等：
`accept[prefixIndex (allWords maxLen) w] = accepts w`。 -/
theorem fromAccepts_accept (maxLen : Nat) (accepts : List Trit → Bool)
    (w : List Trit) (hw : w ∈ allWords maxLen) :
    (fromAccepts maxLen accepts).accept.getD
        (prefixIndex (allWords maxLen) w) false = accepts w :=
  prefixDfa_accept_getD maxLen (allWords maxLen) accepts w hw

/-! ### 3.5.1 `fromAccepts.run` 在声明域上的整串等价

这一小节把上一小节的“接受表逐词读数”推进到**整串 `run`**：对声明域
`allWords maxLen` 中的每个 `w`，`(fromAccepts maxLen accepts).run w = accepts w`。
边界仍是声明域内、二值输入；不覆盖域外输入，也不是 Rust `HashMap` 源码级
refinement。 -/

/-- 声明域中的串长度等于其层级。 -/
theorem mem_wordsOfLen_length (n : Nat) {w : List Trit} (h : w ∈ wordsOfLen n) :
    w.length = n := by
  induction n generalizing w with
  | zero =>
      simp [wordsOfLen] at h
      simpa using h
  | succ n ih =>
      simp [wordsOfLen] at h
      rcases h with ⟨a, ha, hw | hw⟩
      · rw [hw, List.length_append, ih ha]; simp
      · rw [hw, List.length_append, ih ha]; simp

/-- `wordsOfLen` 对前缀封闭：长度 `i` 的前缀仍在第 `i` 层。 -/
theorem take_mem_wordsOfLen (n : Nat) {w : List Trit} (h : w ∈ wordsOfLen n)
    (i : Nat) (hi : i ≤ n) : w.take i ∈ wordsOfLen i := by
  induction n generalizing w i with
  | zero =>
      have hw : w = [] := by simpa [wordsOfLen] using h
      have hi0 : i = 0 := by omega
      subst hw; subst hi0; simp [wordsOfLen]
  | succ n ih =>
      simp [wordsOfLen] at h
      rcases h with ⟨a, ha, hw | hw⟩
      · rw [hw]
        by_cases hin : i ≤ n
        · have hlen : a.length = n := mem_wordsOfLen_length n ha
          have ht : (a ++ [Ternary.False]).take i = a.take i := by
            rw [List.take_append]; simp [hlen, Nat.sub_eq_zero_of_le hin]
          rw [ht]; exact ih ha i hin
        · have hieq : i = n + 1 := by omega
          have hwlen : (a ++ [Ternary.False]).length = n + 1 := by
            rw [List.length_append]; simp [mem_wordsOfLen_length n ha]
          have htake : (a ++ [Ternary.False]).take (n + 1) = a ++ [Ternary.False] :=
            List.take_of_length_le (by rw [hwlen]; omega)
          subst hieq
          have hmem : a ++ [Ternary.False] ∈ wordsOfLen (n + 1) := by
            rw [wordsOfLen]; exact List.mem_flatMap.mpr ⟨a, ha, by simp⟩
          simpa [htake] using hmem
      · rw [hw]
        by_cases hin : i ≤ n
        · have hlen : a.length = n := mem_wordsOfLen_length n ha
          have ht : (a ++ [Ternary.True]).take i = a.take i := by
            rw [List.take_append]; simp [hlen, Nat.sub_eq_zero_of_le hin]
          rw [ht]; exact ih ha i hin
        · have hieq : i = n + 1 := by omega
          have hwlen : (a ++ [Ternary.True]).length = n + 1 := by
            rw [List.length_append]; simp [mem_wordsOfLen_length n ha]
          have htake : (a ++ [Ternary.True]).take (n + 1) = a ++ [Ternary.True] :=
            List.take_of_length_le (by rw [hwlen]; omega)
          subst hieq
          have hmem : a ++ [Ternary.True] ∈ wordsOfLen (n + 1) := by
            rw [wordsOfLen]; exact List.mem_flatMap.mpr ⟨a, ha, by simp⟩
          simpa [htake] using hmem

/-- 声明域中的串只含 `False` / `True`，不含 `Unknown`。 -/
theorem mem_wordsOfLen_binary (n : Nat) {w : List Trit} (h : w ∈ wordsOfLen n) :
    ∀ b ∈ w, b = .False ∨ b = .True := by
  induction n generalizing w with
  | zero => simp [wordsOfLen] at h; subst h; simp
  | succ n ih =>
      simp [wordsOfLen] at h
      rcases h with ⟨a, ha, hw | hw⟩
      · rw [hw]; intro b hb; simp at hb ⊢; rcases hb with hb | hb
        · exact ih ha b hb
        · subst hb; simp
      · rw [hw]; intro b hb; simp at hb ⊢; rcases hb with hb | hb
        · exact ih ha b hb
        · subst hb; simp

/-- 层级成员进入更大的 `allWords`。 -/
theorem mem_allWords_of_mem_wordsOfLen {maxLen n : Nat} {w : List Trit}
    (hn : n ≤ maxLen) (h : w ∈ wordsOfLen n) : w ∈ allWords maxLen := by
  rw [allWords]
  exact List.mem_flatMap.mpr ⟨n, List.mem_range.mpr (by omega), h⟩

/-- `allWords` 中的串只含 `False` / `True`。 -/
theorem mem_allWords_binary {maxLen : Nat} {w : List Trit} (h : w ∈ allWords maxLen) :
    ∀ b ∈ w, b = .False ∨ b = .True := by
  rw [allWords] at h
  rcases List.mem_flatMap.mp h with ⟨n, _hn, hwn⟩
  exact mem_wordsOfLen_binary n hwn

/-- `allWords` 中的串长度不超过 `maxLen`。 -/
theorem mem_allWords_length {maxLen : Nat} {w : List Trit} (h : w ∈ allWords maxLen) :
    w.length ≤ maxLen := by
  rw [allWords] at h
  rcases List.mem_flatMap.mp h with ⟨n, hn, hwn⟩
  have hnlt : n < maxLen + 1 := List.mem_range.mp hn
  have hlen : w.length = n := mem_wordsOfLen_length n hwn
  omega

/-- `allWords` 对前缀封闭。 -/
theorem allWords_prefix_closed {maxLen : Nat} {w : List Trit} (hw : w ∈ allWords maxLen)
    (i : Nat) (hi : i ≤ w.length) : w.take i ∈ allWords maxLen := by
  rw [allWords] at hw
  rcases List.mem_flatMap.mp hw with ⟨n, hn, hwn⟩
  have hnlt : n < maxLen + 1 := List.mem_range.mp hn
  have hlen : w.length = n := mem_wordsOfLen_length n hwn
  have hin : i ≤ n := by omega
  have htake : w.take i ∈ wordsOfLen i := take_mem_wordsOfLen n hwn i hin
  exact mem_allWords_of_mem_wordsOfLen (by omega) htake

/-- 命中前缀的下标取出的就是该前缀本身。 -/
theorem prefixIndex_getD_of_mem (pre : List (List Trit)) (p : List Trit) (hp : p ∈ pre) :
    pre.getD (prefixIndex pre p) [] = p := by
  have hidx : pre.idxOf p < pre.length := idxOf_lt_length_of_mem p pre hp
  rw [prefixIndex_eq_idxOf_of_mem pre p hp, List.getD_eq_getElem?_getD]
  simp [hidx, List.getElem_idxOf (xs := pre) (x := p) hidx]

/-- `fromAccepts` 的单步精确性：在声明域内，走一个二值符号后的状态就是
`p ++ [b]` 的前缀下标。 -/
theorem fromAccepts_step_eq (maxLen : Nat) (accepts : List Trit → Bool)
    (p : List Trit) (b : Trit) (hp : p ∈ allWords maxLen)
    (hchild : p ++ [b] ∈ allWords maxLen) (hb : b = .False ∨ b = .True) :
    (fromAccepts maxLen accepts).step (prefixIndex (allWords maxLen) p) b =
      prefixIndex (allWords maxLen) (p ++ [b]) := by
  let pre := allWords maxLen
  change (prefixDfa maxLen pre accepts).step (prefixIndex pre p) b =
    prefixIndex pre (p ++ [b])
  have hshort : p.length < maxLen := by
    have hlen : (p ++ [b]).length ≤ maxLen := mem_allWords_length hchild
    rw [List.length_append] at hlen
    simp at hlen
    omega
  have hqlt : prefixIndex pre p < pre.length := by
    rw [prefixIndex_eq_idxOf_of_mem pre p hp]
    exact idxOf_lt_length_of_mem p pre hp
  have hget : pre.getD (prefixIndex pre p) [] = p := prefixIndex_getD_of_mem pre p hp
  have hdelta := prefixDfa_delta_getD maxLen pre accepts (prefixIndex pre p) hqlt
  simp only [Dfa.step]
  rw [hdelta, hget]
  rcases hb with rfl | rfl
  · simp [hshort]
  · simp [hshort]

/-- 从任意命中前缀 `p` 出发，读完 `w` 的后缀后状态等于 `p ++ w` 的前缀下标。 -/
theorem fromAccepts_foldl_eq (maxLen : Nat) (accepts : List Trit → Bool)
    (p w : List Trit) (hp : p ∈ allWords maxLen)
    (hpref : ∀ i, i ≤ (p ++ w).length → (p ++ w).take i ∈ allWords maxLen) :
    List.foldl (fun s t => (fromAccepts maxLen accepts).step s t)
        (prefixIndex (allWords maxLen) p) w =
      prefixIndex (allWords maxLen) (p ++ w) := by
  induction w generalizing p with
  | nil => simp
  | cons b bs ih =>
      rw [List.foldl_cons]
      have hfull : p ++ (b :: bs) ∈ allWords maxLen := by
        have h := hpref (p ++ (b :: bs)).length (by simp)
        rwa [List.take_of_length_le (by simp)] at h
      have hb : b = .False ∨ b = .True :=
        mem_allWords_binary hfull b (by simp)
      have hchild : p ++ [b] ∈ allWords maxLen := by
        have htake := allWords_prefix_closed hfull (p.length + 1) (by simp)
        have htake_eq : (p ++ (b :: bs)).take (p.length + 1) = p ++ [b] := by
          rw [List.take_append]
          rw [List.take_of_length_le (by omega)]
          simp
        simpa [htake_eq] using htake
      have hstep := fromAccepts_step_eq maxLen accepts p b hp hchild hb
      rw [hstep]
      have hgoal := ih (p ++ [b]) hchild ?_
      · simpa [List.append_assoc] using hgoal
      · intro i hi
        have hi' : i ≤ (p ++ (b :: bs)).length := by
          simpa [List.append_assoc] using hi
        have htake := hpref i hi'
        simpa [List.append_assoc] using htake

/-- `allWords` 包含空串。 -/
theorem mem_allWords_nil (maxLen : Nat) : [] ∈ allWords maxLen := by
  rw [allWords]
  exact List.mem_flatMap.mpr ⟨0, by simp, by simp [wordsOfLen]⟩

/-- `allWords` 的递推分解：多一层就是在尾部追加该层全部串。 -/
theorem allWords_succ (n : Nat) : allWords (n + 1) = allWords n ++ wordsOfLen (n + 1) := by
  unfold allWords
  rw [show n + 1 + 1 = Nat.succ (n + 1) by omega, List.range_succ]
  simp [List.flatMap_append]

/-- 左表已命中时，`idxOf` 不受右侧追加影响；不用带 `Classical.choice` 的
`List.idxOf_append`。 -/
theorem idxOf_append_of_mem_left (a : List Trit) (l1 l2 : List (List Trit))
    (h : a ∈ l1) : List.idxOf a (l1 ++ l2) = List.idxOf a l1 := by
  induction l1 with
  | nil => simp at h
  | cons x xs ih =>
      rw [List.cons_append, List.idxOf_cons]
      by_cases hx : x = a
      · subst hx
        simp
      · rw [List.idxOf_cons]
        have hx' : (x == a) = false := by simpa using hx
        simp [hx']
        rw [List.mem_cons] at h
        have hmem : a ∈ xs := by
          rcases h with h1 | h2
          · exact absurd h1.symm hx
          · exact h2
        rw [ih hmem]

/-- `allWords` 中空串的下标是 `0`。 -/
theorem idx_nil_allWords (maxLen : Nat) : List.idxOf [] (allWords maxLen) = 0 := by
  induction maxLen with
  | zero => simp [allWords, wordsOfLen]
  | succ n ih =>
      rw [allWords_succ n]
      have hmem : [] ∈ allWords n := mem_allWords_nil n
      rw [idxOf_append_of_mem_left [] (allWords n) (wordsOfLen (n + 1)) hmem]
      exact ih

/-- `prefixIndex (allWords maxLen) [] = 0`：空串是起始状态。 -/
theorem prefixIndex_allWords_nil (maxLen : Nat) : prefixIndex (allWords maxLen) [] = 0 := by
  rw [prefixIndex_eq_idxOf_of_mem (allWords maxLen) [] (mem_allWords_nil maxLen)]
  exact idx_nil_allWords maxLen

/-- **整串 `run` 等价**：在声明域 `allWords maxLen` 上，`fromAccepts` 的
`run` 与传入的 `accepts` 谓词逐串相等。 -/
theorem fromAccepts_run_eq (maxLen : Nat) (accepts : List Trit → Bool)
    (w : List Trit) (hw : w ∈ allWords maxLen) :
    (fromAccepts maxLen accepts).run w = accepts w := by
  have hnil := prefixIndex_allWords_nil maxLen
  have hpref : ∀ i, i ≤ ([] ++ w).length → ([] ++ w).take i ∈ allWords maxLen := by
    intro i hi
    simpa using allWords_prefix_closed hw i hi
  have hfold := fromAccepts_foldl_eq maxLen accepts [] w (mem_allWords_nil maxLen) hpref
  have hstart : (fromAccepts maxLen accepts).start = 0 := rfl
  have hstate : (fromAccepts maxLen accepts).stateOf w =
      List.foldl (fun s t => (fromAccepts maxLen accepts).step s t)
        (prefixIndex (allWords maxLen) []) w := by
    simp [Dfa.stateOf, hstart, hnil]
  rw [Dfa.run, hstate]
  have hfold' : List.foldl (fun s t => (fromAccepts maxLen accepts).step s t)
        (prefixIndex (allWords maxLen) []) w =
      prefixIndex (allWords maxLen) w := by
    simpa using hfold
  rw [hfold']
  exact fromAccepts_accept maxLen accepts w hw

/-- **L-C（声明域程序存在性）**：对任意接受谓词和任意声明域长度，存在一个良构
显式 DFA 程序 `P`，在 `allWords maxLen` 上逐串等于该谓词。`P` 就是 `fromAccepts`
的前缀树自动机；这把 `fromAccepts_run_eq` 从逐点等式抬成论文判据所需的
“存在显式程序”形式。 -/
theorem fromAccepts_program_exists (maxLen : Nat) (accepts : List Trit → Bool) :
    ∃ P : Dfa, P.WF ∧ ∀ w, w ∈ allWords maxLen → P.run w = accepts w :=
  ⟨fromAccepts maxLen accepts, fromAccepts_wf maxLen accepts,
    fun w hw => fromAccepts_run_eq maxLen accepts w hw⟩

/-- 恒接受谓词，用于域外反例。 -/
def acceptsAll : List Trit → Bool := fun _ => true

/-- **域外反例**：`fromAccepts_run_eq` 的声明域限制不是装饰。取
`maxLen = 0`、`w = [True]`，`w` 不在 `allWords 0` 内，`run` 落到 `dead` 返回
`false`，而 `acceptsAll` 返回 `true`。因此不能把声明域等价外推成任意输入。 -/
theorem fromAccepts_run_outside_counterexample :
    ∃ (accepts : List Trit → Bool) (w : List Trit),
      w ∉ allWords 0 ∧ (fromAccepts 0 accepts).run w ≠ accepts w := by
  refine ⟨acceptsAll, [.True], ?_, ?_⟩
  · simp [allWords, wordsOfLen]
  · decide

/-- mod3 参考语言。 -/
def mod3Lang (w : List Trit) : Bool := countPos w % 3 == 0

/-- benchmark `compile(mod3, 3)`。 -/
def mod3Net3 : Net := compile mod3Dfa 3

/-- 编译网络的层形状：`14×9, 20×14, 14×20, …`。 -/
theorem mod3Net3_shape :
    mod3Net3.layers.map (fun l => (l.rows, l.cols)) =
      [(14, 9), (20, 14), (14, 20), (20, 14), (14, 20), (20, 14), (14, 20), (1, 14)] := by
  decide

/-- 显式 mod3 DFA 与参考语言在声明域上一致。 -/
theorem mod3Dfa_eq_lang :
    ∀ w ∈ allWords 3, mod3Dfa.run w = mod3Lang w := by
  decide

set_option maxRecDepth 100000 in
/-- **L-C 锚点（对 DFA 程序）**：编译网络在 15 个串上 = `mod3Dfa` 的判决。 -/
theorem mod3Net3_eq_dfa :
    ∀ w ∈ allWords 3,
      netOutputBit mod3Net3 (encode3 w 3) = [if mod3Dfa.run w then 1 else 0] := by
  decide

set_option maxRecDepth 100000 in
/-- **L-C 锚点（对参考语言）**：mod3 编译网络 = 1 的个数模 3 为 0。 -/
theorem mod3Net3_eq_lang :
    ∀ w ∈ allWords 3,
      netOutputBit mod3Net3 (encode3 w 3) = [if mod3Lang w then 1 else 0] := by
  intro w hw
  rw [mod3Net3_eq_dfa w hw, mod3Dfa_eq_lang w hw]

/-! ## 4. L-D：编译网络的中间状态轨迹 -/

/-- 逐层实际输出（不是前激活），供读中间状态。 -/
def outputsAt : List Layer → List Trit → List (List Trit)
  | [], _ => []
  | l :: ls, x => l.act x :: outputsAt ls (l.act x)

/-- 2 状态 one-hot 读出。 -/
def parityStateBits (s : Nat) : List Trit :=
  [if s = 0 then .True else .False, if s = 1 then .True else .False]

/-- 3 状态 one-hot 读出。 -/
def mod3StateBits (s : Nat) : List Trit :=
  [if s = 0 then .True else .False,
   if s = 1 then .True else .False,
   if s = 2 then .True else .False]

set_option maxRecDepth 100000 in
/-- **L-D 状态轨迹**：parity 每步 OR 层前 2 个状态位 = DFA 走完该步后的 one-hot。 -/
theorem parityNet3_state_trace :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      ((outputsAt parityNet3.layers (encode3 w 3)).getD (2 + 2 * step) []).take 2 =
        parityStateBits (parityDfa.stateOf (w.take (step + 1))) := by
  decide

set_option maxRecDepth 100000 in
/-- **L-D 状态轨迹**：mod3 每步 OR 层前 3 个状态位 = DFA 走完该步后的 one-hot。 -/
theorem mod3Net3_state_trace :
    ∀ w ∈ allWords 3, ∀ step ∈ List.range 3,
      ((outputsAt mod3Net3.layers (encode3 w 3)).getD (2 + 2 * step) []).take 3 =
        mod3StateBits (mod3Dfa.stateOf (w.take (step + 1))) := by
  decide

/-- 中间层输出按整数编码。 -/
def outputBits (xs : List Trit) : List Int :=
  xs.map fun t => if t = .True then 1 else 0

/-- 只在第 `target` 层之后施加一次 `edit` 的前向（用于承重见证）。 -/
def forwardWithEdit : List Layer → List Trit → Option Nat → (List Trit → List Trit) → List Trit
  | [], x, _, _ => x
  | l :: ls, x, none, edit => forwardWithEdit ls (l.act x) none edit
  | l :: ls, x, some 0, edit => forwardWithEdit ls (edit (l.act x)) none edit
  | l :: ls, x, some (n + 1), edit => forwardWithEdit ls (l.act x) (some n) edit

set_option maxRecDepth 100000 in
/-- 未干预的 `111`：parity 拒绝（奇数个 1）。 -/
theorem parityNet3_111_reject :
    outputBits (Net.forward parityNet3 (encode3 [.True, .True, .True] 3)) = [0] := by
  decide

set_option maxRecDepth 100000 in
/-- **承重见证**：`111` 在最后一步 OR 层（层 6）的状态位被改成「偶」，输出翻成接受。 -/
theorem parityNet3_intervention_flips :
    outputBits
        (forwardWithEdit parityNet3.layers (encode3 [.True, .True, .True] 3) (some 6)
          (fun y => parityStateBits 0 ++ y.drop 2)) = [1] := by
  decide

set_option maxRecDepth 100000 in
/-- **承重见证**：`111` 在 mod3 中接受；把最后一步状态改成「1」后拒绝。 -/
theorem mod3Net3_intervention_flips :
    outputBits
        (forwardWithEdit mod3Net3.layers (encode3 [.True, .True, .True] 3) (some 6)
          (fun y => mod3StateBits 1 ++ y.drop 3)) = [0] := by
  decide

end Logic
end WSP
end TritFormal

-- @proof-triple positive: prefixIndex_eq_length_of_not_mem
-- @proof-triple negative: fromAccepts_run_outside_counterexample
-- @proof-triple hardened: parityDfa_wf
