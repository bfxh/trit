/-
trit-formal / TriPlaneBool.lean

**二值解包层**：对应 `crates/trit-core/src/bulk.rs` 的
`TriVec::is_binary` / `TriVec::to_bools`。

Rust 的 `is_binary` 先看 `unknowns` 是否为 `None`，再逐字检查全零；
`to_bools` 仅在二值时按 `len` 逐位取 `get(i).is_true()`，否则返回 `None`。
Lean 的 `Packed.isBinary` 是 `∀ i, unknowns i = false`，在 `Nat → Bool`
平面上不可直接判定；本文件先用有限 `range len` 定义可计算版本 `isBinaryB`：

- `isBinaryB v = (List.range v.len).all (fun i => !v.unknowns i)`；
- `isBinaryB_iff`：`isBinaryB v = true ↔ isBinary v`（尾部 padding 补齐）；
- `boolList v`：按 `len` 逐位取 `get i == .True`；
- `toBools v`：二值返回 `some (boolList v)`，否则 `none`。

已证长度、逐位读出与 `isSome` 等价，并补 `from_bools` 的反打包与
`to_bools` / `from_bools` 往返、`from_ternary` 三值打包与无 `Unknown`
时的解包。另补 `count_unknowns` 的有限计数、“零未知 = 二值”以及 `set` 的
计数加减。边界：仍用
`List Bool` / `List Ternary` 抽象 `Vec<bool>` / `Vec<Ternary>`，不建模堆分配；
`is_binary` 只看 `len` 个有效位，等价于 Rust 对规范化 `words` 的逐字全零检查
（padding 已由 `Packed` 不变式保证）。
-/

import Init.Data.List.Nat.Count
import Init.Data.List.OfFn
import Init.Data.List.Nat.Range
import Init.Data.List.Count
import TritFormal.TriPlaneSet
import Init.Omega

namespace TriPlane
namespace Packed

/-- 可计算的二值判定：只扫 `len` 个有效位。 -/
def isBinaryB (v : Packed) : Bool :=
  (List.range v.len).all (fun i => !v.unknowns i)

/-- `isBinaryB` 与命题版 `isBinary` 等价；`len` 之后由 padding 补齐。 -/
theorem isBinaryB_iff (v : Packed) : isBinaryB v = true ↔ isBinary v := by
  rw [isBinaryB, List.all_eq_true]
  constructor
  · intro h i
    by_cases hi : i < v.len
    · have hb := h i (by simpa [List.mem_range] using hi)
      simpa using hb
    · exact v.unknowns_padded i (Nat.le_of_not_lt hi)
  · intro h i hi
    simpa using h i

/-- 二值解包结果：按 `len` 逐位取 `get i == .True`。 -/
def boolList (v : Packed) : List Bool :=
  List.ofFn (fun i : Fin v.len => v.get i.val == .True)

/-- 对应 `TriVec::to_bools`：二值返回 `some`，含 `Unknown` 返回 `none`。 -/
def toBools (v : Packed) : Option (List Bool) :=
  if isBinaryB v then some (boolList v) else none

/-! ## 基本分支 -/

/-- 可计算判定为假时，`toBools` 返回 `none`。 -/
theorem toBools_none (v : Packed) (h : isBinaryB v = false) :
    toBools v = none := by
  simp [toBools, h]

/-- 可计算判定为真时，`toBools` 返回 `boolList`。 -/
theorem toBools_some (v : Packed) (h : isBinaryB v = true) :
    toBools v = some (boolList v) := by
  simp [toBools, h]

/-- `to_bools` 的结果长度等于向量长度。 -/
theorem toBools_length (v : Packed) (h : isBinaryB v = true) :
    (toBools v).map List.length = some v.len := by
  simp [toBools_some v h, boolList, List.length_ofFn]

/-! ## 逐位读出 -/

/-- 第 `i` 个 bool 的 `getElem?` 形式。 -/
theorem boolList_getElem? (v : Packed) (i : Nat) (hi : i < v.len) :
    (boolList v)[i]? = some (v.get i == .True) := by
  simp [boolList, hi]

/-- 第 `i` 个 bool 的 `getD` 形式。 -/
theorem boolList_getD (v : Packed) (i : Nat) (hi : i < v.len) :
    (boolList v).getD i false = (v.get i == .True) := by
  rw [List.getD_eq_getElem?_getD]
  simp [boolList_getElem? v i hi]

/-- `to_bools` 的第 `i` 位就是 `get i == .True`。 -/
theorem toBools_getD (v : Packed) (h : isBinaryB v = true)
    (i : Nat) (hi : i < v.len) :
    (toBools v).map (fun bs => bs.getD i false) = some (v.get i == .True) := by
  rw [toBools, ite_eq_left h]
  simp [Option.map, List.getD_eq_getElem?_getD, boolList_getElem? v i hi]

/-- `toBools` 有值恰好等价于向量二值。 -/
theorem toBools_isSome_iff (v : Packed) :
    (toBools v).isSome ↔ isBinary v := by
  by_cases h : isBinaryB v = true
  · have ht := toBools_some v h
    have hb : isBinary v := (isBinaryB_iff v).mp h
    simp [ht, hb]
  · have hf : isBinaryB v = false := by simpa using h
    have hn := toBools_none v hf
    have hnb : ¬ isBinary v := by
      intro hb
      have ht : isBinaryB v = true := (isBinaryB_iff v).mpr hb
      rw [hf] at ht
      contradiction
    simp [hn, hnb]

/-! ## 反打包 `from_bools` -/

/-- 对应 `TriVec::from_bools`：只置 `ones`，`unknowns` 全 `false`，长度取切片长度。 -/
def ofBools (bits : List Bool) : Packed where
  len := bits.length
  ones := fun i => if h : i < bits.length then bits[i] else false
  unknowns := fun _ => false
  ones_padded := by
    intro i hi
    have hlt : ¬ i < bits.length := Nat.not_lt_of_ge hi
    simp [hlt]
  unknowns_padded := by intro _ _; rfl

/-- 反打包后每个有效位都可以读回。 -/
theorem get_ofBools (bits : List Bool) (i : Nat) (hi : i < bits.length) :
    (ofBools bits).get i = if bits[i] then .True else .False := by
  simp [ofBools, get, hi]

/-- 反打包结果一定是二值向量。 -/
theorem isBinary_ofBools (bits : List Bool) : isBinary (ofBools bits) := by
  intro i
  rfl

/-- 反打包结果的可计算判定为真。 -/
theorem isBinaryB_ofBools (bits : List Bool) : isBinaryB (ofBools bits) = true := by
  simp [isBinaryB, ofBools]

/-- 反打包再解包，逐位回到原 `Bool` 列表。 -/
theorem boolList_ofBools (bits : List Bool) : boolList (ofBools bits) = bits := by
  apply List.ext_getElem?
  intro i
  by_cases hi : i < bits.length
  · cases hb : bits[i] <;> simp [boolList, ofBools, get, hi, hb]
  · have hlen : bits.length ≤ i := Nat.le_of_not_lt hi
    simp [boolList, ofBools, hlen]

/-- 对应 Rust 单测 `to_bools().unwrap() == bits`：`from_bools` / `to_bools` 往返。 -/
theorem toBools_ofBools (bits : List Bool) : toBools (ofBools bits) = some bits := by
  rw [toBools_some _ (isBinaryB_ofBools bits), boolList_ofBools]

/-- 二值向量解包后再反打包，逐位读出不变（结构可观察等价）。 -/
theorem get_ofBools_boolList (v : Packed) (h : isBinaryB v = true)
    (i : Nat) (hi : i < v.len) :
    (ofBools (boolList v)).get i = v.get i := by
  have hlen : i < (boolList v).length := by simpa [boolList] using hi
  rw [get_ofBools (boolList v) i hlen]
  have hbit : (boolList v)[i] = (v.get i == .True) := by
    have hval := boolList_getElem? v i hi
    rw [List.getElem?_eq_getElem hlen] at hval
    exact Option.some.inj hval
  rw [hbit]
  cases hg : v.get i with
  | True => simp
  | False => simp
  | Unknown =>
      have hb : isBinary v := (isBinaryB_iff v).mp h
      have hu : v.unknowns i = false := hb i
      have ht : v.unknowns i = true := by
        cases hu' : v.unknowns i with
        | false =>
            cases ho : v.ones i <;> simp [get, hu', ho] at hg
        | true => rfl
      rw [hu] at ht
      contradiction

/-! ## 三值打包 `from_ternary` -/

/-- 对应 `TriVec::from_ternary`：按标量列表逐位置 `ones` / `unknowns`。 -/
def ofTernary (values : List Ternary) : Packed :=
  ofVec (fun i : Fin values.length => values[i.val])

/-- 三值打包后的第 `i` 位仍读出原标量。 -/
theorem get_ofTernary (values : List Ternary) (i : Nat) (hi : i < values.length) :
    (ofTernary values).get i = values[i] := by
  rw [ofTernary, get_ofVec _ i hi]

/-- 不含 `Unknown` 的标量列表打包后是二值向量。 -/
theorem isBinary_ofTernary (values : List Ternary)
    (h : ∀ t ∈ values, t ≠ .Unknown) : isBinary (ofTernary values) := by
  intro i
  by_cases hi : i < values.length
  · have hmem : values[i] ∈ values := List.getElem_mem hi
    have hne : values[i] ≠ .Unknown := h values[i] hmem
    have hun : (ofTernary values).unknowns i = false := by
      simp [ofTernary, ofVec, laneUnknowns, hi]
      cases hv : values[i] <;> simp [hv] at hne ⊢
    exact hun
  · have hge : values.length ≤ i := Nat.le_of_not_lt hi
    exact (ofTernary values).unknowns_padded i hge

/-- 不含 `Unknown` 时 `isBinaryB` 判定为真。 -/
theorem isBinaryB_ofTernary (values : List Ternary)
    (h : ∀ t ∈ values, t ≠ .Unknown) : isBinaryB (ofTernary values) = true :=
  (isBinaryB_iff _).mpr (isBinary_ofTernary values h)

/-- 三值打包再解包，逐位得到 `t == True`。 -/
theorem boolList_ofTernary (values : List Ternary) :
    boolList (ofTernary values) = values.map (fun t => t == .True) := by
  apply List.ext_getElem?
  intro i
  by_cases hi : i < values.length
  · have h1 : i < (boolList (ofTernary values)).length := by
      simp [boolList, ofTernary, hi]
    rw [List.getElem?_eq_getElem h1, List.getElem?_map, List.getElem?_eq_getElem hi]
    have hg := get_ofTernary values i hi
    simp [boolList, hg]
  · have hge : values.length ≤ i := Nat.le_of_not_lt hi
    have h1 : (boolList (ofTernary values)).length ≤ i := by
      simp [boolList, ofTernary, hge]
    rw [List.getElem?_eq_none h1]
    simp [List.getElem?_map, List.getElem?_eq_none hge]

/-- 对应 `from_ternary` 后 `to_bools`：无 `Unknown` 时解包为逐位 `t == True`。 -/
theorem toBools_ofTernary (values : List Ternary)
    (h : ∀ t ∈ values, t ≠ .Unknown) :
    toBools (ofTernary values) = some (values.map (fun t => t == .True)) := by
  rw [toBools_some _ (isBinaryB_ofTernary values h), boolList_ofTernary]

/-! ## `count_unknowns` -/

/-- 有效位中 `Unknown` 的个数：对应 `TriVec::count_unknowns` 的有效位计数。 -/
def countUnknowns (v : Packed) : Nat :=
  (List.range v.len).countP v.unknowns

/-- 未知计数为 0 恰好等价于二值向量。 -/
theorem countUnknowns_eq_zero_iff (v : Packed) :
    countUnknowns v = 0 ↔ isBinary v := by
  rw [countUnknowns, List.countP_eq_zero]
  constructor
  · intro h i
    by_cases hi : i < v.len
    · have hmem : i ∈ List.range v.len := by simpa [List.mem_range] using hi
      have hz := h i hmem
      simpa using hz
    · exact v.unknowns_padded i (Nat.le_of_not_lt hi)
  · intro h i hi
    have hlt : i < v.len := by simpa [List.mem_range] using hi
    simp [h i]

/-- `from_bools` 的结果没有未知位。 -/
theorem countUnknowns_ofBools (bits : List Bool) : countUnknowns (ofBools bits) = 0 := by
  rw [countUnknowns_eq_zero_iff]
  exact isBinary_ofBools bits

/-- 全 `Unknown` 向量的未知计数等于长度。 -/
theorem countUnknowns_constant_unknown (n : Nat) :
    countUnknowns (constant n .Unknown) = n := by
  simp only [countUnknowns, constant]
  have h : List.countP (fun i => active n i) (List.range n) = (List.range n).length := by
    rw [List.countP_eq_length]
    intro i hi
    simp [active, List.mem_range.mp hi]
  simpa [List.length_range] using h

/-- 全 `True` 向量的未知计数为 0。 -/
theorem countUnknowns_constant_true (n : Nat) :
    countUnknowns (constant n .True) = 0 := by
  simp [countUnknowns, constant]

/-- 全 `False` 向量的未知计数为 0。 -/
theorem countUnknowns_constant_false (n : Nat) :
    countUnknowns (constant n .False) = 0 := by
  simp [countUnknowns, constant]

/-! ## `count_unknowns` 与 `set` 的联动 -/

/-- 把 `range n` 上的谓词在单个下标 `i` 改成常量 `b`，等价于在布尔列表上 `set`。 -/
theorem map_range_update (p : Nat → Bool) (n i : Nat) (hi : i < n) (b : Bool) :
    List.map (fun j => if j = i then b else p j) (List.range n)
      = (List.map p (List.range n)).set i b := by
  apply List.ext_getElem?
  intro j
  by_cases hj : j < n
  · by_cases hji : i = j
    · subst j
      have hsome : (List.range n)[i]? = some i := by
        rw [List.getElem?_eq_getElem (by simpa using hi)]
        simp
      simp [List.getElem?_set, hsome, List.length_map]
      omega
    · have hji' : j ≠ i := fun h => hji h.symm
      have hsome : (List.range n)[j]? = some j := by
        rw [List.getElem?_eq_getElem (by simpa using hj)]
        simp
      simp [List.getElem?_map, hsome, hji, hji']
  · have hnone : (List.range n)[j]? = none :=
      List.getElem?_eq_none (by simpa using Nat.le_of_not_lt hj)
    have hne : ¬ i = j := by omega
    simp [List.getElem?_map, hnone, hne]

/-- `countP` 在 `range n` 上单点改值的增量公式。 -/
theorem countP_range_update (p : Nat → Bool) (n i : Nat) (hi : i < n) (b : Bool) :
    (List.range n).countP (fun j => if j = i then b else p j)
      = (List.range n).countP p - (if p i then 1 else 0) + (if b then 1 else 0) := by
  have hmap := map_range_update p n i hi b
  have hq : (List.map (fun j => if j = i then b else p j) (List.range n)).countP id =
      (List.range n).countP (fun j => if j = i then b else p j) := by
    rw [List.countP_map]
    simp
  have hp : (List.map p (List.range n)).countP id = (List.range n).countP p := by
    rw [List.countP_map]
    simp
  rw [← hq, hmap, List.countP_set (by simpa using hi), hp]
  simp [List.getElem_map]

/-- `set` 对未知计数的通式：本位从 `v.unknowns i` 变成 `laneUnknowns x`。 -/
theorem countUnknowns_set (v : Packed) (i : Nat) (hi : i < v.len) (x : Ternary) :
    countUnknowns (set v i hi x) =
      countUnknowns v - (if v.unknowns i then 1 else 0) +
        (if laneUnknowns x then 1 else 0) := by
  unfold countUnknowns
  change (List.range v.len).countP
      (fun j => if j = i then laneUnknowns x else v.unknowns j) =
    (List.range v.len).countP v.unknowns - (if v.unknowns i then 1 else 0) +
      (if laneUnknowns x then 1 else 0)
  rw [countP_range_update v.unknowns v.len i hi (laneUnknowns x)]

/-- 本位本来未知时，未知计数必为正。 -/
theorem countUnknowns_pos_of_unknown (v : Packed) (i : Nat) (hi : i < v.len)
    (h : v.unknowns i = true) : 0 < countUnknowns v := by
  rw [countUnknowns, List.countP_pos_iff]
  exact ⟨i, by simpa [List.mem_range] using hi, by simp [h]⟩

/-- 本位原为已知，写 `Unknown` 后计数加一。 -/
theorem countUnknowns_set_unknown_of_false (v : Packed) (i : Nat) (hi : i < v.len)
    (h : v.unknowns i = false) :
    countUnknowns (set v i hi .Unknown) = countUnknowns v + 1 := by
  rw [countUnknowns_set]
  simp [h, laneUnknowns]

/-- 本位本来未知，再写 `Unknown` 计数不变。 -/
theorem countUnknowns_set_unknown_of_true (v : Packed) (i : Nat) (hi : i < v.len)
    (h : v.unknowns i = true) :
    countUnknowns (set v i hi .Unknown) = countUnknowns v := by
  have hpos := countUnknowns_pos_of_unknown v i hi h
  rw [countUnknowns_set]
  simp [h, laneUnknowns]
  omega

/-- 已知值的 `laneUnknowns` 为 `false`。 -/
theorem laneUnknowns_known (x : Ternary) (hx : x ≠ .Unknown) :
    laneUnknowns x = false := by
  cases x <;> simp [laneUnknowns] at *

/-- 本位原为已知，写已知值后计数不变。 -/
theorem countUnknowns_set_known_of_false (v : Packed) (i : Nat) (hi : i < v.len)
    (x : Ternary) (hx : x ≠ .Unknown) (h : v.unknowns i = false) :
    countUnknowns (set v i hi x) = countUnknowns v := by
  rw [countUnknowns_set]
  simp [h, laneUnknowns_known x hx]

/-- 本位本来未知，写已知值后计数减一。 -/
theorem countUnknowns_set_known_of_true (v : Packed) (i : Nat) (hi : i < v.len)
    (x : Ternary) (hx : x ≠ .Unknown) (h : v.unknowns i = true) :
    countUnknowns (set v i hi x) = countUnknowns v - 1 := by
  rw [countUnknowns_set]
  simp [h, laneUnknowns_known x hx]

/-! ## 示例 -/

/-- 3 位全真向量解包为长度 3。 -/
example : (toBools (Packed.constant 3 .True)).map List.length = some 3 := by
  native_decide

/-- 含 `Unknown` 的向量解包为 `none`。 -/
example : (toBools (Packed.constant 3 .Unknown)).map List.length = none := by
  native_decide

/-- `from_bools` / `to_bools` 在三位混合样例上往返。 -/
example : toBools (ofBools [true, false, true]) = some [true, false, true] := by
  native_decide

/-- 三位全 `Unknown` 的未知计数为 3。 -/
example : countUnknowns (Packed.constant 3 .Unknown) = 3 := by
  native_decide

/-- 三位全 `True` 的未知计数为 0。 -/
example : countUnknowns (Packed.constant 3 .True) = 0 := by
  native_decide

/-- 三位二值向量写一个 `Unknown` 后计数为 1。 -/
example : countUnknowns (set (Packed.constant 3 .False) 0 (by decide) .Unknown) = 1 := by
  native_decide

/-- 把唯一的 `Unknown` 写回已知值后计数回到 0。 -/
example :
    countUnknowns (set (set (Packed.constant 3 .False) 0 (by decide) .Unknown)
      0 (by decide) .True) = 0 := by
  native_decide

/-- 三值打包后逐位读出原标量。 -/
example : (ofTernary [Ternary.True, Ternary.Unknown]).get 1 = Ternary.Unknown := by
  native_decide

/-- 无 `Unknown` 的三值列表解包为 `t == True`。 -/
example : toBools (ofTernary [Ternary.True, Ternary.False]) = some [true, false] := by
  native_decide

end Packed
end TriPlane

-- @proof-triple positive: countUnknowns_eq_zero_iff
-- @proof-triple negative: laneUnknowns_known
-- @proof-triple hardened: isBinaryB_iff
