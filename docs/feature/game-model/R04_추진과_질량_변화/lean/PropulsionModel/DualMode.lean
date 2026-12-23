module

public import PropulsionModel.Engine

/-! 두 방식으로 타는 엔진. 방식마다 엔진이 하나씩 있고 한쪽만 켠다. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

inductive Mode where
  | first
  | second
  deriving DecidableEq

def Mode.other : Mode → Mode
  | .first => .second
  | .second => .first

structure DualEngine (α : Type) where
  engine : Mode → Engine α
  /-- 바꿀 때 스로틀을 넘겨준다. -/
  carriesThrottle : Bool
  /-- 저절로 바꾸는 기능이 있다. -/
  hasAutoSwitch : Bool

structure DualState (α : Type) where
  engine : Mode → EngineState α
  mode : Mode
  isAutoSwitchOn : Bool

def replace {β : Type} (values : Mode → β) (m : Mode) (value : β) : Mode → β :=
  fun n => if n = m then value else values n

/-- 다른 방식으로 바꾼다. 점화해 있었으면 새 쪽을 켜고 옛 쪽을 끈다. -/
def DualEngine.change (d : DualEngine α) (s : DualState α) : DualState α :=
  let old := s.engine s.mode
  let next := s.mode.other
  let lit := if !(s.engine next).isIgnited && old.isIgnited
    then (s.engine next).activate else s.engine next
  let carried := if d.carriesThrottle then { lit with throttle := old.throttle } else lit
  let off := if old.isIgnited then (d.engine s.mode).shutDown old else old
  { s with engine := replace (replace s.engine next carried) s.mode off, mode := next }

/-- 스로틀 1로 켤 수 있다. -/
def Engine.canStart (e : Engine α) (i : EngineInput α) (propellants : List (Propellant α)) : Bool :=
  let multiplier := e.flowMultiplier i.airDensity i.mach
  !OrderedNum.lt multiplier e.flameoutBar &&
    !isDeprived e.ignitionThreshold (mixtureUnits propellants (e.flow 1 multiplier * i.dt)) propellants

/-- 저절로 바꾸는 조건: 기능이 있고, 자동 전환이 켜져 있고, 지금 쪽이 꺼졌고, 다른 쪽은 켤 수 있다. -/
def DualEngine.shouldChange (d : DualEngine α) (i : EngineInput α)
    (propellants : Mode → List (Propellant α)) (s : DualState α) : Bool :=
  d.hasAutoSwitch && s.isAutoSwitchOn && (s.engine s.mode).isFlamedOut &&
    (d.engine s.mode.other).canStart i (propellants s.mode.other)

inductive DualEvent (α : Type) where
  /-- 물리 프레임 하나. -/
  | frame (i : EngineInput α) (propellants : Mode → List (Propellant α))
  /-- 플레이어가 바꾼다. 자동 전환이 꺼진다. -/
  | changeByHand
  | setAutoSwitch (isOn : Bool)
  | activate
  | shutDown
  /-- 게임이 자동 전환 조건을 본다. 같은 종류의 다른 엔진이 이끌고 있으면 보지 않는다. -/
  | check (hasLeader : Bool) (i : EngineInput α) (propellants : Mode → List (Propellant α))
  /-- 같은 기체에서 이끄는 같은 종류의 엔진이 `mode`로 저절로 바뀌었다. -/
  | follow (mode : Mode)

def DualEngine.thrust (d : DualEngine α) (i : EngineInput α)
    (propellants : Mode → List (Propellant α)) (s : DualState α) (m : Mode) : α :=
  ((d.engine m).frame i (propellants m) (s.engine m)).thrust

def DualEngine.next (d : DualEngine α) (s : DualState α) : DualEvent α → DualState α
  | .frame i propellants =>
    { s with engine := fun m => ((d.engine m).frame i (propellants m) (s.engine m)).state }
  | .changeByHand => { d.change s with isAutoSwitchOn := false }
  | .setAutoSwitch isOn => { s with isAutoSwitchOn := isOn && d.hasAutoSwitch }
  | .activate => { s with engine := replace s.engine s.mode (s.engine s.mode).activate }
  | .shutDown =>
    { s with engine := replace s.engine s.mode ((d.engine s.mode).shutDown (s.engine s.mode)) }
  | .check hasLeader i propellants =>
    if !hasLeader && d.shouldChange i propellants s then d.change s else s
  | .follow mode =>
    if d.hasAutoSwitch && s.isAutoSwitchOn && mode ≠ s.mode then d.change s else s

end PropulsionModel
