---
출처: R01-R1, D01_01, D01_02, D01_03, D01_04
상태: 끝남
---

# T01_01 create_node의 기준 궤도를 지금 기체 궤도로 다시 계산

이 태스크가 하는 일: `create_node`가 노드 시각과 목표 Δv를 정하기 전에 게임의 비행 계획을 지금 기체 궤도로 다시 계산해, 그렇게 다시 만든 마지막 노드 뒤 궤도(노드가 없으면 지금 궤도)를 기준 궤도로 쓰게 한다(`D01_01`). 앞 노드를 만든 뒤 시간이 지나 기체 궤도가 바뀌어도 정지 궤도 고도의 원궤도 목표 노드가 1 m 판정에 걸리지 않게 하는 것이 목적이다(#58). `get_nodes`와 `create_node` 도구 설명, 1 m 판정, `Secant` 보정은 바꾸지 않는다(`D01_01`~`D01_03`).

## 읽을 것

- 요구사항: `R01-R1`(`R01-R2`는 폐기)
- 수용 기준: `R01-A1`(`R01-A2`~`R01-A4`는 폐기. 특히 고치기 전 코드의 거절 재현은 기준이 아니다)
- 결정: `D01_01`(방식과 범위: 이 태스크가 구현하는 것), `D01_02`(`get_nodes`는 바꾸지 않음), `D01_03`(도구 설명은 바꾸지 않음), `D01_04`(`R01-A1`은 기준 궤도가 낡은 상태인 실행에서만 판정, 문턱 10 m. 판정할 실행을 얻는 방법·문턱을 재는 방법·결과를 읽는 방법은 이 문서의 검증 방법에 있다)
- 계약: 없음(이 스펙에는 `C01`이 없다)
- `R01` "용어"(물리 상태, 정지 궤도 고도, 기준 궤도, 기준 궤도가 낡은 상태)와 "지금 동작"
- 위험 (가)를 읽으려면: 옛 형식 문서 `docs/features/flight-maneuver.md` R9의 오류 항목, `docs/specs/기동-노드/decisions.md` D016(`execute_node`가 같은 호출을 이미 쓰는 이유)

## 고칠 파일

- `src/KspBridge.Mod.Modules.Maneuver/NodeEditor.cs`: `Create` 한 곳. 기준 궤도를 읽는 줄(지금 28~30줄의 `NodeReader.Nodes(vessel)`, `last.nextPatch`, `vessel.orbit`) 앞에서 `solver.UpdateFlightPlan()`을 부른다.
- 바꾸지 않는 것: `NodeTime.cs`, `NodeGoal.cs`, `NodeReader.cs`, `ManeuverModule.cs`, `ExecuteNodeStep.cs`, `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs`(도구 설명, `D01_03`), `tests/` 아래 전부.
- 구현·검증 뒤 맞추는 문서(spec-driven 4절):
  - `docs/feature/flight-maneuver/R01_노드_목표의_기준_궤도/R01_노드_목표의_기준_궤도.md`: "지금 동작"의 32줄(기준 궤도를 먼저 읽는다는 설명)을 다시 계산한 뒤 읽는 것으로 고치고, 39줄(80 km 원궤도에서 원궤도 목표 노드가 거절된 기록)은 고친 뒤의 결과로 바꾸거나 지운다(경위는 적지 않는다). 수용 기준 `R01-A1`의 "최신 검증"에 `V01_01`, 요구사항 `R01-R1` 상태를 `반영`(승인 기록은 그대로 남김), 번호 대장의 `T01_01` 상태를 `끝남`으로 한다. "파일"·"범위 밖"·"용어"는 이 태스크가 바꾸지 않는다.
  - `D01_01_노드_목표의_기준_궤도를_다시_계산하는_방식과_범위.md`: "코드" 절의 "(구현 전)"을 지우고 구현한 위치를 적는다("코드" 절은 고치기만 하면 된다. spec-driven 3절 3번).
  - `V01_01_create_node의_기준_궤도를_지금_기체_궤도로_다시_계산.html`: 새로 쓰는 검증 보고서(`T01_01`과 같은 제목).
  - `D01_02`·`D01_03`·`D01_04`의 "코드" 절은 "없음"이고 그대로 둔다. `R00`의 스펙 목록 요약도 그대로다. 저장소 `ReadMe.md`의 `create_node` 설명은 기준 궤도를 다루지 않으므로 고치지 않는다.

## 할 일

### 단계 1: 구현(`R01-R1`, `D01_01`)

- `NodeEditor.Create`에서 `PatchedConicSolver solver`를 얻은 뒤(26줄), `NodeReader.Nodes(vessel)`(28줄)보다 앞에서 다음을 한다.

  ```csharp
  // The game keeps the orbit after a node from when the flight plan was last updated; recompute it from the vessel's orbit
  // now, so the node time and the goal are worked out on the same orbit the new node will sit on (R01-R1, D01_01).
  solver.UpdateFlightPlan();
  ```

  `solver`는 `RequireReady`(`NodeAvailability.Judge`의 `HasSolver`, `NodeAvailability.cs` 63~64줄)가 이미 없음을 거절하므로 null이 아니다. 노드가 없으면 `UpdateFlightPlan`은 바로 돌아온다(위험의 게임 동작 표).
- 이 한 곳이 모든 `create_node` 호출에 적용되는 이유(`D01_01` 범위, 구현 후 검토에서 코드로 본다): 기준 궤도는 `Create`가 한 번만 읽는다. 마지막 노드(`last`)와 기준 궤도(`reference`)는 28~30줄에서 정해지고, 시각 규칙(34줄), 상태 벡터(35줄), 목표 계산(44~51줄), 노드 고도(60줄)는 모두 그 `reference`와 `r`·`v`에서 나온다. 시각이 `ut`·`in_s`·`at` 가운데 무엇이든, Δv가 성분이든 어느 목표든 같은 읽기를 거치므로 그 앞에 부르면 호출의 종류와 상관없이 적용된다. 이 호출을 따로 두는 곳은 없어야 한다.
- 기준 궤도를 읽고 노드를 더하는 사이에는 렌더 프레임이 끝나지 않으므로(요청은 한 번의 `Update`에서 처리됨, `D01_01` 전제 "한 요청을 처리하는 동안 기체 궤도는 바뀌지 않는다") 기체 궤도는 다시 계산한 값 그대로 노드를 더하는 `AddManeuverNode`까지 간다.
- 1 m 판정(`Meet`의 `GoalM`)·`Secant`·오류 문장·`NodeTime`·`NodeGoal`은 고치지 않는다.

확인: `dotnet build KspBridge.slnx`가 성공하고 `dotnet test KspBridge.slnx`가 통과한다(기존 시험 전부. 이 변경을 직접 잡는 단위 시험은 없다: 위험). 코드를 읽어 `Create` 안의 `UpdateFlightPlan` 호출이 하나이고, 조건 없이 `NodeReader.Nodes(vessel)`와 `vessel.orbit`·`last.nextPatch` 읽기 앞이며, `NodeTime.Resolve` 앞인지 본다.

### 단계 2: 게시와 새 코드 확인

- 게시 전에 `get_status`의 `generation.n`과 `versions.modules`에서 `KspBridge.Mod.Modules.Maneuver`의 버전을 적어 둔다.
- 저장소 `ReadMe.md`의 절차대로 `dotnet publish src/KspBridge.Mod.Core`를 한다(Mod 모듈 전체가 새 세대로 나간다. 서버 모듈은 바뀌지 않아 게시하지 않는다). 게시나 `reload`는 실행 중인 계획을 `end_reason=reload`로 끝내므로 시험 비행을 만들기 전에 한다.

확인: `get_status`에서 `generation.n`이 게시 전보다 커지고, `KspBridge.Mod.Modules.Maneuver` 버전이 바뀌고, `ready`가 true이고, `generation.last_error`가 null이다. 세대가 바뀌지 않으면 `reload`를 부른 뒤 다시 본다. 새 코드가 실제로 다시 계산하는지는 단계 3의 판정이 보인다(코드가 올라갔다는 것만으로는 다시 계산한다는 것을 알 수 없다).

### 단계 3: 게임에서 `R01-A1` 확인

- 아래 검증 방법 표대로 한다. 기다림이 가장 큰 비용이다. 기준 궤도가 낡으려면 앞 노드를 만든 뒤 게임 시간이 지나야 하고, 그 몫이 문턱(10 m)을 넘는지는 해 봐야 안다. 처음 60초에서 넘지 못하면 늘려 가며 되풀이하므로 최악이면 게임 시간 약 820초(실제 약 14분)가 든다.
- 끝나면 만든 노드를 `delete_node`(`all` true)로 지운다.

확인: 판정할 실행(낡은 상태인 실행) 하나에서 `R01-A1`의 판정이 났다. 낡은 상태를 만들지 못했으면 `R01-A1`은 미확인이고, 멈춰 사용자에게 알린다.

### 단계 4: 문서 맞춤과 검증 보고서

- "고칠 파일"의 문서를 맞추고 검증 보고서 `V01_01`을 쓴다. 보고서에는 실행마다 `A`·`B`·`|B−A|`·판정 여부(낡은 상태인지)·생성 결과를 적고, 항목마다 검증 경로(실제 MCP 호출)를 적는다.

확인: `R01`의 `R01-A1` "최신 검증"에 `V01_01`이 있고 번호 대장의 `T01_01`이 `끝남`이다.

## 위험

**(가) 실패한 `create_node`도 기존 노드의 노드 뒤 궤도(`get_nodes`의 `after`)를 바꾼다.** 다시 계산은 `Create` 맨 앞이므로, 노드를 더하기 전에 끝나는 거절에서도 이미 일어난다. 그 거절은 기준 궤도 없음(`NodeEditor.cs` 31~32줄), 노드 시각 규칙(`NodeTime.cs` 61~68줄: 지금 이후가 아님, 마지막 노드 이후가 아님, 기준 궤도의 영향권 끝 이후. 78~81줄: 열린 궤도에 원지점·근지점이 없음), 목표 계산(`NodeGoal.cs` 40~47줄·62~63줄: 목표가 범위 밖이거나 진행 성분만으로 닿지 못함, 126줄: 수평 속도 없음)이다. 이런 요청은 노드를 더하지도 지우지도 않지만 기존 노드의 `after`는 지금 기체 궤도 기준으로 바뀔 수 있다. 노드를 더한 뒤의 거절(`Meet`, `node.nextPatch == null`)은 지금도 `AddManeuverNode`·`OnGizmoUpdated`·`RemoveSelf`가 같은 다시 계산을 하므로 새로 생기는 일이 아니다(`D01_03` 전제).
- 옛 형식 `docs/features/flight-maneuver.md` R9의 오류 항목은 "`bad_request`이고 노드 목록이 바뀌지 않는다"고 적는다. 노드의 수·UT·Δv로 읽으면 부딪치지 않고, `after`까지 같다고 읽으면 부딪친다. R9가 시험한 오류 가운데 `Create` 안에서 거절되는 것은 마지막 노드보다 이른 `ut`(`NodeTime.cs` 63~65줄)와 노드 시각의 고도보다 낮은 `goal.apoapsis_m`(`NodeGoal.cs` 40~41줄)이다. 발사대 거절(`NodeTime.cs` 46~47줄)도 `Create` 안에서 일어나며 R9 시험 때 그 기체에 노드가 있었는지는 옛 문서(`docs/specs/기동-노드/spec.md` 79줄, `plan.md` 155줄, `tasks.md` T043)에 기록이 없다(미확인). 나머지 오류(시각 없음·둘, 성분과 `goal` 위반, 모두 0, 모르는 인자)는 `ManeuverModule.cs` 28줄의 `NodeArgs.Create`가, 실행 중인 계획은 30줄의 `RequireNoPlan`이 `Create` 전에 거절해 다시 계산이 없다. 옛 문서는 고치지 않는다(규칙). 이 태스크는 R9를 다시 시험하지 않는다.
- 노드가 지워지지는 않는다(궤도 위의 기체. 아래 (나)와 같은 근거로 기체 궤도 구간이 활성이면 지난 노드도 지워지지 않는다). 알아채는 방법: 거절된 `create_node` 앞뒤의 `get_nodes`에서 노드 수·UT·Δv가 같고 `after`만 다를 수 있다. 수·UT·Δv가 다르면 짐작과 다른 것이니 멈춰 보고한다(이 태스크의 시험 순서에는 거절 경로가 없어 일부러 보지 않는다).

**(나) 알려 둔 위험: 착지·착수한 채 레일 위인 기체에 지난 노드가 있으면 `create_node`의 다시 계산이 노드를 지울 수 있다.**
- 게임 동작(읽음. 게임 `Assembly-CSharp.dll`(KSP 1.12.5)을 ilspycmd 11.0.0.9375로 디컴파일한 출력의 줄): `Vessel.GoOnRails`는 착지·착수 기체의 궤도 갱신 방식을 `IDLE`로 둔다(`Vessel` 5527줄 `GoOnRails`, 5602~5613줄). `PatchedConicSolver.Update`는 모든 구간의 `activePatch`를 끄고(306줄) `IDLE`이면 켜지 않고 돌아온다(315줄). 구간을 켜는 곳은 `PatchedConics._CalculatePatch`의 `p.activePatch = true`(`PatchedConics` 752줄)다. `FindPatchContainingUT`는 꺼진 구간에서 멈춰 null을 준다(`PatchedConicSolver` 586줄). `UpdateFlightPlan`은 맨 앞 노드가 놓일 구간이 null이고(467줄) 그 노드의 UT가 지금보다 이르면(477줄) "removed unsolveable stale Maneuver Node"를 남기고 그 노드를 `RemoveSelf`로 지운다(486~488줄). 구간이 활성이면(궤도 위) 지난 UT도 구간 시작(`StartUT` = 지금, `Update` 안에서 정함)에 걸려 구간을 찾으므로(`FindPatchContainingUT` 601~617줄) 지워지지 않는다.
- 그래서 착지·착수한 레일 기체에 지난 맨 앞 노드가 있으면, 다시 계산이 `NodeTime.Resolve`의 착지 거절(`NodeTime.cs` 46~47줄)보다 앞에서 그 노드를 지운 채 `bad_request`가 될 수 있다(`Create`는 기준 궤도를 읽는 줄 앞에서 다시 계산한다). 지금 코드는 착지 거절이 먼저라 지우지 않으므로 이 변경으로 새로 생기는 위험이다. **게임에서 그 상태(노드가 있는 채 착지·착수한 레일 기체)가 생기는지는 읽어서는 판정할 수 없었고 시험하지 않았다(미확인).**
- 피해 평가: 지워지는 것은 UT가 이미 지난 맨 앞 노드다. 그런 노드는 `execute_node`도 warp도 시작하지 못한다(옛 형식 `docs/features/flight-maneuver.md` R6, 코드 `NodeStart.cs` 55줄 착지 거절·57줄 `Now >= NodeUt` 거절). 같은 다시 계산을 이미 거치는 경로도 있다. `execute_node`는 `Begin`에서 `Refresh`(`ExecuteNodeStep.cs` 72줄)를 부른 뒤 `FirstNodeStart`(73줄)에서 착지를 거절하고, `delete_node`는 노드가 남으면 `NodeEditor.Delete`(120~134줄)가 `Remove`(140~144줄)의 `RemoveSelf`로 `RemoveManeuverNode`를 불러 같은 다시 계산을 한다(`PatchedConicSolver` 989줄).
- 알아채는 방법: 노드가 있는 채 착지·착수한 기체에서 거절된 `create_node` 앞뒤의 `get_nodes`에서 노드 수가 줄면 이 위험이 일어난 것이다. 이 태스크의 검증 방법은 착지 경로를 시험하지 않는다(수용 기준 밖, 미확인).

**(다) 이 문서가 기대는 게임·코드 동작과 확인 상태.**

| 동작 | 출처(이 작업에서 읽음) | 확인 |
| --- | --- | --- |
| 노드가 없으면 `UpdateFlightPlan()`은 바로 돌아온다. 그래서 노드가 없을 때의 기준 궤도는 이 호출과 상관없이 지금 궤도(`vessel.orbit`)다 | `PatchedConicSolver` 디컴파일 450~452줄 | 읽음 |
| `AddManeuverNode`가 `UpdateFlightPlan`을 부른다. `OnGizmoUpdated`·노드가 남는 `RemoveManeuverNode`도 부른다 | `PatchedConicSolver` 912~934줄, 989줄. 나머지는 `D01_01` 전제 "`AddManeuverNode`, `OnGizmoUpdated`, 노드가 남는 `RemoveManeuverNode`는 그 자리에서 `UpdateFlightPlan`을 불러 모든 노드 뒤 궤도를 다시 만든다" | 읽음 |
| 같은 요청 안에서 거듭 다시 계산해도 노드 뒤 궤도가 같다 | `D01_01` 전제 "같은 요청 안에서 `UpdateFlightPlan`을 거듭 불러 다시 만든 노드 뒤 궤도는 … 같은 값이다"(디컴파일과 고치기 전 코드의 게임 시험으로 본 간접 근거) | 읽음(간접 실행) |
| 요청 하나를 처리하는 동안 기체 궤도는 바뀌지 않는다 | `D01_01` 전제 "한 요청을 처리하는 동안 기체 궤도는 바뀌지 않는다" | 읽음 |
| `get_nodes`는 다시 계산하지 않고 마지막으로 계산된 노드 뒤 궤도를 보인다(검증의 `A`를 읽는 근거) | `NodeReader.cs` 60~93줄(`Info`·`After`), `D01_02` 전제 | 읽음, 실행 |
| 궤도 위(구간 활성)의 기체는 지난 노드가 있어도 다시 계산이 그 노드를 지우지 않는다 | 위험 (나)의 줄들 | 읽음(이 호출 경로를 게임에서 지난 노드로 시험한 적은 없음) |
| 노드가 있는 채 착지·착수한 레일 기체가 게임에서 생기는지 | 없음(위험 (나)에 알려 둠) | 미확인 |
| 검증 `A`(`get_nodes`)와 `B`(`create_node` 뒤 `get_nodes`)의 차이가 낡은 정도를 잰다. `B`는 이 요청이 다시 계산한 값이다 | `D01_04` 전제 "기준 궤도가 얼마나 낡았는지는 응답으로 잴 수 있다" | 읽음, 실행 |

**(라) 이 변경을 잡는 단위 시험이 없다.** `NodeEditor`는 게임 타입(`Vessel`·`PatchedConicSolver`)을 쓰고, 소스에서 `NodeEditor`를 부르는 곳은 `ManeuverModule.cs`와 `ExecuteNodeStep.cs`뿐이며 `tests/`에는 없다. 이미 있는 `NodeGoalTests`는 `NodeGoal.DeltaV`·`Apsides`의 계산식만 보고 `NodeEditor`·다시 계산과 관계없다. 다시 계산 호출을 잘못된 자리에 두어도(예: 기준 궤도를 읽은 뒤) 빌드와 단위 시험은 통과하므로, 확인은 단계 3의 `R01-A1`뿐이다. 호출이 읽기 뒤에 있으면 `R01-A1`이 낡은 상태에서 `bad_request`("the game's orbit after the node is not circular within 1 m …")를 받아 미달이 된다.

**(마) 검증에 기대는 것.**
- `create_node`의 응답에는 "노드 시각 고도"가 없다. 새 노드를 앞 노드 뒤 궤도의 원지점(`at` apoapsis)에 만들므로 노드 시각 고도를 `B`(앞 노드의 노드 뒤 원지점)로 읽는다(검증 방법). 새 노드의 `ut`가 앞 노드 `after.next_apoapsis_ut`와 1초 넘게 다르면 이 읽기가 성립하지 않으므로 그 실행은 판정하지 않고 보고한다.
- 낡은 상태가 되는 크기는 시도마다 다를 수 있다. 관찰은 SAS가 꺼진 채 천천히 돌던 `Kerbal X` 한 기체뿐이다(`D01_04`). 400초를 기다려도 10 m를 넘지 못하면 문턱을 낮추거나 다른 방법으로 대신하지 않고 `R01-A1`을 미확인으로 두고 멈춰 보고한다.
- 장면을 불러온 직후 도구가 실패하면 다시 시도하거나 우회하지 않고 모드의 준비 상태 결함으로 보고한다.
- 게임 확인은 MCP 응답으로만 한다. 화면 캡처와 사용자의 키 조작은 쓰지 않는다. 다른 사람의 비행이 돌고 있을 수 있어, 장면을 바꾸기 전에 `get_status`를 본다.

## 검증 방법

종류는 실행(MCP, 인게임)이고, 대상은 MCP `kspbridge`의 `get_status`·`debug_save`·`debug_launch`·`debug_set_orbit`·`submit_wait`·`get_plan`·`get_flight`·`get_flight_events`·`create_node`·`get_nodes`·`delete_node`다. 직접 호출로 대신하지 않는다.

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R01-A1` | 실행(MCP, 인게임) | 위 도구들. 기체는 stock `Kerbal X`, 천체 Kerbin | 단계 2의 게시 확인을 마친 새 세대. 비행 장면에 시험이 대신할 다른 비행이 있으면 아래 0번대로 저장 | **준비.** 0. `get_status`: 계획이 실행 중이면 멈춰 보고한다. 비행 장면에 다른 기체가 있으면 `debug_save`(이름 `t58-before`)로 저장하고, 저장이 거절되면 멈춰 묻는다. 1. `debug_launch`(craft `Kerbal X`, facility `VAB`) 뒤 `get_status`를 `scene` FLIGHT·`ready` true가 될 때까지 읽는다(그 사이 다른 도구를 부르지 않는다). 2. `debug_set_orbit`(`apoapsis_m` 80000, `periapsis_m` 80000, `inclination_deg` 0). 3. `submit_wait`(`seconds` 5) 후 `get_plan`으로 끝남을 보고 `get_flight`의 `time_warp.on_rails`가 false인지 본다(true면 물리 상태가 아니므로 다시 `submit_wait`(5)로 기다려 false가 될 때까지 본다. 계속 true면 멈춰 보고). **시도**(N = 60, 안 되면 120, 240, 400 순). 4. `get_nodes`가 빈 목록이다(아니면 `delete_node`(`all` true)). 5. `create_node`(`in_s` 600, `goal` {`apoapsis_m` 2863334}): 노드가 만들어지고 응답 `after.apoapsis_m`이 2863334와 1 m 안이다. 6. `submit_wait`(`seconds` N)를 내고 끝날 때까지 `get_plan`으로 보되, `get_flight`로 10~20초마다 `time_warp.on_rails`가 false인지와 `get_flight_events`에 이상 이벤트가 없는지 본다(판정에는 쓰지 않는다). 7. `get_nodes`: 번호 0 노드의 `after.apoapsis_m`을 **A**로 적는다. 8. `create_node`(`at` "apoapsis", `goal` {`circular` true}): 응답(노드 항목 또는 `bad_request` 문장)을 적는다. 9. `get_nodes`: UT 순 번호 0 노드(앞 노드. 만든 노드가 있어도 UT가 더 이르다)의 `after.apoapsis_m`을 **B**, `after.next_apoapsis_ut`를 **U**로 적는다. 8번이 성공했으면 번호 1 노드(새 노드)의 `ut`·`after.apoapsis_m`(Ap)·`after.periapsis_m`(Pe)도 적는다. 10. **낡은 상태 판정**: 아래 기대 결과 1을 적용한다. 낡은 상태가 아니면 `delete_node`(`all` true) 뒤 다음 N으로 4번부터 되풀이한다(비행은 그대로 둔다. 새 첫 노드가 `in_s` 600이므로 N은 400 이하로 제한한다). 11. 끝나면 `delete_node`(`all` true) | 1. **낡은 상태**: `|B − A| > 10` m인 실행만 `R01-A1`을 판정한다. `|B − A| ≤ 10` m인 실행은 8번이 성공했든 거절됐든 낡은 상태가 아니므로 판정하지 않고(이 실행의 성공은 통과가 아니다) 다음 N으로 간다. N = 400까지 모두 낡은 상태가 아니면 `R01-A1`은 미확인이다. 2. **통과**(낡은 상태인 실행에서): 8번에서 노드가 만들어지고(`bad_request` 아님), 새 노드의 Ap와 Pe가 모두 B와 1 m 안(`|Ap − B| ≤ 1`, `|Pe − B| ≤ 1`)이며, 새 노드의 `ut`와 U가 1초 안이다. B는 이 요청이 다시 계산한 앞 노드 뒤 원지점이고 새 노드가 그 원지점에 있으므로 새 노드의 노드 시각 고도(다시 계산한 기준 궤도의 값)로 읽는다. 3. **미달**(낡은 상태인 실행에서): 8번이 `bad_request`이거나, 노드는 만들어졌으나 `|Ap − B|` 또는 `|Pe − B|`가 1 m를 넘는다(후자는 값을 그대로 보고서에 적고 원인을 사용자에게 알린다). `|ut − U|`가 1초를 넘으면 판정하지 않고 보고한다 |

- `get_nodes`는 다시 계산하지 않으므로(`D01_02`) `A`는 앞 노드를 만든 때(또는 마지막으로 다시 계산된 때)의 값이고, `B`는 8번 요청이 다시 계산한 값이다. 그래서 `|B − A|`가 기준 궤도가 낡았던 크기다(`D01_04`, R01 "용어"). 8번이 성공하든 거절되든 9번에서 앞 노드는 UT 순 번호 0이다.
- 이 시험은 이 저장소 기존 시험(옛 spec R9, 스펙 단계 시험)과 같은 물리 상태(시간 가속 없이)에서 한다. 판정은 `create_node`·`get_nodes` 응답 값으로만 하고, 중간에 읽는 `get_flight`·`get_flight_events`는 이상을 일찍 알아채기 위한 것이다.
- 성공한 실행에서도 낡은 상태가 아니었으면 판정하지 않는다는 것이 이 표의 핵심이다. 기체 궤도가 거의 바뀌지 않으면 고치기 전 코드도 1 m 판정을 통과하므로, 그런 실행의 성공은 고쳤다는 증거가 아니다(`D01_04`).
- 고치기 전 코드의 거절 재현은 하지 않는다(`D01_04`: 스펙 단계 시험에서 이미 확인했고 수용 기준이 아니다).

## 원칙 점검

- 적용 규칙: Bizadm MCP rule `workflow/spec-driven.md`와 하위 문서(`spec-driven-documents.md`의 태스크·외부 동작 출처·일관성 점검, `spec-driven-templates.md`의 태스크 양식), `workflow/repository-content.md`(개인 경로·개인 정보 없음), `shell/powershell-windows.md`(빌드·게시 명령은 PowerShell), `git/github-issue.md`(원격이 GitHub인 저장소의 이슈 처리. 이 태스크는 커밋·이슈 갱신 단계가 아니라 6절 커밋 때 따른다), 저장소 `ReadMe.md`의 빌드·게시 절차(저장소에 `CLAUDE.md`·`AGENTS.md`는 없다)
- 충돌: 없음. 도구 설명·`get_nodes`·판정 기준을 바꾸지 않아 `D01_01`~`D01_03`과 어긋나지 않는다. 옛 spec R9의 "노드 목록이 바뀌지 않는다"를 `after`까지 같다는 뜻으로 읽으면 부딪치는 점은 위험 (가)에 적었고, 따르지 않는 규칙이 아니다(옛 문서는 고치지 않는다).
