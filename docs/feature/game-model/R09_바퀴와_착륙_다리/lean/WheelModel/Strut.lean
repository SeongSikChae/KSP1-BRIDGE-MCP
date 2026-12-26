module

public import WheelModel.Suspension

/-! 완충 하나가 다리 방향으로 내는 힘과 무게를 받치는 눌림. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [RoundNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 물리 엔진이 쓰는 완충 하나의 값. -/
structure Strut (α : Type) where
  /-- 용수철(kN/m). -/
  spring : α
  /-- 감쇠(kN·s/m). -/
  damper : α
  /-- 완충이 달린 강체가 이 완충에 싣는 무게(kN). -/
  ownWeight : α
  /-- 이동 거리(m). -/
  travel : α
  /-- 힘의 기준점. 이동 거리에 대한 비율이다. -/
  target : α

/-- 지면에 닿은 완충의 눌린 길이가 `depth`(m), 눌리는 속력이 `speed`(m/s)일 때의 완충 힘(kN). 빠르게 펴지는 동안에는
음수이고, 그때 완충은 기체를 지면 쪽으로 당긴다. -/
def Strut.force (s : Strut α) (depth speed : α) : α :=
  s.ownWeight + s.spring * (depth - s.target * s.travel) + s.damper * speed

/-- 용수철이 힘을 내지 않는 눌린 길이(m). 이보다 더 눌린 만큼 용수철이 민다. -/
def Strut.reference (s : Strut α) : α := s.target * s.travel

/-- 멈춘 완충의 힘이 하중 `load`(kN)와 같아지는 눌린 길이(m). -/
def Strut.restingDepth (s : Strut α) (load : α) : α := s.reference + (load - s.ownWeight) / s.spring

/-- 힘의 기준점이 다가가는 자리. -/
def settledTarget (spring ownWeight travel : α) : α :=
  clampBetween 0.1 1 (ownWeight / spring / travel)

/-- 프레임 하나 뒤의 기준점. -/
def nextTarget (current goal : α) : α :=
  if OrderedNum.lt 0.02 (Num.abs (goal - current)) then moveToward current goal 0.02 else goal

/-- 바퀴 충돌체에 넘긴 용수철과 감쇠에서 물리 엔진이 쓰는 값. 기준점은 다 다가간 자리다. -/
def settledStrut (passedSpring passedDamper ownWeight travel : α) : Strut α :=
  let spring := greatest (greatest (ownWeight / travel) 0.1) passedSpring
  { spring, damper := greatest passedDamper 0.1, ownWeight, travel
    target := settledTarget spring ownWeight travel }

/-- 게임이 넘긴 값에서 물리 엔진이 쓰는 완충. 기준점은 다 다가간 자리다. -/
def SuspensionState.strut (h : SuspensionState α) (p : SuspensionPart α) (ownWeight : α) :
    Strut α :=
  settledStrut h.passedSpring h.passedDamper ownWeight p.travel

/-- 완충 하나가 `load`(kN)를 받칠 때의 몫당 하중. 다리 강체의 무게를 뺀 하중을 세기 배수 × 용수철에 쓰는 하중(t)으로
나눈다. -/
def Strut.loadPerShare (u : Strut α) (p : SuspensionPart α) (s : SuspensionSite α)
    (springTweak load depth : α) : α :=
  (load - u.ownWeight) / (springTweak * p.sprungLoad s depth)

/-- 눌린 길이가 `depth`일 때 게임이 자동으로 정하는 세기의 완충. 넘긴 값이 구한 값과 같을 때다. -/
def SuspensionPart.strutAt (p : SuspensionPart α) (s : SuspensionSite α)
    (springTweak damperTweak autoBoost ownWeight depth : α) : Strut α :=
  settledStrut (p.spring s springTweak autoBoost depth)
    (p.damper s springTweak damperTweak autoBoost depth) ownWeight p.travel

/-- 완충 하나가 `mass`(t)를 받치고 중력가속도가 `gravity`(m/s²)일 때, 처음 내려앉는 동안 이동 거리 끝까지 눌리지 않는 접지
속력의 제곱(m²/s²)의 한계. 정지 눌림에서 이동 거리 끝까지 남은 길이로 구한다. -/
def Strut.touchLimit (s : Strut α) (mass gravity : α) : α :=
  let rest := s.restingDepth (mass * gravity)
  let spare := s.travel - rest
  greatest (s.spring / mass) (s.damper / mass * (s.damper / mass)) * (spare * spare) -
    s.spring / mass * (rest * rest)

end WheelModel
