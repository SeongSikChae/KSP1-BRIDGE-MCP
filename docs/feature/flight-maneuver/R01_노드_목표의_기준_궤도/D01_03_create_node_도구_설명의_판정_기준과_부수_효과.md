---
상태: 유효
---

# D01_03 create_node 도구 설명의 판정 기준과 부수 효과

## 상황

#58의 범위에는 "판정 기준을 도구 설명과 오류 문장에 적는다"가 있었다. 판정 기준은 바꾸지 않기로 했다(`D01_01`). 또 기준 궤도를 다시 계산하면 기존 노드의 노드 뒤 궤도(`get_nodes`의 `after`)가 바뀔 수 있다는 것을 `create_node` 도구 설명에 적을지 정해야 했다(`R01-R2`, `R01-A4`).

성공하는 `create_node`와 `delete_node`에서는 기존 노드의 노드 뒤 궤도가 바뀌는 것이 이번 변경이 새로 만드는 일이 아니다. 게임은 노드를 더하거나 Δv를 넣거나 지울 때마다(노드가 남으면) 모든 노드 뒤 궤도를 지금 기체 궤도로 다시 만들고, `create_node`와 `delete_node`는 지금도 그 경로를 거친다(아래 "전제").

## 전제

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| `create_node` 도구 설명에 이미 "A goal is met on the game's orbit after the node within 1 m"가 있다 | `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs` `CreateNode`의 `Description` | 읽음 |
| 원궤도 목표의 오류 문장에 이미 기준(1 m)과 노드 뒤 Ap·Pe, 노드 고도가 들어 있다 | `src/KspBridge.Mod.Modules.Maneuver/NodeEditor.cs` `Meet`의 `bad_request` 문장. 게임 시험에서 같은 문장을 받음 | 읽음, 실행 |
| 게임은 노드를 더하거나 Δv를 넣거나, 지운 뒤 노드가 남을 때 모든 노드 뒤 궤도를 지금 기체 궤도로 새로 만든다 | 디컴파일: `PatchedConicSolver.AddManeuverNode(UT, updateFlightPlan)` → `UpdateFlightPlan`, `ManeuverNode.OnGizmoUpdated` → `solver.UpdateFlightPlan()`, `ManeuverNode.RemoveSelf` → `solver.RemoveManeuverNode`(노드가 남으면 `Update(); UpdateFlightPlan();`), `PatchedConicSolver.CheckNextManeuver`(노드마다 `new Orbit()`) | 읽음 |
| `create_node`와 `delete_node`는 지금도 위 경로를 거친다 | `src/KspBridge.Mod.Modules.Maneuver/NodeEditor.cs` `Create`(`AddManeuverNode`, `OnGizmoUpdated`, 거절 때 `Remove`), `Delete`(`Remove`), `Remove`(`RemoveSelf`) | 읽음 |
| 고치기 전 코드에서도 원궤도 목표 노드를 만들려다 거절되어 지워질 때 첫 노드의 노드 뒤 궤도가 바뀐다 | 게임 시험(고치기 전 코드): 첫 노드 `after.apoapsis_m`이 2,863,331.6072 m에서 2,863,294.5824 m | 실행 |

## 결정

- 이슈 범위의 "판정 기준을 도구 설명과 오류 문장에 적는다"는 요구사항으로 두지 않는다. 기준이 바뀌지 않고 이미 도구 설명과 오류 문장에 있다.
- `create_node` 도구 설명은 바꾸지 않는다. 기존 노드의 노드 뒤 궤도가 바뀐다는 문장을 더하지 않는다(`R01-R2`, `R01-A4` 폐기).

## 이유

- 없음

## 버린 안

- 이슈 범위대로 판정 기준을 도구 설명과 오류 문장에 새로 적는다(요구사항으로 둔다).
- `create_node` 도구 설명에, 노드를 만들기 전에 기존 노드 뒤 궤도를 다시 계산하므로 기존 노드의 노드 뒤 궤도가 바뀔 수 있다는 문장 하나를 더한다(앞 결정).
- `create_node` 도구 설명에, 노드를 만들 때 게임이 기존 노드 뒤 궤도를 지금 기체 궤도로 다시 계산하므로 기존 노드의 노드 뒤 궤도가 바뀔 수 있다는 것을 원인을 바로 적어 더한다.
- 위 안에 더해 `delete_node`·`get_nodes` 설명에도 같은 사실을 적는다.

## 경위

- 2026-11-30: 앞 결정은 "`create_node` 도구 설명에, 노드를 만들기 전에 기존 노드 뒤 궤도를 지금 기체 궤도로 다시 계산하므로 기존 노드의 노드 뒤 궤도가 바뀔 수 있다는 문장 하나를 더한다(`R01-R2`)"였다. 바뀐 이유: 사실 오류. 기존 노드 뒤 궤도가 바뀌는 것은 이번 변경이 새로 만드는 일이 아니라 게임이 노드를 더하거나 지울 때마다 하는 동작이었다.

## 코드

- 없음(`src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs`를 바꾸지 않는다)
