import OrbitModel.Num
import OrbitModel.Vec
import OrbitModel.Gravity
import OrbitModel.Conic
import OrbitModel.Evaluate
import OrbitModel.Transfer
import OrbitModel.Maneuver
import OrbitModel.Real
import OrbitModel.Sphere
import OrbitModel.Theorems

/-!
게임(KSP 1.12.5)의 중력·궤도·영향권 전환 모델.

여기 있는 정의는 게임 코드와 자산에서 읽은 식을 옮긴 것이고(출처는 `R01` "전제"), 정리는 그 정의에서 따라
나오는 것이다. 게임이 실제로 이 정의대로 움직인다는 것은 증명하지 않는다.

식은 `Num`이 준 연산만 쓰는 정의 하나로 두어, `ℝ`에서는 증명에, `Float`에서는 값 계산에 같은 정의를 쓴다.
단위는 m, s, rad이고, 궤도면의 방향을 정하는 세 각만 게임 필드와 같이 °다.
좌표는 z축이 천체의 북쪽인 오른손 좌표다.
-/
