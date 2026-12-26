module

public import WheelModel.Tire

/-! 지면에 선 기체가 미끄러지거나 넘어지는 조건. -/

@[expose] public section

namespace WheelModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [RoundNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 미끄러짐 -/

/-- 지면에 닿은 바퀴, 다리나 다른 부품. -/
structure GroundContact (α : Type) where
  /-- 지면이 미는 힘(kN, 0 이상). 바퀴나 다리에서는 완충 힘이다. -/
  push : α
  /-- 마찰을 정하는 하중(kN). -/
  load : α
  /-- 경사에 멈춘 채 버티는 마찰의 하중에 대한 비율. -/
  grip : α

/-- 구르지 않는 바퀴나 다리의 접점. 경사에 멈춘 채 버티는 것은 곡선의 첫 점까지다. `t`는 게임이 비율에
곱하는 배수까지 곱한 곡선이다. -/
def Tire.contact (t : Tire α) (push load : α) : GroundContact α := ⟨push, load, t.adherent.grip⟩

/-- 경사에 멈춘 채 버티는 가장 큰 힘(kN). 추력처럼 지면을 따라 미는 다른 힘에는 쓰지 않는다. -/
def GroundContact.hold (c : GroundContact α) : α := c.grip * c.load

/-- 기울기가 `slope`(rad)인 경사에 멈춘 접점이 오르막 쪽으로 받는 힘의 상한(kN). 미는 힘에서 정해지므로, 버티는 힘이 남아도
다른 접점의 모자란 힘을 대신 받지 않는다. -/
def GroundContact.slopeForceLimit (c : GroundContact α) (slope : α) : α :=
  least c.hold (c.push * (Num.sin slope / Num.cos slope))

/-- 기울기가 `slope`(rad)인 경사에서 기체를 아래로 끄는 힘(kN). -/
def slopePull (mass gravity slope : α) : α := mass * gravity * Num.sin slope

/-! ## 넘어짐 -/

def Planar.cross (a b : Planar α) : α := a.side * b.forward - a.forward * b.side

/-- 지면에 선 기체. 자리는 지면 위의 좌표(m)다. -/
structure Stance (α : Type) where
  /-- 받침 다각형의 꼭짓점. 지면의 바깥쪽에서 보아 반시계 방향으로 적는다. -/
  feet : List (Planar α)
  /-- 질량 중심에서 지면에 내린 수선의 발. -/
  center : Planar α
  /-- 지면에서 질량 중심까지의 거리(m). -/
  height : α
  /-- 지면에 나란한 중력 성분을 지면에 수직인 성분으로 나눈 것. 평지에서는 0이다. -/
  tilt : Planar α

/-- 질량 중심에서 중력 방향으로 그은 선이 지면과 만나는 자리. -/
def Stance.footprint (s : Stance α) : Planar α := s.center + s.height • s.tilt

/-- 받침 다각형의 변. -/
def Stance.edges (s : Stance α) : List (Planar α × Planar α) := s.feet.zip (s.feet.rotate 1)

/-- 변에서 안쪽으로 자리 `p`까지의 거리(m). 바깥쪽이면 음수다. -/
def insideDistance (edge : Planar α × Planar α) (p : Planar α) : α :=
  (edge.2 - edge.1).cross (p - edge.1) / (edge.2 - edge.1).length

/-- 받침 다각형이 있고, 어느 변의 바깥으로도 넘어지지 않는다. -/
def Stance.isSteady (s : Stance α) : Bool :=
  decide (3 ≤ s.feet.length) && s.edges.all fun edge => !OrderedNum.lt (insideDistance edge s.footprint) 0

/-- 평지에서 옆으로 움직이던 기체가 변에 걸려도 넘어가지 않는 속력의 제곱(m²/s²)의 한계. `distance`는 변에서 질량
중심까지의 수평 거리다. -/
def tripLimit (gravity height distance : α) : α :=
  2 * gravity * (Num.sqrt (distance * distance + height * height) - height)

end WheelModel
