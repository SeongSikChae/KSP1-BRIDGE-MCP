module

public import OrbitModel.Real
public import AeroModel.Curve

/-! 증명에 쓰는 실수의 크기 비교. -/

@[expose] public section

namespace AeroModel

open OrbitModel

open Classical in
noncomputable instance : OrderedNum ℝ where
  toNum := inferInstance
  lt := fun a b => decide (a < b)

end AeroModel
