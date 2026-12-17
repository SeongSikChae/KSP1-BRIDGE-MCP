---
상태: 유효
---

# D01_02 CommNet이 꺼진 게임

## 상황

게임 난이도 설정에서 CommNet을 끈 게임에서 `comm`이 무엇을 줄지 정해야 했다. 관련 항목: `R01-R3`, `C01-I1`.

사용자에게 보인 선택지(2026-12-16): A "꺼짐 표시와 나머지 값 null"(게임 설정 `EnableCommNet`을 읽어 꺼졌으면 연결 값을 주지 않음), B "게임 값 그대로"(꺼진 게임에서 게임이 주는 연결 값이 무엇인지는 이 게임 설정에서 시험할 수 없음).

CommNet이 켜진 게임에서도 활성 기체에 통신 연결 객체가 없는 경우(전제 3)에 `comm`이 무엇을 줄지 정해야 했다(스펙 검토 1회차 지적).

사용자에게 보인 선택지(2026-12-16): A "꺼짐과 같게 null"(`enabled`만 참이고 나머지는 `null`), B "연결 안 됨으로 표시"(`connected`·`connected_home` 거짓, `path` 빈 배열, `signal_strength` `null`, `control_level`은 게임이 부품으로 계산한 값).

## 전제

게임 코드 줄 번호는 게임 `Assembly-CSharp.dll`을 `ilspycmd -p`로 디컴파일한 형식별 파일 기준이다.

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| 1. CommNet 켜짐은 게임 난이도 설정 `EnableCommNet`이다 | 게임 `CommNet/CommNetScenario.cs` `CommNetEnabled` 51~72 | 읽음 |
| 2. CommNet이 꺼졌거나 통신 연결 객체가 없으면 기체 제어 수준은 통신 연결 객체가 아니라 부품의 제어 원천(`Part.isControlSource`)으로 정해진다 | 게임 `Vessel.cs` `GetControlLevel` 2769~2860(2813 연결 객체 확인) | 읽음 |
| 3. `CommNetVessel.OnAwake`는 기체 종류와 상관없이 `Vessel.Connection`에 자신을 넣는다. `CommNetVessel.OnStart`는 그때 기체 종류가 `Flag`, `Debris`·`SpaceObject`·`Unknown`, `DeployedSciencePart`이면 모듈을 지우고 `Vessel.Connection`을 `null`로 두며, 그 밖의 종류이면 `Vessel.Connection`에 자신을 넣는다 | 게임 `CommNet/CommNetVessel.cs` `OnAwake` 101~121(118), `OnStart` 123~202(157, 199~201), `VesselType.cs` 선언 순서 | 읽음 |

## 결정

- CommNet이 꺼졌으면 `comm`의 `enabled`를 거짓으로 주고 나머지 필드(`control_level` 포함)를 모두 `null`로 준다(A "꺼짐 표시와 나머지 값 null"). `R01-R3`이다.
- CommNet이 켜졌어도 활성 기체에 통신 연결 객체가 없으면 `enabled`를 참으로 주고 나머지 필드(`control_level` 포함)를 모두 `null`로 준다(A "꺼짐과 같게 null"). `R01-R3`이다. 사용자가 고름

## 이유

- 없음

## 버린 안

- 꺼진 게임 B "게임 값 그대로": CommNet이 꺼져 있어도 통신 연결 객체와 기체 제어 수준의 값을 그대로 준다.
- 연결 객체가 없을 때 B "연결 안 됨으로 표시": `null` 대신 `connected`·`connected_home`을 거짓, `path`를 빈 배열로 주고, `control_level`을 게임이 부품으로 계산한 값(`Vessel.CurrentControlLevel`)으로 준다. `signal_strength`는 `null`.

## 경위

- 없음

## 코드

- `src/KspBridge.Mod.Modules.Flight/CommSnapshot.cs` `CommSnapshot.Take`(`CommNetScenario.CommNetEnabled`와 `Vessel.Connection`을 읽음), `CommReport.cs` `CommReport.Build`(`Enabled`가 거짓이거나 `Connection`이 없을 때 다섯 필드를 `null`로 줌)
