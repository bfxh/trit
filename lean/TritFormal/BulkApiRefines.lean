/-
trit-formal / BulkApiRefines.lean

**`TriVec` 构造、单点读写与字视图的隔离 refinement 契约**（对应
`crates/trit-core/src/bulk.rs` 的 `try_from_binary` / `from_bools` /
`from_ternary` / `try_get` / `try_set` / `try_word`）。

证明把 `TriPlaneBinary`（构造与字数错误）、`TriPlaneBool`（布尔/三值打包）、
`TriPlaneAccess`（越界与 lane 视图）、`TriPlaneSet`（单点写入与 frame）
的既有模型定理统一收束到 `Spec/BulkApiSpec.lean` 的六个契约；主定理
`bulkApi_refines` 对任意输入同时给出六项结果。

边界：`Packed` 是 `TriVec` 的位平面语义模型；不重复 `HeapVec` 的 `Vec`
容量/扩容分配细节，也不建模 panic 入口（`from_binary` / `get` / `set` /
`word` 的 panic 都只是对已有 `try_*` 结果的 `unwrap`）。
-/
import TritFormal.Spec.BulkApiSpec

namespace TritFormal
namespace BulkApiRefines

open TriPlane
open BulkApiSpec

/-- `try_from_binary` refinement：错误精确、长度/逐位/尾部清零保持。 -/
theorem fromBinary_refines (ws : List Word) (len : Nat) :
    FromBinaryRefines ws len (tryFromBinary ws len) := by
  by_cases h : wordCount len ≤ ws.length
  · have hres : tryFromBinary ws len = .ok (ofWords ws len h) :=
      tryFromBinary_ok ws len h
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · constructor
      · intro _; exact h
      · intro _; exact ⟨ofWords ws len h, hres⟩
    · intro hshort; omega
    · intro v hv
      rw [hres] at hv
      injection hv with hv
      subst hv
      rfl
    · intro v hv i hi
      rw [hres] at hv
      injection hv with hv
      subst hv
      exact get_ofWords ws len h i hi
    · intro v hv i hi
      rw [hres] at hv
      injection hv with hv
      subst hv
      exact get_ofWords_padded ws len h i hi
  · have hshort : ws.length < wordCount len := by omega
    have hres : tryFromBinary ws len =
        .error (.planeTooSmall len (wordCount len) ws.length) :=
      tryFromBinary_too_small ws len hshort
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · constructor
      · rintro ⟨v, hv⟩
        rw [hres] at hv
        cases hv
      · intro hle
        exact absurd hle h
    · intro _
      exact hres
    · intro v hv
      rw [hres] at hv
      cases hv
    · intro v hv
      rw [hres] at hv
      cases hv
    · intro v hv
      rw [hres] at hv
      cases hv

/-- `from_bools` refinement：长度、逐位值、尾部清零、二值性与往返。 -/
theorem fromBools_refines (bits : List Bool) :
    FromBoolsRefines bits (Packed.ofBools bits) := by
  constructor
  · rfl
  · intro i hi
    rw [Packed.get_ofBools bits i hi]
    simp [List.getD_eq_getElem?_getD, hi]
  · intro i hi
    exact Packed.get_of_padded (Packed.ofBools bits) hi
  · exact Packed.isBinary_ofBools bits
  · exact Packed.toBools_ofBools bits

/-- `from_ternary` refinement：逐位值保持，无 `Unknown` 时二值且可解包。 -/
theorem fromTernary_refines (values : List Ternary) :
    FromTernaryRefines values (Packed.ofTernary values) := by
  constructor
  · rfl
  · intro i hi
    rw [Packed.get_ofTernary values i hi]
    simp [List.getD_eq_getElem?_getD, hi]
  · intro i hi
    exact Packed.get_of_padded (Packed.ofTernary values) hi
  · intro h
    exact Packed.isBinary_ofTernary values h
  · intro h
    exact Packed.toBools_ofTernary values h

/-- `try_get` refinement：越界错误精确，成功值等于 `get`。 -/
theorem tryGet_refines (v : Packed) (i : Nat) :
    TryGetRefines v i (tryGet v i) := by
  by_cases h : i < v.len
  · have hres : tryGet v i = .ok (v.get i) := tryGet_ok v i h
    refine ⟨?_, ?_, ?_⟩
    · constructor
      · intro _
        exact h
      · intro _
        exact ⟨v.get i, hres⟩
    · intro x hx
      rw [hres] at hx
      injection hx with hx
      exact hx.symm
    · intro hge
      omega
  · have hge : v.len ≤ i := by omega
    have hres : tryGet v i = .error (.indexOutOfRange i v.len) :=
      tryGet_out_of_range v i hge
    refine ⟨?_, ?_, ?_⟩
    · constructor
      · rintro ⟨x, hx⟩
        rw [hres] at hx
        cases hx
      · intro hlt
        exact absurd hlt h
    · intro x hx
      rw [hres] at hx
      cases hx
    · intro _
      exact hres

/-- `try_set` refinement：越界错误精确，写后读、frame 与长度保持。 -/
theorem trySet_refines (v : Packed) (i : Nat) (x : Ternary) :
    TrySetRefines v i x (trySet v i x) := by
  by_cases h : i < v.len
  · have hres : trySet v i x = .ok (Packed.set v i h x) :=
      trySet_ok v i x h
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    · constructor
      · intro _
        exact h
      · intro _
        exact ⟨Packed.set v i h x, hres⟩
    · intro v' hv
      rw [hres] at hv
      injection hv with hv
      subst hv
      exact ⟨h, rfl⟩
    · intro v' hv
      rw [hres] at hv
      injection hv with hv
      subst hv
      exact Packed.set_len v i h x
    · intro v' hv
      rw [hres] at hv
      injection hv with hv
      subst hv
      exact Packed.get_set_self v i h x
    · intro v' hv j hj
      rw [hres] at hv
      injection hv with hv
      subst hv
      exact Packed.get_set_other v i j h x hj
    · intro hge
      omega
  · have hge : v.len ≤ i := by omega
    have hres : trySet v i x = .error (.indexOutOfRange i v.len) :=
      trySet_out_of_range v i x hge
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    · constructor
      · rintro ⟨v', hv⟩
        rw [hres] at hv
        cases hv
      · intro hlt
        exact absurd hlt h
    · intro v' hv
      rw [hres] at hv
      cases hv
    · intro v' hv
      rw [hres] at hv
      cases hv
    · intro v' hv
      rw [hres] at hv
      cases hv
    · intro v' hv
      rw [hres] at hv
      cases hv
    · intro _
      exact hres

/-- `try_word` refinement：越界错误精确，lane 读出等于全局位读出。 -/
theorem tryWord_refines (v : Packed) (w : Nat) :
    TryWordRefines v w (tryWord v w) := by
  by_cases h : w < wordCount v.len
  · have hres : tryWord v w = .ok (wordAt v w h) := tryWord_ok v w h
    refine ⟨?_, ?_, ?_⟩
    · constructor
      · intro _
        exact h
      · intro _
        exact ⟨wordAt v w h, hres⟩
    · intro s j hs
      rw [hres] at hs
      injection hs with hs
      subst hs
      exact lane_get v w h j
    · intro hge
      omega
  · have hge : wordCount v.len ≤ w := by omega
    have hres : tryWord v w = .error (.wordOutOfRange w (wordCount v.len)) :=
      tryWord_out_of_range v w hge
    refine ⟨?_, ?_, ?_⟩
    · constructor
      · rintro ⟨s, hs⟩
        rw [hres] at hs
        cases hs
      · intro hlt
        exact absurd hlt h
    · intro s j hs
      rw [hres] at hs
      cases hs
    · intro _
      exact hres

/-- **API 总 refinement**：六个构造/单点/字视图契约同时成立。 -/
theorem bulkApi_refines :
    (∀ ws len, FromBinaryRefines ws len (tryFromBinary ws len)) ∧
    (∀ bits, FromBoolsRefines bits (Packed.ofBools bits)) ∧
    (∀ values, FromTernaryRefines values (Packed.ofTernary values)) ∧
    (∀ v i, TryGetRefines v i (tryGet v i)) ∧
    (∀ v i x, TrySetRefines v i x (trySet v i x)) ∧
    (∀ v w, TryWordRefines v w (tryWord v w)) :=
  ⟨fromBinary_refines, fromBools_refines, fromTernary_refines,
    tryGet_refines, trySet_refines, tryWord_refines⟩

/-- 正例锚点：`from_bools` 再 `to_bools` 原样往返。 -/
theorem bulkApi_positive :
    (Packed.ofBools [true, false]).toBools = some [true, false] := by
  decide

/-- 反例锚点：字数不足时 `try_from_binary` 不可能返回成功。 -/
theorem bulkApi_negative :
    ¬ ∃ v, tryFromBinary [] 1 = .ok v := by
  intro h
  have hle := (fromBinary_refines [] 1).ok_iff.mp h
  simp [wordCount] at hle

end BulkApiRefines
end TritFormal

-- @proof-triple positive: bulkApi_positive
-- @proof-triple negative: bulkApi_negative
-- @proof-triple hardened: bulkApi_refines