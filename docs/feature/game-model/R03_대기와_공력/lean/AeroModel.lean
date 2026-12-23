module

public import AeroModel.Curve
public import AeroModel.Atmosphere
public import AeroModel.Drag
public import AeroModel.Shield
public import AeroModel.Lift
public import AeroModel.Vessel
public import AeroModel.Real
public import AeroModel.Performance
public import AeroModel.Theorems

/-!
게임(KSP 1.12.5)의 대기와 공력 모델.

게임 코드·설정·자산에서 읽은 것은 `R03` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이
실제로 이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 길이 m, 속도 m/s, 넓이 m², 힘 kN, 압력 kPa, 온도 K, 밀도 kg/m³이고, 위도와 편향각은 °다.
힘과 속도는 자전하는 천체 표면에 대한 것이다. 바람은 없다.
-/
