module

public import AeroModel.Performance
public import DescentModel.Canopy

/-! 낙하산을 편 기체가 곧게 내려가는 속력. -/

@[expose] public section

namespace DescentModel

open OrbitModel AeroModel

/-- 곧게 내려가는 기체. -/
structure Craft (α : Type) where
  /-- 기체 전체의 질량(t). -/
  mass : α
  /-- 낙하산이 아닌 부품. -/
  parts : List (VesselPart α)
  chutes : List (MountedChute α)
  /-- 기체에서 본, 내려가는 방향(길이 1). -/
  down : V3 α

section

variable {α : Type} [OrderedNum α]

/-- 기체가 `velocity`로 움직일 때 공기에서 받는 힘. 낙하산은 항력만 넣는다. -/
def Craft.airForce (c : Craft α) (air : Air α) (velocity : V3 α) : V3 α :=
  forceTogether air c.parts velocity + sumVectors (c.chutes.map fun m => m.faceDrag air velocity)

/-- 속력 `speed`로 내려갈 때의 항력(kN). -/
def Craft.drag (c : Craft α) (air : Air α) (speed : α) : α :=
  dragOf (c.airForce air (speed • c.down)) (speed • c.down)

/-- 공기의 마하수와 밀도·속도 보정에서, 동압이 1 kPa일 때의 항력(kN). -/
def Craft.dragPerPressure (c : Craft α) (air : Air α) : α :=
  dragOf (c.airForce { air with density := Num.ofNat 2000 } c.down) c.down

/-- 고도 `altitude`에서 속력 `speed`로 내려갈 때의 항력. 마하수와 밀도·속도 보정이 속력에 따라 바뀐다. -/
def Craft.dragAt (c : Craft α) (a : Atmosphere α) (altitude offset speed : α) : α :=
  c.drag (a.around altitude offset speed) speed

/-- 내려가는 쪽의 가속도(m/s²). `gravity`는 표면에서 본 중력가속도다. -/
def Craft.sinking (c : Craft α) (gravity drag : α) : α := gravity - drag / c.mass

end

/-- 항력이 무게와 같은 속력(하강 속도). `drag`는 속력마다의 항력이다. -/
def IsDescentSpeed (drag : ℝ → ℝ) (weight speed : ℝ) : Prop := 0 < speed ∧ drag speed = weight

end DescentModel
