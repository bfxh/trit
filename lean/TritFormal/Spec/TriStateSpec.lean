/-
trit-formal / Spec/TriStateSpec.lean

**规格隔离层**：这里只放 `trit-core::tristate` 的纯契约，不放任何 `theorem`、
`lemma`、`axiom`、`partial` 或证明脚本。`TriStateRefines.lean` 负责证明
`TriState::{resolve, resolve_all, as_char, from_char, to_ternary, from_ternary}`、
`TriStateDriver::output`、`TriStateBus::resolve` 与 `resolve_drivers` 的模型满足
下面结构声明的性质。

规格口径：
- `TriState` 三个取值与 Rust 的 `Low / High / HighZ` 逐字对应；高阻 `HighZ`
  是总线解析的单位元，同时驱动相反电平报冲突；`resolve_all` 从 `HighZ`
  起按输入顺序折叠，遇到首个冲突立即返回（与 Rust `?` 一致）。
- `TriStateBus::resolve` 先比对两边宽度，再逐 lane 调用 `resolve`，首个冲突
  立即返回 `BusError::conflict lane left right`；宽度不等时精确返回
  `BusError::width left right`。
- `TriStateDriver::output` 在 `enable = true` 时输出 `drive`，否则输出
  `HighZ`；未使能时驱动值不外泄。
- `resolve_drivers` 逐 lane 收集非高阻驱动（保留原始下标），0 个输出
  `HighZ`、1 个输出该值、2 个及以上（即使同值）也记为该 lane 冲突并输出
  `HighZ`；全部 lane 无冲突才返回 `Ok`，否则返回按 lane 升序排列的全部
  冲突记录。
- 字符与三值逻辑转换按 Rust 文档：`Low/High/HighZ` 对应 `'0'/'1'/'Z'`
  （`from_char` 额外接受 `'z'`），`to_ternary` 把 `HighZ` 映成 `Unknown`，
  而 `from_ternary Unknown` 返回 `none`。
-/
import TritFormal.Trit
import Init.Omega
import Init.Data.List.Lemmas

namespace TritFormal
namespace TriStateSpec

/-- 一条线上的三态值：`Low` / `High` / 高阻 `HighZ`。 -/
inductive TriState where
  /-- 低电平（0）。 -/
  | Low
  /-- 高电平（1）。 -/
  | High
  /-- 高阻（Z），不驱动总线。 -/
  | HighZ
  deriving DecidableEq

namespace TriState

/-- 字符形式：`'0'` / `'1'` / `'Z'`。 -/
def asChar : TriState → Char
  | .Low => '0'
  | .High => '1'
  | .HighZ => 'Z'

/-- 从字符解析；大小写 `z` 也接受。 -/
def fromChar : Char → Option TriState
  | '0' => some .Low
  | '1' => some .High
  | 'Z' => some .HighZ
  | 'z' => some .HighZ
  | _ => none

/-- 转为三值逻辑值：`HighZ -> Unknown`。 -/
def toTernary : TriState → Ternary
  | .Low => .False
  | .High => .True
  | .HighZ => .Unknown

/-- 从三值逻辑值转换；`Unknown` 没有唯一三态对应。 -/
def fromTernary : Ternary → Option TriState
  | .False => some .Low
  | .True => some .High
  | .Unknown => none

/-- 是否为高阻。 -/
def isHighZ : TriState → Bool
  | .HighZ => true
  | _ => false

end TriState

/-- `TriState` 字符/三值转换的隔离契约。 -/
structure ConversionRefines (s : TriState) : Prop where
  /-- 字符形式可还原回原值。 -/
  char_roundtrip : TriState.fromChar (TriState.asChar s) = some s
  /-- 非高阻值经三值逻辑往返保值。 -/
  ternary_known_roundtrip : s ≠ .HighZ →
    TriState.fromTernary (TriState.toTernary s) = some s
  /-- 高阻值映成 `Unknown`。 -/
  ternary_highz : s = .HighZ → TriState.toTernary s = .Unknown

/-- 两条线同时驱动相反电平。 -/
structure TriStateConflict where
  /-- 一侧驱动。 -/
  left : TriState
  /-- 另一侧驱动。 -/
  right : TriState
  deriving DecidableEq

/-- 两条驱动解析：`HighZ` 是单位元，同值保持，相反电平报冲突。 -/
def resolveModel : TriState → TriState → Except TriStateConflict TriState
  | .HighZ, v => .ok v
  | v, .HighZ => .ok v
  | .Low, .Low => .ok .Low
  | .High, .High => .ok .High
  | .Low, .High => .error { left := .Low, right := .High }
  | .High, .Low => .error { left := .High, right := .Low }

/-- `TriState::resolve` 的隔离契约。 -/
structure ResolveRefines (a b : TriState) (res : Except TriStateConflict TriState) : Prop where
  /-- 成功当且仅当两者兼容（至少一方高阻或值相等）。 -/
  ok_iff : (∃ v, res = .ok v) ↔ (a = .HighZ ∨ b = .HighZ ∨ a = b)
  /-- 成功值不改变任何非高阻输入。 -/
  ok_value : ∀ v, res = .ok v → (a = .HighZ ∨ v = a) ∧ (b = .HighZ ∨ v = b)
  /-- `Low` 对 `High` 精确报告左右顺序。 -/
  low_high_error : res = .error { left := .Low, right := .High } ↔ (a = .Low ∧ b = .High)
  /-- `High` 对 `Low` 精确报告左右顺序。 -/
  high_low_error : res = .error { left := .High, right := .Low } ↔ (a = .High ∧ b = .Low)
  /-- 失败当且仅当两侧是相反电平。 -/
  error_iff : (∃ c, res = .error c) ↔ ((a = .Low ∧ b = .High) ∨ (a = .High ∧ b = .Low))

/-- 从单位元 `HighZ` 起按输入顺序折叠解析。 -/
def resolveAllLoop (acc : TriState) : List TriState → Except TriStateConflict TriState
  | [] => .ok acc
  | v :: rest =>
      match resolveModel acc v with
      | .ok acc' => resolveAllLoop acc' rest
      | .error err => .error err

/-- `TriState::resolve_all` 的模型：从 `HighZ` 起逐个解析，首个冲突即返回。 -/
def resolveAllModel (values : List TriState) : Except TriStateConflict TriState :=
  resolveAllLoop .HighZ values

/-- `TriState::resolve_all` 的隔离契约。 -/
structure ResolveAllRefines (values : List TriState)
    (res : Except TriStateConflict TriState) : Prop where
  /-- 全高阻（含空列表）返回 `HighZ`。 -/
  all_highz : (∀ v ∈ values, v = .HighZ) → res = .ok .HighZ
  /-- 有低电平、没有高电平时返回 `Low`。 -/
  only_low : TriState.Low ∈ values → TriState.High ∉ values → res = .ok .Low
  /-- 有高电平、没有低电平时返回 `High`。 -/
  only_high : TriState.High ∈ values → TriState.Low ∉ values → res = .ok .High
  /-- 同时出现 `Low` 与 `High` 时返回某个冲突。 -/
  mixed_error : TriState.Low ∈ values → TriState.High ∈ values →
      ∃ e, res = .error e
  /-- 成功值要么是高阻，要么确实出现在输入中。 -/
  ok_member : ∀ v, res = .ok v → v = .HighZ ∨ v ∈ values
  /-- 失败只能由 `Low` 与 `High` 同时出现引起。 -/
  error_mixed : ∀ e, res = .error e →
      TriState.Low ∈ values ∧ TriState.High ∈ values

/-- 三态驱动器。 -/
structure Driver where
  /-- 使能（片选）；`false` 表示高阻。 -/
  enable : Bool
  /-- 使能时驱动的值。 -/
  drive : TriState
  deriving DecidableEq

/-- 驱动器在总线上的呈现：使能输出 `drive`，否则 `HighZ`。 -/
def driverOutputModel (d : Driver) : TriState :=
  if d.enable then d.drive else .HighZ

/-- `TriStateDriver::output` 的隔离契约。 -/
structure DriverOutputRefines (d : Driver) (out : TriState) : Prop where
  enabled : d.enable = true → out = d.drive
  disabled : d.enable = false → out = .HighZ

/-- 逐 driver 收集非高阻项，保留原始下标。 -/
def activeFrom (start : Nat) : List Driver → List (Nat × TriState)
  | [] => []
  | d :: rest =>
      if (driverOutputModel d).isHighZ then
        activeFrom (start + 1) rest
      else
        (start, driverOutputModel d) :: activeFrom (start + 1) rest

/-- 某条 lane 上的全部非高阻驱动。 -/
def activeDrivers (laneDrivers : List Driver) : List (Nat × TriState) :=
  activeFrom 0 laneDrivers

/-- 多驱动解析的逐车道冲突记录：车道号 + 全部非高阻驱动 `(下标, 值)`。 -/
structure LaneConflict where
  lane : Nat
  drivers : List (Nat × TriState)
  deriving DecidableEq

/-- 单条 lane 的解析结果：0 个驱动输出 `HighZ`，1 个输出该值，
2 个及以上（即使同值）也视为冲突并输出 `HighZ`。 -/
def laneSummary (lane : Nat) (laneDrivers : List Driver) :
    TriState × Option LaneConflict :=
  let active := activeDrivers laneDrivers
  match active with
  | [] => (.HighZ, none)
  | (_, v) :: [] => (v, none)
  | _ => (.HighZ, some { lane := lane, drivers := active })

/-- 从 `lane` 起逐 lane 解析，返回输出列表与按 lane 升序的冲突记录。 -/
def resolveLanes (lane : Nat) : List (List Driver) →
    List TriState × List LaneConflict
  | [] => ([], [])
  | laneDrivers :: rest =>
      let (outRest, conflictsRest) := resolveLanes (lane + 1) rest
      let (outLane, conflictLane) := laneSummary lane laneDrivers
      (outLane :: outRest,
       match conflictLane with
       | some c => c :: conflictsRest
       | none => conflictsRest)

/-- `resolve_drivers` 的模型：全无冲突返回输出总线，否则返回冲突列表。 -/
def resolveDriversModel (lanes : List (List Driver)) :
    Except (List LaneConflict) (List TriState) :=
  let (out, conflicts) := resolveLanes 0 lanes
  if conflicts.isEmpty then .ok out else .error conflicts

/-- `resolve_drivers` 的隔离契约。 -/
structure ResolveDriversRefines (lanes : List (List Driver))
    (res : Except (List LaneConflict) (List TriState)) : Prop where
  /-- 成功当且仅当模型收集不到任何冲突 lane。 -/
  ok_iff_conflicts_nil : (∃ out, res = .ok out) ↔ (resolveLanes 0 lanes).2 = []
  /-- 成功输出就是逐 lane 摘要拼出的列表。 -/
  ok_outputs : ∀ out, res = .ok out → out = (resolveLanes 0 lanes).1
  /-- 失败返回的就是全部冲突记录。 -/
  error_conflicts : ∀ cs, res = .error cs → cs = (resolveLanes 0 lanes).2
  /-- 成功输出与 lane 数一致。 -/
  outputs_length : ∀ out, res = .ok out → out.length = lanes.length
  /-- 每个冲突记录的 lane 下标都在输入范围内。 -/
  conflicts_lane_lt : ∀ c, c ∈ (resolveLanes 0 lanes).2 → c.lane < lanes.length
  /-- 每个冲突记录的驱动列表就是该 lane 的全部非高阻驱动。 -/
  conflicts_active_eq : ∀ c, c ∈ (resolveLanes 0 lanes).2 →
      c.drivers = activeDrivers (lanes.getD c.lane [])
  /-- 冲突记录至少包含两个非高阻驱动。 -/
  conflicts_two : ∀ c, c ∈ (resolveLanes 0 lanes).2 → 2 ≤ c.drivers.length

/-- `TriStateBus` 的宽度/冲突错误。 -/
inductive BusError where
  /-- 两边宽度不一致。 -/
  | width (left right : Nat)
  /-- 第 `lane` 位相反电平冲突。 -/
  | conflict (lane : Nat) (left right : TriState)
  deriving DecidableEq

/-- 等宽双总线的逐 lane 解析：首个冲突立即返回。 -/
def resolveBusAux (lane : Nat) : List TriState → List TriState →
    Except BusError (List TriState)
  | [], [] => .ok []
  | a :: as, b :: bs =>
      match resolveModel a b with
      | .error c => .error (.conflict lane c.left c.right)
      | .ok v =>
          match resolveBusAux (lane + 1) as bs with
          | .ok rest => .ok (v :: rest)
          | .error err => .error err
  | [], _ :: _ => .error (.width lane lane)
  | _ :: _, [] => .error (.width lane lane)

/-- `TriStateBus::resolve` 的模型：先检宽度，再逐 lane 解析。 -/
def resolveBusModel (a b : List TriState) : Except BusError (List TriState) :=
  if a.length ≠ b.length then
    .error (.width a.length b.length)
  else
    resolveBusAux 0 a b

/-- `TriStateBus::resolve` 的隔离契约。 -/
structure BusResolveRefines (a b : List TriState)
    (res : Except BusError (List TriState)) : Prop where
  /-- 宽度不等时精确返回宽度错误。 -/
  width_error : a.length ≠ b.length → res = .error (.width a.length b.length)
  /-- 成功时输出长度与两边宽度一致。 -/
  ok_length : ∀ out, res = .ok out →
      out.length = a.length ∧ a.length = b.length
  /-- 成功时每个 lane 的输出就是该 lane `resolve` 的值。 -/
  ok_pointwise : ∀ out, res = .ok out → ∀ i, i < a.length →
      ∃ v, out.getD i .HighZ = v ∧
        resolveModel (a.getD i .HighZ) (b.getD i .HighZ) = .ok v
  /-- 返回冲突时 lane 在下标范围内，且之前每个 lane 都解析成功。 -/
  conflict_sound : ∀ lane l r, res = .error (.conflict lane l r) →
      lane < a.length ∧ a.length = b.length ∧
      resolveModel (a.getD lane .HighZ) (b.getD lane .HighZ) =
        .error { left := l, right := r } ∧
      ∀ i, i < lane →
        ∃ v, resolveModel (a.getD i .HighZ) (b.getD i .HighZ) = .ok v
  /-- 等宽时成功当且仅当每个 lane 都存在成功解析值。 -/
  ok_iff_pointwise : a.length = b.length →
      ((∃ out, res = .ok out) ↔
        ∀ i, i < a.length →
          ∃ v, resolveModel (a.getD i .HighZ) (b.getD i .HighZ) = .ok v)

end TriStateSpec
end TritFormal
