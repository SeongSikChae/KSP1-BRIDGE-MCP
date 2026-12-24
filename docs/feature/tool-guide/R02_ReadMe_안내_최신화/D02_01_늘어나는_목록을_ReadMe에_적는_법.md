---
상태: 유효
---

# D02_01 늘어나는 목록을 ReadMe에 적는 법

## 상황

`ReadMe.md`는 `check_ship`의 구조 경고를 종류의 수로 적고, 계획 종료 사유를 표로 적는다. 둘 다 기능이 늘 때 함께 늘어나는 목록이라, 기능이 더해진 뒤 `ReadMe.md`가 지금 동작과 달라졌다. 이런 목록을 `ReadMe.md`에 어떻게 적을지 정해야 했다. 관련 항목: `R02-R1`, `R02-R7`, `R02-R8`.

## 전제

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| `check_ship`이 내는 경고 종류는 11가지다: `no_separation`, `fuel_blocked`, `no_engine_fuel`, `com_offset`, `no_control`, `low_launch_twr`, `booster_launch_twr`, `leftover_fuel`, `no_parachute`, `col_ahead_of_com`, `no_lift_surface` | `src/KspBridge.Mod.Modules.Check/Checks.cs`에서 `Warning("`를 검색한 결과(386~562행) | 실행 |
| `list_check_fields`는 이 11가지 경고의 이름과 뜻을 돌려준다 | `src/KspBridge.Server.Modules.Check/CheckFieldItems.cs` 64~84행; `R01-R10` | 읽음 |
| `list_plan_fields`는 계획 종료 사유의 이름과 뜻을 돌려주며, `ReadMe.md` 종료 사유 표에 없는 `completed`·`planner_abort`·`step_failed`·`timeout`·`reload`·`vessel_change`·`docked`·`scene_change`·`new_flight`도 담는다 | `src/KspBridge.Server.Modules.Core/PlanFieldItems.cs` 28~43행; `R01-R7` | 읽음 |

## 결정

- 늘어나는 목록은 `ReadMe.md`에 다 적지 않고 조회 도구를 가리킨다. 사용자가 고름(2026-12-25)
- 구조 경고: 종류의 수를 빼고 종류를 볼 조회 도구를 적는다(`R02-R1`).
- 종료 사유: 종료 사유 표에는 `docked`만 더하고(`R02-R7`), 나머지는 조회 도구를 가리킨다(`R02-R8`).

## 이유

- 없음

## 버린 안

- `ReadMe.md`에 다 적기: 구조 경고의 수를 지금 수로 고치고, 종료 사유 표에 종료 사유를 모두 적는 안.

## 경위

- 없음

## 코드

- `ReadMe.md` 도구 표의 `check_ship` 줄, 종료 사유 표와 그 앞뒤 문장
