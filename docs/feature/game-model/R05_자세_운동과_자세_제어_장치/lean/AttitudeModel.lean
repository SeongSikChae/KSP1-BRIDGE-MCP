module

public import AttitudeModel.Basic
public import AttitudeModel.Motion
public import AttitudeModel.Wheel
public import AttitudeModel.Gimbal
public import AttitudeModel.Thruster
public import AttitudeModel.Steering
public import AttitudeModel.Estimate
public import AttitudeModel.Sas
public import AttitudeModel.Hold
public import AttitudeModel.Guidance
public import AttitudeModel.Real
public import AttitudeModel.Stability
public import AttitudeModel.Theorems

/-!
게임(KSP 1.12.5)의 자세 운동과 자세 제어 장치 모델.

게임 코드·설정에서 읽은 것은 `R05` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이 실제로
이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 힘 kN, 질량 t, 거리 m, 회전력 kN·m, 관성 t·m², 각속도 rad/s, 시간 s, 압력 kPa다. 자세의 오차는 rad, 노즐의
기울기와 편향각은 °다.
부품과 장치의 자리와 방향은 기체 좌표(조종 기준 부품의 좌표)로 적고, 회전의 `x`, `y`, `z`는 피치, 롤, 요다. 회전의 부호는
벡터를 게임의 왼손 좌표 성분으로 적었을 때의 것이라, 양의 조종 입력은 각속도를 음의 쪽으로 바꾼다.
기체는 휘지 않는다. 부품과 장치의 값은 모두 입력이고, SAS의 이득과 배율, 문턱, 회전 저항의 배수만 모델에 있다.
-/
