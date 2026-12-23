module

public import PropulsionModel.Basic
public import PropulsionModel.Propellant
public import PropulsionModel.Engine
public import PropulsionModel.Intake
public import PropulsionModel.DualMode
public import PropulsionModel.Rcs
public import PropulsionModel.Burn
public import PropulsionModel.Calculator
public import PropulsionModel.Real
public import PropulsionModel.Theorems

/-!
게임(KSP 1.12.5)의 추진과 질량 변화 모델.

게임 코드·설정에서 읽은 것은 `R04` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이 실제로
이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 힘 kN, 질량 t, 소모량 t/s, 비추력 s, 속도 m/s, 시간 s, 압력 kPa, 공기 밀도 kg/m³이고, 비추력 곡선의 가로축만
atm이다. 스로틀과 추력 제한은 0과 1 사이다.
스로틀 반응과 추진제가 모자랄 때는 물리 프레임마다의 식이고, 속도 변화와 연소 시간은 질량이 이어서 줄어드는 식이다.
부품의 값은 모두 입력이다. 전략과 난이도가 추력과 소모에 곱하는 배수는 1이고, 물속이나 고배율 시간 가속은 다루지
않는다. 엔진마다 쓸 수 있는 추진제의 양은 입력이며, 어느 탱크에서 나오는지는 정하지 않는다.
-/
