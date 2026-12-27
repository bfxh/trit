/-
trit-formal / WSPPatchTx.lean

`crates/trit-wspace/src/edit.rs` + `src/program.rs` 的事务语义：补丁是**事务**，
失败零改动；`Journal` 记录每一条的前值，复现即精确撤销。

实体模型（与 Rust 一一对应）：

- `State` = 平铺的三值列表（层/行/列压成一维坐标；Rust 的 `Net` 按 `(layer,row,col)`
  索引，本文件只保留"坐标 → 三值"这一层语义）；
- `Patch` = `Nat × Trit` 的列表（一条 = 一次 `SetTrit`-型逐点编辑）；
- `valid` = `Patch::validate`（任何一条越界就整份拒绝，一条都不应用）；
- `applyAux` = `Patch::apply`（返回新状态 + `Journal`）；
- `undo` / `undoAux` = `Journal::undo`（**逆序**回放，不是重算）；
- `run` = `Program::run`（前置 → 应用 → 后置；后置不成立就回滚）。

证的四条：

- `undo_applyAux` ★：**日志精确回滚**——`undo (apply s p) = s`，对任意补丁成立
  （包括越界补丁：越界位置的 `set` 是 no-op，日志记录无意义值也只写 no-op）；
- `run_invalid`：校验不过时 `applied = false`、`final = s`（**不会留下半改状态**）；
- `run_rolled_back_final` ★：后置不成立而回滚时 `final = s`（`program.rs` 里
  `journal.undo(net)` 那条的实际含义）；
- `run_applied_final` / `run_after_ok`：成功时 `final` 就是补丁应用后的状态，
  且后置条件真的成立。

外加最小性的必要面与冗余面：

- `patch_must_touch_diff`：任何把 `a` 变成 `b` 的逐点补丁，**必须**在每个差异坐标上
  有编辑（否则该坐标仍等于 `a` 的值）——`Patch::diff` 不可能再省；
- `exists_dedup_patch` ★：任何补丁都能换成一份**坐标互异、长度不增、效果相同**的补丁
  ——`repair.rs` 里 `patch.same_coord(candidate)` 那条跳过规则因此不损失最短解。

未证（如实登记在 lean/README §8）：`repair` 的全域最小（`WSPRepair`）、无损
`state_key`（`WSPNetStateKey`）与精确键逐层去重保持首次命中深度（`WSPRepairDedup`）
已形式化；大网络束搜索不承诺最小性，行级编辑（`SwapRows` / `NegateRow` / tile）
没有进 `WSPRepair` 模型，只建模逐点编辑。

零依赖：只用 Lean 核心库。
-/

import Init.Data.List.Pairwise
import TritFormal.WSP
import Init.RCases
import Init.Data.Nat.Lemmas
import Init.NotationExtra

namespace TritFormal
namespace WSP
namespace Tx

/-! ## 1. 状态与原子编辑 -/

/-- 权重状态：按坐标平铺的三值序列。 -/
abbrev State := List Trit

/-- 一条原子编辑：把第 `i` 个坐标改成 `t`。 -/
abbrev Edit := Nat × Trit

/-- 一组按顺序应用的编辑。 -/
abbrev Patch := List Edit

/-- 补丁碰到的坐标序列（可重复）。 -/
def coords (p : Patch) : List Nat := p.map (fun e => e.1)

/-- 第 `i` 个坐标的值（结构递归；避免 core `getElem?` 引理带入 `Classical.choice`）。 -/
def get : State → Nat → Option Trit
  | [], _ => none
  | x :: _, 0 => some x
  | _ :: xs, n + 1 => get xs n

/-- 第 `i` 个坐标的值，越界给默认值（与 `List.getD` 语义一致但 choice-free）。 -/
def getD (s : State) (i : Nat) (d : Trit) : Trit :=
  match get s i with
  | some x => x
  | none => d

/-- 改写第 `i` 个坐标；越界时是 no-op（与 `List.set` 一致）。 -/
def set (s : State) (i : Nat) (t : Trit) : State := s.set i t

/-- 整体校验：任何一条越界就整份拒绝（`Patch::validate`）。 -/
def valid (s : State) (p : Patch) : Bool := p.all (fun e => decide (e.1 < s.length))

/-- 不同坐标的改写互不影响（choice-free 版 `List.getElem?_set_ne`）。 -/
theorem get_set_ne (s : State) (i j : Nat) (t : Trit) (h : j ≠ i) :
    get (set s i t) j = get s j := by
  induction s generalizing i j with
  | nil => rfl
  | cons a as ih =>
      cases i with
      | zero =>
          cases j with
          | zero => exact absurd rfl h
          | succ m => rfl
      | succ n =>
          cases j with
          | zero => rfl
          | succ m =>
              exact ih n m (by intro hh; exact h (by rw [hh]))

/-- 改写落在目标坐标上时读到新值（越界前提显式给出）。 -/
theorem get_set_self (s : State) (i : Nat) (t : Trit) (h : i < s.length) :
    get (set s i t) i = some t := by
  induction s generalizing i with
  | nil => simp at h
  | cons a as ih =>
      cases i with
      | zero => rfl
      | succ n =>
          have hn : n < as.length := by simpa using h
          exact ih n hn

/-- 把原值写回原位即复原。 -/
theorem set_getD_self (s : State) (i : Nat) (d : Trit) : set s i (getD s i d) = s := by
  induction s generalizing i with
  | nil => rfl
  | cons a as ih =>
      cases i with
      | zero => rfl
      | succ n => exact congrArg (a :: ·) (ih n)

/-! ## 2. 应用与撤销 -/

/-- 顺序应用，同时记录每一条的前值（`Patch::apply`）。 -/
def applyAux : State → Patch → State × Patch
  | s, [] => (s, [])
  | s, e :: rest =>
      let r := applyAux (set s e.1 e.2) rest
      (r.1, (e.1, getD s e.1 .Unknown) :: r.2)

/-- 逆序回放日志（`Journal::undo`）。 -/
def undoAux : State → Patch → State
  | s, [] => s
  | s, e :: rest => undoAux (set s e.1 e.2) rest

/-- 撤销：先反转日志，再逐条写回前值。 -/
def undo (s : State) (j : Patch) : State := undoAux s j.reverse

theorem undoAux_append (s : State) (j k : Patch) :
    undoAux s (j ++ k) = undoAux (undoAux s j) k := by
  induction j generalizing s with
  | nil => simp [undoAux]
  | cons e j ih => simp [undoAux, ih]

/-- **日志精确回滚**：应用后按日志撤销，原状态逐坐标还原。 -/
theorem undo_applyAux (s : State) (p : Patch) :
    undo (applyAux s p).1 (applyAux s p).2 = s := by
  induction p generalizing s with
  | nil => rfl
  | cons e rest ih =>
      have h1 : undoAux (applyAux (set s e.1 e.2) rest).1
          (applyAux (set s e.1 e.2) rest).2.reverse = set s e.1 e.2 := by
        simpa [undo] using ih (set s e.1 e.2)
      simp only [applyAux, undo, List.reverse_cons]
      rw [undoAux_append, h1]
      simp only [undoAux]
      simp only [set]
      rw [List.set_set]
      exact set_getD_self s e.1 .Unknown

/-! ## 3. 事务执行 -/

/-- 一次执行的记录（`program.rs::Report` 的语义部分）。 -/
structure Report where
  /-- 补丁是否被应用过（校验不过时为 `false`）。 -/
  applied : Bool
  /-- 后置不成立而回滚。 -/
  rolledBack : Bool
  /-- 应用后的状态是否满足后置条件。 -/
  afterOk : Bool
  /-- 最终状态。 -/
  final : State

/-- 校验不过：一条都不应用。 -/
def rejected (s : State) : Report := ⟨false, false, false, s⟩

/-- 校验通过且后置成立。 -/
def accepted (s : State) (p : Patch) : Report := ⟨true, false, true, (applyAux s p).1⟩

/-- 校验通过但后置不成立：按日志回滚。 -/
def rolled (s : State) (p : Patch) : Report :=
  ⟨true, true, false, undo (applyAux s p).1 (applyAux s p).2⟩

/-- 执行：校验 → 应用 → 后置检查（不成立就按日志回滚）。 -/
def run (s : State) (p : Patch) (post : State → Bool) : Report :=
  if valid s p then
    if post (applyAux s p).1 then accepted s p else rolled s p
  else rejected s

theorem run_rejected (s : State) (p : Patch) (post : State → Bool)
    (h : valid s p = false) :
    run s p post = rejected s := by
  simp only [run, h, Bool.false_eq_true, ite_false]

theorem run_accepted (s : State) (p : Patch) (post : State → Bool)
    (hv : valid s p = true) (hq : post (applyAux s p).1 = true) :
    run s p post = accepted s p := by
  simp only [run, hv, hq, ite_true]

theorem run_rolled (s : State) (p : Patch) (post : State → Bool)
    (hv : valid s p = true) (hq : post (applyAux s p).1 = false) :
    run s p post = rolled s p := by
  simp only [run, hv, hq, ite_true, Bool.false_eq_true, ite_false]

/-- **校验不过 ⇒ 一条都不应用**：`applied = false`，状态原样。 -/
theorem run_invalid (s : State) (p : Patch) (post : State → Bool)
    (h : valid s p = false) :
    (run s p post).applied = false ∧ (run s p post).rolledBack = false ∧
      (run s p post).final = s := by
  rw [run_rejected s p post h]
  exact ⟨rfl, rfl, rfl⟩

/-- **回滚 ⇒ 零改动**：后置不成立时最终状态逐坐标等于执行前。 -/
theorem run_rolled_back_final (s : State) (p : Patch) (post : State → Bool)
    (h : (run s p post).rolledBack = true) :
    (run s p post).final = s := by
  cases hv : valid s p with
  | false =>
      rw [run_rejected s p post hv] at h
      simp [rejected] at h
  | true =>
      cases hq : post (applyAux s p).1 with
      | false =>
          rw [run_rolled s p post hv hq]
          exact undo_applyAux s p
      | true =>
          rw [run_accepted s p post hv hq] at h
          simp [accepted] at h

/-- 成功（应用且未回滚）⇒ 最终状态就是补丁应用后的状态。 -/
theorem run_applied_final (s : State) (p : Patch) (post : State → Bool)
    (ha : (run s p post).applied = true) (hr : (run s p post).rolledBack = false) :
    (run s p post).final = (applyAux s p).1 := by
  cases hv : valid s p with
  | false =>
      rw [run_rejected s p post hv] at ha
      simp [rejected] at ha
  | true =>
      cases hq : post (applyAux s p).1 with
      | false =>
          rw [run_rolled s p post hv hq] at hr
          simp [rolled] at hr
      | true =>
          rw [run_accepted s p post hv hq]
          rfl
/-- 成功 ⇒ 后置条件真的成立（不是"没检查"）。 -/
theorem run_after_ok (s : State) (p : Patch) (post : State → Bool)
    (ha : (run s p post).applied = true) (hr : (run s p post).rolledBack = false) :
    post (run s p post).final = true := by
  cases hv : valid s p with
  | false =>
      rw [run_rejected s p post hv] at ha
      simp [rejected] at ha
  | true =>
      cases hq : post (applyAux s p).1 with
      | false =>
          rw [run_rolled s p post hv hq] at hr
          simp [rolled] at hr
      | true =>
          rw [run_accepted s p post hv hq]
          simpa [accepted] using hq

/-- 最终状态只可能是两种：原样，或补丁应用后的状态。 -/
theorem run_final_cases (s : State) (p : Patch) (post : State → Bool) :
    (run s p post).final = s ∨ (run s p post).final = (applyAux s p).1 := by
  cases hv : valid s p with
  | false =>
      rw [run_rejected s p post hv]
      exact Or.inl rfl
  | true =>
      cases hq : post (applyAux s p).1 with
      | false =>
          rw [run_rolled s p post hv hq]
          exact Or.inl (undo_applyAux s p)
      | true =>
          rw [run_accepted s p post hv hq]
          exact Or.inr rfl

/-! ## 4. 最小性的必要面 -/

/-- 补丁没碰的坐标，应用后仍是原值。 -/
theorem applyAux_get?_not_mem (s : State) (p : Patch) (i : Nat)
    (h : i ∉ coords p) :
    get (applyAux s p).1 i = get s i := by
  induction p generalizing s with
  | nil => rfl
  | cons e rest ih =>
      have he : e.1 ≠ i := by
        intro hh
        apply h
        rw [show coords (e :: rest) = e.1 :: coords rest from rfl, hh]
        exact List.mem_cons_self
      have hr : i ∉ coords rest := by
        intro hh
        exact h (List.mem_cons_of_mem _ hh)
      simp only [applyAux]
      rw [ih (set s e.1 e.2) hr]
      exact get_set_ne s e.1 i e.2 (by intro hhi; exact he hhi.symm)

/-- 逐条归纳的核心：被改动过的坐标一定出现在补丁里。 -/
theorem patch_must_touch_diff_aux : ∀ (p : Patch) (a b : State) (i : Nat),
    (applyAux a p).1 = b → get a i ≠ get b i →
      i ∈ coords p
  | [], a, b, i, h, hi => by
      have ha : a = b := by simpa [applyAux] using h
      rw [ha] at hi
      exact absurd rfl hi
  | e :: rest, a, b, i, h, hi => by
      by_cases he : e.1 = i
      · exact List.mem_map.mpr ⟨e, List.mem_cons_self, he⟩
      · have hstep : get (set a e.1 e.2) i = get a i :=
          get_set_ne a e.1 i e.2 (by intro hhi; exact he hhi.symm)
        have hrec : (applyAux (set a e.1 e.2) rest).1 = b := by
          simpa [applyAux] using h
        exact List.mem_cons_of_mem _
          (patch_must_touch_diff_aux rest (set a e.1 e.2) b i hrec (by rw [hstep]; exact hi))

/-- **最小性的必要面**：任何把 `a` 变成 `b` 的逐点补丁，都必须在每个差异坐标上有编辑。

`Patch::diff` 的编辑集因此不可能再省：省掉哪个差异坐标上的编辑，那个坐标就回不到 `b`。 -/
theorem patch_must_touch_diff (a b : State) (p : Patch)
    (h : (applyAux a p).1 = b) {i : Nat} (hi : get a i ≠ get b i) :
    i ∈ coords p :=
  patch_must_touch_diff_aux p a b i h hi

/-! ## 5. 拼接、交换与冗余 -/

/-- 两段补丁顺序施加 = 一次性施加（`Patch::apply` 的分段读法）。 -/
theorem applyAux_append (s : State) (p q : Patch) :
    (applyAux s (p ++ q)).1 = (applyAux (applyAux s p).1 q).1 := by
  induction p generalizing s with
  | nil => simp [applyAux]
  | cons e rest ih =>
      simp only [List.cons_append, applyAux]
      exact ih (set s e.1 e.2)

/-- 两个**不同**坐标的 `List.set` 可交换（同坐标不可，后者覆盖前者）。 -/
theorem list_set_set_comm (s : State) (i j : Nat) (x y : Trit) (h : i ≠ j) :
    (s.set i x).set j y = (s.set j y).set i x := by
  induction s generalizing i j with
  | nil => simp [List.set]
  | cons a t ih =>
      cases i with
      | zero =>
          cases j with
          | zero => exact absurd rfl h
          | succ n => simp only [List.set_cons_zero, List.set_cons_succ]
      | succ m =>
          cases j with
          | zero => simp only [List.set_cons_zero, List.set_cons_succ]
          | succ n =>
              have hmn : m ≠ n := by intro hh; exact h (by rw [hh])
              simp only [List.set_cons_succ, ih m n hmn]

/-- 同上，`State.set` 版本。 -/
theorem set_set_comm (s : State) (i j : Nat) (x y : Trit) (h : i ≠ j) :
    set (set s i x) j y = set (set s j y) i x := by
  simpa [set] using list_set_set_comm s i j x y h

/-- **前置改写可被后续编辑抹掉**：若补丁里含有坐标 `i` 的编辑，那么执行前先把 `i`
改成什么，对最终状态毫无影响（后面的那条编辑会覆盖它）。

`repair.rs` 里 `patch.same_coord(candidate)` 那条跳过规则就靠它：同一坐标编辑两次，
前一次是死的。 -/
theorem applyAux_set_irrel (s : State) (i : Nat) (x : Trit) (q : Patch)
    (h : i ∈ coords q) :
    (applyAux (set s i x) q).1 = (applyAux s q).1 := by
  induction q generalizing s with
  | nil => simp [coords] at h
  | cons e rest ih =>
      by_cases he : e.1 = i
      · simp only [applyAux]
        rw [he]
        simp only [set, List.set_set]
      · have hrest : i ∈ coords rest := by
          simp only [coords, List.map_cons, List.mem_cons] at h
          exact h.resolve_left (fun hh => he hh.symm)
        have hcomm : set (set s i x) e.1 e.2 = set (set s e.1 e.2) i x :=
          set_set_comm s i e.1 x e.2 (fun hh => he hh.symm)
        simp only [applyAux]
        rw [hcomm]
        exact ih (set s e.1 e.2) hrest

/-- 坐标是否在列表里（Bool 版，避免命题成员的可判定实例引入 `Classical.choice`）。 -/
def memCoord (i : Nat) : List Nat → Bool
  | [] => false
  | x :: xs => if x = i then true else memCoord i xs

theorem memCoord_iff (i : Nat) (l : List Nat) : memCoord i l = true ↔ i ∈ l := by
  induction l with
  | nil => simp [memCoord]
  | cons x xs ih =>
      by_cases h : x = i
      · subst h
        simp [memCoord]
      · simp [memCoord, h, ih, List.mem_cons, Ne.symm h]

/-- 去掉"同一坐标的早期编辑"（保留最后一次）：语义等价的最短化。 -/
def dedup : Patch → Patch
  | [] => []
  | e :: rest =>
      let d := dedup rest
      if memCoord e.1 (coords d) then d else e :: d

theorem dedup_cons (e : Edit) (rest : Patch) :
    dedup (e :: rest) =
      (if memCoord e.1 (coords (dedup rest)) then dedup rest else e :: dedup rest) := rfl

/-- 条件成立时的展开式（避免用已废弃的 `if_pos`）。 -/
theorem dedup_cons_of_mem (e : Edit) (rest : Patch)
    (h : e.1 ∈ coords (dedup rest)) : dedup (e :: rest) = dedup rest := by
  rw [dedup_cons]
  have hm : memCoord e.1 (coords (dedup rest)) = true :=
    (memCoord_iff e.1 (coords (dedup rest))).mpr h
  simp only [hm, ↓reduceIte]

/-- 条件不成立时的展开式。 -/
theorem dedup_cons_of_not_mem (e : Edit) (rest : Patch)
    (h : e.1 ∉ coords (dedup rest)) : dedup (e :: rest) = e :: dedup rest := by
  rw [dedup_cons]
  have hm : memCoord e.1 (coords (dedup rest)) = false := by
    cases hb : memCoord e.1 (coords (dedup rest)) with
    | false => rfl
    | true => exact absurd ((memCoord_iff e.1 (coords (dedup rest))).mp hb) h
  simp only [hm, Bool.false_eq_true, ↓reduceIte]

theorem mem_of_memCoord_true {i : Nat} {l : List Nat} (h : memCoord i l = true) :
    i ∈ l := (memCoord_iff i l).mp h

theorem not_mem_of_memCoord_false {i : Nat} {l : List Nat} (h : memCoord i l = false) :
    i ∉ l := by
  intro hm
  have ht : memCoord i l = true := (memCoord_iff i l).mpr hm
  rw [h] at ht
  exact Bool.false_ne_true ht

/-- 去重不改坐标集合（丢掉的都是"后面还会再改一次"的坐标）。 -/
theorem dedup_coords_iff (p : Patch) (i : Nat) :
    i ∈ coords (dedup p) ↔ i ∈ coords p := by
  induction p generalizing i with
  | nil => simp [dedup, coords]
  | cons e rest ih =>
      cases hb : memCoord e.1 (coords (dedup rest)) with
      | true =>
          have hmem := mem_of_memCoord_true hb
          rw [dedup_cons_of_mem e rest hmem]
          rw [show coords (e :: rest) = e.1 :: coords rest from rfl, List.mem_cons]
          constructor
          · exact fun h => Or.inr ((ih i).mp h)
          · intro h
            rcases h with h1 | h2
            · rw [h1]; exact hmem
            · exact (ih i).mpr h2
      | false =>
          have hmem := not_mem_of_memCoord_false hb
          rw [dedup_cons_of_not_mem e rest hmem]
          rw [show coords (e :: dedup rest) = e.1 :: coords (dedup rest) from rfl,
              show coords (e :: rest) = e.1 :: coords rest from rfl,
              List.mem_cons, List.mem_cons]
          constructor
          · intro h
            rcases h with h1 | h2
            · exact Or.inl h1
            · exact Or.inr ((ih i).mp h2)
          · intro h
            rcases h with h1 | h2
            · exact Or.inl h1
            · exact Or.inr ((ih i).mpr h2)

/-- 去重后坐标互不重复。 -/
theorem dedup_coords_nodup (p : Patch) : (coords (dedup p)).Nodup := by
  induction p with
  | nil => simp [dedup, coords]
  | cons e rest ih =>
      cases hb : memCoord e.1 (coords (dedup rest)) with
      | true =>
          have hmem := mem_of_memCoord_true hb
          rw [dedup_cons_of_mem e rest hmem]; exact ih
      | false =>
          have hmem := not_mem_of_memCoord_false hb
          rw [dedup_cons_of_not_mem e rest hmem]
          exact List.nodup_cons.mpr ⟨hmem, ih⟩

/-- 去重只会变短。 -/
theorem dedup_length_le (p : Patch) : (dedup p).length ≤ p.length := by
  induction p with
  | nil => exact Nat.le_refl 0
  | cons e rest ih =>
      cases hb : memCoord e.1 (coords (dedup rest)) with
      | true =>
          have hmem := mem_of_memCoord_true hb
          rw [dedup_cons_of_mem e rest hmem]
          simp only [List.length_cons]
          exact Nat.le_trans ih (Nat.le_succ _)
      | false =>
          have hmem := not_mem_of_memCoord_false hb
          rw [dedup_cons_of_not_mem e rest hmem]
          simp only [List.length_cons]
          exact Nat.succ_le_succ ih

/-- **去重不改行为**：同坐标的早期编辑被后面的覆盖，删掉不影响最终状态。 -/
theorem applyAux_dedup (s : State) (p : Patch) :
    (applyAux s (dedup p)).1 = (applyAux s p).1 := by
  induction p generalizing s with
  | nil => rfl
  | cons e rest ih =>
      cases hb : memCoord e.1 (coords (dedup rest)) with
      | true =>
          have hmem := mem_of_memCoord_true hb
          rw [dedup_cons_of_mem e rest hmem]
          rw [ih s]
          show (applyAux s rest).1 = (applyAux (set s e.1 e.2) rest).1
          exact (applyAux_set_irrel s e.1 e.2 rest
            ((dedup_coords_iff rest e.1).mp hmem)).symm
      | false =>
          have hmem := not_mem_of_memCoord_false hb
          rw [dedup_cons_of_not_mem e rest hmem]
          show (applyAux (set s e.1 e.2) (dedup rest)).1 =
            (applyAux (set s e.1 e.2) rest).1
          exact ih (set s e.1 e.2)

/-- **同坐标剪枝不损失最短解**：任何补丁都能换成一份坐标互异、长度不增、
效果完全相同的补丁。`repair.rs` 里 `same_coord` 那条跳过因此是安全的。 -/
theorem exists_dedup_patch (s : State) (p : Patch) :
    ∃ p', (coords p').Nodup ∧ p'.length ≤ p.length ∧
      (applyAux s p').1 = (applyAux s p).1 :=
  ⟨dedup p, dedup_coords_nodup p, dedup_length_le p, applyAux_dedup s p⟩

/-! ## 6. 实现侧锚点 -/

/-- `examples/program_xor.rs` 那台 XOR 网前两层的权重与偏置（平铺，行主序）。

层 0：`2×2` 权重 `[-,-,-,-]`、偏置 `[-,+]`；层 1：`1×2` 权重 `[-,+]`、偏置 `[-]`。 -/
def xorState : State :=
  [.False, .False, .False, .False, .False, .True,
   .False, .True, .False]

/-- `program_xor` 里那条"把 layer0/row0/col0 改成 0"的补丁。 -/
def breakPatch : Patch := [(0, .Unknown)]

/-- 实测点：应用后坐标 0 变成 `.Unknown`。 -/
theorem breakPatch_applied :
    get (applyAux xorState breakPatch).1 0 = some .Unknown := by decide

/-- 实测点：没被碰的坐标不动（`program_xor` 里靠它说明"只动了一格"）。 -/
theorem breakPatch_others :
    get (applyAux xorState breakPatch).1 4 = get xorState 4 := by decide

/-- 回滚把那一格还原（`program_xor` 里 `rolled_back` 之后权重哈希不变那条断言）。 -/
theorem breakPatch_rolled_back :
    undo (applyAux xorState breakPatch).1 (applyAux xorState breakPatch).2 = xorState :=
  undo_applyAux xorState breakPatch

/-- 事务层统一结论：这次执行要么原样，要么就是那一格被改掉的状态。 -/
theorem breakPatch_final_cases (post : State → Bool) :
    (run xorState breakPatch post).final = xorState ∨
      (run xorState breakPatch post).final = (applyAux xorState breakPatch).1 :=
  run_final_cases xorState breakPatch post

end Tx
end WSP
end TritFormal

-- @proof-triple positive: dedup_coords_iff
-- @proof-triple negative: patch_must_touch_diff_aux
-- @proof-triple hardened: run_after_ok
