module

public import HeatModel.Capacity
public import HeatModel.Convection
public import HeatModel.Radiation
public import HeatModel.Conduction
public import HeatModel.Update
public import HeatModel.Overheat
public import HeatModel.Ablation
public import HeatModel.Radiator
public import HeatModel.Core
public import HeatModel.Engine
public import HeatModel.Theorems

/-!
게임(KSP 1.12.5)의 열 모델. 부품이 받고 내보내고 나누는 열, 물리 프레임마다의 온도, 과열로 터지는 조건을 정의한다.

게임 코드와 설정에서 읽은 것은 `R14` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이 실제로 이
정의대로 움직인다는 것은 증명하지 않는다.
단위는 온도 K, 열 kW(코어의 열만 kJ), 열용량 kJ/K, 질량 t, 넓이 m², 시간 s, 속력 m/s, 밀도 kg/m³이고, 햇빛과 천체에서
오는 열의 세기는 W/m²다.

가정과 한계:
- 부품의 값, 난이도와 천체의 배수, 기온과 밀도, 천체의 표면 온도와 반사율은 입력이다.
- 충격파가 대류에 주는 영향과, 태양이나 천체를 가리는 부품의 몫은 배수로 받는다.
- 전도는 두 부품 사이의 식이다. 한 부품에 여럿이 이어져 게임이 함께 줄이는 몫은 정의하지 않고, 갱신에는 다른 부품에서 들어오는
  열을 입력으로 받는다.
- 엔진의 배기가 맞은 부품을 데우는 열은 없다.
- 게임의 난수는 0과 1 사이의 수로 받는다.
- 공기를 지난 햇빛은 화면을 그린 뒤 지난 물리 프레임의 수에 따라 달라진다. 그 수는 입력이다.
-/
