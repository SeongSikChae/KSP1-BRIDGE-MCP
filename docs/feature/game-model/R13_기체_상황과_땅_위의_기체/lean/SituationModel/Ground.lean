module

public import OrbitModel.Real

/-! 레일에서 땅이나 물 위에 있는 기체의 위치와 속도. -/

@[expose] public section

namespace SituationModel

open OrbitModel

variable {α : Type} [Num α]

/-- 천체 위의 자리. 위도와 경도는 도, 고도는 m다. -/
structure Place (α : Type) where
  latitude : α
  longitude : α
  altitude : α
  deriving Repr

/-- 천체의 자전. -/
structure Spin (α : Type) where
  /-- 각속도(rad/s). -/
  rate : α
  /-- 시각 0의 자전각(rad). -/
  initialAngle : α
  deriving Repr

/-- 자전 주기 `period`(s)와 시각 0의 자전각 `initialDegrees`(°)인 천체의 자전. -/
def Spin.ofPeriod (period initialDegrees : α) : Spin α :=
  ⟨Num.ofNat 2 * Num.pi / period, radians initialDegrees⟩

/-- 시각 `t`의 자전각(rad). -/
def Spin.angle (s : Spin α) (t : α) : α := s.initialAngle + s.rate * t

/-- 자전 각속도 벡터. -/
def Spin.axis (s : Spin α) : V3 α := ⟨Num.ofNat 0, Num.ofNat 0, s.rate⟩

/-- z축 둘레로 `angle`만큼 돌린 벡터. -/
def turnBy (angle : α) (p : V3 α) : V3 α :=
  ⟨Num.cos angle * p.x - Num.sin angle * p.y, Num.sin angle * p.x + Num.cos angle * p.y, p.z⟩

/-- 자전하는 천체에 붙은 좌표계에서 본, 천체 중심에서 그 자리를 보는 단위 벡터. -/
def Place.direction (p : Place α) : V3 α :=
  let latitude := radians p.latitude
  let longitude := radians p.longitude
  ⟨Num.cos latitude * Num.cos longitude, Num.cos latitude * Num.sin longitude, Num.sin latitude⟩

/-- 자전하는 천체에 붙은 좌표계에서 본 그 자리의 위치. `radius`는 천체의 반지름이다. -/
def Place.fixedPosition (radius : α) (p : Place α) : V3 α := (radius + p.altitude) • p.direction

/-- 그 자리에서 천체와 함께 도는 기체의, 시각 `t`에 돌지 않는 좌표계에서 본 위치와 속도. -/
def groundedState (spin : Spin α) (radius : α) (p : Place α) (t : α) : State α :=
  let r := turnBy (spin.angle t) (p.fixedPosition radius)
  ⟨r, spin.axis.cross r⟩

end SituationModel
