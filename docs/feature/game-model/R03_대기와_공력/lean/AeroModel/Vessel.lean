module

public import AeroModel.Lift

/-! 부품의 힘과 기체 전체의 힘. -/

@[expose] public section

namespace AeroModel

open OrbitModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 기체 둘레의 공기. 기체의 모든 부품이 같은 값을 쓴다. -/
structure Air (α : Type) where
  density : α
  mach : α
  /-- 밀도·속도 보정. -/
  densitySpeedFactor : α

/-- 고도와 기온 치우침, 기체 속력에서 정한 공기. 게임은 `speed`에 최근 물리 프레임 10개의 평균 속도를 쓴다. -/
def Atmosphere.around (a : Atmosphere α) (altitude offset speed : α) : Air α :=
  let density := a.density altitude offset
  ⟨density, machNumber (a.soundSpeed altitude offset) speed,
    densitySpeedFactor gameDensitySpeedCurve density speed⟩

/-- 기체 좌표에서 본 부품 좌표축(길이 1이고 서로 수직). -/
structure Axes (α : Type) where
  right : V3 α
  up : V3 α
  forward : V3 α

def Axes.toPart (a : Axes α) (v : V3 α) : V3 α := ⟨v.dot a.right, v.dot a.up, v.dot a.forward⟩

def Axes.toVessel (a : Axes α) (v : V3 α) : V3 α := v.x • a.right + v.y • a.up + v.z • a.forward

structure VesselPart (α : Type) where
  axes : Axes α
  /-- 노드에 붙은 부품이 가린 뒤의 여섯 면. -/
  faces : Faces α
  /-- 여섯 면의 항력을 받는다(게임 `dragModelType`이 `none`이 아니다). -/
  hasFaceDrag : Bool
  isShielded : Bool
  /-- 날개·조종면·에어브레이크 모듈. 법선과 경첩은 기체 좌표다. 자기 속도로 동압을 정하는 회전날개의 날은 들지
  않는다. -/
  surfaces : List (ControlSurface α)
  bodyLift : BodyLift α

/-- 부품이 공기 흐름에 내놓는 항력 면적. -/
def VesselPart.exposedDragArea (p : VesselPart α) (mach : α) (velocity : V3 α) : α :=
  if p.isShielded || !p.hasFaceDrag then 0
  else dragArea gameDragCurves mach p.faces (p.axes.toPart (unit velocity))

/-- 여섯 면이 받는 항력. -/
def VesselPart.faceDrag (p : VesselPart α) (air : Air α) (velocity : V3 α) : V3 α :=
  (-(dynamicPressure air.density velocity.norm * air.densitySpeedFactor * dragScale *
    p.exposedDragArea air.mach velocity)) • unit velocity

def sumVectors (forces : List (V3 α)) : V3 α := forces.foldr (· + ·) zeroVector

/-- 날개·조종면·에어브레이크가 받는 힘. -/
def VesselPart.surfaceForce (p : VesselPart α) (air : Air α) (velocity : V3 α) : V3 α :=
  if p.isShielded then zeroVector
  else sumVectors (p.surfaces.map fun s =>
    s.force ⟨velocity, dynamicPressure air.density velocity.norm, air.mach⟩)

def VesselPart.bodyForce (p : VesselPart α) (air : Air α) (velocity : V3 α) : V3 α :=
  if p.isShielded then zeroVector
  else p.axes.toVessel (bodyLiftForce bodyLiftCurves (dynamicPressure air.density velocity.norm)
    air.mach p.bodyLift p.faces (p.axes.toPart (unit velocity)))

/-- 속도 `velocity`로 움직이는 부품이 공기에서 받는 힘. -/
def VesselPart.force (p : VesselPart α) (air : Air α) (velocity : V3 α) : V3 α :=
  p.faceDrag air velocity + p.surfaceForce air velocity + p.bodyForce air velocity

/-- 부품마다 그 부품의 속도를 함께 준 기체가 공기에서 받는 힘. -/
def vesselForce (air : Air α) (parts : List (VesselPart α × V3 α)) : V3 α :=
  sumVectors (parts.map fun (part, velocity) => part.force air velocity)

/-- 부품마다 그 부품의 속도를 함께 준 기체의 여섯 면 항력의 합. -/
def vesselFaceDrag (air : Air α) (parts : List (VesselPart α × V3 α)) : V3 α :=
  sumVectors (parts.map fun (part, velocity) => part.faceDrag air velocity)

/-- 질량 중심이 `velocity`로 움직이며 각속도 `spin`(rad/s)으로 도는 기체에서, 질량 중심으로부터 `offset`에 있는
부품의 속도. -/
def velocityAt (velocity spin offset : V3 α) : V3 α := velocity + spin.cross offset

/-- 힘에서 진행 방향의 반대쪽 성분(항력). -/
def dragOf (force velocity : V3 α) : α := -(force.dot (unit velocity))

/-- 힘에서 진행 방향에 수직인 성분의 크기(양력). -/
def liftOf (force velocity : V3 α) : α := (perpendicular force (unit velocity)).norm

end AeroModel
