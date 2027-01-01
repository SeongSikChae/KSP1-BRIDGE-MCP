module

public import PowerModel.Sunlight
public import PowerModel.Generate
public import PowerModel.Battery
public import PowerModel.Consume
public import PowerModel.Shadow
public import PowerModel.Theorems

/-!
게임(KSP 1.12.5)의 전력의 모델: 태양 전지와 다른 장치가 만드는 전력, 천체의 그림자, 배터리를 채우고 쓰는 것, 장치가 요구하는 양과
모자랄 때의 변화.

게임 코드·설정·자산에서 읽은 것과 게임에서 잰 것은 `R16` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이
실제로 이 정의대로 움직인다는 것은 증명하지 않는다.
전력의 양은 `ElectricCharge` 단위다. 길이 m, 햇빛 W/m², 온도 K, 시간 s다.

가정과 한계:
- 장치의 값(발전량, 소비, 문턱이 아닌 배율)과 노출된 표면의 온도, 물에 잠긴 비율, 지형이나 부품이 태양을 가리는지는 입력이다.
- 공기 속의 햇빛은 화면을 그린 뒤 지난 물리 프레임의 수에 따라 달라진다. 그 수는 입력이고, 프레임마다 다르다.
- 그림자에는 반그림자가 없고, 기체는 천체의 반지름 밖에 있다.
- 그림자 시간은 원 궤도에서 태양의 방향이 한 바퀴 동안 바뀌지 않는 것으로 구한다.
- 한 프레임에 장치들이 도는 차례는 정하지 않는다.
- 게임에서 견준 것은 태양 전지의 발전량뿐이다. 그림자 시간은 한 번 재었고, 나머지는 코드로 읽은 것에 기댄다.
-/
