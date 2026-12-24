module

public import AeroModel.Drag

/-! 날개 면과 몸통이 받는 힘. 힘은 kN이다. -/

@[expose] public section

namespace AeroModel

open OrbitModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 받음각의 사인과 마하수에 따른 양력·항력 곡선. -/
structure LiftCurves (α : Type) where
  lift : List (Key α)
  liftMach : List (Key α)
  drag : List (Key α)
  dragMach : List (Key α)

/-- 날개 면이 만나는 공기. -/
structure SurfaceFlow (α : Type) where
  /-- 그 면의 속도. -/
  velocity : V3 α
  /-- 동압(kPa). -/
  pressure : α
  mach : α

/-- 자기 속도로 동압과 마하수를 정하는 면(회전날개의 날)이 만나는 공기. -/
def bladeFlow (density soundSpeed : α) (velocity : V3 α) : SurfaceFlow α where
  velocity := velocity
  pressure := dynamicPressure density velocity.norm
  mach := if OrderedNum.lt 0 soundSpeed then velocity.norm / soundSpeed else velocity.norm

structure LiftingSurface (α : Type) where
  /-- 날개 면의 법선(길이 1). -/
  normal : V3 α
  /-- 양력 계수(게임 `deflectionLiftCoeff`). -/
  coefficient : α
  curves : LiftCurves α
  /-- 뒷면으로 바람을 받을 때도 힘이 난다. -/
  isTwoSided : Bool
  /-- 양력에서 흐름에 나란한 성분을 뺀다. -/
  isPerpendicularOnly : Bool
  /-- 날개의 항력 곡선으로 항력을 받는다. -/
  hasOwnDrag : Bool
  /-- 지정한 노드에 부품이 붙어 힘이 나지 않는다. -/
  isNodeCovered : Bool

/-- 진행 방향의 법선 성분 `incidence`에서 받음각 곡선의 가로 값. -/
def LiftingSurface.curveInput (s : LiftingSurface α) (incidence : α) : α :=
  if s.isTwoSided then Num.abs incidence else clampUnit incidence

/-- 법선이 `normal`이고 받음각 곡선의 가로 값이 `input`인 면의 양력. -/
def LiftingSurface.liftAt (s : LiftingSurface α) (flow : SurfaceFlow α) (normal : V3 α)
    (input : α) : V3 α :=
  let direction := unit flow.velocity
  let sign : α := if OrderedNum.lt (direction.dot normal) 0 then -1 else 1
  let size := sign * evaluate s.curves.lift input * evaluate s.curves.liftMach flow.mach *
    s.coefficient * (flow.pressure * 1000) * 0.036
  let force := (-size) • normal
  if s.isNodeCovered then zeroVector
  else if s.isPerpendicularOnly then perpendicular force direction else force

/-- 받음각 곡선의 가로 값이 `input`인 면의 항력. -/
def LiftingSurface.dragAt (s : LiftingSurface α) (flow : SurfaceFlow α) (input : α) : V3 α :=
  let size := evaluate s.curves.drag input * evaluate s.curves.dragMach flow.mach *
    s.coefficient * (flow.pressure * 1000) * 0.015
  if s.isNodeCovered || !s.hasOwnDrag then zeroVector else (-size) • unit flow.velocity

def LiftingSurface.force (s : LiftingSurface α) (flow : SurfaceFlow α) : V3 α :=
  let input := s.curveInput ((unit flow.velocity).dot s.normal)
  s.liftAt flow s.normal input + s.dragAt flow input

/-- `axis`(길이 1) 둘레로 `degrees`만큼 돌린 벡터. -/
def rotateAbout (axis : V3 α) (degrees : α) (v : V3 α) : V3 α :=
  let angle := degrees * Num.pi / 180
  Num.cos angle • v + Num.sin angle • axis.cross v +
    ((1 - Num.cos angle) * axis.dot v) • axis

/-- 조종면·에어브레이크. 날개는 움직이는 부분이 없는 조종면과 같다. -/
structure ControlSurface (α : Type) where
  surface : LiftingSurface α
  /-- 전체 가운데 움직이는 부분의 비율. -/
  movingFraction : α
  hinge : V3 α
  /-- 편향각(°). 부호는 벡터를 게임의 왼손 좌표 성분으로 적었을 때의 것이다. -/
  deflection : α

/-- 편향각이 문턱(약 0.1621°) 이상이다. 편향각 절반의 코사인이 1 − 10⁻⁶ 이하인 때다. -/
def ControlSurface.isDeflected (c : ControlSurface α) : Bool :=
  !OrderedNum.lt (1 - 0.000001) (Num.cos (c.deflection / 2 * Num.pi / 180))

/-- 움직이는 부분이 전체라고 볼 때의 힘. -/
def ControlSurface.deflectedForce (c : ControlSurface α) (flow : SurfaceFlow α) : V3 α :=
  if !c.isDeflected then c.surface.force flow
  else
    let normal := rotateAbout c.hinge c.deflection c.surface.normal
    let input := Num.abs ((unit flow.velocity).dot normal)
    c.surface.liftAt flow normal input + c.surface.dragAt flow input

def ControlSurface.force (c : ControlSurface α) (flow : SurfaceFlow α) : V3 α :=
  (1 - c.movingFraction) • c.surface.force flow + c.movingFraction • c.deflectedForce flow

/-- 부품의 몸통 양력이 생기는지를 정하는 값. -/
structure BodyLift (α : Type) where
  /-- 부품마다 곱하는 배수(게임 `bodyLiftMultiplier`). -/
  multiplier : α
  /-- 부품의 양력 모듈마다, 몸통 양력을 끄는 모듈인지(게임 `disableBodyLift`). -/
  disablingModules : List Bool
  /-- 지정한 노드에 붙은 부품이 양력을 내면 몸통 양력이 없는 부품이다. -/
  yieldsToAttached : Bool
  /-- 지정한 노드에 붙은 부품의 양력 모듈이 지금 양력을 낸다. -/
  isAttachedLifting : Bool

def BodyLift.isActive (b : BodyLift α) : Bool :=
  !b.disablingModules.any id && !(b.yieldsToAttached && b.isAttachedLifting)

/-- 부품에서 본 몸통 양력. `flow`는 부품에서 본 진행 방향(길이 1)이고 동압은 kPa다. -/
def bodyLiftForce (curves : LiftCurves α) (pressure mach : α) (body : BodyLift α)
    (faces : Faces α) (flow : V3 α) : V3 α :=
  let push (side : Side) : α :=
    let c := side.component flow
    if OrderedNum.lt 0 c then
      c * (faces side).area * (faces side).coefficient * evaluate curves.lift c
    else 0
  let sum : V3 α := ⟨push .left - push .right, push .down - push .up, push .back - push .forward⟩
  let scale := pressure * body.multiplier * 18 * evaluate curves.liftMach mach
  if body.isActive then perpendicular (scale • sum) flow else zeroVector

def wingCurves : LiftCurves α where
  lift := [⟨0, 0, 0, 1.965926⟩, ⟨0.258819, 0.5114774, 1.990092, 1.905806⟩,
    ⟨0.5, 0.9026583, 0.7074468, -0.7074468⟩, ⟨0.7071068, 0.5926583, -2.087948, -1.990095⟩,
    ⟨1, 0, -2.014386, -2.014386⟩]
  liftMach := [⟨0, 1, 0, 0⟩, ⟨0.3, 0.5, -1.671345, -0.8273422⟩,
    ⟨1, 0.125, -0.0005291355, -0.02625772⟩, ⟨5, 0.0625, 0, 0⟩, ⟨25, 0.05, 0, 0⟩]
  drag := [⟨0, 0.01, 0, 0⟩, ⟨0.3420201, 0.06, 0.1750731, 0.1750731⟩,
    ⟨0.5, 0.24, 2.60928, 2.60928⟩, ⟨0.7071068, 1.7, 3.349777, 3.349777⟩, ⟨1, 2.4, 1.387938, 0⟩]
  dragMach := [⟨0, 0.35, 0, -0.8463008⟩, ⟨0.15, 0.125, 0, 0⟩, ⟨0.9, 0.275, 0.541598, 0.541598⟩,
    ⟨1.1, 0.75, 0, 0⟩, ⟨1.4, 0.4, -0.3626955, -0.3626955⟩, ⟨1.6, 0.35, -0.1545923, -0.1545923⟩,
    ⟨2, 0.3, -0.09013031, -0.09013031⟩, ⟨5, 0.22, 0, 0⟩, ⟨25, 0.3, 0.0006807274, 0⟩]

def airbrakeCurves : LiftCurves α where
  lift := [⟨0, 0, 0, 0⟩]
  liftMach := [⟨0, 0, 0, 0⟩]
  drag := wingCurves.drag
  dragMach := wingCurves.dragMach

def bodyLiftCurves : LiftCurves α where
  lift := [⟨0, 0, 0, 1.975376⟩, ⟨0.309017, 0.5877852, 1.565065, 1.565065⟩,
    ⟨0.5877852, 0.9510565, 0.735902, 0.735902⟩, ⟨0.7071068, 1, 0, 0⟩,
    ⟨0.8910065, 0.809017, -2.70827, -2.70827⟩, ⟨1, 0, -11.06124, 0⟩]
  liftMach := [⟨0.3, 0.167, 0, 0⟩, ⟨0.8, 0.167, 0, -0.3904104⟩,
    ⟨1, 0.125, -0.0005291355, -0.02625772⟩, ⟨5, 0.0625, 0, 0⟩, ⟨25, 0.05, 0, 0⟩]
  drag := [⟨0, 0, 0, 0⟩]
  dragMach := [⟨0, 0, 0, 0⟩]

/-- 열 방패와 캡슐 바닥의 양력 모듈이 쓰는 곡선. -/
def capsuleBottomCurves : LiftCurves α where
  lift := bodyLiftCurves.lift
  liftMach := [⟨0.3, 0.0625, 0, 0⟩]
  drag := [⟨0, 0, 0, 0⟩]
  dragMach := [⟨0, 0, 0, 0⟩]

end AeroModel
