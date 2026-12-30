import PlanModel

/-
R03 멀어진 기체의 비행 유지와 활성 전환 — 활성 기체가 바뀔 때 계획이 어떻게 되는지의 규칙 모델.

계획, 기체, 상태는 `PlanModel`의 것을 쓴다. 이 파일의 두 정의는 `PlanModel`의 같은 이름의 정의와 달리 활성 기체가 바뀐
것만으로는 계획을 끝내지 않는다. C# 구현이나 게임 동작을 증명하지 않는다.
단계가 이어지는 것, 자세 유지, 스로틀, 활성 전용 단계의 실패는 다루지 않는다.
-/

namespace SwitchModel

open PlanModel (VesselId State finishWhere)

/-- 활성 기체가 바뀐다. 결합 때문에 바뀌는 것은 `dock`이다. -/
def switchActive (new : VesselId) (s : State) : State :=
  { s with world := { s.world with active := new } }

/-- 두 기체가 결합하고, 그 때문에 활성 기체가 `new`가 된다(그대로일 수 있다). -/
def dock (a b new : VesselId) (s : State) : State :=
  { world := { s.world with active := new }
    plans := finishWhere (fun p => p.phase = .running ∧ (p.vessel = a ∨ p.vessel = b)) .docked s.plans }

end SwitchModel
