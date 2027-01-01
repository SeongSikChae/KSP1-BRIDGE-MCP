module

public import PropulsionModel
public import DescentModel

/-! 부품이 밀어내는 물, 잠긴 비율, 부력과 떠 있는 자세. 길이는 m, 질량은 t, 힘은 kN이고 바다 밀도는 t/m³이다. -/

@[expose] public section

namespace WaterModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 게임이 부력을 셈하는 부품의 상자. 부품 좌표로 적는다. 상자가 여럿인 부품은 어느 것을 쓰는지가 입력이다. -/
structure FloatBox (α : Type) where
  center : V3 α
  /-- 세 축 방향의 길이. -/
  size : V3 α
  /-- 다른 부품에 가려지기 전의 여섯 면. -/
  faces : Faces α

/-- 다 잠겼을 때 밀어내는 부피(m³). 면의 넓이가 상자의 면을 덜 채우면 그만큼 작다. -/
def FloatBox.displacement (b : FloatBox α) : α :=
  let right := (b.faces .right).area / (b.size.y * b.size.z)
  let up := (b.faces .up).area / (b.size.x * b.size.z)
  let forward := (b.faces .forward).area / (b.size.x * b.size.y)
  let volume := b.size.x * b.size.y * b.size.z
  if OrderedNum.lt 0 (right + up + forward) then
    volume * ((least right forward + 2 * (right * forward)) / 3 * up)
  else volume

def FloatBox.corners (b : FloatBox α) : List (V3 α) :=
  let corner (x y z : α) : V3 α :=
    b.center + ⟨x * (b.size.x * 0.5), y * (b.size.y * 0.5), z * (b.size.z * 0.5)⟩
  [corner (-1) (-1) (-1), corner (-1) (-1) 1, corner (-1) 1 (-1), corner (-1) 1 1,
    corner 1 (-1) (-1), corner 1 (-1) 1, corner 1 1 (-1), corner 1 1 1]

/-- 부력을 받는 부품. 자기 강체가 있는 부품이다. -/
structure BuoyantPart (α : Type) where
  /-- 기체 좌표에서 본 부품 원점. -/
  offset : V3 α
  axes : Axes α
  box : FloatBox α
  /-- 잠긴 비율의 기준점(게임 `CenterOfDisplacement`, 부품 좌표). -/
  reference : V3 α
  /-- 부력 중심(게임 `CenterOfBuoyancy`, 부품 좌표). -/
  buoyancyCenter : V3 α
  /-- 부력 배수(게임 `buoyancy`). -/
  buoyancy : α
  /-- 잠긴 비율을 사인으로 바꾼다(게임 `buoyancyUseSine`). -/
  usesSine : Bool
  isShielded : Bool

/-- 물의 표면에 대한 기체의 자세와 높이. -/
structure Pose (α : Type) where
  /-- 기체 좌표에서 본 위쪽(길이 1). -/
  up : V3 α
  /-- 기체 좌표의 원점의 고도. -/
  altitude : α

/-- 기체 좌표의 한 점이 물의 표면에서 내려간 깊이. -/
def Pose.depthOf (s : Pose α) (point : V3 α) : α := -(s.altitude + point.dot s.up)

/-- 기체 좌표로 옮긴 부품 좌표의 점. -/
def BuoyantPart.place (p : BuoyantPart α) (point : V3 α) : V3 α := p.offset + p.axes.toVessel point

/-- 상자에서 가장 깊은 곳과 가장 얕은 곳, 기준점의 깊이. -/
structure Depths (α : Type) where
  deepest : α
  shallowest : α
  reference : α

/-- 상자의 중심과 가장 깊은 꼭짓점의 깊이의 차이. -/
def BuoyantPart.reach (p : BuoyantPart α) (up : V3 α) : α :=
  let direction := p.axes.toPart up
  0.5 * (p.box.size.x * Num.abs direction.x + p.box.size.y * Num.abs direction.y +
    p.box.size.z * Num.abs direction.z)

def BuoyantPart.depths (p : BuoyantPart α) (s : Pose α) : Depths α :=
  let center := s.depthOf (p.place p.box.center)
  ⟨center + p.reach s.up, center - p.reach s.up, s.depthOf (p.place p.reference)⟩

/-- 잠긴 비율. 기준점이 물의 표면에 있으면 반이 잠긴 것이다. -/
def Depths.submergedShare (d : Depths α) (usesSine : Bool) : α :=
  if !OrderedNum.lt 0 d.deepest then 0
  else if !OrderedNum.lt d.shallowest 0 then 1
  else
    let share :=
      if OrderedNum.lt 0 d.reference then
        0.5 + d.reference / (d.reference - d.shallowest) * 0.5
      else d.deepest / (d.deepest - d.reference) * 0.5
    if usesSine then Num.sin (share * Num.pi - Num.pi / 2) * 0.5 + 0.5 else share

/-- 부품의 잠긴 비율(게임 `submergedPortion`). -/
def BuoyantPart.share (p : BuoyantPart α) (s : Pose α) : α :=
  if p.isShielded then 0 else (p.depths s).submergedShare p.usesSine

/-- 부품이 조금이라도 잠겼다. -/
def BuoyantPart.isWet (p : BuoyantPart α) (s : Pose α) : Bool :=
  !p.isShielded && OrderedNum.lt 0 (p.depths s).deepest

/-- 부품이 공기에서 받는 동압(kPa). 조금이라도 잠기면 0이라 공기에서는 힘을 받지 않는다. -/
def BuoyantPart.airDynamicPressure (p : BuoyantPart α) (s : Pose α) (pressure : α) : α :=
  if p.isWet s then 0 else pressure

/-- 가장 깊은 곳이 0.2 m보다 얕을 때 부력에 곱하는 배수. -/
def shallowScale (deepest : α) : α := if OrderedNum.lt deepest 0.2 then deepest / 0.2 else 1

/-- 다 잠겼을 때 부력이 떠받치는 질량. -/
def BuoyantPart.fullMass (p : BuoyantPart α) (density : α) : α :=
  if p.isShielded then 0 else p.box.displacement * density * 1.2 * p.buoyancy

/-- 지금 부력이 떠받치는 질량. 중력가속도를 곱하면 부력이다. -/
def BuoyantPart.supportedMass (p : BuoyantPart α) (density : α) (s : Pose α) : α :=
  p.fullMass density * (p.share s * shallowScale (p.depths s).deepest)

def BuoyantPart.force (p : BuoyantPart α) (gravity density : α) (s : Pose α) : V3 α :=
  (gravity * p.supportedMass density s) • s.up

/-- 부력이 걸리는 점(기체 좌표). 덜 잠겼을수록, 잠긴 꼭짓점들을 깊이로 가중한 평균 쪽으로 옮겨 간다. -/
def BuoyantPart.forcePoint (p : BuoyantPart α) (s : Pose α) : V3 α :=
  let center := p.place p.buoyancyCenter
  let wet := p.box.corners.map fun c => (greatest 0 (s.depthOf (p.place c)), p.place c)
  let weight := total (wet.map Prod.fst)
  let mean := (1 / weight) • sumVectors (wet.map fun c => c.1 • c.2)
  if OrderedNum.lt 0 (p.depths s).deepest then center + (1 - p.share s) • (mean - p.offset)
  else center

/-- 물에 뜬 기체. 바닥에는 닿지 않는다. -/
structure FloatingVessel (α : Type) where
  parts : List (BuoyantPart α)
  mass : α
  /-- 질량 중심(기체 좌표). -/
  massCenter : V3 α

def FloatingVessel.fullMass (v : FloatingVessel α) (density : α) : α :=
  total (v.parts.map fun p => p.fullMass density)

def FloatingVessel.supportedMass (v : FloatingVessel α) (density : α) (s : Pose α) : α :=
  total (v.parts.map fun p => p.supportedMass density s)

/-- 부력에서 무게를 뺀 힘. 위쪽이 양수다. -/
def FloatingVessel.netForce (v : FloatingVessel α) (gravity density : α) (s : Pose α) : α :=
  gravity * (v.supportedMass density s - v.mass)

/-- 부력이 질량 중심 둘레로 내는 회전력(kN·m). -/
def FloatingVessel.netMoment (v : FloatingVessel α) (gravity density : α) (s : Pose α) : V3 α :=
  sumVectors (v.parts.map fun p =>
    (p.forcePoint s - v.massCenter).cross (p.force gravity density s))

/-- 멈춘 기체가 이 자세와 높이로 떠 있다. 살짝 기울였을 때 되돌아오는지는 말하지 않는다. -/
def FloatingVessel.IsAfloat (v : FloatingVessel α) (gravity density : α) (s : Pose α) : Prop :=
  v.netForce gravity density s = 0 ∧ v.netMoment gravity density s = zeroVector

end WaterModel
