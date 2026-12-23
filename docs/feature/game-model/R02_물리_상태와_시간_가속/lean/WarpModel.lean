import WarpModel.Tracking
import WarpModel.Warp
import WarpModel.Range
import WarpModel.Frame
import WarpModel.Control
import WarpModel.Theorems

/-!
게임(KSP 1.12.5)의 기체 상태 갱신과 그 차례, 레일 시간 가속의 배율 상한, 물리가 켜지고 꺼지는 거리, 배율을 바꾸는
조작이 막히는 조건의 모델.

여기 있는 정의는 게임 코드와 설정·자산에서 읽은 조건과 표를 옮긴 것이고(출처는 `R02` "전제"), 정리는 그
정의에서 따라 나오는 것이다. 게임이 실제로 이 정의대로 움직인다는 것은 증명하지 않는다.

거리·고도·압력처럼 견주는 값의 형 `α`는 정하지 않는다. `Nat`에서 옮긴 값과 사칙 연산, 크기 비교만 쓰므로
`Rat`과 `ℝ` 어느 쪽의 정리와도 함께 쓸 수 있다.
-/
