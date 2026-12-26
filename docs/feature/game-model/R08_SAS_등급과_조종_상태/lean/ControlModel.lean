module

public import ControlModel.Level
public import ControlModel.Command
public import ControlModel.Craft
public import ControlModel.Skill
public import ControlModel.Theorems

/-!
게임(KSP 1.12.5)의 SAS 등급과 조종 상태 모델.

게임 코드·설정에서 읽은 것은 `R08` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이 실제로
이 정의대로 움직인다는 것은 증명하지 않는다.
승무원의 등급, 요청하고 받은 자원의 양, 통신이 이어졌는지, 부품의 설정은 모두 입력이다. 자원의 양은 요청한 것과 받은
것의 단위가 같으면 되고, 수의 형은 정하지 않는다.
SAS 모드의 방향과, 등급 말고 모드를 쓸 수 있는 조건은 `R05`의 `AttitudeModel`에 있다.
-/
