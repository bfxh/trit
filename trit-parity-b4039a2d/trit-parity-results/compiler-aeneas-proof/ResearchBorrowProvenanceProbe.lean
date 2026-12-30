import ResearchVecMemoryProbe

namespace ResearchBorrowProvenance

abbrev Addr := Nat
abbrev Tag := Nat

structure Block where
  allocId : Nat
  cells : List Word
deriving DecidableEq

structure Ptr where
  addr : Addr
  allocId : Nat
  tag : Tag
deriving DecidableEq

structure Mem where
  blocks : Addr → Option Block
  nextAddr : Addr
  nextAllocId : Nat

def Mem.Wf (m : Mem) : Prop :=
  (∀ a, m.nextAddr ≤ a → m.blocks a = none) ∧
  (∀ a b, m.blocks a = some b → b.allocId < m.nextAllocId)

theorem Mem.Wf.next_fresh {m : Mem} (hwf : m.Wf) :
    m.blocks m.nextAddr = none :=
  hwf.1 m.nextAddr (Nat.le_refl _)

def Mem.alloc (m : Mem) (cells : List Word) : Ptr × Mem :=
  let addr := m.nextAddr
  let aid := m.nextAllocId
  let block : Block := { allocId := aid, cells := cells }
  ({ addr := addr, allocId := aid, tag := aid },
   { blocks := fun a => if a = addr then some block else m.blocks a,
     nextAddr := addr + 1,
     nextAllocId := aid + 1 })

def Mem.dealloc (m : Mem) (addr : Addr) : Mem :=
  { m with blocks := fun a => if a = addr then none else m.blocks a }

theorem Mem.alloc_block (m : Mem) (cells : List Word) :
    (Mem.alloc m cells).2.blocks (Mem.alloc m cells).1.addr =
      some { allocId := (Mem.alloc m cells).1.allocId, cells := cells } := by
  simp [Mem.alloc]

theorem Mem.alloc_other (m : Mem) (cells : List Word) (a : Addr)
    (hne : a ≠ (Mem.alloc m cells).1.addr) :
    (Mem.alloc m cells).2.blocks a = m.blocks a := by
  have hne' : a ≠ m.nextAddr := by
    simpa [Mem.alloc] using hne
  simp [Mem.alloc, hne']

theorem Mem.alloc_wf {m : Mem} (hwf : m.Wf) (cells : List Word) :
    (Mem.alloc m cells).2.Wf := by
  rcases hwf with ⟨hfresh, htags⟩
  constructor
  · intro a ha
    unfold Mem.alloc at ha ⊢
    dsimp only at ha ⊢
    have hne : a ≠ m.nextAddr := by
      intro h
      have hlt : m.nextAddr < a := Nat.lt_of_succ_le ha
      rw [h] at hlt
      exact Nat.lt_irrefl _ hlt
    simp only [if_neg hne]
    exact hfresh a (Nat.le_of_succ_le ha)
  · intro a b hb
    unfold Mem.alloc at hb ⊢
    dsimp only at hb ⊢
    by_cases h : a = m.nextAddr
    · simp only [if_pos h] at hb
      injection hb with hbeq
      cases hbeq
      simp
    · simp only [if_neg h] at hb
      have hlt := htags a b hb
      omega

theorem Mem.alloc_allocId_fresh {m : Mem} (hwf : m.Wf) (cells : List Word) :
    ∀ a b, m.blocks a = some b → b.allocId ≠ (Mem.alloc m cells).1.allocId := by
  intro a b hb
  have hlt := hwf.2 a b hb
  simp [Mem.alloc]
  omega

theorem Mem.dealloc_at (m : Mem) (addr : Addr) :
    (m.dealloc addr).blocks addr = none := by
  simp [Mem.dealloc]

theorem Mem.dealloc_other (m : Mem) (addr a : Addr) (hne : a ≠ addr) :
    (m.dealloc addr).blocks a = m.blocks a := by
  simp [Mem.dealloc, hne]

theorem Mem.dealloc_wf {m : Mem} (hwf : m.Wf) (addr : Addr) :
    (m.dealloc addr).Wf := by
  rcases hwf with ⟨hfresh, htags⟩
  refine ⟨?_, ?_⟩
  · intro a ha
    by_cases heq : a = addr
    · subst heq
      simp [Mem.dealloc]
    · simp [Mem.dealloc, heq]
      exact hfresh a ha
  · intro a b hb
    by_cases heq : a = addr
    · subst heq
      simp [Mem.dealloc] at hb
    · simp [Mem.dealloc, heq] at hb
      exact htags a b hb

structure BorrowItem where
  tag : Tag
  perm : Perm
deriving DecidableEq

abbrev BorrowStack := List BorrowItem

def BorrowStack.top (s : BorrowStack) : Option BorrowItem := List.head? s

def BorrowStack.canReadB (s : BorrowStack) (tag : Tag) : Bool :=
  match s with
  | [] => false
  | i :: _ => (i.tag == tag) && (i.perm == Perm.shared || i.perm == Perm.exclusive)

def BorrowStack.canWriteB (s : BorrowStack) (tag : Tag) : Bool :=
  match s with
  | [] => false
  | i :: _ => (i.tag == tag) && (i.perm == Perm.exclusive)

def BorrowStack.CanRead (s : BorrowStack) (tag : Tag) : Prop :=
  ∃ i, s.top = some i ∧ i.tag = tag ∧ i.perm ≠ Perm.free

def BorrowStack.CanWrite (s : BorrowStack) (tag : Tag) : Prop :=
  ∃ i, s.top = some i ∧ i.tag = tag ∧ i.perm = Perm.exclusive

theorem BorrowStack.canReadB_iff (s : BorrowStack) (tag : Tag) :
    s.canReadB tag = true ↔ s.CanRead tag := by
  cases s with
  | nil => simp [BorrowStack.canReadB, BorrowStack.CanRead, BorrowStack.top]
  | cons i rest =>
      cases hp : i.perm <;> simp [BorrowStack.canReadB, BorrowStack.CanRead, BorrowStack.top, hp]

theorem BorrowStack.canWriteB_iff (s : BorrowStack) (tag : Tag) :
    s.canWriteB tag = true ↔ s.CanWrite tag := by
  cases s with
  | nil => simp [BorrowStack.canWriteB, BorrowStack.CanWrite, BorrowStack.top]
  | cons i rest =>
      cases hp : i.perm <;> simp [BorrowStack.canWriteB, BorrowStack.CanWrite, BorrowStack.top, hp]

theorem BorrowStack.canWrite_imp_canRead (s : BorrowStack) (tag : Tag)
    (hw : s.CanWrite tag) : s.CanRead tag := by
  rcases hw with ⟨i, htop, htag, hperm⟩
  exact ⟨i, htop, htag, by simp [hperm]⟩

theorem BorrowStack.canWriteB_imp_canReadB (s : BorrowStack) (tag : Tag)
    (hw : s.canWriteB tag = true) : s.canReadB tag = true := by
  have hprop := (BorrowStack.canWriteB_iff s tag).mp hw
  exact (BorrowStack.canReadB_iff s tag).mpr (BorrowStack.canWrite_imp_canRead s tag hprop)

structure State where
  mem : Mem
  stacks : Addr → BorrowStack

def State.alloc (st : State) (cells : List Word) : Ptr × State :=
  let p := (Mem.alloc st.mem cells).1
  let m' := (Mem.alloc st.mem cells).2
  (p, { mem := m', stacks := fun a =>
          if a = p.addr then [{ tag := p.tag, perm := Perm.exclusive }] else st.stacks a })

def State.dealloc (st : State) (addr : Addr) : State :=
  { mem := st.mem.dealloc addr,
    stacks := fun a => if a = addr then [] else st.stacks a }

def State.pushBorrow (st : State) (addr : Addr) (item : BorrowItem) : State :=
  { st with stacks := fun a => if a = addr then item :: st.stacks a else st.stacks a }

def State.popBorrow (st : State) (addr : Addr) : State :=
  { st with stacks := fun a => if a = addr then (st.stacks a).tail else st.stacks a }

def State.read (st : State) (p : Ptr) (idx : Nat) : Option Word :=
  match st.mem.blocks p.addr, st.stacks p.addr with
  | some block, stack =>
      if block.allocId == p.allocId && stack.canReadB p.tag then block.cells[idx]?
      else none
  | none, _ => none

def State.write (st : State) (p : Ptr) (idx : Nat) (x : Word) : Option State :=
  match st.mem.blocks p.addr, st.stacks p.addr with
  | some block, stack =>
      if block.allocId == p.allocId && stack.canWriteB p.tag then
        match block.cells[idx]? with
        | some _ =>
            let block' : Block := { block with cells := block.cells.set idx x }
            let blocks' : Addr → Option Block :=
              fun a => if a = p.addr then some block' else st.mem.blocks a
            some { st with mem := { st.mem with blocks := blocks' } }
        | none => none
      else none
  | none, _ => none

theorem State.alloc_at (st : State) (cells : List Word) :
    (State.alloc st cells).2.mem.blocks (State.alloc st cells).1.addr =
      some { allocId := (State.alloc st cells).1.allocId, cells := cells } := by
  simp [State.alloc, Mem.alloc]

theorem State.alloc_other (st : State) (cells : List Word) (a : Addr)
    (hne : a ≠ (State.alloc st cells).1.addr) :
    (State.alloc st cells).2.mem.blocks a = st.mem.blocks a := by
  have hne' : a ≠ st.mem.nextAddr := by
    simpa [State.alloc, Mem.alloc] using hne
  simp [State.alloc, Mem.alloc, hne']

theorem State.alloc_wf {st : State} (hwf : st.mem.Wf) (cells : List Word) :
    (State.alloc st cells).2.mem.Wf := by
  simpa [State.alloc] using Mem.alloc_wf hwf cells

theorem State.alloc_allocId_fresh {st : State} (hwf : st.mem.Wf) (cells : List Word) :
    ∀ a b, st.mem.blocks a = some b →
      b.allocId ≠ (State.alloc st cells).1.allocId := by
  simpa [State.alloc] using Mem.alloc_allocId_fresh hwf cells

theorem State.alloc_ptr_canWrite (st : State) (cells : List Word) :
    let p := (State.alloc st cells).1
    let st' := (State.alloc st cells).2
    (st'.stacks p.addr).canWriteB p.tag = true := by
  simp [State.alloc, BorrowStack.canWriteB]

theorem State.alloc_ptr_canRead (st : State) (cells : List Word) :
    let p := (State.alloc st cells).1
    let st' := (State.alloc st cells).2
    (st'.stacks p.addr).canReadB p.tag = true := by
  simp [State.alloc, BorrowStack.canReadB]

theorem State.dealloc_at (st : State) (addr : Addr) :
    (st.dealloc addr).mem.blocks addr = none := by
  simp [State.dealloc, Mem.dealloc]

theorem State.dealloc_stacks (st : State) (addr : Addr) :
    (st.dealloc addr).stacks addr = [] := by
  simp [State.dealloc]

theorem State.dealloc_other (st : State) (addr a : Addr) (hne : a ≠ addr) :
    (st.dealloc addr).mem.blocks a = st.mem.blocks a := by
  simp [State.dealloc, Mem.dealloc, hne]

theorem State.dealloc_wf {st : State} (hwf : st.mem.Wf) (addr : Addr) :
    (st.dealloc addr).mem.Wf := by
  simpa [State.dealloc] using Mem.dealloc_wf hwf addr

theorem State.pushBorrow_canWrite (st : State) (addr : Addr) (tag : Tag) :
    ((st.pushBorrow addr { tag := tag, perm := Perm.exclusive }).stacks addr).canWriteB tag = true := by
  simp [State.pushBorrow, BorrowStack.canWriteB]

theorem State.pushBorrow_other_tag_noWrite (st : State) (addr : Addr)
    (tag other : Tag) (hne : other ≠ tag) :
    ((st.pushBorrow addr { tag := tag, perm := Perm.exclusive }).stacks addr).canWriteB other = false := by
  have hne' : tag ≠ other := fun h => hne h.symm
  simp [State.pushBorrow, BorrowStack.canWriteB, hne']

theorem State.pushBorrow_other_tag_noRead (st : State) (addr : Addr)
    (tag other : Tag) (hne : other ≠ tag) :
    ((st.pushBorrow addr { tag := tag, perm := Perm.exclusive }).stacks addr).canReadB other = false := by
  have hne' : tag ≠ other := fun h => hne h.symm
  simp [State.pushBorrow, BorrowStack.canReadB, hne']

theorem State.pushBorrow_popBorrow (st : State) (addr : Addr) (item : BorrowItem) :
    (st.pushBorrow addr item).popBorrow addr = st := by
  cases st with
  | mk mem stacks =>
      simp only [State.pushBorrow, State.popBorrow]
      congr 1
      funext a
      by_cases h : a = addr <;> simp [h]

theorem State.pushBorrow_other_stack (st : State) (addr a : Addr) (item : BorrowItem)
    (hne : a ≠ addr) :
    (st.pushBorrow addr item).stacks a = st.stacks a := by
  simp [State.pushBorrow, hne]

theorem State.write_denied_provenance (st : State) (p : Ptr) (idx : Nat) (x : Word)
    (block : Block) (hblock : st.mem.blocks p.addr = some block)
    (hprov : p.allocId ≠ block.allocId) :
    st.write p idx x = none := by
  have hne : block.allocId ≠ p.allocId := fun h => hprov h.symm
  have hbeq : (block.allocId == p.allocId) = false := beq_eq_false_iff_ne.mpr hne
  cases hst : st.stacks p.addr <;> simp [State.write, hblock, hst, hbeq]

theorem State.write_denied_permission (st : State) (p : Ptr) (idx : Nat) (x : Word)
    (block : Block) (item : BorrowItem) (rest : BorrowStack)
    (hblock : st.mem.blocks p.addr = some block)
    (hstack : st.stacks p.addr = item :: rest)
    (hcan : ¬ ((item.tag == p.tag) && (item.perm == Perm.exclusive) = true)) :
    st.write p idx x = none := by
  by_cases hprov : (block.allocId == p.allocId) = true
  · have hcond : ((item.tag == p.tag) && (item.perm == Perm.exclusive)) = false := by
      by_cases ht : (item.tag == p.tag) = true
      · by_cases hp : (item.perm == Perm.exclusive) = true
        · exact (hcan (by simp [ht, hp])).elim
        · have hp' : (item.perm == Perm.exclusive) = false := by
            cases h : (item.perm == Perm.exclusive) <;> simp_all
          simp [ht, hp']
      · have ht' : (item.tag == p.tag) = false := by
          cases h : (item.tag == p.tag) <;> simp_all
        simp [ht']
    simp [State.write, hblock, hstack, BorrowStack.canWriteB, hprov, hcond]
  · have hprov' : (block.allocId == p.allocId) = false := by
      cases h : (block.allocId == p.allocId) <;> simp_all
    simp [State.write, hblock, hstack, hprov']

theorem State.read_after_write (st : State) (p : Ptr) (idx : Nat) (x : Word)
    (st' : State) (block : Block) (stack : BorrowStack)
    (hblock : st.mem.blocks p.addr = some block)
    (hstack : st.stacks p.addr = stack)
    (hprov : (block.allocId == p.allocId) = true)
    (hcan : stack.canWriteB p.tag = true)
    (hvalid : block.cells[idx]? ≠ none)
    (hwrite : st.write p idx x = some st') :
    st'.read p idx = some x := by
  simp only [State.write, hblock, hstack, hprov, hcan, Bool.true_and, ↓reduceIte] at hwrite
  cases hget : block.cells[idx]? with
  | none => exact (hvalid hget).elim
  | some v =>
      simp only [hget] at hwrite
      injection hwrite with hst'
      subst hst'
      have hperm : stack.canReadB p.tag = true :=
        BorrowStack.canWriteB_imp_canReadB stack p.tag hcan
      have hidx : idx < block.cells.length :=
        (List.getElem?_eq_some_iff.mp hget).1
      have hset : (block.cells.set idx x)[idx]? = some x :=
        List.getElem?_set_self hidx
      simp [State.read, hstack, hprov, hperm, hset]

end ResearchBorrowProvenance
