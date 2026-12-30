/- Nonadaptive XOR sketches on legal trits. Any collision on the virtual
   four-symbol space can be transported to a separating legal pair. -/
import TritFormal.TritParity
import TritFormal.TriPlaneWordCount

namespace TritFormal.TritParity
namespace Sketch

variable {n k : Nat}
abbrev Query (m k : Nat) := Fin k → Mask m
abbrev Bits (k : Nat) := Fin k → Bool
def answers (qs : Query n k) (x : Row n) : Bits k := fun i => dot (qs i) x

def readAll (n : Nat) : Query n (n+n) := fun i =>
  if h : i.val < n then wire ⟨i.val, h⟩ (· == 1)
  else wire ⟨i.val - n, by omega⟩ (· == 2)

def decode (z : Bits (n+n)) : D := total (m := n) (fun i =>
  if z ⟨i.val, by omega⟩ then 1 else if z ⟨n + i.val, by omega⟩ then 2 else 0)

-- @proof-triple positive: read_all_correct
theorem read_all_correct (x : Row n) : decode (answers (readAll n) x) = total x := by
  apply congrArg total
  funext i
  simp only [answers, readAll, dite_eq_left i.isLt, dite_eq_right (Nat.not_lt.mpr (Nat.le_add_right n i.val)),
    read_wire, Nat.add_sub_cancel_left]
  exact (by decide : ∀ a : D, (if a == 1 then 1 else if a == 2 then 2 else 0) = a) (x i)

abbrev V (m : Nat) := Fin m → Fin 4

/-- Extend each local table affinely. This assigns no target to illegal words. -/
def ext (f : D → Bool) (a : Fin 4) : Bool :=
  if a = 0 then f 0 else if a = 1 then f 1 else if a = 2 then f 2 else f 0 ^^ f 1 ^^ f 2

def virtual : {m : Nat} → Mask m → V m → Bool
  | 0, _, _ => false
  | _+1, q, x => ext (q 0) (x 0) ^^ virtual (rest q) (rest x)

private def table (x y z : Bool) (d : D) := if d = 0 then x else if d = 1 then y else z

private theorem local_pair (u v : Fin 4) : ∃ a b : D, (a = b → u = v) ∧
    ∀ f : D → Bool, (f a ^^ f b) = (ext f u ^^ ext f v) := by
  have h : ∀ i j : Fin 4, ∃ a b : D, (a = b → i = j) ∧ ∀ x y z : Bool,
      let f := table x y z; (f a ^^ f b) = (ext f i ^^ ext f j) := by decide
  obtain ⟨a,b,e,hp⟩ := h u v
  refine ⟨a,b,e,fun f => ?_⟩
  have eq : table (f 0) (f 1) (f 2) = f := by
    funext d
    have hd : d = 0 ∨ d = 1 ∨ d = 2 := (by decide : ∀ i : D, i = 0 ∨ i = 1 ∨ i = 2) d
    rcases hd with rfl | rfl | rfl <;> rfl
  have t := hp (f 0) (f 1) (f 2)
  dsimp only at t
  rwa [eq] at t

private theorem prepend {u v : V (n+1)} {x y : Row n} {a b : D}
    (hh : ∀ f : D → Bool, (f a ^^ f b) = (ext f (u 0) ^^ ext f (v 0)))
    (ht : ∀ q, (dot q x ^^ dot q y) = (virtual q (rest u) ^^ virtual q (rest v)))
    (q : Mask (n+1)) : (dot q (Fin.cases a x) ^^ dot q (Fin.cases b y)) =
      (virtual q u ^^ virtual q v) := by
  have e (c : D) (z : Row n) : rest (Fin.cases c z) = z := by funext i; simp [rest]
  have sw : ∀ A B C D : Bool, ((A ^^ B) ^^ (C ^^ D)) = ((A ^^ C) ^^ (B ^^ D)) := by decide
  simp only [dot, virtual, Fin.cases_zero, e]
  rw [sw, hh, ht, sw]

/-- Simultaneous for *all* masks. The orientation chosen at one position
    prevents cancellation of a nonzero change in the desired residue. -/
theorem transport (u v : V n) : ∃ x y : Row n, (total x = total y → u = v) ∧
    ∀ q, (dot q x ^^ dot q y) = (virtual q u ^^ virtual q v) := by
  induction n with
  | zero => exact ⟨Fin.elim0, Fin.elim0, fun _ => by funext i; exact Fin.elim0 i, fun _ => rfl⟩
  | succ n ih =>
    obtain ⟨x,y,he,ht⟩ := ih (rest u) (rest v)
    obtain ⟨a,b,hb,hh⟩ := local_pair (u 0) (v 0)
    have e (c : D) (z : Row n) : total (Fin.cases c z) = c + total z := by
      have r : rest (Fin.cases c z) = z := by funext i; simp [rest]
      rw [total, Fin.cases_zero, r]
    by_cases h : b + total x = a + total y
    · refine ⟨Fin.cases a x, Fin.cases b y, ?_, prepend hh ht⟩
      intro heq
      rw [e, e] at heq
      have both : ∀ a b s t : D, a+s = b+t → b+s = a+t → a = b ∧ s = t := by decide
      obtain ⟨h1,h2⟩ := both _ _ _ _ heq h
      funext i
      refine Fin.cases (hb h1) (fun j => ?_) i
      exact congrFun (he h2) j
    · refine ⟨Fin.cases b x, Fin.cases a y, ?_, prepend ?_ ht⟩
      · intro heq; rw [e, e] at heq; exact (h heq).elim
      · intro f; rw [Bool.xor_comm, hh]

def vAnswers (qs : Query n k) (u : V n) : Bits k := fun i => virtual (qs i) u

theorem forced_injection (qs : Query n k) (g : Bits k → D)
    (ok : ∀ x, g (answers qs x) = total x) (u v : V n) (hv : vAnswers qs u = vAnswers qs v) :
    u = v := by
  obtain ⟨x,y,h,eq⟩ := transport u v
  apply h
  rw [← ok, ← ok]
  apply congrArg g
  funext i
  have hi := eq (qs i)
  have he : virtual (qs i) u = virtual (qs i) v := congrFun hv i
  rw [he, Bool.xor_self] at hi
  exact (by decide : ∀ a b : Bool, (a ^^ b) = false → a = b) _ _ hi

private def quads : (m : Nat) → Nat → V m
  | 0, _ => Fin.elim0
  | m+1, z => Fin.cases ⟨z%4, by omega⟩ (quads m (z/4))

private theorem quads_inj (m a b : Nat) (ha : a < 4^m) (hb : b < 4^m)
    (eq : quads m a = quads m b) : a = b := by
  induction m generalizing a b with
  | zero => simp at ha hb; omega
  | succ m ih =>
    rw [Nat.pow_succ] at ha hb
    have hl := congrArg Fin.val (congrFun eq 0)
    simp only [quads, Fin.cases_zero] at hl
    have ht : quads m (a/4) = quads m (b/4) := by
      funext i; simpa [quads] using congrFun eq i.succ
    have e := ih (a/4) (b/4) (by omega) (by omega) ht
    omega

private def pack : {m : Nat} → Bits m → Nat
  | 0, _ => 0
  | _+1, x => (if x 0 then 1 else 0) + 2 * pack (rest x)

private theorem pack_lt (x : Bits k) : pack x < 2^k := by
  induction k with
  | zero => exact Nat.zero_lt_one
  | succ k ih =>
    rw [pack, Nat.pow_succ]
    have h := ih (rest x)
    split <;> omega

private theorem pack_inj (x y : Bits k) (h : pack x = pack y) : x = y := by
  induction k with
  | zero => funext i; exact Fin.elim0 i
  | succ k ih =>
    rw [pack, pack] at h
    have parts : x 0 = y 0 ∧ pack (rest x) = pack (rest y) := by
      cases hx : x 0 <;> cases hy : y 0 <;> simp [hx, hy] at h ⊢ <;> omega
    funext i
    refine Fin.cases parts.1 (fun j => ?_) i
    exact congrFun (ih _ _ parts.2) j

private theorem count {a b : Nat} (f : Fin a → Fin b) (h : ∀ i j, f i = f j → i = j) : a ≤ b := by
  have nodup (xs : List (Fin a)) (hx : xs.Nodup) : (xs.map f).Nodup := by
    induction xs with
    | nil => simp
    | cons i xs ih =>
      rw [List.nodup_cons] at hx
      rw [List.map_cons, List.nodup_cons]
      refine ⟨?_, ih hx.2⟩
      intro hm
      obtain ⟨j,hj,e⟩ := List.mem_map.mp hm
      exact hx.1 (h j i e ▸ hj)
  have sub : (List.finRange a).map f ⊆ List.finRange b := fun i _ => List.mem_finRange i
  simpa using (nodup _ (List.nodup_finRange a)).length_le_of_subset sub

-- @proof-triple hardened: fixed_lower
theorem fixed_lower (qs : Query n k) (g : Bits k → D) (ok : ∀ x, g (answers qs x) = total x) :
    n+n ≤ k := by
  let code (i : Fin (4^n)) : Fin (2^k) :=
    ⟨pack (vAnswers qs (quads n i.val)), pack_lt _⟩
  have le : 4^n ≤ 2^k := by
    apply count code
    intro i j h
    exact Fin.ext (quads_inj n _ _ i.isLt j.isLt (forced_injection qs g ok _ _
      (pack_inj _ _ (congrArg Fin.val h))))
  rw [show (4:Nat) = 2*2 from rfl, Nat.mul_pow, ← Nat.pow_add] at le
  exact (Nat.pow_le_pow_iff_right (by decide : 1 < 2)).mp le

-- @proof-triple negative: fixed_fails
theorem fixed_fails (h : k < n+n) (qs : Query n k) (g : Bits k → D) :
    ∃ x, g (answers qs x) ≠ total x := by
  apply Classical.byContradiction
  intro bad
  have ok : ∀ x, g (answers qs x) = total x := by
    intro x; exact Classical.byContradiction (fun ne => bad ⟨x, ne⟩)
  have := fixed_lower qs g ok
  omega

/-- The three optima use the same task. No fourth symbol is queried on real inputs. -/
theorem separation (hn : 0 < n) :
    (∀ x : Row n, ternary (fun _ => 1) x = total x) ∧
    (∀ a : D, ¬ ∀ x : Row n, total x = a) ∧
    ((optimal n).depth = n+1 ∧ ∀ x, (optimal n).run x = total x) ∧
    (∀ t : Tree n, (∀ x, t.run x = total x) → n+1 ≤ t.depth) ∧
    (∀ x : Row n, decode (answers (readAll n) x) = total x) ∧
    (∀ m (q : Query n m) (g : Bits m → D), (∀ x, g (answers q x) = total x) → n+n ≤ m) := by
  exact ⟨one_probe, not_constant hn, ⟨optimal_depth n, optimal_correct⟩, adaptive_lower hn,
    read_all_correct, fun _ => fixed_lower⟩

end Sketch

namespace Carry

open TriPlane

private theorem push_bit_zero (b : Bool) (m : Nat) :
    (b.toNat + 2*m).testBit 0 = b := by
  cases b <;> simp [Nat.testBit_zero, Bool.toNat] <;> omega

private theorem push_bit_succ (b : Bool) (m i : Nat) :
    (b.toNat + 2*m).testBit (i+1) = m.testBit i := by
  rw [Nat.testBit_add_one]
  have e : (b.toNat + 2*m) / 2 = m := by cases b <;> simp [Bool.toNat] <;> omega
  rw [e]

private theorem encode_bit (f : Bool → D → Bool) (x : Row n) (p : Bool) (i : Fin n) :
    (encode f x p).testBit i.val = f (phase i.val p) (x i) := by
  induction n generalizing p with
  | zero => exact Fin.elim0 i
  | succ n ih =>
    refine Fin.cases ?_ (fun j => ?_) i
    · exact push_bit_zero _ _
    · change ((f p (x 0)).toNat + 2 * encode f (rest x) (!p)).testBit (j.val+1) = _
      rw [push_bit_succ, ih]
      rfl

private theorem striped_bit (x : TritMod3.BV n) (p : Bool) (i : Fin n) :
    (striped x p).testBit i.val = (x i ^^ phase i.val p) := by
  induction n generalizing p with
  | zero => exact Fin.elim0 i
  | succ n ih =>
    refine Fin.cases ?_ (fun j => ?_) i
    · exact push_bit_zero _ _
    · change ((x 0 ^^ p).toNat + 2 * striped (rest x) (!p)).testBit (j.val+1) = _
      rw [push_bit_succ, ih]
      rfl

private def odd : Word64 := 0xaaaaaaaaaaaaaaaa#64

private theorem odd_spec : ∀ i : Fin 64, odd.getLsbD i.val = phase i.val false := by decide

private def genWord (a b : Word64) : Word64 := ~~~a &&& (b ^^^ odd)

def rustWord (a b : Word64) : Word64 × Bool :=
  let g := genWord a b
  let left := a ||| g
  ((left + g) ^^^ odd, left.uaddOverflow g)

private theorem gen_bit (x : Row 64) (i : Fin 64) :
    (genWord (pack (rail 1 x)) (pack (rail 2 x))).getLsbD i.val = gen (phase i.val false) (x i) := by
  rw [genWord, BitVec.getLsbD_and, BitVec.getLsbD_not, BitVec.getLsbD_xor,
    pack_getLsbD _ _ i.isLt, pack_getLsbD _ _ i.isLt, odd_spec i]
  simp [gen, rail, i.isLt]

private theorem toNat_eq_encode (f : Bool → D → Bool) (x : Row 64) (w : Word64)
    (h : ∀ i : Fin 64, w.getLsbD i.val = f (phase i.val false) (x i))
    (bound : encode f x false < 2^64) : w.toNat = encode f x false := by
  apply Nat.eq_of_testBit_eq
  intro i
  by_cases hi : i < 64
  · rw [← show w.getLsbD i = w.toNat.testBit i from rfl, h ⟨i, hi⟩, encode_bit f x false ⟨i, hi⟩]
  · have hw := w.isLt
    have pow : 2^64 ≤ 2^i := Nat.pow_le_pow_right (by decide) (Nat.le_of_not_gt hi)
    rw [Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le hw pow),
      Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le bound pow)]

private theorem encode_lt (f : Bool → D → Bool) (x : Row n) (p : Bool) :
    encode f x p < 2^n := by
  induction n generalizing p with
  | zero => simp [encode]
  | succ n ih =>
    have upper := ih (rest x) (!p)
    have bit := Bool.toNat_lt (f p (x 0))
    rw [encode, Nat.pow_succ]
    omega

theorem rustWord_refines (x : Row 64) :
    rustWord (pack (rail 1 x)) (pack (rail 2 x)) =
      (pack (transcript x false), last x false) := by
  let a := pack (rail 1 x)
  let b := pack (rail 2 x)
  let g := genWord a b
  have hg : g.toNat = encode gen x false :=
    toNat_eq_encode gen x g (gen_bit x) (encode_lt _ _ _)
  have hl : (a ||| g).toNat = encode lhs x false := by
    apply toNat_eq_encode _ _ _ _ (encode_lt _ _ _)
    intro i
    rw [BitVec.getLsbD_or, gen_bit x i, pack_getLsbD _ _ i.isLt]
    rfl
  obtain ⟨h, hlt, _⟩ := word64 x
  have hs : ((a ||| g) + g).toNat = striped (transcript x false) false := by
    rw [BitVec.toNat_add, hl, hg, h]
    simp [Nat.add_mod, Nat.mod_eq_of_lt hlt]
  apply Prod.ext
  · change ((a ||| g) + g) ^^^ odd = pack (transcript x false)
    apply BitVec.eq_of_getLsbD_eq
    intro i hi
    rw [BitVec.getLsbD_xor, show (((a ||| g) + g).getLsbD i) = (((a ||| g) + g).toNat.testBit i) from rfl,
      hs, striped_bit (transcript x false) false ⟨i, hi⟩, odd_spec ⟨i, hi⟩,
      pack_getLsbD _ _ hi]
    cases phase i false <;> cases transcript x false ⟨i, hi⟩ <;> rfl
  · change (a ||| g).uaddOverflow g = last x false
    unfold BitVec.uaddOverflow
    rw [hl, hg, h]
    cases last x false <;> simp [Bool.toNat] <;> omega

private theorem card_list (x : TritMod3.BV n) : (List.ofFn x).countP id = TritMod3.card x := by
  induction n with
  | zero => rfl
  | succ n ih =>
    rw [List.ofFn_succ, List.countP_cons, TritMod3.card, ih]
    simp [Nat.add_comm]
    rfl

private theorem count_pack (x : TritMod3.BV 64) : WordBits.countOnes (pack x) = TritMod3.card x := by
  rw [← card_list x, ← WordBits.countP_map_range64]
  congr 1
  apply List.ext_getElem
  · simp
  · intro i hi₁ hi₂
    simp only [List.getElem_map, List.getElem_range, List.getElem_ofFn]
    exact pack_getLsbD x i (by simpa using hi₁)

def contribution (a : Word64) (b : Option Word64) : Nat :=
  let result := rustWord a (b.getD 0)
  WordBits.countOnes result.1 + result.2.toNat + 2

theorem contribution_refines (x : Row 64) (b : Option Word64)
    (hb : b.getD 0 = pack (rail 2 x)) :
    contribution (pack (rail 1 x)) b % 3 = (total x).val := by
  unfold contribution
  rw [hb, rustWord_refines]
  change (WordBits.countOnes (pack (transcript x false)) + (last x false).toNat + 2) % 3 = _
  rw [count_pack]
  exact (word64 x).2.2

def padded (xs : List D) (n : Nat) : Row n := fun i => xs[i.val]?.getD 0

def listTotal : List D → D
  | [] => 0
  | a :: xs => a + listTotal xs

private theorem total_zero (n : Nat) : total (m := n) (fun _ => 0) = 0 := by
  induction n with
  | zero => rfl
  | succ n ih => rw [total, show rest (fun _ : Fin (n+1) => (0:D)) = (fun _ : Fin n => 0) from rfl, ih]; rfl

theorem padded_total (xs : List D) (h : xs.length ≤ n) : total (padded xs n) = listTotal xs := by
  induction n generalizing xs with
  | zero =>
    cases xs with
    | nil => rfl
    | cons x xs => simp at h
  | succ n ih =>
    cases xs with
    | nil => exact total_zero _
    | cons x xs =>
      have htail : rest (padded (x :: xs) (n+1)) = padded xs n := by
        funext i; simp [rest, padded]
      rw [total, htail, ih xs (by simpa using h)]
      rfl

abbrev Block := Word64 × Option Word64

def Represents (block : Block) (xs : List D) : Prop :=
  xs.length ≤ 64 ∧ block.1 = pack (rail 1 (padded xs 64)) ∧
    block.2.getD 0 = pack (rail 2 (padded xs 64))

def packedSum (words : List Block) : Nat :=
  (words.map fun w => contribution w.1 w.2).sum

private theorem listTotal_append (xs ys : List D) :
    listTotal (xs ++ ys) = listTotal xs + listTotal ys := by
  have assoc : ∀ a b c : D, (a+b)+c = a+(b+c) := by decide
  induction xs with
  | nil => exact ((by decide : ∀ a : D, 0 + a = a) (listTotal ys)).symm
  | cons x xs ih => simp only [List.cons_append, listTotal, ih, assoc]

def RepresentsAll : List Block → List (List D) → Prop
  | [], [] => True
  | w :: words, xs :: chunks => Represents w xs ∧ RepresentsAll words chunks
  | _, _ => False

theorem packed_refines (words : List Block) (chunks : List (List D))
    (h : RepresentsAll words chunks) :
    packedSum words % 3 = (listTotal chunks.flatten).val := by
  induction words generalizing chunks with
  | nil => cases chunks <;> first | rfl | exact h.elim
  | cons w words ih =>
    cases chunks with
    | nil => exact h.elim
    | cons xs chunks =>
      obtain ⟨⟨hlen, ha, hb⟩, hrest⟩ := h
      have step := contribution_refines (padded xs 64) w.2 hb
      rw [padded_total xs hlen, ← ha] at step
      change (contribution w.1 w.2 + packedSum words) % 3 = (listTotal (xs ++ chunks.flatten)).val
      rw [listTotal_append, Fin.val_add, ← step, ← ih chunks hrest]
      omega

theorem packed_accumulator_bound (words : List Block) : packedSum words ≤ 67 * words.length := by
  induction words with
  | nil => decide
  | cons w words ih =>
    have hc := WordBits.countOnes_le_64 (rustWord w.1 (w.2.getD 0)).1
    have hb := Bool.toNat_lt (rustWord w.1 (w.2.getD 0)).2
    change contribution w.1 w.2 + packedSum words ≤ 67 * (words.length + 1)
    change WordBits.countOnes (rustWord w.1 (w.2.getD 0)).1 +
      (rustWord w.1 (w.2.getD 0)).2.toNat + 2 + packedSum words ≤ _
    omega

theorem bounded_machine_accumulator (words : List Block) (width : Nat)
    (h : 67 * words.length < 2^width) : packedSum words < 2^width :=
  Nat.lt_of_le_of_lt (packed_accumulator_bound words) h

private def rails (xs : List D) : Block :=
  (pack (rail 1 (padded xs 64)), some (pack (rail 2 (padded xs 64))))

theorem blocks_encode (chunks : List (List D)) (h : ∀ xs ∈ chunks, xs.length ≤ 64) :
    RepresentsAll (chunks.map rails) chunks := by
  induction chunks with
  | nil => trivial
  | cons xs chunks ih =>
    exact ⟨⟨h xs (by simp), rfl, rfl⟩, ih (fun ys hy => h ys (by simp [hy]))⟩

theorem clean_padding (xs : List D) (i : Fin 64) (h : xs.length ≤ i.val) :
    (rails xs).1.getLsbD i.val = false ∧
    ((rails xs).2.getD 0).getLsbD i.val = false := by
  change (pack (rail 1 (padded xs 64))).getLsbD i.val = false ∧
    (pack (rail 2 (padded xs 64))).getLsbD i.val = false
  rw [pack_getLsbD _ _ i.isLt, pack_getLsbD _ _ i.isLt]
  simp [rail, padded, List.getElem?_eq_none h]

def packedMod (words : List Block) (acc : Nat := 0) : Nat :=
  words.foldl (fun acc w => (acc + contribution w.1 w.2) % 3) acc

private theorem packedMod_sum (words : List Block) (acc : Nat) :
    packedMod words acc % 3 = (acc + packedSum words) % 3 := by
  induction words generalizing acc with
  | nil => simp [packedMod, packedSum]
  | cons w words ih =>
    change packedMod words ((acc + contribution w.1 w.2) % 3) % 3 = _
    rw [ih]
    change _ = (acc + (contribution w.1 w.2 + packedSum words)) % 3
    omega

theorem packedMod_refines (words : List Block) (chunks : List (List D))
    (h : RepresentsAll words chunks) : packedMod words 0 = (listTotal chunks.flatten).val := by
  have hsum := packedMod_sum words 0
  have bound : packedMod words 0 < 3 := by
    have gen (ws : List Block) (acc : Nat) (ha : acc < 3) : packedMod ws acc < 3 := by
      induction ws generalizing acc with
      | nil => exact ha
      | cons w ws ih => exact ih _ (Nat.mod_lt _ (by decide))
    exact gen _ _ (by decide)
  rw [Nat.mod_eq_of_lt bound, Nat.zero_add, packed_refines words chunks h] at hsum
  exact hsum

theorem machine_step_bound (acc : Nat) (ha : acc < 3) (w : Block) :
    acc + contribution w.1 w.2 < 70 := by
  have hc := WordBits.countOnes_le_64 (rustWord w.1 (w.2.getD 0)).1
  have hb := Bool.toNat_lt (rustWord w.1 (w.2.getD 0)).2
  change acc + (WordBits.countOnes (rustWord w.1 (w.2.getD 0)).1 +
      (rustWord w.1 (w.2.getD 0)).2.toNat + 2) < 70
  omega

def uintWord (a b : UInt64) : UInt64 × Bool :=
  let g := (~~~a) &&& (b ^^^ 0xaaaaaaaaaaaaaaaa)
  let left := a ||| g
  ((left + g) ^^^ 0xaaaaaaaaaaaaaaaa, decide (2^64 ≤ left.toNat + g.toNat))

theorem uintWord_refines (a b : UInt64) :
    (uintWord a b).1.toBitVec = (rustWord a.toBitVec b.toBitVec).1 ∧
    (uintWord a b).2 = (rustWord a.toBitVec b.toBitVec).2 := by
  constructor <;> rfl

end Carry

namespace TwoRound

private def first (x : Row 2) := (x 0 == 1) ^^ (x 1 == 1)
private def second (b : Bool) (x : Row 2) : Bool × Bool :=
  if b then ((x 0 == 2) ^^ (x 1 == 2), false)
  else (x 0 == 2, (x 0 == 1) ^^ (x 1 == 2))
private def decodePair (b : Bool) (answers : Bool × Bool) : D :=
  if b then (if answers.1 then 0 else 1)
  else if answers.2 then (if answers.1 then 1 else 2)
  else if answers.1 then 2 else 0

-- @proof-triple positive: pair_correct
theorem pair_correct (x : Row 2) : decodePair (first x) (second (first x) x) = total x := by
  have h : ∀ a b : D, decodePair ((a == 1) ^^ (b == 1))
      (if (a == 1) ^^ (b == 1) then ((a == 2) ^^ (b == 2), false)
       else (a == 2, (a == 1) ^^ (b == 2))) = a+b := by decide
  simpa [first, second, total, rest] using h (x 0) (x 1)

-- @proof-triple negative: one_round_pair_impossible
theorem one_round_pair_impossible (q : Sketch.Query 2 3) (g : Sketch.Bits 3 → D) :
    ∃ x, g (Sketch.answers q x) ≠ total x := Sketch.fixed_fails (by decide) q g

def pairAt (x : Row (2*k)) (i : Fin k) : Row 2 := fun j => x ⟨2*i.val+j.val, by omega⟩
def round1 (x : Row (2*k)) : Fin k → Bool := fun i => first (pairAt x i)
def round2 (b : Fin k → Bool) (x : Row (2*k)) : Fin k → Bool × Bool :=
  fun i => second (b i) (pairAt x i)
def roundCost (b : Fin k → Bool) : Nat :=
  ((List.ofFn b).map (fun answer => if answer then 1 else 2)).sum + k
private def combine (xs : List D) : D := Carry.listTotal xs

private theorem total_list (x : Row n) : Carry.listTotal (List.ofFn x) = total x := by
  induction n with
  | zero => rfl
  | succ n ih =>
    rw [List.ofFn_succ, Carry.listTotal, total, ← ih]
    rfl

private theorem paired_list (x : Row (2*k)) :
    Carry.listTotal (List.ofFn (fun i : Fin k => total (pairAt x i))) = total x := by
  induction k with
  | zero => rfl
  | succ k ih =>
    let tail : Row (2*k) := fun i => x ⟨i.val+2, by omega⟩
    have htail : rest (rest x) = tail := by funext i; rfl
    have head : total (pairAt x (0 : Fin (k+1))) = x 0 + x 1 := by
      simp [pairAt, total, rest]
    have eq : (fun i : Fin k => total (pairAt x i.succ)) = (fun i => total (pairAt tail i)) := by
      funext i
      congr 1
      funext j
      dsimp [pairAt, tail]
      congr 1
      apply Fin.ext
      simp
      omega
    rw [List.ofFn_succ, Carry.listTotal, head, eq, ih tail]
    change x 0 + x 1 + total tail = _
    rw [total, total, htail]
    exact (by decide : ∀ a b c : D, (a+b)+c = a+(b+c)) _ _ _

-- @proof-triple hardened: two_round_correct
theorem two_round_correct (x : Row (2*k)) :
    combine (List.ofFn (fun i => decodePair (round1 x i) (round2 (round1 x) x i))) = total x := by
  have same : (fun i => decodePair (round1 x i) (round2 (round1 x) x i)) =
      (fun i => total (pairAt x i)) := by funext i; exact pair_correct _
  rw [same]
  exact paired_list x

theorem two_round_cost (b : Fin k → Bool) : roundCost b ≤ 3*k := by
  have h : ((List.ofFn b).map (fun answer => if answer then 1 else 2)).sum ≤ 2*k := by
    induction k with
    | zero => simp
    | succ k ih =>
      rw [List.ofFn_succ, List.map_cons, List.sum_cons]
      have h := ih (fun i => b i.succ)
      cases b 0 <;> simp only [Bool.false_eq_true, ↓reduceIte] <;> omega
  unfold roundCost
  omega

end TwoRound

namespace Randomized

def shift (x y : Row n) : Row n := fun i => x i + y i

private theorem total_shift (x y : Row n) : total (shift x y) = total x + total y := by
  have rearrange : ∀ a b c d : D, (a+b)+(c+d) = (a+c)+(b+d) := by decide
  induction n with
  | zero => rfl
  | succ n ih =>
    have tail : rest (shift x y) = shift (rest x) (rest y) := rfl
    rw [total, total, total, tail, ih]
    exact rearrange _ _ _ _

private theorem mass_shift (x : Row n) (f : Row n → Int) :
    mass (unitW n) (fun y => f (shift x y)) = mass (unitW n) f := by
  induction n with
  | zero =>
    have empty : shift x (Fin.elim0 : Row 0) = Fin.elim0 := by funext i; exact Fin.elim0 i
    change f (shift x Fin.elim0) = f Fin.elim0
    rw [empty]
  | succ n ih =>
    have eq (a : D) (y : Row n) : shift x (Fin.cases a y) =
        Fin.cases (x 0 + a) (shift (rest x) y) := by
      funext i
      refine Fin.cases ?_ (fun j => ?_) i <;> simp [shift, rest]
    simp only [mass, show rest (unitW (n+1)) = unitW n from rfl, unitW, Int.one_mul,
      eq 0, eq 1, eq 2]
    have part (a : D) := ih (rest x) (fun y => f (Fin.cases a y))
    rw [part, part, part]
    have cycle (d : D) (g : D → Int) : g (d+0) + g (d+1) + g (d+2) = g 0 + g 1 + g 2 := by
      have three : ∀ d : D, d = 0 ∨ d = 1 ∨ d = 2 := by decide
      rcases three d with rfl | rfl | rfl <;> simp <;> omega
    exact cycle (x 0) (fun a => mass (unitW n) (fun y => f (Fin.cases a y)))

def translated (y : Row n) : Tree n → Tree n
  | .leaf a => .leaf (a - total y)
  | .ask q l r => .ask (fun i a => q i (a + y i)) (translated y l) (translated y r)

private theorem dot_shift (q : Mask n) (x y : Row n) :
    dot (fun i a => q i (a + y i)) x = dot q (shift x y) := by
  induction n with
  | zero => rfl
  | succ n ih =>
    rw [dot, dot]
    congr 1
    exact ih _ _ _

theorem translated_correct (t : Tree n) (x y : Row n) :
    (translated y t).run x = t.run (shift x y) - total y := by
  induction t with
  | leaf => rfl
  | ask q l r ihl ihr =>
    rw [translated, Tree.run, Tree.run, dot_shift]
    split <;> assumption

theorem translated_depth (t : Tree n) (y : Row n) : (translated y t).depth = t.depth := by
  induction t with
  | leaf => rfl
  | ask q l r ihl ihr => simp [translated, Tree.depth, ihl, ihr]

theorem uniform_seed_hits (t : Tree n) (x : Row n) :
    mass (unitW n) (fun y => if (translated y t).run x = total x then 1 else 0) = hits t := by
  have eq (y : Row n) : ((translated y t).run x = total x) ↔
      t.run (shift x y) = total (shift x y) := by
    rw [translated_correct, total_shift]
    exact (by decide : ∀ a b c : D, (a-b=c) ↔ (a=c+b)) _ _ _
  simp only [eq]
  exact mass_shift x (fun y => if t.run y = total y then 1 else 0)

end Randomized
end TritFormal.TritParity
