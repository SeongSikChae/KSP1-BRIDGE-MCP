module

public import CouplingModel.Basic
public import CouplingModel.Separation
public import CouplingModel.Docking
public import CouplingModel.Merge
public import CouplingModel.Shell
public import CouplingModel.Real
public import CouplingModel.SeparationTheorems
public import CouplingModel.DockingTheorems
public import CouplingModel.MergeTheorems
public import CouplingModel.ShellTheorems

/-!
게임(KSP 1.12.5)의 결합과 분리 모델.

게임 코드·설정에서 읽은 것과 비행에서 읽은 것은 `R10` "전제"에 적은 것뿐이다. 정리는 이 모델의 정의에서 따라 나오며,
게임이 실제로 이 정의대로 움직인다는 것은 증명하지 않는다.
단위는 힘 kN, 회전력 kN·m, 질량 t, 거리 m, 속도 m/s, 각속도 rad/s, 시간 s, 에너지 kJ이고, 게임이 °로 적은 각은 °다.
자리와 방향은 돌지 않는 한 좌표로 적고, 벡터의 성분은 게임의 왼손 좌표의 것이다. 기체 좌표로 적은 것은
`FairingMotion.vesselSpin`뿐이다.
부품의 값, 플레이어의 설정, 물리 프레임 시간은 모두 입력이다. 기체는 레일이 아닌 물리 상태에 있다고 본다.
떼거나 붙는 프레임에 다른 힘은 넣지 않는다. 한쪽 기체는 질량 중심의 속도로만 다루고, 접합이 휘는 것과 떨어진 기체의
회전은 다루지 않는다. 끌리는 동안의 움직임과 포트가 부딪치는 것도 다루지 않는다.
-/
