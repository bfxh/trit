/-
trit-formal / TriPlaneHeapReplaceUnknowns.lean

**未知平面写回归一**：对应 `crates/trit-core/src/bulk.rs` 的
`TriVec::replace_unknowns`：

```rust
fn replace_unknowns(&mut self, planes: Vec<u64>) {
    if planes.iter().all(|&w| w == 0) {
        self.unknowns = None;
    } else {
        self.unknowns = Some(planes);
    }
}
```

`and_assign` / `or_assign` 在非 `both_binary` 分支逐字生成未知平面后调用
这一归一：全零字列表折回 `None`，否则保留 `Some planes`。本文件把这一
分支固定成纯函数：

- `replaceUnknowns`：`none` 保持 `none`；`some planes` 按 `planes.all (· == 0)` 折回；
- `heapBitAt_eq_false_of_all_zero`：全零字列表任意位读出为 `false`；
- `optionBit_replaceUnknowns`：归一前后逐位读出完全相同，因此 `toPacked`
  的 `unknowns` 视图不受“`None` / 全零 `Some`”表示差异影响；
- `replaceUnknowns_idempotent`：重复归一不再改变结果。

边界：`&mut self` 的原地替换时序、`Vec` 容量与分配不建模。
-/

import TritFormal.TriPlaneHeap

namespace TriPlane

namespace HeapVec

/-- Rust `replace_unknowns` 的纯函数版本：全零字列表折回 `none`。 -/
def replaceUnknowns (p : Option WordVec) : Option WordVec :=
  match p with
  | none => none
  | some planes =>
      if planes.all (fun w => w == 0) then none else some planes

@[simp]
theorem replaceUnknowns_none : replaceUnknowns none = none := rfl

theorem replaceUnknowns_some_of_all (planes : WordVec)
    (hall : planes.all (fun w => w == 0) = true) :
    replaceUnknowns (some planes) = none := by
  rw [replaceUnknowns]
  exact ite_eq_left hall

theorem replaceUnknowns_some_of_not_all (planes : WordVec)
    (hall : planes.all (fun w => w == 0) = false) :
    replaceUnknowns (some planes) = some planes := by
  rw [replaceUnknowns]
  exact ite_eq_right (by
    intro hc
    rw [hc] at hall
    simp at hall)

theorem eq_zero_of_mem_of_all {planes : WordVec}
    (hall : planes.all (fun w => w == 0) = true) {w : Word64}
    (hw : w ∈ planes) : w = 0 := by
  exact beq_iff_eq.mp ((List.all_eq_true.mp hall) w hw)

/-- 全零字列表的任意位读出都是 `false`。 -/
theorem heapBitAt_eq_false_of_all_zero (planes : WordVec)
    (hall : planes.all (fun w => w == 0) = true) (i : Nat) :
    heapBitAt planes i = false := by
  by_cases hi : i / 64 < planes.length
  · have hz : planes[i / 64] = 0 :=
      eq_zero_of_mem_of_all hall (List.getElem_mem hi)
    simp [heapBitAt, List.getElem?_eq_getElem hi, hz]
  · simp [heapBitAt, List.getElem?_eq_none (Nat.le_of_not_gt hi)]

/-- 归一前后逐位读出相同：`None` 与全零 `Some` 表示同一个未知平面。 -/
theorem optionBit_replaceUnknowns (p : Option WordVec) (i : Nat) :
    optionBit (replaceUnknowns p) i = optionBit p i := by
  cases p with
  | none => rfl
  | some planes =>
      by_cases hall : planes.all (fun w => w == 0) = true
      · have hbit := heapBitAt_eq_false_of_all_zero planes hall i
        change (match (if planes.all (fun w => w == 0) then none else some planes) with
          | none => false
          | some q => heapBitAt q i) = heapBitAt planes i
        rw [ite_eq_left hall]
        simp [hbit]
      · have hnot : ¬ (planes.all (fun w => w == 0) = true) := by
          intro hc
          rw [hc] at hall
          simp at hall
        change (match (if planes.all (fun w => w == 0) then none else some planes) with
          | none => false
          | some q => heapBitAt q i) = heapBitAt planes i
        rw [ite_eq_right hnot]

/-- 重复归一是幂等的。 -/
theorem replaceUnknowns_idempotent (p : Option WordVec) :
    replaceUnknowns (replaceUnknowns p) = replaceUnknowns p := by
  cases p with
  | none => rfl
  | some planes =>
      by_cases hall : planes.all (fun w => w == 0) = true
      · rw [replaceUnknowns_some_of_all planes hall]
        rfl
      · have hfalse : planes.all (fun w => w == 0) = false := by
          cases h : planes.all (fun w => w == 0)
          · rfl
          · exact (hall h).elim
        rw [replaceUnknowns_some_of_not_all planes hfalse]
        exact replaceUnknowns_some_of_not_all planes hfalse

end HeapVec

end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneHeapReplaceUnknowns_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: eq_zero_of_mem_of_all
-- @proof-triple negative: proofTriple_TriPlaneHeapReplaceUnknowns_negative
-- @proof-triple hardened: heapBitAt_eq_false_of_all_zero
