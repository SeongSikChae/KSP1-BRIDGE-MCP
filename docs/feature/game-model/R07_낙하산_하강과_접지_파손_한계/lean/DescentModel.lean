module

public import DescentModel.Heat
public import DescentModel.Parachute
public import DescentModel.Canopy
public import DescentModel.Descent
public import DescentModel.Breakage
public import DescentModel.Building
public import DescentModel.Deployable
public import DescentModel.Terrain
public import DescentModel.Theorems

/-!
게임(KSP 1.12.5)의 낙하산 하강과 접지·파손 한계 모델.

게임 코드·설정·자산에서 읽은 것은 `R07` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이
실제로 이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 길이 m, 시간 s, 속도 m/s, 질량 t, 힘 kN, 압력 kPa, 온도 K, 각도 °이고, 낙하산이 펴지는 기압만 atm이다.
부품과 건물의 값, 난이도 설정, 외부 온도와 대류 계수, 아래 지면까지의 거리, 캐노피의 흔들림은 입력이다.
-/
