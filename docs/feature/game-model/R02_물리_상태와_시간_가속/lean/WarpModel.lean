import WarpModel.Tracking
import WarpModel.Warp
import WarpModel.Range
import WarpModel.Frame
import WarpModel.Control
import WarpModel.RateChange
import WarpModel.AutoWarp
import WarpModel.Alarm
import WarpModel.BodyTransition
import WarpModel.Theorems
import WarpModel.TimingTheorems

/-!
게임(KSP 1.12.5)의 기체 상태 갱신과 그 차례, 레일 시간 가속의 배율 상한, 물리가 켜지고 꺼지는 거리, 배율을 바꾸는
조작이 막히는 조건, 배율이 바뀌는 동안의 시간, 정한 시각까지 하는 자동 가속, 알람이 가속을 멈추는 규칙, 레일에서 기준
천체가 바뀌는 프레임의 모델.

여기 있는 정의는 정리를 쓰고 증명하려고 만든 것(`AutoWarp.Undisturbed`, `TimingTheorems`의 `OnTime` 등)을 빼면
게임 코드와 설정·자산에서 읽은 조건과 표를 옮긴 것이고(출처는 `R02` "전제"), 정리는 그 정의에서 따라 나오는
것이다. 게임이 실제로 이 정의대로 움직인다는 것은 증명하지 않는다.

거리·고도·압력처럼 견주는 값의 형 `α`는 정하지 않는다. `Nat`에서 옮긴 값과 사칙 연산, 크기 비교만 쓰므로
`Rat`과 `ℝ` 어느 쪽의 정리와도 함께 쓸 수 있다. `TimingTheorems`에는 `α`가 순서체여야 하는 정리가 있다.
-/
