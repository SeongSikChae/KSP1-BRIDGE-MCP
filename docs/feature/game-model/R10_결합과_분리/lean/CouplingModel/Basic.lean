module

public import AttitudeModel.Motion
public import AttitudeModel.Guidance

/-! 한 물리 프레임에 받은 힘이 바꾸는 속도와, 갈라지거나 합쳐지는 한쪽 기체. -/

@[expose] public section

namespace CouplingModel

open OrbitModel AeroModel PropulsionModel AttitudeModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 물리 프레임 하나 동안 받은 힘이 만드는 속도 변화. 물리 가속에서는 `dt`가 배율만큼 길다. -/
def velocityChange (dt mass : α) (force : V3 α) : V3 α := (dt / mass) • force

/-- 갈라지거나 합쳐지는 한쪽 기체. 속도는 질량 중심의 것이다. -/
structure Side (α : Type) where
  mass : α
  velocity : V3 α

def Side.momentum (s : Side α) : V3 α := s.mass • s.velocity

def Side.kicked (s : Side α) (dt : α) (force : V3 α) : Side α :=
  ⟨s.mass, s.velocity + velocityChange dt s.mass force⟩

/-- 맞닿은 두 부품 가운데 하나의 자리. -/
structure PartPlace (α : Type) where
  origin : V3 α
  /-- 부품이 받은 힘이 걸리는 강체의 질량 중심. 강체가 없는 부품이면 강체를 가진 가장 가까운 조상의 것이다. -/
  center : V3 α

end CouplingModel
