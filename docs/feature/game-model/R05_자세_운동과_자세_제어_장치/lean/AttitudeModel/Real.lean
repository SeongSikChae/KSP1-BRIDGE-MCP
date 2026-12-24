module

public import PropulsionModel.Real
public import AttitudeModel.Basic
public import Mathlib.Analysis.SpecialFunctions.Complex.Arg

/-! 증명에 쓰는 실수의 방향각. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel

noncomputable instance : AngleNum ℝ where
  toOrderedNum := inferInstance
  atan2 y x := Complex.arg ⟨x, y⟩

end AttitudeModel
