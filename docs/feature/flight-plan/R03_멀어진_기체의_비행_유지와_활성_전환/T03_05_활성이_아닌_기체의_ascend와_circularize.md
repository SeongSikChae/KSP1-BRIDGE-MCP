---
출처: R03-R12, D03_05
상태: 끝남
태스크 검토: 중단(8회차, 2026-12-30, 자동 claude-opus-5-6: 고친 것이 고칠 문서 목록 두 줄뿐이라 다음 회차를 하지 않음)
구현 후 검토: 끝남(4회차, 2026-12-30)
---

# T03_05 활성이 아닌 기체의 `ascend`와 `circularize`

이 태스크가 하는 일: `ascend`와 `circularize`를 활성 전용 단계에서 빼서 계획의 기체가 활성이 아니어도 그 기체에서 돌게 하고, 비활성 기체의 원궤도 연소도 활성 기체에서처럼 Ap보다 연소 시간의 절반쯤 앞서 시작하게 한다.

이 태스크가 없으면: 상단이 부스터 귀환 동안 궤도에 오르지 못한다. 활성 전용 표시만 끄면 Δv 계산이 없는 비활성 기체에서 켜진 엔진이 없을 때 Ap에서 연소를 시작한다(`R03` 전제 2).

의존: 없음(`T03_01`·`T03_03`과 따로 만들 수 있다). `T03_06`이 두 단계에 "추력을 원함"을 더한다.

## 읽을 것

- 요구사항: `R03-R12`. `R03` 스펙 "용어"(활성 전용 단계), "전제" 1·2·4
- 수용 기준: `R03-A20`, `R03-A21`, `R03-A30`
- 결정: `D03_05`
- `docs/features/flight-ascent.md`(`ascend`·`circularize`의 동작과 완료 조건, R8·R9)
- 기존 코드
  - `src/KspBridge.Mod.Modules.Ascent/`: `AscendStep.cs`, `CircularizeStep.cs`, `CircularizeLogic.cs`, `AscentReader.cs`, `AscentReading.cs`, `BurnEstimate.cs`, `BurnControl.cs`, `StageRule.cs`, `AutoStager.cs`
  - `src/KspBridge.Mod.Modules.Control/`: `ThrottleControl.cs`(전역 입력은 활성 기체일 때만 씀), `StageActivator.cs`(비활성 기체의 스테이지)
  - `tests/KspBridge.Mod.Modules.Ascent.Tests/`: `AscentActiveVesselTests.cs`, `StepDescriptionTests.cs`, `CircularizeLogicTests.cs`, `Readings.cs`
- 게임 코드(KSP 1.12.5 디컴파일을 읽음)

| 사실 | 위치 |
| --- | --- |
| 게임은 활성 기체의 Δv만 계산한다. 앞서 활성이던 기체에는 옛 값이 `IsReady`로 남는다 | `VesselDeltaV.CheckDirtyAndRun` |
| `ModuleEngines.MaxThrustOutputVac(true)`는 점화하지 않은 엔진에도 추력 제한을 반영한 진공 추력을 낸다. 진공 비추력은 `atmosphereCurve`의 0 값이다 | `ModuleEngines.MaxThrustOutputVac` |

## 고칠 파일

파일과 내부 구성은 예다.

| 파일 | 바꾸는 것 |
| --- | --- |
| `src/KspBridge.Mod.Modules.Ascent/AscendStep.cs`, `CircularizeStep.cs` | 활성 전용 표시와 설명 문장 |
| `src/KspBridge.Mod.Modules.Ascent/AscentReader.cs`, `AscentReading.cs` | 활성이 아닌 기체의 Δv 단 값을 쓰지 않음, 엔진별 추력·비추력 |
| `src/KspBridge.Mod.Modules.Ascent/CircularizeLogic.cs`, `BurnEstimate.cs` | 켜진 엔진이 없을 때의 연소 시간 |
| `tests/KspBridge.Mod.Modules.Ascent.Tests/`: `AscentActiveVesselTests.cs`, `StepDescriptionTests.cs`, `CircularizeLogicTests.cs`, `BurnEstimateTests.cs`, `Readings.cs` | 바뀐 기대와 새 시험 |
| `docs/feature/flight-plan/R03_멀어진_기체의_비행_유지와_활성_전환/` | 검증 뒤 `R03_…md`의 번호 대장, 새 `V03_05_활성이_아닌_기체의_ascend와_circularize.html` |

바꾸지 않는 것과 이 태스크 직후의 중간 상태

- 게임에는 배포하지 않는다(`T03_08`).
- 활성 기체에서의 동작과 완료 조건은 그대로다.
- `execute_node`·`approach`·`dock`·`warp`·계측은 활성 전용 그대로다.
- 조회 목록과 `ReadMe.md`는 `T03_07`에서 고친다.

## 할 일

### 단계 1: 활성 전용에서 뺀다(`R03-R12`)

1. `AscendRun`·`CircularizeRun`에서 `IActiveVesselStep`을 없앤다.
2. 두 `Describe()`에서 `ActiveVesselStepText.Requirement`를 빼고, 계획의 기체가 활성이 아니어도 그 기체에서 돈다고 적는다. "there is no active vessel"처럼 활성 기체를 가리키는 실패 문장은 계획의 기체를 가리키게 고친다. 앞에 `warp`를 두라는 권고("ascend -> warp -> circularize")는 `warp`가 활성 전용이라 계획의 기체가 활성인 때의 것으로 좁힌다.
3. 읽기와 쓰기가 계획의 기체에만 가는지 확인한다: 두 단계는 `ControlStep.RequireControllable`이 준 기체를 읽고, `ThrottleControl.Write`·`StageActivator`·자세 유지가 기체별이다. 활성 기체를 읽거나 쓰는 곳이 더 있으면 계획의 기체로 바꾼다.

확인: 판정 표의 `R03-A20` 시험과 빌드.

### 단계 2: 비활성 기체의 연소 시간(`R03-R12`, `R03` 수용 기준 `A30`)

1. 계획의 기체가 활성이 아니면 게임의 Δv 단 값(`AscentReading.Stages`)을 비운다. 앞서 활성이던 기체의 옛 값을 쓰지 않는다.
2. 켜진 엔진이 없으면 다음 단 엔진으로 로켓 방정식의 연소 시간을 셈한다(`D03_05`). 다음 단 엔진은 `StageRule`이 쓸 수 있다고 보는 것 가운데 가장 먼저 켜지는 단(단 번호가 가장 큰 것)의 것이다. 다음 작동이 분리기뿐이고 엔진은 그 뒤 작동에서 켜지는 기체도 있다. 값은 그 엔진들의 진공 추력과 비추력, 그 단을 켠 뒤에 남는 질량이다.

확인: 판정 표의 `R03-A30` 시험.

### 단계 3: 검증과 문서 맞춤

1. `dotnet build KspBridge.slnx`, `dotnet test KspBridge.slnx`.
2. 검증 결과를 `V03_05`에 남기고 번호 대장 `T03_05`의 상태를 바꾼다. 수용 기준의 "최신 검증"과 요구사항 상태는 게임 확인(`T03_08`)에서 바꾼다.

## 위험

- 연소가 단 경계를 넘으면 한 단의 값으로 어림한 시간이 틀어진다. 게임 확인의 `R03-A30` 판정 폭을 벗어나면 단마다 이어 더한다.
- 비활성 기체의 `currentStage`와 자동 스테이징은 flight-plan/`R02`의 `stage` 단계와 같은 길(`StageActivator`)을 쓴다. 게임 확인에서 두 단 상단으로 본다.
- 비활성 기체의 자동 스테이징이 기체를 나눌 때 뿌리 부품이 버리는 단에 있으면 게임이 활성 기체를 바꿀 수 있다. 막지 않는다(`R03` "범위 밖", `D03_03`).

## 검증 방법

전제(모든 줄): 없음(단위 시험). 명령은 `dotnet test tests/KspBridge.Mod.Modules.Ascent.Tests --filter "FullyQualifiedName~<클래스.메서드>"`다.

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R03-A20` | 단위 테스트 | `KspBridge.Mod.Modules.Ascent.Tests` · `AscentActiveVesselTests#AscentSteps_OnAnotherVessel_AreNotRefused` | 다른 기체의 계획(`ascend`, `circularize`) | 계획을 내고 `FixedUpdate` | 만든 단계가 `IActiveVesselStep`이 아니고, 끝난 까닭에 `not the active vessel`이 없음(게임 기체가 없어 읽기에서 멈춤) |
| `R03-A20` | 단위 테스트 | 같음 · `StepDescriptionTests#AscentSteps_RunOnThePlansVessel` | 없음 | 두 설명을 읽음 | 활성 기체를 요구하는 문장이 없고, 비활성에서도 계획의 기체에서 돈다는 문장이 있음. `warp` 권고는 계획의 기체가 활성인 때의 것으로 적힘 |
| `R03-A30` | 단위 테스트 | 같음 · `CircularizeLogicTests#NoRunningEngine_StartsHalfTheBurnBeforeApoapsis` | Δv 단 없음, 켜진 엔진 없음, 다음 작동에는 엔진이 없고 그 뒤 작동에서 추력·비추력이 정해진 엔진이 켜짐. 그보다 뒤 단에 다른 엔진. 질량이 일정하다고 본 시간과 1초 넘게 다른 값 | `Tick`을 시작 시각 앞과 뒤의 `UT`로 | `StartUt`이 `UT + TimeToAp − t/2`(t는 로켓 방정식 값, 오차 0.1초)이고 그 전에는 연소하지 않음. 켜진 엔진이 있는 읽기에서는 지금 시험(`CircularizeLogicTests`)이 그대로 통과 |
| `R03-A30` | 단위 테스트 | 같음 · `CircularizeLogicTests#StaleStages_OfAnInactiveVessel_AreNotUsed` | 옛 Δv 단 값이 있는 비활성 기체의 읽기(판정에 쓰는 단 값 고르기 함수) | 활성·비활성으로 각각 고름 | 비활성이면 단 값이 비고 활성이면 그대로 |

## 원칙 점검

- 적용 규칙: `workflow/spec-driven.md`와 하위 문서, `workflow/code-naming.md`, `workflow/ownership-design.md`(판정은 게임 없이 도는 `CircularizeLogic`·`BurnEstimate`에 두고 게임 읽기는 `AscentReader`), `workflow/repository-content.md`, `git/commit-message.md`(`feat: [flight-plan/T03_05] #88 …`, 커밋은 사용자 승인 뒤)
- 충돌: 없음
