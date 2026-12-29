---
출처: R02-R34, R02-R35, R02-R37, C02-I4, tool-guide/C01-I1, flight-rendezvous/C03-I4, D02_04
상태: 끝남
태스크 검토: 중단(2회차, 2026-12-29, 사용자 요청)
구현 후 검토: 끝남(2회차, 2026-12-30)
---

# T02_06 `get_flight`의 `part_id`와 조회 목록·도구 설명

이 태스크가 하는 일: `get_flight`에 부품 번호 `part_id`를 주면 그 부품이 속한 기체(떨어져 나간 부스터 등)의 비행 상태를 읽게 한다. 그리고 Planner(MCP를 부르는 LLM)가 읽는 글(도구 설명, 단계 설명, 조회 목록)과 `ReadMe.md`를 "계획은 기체마다 하나씩 여럿이다"에 맞춘다.

이 태스크가 없으면: 활성이 아닌 기체의 고도·속도를 볼 수 없다. Planner는 `part_id`·`start`·`plan_id`를 쓰는 법을 모르고, "계획은 하나이고 활성 기체의 것"이라는 옛 설명을 읽어 부스터 계획을 잘못 짠다.

의존: `T02_01`, `T02_02`, `T02_04`가 끝난 뒤에 한다. 아래 글은 그 태스크들이 만든 동작을 적는다(대기 계획·`plans`·`plan_id`, 활성 전용 단계 거절, `out_of_range`, 활성 기체가 바뀌면 모든 계획이 끝남, 기체별 `docked`, 다른 기체의 계획이 실행 중이면 `warp`가 레일 가속을 쓰지 않음과 레일 가속 중의 거절). 실제 동작이 아래 글과 다르면 글을 임의로 고치지 말고 알린다.

## 읽을 것

- 요구사항: `R02-R34`, `R02-R35`, `R02-R37`. 글의 내용이 되는 동작은 `R02-R1`~`R02-R5`, `R02-R8`~`R02-R12`, `R02-R14`~`R02-R19`, `R02-R23`~`R02-R26`, `R02-R29`~`R02-R33`, `R02-R39`, `R02-R40`과 `R02` 스펙 "용어"
- 수용 기준: `R02-A65`(형식에 맞지 않는 `part_id`), `R02-A68`
- 결정: `D02_04`
- 계약: `C02` "호환 규칙", `C02-E1`, `C02-I1`~`C02-I4`, flight-rendezvous/`C03-I4`의 "바뀔 것", tool-guide/`C01-I1`의 "바뀔 것"
- 도구 설명의 기준: tool-guide/`R01-R1`~`R01-R3`과 `R01` "용어"(설명에는 사용법만, 응답 필드의 뜻과 종료 사유는 조회 도구에)
- 기존 코드
  - `src/KspBridge.Mod.Modules.Flight/`: `FlightModule.cs`, `FlightSnapshot.cs`, `FlightReport.cs`
  - `src/KspBridge.Server.Modules.Core/`: `CoreTools.cs`, `PlanFieldItems.cs`, `EventTypeItems.cs`
  - `src/KspBridge.Server.Modules.Flight/`: `FlightTools.cs`, `FlightFieldItems.cs`
  - `src/KspBridge.Server.Modules.Wait/WaitTools.cs`, `src/KspBridge.Server.Modules.Debug/DebugTools.cs`, `src/KspBridge.Server/Modules/HostTools.cs`
  - 단계 형식의 `Describe()`: `AscendStep.cs`, `CircularizeStep.cs`, `ExecuteNodeStep.cs`, `ApproachStep.cs`, `DockStep.cs`, `MeasureSteps.cs`, `WarpStep.cs`, `ThrottleStep.cs`, `StageStep.cs`, `ActionGroupStep.cs`, `AttitudeSteps.cs`, `WaitUntilStep.cs`
  - 시험: `tests/KspBridge.Server.Tests/`의 `FreeControlToolsTests.cs`(가짜 다리 `CapturingBridge`로 도구 메서드를 부르는 모양), `WaitFlightEventsTests.cs`(`ListEventTypes()`를 직접 부름), `tests/KspBridge.Mod.Modules.Ascent.Tests/AscendStepDescriptionTests.cs`, `tests/KspBridge.Mod.Modules.Flight.Tests/FlightReportTests.cs`
- 게임 코드(KSP 1.12.5 `Assembly-CSharp.dll`을 디컴파일해 읽음)
  - `FlightGlobals.FindLoadedPart(uint, out Part)`는 로드된 부품 사전에서 `persistentId`로 찾고, 0이거나 없으면 거짓이다.
  - `VesselDeltaV.CheckDirtyAndRun`은 비행 장면에서 그 기체가 활성이 아니면 바로 돌아간다. 준비 표시(`IsReady`)는 끄지 않으므로, 전에 활성이던 기체에는 옛 값이 "준비됨"으로 남고 새로 떨어진 기체는 준비되지 않은 채다.

## 고칠 파일

파일 안의 구성과 새 형식·메서드 이름은 예다. "바꿀 설명 문장"의 영어 글은 시험이 그대로 보므로 글자까지 그대로 쓴다.

| 파일 | 바꾸는 것 |
| --- | --- |
| `src/KspBridge.Mod.Modules.Flight/FlightModule.cs` | `part_id`를 읽어 그 부품의 기체를 고른다(단계 1) |
| `src/KspBridge.Mod.Modules.Flight/`의 새 파일(예: `FlightArgs.cs`, `DeltaVReadiness.cs`) | 게임 없이 시험하는 순수 판정 둘 |
| `src/KspBridge.Mod.Modules.Flight/FlightSnapshot.cs` | `AddDeltaV`가 활성 기체인지 먼저 본다 |
| 같은 폴더의 `FlightSnapshot.cs`, `FlightModule.cs`, `FlightData.cs`, `CommSnapshot.cs`, `CommFacts.cs`의 XML 주석 | "active vessel's state"라고 한 주석을 "a vessel's"로 |
| `src/KspBridge.Server.Modules.Flight/FlightTools.cs` | `get_flight`의 `part_id` 입력, 설명, 클래스 주석 |
| `src/KspBridge.Server.Modules.Flight/FlightFieldItems.cs` | 조회 목록의 뜻 |
| `src/KspBridge.Server.Modules.Core/CoreTools.cs`, `PlanFieldItems.cs`, `EventTypeItems.cs` | 도구 설명과 조회 목록의 뜻 |
| `src/KspBridge.Server.Modules.Wait/WaitTools.cs` | 틀리게 되는 설명 문장 |
| 위 "읽을 것"의 단계 파일 12개 | `Describe()` 문장. `AttitudeSteps.cs`는 `attitude`만(`attitude_off`는 그대로) |
| `ReadMe.md` | 계획·조종 서술(단계 6) |
| `tests/KspBridge.Mod.Modules.Flight.Tests/` | `FlightArgsTests.cs`, `DeltaVReadinessTests.cs`(새) |
| `tests/KspBridge.Server.Tests/` | `FlightToolsTests.cs`, `ToolDescriptionTests.cs`, `ListTextTests.cs`(새), `KspBridge.Server.Tests.csproj`에 `Server.Modules.Flight`·`Wait` 프로젝트 참조 |
| Mod 시험 프로젝트 `Ascent`, `Maneuver`, `Docking`, `Measure`, `Warp`, `Control`, `Condition` | 단계 설명 시험(`StepDescriptionTests.cs` 등) |
| `docs/feature/flight-plan/R02_기체별_계획_실행/`의 `R02_기체별_계획_실행.md`, `C02_계약.md`, `D02_04_조회와_중단과_이벤트.md`, 새 `V02_06_get_flight의_part_id와_조회_목록·도구_설명.html` | 검증 뒤(단계 7) |
| `docs/feature/flight-rendezvous/R03_근접_접근과_도킹/C03_계약.md` | `C03-I4`의 "바뀔 것"을 본문에 합친다(단계 7) |
| `docs/feature/tool-guide/R01_도구_설명_기준과_목록_조회/C01_계약.md` | `C01-I1`의 "바뀔 것"을 본문에 합친다(단계 7) |

코드를 읽고 시험 틀을 돌려 확인한 지금 상태:

- `FlightModule.Get`은 `include`를 읽고 `ActiveVesselGate.Require`로 활성 기체를 얻어 `FlightSnapshot.Take`를 부른다. `FlightSnapshot.Take`를 부르는 곳은 여기 하나다(`Condition`·`Monitor`·`Warp` 모듈은 `TakeBasic`만 쓰고 Δv를 읽지 않는다). 스로틀은 `v.ctrlState.mainThrottle`, 스테이지·통신·온도도 `v`에서 읽으므로 기체만 바꿔 넘기면 그 기체의 값이 된다.
- `AddDeltaV`는 `VesselDeltaV`가 없거나 `IsReady`가 거짓일 때만 `DeltaVNotReadyReason`을 적는다. `FlightReport.Build`는 `DeltaVReady`가 거짓이면 Δv·연소 시간·스테이지 TWR과 `stages`를 `null`로 낸다.
- 위 단계 설명은 게임 없이 생성해 `Describe()`를 읽을 수 있다(해당 시험 프로젝트마다 `InternalsVisibleTo`가 있다). `Server.Tests`에 `Flight`·`Wait`·`Debug` 참조를 더해도 빌드되고 기존 시험 139개가 통과했으며, `[Description]`은 리플렉션으로 읽힌다.

## 바꿀 설명 문장

### 찾은 방법과 건수 (2026-12-29, `bin`·`obj` 제외)

| 검색 | 대상 | 걸린 줄 |
| --- | --- | --- |
| `active vessel`(대소문자 무시) | `src`의 모든 `.cs`(주석 포함) | 203 |
| `active vessel`, `///` 줄 제외 | `src/KspBridge.Server`, `src/KspBridge.Server.Modules.*` | 55 |
| `active vessel`, `///` 줄 제외 | `src/KspBridge.Mod.Modules.*/*Step*.cs`, `Wait/WaitModule.cs` | 18 |
| 문자열 안의 `plan`·`plans`·`cool…`(아래 [검색 P]) | 위 서버 폴더에서 `PlanFieldItems.cs`·`EventTypeItems.cs` 제외 | 53 |
| 조회 목록의 항목 전부를 하나씩 읽음 | `PlanFieldItems` 32, `EventTypeItems` 89, `FlightFieldItems` 82 | 203항목 |

[검색 P](저장소 루트, Git Bash):

```sh
grep -rnE '"[^"]*\b([Pp]lans?\b|cool)' src/KspBridge.Server src/KspBridge.Server.Modules.* --include=*.cs --exclude-dir=bin --exclude-dir=obj --exclude=PlanFieldItems.cs --exclude=EventTypeItems.cs
```

앞 태스크가 끝나면 줄 수는 달라질 수 있다. 고칠 때 같은 검색을 다시 해, 아래 표에 없는 새 줄이 나오면 같은 기준으로 판단하고 알린다.

아래 표에서 "지금"의 `…`는 바뀌지 않는 앞뒤 글이다. 바꿀 글에 적지 않은 문장은 그대로 둔다.

### 표 1. 도구 설명(입력 설명 포함)

| # | 자리 | 지금 | 바꿀 글 |
| --- | --- | --- | --- |
| T1 | `CoreTools.GetStatus` 설명 | `the current plan (null when no plan belongs to this flight; with its abort_on)` | `plan (the plan running on the active vessel, or, when there is none, the most recently ended plan of this flight; null when there is neither; with its abort_on. Running and waiting plans of all vessels are in get_plan's plans)` |
| T2 | `CoreTools.SubmitPlan` 설명의 계획 모양 | `plan = {…,"abort_on":<optional>}.` | `plan = {"steps":[{"type":"<step type>","params":{...},"timeout_s":<optional>}],"abort_on":<optional>,"part_id":<optional>,"start":<optional {"separated_from":<part id>}>}.` |
| T3 | 같은 설명, T2 바로 뒤에 더함 | 없음 | `part_id (a part id from get_parts, an integer 0..4294967295) makes it the plan of the vessel that part belongs to, also after vessels split or join. Without part_id it is the plan of the vessel active now, and when that vessel splits it goes with the side the game keeps as the old vessel. start (only with part_id) makes the plan wait until that part and the separated_from part are in different vessels and the part_id vessel is controllable; without start it starts at once.` |
| T4 | 같은 설명의 `replace` 문장 | `If a plan is running, set replace=true to end it and start this one.` | `A vessel runs one plan at a time; plans of different vessels run together. A plan that starts at once is refused (bad_request) when its vessel already runs a plan, unless replace=true, which ends that plan. A plan that would start at once is also refused, even with replace=true, while another vessel's warp step is on rails warp. A plan that has to wait is accepted, and replace does not end any plan for it. bad_request also when part_id or start.separated_from is not a part of a loaded vessel, both are the same part, start is given without part_id or with a name other than separated_from, or a value is outside these rules.` |
| T5 | `SubmitPlan`의 `replace` 입력 설명 | `End a running plan and start this one` | `End the running plan of this plan's vessel and start this one; used only when the plan starts at once` |
| T6 | `CoreTools.GetPlan` 설명 | `The running plan (current) and the last ended plan (last).` | `current: the plan running on the active vessel, null when it runs none (even while other vessels run plans). last: the most recently ended plan. plans: every running or waiting plan of all vessels, lowest plan number first, current's plan included; an empty list when there is none.` |
| T7 | `CoreTools.AbortPlan` 설명 | `End the running plan now (end_reason=planner_abort). The controller releases the vessel.` | `End plans now (end_reason=planner_abort): with plan_id only that running or waiting plan, without it every running and waiting plan. The controller releases the vessels of the ended plans. The answer is the summary of one ended plan (the one that was running on the active vessel, else the lowest plan number) and plans, every plan this call ended. bad_request when plan_id is not an integer of 1 or more, when no running or waiting plan has that number, or, without plan_id, when there is no running or waiting plan. list_plan_fields explains the response fields.` |
| T8 | `AbortPlan`의 `plan_id` 입력 설명(`T02_01`이 한 줄로 더함) | `T02_01`의 한 줄 | `Number of the running or waiting plan to end (an integer of 1 or more); omit to end every running and waiting plan` |
| T9 | `FlightTools.GetFlight` 설명 | `Flight state of the active vessel (flight scene only; read-only).` | `Flight state of a vessel (flight scene only; read-only): the active vessel, or with part_id the vessel that part belongs to, with the same fields.` |
| T10 | 같은 설명, `Outside a ready flight scene: not_ready.` 앞에 더함 | 없음 | `bad_request when part_id is not an integer 0..4294967295 or no loaded vessel has that part.` |
| T11 | `GetFlight`의 새 `part_id` 입력 설명 | 없음 | `Read the vessel this part belongs to (a part id from get_parts, an integer 0..4294967295) instead of the active vessel; omit for the active vessel` |
| T12 | `WaitTools.SubmitWait`의 `replace` 입력 설명 | `End a running plan and start this one` | `End only the plan running on the active vessel and start this one; plans on other vessels and waiting plans stay` |

`submit_wait` 설명, `get_flight`의 `include` 설명, `get_flight_events`·`list_step_types`·`list_plan_fields`·`list_flight_fields` 설명은 바꾸지 않는다. T1~T11에 응답 필드의 뜻 목록이나 종료 사유 목록을 더 넣지 않는다.

`plan`·`cool` 검색에 걸렸지만 그대로 두는 도구 설명(`R02-A68` 판정에 씀):

| 파일 | 걸린 말 | 그대로 두는 까닭 |
| --- | --- | --- |
| `ControlTools.cs`(`set_sas`, `set_rcs`) | `without a plan`, `while a plan runs` | 어느 기체의 것이든 실행 중이면 지금처럼 거절한다(`R02-R29`) |
| `WarpTools.cs`(`set_time_warp`) | `without a plan`, `While a plan runs` | 같음 |
| `ManeuverTools.cs`(`create_node`, `get_nodes`, `delete_node`) | `with a plan`, `while a plan runs` | 같음 |
| `TargetTools.cs`(`set_target`, `clear_target`, `get_target`) | `while a plan runs`, `When no plan is running`, `flight plan`(게임의 것) | 같음 |
| `DebugTools.cs`(`debug_set_orbit`) | `while a plan is running (abort_plan first …)` | 거절 조건 그대로이고, 번호 없는 `abort_plan`은 모두 끝낸다 |
| `PartsTools.cs`(`invoke_part_event`, `transfer_resource`) | `Works while a plan runs` | 그대로 된다 |
| `MeasureTools.cs`(`measure_start`), `MeasureFieldItems.cs` | `a running plan`(바꾸지 않음), `plan step` | 도구 계측은 그대로다 |
| `WaitTools.cs`(`submit_wait`) | `one-step plan`, `plan_id` | 그대로 맞다 |
| `WaitFlightEventsTools.cs` | `plan_id`, `an event of any plan` | 그대로 맞다 |
| `FlightFieldItems.cs`(`condition`) | `whether or not a plan runs` | 그대로 맞다(같은 항목의 다른 문장은 표 4) |
| `CoreTools.cs`의 T1~T7 밖 줄 | 입력 예, `reason` 설명, `list_plan_fields` 설명, 코드 | 그대로 맞다 |
| `DebugTools.cs`(`debug_switch_vessel`, `debug_fly_vessel`, `debug_load`) | `a running plan ends` | 실행 중인 계획은 그 사유로 끝난다. 대기 중인 계획을 말하지 않았을 뿐 틀리지 않다(`R02-A68`) |
| `HostTools.cs`(`reload`) | `a running plan ends` | 같음 |

`active vessel`로만 말하는 그 밖의 도구 설명(SAS·RCS·노드·부품·목표·계측·debug 도구)은 계획 밖에서 활성 기체를 다루는 동작을 적은 것이고, 이 스펙은 그 동작을 바꾸지 않는다(`R02` 스펙 "범위 밖").

### 표 2. 단계 설명(`list_step_types`)

두 문장을 먼저 정한다.

- [활성] `The plan's vessel must be the active vessel: when it is not, the step fails (step_failed), both at its start and while it runs.`
- [레일] `While another vessel's plan is running, the step goes on as where no rails warp is possible (a rails warp already in effect goes down to rate 1, physics_rate still applies) and goes back to rails warp when no other plan runs.`

| # | 단계 | 지금 | 바꿀 글 |
| --- | --- | --- | --- |
| S1 | `ascend`, `circularize`, `execute_node`, `approach`, `dock`, `measure_start`, `measure_stop`, `warp` | 없음 | 첫 문장 바로 뒤에 [활성]을 더한다. 여덟 곳이 글자까지 같다(한 곳의 상수로 두어도 된다). 이 설명들의 `there is no active vessel`, `the active vessel` 문장은 활성 전용이라 그대로 맞다 |
| S2 | `throttle` | `Set the throttle to params.value (0..1, required) as if the player had.` | `Set the throttle of the plan's vessel to params.value (0..1, required).` |
| S3 | `throttle` | `when there is no active vessel or the vessel is not controllable` | `when the plan's vessel no longer exists or is not controllable` |
| S4 | `stage` | `Activate the next stage (get_flight stage.next).` | `Activate the next stage of the plan's vessel (stage.next of get_flight for that vessel).` |
| S5 | `stage` | `when the game refuses staging (it cools down for about 0.6 s after each stage, so put a wait between two stage steps), … or when there is no active vessel.` | `when the game refuses staging (only on the active vessel, where it cools down for about 0.6 s after each stage, so put a wait between two stage steps there; a vessel that is not active has no cooldown), … or when the plan's vessel no longer exists.` |
| S6 | `action_group` | `or when there is no active vessel.` | `or when the plan's vessel no longer exists.` |
| S7 | `attitude` | `when there is no active vessel, or when the vessel is not controllable` | `when the plan's vessel no longer exists or is not controllable` |
| S8 | `wait_until` | `Wait until conditions on the active vessel hold.` | `Wait until conditions on the plan's vessel hold.` |
| S9 | `wait_until` | `(same values as get_flight)` | `(the values get_flight gives for that vessel)` |
| S10 | `wait_until` | `when there is no active vessel.` | `when the plan's vessel no longer exists.` |
| W1 | `warp`, [활성] 바로 뒤에 더함 | 없음 | [레일] |

`attitude_off`, `wait`는 바꾸지 않는다(활성 기체를 말하지 않는다).

### 표 3. `list_plan_fields`(`PlanFieldItems.cs`)

항목 이름 32개에 7개를 더해 39개가 된다(tool-guide/`C01-I1`). `plans`는 항목으로 더하지 않는다. `+`는 `PlanField` 상수 뒤에 붙는 글이다.

| # | 항목·상수 | 지금 | 바꿀 글 |
| --- | --- | --- | --- |
| P1 | 상수 `PlanField` | `Plan field (get_plan's current and last, and the submit_plan answer): ` | `Plan field (every plan summary: get_plan's current, last and plans, and the submit_plan, submit_wait and abort_plan answers): ` |
| P2 | 상수 `Progress` | `Progress value of the running plan (get_plan's current and the submit_plan answer): ` | `Progress value of a plan that has not ended (get_plan's current and plans, and the submit_plan and submit_wait answers): ` |
| P3 | 상수 `BeforeStep` | `null until the current step begins (right after submit and between steps).` | `null until the current step begins (right after submit, between steps and while the plan is waiting).` |
| P4 | `state` | `… State of a plan (get_plan's current and last, and the submit_plan answer): pending, running, completed or aborted. …` | `Appears in two places. State of a plan (every plan summary): waiting (the start condition is not met yet, so no step has started), pending, running, completed or aborted. State of each step in steps: pending, running, done, failed or aborted.` |
| P5 | `planner_abort` | `… or by submitting a new plan with replace=true while this one was running.` | `End reason: the planner ended the plan, with abort_plan or by submitting a new plan with replace=true that replaced it.` |
| P6 | `reload` | `… the mod logic that was running the plan was stopped …` | `End reason: the mod logic that held the plan, running or waiting, was stopped, as when the mod is reloaded.` |
| P7 | `vessel_change` | `End reason: the game's active vessel changed while the plan was running.` | `End reason: the game's active vessel changed, for whatever reason (including a switch the game makes by itself after a separation); every running and waiting plan ends with it. After a docking, a plan running on a joined vessel ends with docked instead.` |
| P8 | `docked` | `End reason: a docking port of the active vessel docked …` | `End reason: a docking port of the plan's vessel docked to another vessel while the plan was running, whether or not that changed the active vessel; when both vessels run a plan, both end with it. The event docked, recorded before the plan ended, tells which ports and vessels joined.` |
| P9 | `scene_change` | `… load another scene while the plan was running.` | `End reason: the game was asked to load another scene while the plan was running or waiting.` |
| P10 | `overheat` | `a part of the active vessel entered the overheat critical state` | `a part of the plan's vessel entered the overheat critical state`(나머지 그대로) |
| P12 | 새 `part_id` | 없음 | + `the part_id the plan was submitted with, null when none. As a member of the plan object: the id (get_parts id) of a part of the vessel the plan is for; the plan's vessel stays the one that part belongs to when vessels split or join. Without it the plan is for the vessel active at submit.` |
| P13 | 새 `start` | 없음 | + `the start condition the plan was submitted with ({separated_from}), null when none. As a member of the plan object, given only with part_id: the plan stays in state waiting until the part_id part and the separated_from part are in different vessels and the plan's vessel is controllable.` |
| P14 | 새 `separated_from` | 없음 | `Member of start: the id of the reference part; the plan starts after the part_id part and this part are in different vessels. It cannot be the part_id part.` |
| P15 | 새 `vessel` | 없음 | + `the name of the plan's vessel; in an ended plan, the name when it ended.` |
| P16 | 새 `vessel_id` | 없음 | + `the game's id of the plan's vessel (0..4294967295); in an ended plan, the id when it ended.` |
| P17 | 새 `start_failed` | 없음 | `End reason: a waiting plan ended without starting: the separated_from part was destroyed before the separation, the part_id part was destroyed, or its vessel already ran a plan when it was to start; end_detail says which, with the part id or that plan's number. It does not set the throttle to 0.` |
| P18 | 새 `out_of_range` | 없음 | `End reason: the plan's vessel left the physics range: it is so far from the active vessel that the game unloaded it or put it on rails (being on rails together with the active vessel during rails warp or a vessel switch does not count). end_detail gives the distance from the active vessel. It does not set the throttle to 0.` |

그대로 두는 항목: `steps`, `end_reason`, `end_detail`, `abort_on`, `completed`, `step_failed`, `timeout`, `timeout_s`, `new_flight`, `vessel_destroyed`, `part_loss`, `no_thrust`, `tumble`, `flip`(이 셋의 `the vessel`은 계획의 기체로 읽어 맞다), `elapsed_s`, `step_elapsed_s`, `step_timeout_remaining_s`, `step_progress`, `target_s`, `remaining_s`, `step_progress_error`, `hold`, `type`, `target`, `hold_error`(이 가운데 상수를 쓰는 항목은 P1~P3만 따라 바뀐다).

### 표 4. `list_flight_fields`(`FlightFieldItems.cs`)

| # | 항목 | 지금 | 바꿀 글 |
| --- | --- | --- | --- |
| F1 | `vessel` | `The name of the active vessel.` | `The name of the vessel the values are of: the active vessel, or with part_id the vessel that part belongs to.` |
| F2 | `condition` | `for watching the active vessel for trouble` | `for watching the vessel for trouble` |
| F3 | `max_temp_ratio` | `among the active vessel's parts` | `among the vessel's parts` |
| F4 | `comm` | `the active vessel's communication (CommNet) state` | `the vessel's communication (CommNet) state` |
| F5 | `delta_v_ready` | `Whether the game's delta-v calculator has values; while false, …` | `Whether delta-v values are given. False when the vessel is not the active vessel (the game computes delta-v only for the active vessel, so values left from when it was active are not given) and while the game's delta-v calculator has no values yet; then delta_v_not_ready_reason says why and the delta-v values are null.` |
| F6 | `delta_v_not_ready_reason` | `Why the game's delta-v calculator has no values yet; …` | `Why no delta-v values are given (the vessel is not the active vessel, or the game's delta-v calculator has no values yet); null while delta_v_ready is true.` |

항목 이름 82개는 그대로다. 그 밖의 항목은 `vessel`·`the vessel`이라고만 적어 그대로 맞다.

### 표 5. `list_event_types`(`EventTypeItems.cs`)

`TypeNames`가 `Event type: ` 접두사로 이벤트 종류를 가리므로 접두사는 그대로 둔다. 항목 이름 89개도 그대로다.

| # | 항목·상수 | 지금 | 바꿀 글 |
| --- | --- | --- | --- |
| E1 | `step_started`, `step_completed` | `a step of the running plan …` | `a step of a running plan …` |
| E2 | `throttle_cut` | `The throttle was set to 0 because …`, `… while its vessel was still the active one.`, `This event has no plan_id.` | `from control steps. The throttle of the plan's vessel was set to 0 because a plan that had set up the throttle (with a throttle step, approach, ascend, circularize or execute_node) ended by planner_abort, step_failed, timeout, reload, part_loss, no_thrust, overheat, tumble or flip, whether or not that vessel was the active one. It has the plan_id of that plan. Its field from is the throttle value just before the throttle was set to 0; that throttle is the same one the field throttle of get_flight shows for that vessel.` |
| E3 | `stage_activated` | `The event a stage step records has no plan_id; the event automatic staging records has plan_id.` | `It has the plan_id of that plan.` |
| E4 | `action_group_changed` | `This event has no plan_id.` | `It has the plan_id of that plan.` |
| E6 | `docked` | `a docking port of the active vessel docked to another vessel while a plan was running, whatever its step, so the plan ends with the end reason docked. It has the plan_id of that plan and comes before its plan_aborted.` | `a docking port of a running plan's vessel docked to another vessel, whatever its step, so that plan ends with the end reason docked. It has the plan_id of that plan and comes before its plan_aborted; when both joined vessels run a plan, each plan gets its own docked event.`(뒤의 `Fields: …`는 그대로) |
| E7 | `parts_lost` | `the vessel lost parts; recorded whenever that happens while a plan runs.` | `the plan's vessel lost parts; recorded whenever that happens while that plan runs.` |
| E8 | `overheat_warning` | `a part of the active vessel entered or left … recorded only while a plan runs and not while the active vessel is on rails.` | `a part of the plan's vessel entered or left … recorded only while that plan runs and not while its vessel is on rails.` |
| E9 | `overheat_critical` | 위와 같은 두 곳 | `a part of the plan's vessel …`, `recorded only while that plan runs and not while its vessel is on rails, whatever abort_on.overheat is.` |
| E10 | 상수 `NoExit` | `when the plan ends, the active vessel goes on rails or the part leaves the active vessel,` | `when the plan ends, its vessel goes on rails or the part leaves that vessel,` |
| E11 | 상수 `NoExitVessel` | `when the plan ends or the active vessel goes on rails,` | `when the plan ends or its vessel goes on rails,` |
| E12 | `tumble_warning`, `flip_warning` | `the active vessel entered or left …; recorded only while a plan runs …` | `the plan's vessel entered or left …; recorded only while that plan runs …` |
| E13 | `touchdown` | `the active vessel touched down`, `recorded only while a plan runs`, `The event has the plan_id of the running plan.`, `read on that frame from the active vessel` | `the plan's vessel touched down`, `recorded only while that plan runs`, `The event has the plan_id of that plan.`, `read on that frame from the plan's vessel` |
| E14 | `part_id` | `the part id of the one that was on the active vessel before the docking.` | `the part id of the one that was on the vessel of the event's plan before the docking.` |
| E15 | `other_part_id` | `the part id of the one that was on the other vessel before the docking.` | `the part id of the one that was on the other vessel, the one the plan's vessel docked to, before the docking.` |
| E16 | `other_vessel_id`, `other_vessel` | `the vessel id the other vessel had …`, `the name the other vessel had …` | `the vessel id the other vessel (the one the plan's vessel docked to) had before the docking.`, `the name the other vessel (the one the plan's vessel docked to) had before the docking.` |
| E17 | `situation`, `body`, `latitude_deg`, `longitude_deg` | `the same value as … of get_flight` | `the same value as … of get_flight for that vessel` |

그대로 두는 항목(까닭): `plan_aborted`·`hold_released`·`plan_end_error`·`plan_guard_error`·`warp_released`(계획 하나를 말해 맞다), `logic_started`(`plan_id` 없다고 적는 유일한 항목), `blocked`·`reason`(값을 늘어놓지 않아 맞다), `active_vessel_changed`(결합 앞뒤의 활성 기체를 말해 맞다), 나머지는 기체를 `the vessel`로만 말하거나 활성 전용 단계의 이벤트다.

## 할 일

### 단계 1: Mod의 `get_flight`(`R02-R34`, `R02-R35`, `C02-I4`)

1. 순수 파서(예: `FlightArgs.PartId(Dictionary<string, object>)` → `uint?`): 키가 없거나 `null`이면 `null`. 0 이상 4294967295 이하의 정수인 수(`double`)만 받는다. 그 밖(문자열, 불, 1.5, -1, 4294967296, `NaN`, 배열)은 `bad_request` "`'part_id' must be an integer from 0 to 4294967295`".
2. `FlightModule.Get`: `include` 파싱 → 파서 → `ActiveVesselGate.Require`(지금처럼 `part_id`가 있어도 비행 장면이 준비돼야 한다) → `part_id`가 있으면 `FlightGlobals.FindLoadedPart`가 참이고 `part.State != PartStates.DEAD`이고 `part.vessel != null`일 때 그 기체, 아니면 `bad_request`(메시지에 그 번호) → `FlightSnapshot.Take`, `comm`도 같은 기체.
3. 순수 판정(예: `DeltaVReadiness.Why(bool isActiveVessel, bool hasCalculator, bool isReady)` → 이유 또는 `null`): 활성이 아니면 다른 값과 상관없이 `the game computes delta-v only for the active vessel, and this vessel is not the active one`. 그 밖의 두 이유 문장은 지금 것 그대로다.
4. `AddDeltaV`는 `v == FlightGlobals.ActiveVessel`, 계산기 있음, `IsReady`를 3의 판정에 넘긴다. `part_id`를 주었는지로 가르지 않는다(활성 기체의 부품을 준 답은 Δv가 나와야 한다).

확인: `dotnet test tests/KspBridge.Mod.Modules.Flight.Tests`가 통과한다. 새 시험 `FlightArgsTests`(위 1의 값들), `DeltaVReadinessTests`(활성 아님 × 계산기 있음·준비됨 → 활성 아님 이유, 활성 × 준비됨 → `null`, 활성 × 계산기 없음·준비 안 됨 → 지금 이유).

### 단계 2: 서버 `get_flight`(`C02-I4`)

`FlightTools.GetFlight`에 `JsonElement? part_id = null`을 `include` 뒤에 더하고, 값이 있으면 `JsonNode.Parse(value.GetRawText())`로 원문 그대로 `args["part_id"]`에 넣는다(`DebugFlyVessel`의 `id`와 같은 모양). 설명은 T9~T11이다. `Server.Tests`에 `Flight`·`Wait` 참조를 더하고 `FlightToolsTests`를 쓴다(`CapturingBridge`: 생략하면 `part_id` 키 없음, `5`·`1.5`·`"abc"`는 원문 그대로).

확인: `dotnet test tests/KspBridge.Server.Tests --filter "FullyQualifiedName~FlightToolsTests"` 통과.

### 단계 3: 단계 설명(`R02-R37`)

표 2를 적용한다. 단계 형식을 생성해 `Describe()`를 읽는 시험을 시험 프로젝트마다 둔다(내용은 "검증 방법").

확인: 아래 "검증 방법"의 Mod 시험이 통과하고, `AscendStepDescriptionTests`와 `DockStepTests`의 기존 설명 시험도 통과한다.

### 단계 4: 도구 설명(`R02-R37`)

표 1을 적용한다.

확인: `ToolDescriptionTests` 통과.

### 단계 5: 조회 목록(`R02-R37`)

표 3~5를 적용한다.

확인: `ListTextTests`와 기존 `WaitFlightEventsTests` 통과.

### 단계 6: `ReadMe.md`

| 자리 | 바꾸는 것 |
| --- | --- |
| 구성 요소 표의 Controller | "활성 기체의 `OnFlyByWire`" → 계획의 기체마다 |
| "모듈 세대" 아래 reload 항목 | 실행 중이거나 대기 중인 계획이 모두 `reload`로 끝남 |
| 도구 표 `get_flight` | 활성 기체, `part_id`를 주면 그 부품이 속한 기체 |
| `get_plan` 진행 값 문단 | `current`는 활성 기체의 것, `plans`에 실행·대기 계획 전부, 대기 계획의 단계 값은 `null` |
| 위 문단 뒤 새 문단 | 계획 여럿: 기체마다 하나, `part_id`, 분리를 기다리는 `start`(JSON 예 하나), `replace`가 끝내는 것, `abort_plan`의 `plan_id`와 생략, `get_status`의 `plan` |
| 기본 단계 표와 그 아래 | 단계는 계획의 기체에서 된다. 활성 전용 단계 목록. `stage`의 재사용 대기는 활성 기체만, `wait_until` 값은 계획의 기체 것 |
| `warp` 문단 | 다른 기체의 계획이 실행 중이면 레일 가속을 쓰지 않음, `warp`는 활성 기체 전용, 레일 가속 중에는 다른 기체의 바로 시작하는 계획을 거절 |
| 랑데부 문단 | `approach`·`dock`이 활성 전용임 |
| 종료 사유 표 | "활성 기체" → 계획의 기체. `vessel_change`, `start_failed`, `out_of_range` 줄을 더함 |
| 유지 중인 자세 문단 | `current`와 `plans`의 `hold` |
| `get_flight` Δv 문단 | 활성이 아닌 기체는 `delta_v_ready`가 `false` |

`docs/features/`(옛 형식 문서)는 고치지 않는다. "파괴된 활성 기체에는 계획을 제출할 수 없다", 노드의 "계획이 실행 중이 아닐 때", 계측 문단의 "활성 기체"는 그대로 맞다.

확인: `ReadMe.md`에서 `활성 기체`를 찾아, 남은 줄마다 새 동작과 맞는지 본다.

### 단계 7: 검증과 문서 맞춤

1. `dotnet build KspBridge.slnx` 오류 0, `dotnet test KspBridge.slnx` 실패 0.
2. "검증 방법"을 수행한다.
3. 통과하면 검증 보고서 `V02_06`을 남기고 다음을 맞춘다.
   - `R02` 스펙: `R02-A68`의 "최신 검증"(`V02_06`), 번호 대장 `T02_06` 줄.
   - `R02-R37`은 "반영"으로 바꿀 수 있다.
   - `R02-R34`, `R02-R35`, `C02-I4`는 바꾸지 않는다(`R02-A64`~`R02-A66`의 게임 확인은 `T02_07`). `C02-I4` "코드"에 `FlightSnapshot.cs`를 더한다.
   - tool-guide/`C01-I1`: "바뀔 것" 두 줄을 본문(이름 목록 39개, 근거 flight-plan/`C02-E1`·`C02-I1`)에 합친다.
   - flight-rendezvous/`C03-I4`: "바뀔 것"(`part_id`·`other_*`의 뜻, 계획마다 하나씩)을 본문에 합친다. 동작은 `T02_04`가, 설명은 표 5가 맞췄다.
   - `D02_04` "코드"에 고친 파일을 적는다.

## 위험

- 검증의 단위 시험은 글의 내용만 본다. MCP 클라이언트에서 새 글과 `part_id` 입력이 보이는지는 이 태스크에서 판정하지 않고, `T02_07`의 배포 뒤 새 클라이언트의 `mcp__kspbridge__*` 호출로 본다(MCP rule `workflow/mcp-verification.md`). 조회만 하므로 비행이 필요 없다.
- 설명이 길어진다. 길이 상한 시험은 없다(tool-guide/`D01_02`). 표의 글 말고 더 늘리지 않는다.
- `ToolDescriptionTests`·`ListTextTests`는 문장이 있는지와 옛 말이 남았는지를 본다. 새 문장 옆에 뜻이 어긋나는 옛 문장이 다른 말로 남는 것은 잡지 못하므로, 검증 때 다섯 도구 설명과 `warp`·`stage` 설명은 전문을 한 번 읽는다.

## 검증 방법

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R02-A65` | 단위 테스트 | `tests/KspBridge.Mod.Modules.Flight.Tests`의 `FlightArgsTests#BadPartId_IsBadRequest`, `tests/KspBridge.Server.Tests`의 `FlightToolsTests#PartId_IsSentAsWritten` | `Server.Tests`에 `Flight` 참조 | 파서에 키 없음, `null`, `"7"`, `true`, 1.5, -1, 4294967296, `NaN`, 배열을 넣는다. `FlightTools.GetFlight`를 `part_id` 생략, `5`, `1.5`, `"abc"`로 부른다(`CapturingBridge`) | 키 없음과 `null`은 `null`이고 나머지는 모두 `bad_request`. 서버는 생략하면 `part_id` 키를 넣지 않고 준 값은 원문 그대로 넘긴다(형식에 맞지 않는 값의 거절이 Mod에서 남) |
| `R02-A68` | 단위 테스트 | `ListTextTests#PlanFields_AreThe39Names_AndStateHasWaiting` | 없음 | `new CoreTools(null!, null!).ListPlanFields()`의 `data`를 읽는다 | 이름 집합이 tool-guide/`C01-I1`의 32개에 `start_failed`, `out_of_range`, `part_id`, `start`, `separated_from`, `vessel`, `vessel_id`를 더한 39개와 같다. 모든 뜻이 비어 있지 않고 `state`의 뜻에 `waiting`이 있다 |
| `R02-A68` | 단위 테스트 | `ListTextTests#OnlyLogicStartedSaysItHasNoPlanId` | 없음 | `ListEventTypes()`의 항목에서 뜻이 `no plan_id` 또는 `without a plan_id`(대소문자 무시)를 담은 것을 모은다 | `logic_started` 하나 |
| `R02-A68` | 단위 테스트 | `ListTextTests#ListItems_HoldTheAgreedTexts` | `Server.Tests`에 `Flight` 참조 | 세 목록(`ListPlanFields`, `ListEventTypes`, `new FlightTools(null!).ListFlightFields()`)에서 표 3~5의 항목마다 뜻을 본다. 상수(P1~P3, E10, E11)는 그것을 쓰는 항목에서 본다 | 표의 "바꿀 글"이 그 항목의 뜻에 글자 그대로 있다(`…`가 든 줄은 `…`를 뺀 조각마다) |
| `R02-A68` | 단위 테스트 | `ListTextTests#NoListItemKeepsTheSingleActivePlanWording` | 없음 | 세 목록의 모든 항목에서 (a) 뜻에 `active vessel`(대소문자 무시)이 있는 (도구, 항목)을 모으고, (b) `the running plan`, `while a plan runs`, `while a plan was running`을 찾는다 | (a)가 정확히 `list_plan_fields`의 `vessel_change`·`docked`·`out_of_range`, `list_event_types`의 `active_vessel_changed`, `list_flight_fields`의 `vessel`·`delta_v_ready`·`delta_v_not_ready_reason` 일곱이다. (b)는 0건 |
| `R02-A68` | 단위 테스트 | `ToolDescriptionTests#ToolDescriptions_SayHowToUseThePlanInputs` | `Server.Tests`에 `Wait` 참조 | `SubmitPlan`, `GetPlan`, `AbortPlan`, `GetFlight`, `GetStatus`, `SubmitWait`의 메서드 `[Description]`과 `replace`·`plan_id`·`part_id` 매개변수 `[Description]`을 리플렉션으로 읽는다 | T1~T12의 "바꿀 글"이 그 자리에 글자 그대로 있고, 표 1 "지금" 열의 T1, T4, T5, T6, T7, T9, T12 문장은 없다 |
| `R02-A68` | 단위 테스트 | `ascend`·`circularize`(Ascent), `execute_node`(Maneuver), `approach`·`dock`(Docking), `measure_start`·`measure_stop`(Measure)의 `StepDescriptionTests#ActiveOnlyStep_SaysThePlanVesselMustBeActive` | 없음 | 단계 형식을 만들어 `Describe()`를 읽는다 | 일곱 설명마다 [활성] 문장이 있다 |
| `R02-A68` | 단위 테스트 | `tests/KspBridge.Mod.Modules.Warp.Tests`의 `StepDescriptionTests#Warp_SaysActiveOnlyAndTheRailsRule` | 없음 | `WarpStepType`의 `Describe()`를 읽는다 | [활성]과 [레일]의 글이 있다 |
| `R02-A68` | 단위 테스트 | `tests/KspBridge.Mod.Modules.Control.Tests`의 `StepDescriptionTests#ControlSteps_SpeakOfThePlanVessel`, `tests/KspBridge.Mod.Modules.Condition.Tests`의 `StepDescriptionTests#WaitUntil_SpeaksOfThePlanVessel` | 없음 | `throttle`, `stage`, `action_group`, `attitude`, `attitude_off`, `wait_until`의 `Describe()`를 읽는다 | S2~S10의 글이 있다. S5의 괄호 글을 지운 `stage`와 나머지 다섯 설명에 `active vessel`(대소문자 무시)이 없다. `wait` 단계(`WaitModule.cs`)는 `grep -n "active vessel"`이 0줄이다 |
| `R02-A68` | 실행 | 그 밖의 도구 설명 전부 | 고친 뒤 | 저장소 루트에서 위 "찾은 방법과 건수"의 [검색 P]를 돌리고, 걸린 줄마다 표 1과 그 아래 "그대로" 표에 견준다 | 모든 줄이 (a) 표 1의 바꿀 글, (b) "그대로" 표의 것, (c) 설명이 아닌 코드 가운데 하나다. 어느 것에도 안 드는 줄, 또는 "그대로" 표의 까닭이 그 문장에 맞지 않는 줄이 있으면 미달 |

`R02-A64`, `R02-A66`과 `R02-A65`의 나머지(로드된 기체에 없는 부품, `part_id`를 주지 않은 때)는 `T02_07`이 게임에서 판정한다. 이 태스크의 `DeltaVReadinessTests`는 그 전의 회귀 시험이다.

## 원칙 점검

- 적용 규칙: `workflow/spec-driven.md`와 하위 문서, `workflow/code-naming.md`, `workflow/ownership-design.md`(설명 글의 주인은 그 도구·단계다. [활성] 문장만 여러 단계가 같이 쓴다), `workflow/repository-content.md`, `workflow/mcp-verification.md`, `git/commit-message.md`(`feat: [flight-plan/T02_06] #87 …`)
- 충돌: 없음. tool-guide/`R01-R15`(세 이벤트에 `plan_id`가 없다고 적게 함)와 E2~E4는 `R02-R37`이 대신한다(`R02` 스펙 "의존")
