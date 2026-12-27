module

public import MotionModel.Force
public import MotionModel.Frame
public import MotionModel.Continuous
public import MotionModel.FrameTheorems
public import MotionModel.ContinuousTheorems

/-!
게임(KSP 1.12.5)에서 힘을 받은 기체가 움직이는 식의 모델.

게임 코드·설정에서 읽은 것과 비행에서 읽은 것은 `R11` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며,
게임이 실제로 이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 힘 kN, 질량 t, 거리 m, 속도 m/s, 가속도 m/s², 각속도 rad/s, 시간 s다. 위치는 천체 중심에서 잰다.
자전 좌표계는 z축 둘레로 돌고, 위치와 속도는 그때 쓰고 있는 좌표계의 것이다. `Continuous`의 위치와 속도는 `IsLaterOnOrbit`의
`s`와 `later`를 빼면 돌지 않는 좌표계의 것이다.
힘의 크기, 부품의 질량, 물리 프레임 시간, 화면이 그려졌는지는 모두 입력이다. 기체는 레일이 아닌 물리 상태에 있다고 본다.
땅이나 다른 것에 닿아 받는 힘과 기체의 회전은 다루지 않는다. 좌표계가 바뀌는 프레임 하나의 움직임과, 기준 천체가 바뀌는
프레임도 다루지 않는다.
-/
