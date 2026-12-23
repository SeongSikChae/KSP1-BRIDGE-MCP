module

public import AeroModel.Real
public import PropulsionModel.Burn

/-! 증명에 쓰는 실수의 지수·로그와, 추력만 받는 움직임. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

noncomputable instance : ExpNum ℝ where
  toOrderedNum := inferInstance
  exp := Real.exp
  log := Real.log

/-- 시각 0부터 `duration`까지, 질량이 `mass`에서 `flow`로 줄면서 `direction`으로 일정한 추력 `thrust`만 받는
움직임. `velocity`는 시각의 속도다. -/
def IsBurn (mass flow thrust : ℝ) (direction : V3 ℝ) (duration : ℝ) (velocity : ℝ → V3 ℝ) : Prop :=
  ∀ t ∈ Set.Icc 0 duration, V3.HasDerivOn (Set.Icc 0 duration) velocity
    ((thrust / massAfter mass flow t) • direction) t

end PropulsionModel
