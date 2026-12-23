module

public import OrbitModel.Gravity

@[expose] public section

namespace OrbitModel

/-- 궤도 요소. 이심률이 1보다 크면 긴반지름은 음수다. -/
structure Elements (α : Type) where
  /-- 경사각(°). -/
  inclination : α
  /-- 승교점 경도(°). -/
  lan : α
  /-- 근점 편각(°). -/
  argumentOfPeriapsis : α
  eccentricity : α
  semiMajorAxis : α
  /-- 기준 시각의 평균 근점 이각(rad). -/
  meanAnomalyAtEpoch : α
  /-- 기준 시각(s). -/
  epoch : α

variable {α : Type} [Num α]

def radians (degrees : α) : α := degrees * Num.pi / Num.ofNat 180

/-- 근점 방향 단위 벡터. -/
def Elements.periapsisAxis (el : Elements α) : V3 α :=
  let a := radians el.lan
  let b := radians el.inclination
  let c := radians el.argumentOfPeriapsis
  ⟨Num.cos a * Num.cos c - Num.sin a * Num.cos b * Num.sin c,
    Num.sin a * Num.cos c + Num.cos a * Num.cos b * Num.sin c,
    Num.sin b * Num.sin c⟩

/-- 궤도면 안에서 근점 방향을 진행 쪽으로 90° 돌린 단위 벡터. -/
def Elements.motionAxis (el : Elements α) : V3 α :=
  let a := radians el.lan
  let b := radians el.inclination
  let c := radians el.argumentOfPeriapsis
  ⟨-(Num.cos a * Num.sin c) - Num.sin a * Num.cos b * Num.cos c,
    Num.cos a * Num.cos b * Num.cos c - Num.sin a * Num.sin c,
    Num.sin b * Num.cos c⟩

/-- 평균 운동(rad/s). -/
def meanMotion (mu a : α) : α := Num.sqrt (mu / (Num.abs a * Num.abs a * Num.abs a))

/-- 시각 `t`의 평균 근점 이각. 게임은 닫힌 궤도에서 이 값을 한 주기 안으로 감지만, 한 주기의 정수 배를 더해도
위치와 속도는 같으므로 감지 않는다. -/
def Elements.meanAnomalyAt (mu : α) (el : Elements α) (t : α) : α :=
  el.meanAnomalyAtEpoch + meanMotion mu el.semiMajorAxis * (t - el.epoch)

/-- 이심 근점 이각 `E`에서의 평균 근점 이각(이심률 1 미만). -/
def ellipseMeanAnomaly (e E : α) : α := E - e * Num.sin E

/-- 쌍곡선 이각 `H`에서의 평균 근점 이각(이심률 1 초과). -/
def hyperbolaMeanAnomaly (e H : α) : α := e * Num.sinh H - H

/-- 이심 근점 이각 `E`에서의 위치와 속도(이심률 1 미만). -/
def Elements.ellipseState (mu : α) (el : Elements α) (E : α) : State α :=
  let a := el.semiMajorAxis
  let e := el.eccentricity
  let b := a * Num.sqrt (Num.ofNat 1 - e * e)
  let rate := meanMotion mu a / (Num.ofNat 1 - e * Num.cos E)
  ⟨(a * (Num.cos E - e)) • el.periapsisAxis + (b * Num.sin E) • el.motionAxis,
    (-(a * Num.sin E * rate)) • el.periapsisAxis + (b * Num.cos E * rate) • el.motionAxis⟩

/-- 쌍곡선 이각 `H`에서의 위치와 속도(이심률 1 초과, 긴반지름 음수). -/
def Elements.hyperbolaState (mu : α) (el : Elements α) (H : α) : State α :=
  let a := el.semiMajorAxis
  let e := el.eccentricity
  let b := -a * Num.sqrt (e * e - Num.ofNat 1)
  let rate := meanMotion mu a / (e * Num.cosh H - Num.ofNat 1)
  ⟨(-a * (e - Num.cosh H)) • el.periapsisAxis + (b * Num.sinh H) • el.motionAxis,
    (a * Num.sinh H * rate) • el.periapsisAxis + (b * Num.cosh H * rate) • el.motionAxis⟩

end OrbitModel
