module

public import PropulsionModel.Propellant

/-! RCS 추력기. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

structure RcsNozzle (α : Type) where
  /-- 분사 방향(길이 1). -/
  direction : V3 α
  /-- 기체의 질량 중심에서 본 자리. -/
  offset : V3 α
  /-- 정밀 모드가 입력에 곱하는 배율. 정밀 모드가 아니면 1이다. -/
  precision : α

structure Rcs (α : Type) where
  /-- 진공에서 노즐 하나가 내는 가장 큰 추력(kN). -/
  maxThrust : α
  /-- 비추력(s). 가로축은 기압(atm). -/
  ispCurve : List (Key α)
  ignitionThreshold : α
  nozzles : List (RcsNozzle α)

/-- 이동과 회전의 조종 입력은 크기가 이보다 작으면 0으로 보고, 노즐은 받은 입력이 이보다 커야 추력을 낸다. -/
def rcsDeadZone : α := 0.05

/-- 플레이어가 RCS에 켜 둔 이동 축과 설정. 축의 이름은 게임의 조종 입력 `X`, `Y`, `Z`를 따른다. -/
structure RcsTranslation where
  usesX : Bool
  usesY : Bool
  usesZ : Bool
  /-- 앞뒤 입력(`Z`)이 없을 때 메인 스로틀을 앞으로 미는 입력으로 쓴다. -/
  usesThrottle : Bool

/-- 조종 입력 `control`(게임 `X`, `Y`, `Z`)과 메인 스로틀에서 정한, RCS의 이동 입력. 결과는 기체 좌표이고 `y`가 앞뒤다. -/
def rcsMove (s : RcsTranslation) (control : V3 α) (mainThrottle : α) : V3 α :=
  let isSmall (input : α) := OrderedNum.lt (Num.abs input) rcsDeadZone
  let followed (isUsed : Bool) (input : α) := if isUsed && !isSmall input then input else 0
  let alongNose :=
    if !isSmall control.z then control.z
    else if s.usesThrottle then greatest (-1) (least 1 (control.z - mainThrottle))
    else 0
  ⟨followed s.usesX control.x, if s.usesZ then alongNose else 0, followed s.usesY control.y⟩

structure RcsInput (α : Type) where
  /-- RCS와 모듈이 켜져 있고, 가려져서 막힌 상태가 아니다. -/
  isOn : Bool
  /-- 이동 입력(`rcsMove`). -/
  move : V3 α
  /-- 축별 설정을 반영하고 0.05보다 작은 성분을 0으로 한 뒤의 회전 입력. -/
  turn : V3 α
  /-- 노즐의 입력이 이 값 이상이면 1로 올린다. 이 기능을 끄면 `none`이다. -/
  fullFrom : Option α
  /-- 추력 제한(0~1). -/
  limit : α
  /-- kPa. -/
  pressure : α
  /-- 프레임의 길이(s). -/
  dt : α

/-- `v`에서 `normal`에 나란한 성분을 뺀 것. -/
def ontoPlane (v normal : V3 α) : V3 α :=
  if OrderedNum.lt 0 (normal.dot normal) then
    v - (v.dot normal / normal.dot normal) • normal
  else v

/-- 회전 입력 `turn`에 따라 노즐의 자리가 움직이려는 방향. -/
def turnDirection (turn offset : V3 α) : V3 α := turn.cross (unit (ontoPlane offset turn))

/-- 노즐이 받는 입력. -/
def RcsNozzle.input (n : RcsNozzle α) (i : RcsInput α) : α :=
  let raw := least 1 (greatest 0 (n.direction.dot (turnDirection i.turn n.offset)) +
    greatest 0 (n.direction.dot i.move))
  let raised := match i.fullFrom with
    | none => raw
    | some least => if OrderedNum.lt raw least then raw else 1
  raised * n.precision

/-- 입력 1, 추력 제한 1일 때 노즐 하나의 소모량(t/s). -/
def Rcs.maxFlow (r : Rcs α) : α := r.maxThrust / (evaluate r.ispCurve 0 * standardGravity)

structure RcsFrame (α : Type) where
  /-- kN. -/
  thrust : α
  /-- 이 프레임에 쓴 추진제 질량(t). -/
  usedMass : α
  propellants : List (Propellant α)

/-- 입력 `input`을 받은 노즐 하나의 한 물리 프레임. -/
def Rcs.nozzleFrame (r : Rcs α) (i : RcsInput α) (propellants : List (Propellant α))
    (input : α) : RcsFrame α :=
  let flow := r.maxFlow * input * i.limit
  let units := mixtureUnits propellants (flow * i.dt)
  if !i.isOn || !OrderedNum.lt rcsDeadZone input || isSame units 0 ||
      isDeprived r.ignitionThreshold units propellants then ⟨0, 0, propellants⟩
  else
    let drawn := drawAveraged units propellants
    ⟨flow * drawn.share * (evaluate r.ispCurve (inAtmospheres i.pressure) * standardGravity),
      drawn.usedMass, drawn.remaining⟩

structure RcsTotal (α : Type) where
  /-- 기체를 미는 힘(kN). -/
  force : V3 α
  usedMass : α
  propellants : List (Propellant α)

/-- 노즐들을 차례로 켠 한 물리 프레임. -/
def Rcs.frameFrom (r : Rcs α) (i : RcsInput α) :
    List (RcsNozzle α) → List (Propellant α) → RcsTotal α
  | [], propellants => ⟨zeroVector, 0, propellants⟩
  | n :: rest, propellants =>
    let one := r.nozzleFrame i propellants (n.input i)
    let others := r.frameFrom i rest one.propellants
    ⟨(-one.thrust) • n.direction + others.force, one.usedMass + others.usedMass, others.propellants⟩

/-- 모든 노즐의 한 물리 프레임. 노즐은 차례로 추진제를 받는다. -/
def Rcs.frame (r : Rcs α) (i : RcsInput α) (propellants : List (Propellant α)) : RcsTotal α :=
  r.frameFrom i r.nozzles propellants

end PropulsionModel
