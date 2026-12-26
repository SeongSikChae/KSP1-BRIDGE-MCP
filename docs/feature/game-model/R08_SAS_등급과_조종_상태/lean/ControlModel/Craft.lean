module

public import ControlModel.Command

/-! 조종원마다의 상태와 수준, 기체 전체의 조종 수준. -/

@[expose] public section

namespace ControlModel

/-- 지상 실험 제어 장치(게임 `ModuleGroundExpControl`). -/
structure GroundControl where
  /-- 실험 장치 묶음에 들어 있다. -/
  isInCluster : Bool
  /-- 묶음에 전력이 모자라지 않는다. -/
  isPowered : Bool
  isEnabled : Bool
  isDeployed : Bool

/-- 기체를 조종하게 해 주는 것. 게임에는 이 셋뿐이다. -/
inductive ControlSource (α : Type) where
  | command (part : CommandPart α) (use : CommandUse α)
  /-- 외부 좌석. 앉은 사람이 없을 수 있다. -/
  | seat (occupant : Option CrewMember)
  | ground (device : GroundControl)

variable {α : Type} [Mul α] [LT α] [DecidableLT α] [OfScientific α]

/-- 통신 객체가 모으는 상태. 외부 좌석과 지상 실험 제어 장치는 신호를 보지 않는다. -/
def ControlSource.state (signal : Signal) : ControlSource α → SourceState
  | .command part use => (part.report use signal).state
  | .seat none => .none
  | .seat (some c) =>
    if c.isInactive then .none else if c.isPilot then .kerbalFull else .kerbalPartial
  | .ground g =>
    if g.isInCluster && g.isPowered && g.isEnabled && g.isDeployed then .probeFull else .none

/-- 부품에 적힌 수준(게임 `Part.isControlSource`). 외부 좌석에 앉은 사람은 직업과 기절을 가리지 않고 전부 조종이고,
지상 실험 제어 장치는 아무것도 적지 않는다. -/
def ControlSource.partLevel (signal : Signal) : ControlSource α → ControlLevel
  | .command part use => (part.report use signal).state.level
  | .seat occupant => if occupant.isSome then .full else .none
  | .ground _ => .none

structure Craft (α : Type) where
  /-- 게임이 부품을 불러왔다. -/
  isLoaded : Bool
  /-- 기체의 종류가 우주인이면 그 우주인. 아니면 없다. -/
  walker : Option CrewMember
  signal : Signal
  sources : List (ControlSource α)
  /-- 수준의 상한(게임 `maxControlLevel`). -/
  maxLevel : ControlLevel

/-- 상한을 넣기 전의 수준. -/
def Craft.rawLevel (c : Craft α) : ControlLevel :=
  match c.walker with
  | some walker => if walker.isInactive then .none else .partialManned
  | none =>
    if c.signal.usesNetwork && c.signal.hasNode then
      (highestState (c.sources.map (·.state c.signal))).level
    else highestLevel (c.sources.map (·.partLevel c.signal))

/-- 기체의 조종 수준. `none`이면 조종할 수 없다. -/
def Craft.level (c : Craft α) : ControlLevel :=
  if !c.isLoaded then .none
  else if c.maxLevel.rank < c.rawLevel.rank then c.maxLevel else c.rawLevel

end ControlModel
