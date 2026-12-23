module

public import AeroModel.Real
public import AeroModel.Vessel

/-! 추력 없이 정하는 비행 성능. 위쪽은 z축이다. -/

@[expose] public section

namespace AeroModel

open OrbitModel

/-- 모든 부품이 `velocity`로 움직이는 기체가 공기에서 받는 힘. -/
def forceTogether {α : Type} [OrderedNum α] (air : Air α) (parts : List (VesselPart α))
    (velocity : V3 α) : V3 α :=
  vesselForce air (parts.map fun part => (part, velocity))

/-- 공기의 마하수와 밀도·속도 보정에서, 방향 `direction`(길이 1)으로 움직이며 동압이 1 kPa일 때의 힘. -/
def forcePerPressure {α : Type} [OrderedNum α] (air : Air α) (parts : List (VesselPart α))
    (direction : V3 α) : V3 α :=
  forceTogether { air with density := Num.ofNat 2000 } parts direction

/-- 마하수와 밀도·속도 보정을 속력과 상관없이 `air`의 값으로 둘 때, 받음각과 속력마다의 양력.
`heading`은 받음각마다 기체에서 본 진행 방향이다. -/
noncomputable def liftInFixedAir (air : Air ℝ) (parts : List (VesselPart ℝ)) (heading : ℝ → V3 ℝ)
    (angle speed : ℝ) : ℝ :=
  liftOf (forceTogether air parts (speed • heading angle)) (speed • heading angle)

/-- 고도 `altitude`에서 마하수와 밀도·속도 보정이 속력에 따라 바뀔 때, 받음각과 속력마다의 양력. -/
noncomputable def liftInAtmosphere (a : Atmosphere ℝ) (altitude offset : ℝ)
    (parts : List (VesselPart ℝ)) (heading : ℝ → V3 ℝ) (angle speed : ℝ) : ℝ :=
  liftInFixedAir (a.around altitude offset speed) parts heading angle speed

/-- 양력이 동압의 몇 배인지. -/
noncomputable def liftPerPressure (air : Air ℝ) (parts : List (VesselPart ℝ)) (heading : ℝ → V3 ℝ)
    (angle : ℝ) : ℝ :=
  liftOf (forcePerPressure air parts (heading angle)) (heading angle)

/-- 받음각 `angle`에서 양력 `lift`가 무게와 같은 속력(수평 비행 속도). -/
def IsLevelSpeed (lift : ℝ → ℝ → ℝ) (weight angle speed : ℝ) : Prop :=
  0 < speed ∧ lift angle speed = weight

/-- 받음각의 집합 `angles` 안의 어느 받음각으로든 양력이 무게 이상이 되는 가장 느린 속력(실속 속도). -/
def IsStallSpeed (lift : ℝ → ℝ → ℝ) (weight : ℝ) (angles : Set ℝ) (speed : ℝ) : Prop :=
  IsLeast {v | 0 < v ∧ ∃ angle ∈ angles, weight ≤ lift angle v} speed

/-- 양력이 동압의 `liftPerPressure`배일 때 양력이 무게와 같은 속력. -/
noncomputable def speedCarrying (density weight liftPerPressure : ℝ) : ℝ :=
  Real.sqrt (weight / (5 / 10000 * density * liftPerPressure))

/-- 활공비: 힘에서 진행 방향에 수직인 성분과 진행 방향 반대쪽 성분의 비. -/
noncomputable def glideRatio (force velocity : V3 ℝ) : ℝ :=
  liftOf force velocity / dragOf force velocity

noncomputable def horizontalSpeed (velocity : V3 ℝ) : ℝ :=
  Real.sqrt (velocity.x * velocity.x + velocity.y * velocity.y)

end AeroModel
