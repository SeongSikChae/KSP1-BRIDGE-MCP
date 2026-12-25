module

public import OrbitModel.Num
public import OrbitModel.Vec
public import OrbitModel.Gravity
public import OrbitModel.Conic
public import OrbitModel.Evaluate
public import OrbitModel.Transfer
public import OrbitModel.Maneuver
public import OrbitModel.Real
public import OrbitModel.Sphere
public import OrbitModel.Closest
public import OrbitModel.Lambert
public import OrbitModel.Theorems

/-!
게임(KSP 1.12.5)의 중력·궤도·영향권 전환 모델.

게임 코드와 자산에서 읽은 것은 `R01` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이
실제로 이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 m, s, rad이고, 궤도면의 방향을 정하는 세 각만 게임 필드와 같이 °다.
좌표는 z축이 천체의 북쪽인 오른손 좌표다.
-/
