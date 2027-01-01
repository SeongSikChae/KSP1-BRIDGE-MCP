module

public import KerbalModel.Movement

/-! 분사팩의 힘과 회전력, 추진제 소모, 추진제로 얻는 속도 변화. 힘은 kN, 회전력은 kN·m이다. -/

@[expose] public section

namespace KerbalModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type}

attribute [local instance] wholeLiteral decimalLiteral

/-- 우주인 cfg의 분사팩 값과 추진제의 밀도. -/
structure Jetpack (α : Type) where
  linearPower : α
  rotationPower : α
  /-- 힘과 회전력에 곱하는 수(게임 `massMultiplier`). -/
  forceScale : α
  /-- 크기 1인 입력이 1초에 쓰는 추진제(단위). -/
  consumption : α
  /-- 추진제 한 단위의 질량(t). -/
  density : α

/-- 물리 프레임 하나에서 분사팩이 받는 입력과 우주인의 상태. -/
structure PackControl (α : Type) where
  /-- 미는 입력. 여러 키를 함께 누르면 길이가 1을 넘는다. -/
  push : V3 α
  /-- 자세 제어가 정한 회전 입력(게임 `cmdRot`). -/
  turn : V3 α
  /-- 추력 제한(0과 1 사이). -/
  limit : α
  isPackOn : Bool
  isOnRails : Bool
  /-- 공사하며 부품을 들고 있어 움직임이 막혔다. -/
  isMoveLocked : Bool
  posture : Posture

/-- 우주인의 질량(t)과 남은 추진제(단위). -/
structure PackLoad (α : Type) where
  mass : α
  fuel : α

section Frame

variable [OrderedNum α]

def PackControl.canPush (c : PackControl α) (fuel : α) : Bool :=
  c.isPackOn && !c.isOnRails && !c.isMoveLocked &&
    (c.posture = .standing || c.posture = .floating) && OrderedNum.lt 0 fuel

def PackControl.canTurn (c : PackControl α) (fuel : α) : Bool :=
  c.isPackOn && !c.isOnRails && c.posture = .floating && OrderedNum.lt 0 fuel

def Jetpack.force (p : Jetpack α) (c : PackControl α) (fuel : α) : V3 α :=
  if c.canPush fuel then (c.limit * p.linearPower * p.forceScale) • c.push else zeroVector

def Jetpack.torque (p : Jetpack α) (c : PackControl α) (fuel : α) : V3 α :=
  if c.canTurn fuel then (c.limit * p.rotationPower * p.forceScale) • c.turn else zeroVector

/-- 추진제를 쓰는 빠르기(단위/s). 회전의 몫은 추력 제한을 곱하지 않는다. -/
def Jetpack.fuelRate (p : Jetpack α) (c : PackControl α) (fuel : α) : α :=
  p.consumption * ((if c.canPush fuel then (c.limit • c.push).norm else 0) +
    if c.canTurn fuel then c.turn.norm else 0)

/-- 길이가 `dt`초인 물리 프레임 하나 뒤의 질량과 추진제. -/
def Jetpack.frame (p : Jetpack α) (c : PackControl α) (dt : α) (l : PackLoad α) : PackLoad α :=
  let fuel := greatest 0 (l.fuel - p.fuelRate c l.fuel * dt)
  ⟨l.mass - (l.fuel - fuel) * p.density, fuel⟩

end Frame

/-- 분사팩의 배기 속도(m/s). -/
def Jetpack.exhaustSpeed [OrderedNum α] (p : Jetpack α) : α :=
  p.linearPower * p.forceScale / (p.consumption * p.density)

/-- 남은 추진제를 모두 미는 데 써서 얻는 속도 변화(m/s). -/
def Jetpack.availableDeltaV [ExpNum α] (p : Jetpack α) (l : PackLoad α) : α :=
  deltaV (p.exhaustSpeed / standardGravity) l.mass (l.mass - l.fuel * p.density)

end KerbalModel
