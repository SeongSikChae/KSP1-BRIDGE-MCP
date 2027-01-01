module

public import WaterModel.Floating

/-! 물이 부품의 움직임을 막는 감쇠와, 물속의 날개와 몸통이 받는 힘. 속도는 m/s, 압력은 kPa, 힘은 kN이다. -/

@[expose] public section

namespace WaterModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 프레임 사이에 이어지는, 부품과 물의 접촉. -/
structure WaterContact (α : Type) where
  /-- 물의 저항에 곱하는 배수(게임 `submergedDragScalar`). -/
  dragMultiplier : α
  /-- 물속의 양력에 곱하는 배수(게임 `submergedLiftScalar`). -/
  liftMultiplier : α
  /-- 물에 닿은 뒤 지난 시간(s). 3초를 넘으면 더 세지 않는다. -/
  elapsed : α
  isWet : Bool

/-- 부품이 생길 때의 접촉. 아직 물에 닿은 적이 없다. -/
def WaterContact.initial : WaterContact α := ⟨4.5, 0, 0, false⟩

/-- 물에 닿은 지 3초가 안 됐다. -/
def WaterContact.isEarly (c : WaterContact α) : Bool := OrderedNum.lt c.elapsed 3

/-- 움직임이 얼마나 수직인지(0~1). 부품의 속도와 기체의 표면 속도 가운데 더 수직인 쪽이다. -/
def steepness (up partVelocity vesselVelocity : V3 α) : α :=
  let slope (v : V3 α) := if OrderedNum.lt 0 v.norm then Num.abs ((unit v).dot up) else 1
  greatest (slope partVelocity) (slope vesselVelocity)

/-- 물 밖에 있거나 느릴 때 저항 배수가 다가가는 값. -/
def WaterContact.dragCeiling (c : WaterContact α) (steep : α) : α :=
  if c.isEarly then 4.5 * (0.5 + steep) else 4.5

/-- 물에 닿은 첫 프레임의 저항 배수의 상한. -/
def entryLimit (ceiling steep : α) : α := (0.05 + steep * 0.95) * (ceiling - 0.15) + 0.15

/-- 길이 `dt`(s)인 프레임 하나 뒤의 접촉. `speed`는 부품의 속력이고, `isWet`은 이 프레임에 부품이 조금이라도 잠겼다는
뜻이다. -/
def WaterContact.step (c : WaterContact α) (dt speed steep : α) (isWet : Bool) : WaterContact α :=
  let isSettling := c.isWet && !OrderedNum.lt speed 1.6
  let ceiling := c.dragCeiling steep
  let rate := 0.25 * dt
  let drag :=
    if isSettling then
      if c.isEarly then c.dragMultiplier
      else if OrderedNum.lt 0.15 c.dragMultiplier then
        greatest 0.15
          (c.dragMultiplier + (0.15 - c.dragMultiplier) * (2 - steep * 1.25) * rate)
      else 0.15
    else if OrderedNum.lt c.dragMultiplier ceiling then
      least ceiling (c.dragMultiplier + (ceiling - c.dragMultiplier) * rate)
    else ceiling
  let lift :=
    if isSettling then
      if c.isEarly then c.liftMultiplier
      else if OrderedNum.lt c.liftMultiplier 0.025 then
        least 0.025 (c.liftMultiplier + (0.025 - c.liftMultiplier) * rate)
      else 0.025
    else greatest 0 (c.liftMultiplier - c.liftMultiplier * rate)
  { dragMultiplier :=
      if isWet && c.isEarly && !c.isWet then least drag (entryLimit ceiling steep) else drag
    liftMultiplier := lift
    elapsed := if !c.isWet then 0 else if c.isEarly then c.elapsed + dt else c.elapsed
    isWet := isWet }

/-- 물속의 부품이 움직이는 모습. -/
structure WaterMotion (α : Type) where
  /-- 부품의 속력. -/
  speed : α
  /-- 기체의 표면 속력. -/
  vesselSpeed : α
  steep : α
  /-- 부품의 항력 면적(m²). 진행 방향에서 본 `AeroModel.dragArea`다. -/
  dragArea : α
  /-- t. -/
  mass : α

/-- 물이 거는 감쇠(1/s). 물리 엔진은 프레임마다 부품의 속도에 1 − 감쇠 × 프레임의 길이를 곱한다. `before`와 `after`는
이 프레임 앞뒤의 접촉이고 `share`는 잠긴 비율이다. -/
def waterDamping (density : α) (before after : WaterContact α) (m : WaterMotion α)
    (share : α) : α :=
  let isFast := !OrderedNum.lt m.speed 0.4 && !OrderedNum.lt (m.vesselSpeed * 1.5) m.speed
  let base :=
    if isFast then
      0.5 * density * m.speed * m.dragArea * dragScale * after.dragMultiplier * share /
        (if isSame m.mass 0 then 0.1 else m.mass)
    else 2
  let entry := if before.isEarly && OrderedNum.lt 0.5 m.steep then m.steep - 0.5 else 0
  if after.isWet then base + entry else 0

/-- 물의 동압. `speed`는 부품의 속력이다. -/
def waterDynamicPressure (density speed : α) : α := dynamicPressure (density * 1000) speed

/-- 물속의 날개나 조종면이 받는 힘. `velocity`는 그 면의 속도, `pressure`는 물의 동압이다. 부품이 조금이라도 잠기면 공기에서는
힘을 받지 않는다. -/
def waterSurfaceForce (c : ControlSurface α) (velocity : V3 α) (mach pressure share : α)
    (contact : WaterContact α) : V3 α :=
  let liftOnly := { c with surface := { c.surface with hasOwnDrag := false } }
  let liftFlow : SurfaceFlow α := ⟨velocity, pressure * share * contact.liftMultiplier, mach⟩
  let dragFlow : SurfaceFlow α := ⟨velocity, pressure * share * contact.dragMultiplier, mach⟩
  liftOnly.force liftFlow + (c.force dragFlow - liftOnly.force dragFlow)

/-- 물속의 몸통이 받는 양력. 부품 좌표로 적고, `flow`는 부품에서 본 진행 방향(길이 1)이다. -/
def waterBodyLift (body : BodyLift α) (faces : Faces α) (flow : V3 α) (mach pressure share : α)
    (contact : WaterContact α) : V3 α :=
  bodyLiftForce bodyLiftCurves (pressure * share * contact.liftMultiplier) mach body faces flow

end WaterModel
