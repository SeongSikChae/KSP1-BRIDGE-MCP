module

public import CouplingModel.Separation

/-! 도킹 포트가 서로 끌고 붙는 조건, 끄는 힘, 뗀 뒤 다시 끌기까지의 상태. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

/-- 붙는 자리와 방향. 도킹 포트에서는 노드(게임 `nodeTransform`)다. -/
structure NodeFrame (α : Type) where
  place : V3 α
  forward : V3 α
  up : V3 α
  right : V3 α

section Pull

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 포트가 끄는 세기. 차례로 게임 `acquireForce`, `acquireTorque`, `acquireTorqueRoll`,
`acquireForceTweak`(%)다. -/
structure PullSetting (α : Type) where
  force : α
  torque : α
  rollTorque : α
  percent : α

def PullSetting.share (s : PullSetting α) : α := 0.5 * (s.percent * 0.01)

/-- 포트의 부품이 물리 프레임 하나에 받는 힘과, 힘과 따로 받는 회전력. -/
structure Pull (α : Type) where
  push : Push α
  twist : V3 α

/-- 노드 거리의 제곱에 반비례하는 배수. 거리의 제곱이 0.05보다 작으면 더 커지지 않는다. -/
def closeness (gap : V3 α) : α := 1 / greatest (gap.dot gap) 0.05

/-- 세기가 `s`인 포트 `own`이 `other` 쪽으로 받는 것. 게임은 부품마다 그 부품 포트의 세기를 쓴다. -/
def pullToward (s : PullSetting α) (own other : NodeFrame α) : Pull α :=
  let gap := other.place - own.place
  let scale := closeness gap * s.share
  let opposed (v : V3 α) : V3 α := (-1 : α) • v
  { push := ⟨own.place, (scale * s.force) • gap⟩
    twist := (scale * s.torque) • own.forward.cross (opposed other.forward) +
      (scale * s.rollTorque) • own.up.cross (opposed other.up) }

/-- 한 점 둘레의 회전력. -/
def Pull.torque (p : Pull α) (center : V3 α) : V3 α := torqueAbout center [p.push] + p.twist

end Pull

variable {α : Type} [AngleNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 두 노드가 닿았다고 보는 한계. -/
structure ContactLimit (α : Type) where
  range : α
  forwardDot : α
  rollDot : α

/-- `step`보다 큰 동안 `step`을 빼며, 많아야 `count`번 뺀다. -/
def reduceAngle (step : α) : Nat → α → α
  | 0, angle => angle
  | count + 1, angle =>
    if OrderedNum.lt step angle then reduceAngle step count (angle - step) else angle

/-- 회전의 한계와 견주는 값. `snapStep`은 게임 `snapRotation`이 켜졌을 때의 `snapOffset`(°)이다. 켜졌으면 두 위쪽 방향
사이의 각에서 `snapStep`을 빼고 남은 각의 코사인이라, `snapStep`의 배수에 조금 못 미친 각은 맞지 않은 것이 된다.
게임은 몇 번이든 빼고 여기서는 360번까지 빼므로 `snapStep`이 1°보다 작은 양수이면 다를 수 있다. -/
def rollMatch (snapStep : Option α) (own other : NodeFrame α) : α :=
  let upDot := own.up.dot other.up
  match snapStep with
  | none => upDot
  | some degrees =>
    let between := AngleNum.atan2 (Num.sqrt (greatest 0 (1 - upDot * upDot))) upDot
    let angle := if OrderedNum.lt 0 (own.up.dot other.right) then 2 * Num.pi - between else between
    let step := degrees * Num.pi / 180
    Num.cos (if OrderedNum.lt 0 step then reduceAngle step 360 angle else angle)

/-- 두 노드가 `limit` 안에서 마주 보는지. 세 한계와 같은 값은 들지 않는다. -/
def isContact (limit : ContactLimit α) (snapStep : Option α) (own other : NodeFrame α) : Bool :=
  let gap := own.place - other.place
  OrderedNum.lt (gap.dot gap) (limit.range * limit.range) &&
    OrderedNum.lt limit.forwardDot (own.forward.dot ((-1 : α) • other.forward)) &&
    OrderedNum.lt limit.rollDot (rollMatch snapStep own other)

/-- 다른 포트와 붙어 있지 않은 포트의 상태와, 막 붙은 상태. -/
inductive PortPhase
  /-- 게임 `Ready`. -/
  | ready
  /-- 게임 `Acquire`. 두 부품에 끄는 힘을 준다. -/
  | pulling
  /-- 게임 `Acquire (dockee)`. 상대 포트가 끈다. -/
  | pulled
  /-- 게임 `Docked (docker)`, `Docked (dockee)`, `Docked (same vessel)`. -/
  | docked
  /-- 게임 `Disengage`. 뗀 뒤 상대에게서 충분히 멀어지지 않았다. -/
  | disengaged
  deriving DecidableEq, Repr

structure DockingPort (α : Type) where
  phase : PortPhase
  node : NodeFrame α
  /-- 포트 부품의 강체의 속도. -/
  velocity : V3 α
  isOnRails : Bool
  /-- 게임 `nodeType`에 적힌 크기들. -/
  sizes : List String
  /-- 게임 `gendered`가 켜졌으면 `genderFemale`. -/
  isFemale : Option Bool
  snapStep : Option α
  acquire : ContactLimit α
  capture : ContactLimit α
  /-- 게임 `captureMaxRvel`(m/s). -/
  maxCaptureSpeed : α
  /-- 게임 `minDistanceToReEngage`(m). -/
  reengageDistance : α

/-- 두 포트가 서로 붙을 수 있는 종류인지. -/
def DockingPort.fits (own other : DockingPort α) : Bool :=
  own.sizes.any (other.sizes.contains ·) &&
    (match own.isFemale, other.isFemale with
      | none, none => true
      | some a, some b => a != b
      | _, _ => false) &&
    match own.snapStep, other.snapStep with
    | none, none => true
    | some a, some b => isSame a b
    | _, _ => false

/-- `own`이 `other`를 찾아 끌기를 시작하는지. 거리와 방향의 한계는 찾는 포트의 것이다. -/
def DockingPort.startsPull (own other : DockingPort α) : Bool :=
  own.phase == .ready && other.phase == .ready && !own.isOnRails && !other.isOnRails &&
    own.fits other && isContact own.acquire own.snapStep own.node other.node

/-- `own`이 `other`와 붙는지. 같은 기체의 포트끼리는 속도를 보지 않는다. -/
def DockingPort.captures (own other : DockingPort α) (isSameVessel : Bool) : Bool :=
  let relative := own.velocity - other.velocity
  own.phase == .pulling && isContact own.capture own.snapStep own.node other.node &&
    (isSameVessel ||
      !OrderedNum.lt (own.maxCaptureSpeed * own.maxCaptureSpeed) (relative.dot relative))

/-- 두 노드가 `limit`보다 멀리 떨어졌는지. -/
def isBeyond (limit : α) (gap : V3 α) : Bool := OrderedNum.lt (limit * limit) (gap.dot gap)

/-- 다른 기체의 포트 `other`만 가까이 있을 때 `own`의 다음 상태. `staysAfterDocking`은 붙으면 `own`의 기체가 남는지다.
붙은 뒤의 상태는 바꾸지 않는다. -/
def DockingPort.nextPhase (own other : DockingPort α) (staysAfterDocking : Bool) : PortPhase :=
  if own.phase == .docked then .docked
  else if own.phase != .ready && isBeyond own.reengageDistance (other.node.place - own.node.place)
    then .ready
  else if own.startsPull other then if staysAfterDocking then .pulled else .pulling
  else if own.captures other false || other.captures own false then .docked
  else own.phase

/-- 거리 `gap`에서 `speed`로 곧게 벌어지는 두 노드가 `limit`만큼 떨어지기까지의 시간. -/
def reengageTime (limit gap speed : α) : α := (limit - gap) / speed

end CouplingModel
