/-
trit-formal / WSPCanonicalSearchLoop.lean

Rust `gauge::canonical::search` 的循环体语句级状态机模型：

- `applySeq`：`for rule in &rules { rule.apply(&mut transformed)?; }` 的顺序执行；
  第一条失败即停止，路径上的 `path.extend(rules)` 已经发生；
- `loop`：按 `kept` 列表逐条执行 `path.extend` → `applySeq` → 可选 `seen.insert`
  → `trace.branch` → 递归 `search(layer + 1)` → `path.truncate`；
- `seen` 只在 `DEDUP_MIN_CHOICES = 1024 ≤ layer_all` 时启用，并且是每个节点
  自己的局部集合（不跨节点共享）；
- `LoopOutcome.ok` 成功完成后 `path` 必须回到进入循环时的值；`error` 携带提前
  返回时的 `path`，用来区分“递归返回 `Err` 时 `path.truncate` 尚未执行”。

该文件只建模 `search` 的循环控制流顺序；`ctx` 的剪枝条件、键比较与递归搜索的
正确性仍由 `WSPCanonicalTrace` / `WSPCanonicalStateSearch` / `WSPCanonicalCostSearch`
等既有模型覆盖。所有定理无 `Classical.choice`。
-/

import TritFormal.WSPCanonicalTrace
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

-- @proof-triple positive: loop_ok_path
-- @proof-triple negative: loop_toy_not_err
-- @proof-triple hardened: loop_ok_events_close



set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace SearchLoop

open TraceCheck

/-- 继承路径上 `best = (key, net, path)` 的元组类型。 -/
abbrev Entry (Key Net Rule : Type) := Key × Net × List Rule

/-- 递归 `search(layer + 1)` 调用成功后的返回值；错误携带子调用留下的 `path`。 -/
structure ChildResult (Key Net Rule : Type) where
  best : Option (Entry Key Net Rule)
  deduped : Nat
  events : List Event

/-- 抽象递归调用 `search(layer + 1, transformed, path ++ rules, best, stats)`。 -/
abbrev ChildFn (Key Net Rule : Type) :=
  Nat → Net → List Rule → Option (Entry Key Net Rule) → Nat →
    Except (List Rule) (ChildResult Key Net Rule)

/-- 循环体所用到的上下文：层号、键函数、单条规则应用与递归回调。 -/
structure Env (Key Net Rule : Type) where
  layer : Nat
  keyOf : Net → Key
  applyOne : Net → Rule → Option Net
  child : ChildFn Key Net Rule

/-- 顺序执行规则表；第一条失败的规则立即返回 `none`，后续规则不再执行。 -/
def applySeq {Net Rule : Type} (applyOne : Net → Rule → Option Net) :
    Net → List Rule → Option Net
  | net, [] => some net
  | net, rule :: rest =>
      match applyOne net rule with
      | none => none
      | some next => applySeq applyOne next rest

theorem applySeq_cons {Net Rule : Type} (applyOne : Net → Rule → Option Net)
    (net : Net) (rule : Rule) (rest : List Rule) :
    applySeq applyOne net (rule :: rest) =
      match applyOne net rule with
      | none => none
      | some next => applySeq applyOne next rest := rfl

theorem applySeq_none_iff {Net Rule : Type} (applyOne : Net → Rule → Option Net)
    (net : Net) (rule : Rule) (rest : List Rule) :
    applySeq applyOne net (rule :: rest) = none ↔
      applyOne net rule = none ∨
        ∃ next, applyOne net rule = some next ∧
          applySeq applyOne next rest = none := by
  constructor
  · intro h
    rw [applySeq_cons] at h
    split at h
    · exact Or.inl (by assumption)
    · rename_i next hnext
      exact Or.inr ⟨next, hnext, h⟩
  · intro h
    rw [applySeq_cons]
    rcases h with h | ⟨next, hnext, hrest⟩
    · simp [h]
    · simp [hnext, hrest]

/-- 循环的结果：成功时携带 `best` / `deduped` / 事件表 / 恢复后的 `path`；
失败时保留提前返回时的 `path`（`path.truncate` 尚未执行）。 -/
inductive LoopOutcome (Key Net Rule : Type) where
  | ok (best : Option (Entry Key Net Rule)) (deduped : Nat)
      (events : List Event) (path : List Rule)
  | err (path : List Rule)
  deriving DecidableEq

/-- 启用兄弟去重的候选数门槛（对齐 Rust `DEDUP_MIN_CHOICES`）。 -/
def dedupMinChoices : Nat := 1024

/-- 节点进入循环前构造局部 `seen`：`layer_all >= 1024` 时为 `some []`，否则关闭。 -/
def initSeen (Key : Type) (layerAll : Nat) : Option (List Key) :=
  if dedupMinChoices ≤ layerAll then some [] else none

theorem initSeen_eq_none_of_lt {Key : Type} {layerAll : Nat}
    (h : layerAll < dedupMinChoices) : initSeen Key layerAll = none := by
  simp [initSeen, Nat.not_le.mpr h]

theorem initSeen_eq_some_of_le {Key : Type} {layerAll : Nat}
    (h : dedupMinChoices ≤ layerAll) : initSeen Key layerAll = some [] := by
  simp [initSeen, h]

/-- **`search` 循环体的语句级模型**。

参数：`kept` 是本层保留下来的规则表列表；`path` / `best` / `deduped` 是进入
本节点时的可变状态；`seen` 是本节点局部的去重集合；`events` 是已经发生的
trace 事件。每轮严格按 Rust 语句顺序：

1. `path' = path ++ rules`（`path.extend`）；
2. `applySeq env.applyOne net rules`；失败返回 `.err path'`；
3. 若 `seen = some keys` 且键已在 `keys`：`deduped + 1`、追加
   `branch layer true`、用原 `path` 继续（对应 `path.truncate` 后 `continue`）；
4. 否则把键插入，追加 `branch layer false`，以 `path'` 调用递归；
5. 递归成功后用原 `path` 继续（对应递归返回后的 `path.truncate`）；递归报错
   原样返回其 `path`（未执行 `truncate`）；
6. `kept` 走完追加 `close layer`。 -/
def loop {Key Net Rule : Type} [DecidableEq Key] (env : Env Key Net Rule) :
    List (List Rule) → Net → List Rule → Option (Entry Key Net Rule) → Nat →
      Option (List Key) → List Event → LoopOutcome Key Net Rule
  | [], _, path, best, deduped, _, events =>
      .ok best deduped (events ++ [.close env.layer]) path
  | rules :: rest, net, path, best, deduped, seen, events =>
      let path' := path ++ rules
      match applySeq env.applyOne net rules with
      | none => .err path'
      | some transformed =>
          match seen with
          | some keys =>
              if env.keyOf transformed ∈ keys then
                loop env rest net path best (deduped + 1) (some keys)
                  (events ++ [.branch env.layer true])
              else
                let events' := events ++ [.branch env.layer false]
                match env.child (env.layer + 1) transformed path' best deduped with
                | .error errPath => .err errPath
                | .ok res =>
                    loop env rest net path res.best res.deduped
                      (some (env.keyOf transformed :: keys))
                      (events' ++ res.events)
          | none =>
              let events' := events ++ [.branch env.layer false]
              match env.child (env.layer + 1) transformed path' best deduped with
              | .error errPath => .err errPath
              | .ok res =>
                  loop env rest net path res.best res.deduped none
                    (events' ++ res.events)

/-! ## 语句级引理 -/

/-- `path.extend` 先于规则应用：规则应用失败时返回的 `path` 已经带上了 `rules`。 -/
theorem loop_apply_fail {Key Net Rule : Type} [DecidableEq Key] (env : Env Key Net Rule)
    (rules : List Rule) (rest : List (List Rule)) (net : Net)
    (path : List Rule) (best : Option (Entry Key Net Rule)) (deduped : Nat)
    (seen : Option (List Key)) (events : List Event)
    (h : applySeq env.applyOne net rules = none) :
    loop env (rules :: rest) net path best deduped seen events =
      .err (path ++ rules) := by
  simp [loop, h]

/-- 去重命中：`seen.insert` 返回 `false` 时不改 `seen`，只加 `deduped` 与
`branch true`，随后 `path.truncate`（用原 `path` 继续循环），不递归。 -/
theorem loop_dedup_hit {Key Net Rule : Type} [DecidableEq Key] (env : Env Key Net Rule)
    (rules : List Rule) (rest : List (List Rule)) (net transformed : Net)
    (path : List Rule) (best : Option (Entry Key Net Rule)) (deduped : Nat)
    (keys : List Key) (events : List Event)
    (happly : applySeq env.applyOne net rules = some transformed)
    (hmem : env.keyOf transformed ∈ keys) :
    loop env (rules :: rest) net path best deduped (some keys) events =
      loop env rest net path best (deduped + 1) (some keys)
        (events ++ [.branch env.layer true]) := by
  simp [loop, happly, hmem]

/-- 去重未命中且递归成功：先插入键、追加 `branch false`，递归拿到扩展后的
`path ++ rules`；递归返回后以原 `path` 继续（对应 `truncate`）。 -/
theorem loop_dedup_miss_ok {Key Net Rule : Type} [DecidableEq Key] (env : Env Key Net Rule)
    (rules : List Rule) (rest : List (List Rule)) (net transformed : Net)
    (path : List Rule) (best : Option (Entry Key Net Rule)) (deduped : Nat)
    (keys : List Key) (events : List Event)
    (res : ChildResult Key Net Rule)
    (happly : applySeq env.applyOne net rules = some transformed)
    (hnot : env.keyOf transformed ∉ keys)
    (hchild : env.child (env.layer + 1) transformed (path ++ rules) best deduped =
      .ok res) :
    loop env (rules :: rest) net path best deduped (some keys) events =
      loop env rest net path res.best res.deduped
        (some (env.keyOf transformed :: keys))
        (events ++ [.branch env.layer false] ++ res.events) := by
  simp [loop, happly, hnot, hchild]

/-- 去重未命中且递归报错：`?` 立即原样返回子调用的 `path`，不执行
`path.truncate`。 -/
theorem loop_dedup_miss_err {Key Net Rule : Type} [DecidableEq Key] (env : Env Key Net Rule)
    (rules : List Rule) (rest : List (List Rule)) (net transformed : Net)
    (path : List Rule) (best : Option (Entry Key Net Rule)) (deduped : Nat)
    (keys : List Key) (events : List Event) (errPath : List Rule)
    (happly : applySeq env.applyOne net rules = some transformed)
    (hnot : env.keyOf transformed ∉ keys)
    (hchild : env.child (env.layer + 1) transformed (path ++ rules) best deduped =
      .error errPath) :
    loop env (rules :: rest) net path best deduped (some keys) events =
      .err errPath := by
  simp [loop, happly, hnot, hchild]

/-- `seen` 关闭时（候选数低于 1024）：不检查重复、不插入键，所有分支都按
`branch false` 递归。 -/
theorem loop_no_dedup_ok {Key Net Rule : Type} [DecidableEq Key] (env : Env Key Net Rule)
    (rules : List Rule) (rest : List (List Rule)) (net transformed : Net)
    (path : List Rule) (best : Option (Entry Key Net Rule)) (deduped : Nat)
    (events : List Event) (res : ChildResult Key Net Rule)
    (happly : applySeq env.applyOne net rules = some transformed)
    (hchild : env.child (env.layer + 1) transformed (path ++ rules) best deduped =
      .ok res) :
    loop env (rules :: rest) net path best deduped none events =
      loop env rest net path res.best res.deduped none
        (events ++ [.branch env.layer false] ++ res.events) := by
  simp [loop, happly, hchild]

theorem loop_no_dedup_err {Key Net Rule : Type} [DecidableEq Key] (env : Env Key Net Rule)
    (rules : List Rule) (rest : List (List Rule)) (net transformed : Net)
    (path : List Rule) (best : Option (Entry Key Net Rule)) (deduped : Nat)
    (events : List Event) (errPath : List Rule)
    (happly : applySeq env.applyOne net rules = some transformed)
    (hchild : env.child (env.layer + 1) transformed (path ++ rules) best deduped =
      .error errPath) :
    loop env (rules :: rest) net path best deduped none events =
      .err errPath := by
  simp [loop, happly, hchild]

/-- **成功返回时路径必须恢复**：无论去重命中、关闭去重还是递归返回成功，循环
每次都回到进入本轮时的 `path`；因此整段 `loop` 成功返回的 `path` 等于进入
循环时的 `path`。 -/
theorem loop_ok_path {Key Net Rule : Type} [DecidableEq Key] (env : Env Key Net Rule) :
    ∀ (kept : List (List Rule)) (net : Net) (path : List Rule)
      (best : Option (Entry Key Net Rule)) (deduped : Nat)
      (seen : Option (List Key)) (events : List Event)
      (best' : Option (Entry Key Net Rule)) (deduped' : Nat)
      (events' : List Event) (path' : List Rule),
      loop env kept net path best deduped seen events =
        .ok best' deduped' events' path' → path' = path := by
  intro kept
  induction kept with
  | nil =>
      intro net path best deduped seen events best' deduped' events' path' h
      simp [loop] at h
      rcases h with ⟨rfl, rfl, rfl, rfl⟩
      rfl
  | cons rules rest ih =>
      intro net path best deduped seen events best' deduped' events' path' h
      simp only [loop] at h
      split at h
      · simp at h
      · rename_i transformed happly
        cases seen with
        | none =>
            simp only at h
            split at h
            · simp at h
            · rename_i res hchild
              exact ih net path res.best res.deduped none
                (events ++ [.branch env.layer false] ++ res.events)
                best' deduped' events' path' h
        | some keys =>
            simp only at h
            by_cases hmem : env.keyOf transformed ∈ keys
            · simp [hmem] at h
              exact ih net path best (deduped + 1) (some keys)
                (events ++ [.branch env.layer true])
                best' deduped' events' path' h
            · simp [hmem] at h
              split at h
              · simp at h
              · rename_i res hchild
                exact ih net path res.best res.deduped
                  (some (env.keyOf transformed :: keys))
                  (events ++ [.branch env.layer false] ++ res.events)
                  best' deduped' events' path'
                  (by simpa [List.append_assoc] using h)

/-- 成功走完整个循环时，最后一件事件必是本节点的 `close layer`。 -/
theorem loop_ok_events_close {Key Net Rule : Type} [DecidableEq Key] (env : Env Key Net Rule) :
    ∀ (kept : List (List Rule)) (net : Net) (path : List Rule)
      (best : Option (Entry Key Net Rule)) (deduped : Nat)
      (seen : Option (List Key)) (events : List Event)
      (best' : Option (Entry Key Net Rule)) (deduped' : Nat)
      (events' : List Event) (path' : List Rule),
      loop env kept net path best deduped seen events =
        .ok best' deduped' events' path' →
      ∃ pre, events' = pre ++ [.close env.layer] := by
  intro kept
  induction kept with
  | nil =>
      intro net path best deduped seen events best' deduped' events' path' h
      simp [loop] at h
      rcases h with ⟨rfl, rfl, rfl, rfl⟩
      exact ⟨events, rfl⟩
  | cons rules rest ih =>
      intro net path best deduped seen events best' deduped' events' path' h
      simp only [loop] at h
      split at h
      · simp at h
      · rename_i transformed happly
        cases seen with
        | none =>
            simp only at h
            split at h
            · simp at h
            · rename_i res hchild
              exact ih net path res.best res.deduped none
                (events ++ [.branch env.layer false] ++ res.events)
                best' deduped' events' path' h
        | some keys =>
            simp only at h
            by_cases hmem : env.keyOf transformed ∈ keys
            · simp [hmem] at h
              exact ih net path best (deduped + 1) (some keys)
                (events ++ [.branch env.layer true])
                best' deduped' events' path' h
            · simp [hmem] at h
              split at h
              · simp at h
              · rename_i res hchild
                exact ih net path res.best res.deduped
                  (some (env.keyOf transformed :: keys))
                  (events ++ [.branch env.layer false] ++ res.events)
                  best' deduped' events' path'
                  (by simpa [List.append_assoc] using h)

/-! ## 小例子：第二个分支被去重并在 `continue` 前截断路径 -/

/-- 最小玩具环境：层 0；空规则表是恒等；递归调用立即成功且不产生子事件。 -/
def toyEnv : Env Unit Unit Unit where
  layer := 0
  keyOf := fun _ => ()
  applyOne := fun net _ => some net
  child := fun _ _ _ best deduped => .ok ⟨best, deduped, []⟩

/-- 两个空规则分支：第一条递归，第二条键相同被去重；事件表应为
`branch false`、`branch true`、`close`，`deduped = 1`，路径为空。 -/
theorem toy_loop_trace :
    loop toyEnv [[], []] () [] none 0 (some ([] : List Unit)) [] =
      .ok none 1 [.branch 0 false, .branch 0 true, .close 0] [] := by
  decide

/-- 候选数低于门槛时不启用 `seen`，两个同键分支都会递归（`deduped = 0`）。 -/
theorem toy_loop_no_dedup :
    loop toyEnv [[], []] () [] none 0 none [] =
      .ok none 0 [.branch 0 false, .branch 0 false, .close 0] [] := by
  decide

/-- 反例形状：去重打开时玩具搜索不是错误分支（与 `toy_loop_no_dedup` 区分）。 -/
theorem loop_toy_not_err :
    loop toyEnv [[]] () [] none 0 (some []) [] ≠ .err [] := by
  simp [toyEnv, loop, applySeq]

end SearchLoop
end GaugeSearch
end WSP
end TritFormal