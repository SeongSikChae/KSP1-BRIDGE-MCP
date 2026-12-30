---
출처: R03-R13, C03-I2, D03_03
상태: 끝남
태스크 검토: 중단(8회차, 2026-12-30, 자동 claude-opus-5-6: 고친 것이 고칠 문서 목록 두 줄뿐이라 다음 회차를 하지 않음)
구현 후 검토: 끝남(4회차, 2026-12-30)
---

# T03_04 `physics_lost` 이벤트

이 태스크가 하는 일: 이 비행에서 계획을 가졌던 기체가 멀어서 레일에 오르거나, 언로드되거나, 게임에 지워지면 이벤트 `physics_lost`를 남긴다. 계획이 끝난 뒤에도 남긴다.

이 태스크가 없으면: 계획이 이미 끝난 상단이 사라져도 알 수 없다.

의존: `T03_03`(계획을 가진 기체의 기록).

## 읽을 것

- 요구사항: `R03-R13`. `R03` 스펙 "용어"(계획을 가진 기체), flight-plan/`R02` "용어"(물리 범위를 벗어남)
- 수용 기준: `R03-A22`, `R03-A23`
- 결정: `D03_03`(삭제의 까닭을 가리지 않음), `D03_02`(전제 2)
- 계약: `C03-I2`, `C03` "호환 규칙"
- 기존 코드
  - `src/KspBridge.Mod.Core/`: `Coordination/PhysicsRange.cs`, `Coordination/GamePlanWorld.cs`(`OutOfRangeDistanceM`이 판정에 넘기는 값), `Coordination/EventLog.cs`(`plan_id` 없이 남기는 형식), `LogicEntry.cs`, `T03_03`이 만든 기록
- 게임 코드(KSP 1.12.5 디컴파일을 읽음)

| 사실 | 위치 |
| --- | --- |
| 게임이 기체를 없앨 때 `Vessel.Die()`가 불리고 `GameEvents.onVesselWillDestroy`가 난다. 뿌리 부품이 죽으면 `Part.Die`가 `vessel.Die()`를 부른다 | `Vessel.Die`, `Part.Die` |
| 레일 위 기체의 대기 삭제와, 언로드된 기체의 지형 아래 삭제는 `Die()`를 직접 부른다. 로드된 기체가 지형 아래로 내려가면 뿌리 부품을 터뜨린다 | `Vessel.CheckKill` |

## 고칠 파일

파일과 내부 구성은 예다.

| 파일 | 바꾸는 것 |
| --- | --- |
| `src/KspBridge.Mod.Core/Coordination/PhysicsLost.cs`(새) | 상태 변화 판정과 이벤트 값 |
| `src/KspBridge.Mod.Core/Coordination/GamePhysicsLost.cs`(새) | 게임 값 읽기와 `onVesselWillDestroy` 구독 |
| `src/KspBridge.Mod.Core/LogicEntry.cs` | 물리 프레임 갱신과 구독 |
| `tests/KspBridge.Mod.Core.Tests/PhysicsLostTests.cs`(새) | 새 시험 |
| `docs/feature/flight-plan/R03_멀어진_기체의_비행_유지와_활성_전환/` | 검증 뒤 `R03_…md`의 번호 대장, 새 `V03_04_physics_lost_이벤트.html` |

바꾸지 않는 것과 이 태스크 직후의 중간 상태

- 게임에는 배포하지 않는다(`T03_08`).
- `list_event_types`의 항목은 `T03_07`에서 더한다.
- `parts_lost`·`touchdown` 감시와 `out_of_range` 판정은 그대로다.

## 할 일

### 단계 1: 판정(`R03-R13`)

1. 기록된 기체마다 상태를 셋으로 본다: 물리 범위 안, 로드된 채 벗어남(`PhysicsRange.IsOutOfRange`가 참이고 로드됨. 넘기는 값은 `OutOfRangeDistanceM`과 같다), 언로드. 처음 본 때의 앞 상태는 범위 안이다.
2. 범위 안에서 로드된 채 벗어남으로 바뀌면 `on_rails`, 로드 상태에서 언로드로 바뀌면 `unloaded`를 남긴다. 범위 안으로 돌아온 것은 로드되어 있고 레일 위가 아닌 때다. 로드된 채 레일 위인데 `IsOutOfRange`가 거짓인 동안에는 앞 상태를 그대로 둔다. 돌아온 뒤 다시 벗어나면 다시 남긴다. 계획이 있는지와 끝났는지는 보지 않는다.
3. 기록된 기체가 없어질 때(`onVesselWillDestroy`) 언로드되어 있거나, 레일 위이고 활성 기체와의 거리가 그 상황의 `unpack` 이상이면 `removed`를 남긴다. 없어진 까닭(대기, 지형)은 보지 않는다. 물리 상태에서 부서진 것은 이 조건에 들지 않는다.
4. 장면 로드로 기록이 비면 상태도 비운다.

확인: 판정 표의 시험.

### 단계 2: 이벤트(`C03-I2`)

1. 이름은 `physics_lost`, 필드는 `C03-I2`의 넷이고 `plan_id`를 담지 않는다. 거리를 알 수 없으면 `distance_m`은 `null`이다.

확인: 판정 표의 `R03-A22` 시험.

### 단계 3: 검증과 문서 맞춤

1. `dotnet build KspBridge.slnx`, `dotnet test KspBridge.slnx`.
2. 검증 결과를 `V03_04`에 남기고 번호 대장 `T03_04`의 상태를 바꾼다. 수용 기준의 "최신 검증", 요구사항과 계약 상태는 게임 확인(`T03_08`)에서 바꾼다.

## 위험

- 없음

## 검증 방법

전제(모든 줄): 없음(단위 시험, 기체 값을 값으로 넣음). 명령은 `dotnet test tests/KspBridge.Mod.Core.Tests --filter "FullyQualifiedName~PhysicsLostTests.<메서드>"`다.

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R03-A22` | 단위 테스트 | `KspBridge.Mod.Core.Tests` · `PhysicsLostTests#OnRails_Unloaded_Removed_WithEveryField` | 기록된 기체. 계획이 실행 중인 경우와 끝난 경우 | 범위 안 → 로드된 채 벗어남 → 언로드 → 없어짐. 따로, 레일 위 먼 거리에서 바로 없어짐 | `on_rails`, `unloaded`, `removed`가 차례로 남고 각각 `change`·`vessel_id`·`vessel`·`distance_m`이 있으며 `plan_id`가 없음. 두 경우(실행 중, 끝남)에 같음 |
| `R03-A22` | 단위 테스트 | 같음 · `PhysicsLostTests#UnknownDistance_IsNull` | 거리를 모르는 기체 | 언로드 | `distance_m` 필드가 있고 값이 `null` |
| `R03-A22` | 단위 테스트 | 같음 · `PhysicsLostTests#LeavingAgain_IsRecordedAgain` | 없음 | 벗어남 → 돌아옴 → 벗어남 | `on_rails` 2건 |
| `R03-A23` | 단위 테스트 | 같음 · `PhysicsLostTests#RailsWarp_Switch_AndCollision_AreNotRecorded` | 기록된 기체 | 레일 가속 중 레일 위, 활성 기체가 레일 위인 전환 중 레일 위, 물리 상태에서 없어짐. 따로, 로드된 채 벗어남 → 레일 가속 → 1배(레일 위, 먼 거리) | 앞의 경우는 `physics_lost` 0건. 따로 든 경우는 `on_rails`가 처음의 1건뿐 |
| `R03-A23` | 단위 테스트 | 같음 · `PhysicsLostTests#UnrecordedVessels_AreNotRecorded` | 기록에 없는 기체 | 벗어남, 언로드, 없어짐 | 0건 |

## 원칙 점검

- 적용 규칙: `workflow/spec-driven.md`와 하위 문서, `workflow/code-naming.md`, `workflow/ownership-design.md`(기체별 상태의 주인은 한 클래스), `workflow/repository-content.md`, `git/commit-message.md`(`feat: [flight-plan/T03_04] #88 …`, 커밋은 사용자 승인 뒤)
- 충돌: 없음
