module

public import ResourceModel.Flow
public import ResourceModel.Reach
public import ResourceModel.Feed
public import ResourceModel.Transfer
public import ResourceModel.Drain
public import ResourceModel.Theorems

/-!
게임(KSP 1.12.5)의 자원 저장과 흐름 모델.

게임 코드·설정에서 읽은 것은 `R06` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이 실제로
이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 자원의 양은 게임 단위, 질량 t, 밀도 t/단위, 시간 s다.
자원을 뽑아 쓰는 쪽만 다룬다. 탱크의 양은 0 이상 용량 이하이고 요구는 0 이상이다. 스테이지 번호와 더한 우선순위,
부품의 연결과 통과 설정, 엔진들이 요구하는 차례, 배출 밸브가 켜졌는지와 고른 자원은 입력이다. 게임이 채우지 못한 양이
1조분의 1 단위 이하이면 멈추는 것은 다루지 않는다.
-/
