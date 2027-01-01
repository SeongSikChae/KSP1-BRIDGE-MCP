module

public import AeroModel.Real
public import PowerModel.Sunlight

/-! 원 궤도를 도는 기체의 그림자 시간. 태양의 방향은 한 바퀴 동안 바뀌지 않는 것으로 본다. -/

@[expose] public section

namespace PowerModel

open OrbitModel AeroModel

/-- 원 궤도. `start`에서 `side` 쪽으로 일정하게 돈다. -/
structure Ring where
  /-- 천체의 중심에서 잰 반지름(m). -/
  radius : ℝ
  /-- 한 바퀴의 시간(s). -/
  period : ℝ
  start : V3 ℝ
  side : V3 ℝ

/-- 주기가 0보다 크고, `start`와 `side`는 서로 수직인 단위 방향이다. -/
def Ring.IsSound (o : Ring) : Prop :=
  0 < o.period ∧ o.start.dot o.start = 1 ∧ o.side.dot o.side = 1 ∧ o.start.dot o.side = 0

/-- 시각 `t`에 천체의 중심에서 기체까지. -/
noncomputable def Ring.place (o : Ring) (t : ℝ) : V3 ℝ :=
  (o.radius * Real.cos (2 * Real.pi / o.period * t)) • o.start +
    (o.radius * Real.sin (2 * Real.pi / o.period * t)) • o.side

/-- 태양 방향 `sunward`와 궤도면이 이루는 각의 사인. 태양이 궤도면에 있으면 0이다. -/
noncomputable def Ring.sunRise (o : Ring) (sunward : V3 ℝ) : ℝ := sunward.dot (o.start.cross o.side)

/-- 시각 `t`에 반지름 `bodyRadius`인 천체의 그림자에 있다. -/
def Ring.IsDark (o : Ring) (bodyRadius : ℝ) (sunward : V3 ℝ) (t : ℝ) : Prop :=
  isBehind bodyRadius ((-1 : ℝ) • o.place t) sunward = true

/-- 원 궤도 한 바퀴의 그림자 시간. -/
noncomputable def shadowTime (bodyRadius ringRadius period sunRise : ℝ) : ℝ :=
  let edge := √(ringRadius ^ 2 - bodyRadius ^ 2)
  let reach := ringRadius * √(1 - sunRise ^ 2)
  if reach ≤ edge then 0 else period / Real.pi * Real.arccos (edge / reach)

end PowerModel
