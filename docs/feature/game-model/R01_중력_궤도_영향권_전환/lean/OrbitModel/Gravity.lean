module

public import OrbitModel.Vec

@[expose] public section

namespace OrbitModel

/-- 천체의 값. -/
structure Body (α : Type) where
  /-- 반지름 거리에서의 중력 가속도를 `standardGravity`로 나눈 값(게임 `GeeASL`). -/
  surfaceGee : α
  /-- 반지름(m). -/
  radius : α

variable {α : Type} [Num α]

/-- 9.80665 m/s². -/
def standardGravity : α := decimal 980665 5

/-- 중력 상수 μ(m³/s²). -/
def Body.mu (b : Body α) : α := b.surfaceGee * standardGravity * (b.radius * b.radius)

def kerbin : Body α := ⟨decimal 10003416049313476 16, decimal 600000 0⟩

def mun : Body α := ⟨decimal 1660567000983534 16, decimal 200000 0⟩

/-- Kerbin을 도는 Mun 궤도의 긴반지름(m). -/
def munSemiMajorAxis : α := decimal 12000000 0

/-- 천체 중심에서 `r`만큼 떨어진 곳의 중력 가속도. -/
def gravity (mu : α) (r : V3 α) : V3 α := (-(mu / (r.norm * r.norm * r.norm))) • r

/-- 단위 질량의 궤도 에너지. -/
def energy (mu : α) (s : State α) : α := s.v.dot s.v / Num.ofNat 2 - mu / s.r.norm

/-- 각속도 `omega`로 도는 좌표계에서 중력만 받는 물체의 가속도. -/
def rotatingAcceleration (mu : α) (omega : V3 α) (s : State α) : V3 α :=
  gravity mu s.r - (Num.ofNat 2 : α) • omega.cross s.v - omega.cross (omega.cross s.r)

/-- z축 둘레로 각속도 `w`로 돌고 시각 0에 관성 좌표계와 겹치는 좌표계에서 본 벡터. -/
def rotateInto (w t : α) (p : V3 α) : V3 α :=
  ⟨Num.cos (w * t) * p.x + Num.sin (w * t) * p.y,
    Num.cos (w * t) * p.y - Num.sin (w * t) * p.x, p.z⟩

/-- 관성 좌표계의 위치·속도를 같은 시각의 자전 좌표계에서 본 것. -/
def State.inRotatingFrame (w t : α) (s : State α) : State α :=
  let r := rotateInto w t s.r
  ⟨r, rotateInto w t s.v - V3.cross ⟨Num.ofNat 0, Num.ofNat 0, w⟩ r⟩

end OrbitModel
