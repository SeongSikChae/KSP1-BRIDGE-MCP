---
상태: 유효
---

# D01_04 저장 가능 검사와 force

## 상황

비행 장면에서 `debug_fly_vessel`로 열 때 게임의 저장 가능 검사(대기 안, 가속 중, 지면 위 이동, 곧 추락, 사다리. 전제 4)를 할지 정해야 했다. 앞 작업에서 사용자는 `debug_switch_vessel`에 "기본은 게임 규칙, `force`로 강제" 안을 골랐다(`docs/specs/디버그-보강/` D004). 우주센터·Tracking Station 장면에는 활성 기체가 없다. 검사를 건너뛰어(`force`) 다시 열면, 대기 안을 날던 활성 기체는 다시 연 장면에서 활성 기체가 아닌 레일 위 기체가 되고, 전제 3의 조건이 맞으면(새 활성 기체에서 그 기체 자신의 pack 거리 밖이며 그 자리 기압이 1 kPa를 넘는 등) 게임이 그 기체를 파괴하고 승무원을 사망 처리한다. 검사를 통과해 `force` 없이 다시 열어도, 다시 연 장면에서 전제 3의 조건에 드는 다른 기체는 같은 일을 겪는다. 예를 들어 옛 활성 기체 가까이 있어 남아 있던 착륙하지 않은 대기 안 기체가 새 활성 기체에서 25 km 밖에 있는 경우, 그리고 지형 위 높이가 500 m 이상이라 검사를 통과한 `SUB_ORBITAL` 활성 기체를 두고 떠난 뒤 그 기체가 레일 위로 대기에 들어가는 경우다(전제 3·4). 관련 항목: `R01-R7`, `R01-R8`, `R01-R9`, `C01-I1`.

## 전제

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| 1. 게임의 비행 중 기체 전환은 강제 전환이 아니면 저장 가능 검사(`ClearToSave`)를 통과하지 못할 때와 소유하지 않은 기체일 때 거절하고, 강제 전환이면 두 검사를 모두 하지 않는다 | 게임 DLL `Assembly-CSharp.dll`(빌드 03190) 디컴파일(`ilspycmd`): `FlightGlobals.setActiveVessel` | 읽음 |
| 2. 저장 가능 검사와 그 이유 문장은 Mod에서 부를 수 있다 | 게임 DLL 디컴파일: `FlightGlobals.ClearToSave(bool)`, `FlightGlobals.GetNotClearToSaveStatusReason(ClearToSaveStatus, string)`(둘 다 공개 정적 함수) | 읽음 |
| 3. 저장에서 다시 연 비행 장면의 기체는 레일 위(`packed`)에 놓인다. 게임은 물리 프레임마다 다음이 모두 맞는 기체를 "was on-rails at … kPa pressure and was destroyed" 로그와 함께 파괴하고 승무원을 사망 처리한다: `FlightGlobals.ready`가 참(활성 기체가 있을 때 `FlightGlobals.FixedUpdate`에서 참이 되고, 활성 기체가 없으면 참이 되지 않음), 레일 위, 활성 기체가 아님, `FlightGlobals.overrideOrbit`가 거짓(장면 시작 때 참이 되고 1초 뒤 풀림), 착륙·착수가 아님, 그 자리 기압이 1.0 kPa 초과, 그리고 비행 장면에 활성 기체가 있으면 활성 기체와의 거리가 그 기체 자신의 상황(`BestSituation`)별 pack 거리 이상. 기압이 0보다 큰 곳을 나는 기체의 상황은 `FLYING`이고, `FLYING`의 pack 거리는 코드 기본값과 지금 설치 값 모두 25000 m다 | 게임 DLL 디컴파일: `Vessel.CheckKill`(6863행, 조건이 맞으면 `MurderCrew()`·`Die()`), `VesselPrecalculate.cs` 270행(`MainPhysics(doKillChecks: true)`)·468행(`vessel.CheckKill()`), `ProtoVessel.cs` 2610행(`vesselRef.packed = true`), `FlightGlobals.cs` 22행(`static bool ready`)·2009-2044행(`FixedUpdate`)·1924-1925행·1951-1952행(`overrideOrbit = true`, `Invoke("disableOverride", 1f)`)·3299-3302행, `Vessel.cs` 8408행 부근(기압이 0보다 크면 `Situations.FLYING`), `VesselRanges.cs` 136행(`flying` pack 25000); `F:\SteamLibrary\steamapps\common\Kerbal Space Program\Physics.cfg` 357-363행(`flying` `pack = 25000`) | 읽음 |
| 4. 저장 가능 검사(`FlightGlobals.ClearToSave`)가 돌려주는 값은 `CLEAR`, `NOT_WHILE_ON_A_LADDER`, `NOT_WHILE_ABOUT_TO_CRASH`, `NOT_IN_ATMOSPHERE`, `NOT_UNDER_ACCELERATION`, `NOT_WHILE_MOVING_OVER_SURFACE`뿐이다. 활성 기체가 `DEAD`가 아니고 사다리 검사에 걸리지 않을 때, 상황이 `FLYING`이나 `SUB_ORBITAL`이고 지형 위 높이(`heightFromTerrain`)가 -1이 아니며 `QUICKSAVE_MINIMUM_ALTITUDE`(코드 기본값과 지금 설치 값 500. 0.5보다 작으면 0.5) 미만이면 `NOT_WHILE_ABOUT_TO_CRASH`다. 이 높이 검사에 걸리지 않은 `FLYING`은 `NOT_IN_ATMOSPHERE`이고, `SUB_ORBITAL`은 지형 위 높이가 그 값 이상일 때 이 높이 검사로는 막지 않는다 | 게임 DLL 디컴파일: `FlightGlobals.ClearToSave(bool)`(3691행~, `return` 3719·3766·3830·3859·3896·3934·3987·4002행, 사다리 3722-3766행, `SUB_ORBITAL`·`FLYING`의 `heightFromTerrain` 처리 3772-3834행, `FLYING` 처리 3837-3859행), `GameSettings.cs` 1381행; `F:\SteamLibrary\steamapps\common\Kerbal Space Program\settings.cfg` 286행 `QUICKSAVE_MINIMUM_ALTITUDE = 500`. `NOT_WHILE_THROTTLED_UP`은 `ClearToSaveStatus.cs` 9행 정의와 표시용 분기(`FlightGlobals.cs` 2619·4015행)에만 있다 | 읽음 |

## 결정

- 비행 장면에서는 저장 가능 검사를 하고, 통과하지 못하면 `bad_request`로 거절한다.
- 거절 메시지가 담는 것은 `R01-R8`에 적은 저장 가능 검사 결과의 이름으로 좁힌다. 게임이 주는 이유 문장은 요구로 약속하지 않는다(사용자 답, 받은 그대로: "B: 이름으로 좁힘", 2026-12-16).
- 입력 `force`(생략하면 거짓)가 참이면 저장 가능 검사만 건너뛴다. 소유 검사는 `force`와 상관없이 한다.
- 우주센터 장면에서는 검사가 없고 `force`는 영향이 없다.

## 이유

- 없음

## 버린 안

- 검사 없음: 언제나 연다.
- 요구는 게임의 이유 문장을 담는 것으로 두고, 수용 기준만 검사 결과의 이름으로 본다. 요구가 말하는 이유 문장은 어느 기준으로도 보지 않는다.
- 이유 문장을 보려고 궤도에서 엔진을 켜 가속 상태를 만드는 게임 시험을 되살린다.

## 경위

- 2026-12-15: 처음 고를 때(사용자 답, 받은 그대로: "A: 검사하고 force", 선택지 "A: 게임 전환처럼 검사하고 force로 건너뜀 (추천)") 보인 설명에는 검사 목록에 게임이 돌려주지 않는 "스로틀 올림"이 있었고, `force` 없이 검사를 통과해 열어도 다른 기체가 파괴되고 승무원이 사망 처리되는 경우(상황, 전제 3·4)가 빠져 있었다. 이를 바로잡아 다시 보인 뒤 사용자는 결정을 그대로 두었다(사용자 답, 받은 그대로: "A: 선택 유지", 선택지 "A: 선택 유지", 버린 안 "B: 다시 고름(검사 없음 포함)"). 결정은 바뀌지 않았다.
- 2026-12-16: 넷째 줄(그때는 셋째 줄)은 "우주센터·Tracking Station 장면에서는 검사가 없고 `force`는 영향이 없다."였다. 사용자가 간소화 안을 골라(사용자 답, 받은 그대로: "안 2: 핵심+안전장치", `D01_01`) 받는 장면에서 Tracking Station을 뺐다. 검사와 `force`(첫째·셋째 줄)는 남았고, 그 판정은 게임에서 상태를 만들지 않고 새 도구의 판정으로 본다(`R01-A11`, `R01-A12`).
- 2026-12-16: 첫째 줄은 "비행 장면에서는 저장 가능 검사를 하고, 통과하지 못하면 게임의 이유를 담아 `bad_request`로 거절한다."였다. `R01-A11`을 새 도구의 판정으로 보게 되면서, 게임 함수(`FlightGlobals.GetNotClearToSaveStatusReason`)가 주는 이유 문장은 그 방법으로 볼 수 없게 되었다. 이를 보이고 물은 뒤 사용자가 메시지를 검사 결과의 이름으로 좁히는 안을 골랐다(둘째 줄).

## 코드

- `src/KspBridge.Server.Modules.Debug/DebugTools.cs`: `debug_fly_vessel`의 `force` 입력
- `src/KspBridge.Mod.Modules.Debug/DebugModule.cs`: Mod 쪽 검사
- `src/KspBridge.Mod.Modules.Debug/FlyVesselCheck.cs`: 열기 판정
