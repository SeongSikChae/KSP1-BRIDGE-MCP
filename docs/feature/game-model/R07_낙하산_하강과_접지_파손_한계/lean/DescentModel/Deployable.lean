module

public import AeroModel

/-! 태양 전지, 안테나, 라디에이터처럼 펼치는 부품이 부러지는 조건. -/

@[expose] public section

namespace DescentModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

inductive Extension
  | retracted
  /-- 펴지거나 접히는 중 -/
  | moving
  | extended
  | broken
  deriving DecidableEq, Repr

/-- 펼치는 부품의 값. -/
structure DeployablePart (α : Type) where
  /-- 바람에 견디는 동압(kPa). -/
  windResistance : α
  /-- 견디는 가속도(G). 한계가 없으면 `none`이다. -/
  geeResistance : Option α
  /-- 견디는 충돌 속력(m/s). -/
  impactResistance : α
  /-- 태양이나 상대를 따라 도는 부품이 접혀 있을 때 견디는 충돌 속력(m/s). -/
  retractedImpactResistance : α
  isTracking : Bool
  /-- 바람과 가속도로 부러질 수 있다. -/
  isBreakable : Bool
  /-- 자기 강체가 있다. 없으면 충돌로 부러지지 않는다. -/
  hasRigidbody : Bool
  /-- 판이 보는 방향(길이 1). 돌거나 떨어져 나갈 판이 없으면 `none`이고 부러지지 않는다. -/
  facing : Option (V3 α)
  /-- 판이 바람과 나란해도 이만큼은 맞은 것으로 친다. 안테나는 0.5, 나머지는 0.1875다. -/
  leastExposure : α

/-- 물리 프레임 하나에서 펼치는 부품이 보는 값. -/
structure DeployableSurroundings (α : Type) where
  /-- 공기와 물의 동압의 합(kPa). -/
  dynamicPressure : α
  /-- 기체의 표면 속도. -/
  velocity : V3 α
  /-- 기체의 가속도계 값(G). -/
  geeForce : α
  isShielded : Bool
  /-- 기체의 물리가 멈춰 있거나 레일이다. -/
  isHeld : Bool

/-- 바람을 맞는 정도. -/
def DeployablePart.exposure (p : DeployablePart α) (velocity facing : V3 α) : α :=
  greatest p.leastExposure (Num.abs ((unit velocity).dot facing))

def DeployablePart.breaksFromWind (p : DeployablePart α) (s : DeployableSurroundings α) : Bool :=
  !s.isShielded && !OrderedNum.lt s.dynamicPressure p.windResistance &&
    p.facing.any fun facing =>
      OrderedNum.lt p.windResistance (p.exposure s.velocity facing * s.dynamicPressure)

def DeployablePart.breaksFromGee (p : DeployablePart α) (s : DeployableSurroundings α) : Bool :=
  p.facing.isSome && p.geeResistance.any fun limit => OrderedNum.lt limit s.geeForce

/-- 물리 프레임 하나 뒤의 펼침 상태. -/
def DeployablePart.frame (p : DeployablePart α) (s : DeployableSurroundings α) (e : Extension) :
    Extension :=
  if p.isBreakable ∧ s.isHeld = false ∧ e ≠ .retracted ∧
      (p.breaksFromWind s || p.breaksFromGee s) then .broken
  else e

/-- 상대 속력 `speed`로 부딪힌 뒤의 펼침 상태. -/
def DeployablePart.strike (p : DeployablePart α) (isOnRails : Bool) (speed : α) (e : Extension) :
    Extension :=
  let limit := if p.isTracking && e = .retracted then p.retractedImpactResistance
    else p.impactResistance
  if p.hasRigidbody ∧ OrderedNum.lt limit speed ∧ p.facing.isSome ∧ isOnRails = false then .broken
  else e

end DescentModel
