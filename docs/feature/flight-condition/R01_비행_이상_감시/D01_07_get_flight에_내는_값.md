---
상태: 유효
---

# D01_07 `get_flight`에 내는 값

## 상황

감시가 보는 값의 지금 값을 `get_flight`에 어떻게 낼지(기본 응답인지 `include`인지, 무엇을 낼지), 레일 위에서 무엇을 낼지 정해야 했다. 관련 항목: `R01-R23`, `C01-I5`.

## 전제

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| 지금 `get_flight` 기본 응답에는 부품 온도·각속도·받음각·동압이 없고, `include`로 요청한 항목만 더 준다 | docs/features/flight-observation.md R2·R5 | 읽음 |
| `get_flight`의 `time_warp.on_rails`는 기체가 물리 계산에서 빠졌는지를 보인다 | MCP `list_flight_fields`(2026-12-09) | 실행 |

## 결정

- 기본 응답에 작은 요약(가장 높은 온도 비율과 그 부품 이름, 각속도 크기 하나, 받음각)을 낸다. 받음각 판정의 적용 조건에 동압을 쓰므로 동압도 함께 낸다. 부품별 온도 표와 이력은 내지 않는다. 받음각이 없으면 `null`이다(`R01-R23`, `C01-I5`).
- 레일 위에서는 다섯 값을 모두 `null`로 둔다(`C01-I5`). 레일 위 값은 재지 않았다.

## 이유

- 없음

## 버린 안

- `include`에 새 항목을 더해 요청할 때만 주는 안.
- 레일 위에서도 동압은 게임 값을 그대로 내는 안.

## 경위

- 없음

## 코드

- `src/KspBridge.Mod.Modules.Flight/FlightReport.cs`(`FlightReport.Condition`): 기본 응답의 `condition`, 레일 위의 `null`
- `src/KspBridge.Mod.Modules.Flight/FlightSnapshot.cs`(`FlightSnapshot.TakeBasic`, `FlightSnapshot.ReadTemperatures`): 값 읽기
