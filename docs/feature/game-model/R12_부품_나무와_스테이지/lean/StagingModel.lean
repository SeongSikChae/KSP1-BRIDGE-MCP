module

public import StagingModel.Tree
public import StagingModel.Attach
public import StagingModel.Numbering
public import StagingModel.Activation
public import StagingModel.Separation
public import StagingModel.TreeTheorems
public import StagingModel.CoupleTheorems
public import StagingModel.NumberTheorems

/-!
게임(KSP 1.12.5)의 부품 나무와 스테이지 번호의 모델.

게임 코드·설정과 저장된 파일에서 읽은 것은 `R12` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이
실제로 이 정의대로 움직인다는 것은 증명하지 않는다.
부품은 번호(`Nat`)로, 스테이지는 `R06`의 `ResourceModel`과 같은 정수로 적는다. 단위는 질량 t, 시간 s다.
부품에 정해진 번호, 기체의 종류와 질량, 서비스 모듈의 껍데기와 함께 떨어지는 자식, 켜기가 막힌 뒤
화면이 그려졌는지는 입력이다.
비행 중에 플레이어가 손으로 더한 빈 스테이지는 다루지 않는다.
화면에서 두 노드가 겹쳤는지, 부품을 처음 놓을 때 게임이 고르는 번호, 스테이지 안에서 켜지는 차례, 떼는 힘은 다루지 않는다.
-/
