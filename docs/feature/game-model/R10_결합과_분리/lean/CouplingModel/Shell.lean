module

public import CouplingModel.Docking

/-! 집게, 페어링 조각, 엔진 덮개. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 집게 -/

structure Grapple (α : Type) where
  /-- 게임 상태 `Ready`. 다 펴지 않았거나 놓은 직후이거나 이미 붙잡은 집게는 아니다. -/
  isReady : Bool
  /-- 게임 `captureRange`(m). 집게의 앞쪽으로 이만큼까지 닿는 것을 찾는다. -/
  range : α
  /-- 게임 `captureMinFwdDot`. -/
  forwardDot : α
  /-- 게임 `captureMaxRvel`(m/s). -/
  maxCaptureSpeed : α

/-- 집게의 앞쪽으로 그은 선이 닿은 부품의 자리. -/
structure GrappleHit (α : Type) where
  place : V3 α
  /-- 닿은 면의 바깥쪽 법선. -/
  normal : V3 α
  /-- 닿은 부품의 강체의 속도. -/
  velocity : V3 α

/-- 집게가 닿은 부품을 붙잡는지. 도킹 포트와 달리 속도가 한계와 같으면 붙잡지 않는다. -/
def Grapple.grabs (g : Grapple α) (place forward velocity : V3 α) (isSameVessel : Bool) :
    Option (GrappleHit α) → Bool
  | none => false
  | some hit =>
    let gap := place - hit.place
    let relative := velocity - hit.velocity
    g.isReady && OrderedNum.lt (gap.dot gap) (g.range * g.range) &&
      OrderedNum.lt g.forwardDot (forward.dot ((-1 : α) • hit.normal)) &&
      (isSameVessel ||
        OrderedNum.lt (relative.dot relative) (g.maxCaptureSpeed * g.maxCaptureSpeed))

/-- 집게를 놓을 때. 도킹 포트를 뗄 때와 같은 식이다. -/
def grappleRelease (ejection : α) (forward : V3 α) (own other : PartPlace α) : Separation α :=
  portRelease ejection forward own other

/-! ## 떨어진 조각 -/

/-- 부품에서 떨어져 따로 움직이게 된 조각. -/
structure Fragment (α : Type) where
  mass : α
  /-- 힘을 받기 전의 속도. -/
  velocity : V3 α
  /-- 물리 프레임 하나 동안 받는 힘. -/
  push : Push α

/-! ## 페어링 -/

structure FairingPanel (α : Type) where
  /-- 조각의 첫 단면과 끝 단면의 반지름. -/
  startRadius : α
  endRadius : α
  height : α
  /-- 축을 두른 각(°). -/
  sweep : α
  place : V3 α

/-- 한 바퀴를 다 두른 옆면의 넓이. -/
def ringArea (startRadius endRadius height : α) : α :=
  let taper := startRadius - endRadius
  Num.pi * (startRadius + endRadius) * Num.sqrt (taper * taper + height * height)

def FairingPanel.area (p : FairingPanel α) : α :=
  ringArea p.startRadius p.endRadius p.height * (p.sweep / 360)

structure Fairing (α : Type) where
  panels : List (FairingPanel α)
  /-- 게임 `UnitAreaMass`(t/m²). -/
  unitAreaMass : α
  /-- 게임 `ejectionForce`. 조개 모양이면 1 t마다의 힘이다. -/
  ejection : α
  isClamshell : Bool
  /-- 길이가 1인 축의 방향. -/
  axis : V3 α
  place : PartPlace α

def Fairing.panelMass (f : Fairing α) (p : FairingPanel α) : α := p.area * f.unitAreaMass

/-- 조각이 붙어 있는 동안 부품의 질량에 더해지는 질량. -/
def Fairing.shellMass (f : Fairing α) : α := total (f.panels.map (·.area)) * f.unitAreaMass

/-- 축에서 `place` 쪽으로 나가는 방향. -/
def Fairing.outward (f : Fairing α) (place : V3 α) : V3 α :=
  gameUnit (perpendicular (place - f.place.origin) f.axis)

/-- 같은 쪽을 보는 조각의 묶음. 방향은 먼저 든 조각의 것이다. -/
structure PanelGroup (α : Type) where
  direction : V3 α
  first : FairingPanel α
  rest : List (FairingPanel α)

/-- 방향이 거의 같은 첫 묶음에 조각을 넣고, 없으면 새 묶음을 만든다. -/
def addPanel (direction : V3 α) (p : FairingPanel α) : List (PanelGroup α) → List (PanelGroup α)
  | [] => [⟨direction, p, []⟩]
  | g :: groups =>
    if OrderedNum.lt 0.99 (g.direction.dot direction) then
      { g with rest := g.rest ++ [p] } :: groups
    else g :: addPanel direction p groups

/-- 조개 모양으로 떨어지는 묶음. 게임은 조각을 뒤에서부터 넣는다. -/
def Fairing.groups (f : Fairing α) : List (PanelGroup α) :=
  f.panels.reverse.foldl (fun groups p => addPanel (f.outward p.place) p groups) []

def Fairing.groupMass (f : Fairing α) (g : PanelGroup α) : α :=
  total ((g.first :: g.rest).map f.panelMass)

def Fairing.groupCenter (f : Fairing α) (g : PanelGroup α) : V3 α :=
  (1 / f.groupMass g) • sumVectors ((g.first :: g.rest).map fun p => f.panelMass p • p.place)

/-- 페어링 부품과 기체의 움직임. -/
structure FairingMotion (α : Type) where
  /-- 페어링 부품의 강체의 속도. -/
  velocity : V3 α
  /-- 기체의 질량 중심. -/
  vesselCenter : V3 α
  /-- 게임 `Vessel.angularVelocity`. 다른 벡터와 달리 기체 좌표로 적은 각속도의 성분이고, 게임은 좌표를 바꾸지 않고
  곱한다. -/
  vesselSpin : V3 α

/-- 떨어진 조각들. 기체가 돌고 있으면 처음 속도는 그 자리의 속도와 다르다. 페어링 부품은 반대 힘을 받지 않는다. -/
def Fairing.jettison (f : Fairing α) (m : FairingMotion α) : List (Fragment α) :=
  let velocity := m.velocity + (f.place.center - m.vesselCenter).cross m.vesselSpin
  if f.isClamshell then
    f.groups.map fun g =>
      let center := f.groupCenter g
      ⟨f.groupMass g, velocity, center, (f.ejection * f.groupMass g) • f.outward center⟩
  else
    f.panels.map fun p => ⟨f.panelMass p, velocity, p.place, f.ejection • f.outward p.place⟩

/-! ## 엔진 덮개 -/

structure EngineShroud (α : Type) where
  mass : α
  /-- 게임 `jettisonForce`(kN). -/
  force : α
  /-- 게임 `jettisonDirection`. 게임은 부품의 자세로 돌리지 않고 세계 좌표로 쓴다. -/
  direction : V3 α
  /-- 게임 `isFairing`. 켜진 덮개는 도킹 포트에 붙어 있었을 때만 떨어지고, 미는 힘이 없다. -/
  isFairing : Bool

/-- 덮개를 떼는 부품과 기체의 움직임. -/
structure ShroudMotion (α : Type) where
  velocity : V3 α
  spin : V3 α
  vesselCenter : V3 α

/-- 떨어진 덮개와, 부품이 받는 힘. 둘 다 부품의 원점에서 밀린다. 기체가 돌고 있으면 덮개의 처음 속도는 그 자리의 속도와
다르다. -/
def EngineShroud.jettison (s : EngineShroud α) (part : PartPlace α) (m : ShroudMotion α) :
    Fragment α × Push α :=
  let force := if s.isFairing then zeroVector else (s.force * 0.5) • s.direction
  (⟨s.mass, m.velocity + (m.vesselCenter - part.center).cross m.spin, part.origin, force⟩,
    ⟨part.origin, (-1 : α) • force⟩)

end CouplingModel
