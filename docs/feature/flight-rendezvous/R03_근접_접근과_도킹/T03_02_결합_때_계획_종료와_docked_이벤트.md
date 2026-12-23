---
출처: R03-R18, R03-R19, D03_02
상태: 끝남
태스크 검토: 끝남(5회차, 2026-12-23)
---

# T03_02 결합 때 계획 종료와 `docked` 이벤트

이 태스크가 하는 일: 계획이 실행되는 동안 활성 기체의 도킹 포트가 다른 기체의 포트와 결합하면, 어느 단계를 실행 중이든 그 계획을 종료 사유 `docked`로 끝내고 결합의 결과를 `docked` 이벤트로 남긴다. 지금은 결합으로 활성 기체가 바뀌면 `vessel_change`로 끝나고, 바뀌지 않으면 계획이 그대로 이어진다.

의존: `T03_01`(`docking` 모듈, `target`의 `public` 계산).

## 읽을 것

- 요구사항: `R03-R18`, `R03-R19`. `R03` 스펙 "용어"(결합, 계획이 실행되는 동안), "전제" 표의 결합·`vessel_change` 줄
- 수용 기준: `R03-A18`~`R03-A21`
- 결정: `D03_02`
- 계약: `C03-I4`, `C03-I5`
- 기존 코드: `src/KspBridge.Mod.Core/ModuleApi.cs`(`IPlanGuard`, `ICoordinator`), `src/KspBridge.Mod.Core/Subscriptions.cs`, `src/KspBridge.Mod.Core/Coordination/Coordinator.cs`(`Abort`→`Finish`: 단계 `End`, 유지 해제, 끝 처리, 감시 `Stop`, `plan_aborted`), `src/KspBridge.Mod.Core/Coordination/EventLog.cs`, `src/KspBridge.Mod.Core/Session/FlightSession.cs`(`OnVesselChange`), `src/KspBridge.Mod.Modules.Condition/LossGuard.cs`(게임 이벤트를 구독하는 감시)
- 게임 코드(디컴파일해 읽음): `ModuleDockingNode.DockToVessel`은 `onVesselDocking`(docker 기체 `persistentId`, node 기체 `persistentId`)을 낸 뒤 `Part.Couple`을 부른다. `Part.Couple`의 첫 줄은 `onPartCouple`(from = docker 쪽 부품, to = node 쪽 부품)이고, 그때 두 기체는 아직 따로다. 그 뒤 docker 쪽 기체가 없어지고 활성 기체가 그쪽이었으면 합친 기체로 바뀐다. `ModuleGrappleNode`는 `Part.Couple`은 부르지만 `onVesselDocking`은 내지 않는다
- 인게임 진단(2026-12-21, 시험 D2): 같은 프레임에 `onVesselDocking` → `onPartCouple` → `onVesselDestroy` → `onVesselChange` → `onDockingComplete` 순서

## 고칠 파일

이름·모양은 예다.

- `src/KspBridge.Mod.Modules.Docking/`
  - `DockedPairing.cs`(새 파일): 게임 없는 짝 맞추기. 입력은 결합 이벤트 둘의 값, 출력은 `docked` 이벤트 값 또는 없음.
  - `DockedWatch.cs`(새 파일): `IPlanGuard`와 `onVesselDocking`·`onPartCouple` 구독.
  - `DockingModule.cs`: `AddGuard`.
- `tests/KspBridge.Mod.Modules.Docking.Tests/`
- 검증 뒤 맞출 문서: `R03_근접_접근과_도킹.md`("파일" 절, `R03-A18`~`A21`의 "최신 검증", 번호 대장 `T03_02` 줄), `C03_계약.md`의 `C03-I4`·`C03-I5` "코드", `D03_02`의 "코드" 절, 검증 보고서 `V03_02_결합_때_계획_종료와_docked_이벤트.html`

바꾸지 않는 것: `KspBridge.Mod.Core`, `ThrottleRule`(종료 사유 `docked`로 스로틀을 따로 끊지 않는다. 결합 직후 게임이 `FlightInputHandler.SetNeutralControls`로 조종 입력을 중립으로 되돌린다).

## 할 일

### 단계 1: 짝 맞추기(`R03-R18`, `R03-R19`, `C03-I4`)
1. `onVesselDocking(a, b)`: 지금 활성 기체의 `persistentId`가 `a`나 `b`면 기억한다(활성 기체 id, 두 기체의 이름·id, 두 기체의 절대 속도 차의 크기).
2. `onPartCouple(from, to)`: 기억한 것이 있고 `from.vessel`·`to.vessel`의 id가 `a`·`b`와 같으면 결합이다. 값: `part_id` = 활성 기체 쪽 부품의 `persistentId`, `other_part_id` = 다른 쪽, `other_vessel_id`·`other_vessel` = 다른 쪽 기체의 결합 전 id·이름, `relative_speed_mps` = 1에서 기억한 값, `active_vessel_changed` = (활성 기체가 `from.vessel`, 곧 docker 쪽이었는지). 맞춘 뒤 기억을 지운다.
3. `onVesselDocking` 없이 온 `onPartCouple`(집게 팔 등)은 무시한다.

확인: 단위 시험 — 활성이 docker 쪽(`changed` 참, `part_id` = from)·node 쪽(`changed` 거짓, `part_id` = to)·어느 쪽도 아님(없음), 짝 없는 `onPartCouple`, 다른 id의 `onPartCouple`.

### 단계 2: 감시와 계획 끝내기
1. `DockedWatch`: `Options` 없음, `Start(planId)`에서 계획 번호를 적고 `Stop`에서 지운다. `Check`는 늘 null이다.
2. 단계 1에서 결합이 나오고 `Coordinator.Running`이면 `events.Add("docked", planId, data)` 뒤 `Coordinator.Abort("docked", <상대 기체 이름이 든 설명>)`. 종료 사유 문자열은 모듈 상수다(`monitor`의 `overheat`처럼 코어 `EndReasons`를 고치지 않는다).
3. 값을 읽다 실패해도 계획은 `docked`로 끝낸다(남기면 `vessel_change`로 끝난다). 게임 이벤트 처리기는 예외를 밖으로 내지 않고 `log`에 적는다.

`IPlanGuard`의 관례("게임 이벤트 안에서는 모으기만 하고 `Check`에서 알린다")를 따르지 않는 까닭: 결합으로 활성 기체가 바뀌면 같은 게임 호출 안에서 `onVesselChange`가 일어나 `FlightSession`이 계획을 `vessel_change`로 끝내므로, 다음 프레임의 `Check`는 늦다(`R03-R18` 위반). `onPartCouple`은 기체가 합쳐지기 전이라 두 기체의 값이 남아 있고, 먼저 끝내면 뒤의 `vessel_change`와 `vessel_destroyed`(없어지는 docker 기체가 계획의 기체일 때 `LossGuard`)는 걸리지 않는다.

확인: 단위 시험 — `ICoordinator`·`EventLog`를 두고 `docked` 이벤트가 `Abort`보다 먼저 하나 남고, 계획이 없으면 아무것도 남지 않는다. `dotnet build KspBridge.slnx` 오류 0, `dotnet test KspBridge.slnx` 실패 0.

### 단계 3: 게임 확인과 문서 맞춤
1. 아래 "검증 방법"을 한다.
2. "고칠 파일"의 문서를 맞춘다.

확인: `V03_02`에 수용 기준마다 판정이 있다.

## 위험

1. `Coordinator.Abort`를 게임의 결합 처리 도중에 부른다. 실행 중 단계의 `End`, 유지 해제, `AtEnd` 동작, 감시 `Stop`이 그 안에서 돈다. 지금 `AtEnd`에 거는 동작은 `ThrottleControl.CutAtEnd`뿐이고(`src/`에서 `AtEnd(` 검색), `docked`는 `ThrottleRule.ShouldCut`의 사유에 없어 게임 상태를 쓰지 않는다. 이 태스크를 할 때 다시 검색하고, 게임 확인에서 결합 뒤 게임 로그의 예외와 이벤트의 `plan_end_error`·`plan_guard_error`를 본다.

## 검증 방법

### 게임 확인 준비

- 게시: `dotnet publish src/KspBridge.Mod.Modules.Docking`(게시 전에 Bizadm MCP rule `dotnet/self-contained-publish.md`를 읽는다).
- 시험 기체: `T03_01`의 시험 기체. 도킹 포트가 서로 마주 본 상태로 `Undock`한 뒤, `set_rcs`로 0.1~0.2 m/s 안팎으로 다시 다가가게 한다(`get_target`의 `closing_speed_mps`로 본다). `set_rcs` 병진 중에는 계획 제출이 거절되므로 병진이 끝난 뒤 낸다(포트는 관성으로 다가간다).
- 활성 기체가 우세하지 않은 경우는 `debug_switch_vessel`로 질량이 작은 조각을 활성으로 한 뒤 같은 절차를 한다.

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R03-A18` | 직접 호출 | `get_plan`, `get_flight_events` | 위 구성, 결합 전 | 1. 우세 기체를 활성으로 하고 다가가게 한 뒤 `submit_wait`(120초) 2. 결합 뒤 `get_plan` 3. 기체를 다시 나눠 우세하지 않은 조각을 활성으로 하고 되풀이 | 두 번 모두 `last.end_reason` `docked`, `vessel_change` 아님 |
| `R03-A19` | 직접 호출 | `get_plan`, `get_parts` | A18의 실행(`wait` 단계) | A18과 같음 | 결합이 `wait` 중에 일어났고 종료 사유 `docked` |
| `R03-A20` | 직접 호출 | `get_flight_events` | A18의 두 실행 | 계획마다 이벤트를 읽는다 | 그 `plan_id`의 `docked` 하나, `C03-I4` 필드 여섯 있음, `seq`가 `plan_aborted`보다 작음 |
| `R03-A21` | 직접 호출 | `get_flight_events`, `list_targets`, `debug_list_vessels` | 결합 전 `list_targets`로 상대 포트 부품 id, `get_parts`로 활성 기체 포트 부품 id, `debug_list_vessels`로 두 기체 id를 적어 둠 | A18의 두 실행 | `part_id`·`other_part_id`가 적어 둔 두 포트 부품 id(활성 쪽이 `part_id`), `other_vessel_id`가 상대 기체 id, `relative_speed_mps`가 0.5 이하(다가온 속도 0.1~0.2 m/s. 궤도 속도를 읽는 잘못을 거름)이고, `active_vessel_changed`가 결합 뒤 활성 기체 id가 적어 둔 것과 다른지와 같음(우세 경우 false, 아닌 경우 true) |

## 원칙 점검

- 적용 규칙: `workflow/spec-driven.md`와 하위 문서, `workflow/code-naming.md`, `workflow/ownership-design.md`(짝 맞추기는 순수 코드, 계획을 끝내는 것은 `Coordinator`), `workflow/mcp-verification.md`, `dotnet/self-contained-publish.md`, `workflow/repository-content.md`, `git/commit-message.md`(`feat: [flight-rendezvous/T03_02] #48 …`)
- 충돌: `IPlanGuard` 주석의 관례(게임 이벤트 안에서 계획을 끝내지 않음)를 따르지 않는다. 이유는 단계 2에 있다.
