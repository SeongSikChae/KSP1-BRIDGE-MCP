---
출처: R03-R4, R03-R5, R03-R7, C03-I1, D03_03
상태: 끝남
태스크 검토: 중단(8회차, 2026-12-30, 자동 claude-opus-5-6: 고친 것이 고칠 문서 목록 두 줄뿐이라 다음 회차를 하지 않음)
구현 후 검토: 끝남(4회차, 2026-12-30)
---

# T03_02 `switch_vessel` 단계

이 태스크가 하는 일: 계획 단계 `switch_vessel`을 새로 둔다. `part_id`의 부품이 속한 로드된 플레이어 기체를 장면을 다시 열지 않고 활성 기체로 만든다. 착지한 앞 기체는 바꾸기 직전에 레일에 올린다.

이 태스크가 없으면: 분리 직후나 포획 직후에 계획 안에서 활성 기체를 바꿀 방법이 없고, 착지한 부스터를 두고 멀리 있는 상단으로 바꾸면 부스터의 이음이 끊긴다(`D03_03` 전제 5).

의존: `T03_01`(전환이 계획을 끝내지 않고 스로틀이 넘어가지 않음).

## 읽을 것

- 요구사항: `R03-R4`, `R03-R5`, `R03-R7`. `R03` 스펙 "용어"(비행이 끝남), "범위 밖"(착수한 기체, 두 계획의 동시 전환, 저장 검사)
- 수용 기준: `R03-A9`~`R03-A11`, `R03-A13`, `R03-A27`(설명의 내용)
- 결정: `D03_03`. 계약: `C03-I1`, `C03` "호환 규칙"
- 기존 코드
  - `src/KspBridge.Mod.Modules.Control/`: `ControlModule.cs`(`Register`), 비슷한 모양의 `SasService.cs`·`ISasVessel.cs`·`GameSasVessel.cs`(게임 접점을 인터페이스 뒤에 둠), `ControlArgs.cs`
  - `src/KspBridge.Mod.Core/Coordination/`: `GamePlanWorld.cs`(`FindByPart`: 죽은 부품 제외), `PlanTarget.cs`(`part_id` 값 검사), `Coordinator.cs`(`Advance`: `Begin`과 `Judge`가 같은 물리 프레임에 불림, `Begin`의 예외는 단계 실패)
  - `src/KspBridge.Mod.Modules.Debug/DebugModule.cs`(`IsOwned`, `SwitchVessel`), `VesselSwitchCheck.cs`(모듈 사이 참조는 두지 않는다. 판정 모양의 참고)
  - `tests/KspBridge.Mod.Modules.Control.Tests/`(csproj가 `FakePlanWorld.cs`를 이미 연결함)
- 게임 코드(KSP 1.12.5 디컴파일을 읽음)

| 사실 | 위치 |
| --- | --- |
| `FlightGlobals.ForceSetActiveVessel`은 저장 가능 검사와 소유 검사를 건너뛰고, 이미 활성이면 아무것도 하지 않는다. 로드되지 않은 기체면 저장하고 비행 장면을 다시 연다 | `FlightGlobals.setActiveVessel` |
| `Vessel.GoOnRails()`는 그 기체의 조종 상태를 0으로 만든다(스로틀 포함) | `Vessel.GoOnRails` |

## 고칠 파일

파일과 내부 구성은 예다.

| 파일 | 바꾸는 것 |
| --- | --- |
| `src/KspBridge.Mod.Modules.Control/SwitchVesselStep.cs`(새) | 단계 형식, 입력 검사, 판정, 설명 |
| `src/KspBridge.Mod.Modules.Control/`: `ISwitchVesselWorld.cs`(새), `GameSwitchVesselWorld.cs`(새) | 게임 접점 |
| `src/KspBridge.Mod.Modules.Control/ControlModule.cs` | 단계 등록 |
| `tests/KspBridge.Mod.Modules.Control.Tests/SwitchVesselStepTests.cs`(새) | 새 시험 |
| `docs/feature/flight-plan/R03_멀어진_기체의_비행_유지와_활성_전환/` | 검증 뒤 `R03_…md`의 번호 대장, 새 `V03_02_switch_vessel_단계.html` |

바꾸지 않는 것과 이 태스크 직후의 중간 상태

- 게임에는 배포하지 않는다(`T03_08`). 이 태스크 직후에는 멀어진 기체의 범위가 늘지 않아 전환 뒤 먼 기체의 계획이 `out_of_range`로 끝난다(`T03_03`).
- `debug_switch_vessel`은 그대로다.

## 할 일

### 단계 1: 입력과 판정(`R03-R4`, `R03-R5`, `C03-I1`)

1. 형식 이름은 `switch_vessel`, 입력은 `C03-I1`의 `part_id`다. 값이 없거나 범위 밖이면 계획을 낼 때 `bad_request`다.
2. `IActiveVesselStep`을 구현하지 않고 조종 가능 여부를 요구하지 않는다. 더하는 `step_progress`는 없다.
3. 단계가 시작될 때: 로드된 기체에 그 부품이 없으면(죽은 부품 포함) 실패, 그 기체가 플레이어의 것이 아니면 실패. 오류 문구에는 부품 번호와 둘 가운데 어느 까닭인지 담는다. 실패하면 활성 기체·장면·다른 계획을 바꾸지 않는다.
4. 그 기체가 이미 활성이면 아무것도 바꾸지 않고 완료한다.
5. 그 밖에는 `ForceSetActiveVessel`로 바꾸고 같은 물리 프레임에 완료한다. 같은 프레임에 끝내지 않으면 착지한 기체의 계획이 다음 프레임의 `out_of_range` 판정에 걸려 `R03-A13`에 어긋난다.

확인: 판정 표의 `R03-A9`~`R03-A11` 시험.

### 단계 2: 착지한 앞 기체(`R03-R7`)

1. 바꾸기 직전에 지금 활성 기체가 착지해 있으면(`Vessel.Landed`) `GoOnRails()`를 부른 뒤 바꾼다. 대상이 이미 활성이거나 단계가 실패하는 때에는 부르지 않는다.

확인: 판정 표의 `R03-A13` 시험.

### 단계 3: 설명과 등록(`R03-R15`)

1. `ControlModule.Register`에 `AddStepType`을 더한다.
2. `Describe()`에 담는 것: 입력과 실패하는 때, 착지한 기체를 두고 바꾸면 그 기체가 곧 언로드되므로 그 기체의 계획에서는 마지막 단계로 둔다는 것, 아직 날고 있는 기체를 두고 바꾸면 그 기체의 둘레에 지형이 없을 수 있다는 것.

확인: 설명 시험이 통과한다.

### 단계 4: 검증과 문서 맞춤

1. `dotnet build KspBridge.slnx`, `dotnet test KspBridge.slnx`.
2. 검증 결과를 `V03_02`에 남기고 번호 대장 `T03_02`의 상태를 바꾼다. 수용 기준의 "최신 검증", 요구사항과 계약 상태는 게임 확인(`T03_08`)에서 바꾼다.

## 위험

- 플레이어의 것이 아닌 로드된 기체는 게임에서 만들 방법을 찾지 않았다. 그 분기는 단위 시험만 거친다.
- 전환 안에서 게임이 다른 계획을 끝내는 일이 생기면(결합 등) `Coordinator`는 `Begin` 뒤에 끝난 계획을 건너뛴다. 이 단계는 그 경우를 따로 다루지 않는다.

## 검증 방법

전제(모든 줄): 없음(단위 시험, 게임 접점은 호출을 순서대로 기록하는 가짜). 명령은 `dotnet test tests/KspBridge.Mod.Modules.Control.Tests --filter "FullyQualifiedName~SwitchVesselStepTests.<메서드>"`다.

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R03-A9` | 단위 테스트 | `KspBridge.Mod.Modules.Control.Tests` · `SwitchVesselStepTests#MakesThePartsVesselActive_AndCompletesOnTheSameFrame` | 계획의 기체가 활성인 경우와 아닌 경우 × 대상이 계획의 기체인 경우와 다른 기체인 경우(대상이 이미 활성인 조합은 `A10`) | 계획을 내고 `FixedUpdate` 1번 | 강제 전환이 대상 기체로 1번, 계획 `completed`, 장면 로드 요청 없음(가짜에 언로드 기체 전환이 없음) |
| `R03-A10` | 단위 테스트 | 같음 · `SwitchVesselStepTests#AlreadyActive_CompletesWithoutChange` | 대상이 활성 | 같음 | `completed`, 게임 접점의 바꾸는 호출(전환, 레일) 0번 |
| `R03-A11` | 단위 테스트 | 같음 · `SwitchVesselStepTests#MissingOrNotOwned_FailsOnlyThatPlan` | 없는 부품, 언로드 기체의 부품(로드된 목록에 없음), 플레이어 것이 아닌 기체의 부품 각각. 다른 기체의 실행 중 계획 하나 | 같음 | 그 계획만 `step_failed`, `end_detail`에 부품 번호와 "로드된 기체에 없음" 또는 "플레이어의 것이 아님"이 갈려 있음, 바꾸는 호출 0번, 다른 계획 `running` |
| `R03-A11` | 단위 테스트 | 같음 · `SwitchVesselStepTests#BadPartId_IsRefusedAtSubmit` | 없음 | `part_id` 없음, -1, 4294967296, 1.5, 문자열 | 모두 `bad_request` |
| `R03-A13` | 단위 테스트 | 같음 · `SwitchVesselStepTests#LandedPreviousVessel_GoesOnRailsBeforeTheSwitch` | 활성 기체가 착지, 대상이 먼 기체. 전환 뒤 앞 기체가 물리 범위를 벗어나도록 둔 `FakePlanWorld`, 마지막 단계 | 계획을 내고 `FixedUpdate` | 가짜의 호출 순서가 레일 → 전환, 계획 `completed`(`out_of_range` 아님) |
| `R03-A27` | 단위 테스트 | 같음 · `SwitchVesselStepTests#Description_TellsInputsFailuresAndWhatStaysBehind` | 없음 | 같은 필터 | 설명에 `part_id`, 실패 두 가지, "마지막 단계", 지형이 없을 수 있다는 문장이 있음 |

## 원칙 점검

- 적용 규칙: `workflow/spec-driven.md`와 하위 문서, `workflow/code-naming.md`, `workflow/ownership-design.md`(게임 호출은 게임 접점 한곳에 모음), `workflow/repository-content.md`, `git/commit-message.md`(`feat: [flight-plan/T03_02] #88 …`, 커밋은 사용자 승인 뒤)
- 충돌: 없음
