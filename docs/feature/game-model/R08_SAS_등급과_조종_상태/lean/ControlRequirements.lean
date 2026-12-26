/-
R08 SAS 등급과 조종 상태 — 요구사항 ID 이름의 정리.

이 정리들이 증명하는 것은 `ControlModel`에 Lean으로 쓴 게임 모델의 성질이다. 게임이 그 모델대로 움직인다는
것은 증명하지 않는다.

다른 스펙은 이 모듈을 import하지 않는다. 영역이 달라도 요구사항 ID가 같을 수 있어 이름이 겹친다. 같은 정리가
`ControlModel`에 요구사항 ID가 아닌 이름으로 있다.
-/
import ControlModel

open ControlModel

/-- `R08-R5`: 조종원들의 상태 가운데 숫자가 가장 큰 것을 푼 수준은, 상태마다 푼 수준 가운데 가장 높은 것과 같다. -/
theorem «R08-R5» : ∀ states : List SourceState,
    (highestState states).level = highestLevel (states.map (·.level)) :=
  highest_state_level
