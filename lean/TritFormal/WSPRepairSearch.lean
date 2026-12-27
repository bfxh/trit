/-
trit-formal / WSPRepairSearch.lean

`crates/trit-wspace/src/repair.rs` 的搜索控制流模型（在既有 `WSPRepair.lean`
“逐层全枚举最小性”之上，补真实实现里的候选 / 作用域 / 剪枝 / 排序 / 束搜索）：

- `REdit` / `sameCoord` / `applyEdit`：搜索用到的四种编辑（`SetTrit` / `SetBias` /
  `NegateRow` / `SwapRows`）、同坐标判等与单条应用；
- `candidates` / `scopedCandidates`：`scope::candidates` 与 `scope::scoped_candidates`
  的候选枚举顺序（trit 的 `Neg/Zero/Pos` 顺序、bias、行级原语、给定 scope 时的
  `BTreeSet` 去重升序）；
- `ROpts` / `RProbe` / `RState` / `RRepair`：预算、候选表、搜索状态与结果；Oracle 的
  loss 与 energy 以表形式给出——表由 Rust 真跑 `Oracle::loss` / `energy` 得到
  （`softplus` 已是纯 f32 分段多项式、无 libm，公式与逐位语义由 `WSPRepairCore`
  独立建模），本模块只对 energy 的 **f32 位模式** 用 `totalCmp` 逐位比较排序，
  不重算 energy 表；
- `repairModel`：先查架构与 before_loss / keep（`before_loss == 0` 时 keep 不过返回
  `none`），`max_edits == 0` 返回 `none`；`params ≤ 20 ∧ 3^params ≤ exhaustive_states`
  走 `bfs`；否则走半径 1 → 半径 2（`max_edits ≥ 2 ∧ candidates² ≤ exhaustive_pairs`，
  跳过同坐标）→ 稳定 `sort_by(rank)` 截断 `beam_width.max 1` 的束搜索；
- `rank`：`loss` → `energy.total_cmp` → `key`（`Net::state_key` 字节）升序；
  `sortR` 是稳定插入排序，与 Rust `slice::sort_by` 的稳定性一致；`visited` 用
  `WSPNetStateKey.keyNetBytes` 的无损字节键判重（不再用 `stateHash`）；
- `keepOk`：`keep = none` 恒真；给定 keep 表时要求该状态 `loss == 0`。

边界：
- `SetScale` / `SetTile` / `FillTile` 不在搜索候选生成里；给定的 `scope` 向量只用
  上述四种编辑。`applyEdit` 对越界编辑做 no-op（Rust `?` 会返回 `Err`；向量不喂
  非法 scope，错误塌缩见文档）；
- 探针表 `ProbeEntry.key` 仍用 `WSPNetF32.stateHash` 只作 **Oracle 有限表索引**
  （小网夹具断言无碰撞）；它不参与 `visited` 去重或 `rank` 排序。去重键是
  `netStateKey layers = keyNetBytes (LayerF 投影到 KeyLayer)`，排除 `scales` / `biasF`，
  与 Rust `Net::state_key()` 字节布局一致；
- 与 Rust 的逐例对拍在 `WspVectors` 的 `RepairSearchVectors`：候选用例覆盖 BFS /
  before_loss 0 / keep 拒绝 / max_edits 0 / 半径1 / 半径2 / exhaustive_pairs 跳过 /
  beam 截断 / 同坐标剪枝 / visited 去重 / scope 与 row_ops / 预算耗尽返回 none。
-/

import TritFormal.WSPNetF32
import TritFormal.WSPNetStateKey

-- @proof-triple positive: sameCoord_swapRows_symm_demo
-- @proof-triple negative: sameCoord_cross_kind_ne
-- @proof-triple hardened: patchSameCoord_nil

namespace TritFormal
namespace WSP
namespace RepairSearch

open Trit
open NetF32
open NetStateKey

/-- 从 `LayerF` 投影到去重语义层（丢掉 `scales` 与 `biasF`，与 Rust `state_key` 一致）。 -/
def layerKey (l : LayerF) : KeyLayer :=
  { rows := l.rows, cols := l.cols, w := l.trits, b := l.bias, resid := l.resid }

/-- `Net::state_key()` 的模型：无损字节键 `List Nat`。 -/
def netStateKey (layers : List LayerF) : List Nat :=
  keyNetBytes { layers := layers.map layerKey }

/-- `Vec<u8>::cmp` 的字典序（相等返回 `false`，由调用方当作严格小于）。 -/
def bytesLt : List Nat → List Nat → Bool
  | [], [] => false
  | [], _ :: _ => true
  | _ :: _, [] => false
  | a :: as, b :: bs => if a != b then a < b else bytesLt as bs

/-- 搜索用到的四种编辑（与 `repair/scope.rs` 生成的候选一致）。 -/
inductive REdit where
  | setTrit (layer row col : Nat) (to : Trit)
  | setBias (layer row : Nat) (to : Trit)
  | negateRow (layer row : Nat)
  | swapRows (layer a b : Nat)
deriving DecidableEq

/-- `Edit::same_coord`（四种编辑的坐标判等；跨种类恒为 `false`）。 -/
def sameCoord (a b : REdit) : Bool :=
  match a, b with
  | .setTrit l1 r1 c1 _, .setTrit l2 r2 c2 _ => l1 == l2 && r1 == r2 && c1 == c2
  | .setBias l1 r1 _, .setBias l2 r2 _ => l1 == l2 && r1 == r2
  | .negateRow l1 r1, .negateRow l2 r2 => l1 == l2 && r1 == r2
  | .swapRows l1 a1 b1, .swapRows l2 a2 b2 =>
      l1 == l2 && ((a1 == a2 && b1 == b2) || (a1 == b2 && b1 == a2))
  | _, _ => false

/-- `Patch::same_coord`：补丁最后一条与候选同坐标。 -/
def patchSameCoord (patch : List REdit) (c : REdit) : Bool :=
  match patch.reverse with
  | [] => false
  | last :: _ => sameCoord last c

/-- 列表单点更新（越界不变）。 -/
def updateAt? : List LayerF → Nat → (LayerF → LayerF) → Option (List LayerF)
  | [], _, _ => none
  | x :: xs, 0, f => some (f x :: xs)
  | x :: xs, n + 1, f =>
      match updateAt? xs n f with
      | none => none
      | some ys => some (x :: ys)

/-- 一层的第 `row` 行的权重切片（与 `rowOf` 同口径）。 -/
def negateSlice (ts : List Trit) (start len : Nat) : List Trit :=
  (List.range len).foldl
    (fun acc c => acc.set (start + c) (Trit.neg (acc.getD (start + c) .Unknown))) ts

/-- 交换两行权重切片。 -/
def swapSlices (ts : List Trit) (cols a b : Nat) : List Trit :=
  (List.range cols).foldl (fun acc c =>
    let ia := a * cols + c
    let ib := b * cols + c
    let va := acc.getD ia .Unknown
    let vb := acc.getD ib .Unknown
    (acc.set ia vb).set ib va) ts

/-- 单条编辑应用（越界做 no-op；合法候选与 Rust `ops::apply_one` 一致）。 -/
def applyEdit (net : List LayerF) (e : REdit) : List LayerF :=
  match e with
  | .setTrit layer row col to =>
      match net[layer]? with
      | none => net
      | some x =>
          if row < x.rows && col < x.cols then
            let pos := row * x.cols + col
            let x' := { x with trits := x.trits.set pos to }
            (updateAt? net layer (fun _ => x')).getD net
          else net
  | .setBias layer row to =>
      match net[layer]? with
      | none => net
      | some x =>
          if row < x.rows then
            let x' := { x with bias := x.bias.set row to, biasF := [] }
            (updateAt? net layer (fun _ => x')).getD net
          else net
  | .negateRow layer row =>
      match net[layer]? with
      | none => net
      | some x =>
          if row < x.rows then
            let x' := { x with
              trits := negateSlice x.trits (row * x.cols) x.cols
              bias := x.bias.set row (Trit.neg (x.bias.getD row .Unknown)) }
            (updateAt? net layer (fun _ => x')).getD net
          else net
  | .swapRows layer a b =>
      match net[layer]? with
      | none => net
      | some x =>
          if a < x.rows && b < x.rows then
            let ba := x.bias.getD a .Unknown
            let bb := x.bias.getD b .Unknown
            let x' := { x with
              trits := swapSlices x.trits x.cols a b
              bias := (x.bias.set a bb).set b ba }
            (updateAt? net layer (fun _ => x')).getD net
          else net

/-- `Trit::ALL` 的顺序：`Neg → Zero → Pos`。 -/
def tritAll : List Trit := [.False, .Unknown, .True]

/-- 一层候选（与 `scope::candidates` 的循环顺序一致）：逐行先 trit 后 bias，
行级原语在所有行点编辑之后。 -/
def layerCandidates (layer : Nat) (l : LayerF) (rowOps : Bool) : List REdit :=
  (List.range l.rows).flatMap (fun row =>
    let curRow := rowOf l row
    let tritCands := (List.range l.cols).flatMap (fun col =>
      let cur := curRow.getD col .Unknown
      (tritAll.filter (fun t => t != cur)).map (fun to => .setTrit layer row col to))
    let bias := l.bias.getD row .Unknown
    let biasCands := (tritAll.filter (fun t => t != bias)).map (fun to => .setBias layer row to)
    tritCands ++ biasCands)
  ++ (if rowOps then
        (List.range l.rows).flatMap (fun row =>
          REdit.negateRow layer row ::
            (if row + 1 < l.rows then [REdit.swapRows layer row (row + 1)] else []))
      else [])

/-- 全网络点编辑候选；`row_ops` 时每层追加 `NegateRow` 与相邻 `SwapRows`。 -/
def candidates (net : List LayerF) (rowOps : Bool) : List REdit :=
  (List.range net.length).flatMap (fun layer =>
    match net[layer]? with
    | none => []
    | some l => layerCandidates layer l rowOps)

/-- 二元组比较（层号优先，再行号）。 -/
def pairLt (a b : Nat × Nat) : Bool :=
  a.1 < b.1 || (a.1 == b.1 && a.2 < b.2)

/-- 把 `(layer,row)` 插入已去重升序表。 -/
def insertPair (p : Nat × Nat) : List (Nat × Nat) → List (Nat × Nat)
  | [] => [p]
  | q :: qs =>
      if p == q then q :: qs
      else if pairLt p q then p :: q :: qs
      else q :: insertPair p qs

/-- `BTreeSet<(layer,row)>` 的升序去重表。 -/
def sortedPairs (ps : List (Nat × Nat)) : List (Nat × Nat) :=
  ps.foldl (fun acc p => insertPair p acc) []

/-- 探针表里一个状态的读数：`key` 是 `Net::state_hash()`（u64），`loss` 是失配数，
`energy` 是 Rust `energy(...)` 的 f32 位模式。 -/
structure ProbeEntry where
  key : Nat
  loss : Nat
  energy : UInt32
deriving DecidableEq

/-- `RepairOptions` 的模型（`keep` 用 keep 探针表表示）。 -/
structure ROpts where
  maxEdits : Nat
  beamWidth : Nat
  exhaustivePairs : Nat
  exhaustiveStates : Nat
  scope : Option (List REdit)
  rowOps : Bool
  keepTable : Option (List ProbeEntry)
deriving DecidableEq

/-- `scope::scoped_candidates`：给定 scope 时原样保留并在 `row_ops` 下只对 scope
覆盖到的行追加行级原语；scope 为空时退回全网络候选。 -/
def scopedCandidates (net : List LayerF) (opts : ROpts) : List REdit :=
  match opts.scope with
  | none => candidates net opts.rowOps
  | some scope =>
      let out := scope
      if opts.rowOps then
        let pairs := sortedPairs (scope.filterMap (fun e =>
          match e with
          | .setTrit layer row _ _ => some (layer, row)
          | _ => none))
        out ++ pairs.flatMap (fun p =>
          let (layer, row) := p
          let rowCount := match net[layer]? with | none => 0 | some l => l.rows
          REdit.negateRow layer row ::
            (if row + 1 < rowCount then [REdit.swapRows layer row (row + 1)] else []))
      else out

/-! ## 选项、探针表、排序 -/

/-- Oracle 的有限状态表（覆盖夹具网络全部可达状态）。 -/
abbrev RProbe := List ProbeEntry

/-- 探针查表。 -/
def probeLookup? (probe : RProbe) (key : Nat) : Option ProbeEntry :=
  probe.find? (fun e => e.key == key)

/-- 搜索状态（`repair.rs::State`）：`key` 是 `Net::state_key()` 的无损字节键。 -/
structure RState where
  net : List LayerF
  patch : List REdit
  loss : Nat
  energyBits : UInt32
  key : List Nat
deriving DecidableEq

/-- 修补结果（`repair.rs::Repair`）。 -/
structure RRepair where
  patch : List REdit
  beforeLoss : Nat
  afterLoss : Nat
  evaluated : Nat
deriving DecidableEq

/-- `f32::total_cmp` 的位模式全序键（`a.to_bits() as i32` 对负数翻转低 31 位）。 -/
def totalCmpKey (b : UInt32) : Int :=
  let n := b.toNat
  if n < 2 ^ 31 then (n : Int) else (((n ^^^ 0x7FFFFFFF) : Nat) : Int) - (2 ^ 32 : Int)

/-- `rank`：loss → energy.total_cmp → state_key 字节字典序。 -/
def rankLt (a b : RState) : Bool :=
  if a.loss != b.loss then a.loss < b.loss
  else if totalCmpKey a.energyBits != totalCmpKey b.energyBits then
    totalCmpKey a.energyBits < totalCmpKey b.energyBits
  else bytesLt a.key b.key

/-- 稳定插入排序（Rust `slice::sort_by` 是稳定排序）。 -/
def insertR (x : RState) : List RState → List RState
  | [] => [x]
  | y :: ys => if rankLt x y then x :: y :: ys else y :: insertR x ys

def sortR (xs : List RState) : List RState :=
  xs.foldl (fun acc x => insertR x acc) []

/-- `keep_ok`：`none` 恒真；给定 keep 表要求该状态 loss 为 0。 -/
def keepOk (keep : Option RProbe) (net : List LayerF) : Bool :=
  match keep with
  | none => true
  | some probe =>
      match probeLookup? probe (stateHash net) with
      | none => false
      | some e => e.loss == 0

/-- 权重数（`Net::trit_count`：每层 trits + bias）。 -/
def tritCount (net : List LayerF) : Nat :=
  net.foldl (fun acc l => acc + l.trits.length + l.bias.length) 0

/-! ## 搜索 -/

structure BfsAcc where
  visited : List (List Nat)
  evaluated : Nat
  next : List (List LayerF × List REdit)
deriving DecidableEq

/-- BFS 处理一个候选列表。返回 `some r` 表示命中解并立即停止；`none` 表示继续，
累加器 `acc` 带着 visited/evaluated/next 前移。 -/
def bfsCands (cands : List REdit) (oracle : RProbe) (keep : Option RProbe)
    (beforeLoss : Nat) (st : List LayerF) (patch : List REdit) (acc : BfsAcc) :
    Option RRepair × BfsAcc :=
  let rec go : List REdit → BfsAcc → Option RRepair × BfsAcc
    | [], a => (none, a)
    | cand :: rest, a =>
        if patchSameCoord patch cand then go rest a
        else
          let trial := applyEdit st cand
          let stateKey := netStateKey trial
          let probeKey := stateHash trial
          if stateKey ∈ a.visited then go rest a
          else
            let a1 := { a with visited := stateKey :: a.visited, evaluated := a.evaluated + 1 }
            let p2 := patch ++ [cand]
            let entry := (probeLookup? oracle probeKey).getD { key := probeKey, loss := 0, energy := 0 }
            if entry.loss == 0 && keepOk keep trial then
              (some { patch := p2, beforeLoss := beforeLoss, afterLoss := 0,
                      evaluated := a1.evaluated }, a1)
            else
              go rest { a1 with next := a1.next ++ [(trial, p2)] }
  go cands acc

/-- BFS 处理前一层。 -/
def bfsFrontier (cands : List REdit) (oracle : RProbe) (keep : Option RProbe)
    (beforeLoss : Nat) : List (List LayerF × List REdit) → BfsAcc → Option RRepair × BfsAcc
  | [], acc => (none, acc)
  | (st, patch) :: rest, acc =>
      let (found, acc') := bfsCands cands oracle keep beforeLoss st patch acc
      match found with
      | some r => (some r, acc')
      | none => bfsFrontier cands oracle keep beforeLoss rest acc'

/-- BFS 主循环（深度 1..=maxEdits；next 为空提前结束；显式 fuel 以保持内核可归约）。 -/
def bfsLoop (cands : List REdit) (oracle : RProbe) (keep : Option RProbe)
    (beforeLoss : Nat) : Nat → Nat → Nat → List (List LayerF × List REdit) → BfsAcc →
    Option RRepair
  | 0, _, _, _, _ => none
  | fuel + 1, depth, maxEdits, frontier, acc =>
      if depth > maxEdits then none
      else
        let (found, acc') := bfsFrontier cands oracle keep beforeLoss frontier acc
        match found with
        | some r => some r
        | none =>
            if acc'.next.isEmpty then none
            else bfsLoop cands oracle keep beforeLoss fuel (depth + 1) maxEdits acc'.next
              { visited := acc'.visited, evaluated := acc'.evaluated, next := [] }

/-- 半径 1 的种子累加器。 -/
structure SeedAcc where
  evaluated : Nat
  seeds : List RState
deriving DecidableEq

/-- 半径 1：逐个候选试一遍；命中 `loss == 0 ∧ keep_ok` 立即返回，否则收集种子。 -/
def radius1 (cands : List REdit) (net : List LayerF) (oracle : RProbe)
    (keep : Option RProbe) (beforeLoss : Nat) (acc : SeedAcc) :
    Option RRepair × SeedAcc :=
  let rec go : List REdit → SeedAcc → Option RRepair × SeedAcc
    | [], a => (none, a)
    | cand :: rest, a =>
        let trial := applyEdit net cand
        let stateKey := netStateKey trial
        let probeKey := stateHash trial
        let ev := a.evaluated + 1
        let entry := (probeLookup? oracle probeKey).getD { key := probeKey, loss := 0, energy := 0 }
        if entry.loss == 0 && keepOk keep trial then
          (some { patch := [cand], beforeLoss := beforeLoss, afterLoss := 0,
                  evaluated := ev }, { a with evaluated := ev })
        else
          let seed := { net := trial, patch := [cand], loss := entry.loss,
                        energyBits := entry.energy, key := stateKey }
          go rest { evaluated := ev, seeds := a.seeds ++ [seed] }
  go cands acc

/-- 半径 2：对每个 first，枚举其后的 second（跳过同坐标）；命中即返回。 -/
def radius2First (first : REdit) (seconds : List REdit) (net : List LayerF)
    (oracle : RProbe) (keep : Option RProbe) (beforeLoss : Nat) (evaluated : Nat) :
    Option RRepair × Nat :=
  let net1 := applyEdit net first
  let rec go : List REdit → Nat → Option RRepair × Nat
    | [], ev => (none, ev)
    | second :: rest, ev =>
        if sameCoord first second then go rest ev
        else
          let trial := applyEdit net1 second
          let key := stateHash trial
          let ev1 := ev + 1
          let entry := (probeLookup? oracle key).getD { key := key, loss := 0, energy := 0 }
          if entry.loss == 0 && keepOk keep trial then
            (some { patch := [first, second], beforeLoss := beforeLoss, afterLoss := 0,
                    evaluated := ev1 }, ev1)
          else go rest ev1
  go seconds evaluated

def radius2 (cands : List REdit) (net : List LayerF) (oracle : RProbe)
    (keep : Option RProbe) (beforeLoss : Nat) (evaluated : Nat) :
    Option RRepair × Nat :=
  let rec outer : List REdit → Nat → Option RRepair × Nat
    | [], ev => (none, ev)
    | first :: rest, ev =>
        let (found, ev') := radius2First first rest net oracle keep beforeLoss ev
        match found with
        | some r => (some r, ev')
        | none => outer rest ev'
  outer cands evaluated

/-- 束搜索展开一层：每个 beam 状态对每个候选，跳过同坐标与 visited 已见状态键。 -/
def beamCands (cands : List REdit) (oracle : RProbe) (keep : Option RProbe)
    (beforeLoss : Nat) (st : RState) (visited : List (List Nat)) (evaluated : Nat)
    (next : List RState) : Option RRepair × List (List Nat) × Nat × List RState :=
  let rec go : List REdit → List (List Nat) → Nat → List RState →
      Option RRepair × List (List Nat) × Nat × List RState
    | [], vis, ev, nxt => (none, vis, ev, nxt)
    | cand :: rest, vis, ev, nxt =>
        if patchSameCoord st.patch cand then go rest vis ev nxt
        else
          let trial := applyEdit st.net cand
          let stateKey := netStateKey trial
          let probeKey := stateHash trial
          if stateKey ∈ vis then go rest vis ev nxt
          else
            let vis1 := stateKey :: vis
            let ev1 := ev + 1
            let patch2 := st.patch ++ [cand]
            let entry := (probeLookup? oracle probeKey).getD { key := probeKey, loss := 0, energy := 0 }
            if entry.loss == 0 && keepOk keep trial then
              (some { patch := patch2, beforeLoss := beforeLoss, afterLoss := 0,
                      evaluated := ev1 }, vis1, ev1, nxt)
            else
              let s := { net := trial, patch := patch2, loss := entry.loss,
                         energyBits := entry.energy, key := stateKey }
              go rest vis1 ev1 (nxt ++ [s])
  go cands visited evaluated next

/-- 展开整个 beam。 -/
def beamExpand (cands : List REdit) (oracle : RProbe) (keep : Option RProbe)
    (beforeLoss : Nat) : List RState → List (List Nat) → Nat → List RState →
    Option RRepair × List (List Nat) × Nat × List RState
  | [], vis, ev, nxt => (none, vis, ev, nxt)
  | st :: rest, vis, ev, nxt =>
      let (found, vis', ev', nxt') := beamCands cands oracle keep beforeLoss st vis ev nxt
      match found with
      | some r => (some r, vis', ev', nxt')
      | none => beamExpand cands oracle keep beforeLoss rest vis' ev' nxt'

/-- 束搜索主循环：深度 2..=maxEdits；每层 next 为空提前结束，否则稳定排序后截断 beam_width。
显式 fuel 保持内核可归约。 -/
def beamLoop (cands : List REdit) (oracle : RProbe) (keep : Option RProbe)
    (beforeLoss : Nat) (beamWidth : Nat) :
    Nat → Nat → Nat → List RState → List (List Nat) → Nat → Option RRepair
  | 0, _, _, _, _, _ => none
  | fuel + 1, depth, maxEdits, beam, visited, evaluated =>
      if depth > maxEdits then none
      else
        let (found, vis', ev', next) :=
          beamExpand cands oracle keep beforeLoss beam visited evaluated []
        match found with
        | some r => some r
        | none =>
            if next.isEmpty then none
            else
              let beam' := (sortR next).take (max beamWidth 1)
              beamLoop cands oracle keep beforeLoss beamWidth fuel (depth + 1) maxEdits
                beam' vis' ev'

/-- 完整 `repair` 控制流模型。 -/
def repairModel (net : List LayerF) (oracle : RProbe) (opts : ROpts) : Option RRepair :=
  let probeKey0 := stateHash net
  let stateKey0 := netStateKey net
  match probeLookup? oracle probeKey0 with
  | none => none
  | some beforeEntry =>
      let beforeLoss := beforeEntry.loss
      if beforeLoss == 0 then
        if keepOk opts.keepTable net then
          some { patch := [], beforeLoss := beforeLoss, afterLoss := 0, evaluated := 0 }
        else none
      else if opts.maxEdits == 0 then none
      else
        let params := tritCount net
        if params ≤ 20 && 3 ^ params ≤ opts.exhaustiveStates then
          let cands := scopedCandidates net opts
          let acc0 : BfsAcc := { visited := [stateKey0], evaluated := 0, next := [] }
          bfsLoop cands oracle opts.keepTable beforeLoss (opts.maxEdits + 1) 1 opts.maxEdits [(net, [])] acc0
        else
          let cands := scopedCandidates net opts
          let (found1, acc1) :=
            radius1 cands net oracle opts.keepTable beforeLoss { evaluated := 0, seeds := [] }
          match found1 with
          | some r => some r
          | none =>
              let visited0 := stateKey0 :: acc1.seeds.map (fun s => s.key)
              let eval1 := acc1.evaluated
              let pairCount := cands.length * cands.length
              let (found2, eval2) :=
                if opts.maxEdits ≥ 2 && pairCount ≤ opts.exhaustivePairs then
                  radius2 cands net oracle opts.keepTable beforeLoss eval1
                else (none, eval1)
              match found2 with
              | some r => some r
              | none =>
                  if opts.maxEdits < 2 then none
                  else
                    let beam := (sortR acc1.seeds).take (max opts.beamWidth 1)
                    beamLoop cands oracle opts.keepTable beforeLoss opts.beamWidth
                      (opts.maxEdits + 1) 2 opts.maxEdits beam visited0 eval2

/-- `SwapRows` 的 `same_coord` 判等对行列交换对称（与 `Edit::same_coord` 一致）。 -/
theorem sameCoord_swapRows_symm_demo :
    sameCoord (.swapRows 0 1 2) (.swapRows 0 2 1) = true := by decide

/-- 反例形状：跨种类编辑即使坐标数字相同也不能判同坐标。 -/
theorem sameCoord_cross_kind_ne :
    sameCoord (.setBias 0 0 .True) (.negateRow 0 0) ≠ true := by decide

/-- 空补丁没有“最后一条编辑”，`patchSameCoord` 恒假（搜索不剪第一条）。 -/
theorem patchSameCoord_nil (c : REdit) : patchSameCoord [] c = false := rfl

end RepairSearch
end WSP
end TritFormal
