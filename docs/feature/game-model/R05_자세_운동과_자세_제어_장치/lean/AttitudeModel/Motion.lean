module

public import AttitudeModel.Basic

/-!
기체의 관성, 회전력, 각속도, 자세.

자리와 방향은 기체 좌표(조종 기준 부품의 좌표. `x`는 오른쪽, `y`는 앞, `z`는 배 쪽)로 적는다. 그래서 회전의 `x`, `y`,
`z`는 피치, 롤, 요다. 회전의 부호는 벡터를 게임의 왼손 좌표 성분으로 적었을 때의 것이다.
-/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 따로 움직이는 물체로 다루는 부품. 물리가 없는 부품의 질량은 붙은 부품에 든다. -/
structure RigidPart (α : Type) where
  /-- 자원을 넣은 질량(t). -/
  mass : α
  /-- 부품의 질량 중심. -/
  center : V3 α
  /-- 부품의 원점. -/
  origin : V3 α
  /-- 관성의 주축. -/
  principal : Axes α
  /-- 질량이 1 t일 때의 주축마다의 관성(t·m²). 게임은 부품의 질량을 넣기 전, 1 t인 때의 관성을 적어 둔다. -/
  unitInertia : V3 α
  /-- 게임 `angularDrag`. -/
  angularDrag : α

/-- 부품이 자기 질량 중심 둘레로 갖는 관성. 질량이 1 t보다 작아도 1 t일 때와 같다. -/
def RigidPart.ownInertia (p : RigidPart α) : Matrix3 α :=
  let scale := greatest 1 p.mass
  let along (moment : α) (axis : V3 α) := outer ((scale * moment) • axis) axis
  along p.unitInertia.x p.principal.right + along p.unitInertia.y p.principal.up +
    along p.unitInertia.z p.principal.forward

/-- 질량 `mass`가 `offset`만큼 떨어져 있어 더해지는 관성. -/
def offsetInertia (mass : α) (offset : V3 α) : Matrix3 α :=
  let square := mass * offset.dot offset
  ⟨⟨square, 0, 0⟩, ⟨0, square, 0⟩, ⟨0, 0, square⟩⟩ + outer ((-mass) • offset) offset

def massCenter (parts : List (RigidPart α)) : V3 α :=
  (1 / total (parts.map (·.mass))) • sumVectors (parts.map fun p => p.mass • p.center)

/-- 질량 중심 둘레의 관성. -/
def inertia (parts : List (RigidPart α)) : Matrix3 α :=
  sumMatrices (parts.map fun p => p.ownInertia + offsetInertia p.mass (p.center - massCenter parts))

/-- 부품의 자리로 생기는 관성. 부품 자체의 관성은 들지 않는다. -/
def placementInertia (parts : List (RigidPart α)) : Matrix3 α :=
  sumMatrices (parts.map fun p => offsetInertia p.mass (p.center - massCenter parts))

/-- 게임이 축마다 적어 두는 관성(`Vessel.MOI`). 부품의 질량 중심이 아니라 원점의 자리로 구한다. -/
def reportedInertia (parts : List (RigidPart α)) : V3 α :=
  (sumMatrices (parts.map fun p =>
    p.ownInertia + offsetInertia p.mass (p.origin - massCenter parts))).diagonal

/-- 기체의 한 자리에 걸리는 힘(kN). -/
structure Push (α : Type) where
  place : V3 α
  force : V3 α

/-- `center` 둘레의 회전력(kN·m). -/
def torqueAbout (center : V3 α) (pushes : List (Push α)) : V3 α :=
  sumVectors (pushes.map fun p => (p.place - center).cross p.force)

/-- 한 물리 프레임 뒤의 각속도(rad/s). 게임의 물리 엔진에서 한 축의 회전이 다른 축에 주는 영향에는 부품의 자리로 생기는
관성만 든다. -/
def spinAfter (parts : List (RigidPart α)) (torque : V3 α) (dt : α) (spin : V3 α) : V3 α :=
  spin + dt • (inertia parts).solve (torque - spin.cross ((placementInertia parts).apply spin))

/-- 게임이 모든 부품의 각속도를 0으로 한 뒤에 기체에 남는 각속도(rad/s). 부품의 속도는 그대로라, 부품의 자리로 생기는
관성의 몫이 남는다. 로터가 없는 기체의 것이다. -/
def spinAfterStop (parts : List (RigidPart α)) (spin : V3 α) : V3 α :=
  (inertia parts).solve ((placementInertia parts).apply spin)

/-- 자세가 `attitude`인 기체가 각속도 `spin`으로 `dt`초 동안 돈 뒤의 자세. 자세는 돌지 않는 좌표에서 본 기체의
좌표축이다. -/
def attitudeAfter (attitude : Axes α) (dt : α) (spin : V3 α) : Axes α :=
  let turned (v : V3 α) :=
    attitude.toVessel (rotateAbout (unit spin) (spin.norm * dt * 180 / Num.pi) v)
  ⟨turned baseAxes.right, turned baseAxes.up, turned baseAxes.forward⟩

/-- 물리 프레임이 바꾸는 기체의 자세와 각속도. -/
structure Motion (α : Type) where
  /-- 돌지 않는 좌표에서 본 기체의 좌표축. -/
  attitude : Axes α
  /-- 각속도(rad/s). -/
  spin : V3 α

/-- 한 물리 프레임. 자세는 바뀐 각속도로 돈다. -/
def Motion.next (parts : List (RigidPart α)) (torque : V3 α) (dt : α) (m : Motion α) : Motion α :=
  let spin := spinAfter parts torque dt m.spin
  ⟨attitudeAfter m.attitude dt spin, spin⟩

/-- 게임 설정 `angularDragMultiplier`. -/
def angularDragMultiplier : α := 2

/-- 부품이 받는 동압(kPa)에서 정한, 부품의 회전이 1초에 줄어드는 비율. -/
def RigidPart.dampingRate (p : RigidPart α) (pressure : α) : α :=
  p.angularDrag * inAtmospheres pressure * angularDragMultiplier

/-- 공기가 부품의 회전을 막는 회전력. `parts`는 부품과 그 부품이 받는 동압이다. -/
def dampingTorque (parts : List (RigidPart α × α)) (spin : V3 α) : V3 α :=
  sumVectors (parts.map fun (part, pressure) =>
    (-(part.dampingRate pressure)) • part.ownInertia.apply spin)

/-- 날개 면, 조종면, 에어브레이크 하나가 받는 양력과 항력을 따로 구한다. `force`는 법선과 받음각 곡선의 가로 값에서
힘을 구한다. -/
def splitForce (c : ControlSurface α) (flow : SurfaceFlow α) (force : V3 α → α → V3 α) : V3 α :=
  let direction := unit flow.velocity
  let fixed := force c.surface.normal (c.surface.curveInput (direction.dot c.surface.normal))
  let turned := rotateAbout c.hinge c.deflection c.surface.normal
  let moving :=
    if isSame c.deflection 0 then fixed else force turned (Num.abs (direction.dot turned))
  (1 - c.movingFraction) • fixed + c.movingFraction • moving

/-- 속도 `velocity`로 움직이는 부품이 공기에서 받는 힘과 그 자리. 항력은 `dragPlace`, 양력은 `liftPlace`에
걸린다(게임 `CoPOffset`, `CoLOffset`의 자리). 물리가 없는 부품이면 둘 다 그 부품이 붙은 부품의 질량 중심이다. -/
def airPushes (p : VesselPart α) (dragPlace liftPlace : V3 α) (air : Air α) (velocity : V3 α) :
    List (Push α) :=
  let flow : SurfaceFlow α := ⟨velocity, dynamicPressure air.density velocity.norm, air.mach⟩
  let surfaces := if p.isShielded then [] else p.surfaces
  ⟨dragPlace, p.faceDrag air velocity⟩ :: ⟨liftPlace, p.bodyForce air velocity⟩ ::
    surfaces.map (fun c => ⟨liftPlace, splitForce c flow (c.surface.liftAt flow)⟩) ++
    surfaces.map (fun c => ⟨dragPlace, splitForce c flow fun _ => c.surface.dragAt flow⟩)

end AttitudeModel
