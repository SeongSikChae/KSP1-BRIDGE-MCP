module

public import WheelModel.Basic
public import WheelModel.Suspension
public import WheelModel.Strut
public import WheelModel.Tire
public import WheelModel.Stance
public import WheelModel.Damage
public import WheelModel.Drive
public import WheelModel.Real
public import WheelModel.SuspensionTheorems
public import WheelModel.TouchdownTheorems
public import WheelModel.StanceTheorems
public import WheelModel.DamageTheorems
public import WheelModel.DriveTheorems

/-!
게임(KSP 1.12.5)의 바퀴와 착륙 다리 모델.

게임 코드·설정에서 읽은 것과 비행에서 읽은 것은 `R09` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며,
게임이 실제로 이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 힘 kN, 회전력 kN·m, 질량 t, 길이 m, 속력 m/s, 각속도 rad/s, 시간 s이고, 천체의 해수면 중력은 G다. 경사의 기울기는
rad, 조향각은 °다.
완충의 세기, 부담, 제동 상태는 프레임마다의 식이고, 접지한 뒤의 움직임, 걸려 도는 움직임, 제동하며 가는 움직임은 이어지는
시간의 식이다. 완충 하나가 받치는 기체의 몫은 다리 방향으로만 움직인다.
부품의 값과 플레이어의 설정은 모두 입력이다. 바퀴가 아닌 부품이 지면에서 버티는 마찰의 비율도 입력이다. 바퀴의 회전을
프레임 안에서 나누어 푸는 것, 타이어의 마찰에서 기체에 주는 힘을 정하고 프레임마다 천천히 따라가게 하는 것, 지면 재질의
마찰 배수는 다루지 않는다. 경사에 멈춘 접점이 받는 힘은 상한만 다룬다.
-/
