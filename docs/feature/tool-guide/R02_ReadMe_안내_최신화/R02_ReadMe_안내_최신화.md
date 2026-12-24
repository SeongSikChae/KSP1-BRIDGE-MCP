# R02 ReadMe 안내 최신화

## 목적

`ReadMe.md`만 읽는 사람이 지금 있는 기능을 알고, 노드 목표와 계획 종료 사유를 잘못 알지 않게 한다. 기능이 더해지는 동안 `ReadMe.md`가 함께 고쳐지지 않아, 지금 동작과 다른 문장이 있고 도구 13개와 계획 단계 `approach`·`dock`이 빠져 있다. 틀린 문장을 고치고 빠진 도구·단계·통신 상태를 더한다. 이슈 #132.

## 용어

- 도구 표: `ReadMe.md` "도구" 절에서 열이 도구·모듈·설명인 표.
- 기본 제어 안내: `ReadMe.md` "도구" 절에서 기본 제어를 무엇으로 하는지 말하는 문장과 그 아래 단계 표.
- 기동 노드 안내: `ReadMe.md` "도구" 절에서 `create_node`로 노드를 만들고 `execute_node`로 실행하는 것을 설명하는 단락과 그 아래 예·목록.
- 종료 사유 표: `ReadMe.md` "도구" 절에서 열이 종료 사유·언제·`abort_on`인 표.
- 단계 안내: `ReadMe.md` "도구" 절에서 계획 단계가 하는 일을 설명하는 표와 글.
- 더할 도구: `wait_flight_events`, `set_sas`, `set_rcs`, `set_time_warp`, `get_parts`, `invoke_part_event`, `transfer_resource`, `list_targets`, `set_target`, `clear_target`, `get_target`, `editor_get_actions`, `editor_set_action_groups`의 13개(`D02_02`).

## 요구사항

| ID | 요구사항 | 상태 | 일감 |
| --- | --- | --- | --- |
| `R02-R1` | `ReadMe.md`는 도구 표의 `check_ship` 줄에서 구조 경고의 종류를 수로 적지 않고 `list_check_fields`에서 보게 한다(`D02_01`). | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R2` | `ReadMe.md`는 기본 제어 안내에서 계획 없이 쓰는 제어 도구로 `set_sas`·`set_rcs`·`set_time_warp`를 알린다. | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R3` | `ReadMe.md`는 도구 표의 `create_node` 줄에 노드 목표로 Ap·Pe·원궤도와 함께, 목표와 만나는 것과 목표와의 최근접 거리를 맞추는 것을 적는다. | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R4` | `ReadMe.md`는 기동 노드 안내에서 `goal`의 `intercept`와 `closest`가 무엇을 맞추는지 적는다. | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R5` | `ReadMe.md`는 기동 노드 안내에서 1 m 안으로 맞춘다는 말을 `apoapsis_m`·`periapsis_m`·`circular`에만 적용한다. | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R6` | `ReadMe.md`는 기동 노드 안내에서 `intercept`에 준 시각이 노드 시각이 아니라 노드를 찾기 시작하는 시각이라고 적는다(`D02_04`). | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R7` | `ReadMe.md`의 종료 사유 표는 종료 사유 `docked`의 줄을 담는다. | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R8` | `ReadMe.md`는 종료 사유 표에 없는 종료 사유를 `list_plan_fields`에서 보게 한다(`D02_01`). | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R9` | `ReadMe.md`의 도구 표는 더할 도구를 그 모듈과 하는 일의 짧은 설명과 함께 담는다(`D02_02`). | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R10` | `ReadMe.md`는 단계 안내에서 단계 `approach`가 하는 일을 적는다(`D02_03`). | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R11` | `ReadMe.md`는 단계 안내에서 단계 `dock`이 하는 일을 적는다(`D02_03`). | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R12` | `ReadMe.md`는 도구 표의 `get_flight` 줄에서 `include`로 더하는 것에 통신 상태(`comm`)를 담는다. | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R13` | `ReadMe.md`는 단계 안내에서 단계 `approach`와 `dock`을 쓰려면 먼저 `set_target`으로 목표를 정해야 한다고 적는다(`D02_03`). | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |
| `R02-R14` | `ReadMe.md`는 단계 안내에서 도킹 포트는 200 m 안에서만 목표로 정할 수 있으므로, 그보다 멀면 먼저 그 포트가 있는 기체를 목표로 `approach`를 한다고 적는다(`D02_03`). | 반영. 승인(ChaeSeongSik 2026-12-25) | #132 |

## 수용 기준

| ID | 대상 | 기준 | 최신 검증 |
| --- | --- | --- | --- |
| `R02-A1` | `R02-R1` | 도구 표의 `check_ship` 줄에 구조 경고를 알려 준다는 말과 그 종류를 `list_check_fields`에서 본다는 말이 있고, 경고 종류의 수가 없다. | `V02_01` |
| `R02-A2` | `R02-R2` | 기본 제어 안내가 `set_sas`는 SAS, `set_rcs`는 RCS, `set_time_warp`는 시간 가속을 계획 없이 조종하는 도구라고 알리고, 기본 제어에 별도 도구가 없다는 말도, 이 도구들을 계획이 실행되는 동안 쓸 수 있다는 말도 없다. | `V02_01` |
| `R02-A3` | `R02-R2` | 기본 제어 안내에, 단계 표의 단계를 계획 단계로 쓴다는 안내가 남아 있다. | `V02_01` |
| `R02-A4` | `R02-R3` | 도구 표의 `create_node` 줄에 노드 목표로 Ap, Pe, 원궤도, 목표와 만나기, 목표와의 최근접 거리 맞추기가 모두 있다. | `V02_01` |
| `R02-A5` | `R02-R4` | 기동 노드 안내가 `goal`에 줄 수 있는 것으로 `intercept`와 `closest`를 이름 그대로 들고, 둘 다 `set_target`으로 정한 기체나 도킹 포트를 보고 계산한다고 말한다. | `V02_01` |
| `R02-A6` | `R02-R4` | 기동 노드 안내가 `intercept`는 진행 성분만으로 노드 뒤 다음 최근접을 10 km 이내로, `closest`는 노드 뒤 다음 최근접을 준 거리로 맞춘다고 말한다. | `V02_01` |
| `R02-A7` | `R02-R5` | 기동 노드 안내에서 1 m 안으로 맞춘다는 말의 대상이 `apoapsis_m`·`periapsis_m`·`circular`이고, `intercept`나 `closest`도 1 m 안으로 맞춘다고 읽히는 문장이 없다. | `V02_01` |
| `R02-A8` | `R02-R6` | 기동 노드 안내가 `intercept`에 준 시각을 노드를 찾기 시작하는 시각이라고 말하고, 그 시각이 마지막 노드보다 뒤여야 한다고 읽히는 문장도, 일러도 된다고 읽히는 문장도 없다. | `V02_01` |
| `R02-A9` | `R02-R7` | 종료 사유 표에 `docked` 줄이 하나 있고, 그 줄이 계획이 실행되는 동안 활성 기체의 도킹 포트가 다른 기체와 결합하면 난다고 말하며, 단계 `dock`일 때만 난다고 말하지 않는다. | `V02_01` |
| `R02-A10` | `R02-R7` | 종료 사유 표의 `docked` 줄이 `abort_on` 칸에서 늘 켜져 있다고 말하고, `abort_on` 키를 들지 않는다. | `V02_01` |
| `R02-A11` | `R02-R8` | `ReadMe.md`가 종료 사유 표에 없는 종료 사유가 더 있다는 것과 그것을 `list_plan_fields`에서 본다는 것을 종료 사유 표에 이어서 말한다. | `V02_01` |
| `R02-A12` | `R02-R9` | 더할 도구의 이름이 모두 도구 표의 도구 칸에 도구 이름 그대로 있고, 그 줄의 모듈 칸이 그 도구를 등록한 서버 모듈이다. | `V02_01` |
| `R02-A13` | `R02-R9` | 더할 도구마다 그 도구가 하는 일이 그 줄의 설명 칸에 있고, 그 내용이 그 도구의 MCP 도구 설명과 어긋나지 않는다. | `V02_01` |
| `R02-A14` | `R02-R10` | 단계 안내가 `approach`를 주 엔진으로 목표 기체나 목표 도킹 포트 가까이 다가가 멈추는 단계라고 말하고, `approach`를 말하는 문장이 `list_step_types`의 `approach` 설명과 어긋나지 않는다. | `V02_01` |
| `R02-A15` | `R02-R11` | 단계 안내가 `dock`을 RCS로 활성 기체의 도킹 포트를 목표 도킹 포트에 맞대어 결합하는 단계라고 말하고, `dock`을 말하는 문장이 `list_step_types`의 `dock` 설명과 어긋나지 않는다. | `V02_01` |
| `R02-A16` | `R02-R12` | 도구 표의 `get_flight` 줄이 `include`로 더하는 것으로 통신 상태를 이름 `comm`과 함께 든다. | `V02_01` |
| `R02-A17` | `R02-R13` | 단계 안내가 `approach`와 `dock` 둘 다 먼저 `set_target`으로 목표를 정해야 한다고 말하고, 계획이 실행되는 동안 목표를 정하거나 바꿀 수 있다고 읽히는 문장이 없다. | `V02_01` |
| `R02-A18` | `R02-R14` | 단계 안내가 도킹 포트를 목표로 정할 수 있는 거리를 200 m 안이라고 말하고, 그보다 멀면 먼저 그 포트가 있는 기체를 목표로 `approach`를 한다고 말한다. | `V02_01` |

## 형식 명제

- 없음

## 지금 동작

- `ReadMe.md`에는 다른 요구가 정한 내용도 있다: `R01-R13`, debug-tools/`R01-R18`, scene-transition/`R01-R11`(도구 표), flight-ascent/`R03-R4`~`R03-R6`(`ascend` 안내), flight-condition/`R01-R25`(종료 사유 표), flight-condition/`R01-R27`(단계 표의 `throttle` 줄).

## 파일

- `ReadMe.md`

## 전제

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| `set_sas`·`set_rcs`·`set_time_warp`는 계획 없이 각각 SAS, RCS 그룹과 RCS 병진, 시간 가속을 바꾸고, 계획이 실행되는 동안에는 거절된다 | `src/KspBridge.Server.Modules.Control/ControlTools.cs` 17~31·47~64행, `src/KspBridge.Server.Modules.Warp/WarpTools.cs` 17~34행의 도구 설명 | 읽음 |
| `create_node`의 `goal`은 `apoapsis_m`·`periapsis_m`·`circular`·`intercept`·`closest` 가운데 하나이고, 1 m 안으로 맞추는 것은 앞의 셋이다 | `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs` 39~43행 | 읽음 |
| `intercept`와 `closest`는 `set_target`으로 정한 기체나 도킹 포트를 보고 계산한다. `intercept`는 진행 성분만 가진 노드로 다음 최근접을 10 km 이내로, `closest`는 준 시각의 노드로 다음 최근접을 `distance_m`으로 맞춘다 | flight-rendezvous/`R02-R1`, flight-rendezvous/`R02-R3`; `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs` 43~48행 | 읽음 |
| `intercept`에 준 시각은 노드를 찾기 시작하는 시각이다. 마지막 노드보다 일러도 노드가 만들어질 수 있지만, 그러면 새 노드가 마지막 노드 바로 뒤에 놓일 수 있고, 마지막 노드의 연소가 새 노드의 시각을 지나서 끝나 새 노드를 실행하지 못할 수 있다 | `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs` 33~38행; flight-rendezvous/`R02-R14`; flight-rendezvous/`V02_03`의 `R02-A14` 판정과 판정 밖 관찰 | 읽음 |
| 계획이 실행되는 동안 활성 기체의 도킹 포트가 다른 기체와 결합하면 어느 단계에서든 계획이 `docked`로 끝나고, 이것을 켜고 끄는 `abort_on` 키는 없다 | flight-rendezvous/`R03-R18`, flight-rendezvous/`R03-A19`; `src/KspBridge.Mod.Modules.Docking/DockedWatch.cs` 9~13·32행(`Options`가 빔) | 읽음 |
| 더할 도구를 등록한 서버 모듈은 `wait_flight_events`가 core, `set_sas`·`set_rcs`가 control, `set_time_warp`가 warp, `get_parts`·`invoke_part_event`·`transfer_resource`가 parts, `list_targets`·`set_target`·`clear_target`·`get_target`이 target, `editor_get_actions`·`editor_set_action_groups`가 editor다 | `src` 아래 `.cs`에서 `McpServerTool(Name = "`와 `assembly: KspBridgeModule(`을 검색한 결과 | 실행 |
| `get_flight`의 `include`는 `stages`·`resources`·`body`·`comm`을 받고, `comm`은 활성 기체의 통신(CommNet) 상태를 더한다 | `src/KspBridge.Server.Modules.Flight/FlightTools.cs` 22행, `src/KspBridge.Server.Modules.Flight/FlightFieldItems.cs` 161~162행 | 읽음 |

결정 문서의 전제: `D02_01`, `D02_02`, `D02_03`, `D02_04`

## 의존

- `C01-I1`: `list_check_fields`·`list_plan_fields`의 응답(`R02-R1`, `R02-R8`)
- flight-rendezvous/`C02-I1`: `goal`의 `intercept`·`closest`(`R02-R4`~`R02-R6`)
- flight-rendezvous/`C03-I1`, flight-rendezvous/`C03-I2`: 단계 `approach`·`dock`(`R02-R10`, `R02-R11`, `R02-R13`)
- flight-rendezvous/`C01-I2`: `set_target`(`R02-R13`, `R02-R14`)
- flight-rendezvous/`C03-I5`: 종료 사유 `docked`(`R02-R7`)

## 범위 밖

- 이 스펙의 요구가 고치는 문장 밖의 문장 다듬기와 `ReadMe.md` 구성 바꾸기
- `intercept`에 이른 시각을 줄 때의 위험을 `ReadMe.md`에 적는 것(`D02_04`)
- 더할 도구의 인자와 거절 조건(`R02-R14`가 적는 거리는 예외)
- 단계 `approach`·`dock`의 매개변수 목록과 랑데부·도킹 계획의 JSON 예(`D02_03`)
- 떨어진 궤도에서 도킹까지의 전체 흐름(`D02_03`)
- `R02-R13`·`R02-R14`가 적는 것 밖의 단계 `approach`·`dock`의 시작 조건과 실패 조건(`D02_03`)
- 앞으로 더해지는 도구를 도구 표에 넣는 것(`D02_02`)
- 경고 종류와 종료 사유를 `ReadMe.md`에 모두 적는 것(`D02_01`)
- 작은 빠짐: `get_flight`의 `condition`, 단계가 끝난 뒤의 스로틀, `warp`의 실패 조건 등
- `ReadMe.md`의 테스트·폴더 설명, 귀환 계획 예, 영어판
- `ReadMe.md`를 코드와 자동으로 대조하는 시험
- 코드와 도구 설명 변경
- 옛 문서(`docs/features`, `docs/specs`) 수정

## 기존 문서

- 없음

## 번호 대장

| 번호 | 제목 | 출처 | 상태 |
| --- | --- | --- | --- |
| `D02_01` | 늘어나는 목록을 ReadMe에 적는 법 | `R02-R1`, `R02-R8` | 유효 |
| `D02_02` | 도구 표에 더할 도구의 범위 | `R02-R9` | 유효 |
| `D02_03` | 접근과 도킹 단계를 ReadMe에 적는 깊이 | `R02-R10`, `R02-R11`, `R02-R13`, `R02-R14` | 유효 |
| `D02_04` | intercept에 준 시각을 ReadMe에 적는 범위 | `R02-R6` | 유효 |
| `T02_01` | 틀린 문장 고치고 빠진 안내 더하기 | `R02-R1`~`R02-R14`, `D02_01`~`D02_04` | 끝남 |

## 검토

| 요구사항 | 스펙 검토 |
| --- | --- |
| `R02-R1`~`R02-R14` | 중단(1회차, 2026-12-25, 사용자 요청) |
