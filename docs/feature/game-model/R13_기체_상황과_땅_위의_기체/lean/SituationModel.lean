import SituationModel.Judge
import SituationModel.Ground
import SituationModel.Terrain
import SituationModel.Loading
import SituationModel.Saving
import SituationModel.JudgeTheorems
import SituationModel.GroundTheorems
import SituationModel.TerrainTheorems
import SituationModel.UseTheorems

/-!
게임(KSP 1.12.5)의 기체 상황 판정과 땅 위의 기체, 지형 위 높이와 지형 아래 제거, 불러오기와 물리 붙들기, 저장·기체 전환·
되돌리기, 저장에서 빠지는 잔해의 모델.

게임 코드·설정과 저장된 파일에서 읽은 것은 `R13` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며, 게임이
실제로 이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 거리·고도 m, 시간 s, 기압 kPa, 각속도 rad/s이고, 위도·경도와 시각 0의 자전각은 도다.
좌표계는 `R01`의 `OrbitModel`과 같이 z축이 자전축(북쪽)이다.
부품이 닿은 것, 고도의 기압, 지형을 만드는 단계의 높이, 자전 좌표계를 쓰는지는 입력이다.
-/
