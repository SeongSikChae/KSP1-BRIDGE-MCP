import PlanModel

/-
R03 멀어진 기체의 비행 유지와 활성 전환 — 형식 명제.

정리의 이름은 요구사항 ID다. 계획의 자리는 `PlanRequirements`와 같이 낸 차례(목록의 번호)로 가리킨다.
규칙의 정의는 `PlanModel`의 것을 쓴다. C# 구현이나 게임 동작을 증명하지 않는다.
단계가 이어지는 것, 자세 유지, 스로틀, 활성 전용 단계의 실패는 다루지 않는다.
-/

open PlanModel

/-- 활성 기체가 바뀌어도 실행 중이거나 대기 중인 계획은 그대로다. 결합 때문에 바뀐 것이면 결합한 기체에서 실행 중이던
계획만 `docked`로 끝나고 나머지는 그대로다. -/
theorem «R03-R8» (s : State) (i : Nat) (p : Plan) (h : s.plans[i]? = some p) (ho : p.isOpen) :
    (∀ v, (switchActive v s).world.active = v ∧ (switchActive v s).plans[i]? = some p) ∧
    (∀ a b v, v ≠ s.world.active →
      (dock a b v s).world.active = v ∧
      (p.phase = .running ∧ (p.vessel = a ∨ p.vessel = b) →
        (dock a b v s).plans[i]? = some (p.finish .docked)) ∧
      (¬ (p.phase = .running ∧ (p.vessel = a ∨ p.vessel = b)) →
        (dock a b v s).plans[i]? = some p)) := by
  refine ⟨fun v => ⟨rfl, h⟩, fun a b v _ => ⟨rfl, fun hc => ?_, fun hc => ?_⟩⟩
  · simp [dock, finishWhere, h, ho, hc]
  · simp [dock, finishWhere, h, hc]
