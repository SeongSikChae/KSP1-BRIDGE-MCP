---
출처: R02-R14, R02-R19, R02-R23, flight-rendezvous/C03-I4, D02_04
상태: 끝남
태스크 검토: 중단(2회차, 2026-12-29, 사용자 요청)
구현 후 검토: 끝남(2회차, 2026-12-30)
---

# T02_04 기체별 감시와 `docked`

이 태스크가 하는 일: 감시(기체 파괴, 부품 손실, 과열, 텀블, 뒤집힘, 추력 없음, 접지 기록, 결합)가 활성 기체가 아니라 그 계획의 기체를 보게 한다. 감시는 계획마다 하나씩 두고, 결합하면 결합한 두 기체의 계획이 저마다 `docked`로 끝나며 자기 기준의 `docked` 이벤트를 받는다.

이 태스크가 없으면: 두 기체의 계획이 함께 돌 때 부스터가 부서지거나 과열돼도 부스터 계획은 모른 채 이어지고, 활성 기체의 이상이 다른 계획을 끝내며, 감시 이벤트가 다른 계획 번호로 남는다. 시험을 빼면 감시마다 기체 둘을 갈라 보는 경우를 게임에서 만들어야 하는데, 마음대로 만들기 어렵고 비행이 비싸다.

의존: `T02_01`(계획마다 감시 인스턴스, `IGuardedPlan`, `AddGuard(options, priority, create)`, `IPlanWorld`·`IPlanVessel`, 시험 도우미 `FakePlanWorld`·`FakePlanVessel`).

## 읽을 것

- 요구사항: `R02-R14`, `R02-R19`, `R02-R23`과 `R02` "용어"(계획의 기체). flight-condition/`R01-R15`·`R01-R16`·`R01-R21`, flight-rendezvous/`R03-R18`·`R03-R19`
- 수용 기준: `R02-A38`, `R02-A39`
- 결정: `D02_04`(감시 이벤트의 값을 읽는 기체), flight-rendezvous/`D03_02`
- 계약: flight-rendezvous/`C03-I4`(본문과 "바뀔 것"), flight-rendezvous/`C03-I5`
- 기존 코드
  - `src/KspBridge.Mod.Core/ModuleApi.cs`(`IPlanGuard`, `GuardOption`), `Router.cs`(`GuardRegistry`), `Coordination/Coordinator.cs`(감시를 부르고 끝내는 곳), `Coordination/EventLog.cs`, `Subscriptions.cs`
  - `src/KspBridge.Mod.Modules.Condition/`의 `ConditionModule.cs`, `LossGuard.cs`, `LossLog.cs`, `NoThrustGuard.cs`, `EngineReader.cs`
  - `src/KspBridge.Mod.Modules.Monitor/`의 `MonitorModule.cs`, `MonitorGuard.cs`, `MonitorLogic.cs`, `MonitorReader.cs`, `MonitorFrame.cs`, `TouchdownGuard.cs`, `TouchdownReader.cs`
  - `src/KspBridge.Mod.Modules.Docking/`의 `DockingModule.cs`, `DockedWatch.cs`, `DockedPairing.cs`
- 게임 코드(KSP 1.12.5 `Assembly-CSharp.dll`을 디컴파일해 읽음. 게임 실행으로는 확인하지 않음)

| 사실 | 위치 |
| --- | --- |
| 도킹은 `onVesselDocking`(docker 기체 `persistentId`, node 기체 `persistentId`)을 낸 뒤 `Part.Couple`을 부른다. 그 앞에서 두 기체가 활성인지 가르지 않는다 | `ModuleDockingNode.DockToVessel` |
| `Part.Couple`의 첫 줄은 `onPartCouple`(from = docker 쪽 부품, to = node 쪽 부품)이고 그때 두 기체는 아직 따로다. docker 쪽 `Vessel`은 `Die()`를 거치지 않고 `DestroyImmediate`로 없어진다(`onVesselWillDestroy`는 `Vessel.Die`가 낸다) | `Part.Couple`, `Vessel.Die` |
| docker 기체가 활성이었을 때만 결합 뒤 `ForceSetActiveVessel`로 활성 기체가 바뀐다 | `ModuleDockingNode.DockToVessel` |
| 부품이 죽으면 `onPartWillDie`가 먼저 난다(부품은 아직 그 기체에 있다). 그 뒤 자식 부품이 떨어지거나 죽고, 뿌리 부품이면 `Vessel.Die`가 `onVesselWillDestroy`를 낸다 | `Part.Die`, `Vessel.Die` |
| 힘을 받은 이음새가 끊기면 `onJointBreak`(origin = 떨어지는 부품, 아직 원래 기체)가 난 뒤 나뉜다. 스테이징의 `decouple`은 `onJointBreak`를 내지 않는다 | `Part.OnPartJointBreak`, `Part.decouple` |

## 고칠 파일

이름·모양은 예다. `IGuardedPlan`, `AddGuard`, `RunningPlanOn`, `End`, `FakePlanWorld`는 다른 태스크와 맞춘 이름이라 그대로 쓴다.

`src/KspBridge.Mod.Core/`

- `Coordination/Coordinator.cs`: `ICoordinator`와 `Coordinator`에 `int? RunningPlanOn(uint vesselId)`와 `End(int planId, string reason, string detail)`.
- `Coordination/Coordinator.cs`, `Coordination/Plan.cs`: `IGuardedPlan` 구현의 `Vessel`·`VesselKey`가 읽을 때마다 대상 부품의 기체를 다시 찾게 한다.

`src/KspBridge.Mod.Modules.Condition/`

- `LossEvents.cs`(새 파일): 게임 이벤트 구독 하나와 듣는 감시 목록.
- `LossGuard.cs`: 계획마다 하나. 게임 이벤트를 직접 구독하지 않고 `LossEvents`에서 받는다.
- `NoThrustGuard.cs`: 활성 기체 대신 생성자로 받은 것을 읽는다.
- `LossGuard.cs`와 `NoThrustGuard.cs`의 `GuardOption` 목록은 모듈이 등록에 쓰게 `internal`로.
- `ConditionModule.cs`: 감시를 만드는 함수를 두고 등록한다. 시험이 같은 함수를 쓴다.
- `LossLog.cs`: `LossReport.Describe`의 "the active vessel was destroyed"를 "the vessel was destroyed"로 바꾼다(활성이 아닌 기체에서도 나온다. `C02` 호환 규칙이 `end_detail`의 문장은 바꿔도 된다고 정한다).

`src/KspBridge.Mod.Modules.Monitor/`

- `MonitorReader.cs`, `TouchdownReader.cs`: `Read()`를 `Read(Vessel)`로. 기체가 null이면 null.
- `MonitorModule.cs`: 감시를 만드는 함수를 두고 등록한다. 시험이 같은 함수를 쓴다.
- `MonitorGuard.cs`, `TouchdownGuard.cs`: 모듈이 등록에 쓰게 `GuardOption` 목록을 `internal`로. 생성자와 판정은 그대로.
- `MonitorFrame.cs`, `MonitorLogic.cs`와 위 파일들의 "active vessel" 주석을 "the plan's vessel" 뜻에 맞춘다.

`src/KspBridge.Mod.Modules.Docking/`

- `DockedPairing.cs`: 활성 기체가 끼지 않은 결합도 짝을 맞추고 두 기체 각각 기준의 결과를 준다.
- `DockedWatch.cs`: `IPlanGuard`가 아니다. 결합한 두 기체의 계획을 저마다 끝낸다.
- `DockingModule.cs`: `AddGuard(docked)`를 뺀다.

시험

- `tests/KspBridge.Mod.Core.Tests/`: `CoordinatorEndPlanTests.cs`(새 파일). `FakePlanWorld.cs`가 아래 "검증 방법"의 구성을 못 만들면 더한다.
- `tests/KspBridge.Mod.Modules.Condition.Tests/`: csproj에 `<Compile Include="..\KspBridge.Mod.Core.Tests\FakePlanWorld.cs" Link="FakePlanWorld.cs" />`, `PerPlanGuardTests.cs`(새 파일), `LossLogTests.cs`(바뀐 문장 둘).
- `tests/KspBridge.Mod.Modules.Monitor.Tests/`: `PerPlanMonitorGuardTests.cs`(새 파일).
- `tests/KspBridge.Mod.Modules.Docking.Tests/`: `DockedWatchTests.cs`, `DockedPairingTests.cs`.

문서(단계 5)

- `R02_기체별_계획_실행.md`, `D02_04_조회와_중단과_이벤트.md`("코드" 절), 검증 보고서 `V02_04_기체별_감시와_docked.html`(새 파일)

바꾸지 않는 것

- `FreeWarpPlanStartGuard`(계획별 상태가 없어 `AddGuard(shared)` 그대로), 단계 코드, `ThrottleRule`.
- 감시의 판정 규칙(`MonitorLogic`, `TouchdownRule`, `NoThrustRule`), 우선순위, `abort_on`의 이름과 기본값, 이벤트 필드의 모양.
- 감시 상태를 지우는 때(flight-condition/`R01-R21`). 대상 부품을 적은 계획이 나뉨 뒤 다른 기체를 따라가도 그것만으로는 상태를 지우지 않는다. 그 기체에서 빠진 부품의 상태는 `MonitorLogic`이 지금처럼 버린다.
- `ApproachStart`, `DockStart`와 `Conformance` 어댑터.
- 이 태스크 앞(`T02_01` 뒤)에는 모듈 감시가 계획끼리 함께 쓰는 하나라서 계획이 둘이면 감시가 틀린다. 게임 배포는 `T02_07`이라 사용자가 그 상태를 쓰지 않는다. 이 태스크에서는 배포하지 않는다.

## 할 일

### 단계 1: 코어(`R02-R14`, `R02-R19`)

1. `RunningPlanOn(vesselId)`: 실행 중(`Phase == Running`)인 계획 가운데 계획의 기체 `Id`가 `vesselId`인 것의 번호. 대기 중이거나 끝난 계획은 세지 않는다.
2. `End(planId, reason, detail)`: 그 번호의 열린 계획만 다른 끝과 같은 길(단계 `End`, 유지 해제, 끝 처리, 감시 `Stop`, `plan_aborted`)로 끝낸다. 열린 계획이 아니면 아무것도 하지 않는다. `T02_01`의 `AbortPlan`이 같은 일을 하면 `End`가 그것을 부른다.
3. `IGuardedPlan`의 `Vessel`·`VesselKey`(`T02_01`에서는 `Plan`이 직접 구현해 `plan.Vessel`의 것을 준다): 계획에 `PartId`가 있으면 읽을 때마다 `world.FindByPart(PartId)`로 찾고, 못 찾으면 `plan.Vessel`을 쓴다. 없으면 `plan.Vessel`. `VesselKey`는 그 `IPlanVessel`, `Vessel`은 그것의 `Vessel`이다. 읽기만 하고 `plan.Vessel`은 바꾸지 않는다. 까닭: 부품 손실은 게임 이벤트 때 기체를 비교하는데, 나뉜 뒤 다음 물리 프레임에 기체를 다시 찾기 전까지 `plan.Vessel`은 옛 기체다.

확인: `CoordinatorEndPlanTests`에 다음이 통과한다. 대기 계획만 있는 기체의 `RunningPlanOn`은 null. `End`가 그 계획만 끝내고 다른 실행 중 계획과 대기 계획은 그대로다.

### 단계 2: 손실과 추력 감시(`R02-R19`)

1. `LossEvents`(`internal sealed`)
   - `Subscribe(Subscriptions)`: 지금 `LossGuard` 생성자의 게임 이벤트 아홉 개를 여기서 한 번 구독한다. `ConditionModule`이 만든 직후 한 번 부른다. 시험은 부르지 않는다.
   - 감시 등록·해제.
   - `PartLost(object vessel, int part, string name, string kind)`, `Cause(int part, string cause)`, `VesselDestroyed(object vessel)`: 게임 처리기가 값을 읽어 부르고, 시험이 직접 부른다. 등록된 감시 모두에게 넘긴다.
   - 게임 처리기에서 값을 읽다 난 예외는 게임으로 던지지 않고 등록된 감시 모두의 실패로 둔다(지금처럼 다음 `Check`에서 `guard error`. 지켜보지 못한 채 도는 계획을 두지 않는 `Coordinator`의 원칙).
2. `LossGuard(LossEvents source, EventLog events, Func<object> ownVessel)`: `Start`에서 `LossLog`를 시작하고 등록, `Stop`에서 남은 손실을 `parts_lost`로 남기고 해제(예외가 나도 해제). 기체는 `Start`에서 붙들지 않고 이벤트마다 `ownVessel()`을 읽어 `ReferenceEquals`로 비교한다(Unity는 파괴된 객체를 null과 같다고 한다).
3. `NoThrustGuard(Func<Vessel> vessel, Func<Vessel, EngineState?> read)`: `abort_on.no_thrust`가 켜져 있을 때만 `vessel()`을 읽고, 그것이 null 참조가 아니면 `read`에 넘긴다.
4. `ConditionModule`: `LossEvents` 하나를 만들고, 아래 `internal static` 함수가 주는 것을 `AddGuard(options, priority, create)`로 등록한다. 우선순위는 지금처럼 0과 1.
   - `Func<IGuardedPlan, IPlanGuard> LossGuards(LossEvents source, EventLog events)`: `ownVessel`로 `() => plan.Vessel`을 넘긴다.
   - `Func<IGuardedPlan, IPlanGuard> NoThrustGuards(Func<Vessel, EngineState?> read)`: `() => plan.Vessel`과 `read`를 넘긴다.
   - `EngineState? ReadEngines(Vessel vessel)`: `vessel == null`이면 null, 아니면 `EngineReader.Read(vessel)`. 등록할 때 `read`로 넘긴다.
5. `LossReport.Describe`의 파괴 문장을 "고칠 파일"대로 바꾸고 `LossLogTests`의 그 문장 둘을 맞춘다.

확인: `PerPlanGuardTests`, `LossLogTests` 통과.

### 단계 3: 비행 이상과 접지 감시(`R02-R19`)

1. `MonitorReader.Read(Vessel)`, `TouchdownReader.Read(Vessel)`: `FlightGlobals.ActiveVessel` 대신 받은 기체를 읽는다. `MonitorReader`의 부품 목록 재사용은 그대로 둔다(한 감시가 읽고 바로 판정한 뒤에 다음 감시가 읽는다).
2. `MonitorModule`: `internal static` 함수 `MonitorGuards(EventLog events, Func<Vessel, MonitorFrame> read)`와 `TouchdownGuards(EventLog events, Func<Vessel, TouchdownFrame> read)`는 `() => read(plan.Vessel)`을 넘기는 감시를 만드는 함수를 준다. 등록할 때 읽기 객체를 하나씩 만들어 그 `Read`를 넘긴다. 등록 순서(과열·텀블·뒤집힘, 접지)는 지금과 같다.
3. `PerPlanMonitorGuardTests`에 접지 시험을 둔다. 계획 2의 프레임만 `FLYING` 다음 `LANDED`이면 `touchdown`이 계획 2 번호로 하나 남는다(`R02-A39`).
4. "active vessel"을 말하는 주석을 "고칠 파일"대로 맞춘다.

확인: 새 시험과 기존 `MonitorGuardTests`, `TouchdownGuardTests`, `TouchdownPlanTests` 통과.

### 단계 4: 결합(`R02-R19`, `R02-R23`, `C03-I4` "바뀔 것", flight-rendezvous/`R03-R18`·`R03-R19`)

1. `DockedPairing.Announce(activeVesselId, dockerVesselId, nodeVesselId, readValues)`: 활성 기체가 끼었는지 가르지 않고 기억한다. `readValues(ownVesselId, otherVesselId)`를 기체마다 한 번 불러 상대 기체의 이름과 상대 속도를 읽는다.
2. `Couple(from, to)`: 기억한 두 기체의 결합이면 양쪽의 결과 둘(자기 기체 id, 자기 쪽 포트 부품, 상대 포트 부품, 상대 기체 id·이름, 상대 속도, 활성 전환 여부)을, 아니면 빈 목록을 주고 기억을 지운다. 활성 전환 여부는 두 결과에서 같고, 결합 전 활성 기체가 docker 기체인지다.
3. `DockedWatch.PartsCoupling`: 결과마다 `RunningPlanOn(자기 기체 id)`가 있으면 `events.Add("docked", planId, data)` 다음 `End(planId, "docked", "the vessel docked to " + 상대 이름)`. `onPartCouple` 안에서 끝낸다(뒤에 `onVesselChange`가 오면 `vessel_change`가 된다). 계획이 없는 쪽은 아무것도 남기지 않는다. 두 계획 가운데 어느 쪽을 먼저 끝낼지는 요구가 정하지 않으므로 시험이 보지 않는다.
4. 한 기체의 값을 읽지 못하면 그 쪽은 이벤트 없이 `docked`로 끝내고 로그를 남긴다(지금 동작).
5. `onVesselDocking` 처리기의 `FlightGlobals.ActiveVessel`은 활성 기체 id를 얻는 데만 남는다. `ReadValues`는 두 기체를 `persistentId`로 `FlightGlobals.Vessels`에서 찾는다.
6. `DockedPairingTests.DockingOfTwoOtherVesselsIsNone`은 "결과 둘, 활성 전환 거짓"을 보는 시험으로 바꾸고, 나머지 시험은 같은 뜻으로 새 모양에 맞춘다.
7. `DockingModule`에서 `AddGuard(docked)`를 빼고 `DockedWatch`의 `IPlanGuard` 구현을 없앤다. 게임 이벤트 구독은 그대로다.

확인: `DockedPairingTests`, `DockedWatchTests` 통과. `UnreadableVesselsStillEndThePlanAsDocked`는 두 계획이 모두 `docked`로 끝나고 `docked` 이벤트가 없는지까지 본다.

### 단계 5: 확인하고 문서를 맞춘다

1. 저장소 최상위에서 `dotnet build KspBridge.slnx`(오류 0)와 `dotnet test KspBridge.slnx`(실패 0).
2. 기존 `Conformance` 어댑터가 도는지 본다. 빌드 산출물(`tests/<프로젝트>/bin/Debug/net472/<프로젝트>.exe`)을 저장소 밖 임시 폴더의 파일로 부른다. `KspBridge.Mod.Modules.Monitor.Conformance.exe <입력> <출력>`은 입력 `FLYING,LANDED` 한 줄에 종료 0, 출력 `0:0,1:0`. `KspBridge.Mod.Modules.Docking.Conformance.exe R03-R1 <빈 입력> <출력>`과 `R03-R9`는 종료 0. 접근·도킹 시작 판정과 접지 규칙의 코드가 바뀌지 않으므로(`git diff`로 확인) 오라클 대조는 다시 하지 않는다.
3. "검증 방법"을 하고 문서를 맞춘다. `R02` 스펙의 `R02-A38`·`R02-A39` "최신 검증"에 `V02_04`, 번호 대장 `T02_04` 상태. `D02_04` "코드"에 `src/KspBridge.Mod.Modules.Monitor/`. 검증 보고서 `V02_04_기체별_감시와_docked.html`.
   - `R02-R14`, `R02-R19`, `R02-R23`은 "반영"으로 바꾼다. 감시를 계획마다 두는 것과 결합의 `docked`가 이 태스크로 끝나고, `R02-R14`의 `R02-A28`과 `R02-R23`의 `R02-A45`는 `T02_01`에서 통과했다(위 1번의 `dotnet test`에서도 그 시험이 통과해야 한다).
   - flight-rendezvous/`C03-I4`의 "바뀔 것" 줄은 남긴다. 그 줄의 도구 설명까지 맞은 뒤 `T02_06`이 본문에 합친다.

확인: `V02_04`에 `R02-A38`·`R02-A39`의 판정이 있다.

## 위험

1. 단위 시험은 `new Vessel()`을 기체를 가르는 표지로만 쓴다. 게임 값을 읽는 부분(`LossEvents`의 게임 처리기가 읽는 `part.vessel`, `ReadEngines`, `MonitorReader`, `TouchdownReader`, `DockedWatch`의 두 게임 처리기)과 `ConditionModule`이 `LossEvents.Subscribe`를 부르는 것은 이 태스크에서 게임으로 확인하지 않고 단위 시험도 보지 않는다. 게임의 `Vessel`과 계획의 `Vessel`이 맞지 않으면 손실 감시는 예외 없이 아무것도 세지 않는다.
2. `End`를 게임의 결합 처리 도중에 부른다. 지금 `Abort`를 부르는 것과 같은 길이지만 한 번의 결합에 두 번까지 부른다. `AtEnd(`를 `src/`에서 다시 찾아, 사유 `docked`에 게임 상태를 쓰는 끝 처리가 없는지 본다.
3. 활성이 아닌 기체가 파괴된 프레임에는 그 기체를 읽는 다른 감시가 예외를 낼 수 있다. 지금 규칙(걸린 감시가 있으면 그 사유가 감시 실패보다 앞선다)이 `T02_01` 뒤에도 계획마다 지켜지는지 코드에서 확인한다.

## 검증 방법

공통 구성(시험마다 새로 만든다)

- `FakePlanWorld`에 기체 A(활성, `Id` 11)와 B(`AddVessel`, `Id` 22, 부품 201). 필요한 시험은 C(`Id` 33, 부품 301)와 D를 더한다. 기체마다 `Vessel`에 서로 다른 `new Vessel()`을 넣고, 가짜 읽기 함수와 시험은 기체를 `ReferenceEquals`로 가른다(`new Vessel()`끼리는 `==`와 `Equals`가 참이다). 부품을 옮길 때는 `MoveParts`를 쓴다.
- 실제 `Coordinator`의 `GuardRegistry`에 모듈이 쓰는 함수(`LossGuards`, `NoThrustGuards`, `MonitorGuards`, 접지 시험은 `TouchdownGuards`)를 `Add(options, priority, create)`로 등록하고 가짜 읽기 함수를 넘긴다. `LossEvents`는 `Subscribe`를 부르지 않는다. 결합 시험은 `DockedWatch`를 직접 만든다. 단계는 끝나지 않는 시험용 단계 `idle`이다.
- 계획 1 `{"steps":[{"type":"idle"}]}`(A), 계획 2 `{"part_id":201,"steps":[{"type":"idle"}]}`(B)를 내고 `FixedUpdate`를 한 번 부른 뒤 `mark = events.LastSeq`를 적는다. `abort_on`은 줄마다 적은 것을 두 계획에 똑같이 넣는다. `mark`를 적을 때까지 가짜 값은 모두 정상이고, 이상은 그 뒤에 넣는다.

공통 판정(아래 "그 계획만"의 뜻): 이상을 넣은 기체의 계획만 `end_reason`이 적힌 값으로 끝나고, 다른 계획은 실행 중이며, `mark` 뒤 이벤트의 `plan_id`가 모두 끝난 계획의 번호다.

`DataRow(11)`·`DataRow(22)`는 이상을 넣는 기체다(11 = 활성, 22 = 활성 아님).

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R02-A38` | 단위 테스트 | `PerPlanGuardTests#PartLoss_EndsOnlyThePlanOfThatVessel` | 공통 구성, `DataRow(11)`·`DataRow(22)` | `PartLost(이상 기체의 Vessel, 1, "tank", "exploded")` 뒤 `FixedUpdate` | 그 계획만 `part_loss`. `parts_lost` 1개(`count` 1) |
| `R02-A38` | 단위 테스트 | `PerPlanGuardTests#VesselDestroyed_EndsOnlyThePlanOfThatVessel` | 같음 | `VesselDestroyed(이상 기체의 Vessel)` 뒤 `FixedUpdate` | 그 계획만 `vessel_destroyed`, `end_detail`이 `the vessel was destroyed` |
| `R02-A38` | 단위 테스트 | `PerPlanGuardTests#NoThrust_EndsOnlyThePlanOfThatVessel` | 같음. `abort_on.no_thrust` true | 이상 기체의 값 `{Throttle 1, FlamedOut 1, Operational 0}`, 다른 기체 `{1, 0, 1}`로 `FixedUpdate` | 그 계획만 `no_thrust` |
| `R02-A38` | 단위 테스트 | `PerPlanGuardTests#PartLoss_OfASeparatedPart_IsNotCounted` | 공통 구성, 계획이 없는 기체 D | `PartLost(D, 1, "fairing", "exploded")` 뒤 `FixedUpdate` | 두 계획 모두 실행 중, `mark` 뒤 이벤트 0건 |
| `R02-A38` | 단위 테스트 | `PerPlanGuardTests#PartLoss_FollowsThePlanPartBeforeTheNextFrame` | 공통 구성, 계획이 없는 기체 C | 부품 201을 C로 옮기고 `FixedUpdate` 없이 `PartLost(C, …)` 뒤 `FixedUpdate` | 계획 2만 `part_loss` |
| `R02-A38` | 단위 테스트 | `PerPlanGuardTests#PartLoss_OfTheVesselLeftBehind_IsNotCounted` | 같음 | 부품 201을 C로 옮기고 `FixedUpdate` 없이 `PartLost(B, …)` 뒤 `FixedUpdate` | 두 계획 모두 실행 중, `mark` 뒤 이벤트 0건 |
| `R02-A38` | 단위 테스트 | `PerPlanMonitorGuardTests#Overheat_EndsOnlyThePlanOfThatVessel` | 공통 구성, `DataRow(11)`·`DataRow(22)` | 이상 기체의 프레임에 부품 `PartTemperatures(1, "a", 960, 1000, 0, -1)`, 다른 기체는 온도 500. `FixedUpdate` | 그 계획만 `overheat`. `overheat_warning`·`overheat_critical`이 그 계획 번호 |
| `R02-A38` | 단위 테스트 | `PerPlanMonitorGuardTests#Tumble_EndsOnlyThePlanOfThatVessel` | 같음. `abort_on.tumble` true. 구성의 첫 `FixedUpdate`는 두 기체 모두 정상 프레임 | 이상 기체만 `angularRateDps` 100. UT 100과 100.6에서 `FixedUpdate` | 그 계획만 `tumble`. `tumble_warning`(`enter`)이 그 계획 번호 |
| `R02-A38` | 단위 테스트 | `PerPlanMonitorGuardTests#Flip_EndsOnlyThePlanOfThatVessel` | 같음. `abort_on.flip` true | 이상 기체만 `aoaDeg` 40, 두 기체 `qKpa` 10·`thrustKn` 100. UT 100과 101.1에서 `FixedUpdate` | 그 계획만 `flip`. `flip_warning`(`enter`)이 그 계획 번호 |
| `R02-A38` | 단위 테스트 | `PerPlanMonitorGuardTests#Overheat_FollowsThePlanPartToItsNewVessel` | 공통 구성, 계획이 없는 기체 C | 부품 201을 C로 옮기고, `DataRow(33)`은 C만, `DataRow(22)`는 B만 온도 960. `FixedUpdate` | 33이면 계획 2만 `overheat`. 22면 두 계획 모두 실행 중이고 `mark` 뒤 이벤트 0건 |
| `R02-A38` | 단위 테스트 | `DockedWatchTests#DockingEndsBothPlans` | 공통 구성. `DataRow(true)`는 docker = A(부품 111)·node = B(부품 222), `DataRow(false)`는 docker = B(222)·node = A(111) | `VesselsDocking(11, docker, node, (own, other) => new DockingValues("vessel " + other, 0.15))` 뒤 `PartsCoupling(docker 쪽, node 쪽)` | 두 계획 모두 `docked`. 계획마다 `docked` 1개이고 그 `seq`가 그 계획의 `plan_aborted`보다 작음. `part_id`는 그 계획 기체의 포트, `other_part_id`·`other_vessel_id`·`other_vessel`은 상대 것, `relative_speed_mps` 0.15, `active_vessel_changed`는 두 이벤트 모두 `DataRow` 값 |
| `R02-A38` | 단위 테스트 | `DockedWatchTests#DockingOfTwoInactiveVessels_EndsOnlyTheirPlans` | 공통 구성에 C와 계획 3(`part_id` 301) | 활성 11인 채 docker = B, node = C로 위 두 호출 | 계획 2·3만 `docked`, 계획 1은 실행 중. `docked` 2개(`active_vessel_changed` 거짓). `mark` 뒤에 계획 1 번호의 이벤트 0건 |
| `R02-A38` | 단위 테스트 | `DockedWatchTests#DockingWithAPlanOnOneSideOnly` | 계획 1만 냄 | docker = B, node = A로 위 두 호출 | 계획 1이 `docked`, `docked` 1개이고 계획 1 번호 |
| `R02-A38` | 단위 테스트 | `PerPlanGuardTests#NoThrust_FollowsThePlanPartToItsNewVessel` | 공통 구성, 계획이 없는 기체 C. `abort_on.no_thrust` true | 부품 201을 C로 옮기고, `DataRow(33)`은 C만, `DataRow(22)`는 B만 `{1, 1, 0}`(나머지는 `{1, 0, 1}`). `FixedUpdate` | 33이면 계획 2만 `no_thrust`. 22면 두 계획 모두 실행 중이고 `mark` 뒤 이벤트 0건 |
| `R02-A38` | 실행 | `git grep`(저장소 최상위) | 단계 4까지 끝남 | `git grep --untracked -n "FlightGlobals.ActiveVessel" -- src/KspBridge.Mod.Modules.Condition src/KspBridge.Mod.Modules.Monitor "src/KspBridge.Mod.Modules.Docking/Docked*.cs"` | 한 줄만 나온다(`DockedWatch.cs`의 `onVesselDocking` 처리기) |
| `R02-A39` | 단위 테스트 | `PerPlanMonitorGuardTests#Touchdown_IsRecordedForThePlanOfTheLandingVessel` | 공통 구성. `abort_on`은 기본값. 두 기체의 프레임은 위도·경도·속도가 서로 다름 | B의 프레임만 `FLYING` → `FixedUpdate` → `LANDED` → `FixedUpdate`(A는 내내 `FLYING`) | `touchdown`이 계획 2 번호로 하나이고 상황·위치·속도가 B 프레임의 값. 계획 1 번호의 `touchdown`은 없고 두 계획 모두 실행 중. 게임 값을 활성 기체에서 읽지 않는 것은 위 `git grep` 줄이 본다 |

## 원칙 점검

- 적용 규칙: `workflow/spec-driven.md`와 하위 문서, `workflow/code-naming.md`, `workflow/ownership-design.md`(감시 상태는 계획마다의 감시 하나가, 게임 이벤트 구독은 `LossEvents` 하나가, 계획을 끝내는 것은 `Coordinator`가 가진다), `workflow/repository-content.md`, `git/commit-message.md`(`feat: [flight-plan/T02_04] #87 …`)
- 충돌: 없음
