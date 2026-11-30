---
상태: 유효
---

# D01_02 get_nodes의 노드 뒤 궤도

## 상황

`get_nodes`는 노드 뒤 궤도(`after`)를 게임이 마지막으로 비행 계획을 계산했을 때의 값으로 보인다. 게임 시험에서 첫 노드의 `after.apoapsis_m`이, 다시 계산한 값과 약 37 m 달라질 때까지(약 91 게임 초) 그대로 보였다. `R01-R1`은 `create_node`만 다시 계산하므로, `get_nodes`도 다시 계산할지 정해야 했다.

## 전제

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| `get_nodes`는 노드 뒤 궤도를 마지막으로 계산된 `nextPatch`로 보이고, 남은 Δv만 지금 기체 궤도로 계산한다 | `src/KspBridge.Mod.Modules.Maneuver/NodeReader.cs` `After`·`Info`(`GetBurnVector(vessel.orbit)`). 게임 시험: 기체 궤도가 바뀌는 동안 `after.apoapsis_m`은 그대로, `remaining_dv_mps`는 667.650953 → 667.650912 | 읽음, 실행 |
| `execute_node`는 시작할 때와 기다리는 동안 노드 뒤 궤도를 다시 계산하므로, 실행에는 `get_nodes`가 보인 낡은 값이 쓰이지 않는다 | `src/KspBridge.Mod.Modules.Maneuver/ExecuteNodeStep.cs` `Begin`·`Judge`의 `Refresh` | 읽음 |

## 결정

- `get_nodes`는 이번 범위에 넣지 않는다. 다시 계산하지 않고 마지막으로 계산된 노드 뒤 궤도를 지금처럼 보인다.

## 이유

- 없음

## 버린 안

- `get_nodes`도 읽기 전에 비행 계획을 다시 계산한다. 보이는 값이 지금 기체 궤도 기준이 되지만, 지금 "Does not change anything"인 도구의 뜻이 바뀐다.
- `get_nodes` 설명에, 보이는 노드 뒤 궤도가 노드를 만들거나 바꿀 때 계산한 값이라고 적는다.

## 경위

- 없음

## 코드

- 없음(`src/KspBridge.Mod.Modules.Maneuver/NodeReader.cs`, `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs` `GetNodes`를 바꾸지 않는다)
