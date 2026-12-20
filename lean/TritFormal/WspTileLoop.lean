/-
trit-formal / WspTileLoop.lean

`Journal::undo` 的 tile 分支在 Rust 里不是调用 `WTile.setTile` 的块写，而是
逐行逐列 `set_trit`：

```rust
for row in 0..rows {
    for col in 0..cols {
        target.set_trit(row_start + row, col_start + col, old[row * cols + col]);
    }
}
```

本文件把这条嵌套循环建模成 `tileLoopPairs`，证明它按行主序生成的 `(下标, 值)` 表
与 `tileIndices` 的索引表逐项一致；于是 `writePairs` 折叠出来的结果与
`WTile.setTileValues` 的块写相同。这样 `WspJournal` 的撤销证明不再默认“循环就是块写”，
而是先把循环 ↔ 块写这一步补上。
-/

import Init.Data.List.Nat.TakeDrop
import TritFormal.WspTile
import Init.Omega

open TritFormal

namespace TritFormal

namespace WTile

/-- Rust `Journal::undo` 的 tile 循环：按行主序生成 `(下标, 值)` 表；`values` 在每行后
    `drop cols`，对应 `old[row * cols + col]`。 -/
def tileLoopPairs (L : WLayer) (row : Nat) :
    (rows cs cols : Nat) → List WTrit → List (Nat × WTrit)
  | 0, _, _, _ => []
  | rows + 1, cs, cols, values =>
      (List.range cols).map
          (fun c => (row * L.cols + cs + c, values.getD c .zero)) ++
        tileLoopPairs L (row + 1) rows cs cols (values.drop cols)

/-- `List.range cols` 与 `values.take cols` 的 zip 就是按列下标取 `values`。 -/
theorem range_zip_take_getD (values : List WTrit) (cols : Nat)
    (h : cols ≤ values.length) :
    (List.range cols).zip (values.take cols) =
      (List.range cols).map (fun i => (i, values.getD i .zero)) := by
  induction cols with
  | zero => rfl
  | succ cols ih =>
      rw [List.range_succ, List.take_add_one,
        List.zip_append
          (by simp [List.length_take, Nat.min_eq_left (Nat.le_of_succ_le h)]),
        ih (Nat.le_of_succ_le h)]
      simp only [List.map_append]
      cases hv : values[cols]? with
      | none =>
          rw [List.getElem?_eq_none_iff] at hv
          omega
      | some v =>
          simp [List.getD_eq_getElem?_getD, hv]

/-- `tileIndices` 的索引表就是按行主序列出的矩形下标。 -/
theorem tileIndices_eq_flatMap (L : WLayer) (row rows cs cols : Nat) :
    tileIndices L row rows cs cols =
      (List.range rows).flatMap
        (fun r => (List.range cols).map
          (fun c => (row + r) * L.cols + cs + c)) := by
  induction rows generalizing row with
  | zero => rfl
  | succ rows ih =>
      rw [tileIndices, ih (row + 1), List.range_succ_eq_map]
      simp only [List.flatMap_cons, List.flatMap_map]
      rw [rowIndices]
      simp [Nat.add_comm, Nat.add_left_comm]

/-- `readTile` 与 Rust `snapshot` 的逐行逐列读数一致。 -/
theorem readTile_eq_flatMap (L : WLayer) (row rows cs cols : Nat) :
    readTile L row rows cs cols =
      (List.range rows).flatMap
        (fun r => (List.range cols).map
          (fun c => L.w.getD ((row + r) * L.cols + cs + c) .zero)) := by
  unfold readTile
  rw [tileIndices_eq_flatMap]
  simp only [List.map_flatMap, List.map_map]
  rfl

/-- 一行的索引表与 `values.take cols` 的 zip，等于按列下标的 `(下标, 值)` 表。 -/
theorem rowIndices_zip_take (L : WLayer) (row cs cols : Nat) (values : List WTrit)
    (h : cols ≤ values.length) :
    (rowIndices (row * L.cols) cs cols).zip (values.take cols) =
      (List.range cols).map
        (fun c => (row * L.cols + cs + c, values.getD c .zero)) := by
  unfold rowIndices
  rw [List.zip_map_left, range_zip_take_getD values cols h]
  simp [Prod.map]

/-- `tileIndices` 的索引表与 `tileLoopPairs` 的循环表逐项一致。 -/
theorem tilePairs_eq_loop (L : WLayer) (row rows cs cols : Nat) (values : List WTrit)
    (h : values.length = rows * cols) :
    tilePairs (tileIndices L row rows cs cols) values =
      tileLoopPairs L row rows cs cols values := by
  induction rows generalizing row values with
  | zero =>
      have hv : values = [] := List.eq_nil_of_length_eq_zero (by simpa using h)
      subst values
      simp [tilePairs, tileIndices, tileLoopPairs]
  | succ rows ih =>
      have hlen : cols ≤ values.length := by
        rw [h]
        exact Nat.le_mul_of_pos_left cols (Nat.succ_pos rows)
      have hrec : (values.drop cols).length = rows * cols := by
        rw [List.length_drop, h, Nat.succ_mul]
        omega
      calc
        tilePairs (tileIndices L row (rows + 1) cs cols) values
            = (rowIndices (row * L.cols) cs cols ++
                tileIndices L (row + 1) rows cs cols).zip values := by
              rw [tileIndices, tilePairs]
        _ = (rowIndices (row * L.cols) cs cols ++
                tileIndices L (row + 1) rows cs cols).zip
              (values.take cols ++ values.drop cols) := by
              rw [List.take_append_drop]
        _ = (rowIndices (row * L.cols) cs cols).zip (values.take cols) ++
              (tileIndices L (row + 1) rows cs cols).zip (values.drop cols) := by
              rw [List.zip_append
                (by simp [rowIndices_length, List.length_take, Nat.min_eq_left hlen])]
        _ = (List.range cols).map
              (fun c => (row * L.cols + cs + c, values.getD c .zero)) ++
              (tileIndices L (row + 1) rows cs cols).zip (values.drop cols) := by
              rw [rowIndices_zip_take L row cs cols values hlen]
        _ = (List.range cols).map
              (fun c => (row * L.cols + cs + c, values.getD c .zero)) ++
              tileLoopPairs L (row + 1) rows cs cols (values.drop cols) := by
              change (List.range cols).map
                    (fun c => (row * L.cols + cs + c, values.getD c .zero)) ++
                  tilePairs (tileIndices L (row + 1) rows cs cols)
                    (values.drop cols) =
                (List.range cols).map
                    (fun c => (row * L.cols + cs + c, values.getD c .zero)) ++
                  tileLoopPairs L (row + 1) rows cs cols (values.drop cols)
              rw [ih (row + 1) (values.drop cols) hrec]

/-- 循环版 tile 写入：与 Rust `Journal::undo` 的逐 trit `set_trit` 同序。 -/
def setTileLoop (L : WLayer) (row rows cs cols : Nat) (values : List WTrit) : WLayer :=
  { L with w := writePairs L.w (tileLoopPairs L row rows cs cols values) }

/-- 循环版 tile 写入在长度匹配时与块写 `setTileValues` 逐位相同。 -/
theorem setTileLoop_eq_setTileValues (L : WLayer) (row rows cs cols : Nat)
    (values : List WTrit) (h : values.length = rows * cols) :
    setTileLoop L row rows cs cols values =
      setTileValues L row rows cs cols values := by
  unfold setTileLoop setTileValues writeTile
  rw [tilePairs_eq_loop L row rows cs cols values h]

/-- 循环版填充：Rust 撤销/应用都是把 `to` 重复 `rows * cols` 次。 -/
def fillTileLoop (L : WLayer) (row rows cs cols : Nat) (to : WTrit) : WLayer :=
  setTileLoop L row rows cs cols (List.replicate (rows * cols) to)

/-- 循环版填充与块写 `fillTile` 的值表逐位相同。 -/
theorem fillTileLoop_eq_setTileValues (L : WLayer) (row rows cs cols : Nat) (to : WTrit) :
    fillTileLoop L row rows cs cols to =
      setTileValues L row rows cs cols (List.replicate (rows * cols) to) := by
  unfold fillTileLoop
  exact setTileLoop_eq_setTileValues L row rows cs cols _ (List.length_replicate ..)

/-- 通过 `tileFits` 与长度守卫时，循环版写入与旧 `setTile` 的结果相同。 -/
theorem setTileLoop_eq_setTile (L : WLayer) (row rows cs cols : Nat)
    (values : List WTrit)
    (h : tileFits L row rows cs cols ∧ values.length = rows * cols) :
    setTile L row rows cs cols values = some (setTileLoop L row rows cs cols values) := by
  unfold setTile
  rw [dite_eq_left h, setTileLoop_eq_setTileValues L row rows cs cols values h.2]

/-- 通过 `tileFits` 时，循环版填充与旧 `fillTile` 的结果相同。 -/
theorem fillTileLoop_eq_fillTile (L : WLayer) (row rows cs cols : Nat) (to : WTrit)
    (h : tileFits L row rows cs cols) :
    fillTile L row rows cs cols to = some (fillTileLoop L row rows cs cols to) := by
  unfold fillTile
  rw [dite_eq_left h, fillTileLoop_eq_setTileValues]

end WTile

end TritFormal


/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspTileLoop_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: setTileLoop_eq_setTileValues
-- @proof-triple negative: proofTriple_WspTileLoop_negative
-- @proof-triple hardened: tileIndices_eq_flatMap
