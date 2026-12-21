/-
trit-formal / WSPVerify.lean

**权重空间编程的"验证"到底是什么** —— 这一层才回答这个问题。

`crates/trit-wspace` 的全部主张都压在一句话上（README「为什么三值适合权重空间编程」）：

> 行为验证：有界域可**穷举**，给出完全等价。

可执行的那一半是 `Oracle::exact`：把域里的输入逐个跑一遍，逐样本比较三值输出。
但"跑过一遍都相等"本身只是一个 Bool。本文件证的是它**等价于一条全称命题**：

  `exact f g domain = true  ↔  ∀ x ∈ domain, f x = g x`

再把域本身证成**全的**（`allInputs n` 恰含所有宽度为 n 的三值输入），于是得到

  `exact f g (allInputs n) = true  →  ∀ x, x.length = n → f x = g x`

——不是抽样、不是"没跑到反例"，而是覆盖宽度 n 上每一个输入的全称结论。
这正是 `certify` / `repair` / `merge` 里所有"验证过了"的读数的语义底座。

同时给一条**负结果**（本仓规矩：负结果与正结果同样是结论）：
有界域上的完全等价**推不出**全域等价。构造两台只差一个"超出域宽"的权重的网络，
它们在所有宽度 2 的输入上逐点相同，在宽度 3 上分开——`decide` 机器判定。
"有界域可穷举"的边界就在这条定理里，不能读成"证明了任意输入都安全"。

零依赖：只用 Lean 核心库。
-/

import TritFormal.WSP
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP

/-! ## 输入域：所有宽度为 `n` 的三值向量 -/

/-- 把一个前缀扩成三个输入（最后一个变量取 `-1 / 0 / +1`）。 -/
def extend (pre : List Trit) : List (List Trit) :=
  [.False :: pre, .Unknown :: pre, .True :: pre]

/-- 宽度 `n` 的**全域**输入，字典序（最后一个变量变化最快），与 `Oracle` 的紧凑表同序。 -/
def allInputs : Nat → List (List Trit)
  | 0 => [[]]
  | n + 1 => (allInputs n).flatMap extend

/-- `extend` 的成员分解：扩出来的元素就是三种取值的头部。 -/
theorem mem_extend {pre x : List Trit} :
    x ∈ extend pre ↔ x = .False :: pre ∨ x = .Unknown :: pre ∨ x = .True :: pre := by
  simp [extend]

/-- **域是全的**：`x` 在 `allInputs n` 里当且仅当它的长度是 `n`。
没有漏掉任何输入，也没有重复一个——这是"穷举"二字的全部内容。 -/
theorem mem_allInputs : ∀ {n : Nat} {x : List Trit}, x ∈ allInputs n ↔ x.length = n
  | 0, x => by
      constructor
      · intro h
        simp only [allInputs, List.mem_singleton] at h
        subst h
        rfl
      · intro h
        simp only [allInputs, List.mem_singleton]
        cases x with
        | nil => rfl
        | cons _ _ =>
            simp only [List.length_cons] at h
            omega
  | n + 1, x => by
      constructor
      · intro h
        simp only [allInputs, List.mem_flatMap, mem_extend] at h
        obtain ⟨pre, hpre, hx⟩ := h
        rcases hx with rfl | rfl | rfl <;>
          simp only [List.length_cons, mem_allInputs.mp hpre]
      · intro h
        cases x with
        | nil =>
            simp only [List.length_nil] at h
            omega
        | cons a t =>
            have ht : t.length = n := by
              simp only [List.length_cons] at h
              omega
            have hmem : a :: t ∈ extend t := by
              rw [mem_extend]
              cases a
              · exact Or.inl rfl
              · exact Or.inr (Or.inl rfl)
              · exact Or.inr (Or.inr rfl)
            exact List.mem_flatMap.mpr ⟨t, mem_allInputs.mpr ht, hmem⟩

/-- 域里每个元素的长度都是 `n`（`mem_allInputs` 的正向，单独留一条便于改写）。 -/
theorem allInputs_length {n : Nat} {x : List Trit} (h : x ∈ allInputs n) : x.length = n :=
  mem_allInputs.mp h

/-- 每扩一层，长度乘三：`extend` 是三个分支的完全展开，一个都不漏。 -/
theorem length_flatMap_extend (l : List (List Trit)) :
    (l.flatMap extend).length = 3 * l.length := by
  induction l with
  | nil => rfl
  | cons a t ih =>
      simp only [List.flatMap_cons, List.length_append, extend, List.length_cons,
        List.length_nil, ih]
      omega

/-- **域的大小恰好是 `3^n`**：`certify` 的穷举代价就是这个数，
不是"抽几个点"。宽度 n 上的完全等价，代价是 3^n 次前向。 -/
theorem allInputs_length_eq (n : Nat) : (allInputs n).length = 3 ^ n := by
  induction n with
  | zero => rfl
  | succ k ih =>
      simp only [allInputs, length_flatMap_extend, ih, Nat.pow_succ]
      omega

/-! ## 穷举判定 = 域上的全称命题 -/

/-- `Oracle::exact` 的模型：在域上逐个输入比较两台网络的输出。
返回 `Bool`，不返回"差不多对"。 -/
def exact (f g : List Trit → List Trit) (domain : List (List Trit)) : Bool :=
  domain.all (fun x => f x == g x)

/-- **判定即证明**：穷举判定为真，当且仅当域上逐点相等。

左边是可执行的一次跑批，右边是一条 `∀` 命题；两边由内核连起来，
所以"跑过一遍没发现问题"与"域上不存在反例"在这里是同一件事。 -/
theorem exact_iff (f g : List Trit → List Trit) (domain : List (List Trit)) :
    exact f g domain = true ↔ ∀ x ∈ domain, f x = g x := by
  unfold exact
  rw [List.all_eq_true]
  exact ⟨fun h x hx => beq_iff_eq.mp (h x hx), fun h x hx => beq_iff_eq.mpr (h x hx)⟩

/-- `Oracle::exact(&net)` 的模型：带期望输出的验证集，逐样本比较。
与 [`exact`] 是同一形状的两种入口（两网比 / 网比标签）。 -/
def exactOn (f : List Trit → List Trit) (pairs : List (List Trit × List Trit)) : Bool :=
  pairs.all (fun p => f p.1 == p.2)

/-- 带标签的穷举判定同样是全称命题：每个样本的期望输出都被命中。 -/
theorem exactOn_iff (f : List Trit → List Trit) (pairs : List (List Trit × List Trit)) :
    exactOn f pairs = true ↔ ∀ p ∈ pairs, f p.1 = p.2 := by
  unfold exactOn
  rw [List.all_eq_true]
  exact ⟨fun h p hp => beq_iff_eq.mp (h p hp), fun h p hp => beq_iff_eq.mpr (h p hp)⟩

/-- **有界穷举的完全等价**：在 `allInputs n` 上判真，等于对**所有**宽度 `n` 的输入成立。

这是 `certify` 的 `certified=true`、`verify` 的 `exact` 读数能当结论用的唯一理由。 -/
theorem exact_allInputs {f g : List Trit → List Trit} {n : Nat}
    (h : exact f g (allInputs n) = true) :
    ∀ x : List Trit, x.length = n → f x = g x := by
  intro x hx
  exact (exact_iff f g (allInputs n)).mp h x (mem_allInputs.mpr hx)

/-! ## 负结果：有界域等价推不出全域等价

两台只差一个**超出域宽**的权重的单层网络：`cols = 3`，宽度 2 的输入被 `zip` 截断，
第三列根本参与不进去；宽度 3 的输入一进来就分开。
"小编辑 + 保持集通过"不等于"行为没被改坏"——`WSP-CERTIFY.md` 的实测读数
（改 1 个 trit 也能让 2/64 样本翻转）在这里有了一条对应的机器判定。 -/

/-- 单层网络 A：`w = [-1, +1, -1]`、`b = 0`。 -/
def gateA : Net where
  layers := [{ rows := 1, cols := 3, w := [[.False, .True, .False]],
               b := [.Unknown], s := [1] }]

/-- 单层网络 B：只把第 3 列从 `-1` 换成 `+1`。 -/
def gateB : Net where
  layers := [{ rows := 1, cols := 3, w := [[.False, .True, .True]],
               b := [.Unknown], s := [1] }]

/-- 宽度 2 上 A、B **完全等价**（9 个输入，内核穷举）。 -/
theorem gate_agree_width2 : exact (Net.forward gateA) (Net.forward gateB) (allInputs 2) = true := by
  decide

/-- 宽度 3 上 A、B 在 `(-1,-1,+1)` 处**分开**。 -/
theorem gate_differ_width3 :
    Net.forward gateA [.False, .False, .True] ≠ Net.forward gateB [.False, .False, .True] := by
  decide

/-- **有界 ≠ 全域**：存在两台网络，在所有宽度 2 的输入上逐位相同，
但在宽度 3 上不等价。`exact` 的结论只在给定域内成立，域外一个字节都不保证。 -/
theorem bounded_not_global :
    (∀ x : List Trit, x.length = 2 →
        Net.forward gateA x = Net.forward gateB x) ∧
      ¬ (∀ x : List Trit, x.length = 3 →
        Net.forward gateA x = Net.forward gateB x) := by
  constructor
  · exact exact_allInputs gate_agree_width2
  · intro h
    exact gate_differ_width3 (h [.False, .False, .True] rfl)

end WSP
end TritFormal

-- @proof-triple positive: allInputs_length_eq
-- @proof-triple negative: bounded_not_global
-- @proof-triple hardened: mem_allInputs
