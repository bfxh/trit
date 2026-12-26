/- WF32 流：把 VecDeque 在 pending 处分成 busy 和 free。对应 stream.rs。
   每帧 x 表示一次独立拷贝的结果（也可含映射错误）。假定设备按队列顺序
   拷贝，且只在回调后取出。不建模浮点运算、驱动或进度保证。 -/
import Init.Data.List.Perm
import Init.Data.List.Nat.Range
import Init.Omega
import Init.RCases

namespace Wf32Queue

variable {α : Type}

structure State (α : Type) where
  busy : List (Nat × α)
  free : List Nat
  accepted : List α
  delivered : List α

def slots (q : State α) := q.busy.map Prod.fst ++ q.free

def Valid (cap : Nat) (q : State α) : Prop :=
  (slots q).Nodup ∧ (slots q).length = cap ∧
  q.accepted = q.delivered ++ q.busy.map Prod.snd

-- 空轮询和满队列拒绝是原地停留；成功提交只取 free 的第一个槽。
inductive Step : State α → State α → Prop where
  | idle (q) : Step q q
  | push (busy free a d s x) : Step ⟨busy, s :: free, a, d⟩
      ⟨busy ++ [(s, x)], free, a ++ [x], d⟩
  | pop (busy free a d s x) : Step ⟨(s, x) :: busy, free, a, d⟩
      ⟨busy, free ++ [s], a, d ++ [x]⟩

theorem preserve {cap : Nat} {p q : State α} (h : Valid cap p) (t : Step p q) :
    Valid cap q := by
  cases t with
  | idle => exact h
  | push =>
    simp [Valid, slots, List.append_assoc] at h ⊢
    exact ⟨h.1, by omega, by simp [h.2.2]⟩
  | pop busy free a d s x =>
    rcases h with ⟨unique, size, fifo⟩
    simp only [slots, List.map_cons, List.cons_append] at unique size
    refine ⟨?_, ?_, ?_⟩
    · change (busy.map Prod.fst ++ (free ++ [s])).Nodup
      rw [← List.append_assoc]
      exact (List.perm_append_singleton s _).nodup_iff.mpr unique
    · simp [slots] at size ⊢
      omega
    · simpa using fifo

inductive Trace (cap : Nat) : State α → Prop where
  | start : Trace cap ⟨[], List.range cap, [], []⟩
  | next {p q} : Trace cap p → Step p q → Trace cap q

theorem invariant {cap : Nat} {q : State α} (h : Trace cap q) : Valid cap q := by
  induction h with
  | start => simp [Valid, slots, List.nodup_range]
  | next _ t ih => exact preserve ih t

theorem fresh {cap : Nat} {q : State α} (h : Trace cap q) {s : Nat} (hs : s ∈ q.free) :
    s ∉ q.busy.map Prod.fst := by
  have u := (invariant h).1
  unfold slots at u
  exact fun hb => (List.nodup_append.mp u).2.2 s hb s hs rfl

theorem drained {cap : Nat} {q : State α} (h : Trace cap q) (empty : q.busy = []) :
    q.delivered = q.accepted := by
  simpa [empty] using (invariant h).2.2.symm

-- Each submission is one complete step. Model a queue by replaying the
-- accepted batches. The state includes weights, scales and both Adam moments.
-- The execution assumption is FIFO; host readback can lag by any prefix.
variable {σ : Type}

theorem checkpoint_eq_serial {cap : Nat} {q : State α} (h : Trace cap q)
    (update : σ → α → σ) (initial : σ) :
    (q.busy.map Prod.snd).foldl update (q.delivered.foldl update initial) =
      q.accepted.foldl update initial := by
  rw [← List.foldl_append, ← (invariant h).2.2]

-- A newly submitted forward sees all previous updates, including those whose
-- losses the host has not yet read. The equation also covers a partial window.
theorem update_before_later_forward {cap : Nat} {q : State α} (h : Trace cap q)
    (update : σ → α → σ) (initial : σ) (batch : α) :
    (q.accepted ++ [batch]).foldl update initial =
      update ((q.busy.map Prod.snd).foldl update (q.delivered.foldl update initial)) batch := by
  rw [checkpoint_eq_serial h, List.foldl_append]
  rfl

theorem oldest_loss {cap : Nat} {q : State α} (h : Trace cap q)
    {s : Nat} {x : α} {tail : List (Nat × α)} (head : q.busy = (s,x) :: tail) :
    q.accepted[q.delivered.length]? = some x := by
  rw [(invariant h).2.2, head, List.getElem?_append_right (by omega)]
  simp

-- Model one reusable dW slot overwritten in each step. The consumer sees
-- exactly the new gradient, even if the previous slot contained arbitrary data.
variable {G : Type}
def withScratch (grad : σ → α → G) (adam : σ → G → σ)
    (st : σ × G) (batch : α) : σ × G :=
  let g := grad st.1 batch
  (adam st.1 g, g)

theorem scratch_eq_serial (grad : σ → α → G) (adam : σ → G → σ)
    (batches : List α) (initial : σ) (old : G) :
    (batches.foldl (withScratch grad adam) (initial, old)).1 =
      batches.foldl (fun w b => adam w (grad w b)) initial := by
  induction batches generalizing initial old with
  | nil => rfl
  | cons x xs ih => exact ih (adam initial (grad initial x)) (grad initial x)

-- @proof-triple positive: invariant
-- @proof-triple negative: busy_slot_reused_early
-- @proof-triple hardened: fresh
-- Returning a live slot to the free list before the callback violates uniqueness.
theorem busy_slot_reused_early :
    ¬ Valid 2 (⟨[(0, 7)], [0], [7], []⟩ : State Nat) := by
  simp [Valid, slots]

end Wf32Queue
