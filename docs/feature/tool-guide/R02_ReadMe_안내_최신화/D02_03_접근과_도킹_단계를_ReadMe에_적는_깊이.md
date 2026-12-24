---
상태: 유효
---

# D02_03 접근과 도킹 단계를 ReadMe에 적는 깊이

## 상황

`ReadMe.md`에 계획 단계 `approach`와 `dock`이 없다. 두 단계를 얼마나 자세히 적을지, 두 단계를 쓰기까지의 순서나 조건을 적을지 정해야 했다. 관련 항목: `R02-R10`, `R02-R11`, `R02-R13`, `R02-R14`.

## 전제

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| 단계 `approach`는 주 엔진으로 목표 기체나 목표 도킹 포트 가까이 다가가 멈추고, 단계 `dock`은 RCS로 활성 기체의 도킹 포트를 목표 도킹 포트에 맞대어 결합한다 | `src/KspBridge.Mod.Modules.Docking/ApproachStep.cs` 26~42행, `src/KspBridge.Mod.Modules.Docking/DockStep.cs` 19~44행의 단계 설명; flight-rendezvous/`V03_01`, flight-rendezvous/`V03_03` | 읽음 |
| 두 단계의 매개변수는 `list_step_types`가 주는 단계 설명에 있다 | flight-rendezvous/`R03-R22` | 읽음 |
| 목표가 없으면 두 단계 모두 시작할 때 실패한다. `dock`은 목표가 도킹 포트가 아니어도 실패한다 | flight-rendezvous/`R03-R1`, flight-rendezvous/`R03-R9`; `src/KspBridge.Mod.Modules.Docking/ApproachStart.cs` 27~28행, `src/KspBridge.Mod.Modules.Docking/DockStart.cs` 47~50행 | 읽음 |
| `set_target`은 계획이 실행되는 동안 거절된다 | flight-rendezvous/`R01-R10`; `src/KspBridge.Server.Modules.Target/TargetTools.cs` 40~43행의 도구 설명 | 읽음 |
| 도킹 포트는 활성 기체에서 200 m 안에 있을 때만 목표로 정할 수 있고, 더 멀면 `set_target`이 거절된다. 기체는 거리와 상관없이 목표로 정할 수 있다 | flight-rendezvous/`R01` 용어 "지정할 수 있는 포트", flight-rendezvous/`R01-R7`; `src/KspBridge.Mod.Modules.Target/TargetCommands.cs` 15·134~136행, `src/KspBridge.Server.Modules.Target/TargetTools.cs` 37~40행의 도구 설명; flight-rendezvous/`V01_02`의 `R01-A6`·`R01-A10` 판정 | 읽음 |
| 포트가 200 m보다 멀면 먼저 그 기체를 목표로 `approach`를 하라는 것은 `dock`의 단계 설명에도 있다 | `src/KspBridge.Mod.Modules.Docking/DockStep.cs` 20~22행 | 읽음 |

## 결정

- 두 단계가 하는 일을 짧게 적고(`R02-R10`, `R02-R11`), 확인된 조건만 함께 적는다. 적는 조건은 목표를 먼저 정하는 것(`R02-R13`)과 도킹 포트를 목표로 정할 수 있는 거리(`R02-R14`)다. 사용자가 고름(2026-12-25)
- 떨어진 궤도에서 도킹까지의 전체 흐름은 적지 않는다. 사용자가 고름(2026-12-25)
- JSON 예와 매개변수 목록은 적지 않는다. 사용자가 고름(2026-12-25)

## 이유

- 없음

## 버린 안

- 게임에서 돌려 본 뒤 순서를 적기: 떨어진 두 궤도에서 도킹까지 게임에서 이어서 돌려 보고, 실제로 된 순서를 적는 안.
- 하는 일만 적기: 두 단계가 하는 일만 적고 순서도 조건도 적지 않는 안.
- 단계 표에 두 줄만: 단계 표에 `approach`와 `dock`이 하는 일을 한 줄씩 더하는 안.

## 경위

- 2026-12-25: 전체 순서를 적는 결정을 확인된 조건만 적는 결정으로 바꿈. 앞에서는 두 단계가 하는 일과 함께 목표 지정 → `intercept` 노드 → `closest` 노드 → `approach` → `dock`의 순서를 글로 적기로 했다. 바꾼 까닭: `docs` 아래 검증 보고서(`V*.html`)에서 이 순서를 이어서 돌린 기록을 찾지 못했고(`execute_node`·`node_executed`와 `intercept`·`closest`·`approach`가 함께 나오는 보고서를 검색), 이 순서에는 노드를 실행하는 것, 최근접 무렵까지 기다리는 것, 목표를 기체에서 포트로 바꾸는 것이 빠져 있었다.

## 코드

- `ReadMe.md` "도구" 절의 `랑데부·도킹 단계는`으로 시작하는 단락
