module

public import OrbitModel.Conic

@[expose] public section

namespace OrbitModel

variable {α : Type} [Num α]

/-- 반지름 `r1`의 원 궤도에서 `r2`의 원 궤도로 갈 때, 출발 순간 목표가 앞서 있어야 하는 각(rad). -/
def transferPhaseAngle (r1 r2 : α) : α :=
  Num.pi * (Num.ofNat 1 - Num.pow ((r1 + r2) / (Num.ofNat 2 * r2)) (Num.ofNat 3 / Num.ofNat 2))

/-- 두 원 궤도에 접하는 타원의 반을 가는 데 걸리는 시간(s). -/
def transferTime (mu r1 r2 : α) : α :=
  let r := r1 + r2
  Num.pi * Num.sqrt (r * r * r / (Num.ofNat 8 * mu))

/-- 속력 `v0`인 원 궤도를 떠나 영향권 경계에서 속력 `boundarySpeed`가 되는 데 필요한 출발 속력. -/
def ejectionSpeed (mu v0 soi boundarySpeed : α) : α :=
  Num.sqrt (boundarySpeed * boundarySpeed + Num.ofNat 2 * v0 * v0 - Num.ofNat 2 * mu / soi)

end OrbitModel
