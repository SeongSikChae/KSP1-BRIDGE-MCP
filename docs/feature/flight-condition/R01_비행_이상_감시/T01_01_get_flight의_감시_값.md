---
출처: R01-R1, R01-R23, C01-I5, D01_04, D01_07, D01_08
상태: 끝남
태스크 검토: 끝남(5회차, 2026-12-09)
구현 후 검토: 끝남(1회차, 2026-12-09)
---

# T01_01 `get_flight`의 감시 값

이 태스크가 하는 일: 부품 온도 비율(`R01-R1`), 각속도 크기, 받음각, 동압을 셈하는 순수 함수를 flight Mod 모듈에 두고, `get_flight` 기본 응답에 묶음 `condition`(`C01-I5`)을 더한다(`R01-R23`). 감시 판정·이벤트·중단은 `T01_02`가, 조회 도구 `list_flight_fields`의 항목은 `T01_03`이 한다. 하지 않는 것은 `R01` "범위 밖"에 있다.

이 태스크가 없으면: Planner는 계획이 없을 때 기체의 온도·회전·받음각을 볼 수 없고, `T01_02`의 감시가 `get_flight`와 같은 정의로 값을 셀 공통 함수가 없다.

## 읽을 것

- 요구사항: `R01-R1`, `R01-R23`
- 수용 기준: `R01-A1`, `R01-A2`, `R01-A33`, `R01-A34`, `R01-A35`(`R01-A3`은 감시 이벤트도 보므로 `T01_02`가 판정한다)
- 결정: `D01_04`, `D01_07`, `D01_08`("결정" 절의 `max_temp_part` 줄)
- 계약: `C01-I5`
- `R01` "용어"(레일 위, 온도 비율, 각속도 크기, 받음각, 동압)

## 고칠 파일

코드를 읽어 확인한 지금 상태(바꿀 곳을 찾으려고 읽은 것이며 근거가 아니다):

- `FlightModule.Get`이 `FlightReport.Build(FlightSnapshot.Take(vessel), include)`를 돌려준다. `Build`는 순수 함수이고 `FlightData`만 읽는다.
- `FlightSnapshot.TakeBasic`은 부품마다 목록을 만들지 않는 값만 읽어 다른 모듈도 매 물리 프레임 부른다(`WaitUntilStep`, `GameWarp`). 부품을 도는 값은 `Take`의 `AddPartLists`가 채운다.
- `time_warp.on_rails`는 `FlightSnapshot.Warp`의 `OnRails = v.packed`다. `thrust_kn`은 `ModuleEngines.finalThrust`의 합이다.
- `ascend`는 받음각을 기수(`ReferenceTransform.up`)와 지표 속도(`srf_velocity`) 사이의 각으로, 지표 속도가 `AoaLimit.MinSpeed`(1 m/s)보다 작으면 없는 값으로 센다(`src/KspBridge.Mod.Modules.Ascent/AscendLogic.cs` 112행, `AoaLimit.AngleDeg`). 동압은 `Vessel.dynamicPressurekPa`다(`AscentReader`).
- `FlightReportTests.DefaultKeys`가 기본 응답의 키 집합을 그대로 비교한다. `condition`을 더하면 이 배열도 바꿔야 그 시험이 통과한다.

| 파일 | 바꾸는 것 |
| --- | --- |
| `src/KspBridge.Mod.Modules.Flight/VesselCondition.cs` | 새로 만듦: 온도 비율·가장 높은 온도 비율·각속도 크기·받음각을 셈하는 순수 함수(단계 1) |
| `src/KspBridge.Mod.Modules.Flight/FlightData.cs` | `FlightData`에 감시 값 다섯 필드를 더함(단계 2) |
| `src/KspBridge.Mod.Modules.Flight/FlightSnapshot.cs` | `TakeBasic`이 각속도 크기·받음각·동압을, `AddPartLists`가 가장 높은 온도 비율과 그 부품을 채움(단계 2) |
| `src/KspBridge.Mod.Modules.Flight/FlightReport.cs` | 기본 응답에 `condition`을 더함(단계 3) |
| `tests/KspBridge.Mod.Modules.Flight.Tests/VesselConditionTests.cs` | 새로 만듦: 단계 1의 시험 |
| `tests/KspBridge.Mod.Modules.Flight.Tests/FlightReportTests.cs` | `DefaultKeys`에 `condition`을 더하고 단계 3의 시험을 더함 |
| `docs/feature/flight-condition/R01_비행_이상_감시/R01_비행_이상_감시.md` | 검증 뒤: 통과한 `R01-A1`·`R01-A2`·`R01-A33`~`R01-A35`의 "최신 검증", 수용 기준이 모두 통과한 `R01-R23`의 상태(`R01-R1`은 `R01-A3`이 `T01_02`에 있으므로 그대로 둔다), "파일" 절에 위 소스 파일 넷, 번호 대장(`T01_01` 끝남) |
| `docs/feature/flight-condition/R01_비행_이상_감시/C01_계약.md` | 검증 뒤: `C01-I5`의 "코드" 칸(상태는 `R01-R24`가 반영될 때 `T01_03`이 바꾼다) |
| `docs/feature/flight-condition/R01_비행_이상_감시/D01_04_과열_판정.md`, `D01_07_get_flight에_내는_값.md` | 검증 뒤: "코드" 칸(`VesselCondition`, `FlightReport`) |
| `docs/feature/flight-condition/R01_비행_이상_감시/V01_01_get_flight의_감시_값.html` | 새로 만듦: 검증 결과 |

## 할 일

### 단계 1: 순수 함수(`R01-R1`, `C01-I5`, `D01_04`, `D01_08`)

`VesselCondition.cs`에 다음을 둔다. 게임 형식(`Part`, `Vessel`, `Vector3`)을 받지 않고 숫자와 `Vec`만 받는다.

1. `public readonly struct TemperatureRatio`: `double Value`, `bool Skin`(표면 비율이 정했으면 참).
2. `public static TemperatureRatio? Ratio(double temperature, double maxTemp, double skinTemperature, double skinMaxTemp)`: `maxTemp > 0`이면 내부 비율 `temperature / maxTemp`, `skinMaxTemp > 0`이면 표면 비율 `skinTemperature / skinMaxTemp`를 셈한다. 둘 다 없으면 `null`. 하나만 있으면 그 비율과 그 쪽. 둘 다 있으면 큰 값이고, 같으면 내부(`Skin` 거짓)다(`C01-I2` `side`, `D01_08`). 값은 반올림하지 않는다.
3. `public readonly struct PartTemperatures`: `uint Id`(게임 `Part.persistentId`), `string Name`(부품 내부 이름 `partInfo.name`), `double Temperature`, `double MaxTemp`, `double SkinTemperature`, `double SkinMaxTemp`, 그리고 2번 함수로 셈한 `TemperatureRatio? Ratio` 속성. `T01_02`의 감시도 부품마다 이 값을 쓴다. `part_id`(`C01-I2`)에 `persistentId`를 쓰는 이유: 게임이 부품을 시작할 때 다른 부품이 쓰는 값이면 새 값으로 바꿔 한 게임 안에서 겹치지 않는다(디컴파일 `Part` 시작 처리의 `FlightGlobals.CheckPartpersistentId`, 작업 문서 폴더 `diag-task.md` 4절). `C01-I2`가 어떤 게임 값을 쓸지를 태스크에서 정하게 했다.
4. `public static PartTemperatures? Hottest(IReadOnlyList<PartTemperatures> parts)`: `Ratio`가 있는 부품 가운데 비율이 가장 큰 부품. 그런 부품이 없으면 `null`. 같은 비율이 여럿이면 어느 것이든 된다(`C01-I5`, `D01_08`).
5. `public static double AngularRateDps(Vec angularVelocityRadPerS)`: 크기를 °/s로(× 180 / π).
6. `public static double? AngleOfAttackDeg(Vec nose, Vec surfaceVelocity)`: `surfaceVelocity.Length < 1`이면 `null`, 아니면 두 벡터 사이의 각(°, 0~180). `AoaLimit.AngleDeg`와 같은 식(내적을 −1~1로 자른 `acos`)으로 쓴다. Ascent 모듈은 참조하지 않는다.
7. 새 주석은 코드만 보고 알기 어려운 이유만 쓴다(`workflow/code-naming.md`).

`VesselConditionTests`에 시험을 둔다.

- `Ratio_IsTheLargerOfInternalAndSkin`(`R01-A1`): (가) 600/1200, 1000/2400 → 0.5, 내부. (나) 300/1200, 1800/2400 → 0.75, 표면. (다) 600/1200, 1200/2400 → 0.5, 내부(같으면 내부).
- `Ratio_LeavesOutTheSideWithoutALimit`(`R01-A2`): (가) `maxTemp` 0, `temperature` 5000, 표면 1800/2400 → 0.75, 표면. (나) 600/1200, `skinMaxTemp` −1, `skinTemperature` 9000 → 0.5, 내부.
- `Ratio_IsMissingWhenNoLimitIsAboveZero`(`R01-A3`의 비율 부분): (0, 0), (−1, −1), (0, −1) 한계 조합 → `null`.
- `Hottest_PicksTheLargestRatio`(`R01-A33`): 부품 셋(내부 360/1200 = 0.30 `a`, 744/1200 = 0.62 `b`, 492/1200 = 0.41 `c`, 표면 한계는 −1) → `b`, 비율 0.62(허용 오차 1e-12). 빈 목록 → `null`.
- `Hottest_SkipsPartsWithoutARatio`(`R01-A3`의 `get_flight` 부분): 위 셋에 두 한계가 모두 0인 부품 `d`(온도 99999, 표면 온도 99999)를 더해도 → `b`. `d` 하나뿐인 목록 → `null`.
- `AngularRate_IsTheMagnitudeInDegreesPerSecond`: `Vec(0, π/2, 0)` → 90, `Vec(3, 0, 4)` → 286.4788975654116(허용 오차 1e-9).
- `AngleOfAttack_IsMissingBelow1MetrePerSecond`(`R01-A34`): 기수 `Vec(0,1,0)`, 지표 속도 `Vec(0, 0.999, 0)` → `null`, `Vec(0, 1, 0)` → 0, `Vec(1, 1, 0)`(길이 √2) → 45(허용 오차 1e-9).

확인: `dotnet test tests/KspBridge.Mod.Modules.Flight.Tests --filter "FullyQualifiedName~VesselConditionTests"`가 끝 코드 0이고 위 7건이 통과한다.

### 단계 2: 읽기(`R01-R23`, `C01-I5`, `D01_07`)

1. `FlightData`에 `public double AngularRateDps`, `public double? AoaDeg`, `public double QKpa`, `public double? MaxTempRatio`, `public string MaxTempPart`를 더한다.
2. `TakeBasic`: `AngularRateDps = VesselCondition.AngularRateDps(V(v.angularVelocity))`, `AoaDeg = VesselCondition.AngleOfAttackDeg(Nose와 같은 벡터, V(v.srf_velocity))`, `QKpa = v.dynamicPressurekPa`. 기수는 `Nose`와 같은 `ReferenceTransform.up`이다. 게임의 `ReferenceTransform`은 기준 부품이 없으면 기체 자신의 transform을 돌려주므로(디컴파일 `Vessel.ReferenceTransform`) 살아 있는 기체에서 `null`이 아니다. 받음각이 없는 경우를 더 만들지 않는다.
3. `FlightSnapshot`에 `public static void ReadTemperatures(Vessel v, List<PartTemperatures> into)`를 두어, `into`를 비운 뒤 `v.parts`의 `null`이 아닌 부품마다 `PartTemperatures`(`p.persistentId`, `p.partInfo != null ? p.partInfo.name : null`, `p.temperature`, `p.maxTemp`, `p.skinTemperature`, `p.skinMaxTemp`)를 더한다. `T01_02`의 감시가 매 물리 프레임 같은 목록을 다시 쓰도록 목록은 부르는 쪽이 넘긴다. `Take`는 새 목록으로 이것을 부르고 `VesselCondition.Hottest`로 `MaxTempRatio`(`Ratio.Value`)·`MaxTempPart`(`Name`)를 채운다. `TakeBasic`만 부른 `FlightData`에서는 두 값이 `null`이다(`wait_until`·`warp`는 `condition`을 읽지 않는다).

확인: `dotnet build KspBridge.slnx`가 경고 0, 오류 0.

### 단계 3: `condition`(`R01-R23`, `C01-I5`, `D01_07`)

1. `Build`의 기본 응답에 `["condition"]`을 더한다. `d.Warp.OnRails`가 참이면 다섯 필드 `max_temp_ratio`, `max_temp_part`, `angular_rate_dps`, `aoa_deg`, `q_kpa`가 모두 `null`이다. 아니면 `MaxTempRatio`, `MaxTempRatio`가 `null`이면 `null`인 `MaxTempPart`, `AngularRateDps`, `AoaDeg`, `QKpa`다. `include`와 상관없이 늘 넣는다.
2. `FlightReportTests`:
   - `DefaultKeys`에 `"condition"`을 더한다(`DefaultAnswer_HasTheSummaryKeysOnly`).
   - `Condition_HasItsFiveFields`(`R01-A33`): `Pad()`에 `MaxTempRatio` 0.62, `MaxTempPart` `"b"`, `AngularRateDps` 12.5, `AoaDeg` 3.0, `QKpa` 1.5, `Warp.OnRails` 거짓 → `condition`의 키가 정확히 다섯이고 값이 그대로다.
   - `Condition_IsAllNullOnRails`(`R01-A34`): 위와 같고 `Warp.OnRails` 참 → 다섯 값 모두 `null`.
   - `Condition_KeepsTheOtherValuesWithoutAngleOfAttack`(`R01-A34`): `OnRails` 거짓, `AoaDeg` `null` → `aoa_deg`만 `null`이고 나머지는 값.
   - `Condition_PartIsNullWithoutARatio`: `MaxTempRatio` `null`, `MaxTempPart` `"b"` → 둘 다 `null`.

확인: `dotnet test tests/KspBridge.Mod.Modules.Flight.Tests`가 끝 코드 0(시작할 때 39건 + 단계 1의 7건 + 단계 3의 4건 = 50건). 이어서 `dotnet test KspBridge.slnx`가 끝 코드 0(이 문서를 쓸 때 13개 시험 프로젝트 970건 + 11건).

### 단계 4: 게시와 게임 확인, 문서 맞춤

1. `get_status`로 `mod.ok`가 참이고 실행 중인 계획이 없는지 본다. 계획이 있으면(다른 사람의 비행일 수 있다) 게시하지 않고 멈춰 사용자에게 묻는다.
2. `dotnet publish src/KspBridge.Mod.Core`(Mod 모듈 전체). 게시는 실행 중인 계획을 `reload`로 끝낸다(`ReadMe.md` 구조 절).
3. `get_status`로 Mod 세대(`mod.data.generation.n`)가 늘고 `last_error`가 `null`, `ready`가 참인지 본다.
4. 아래 검증 방법 표대로 확인하고, "고칠 파일"의 문서를 맞춘다.

확인: 검증 보고서 `V01_01`에 `R01-A1`, `R01-A2`, `R01-A33`~`R01-A35`마다 판정이 있다.

## 위험

- 장면 로드 직후 도구가 실패하면 다시 부르거나 우회하지 않고 Mod의 준비 상태 결함으로 보고한다.
- `debug_set_orbit` 직후 기체가 아직 레일 위일 수 있다(`on_rails` 참). `R01-A34`의 레일 아님 쪽은 `on_rails`가 거짓인 응답에서만 본다.
- `Vessel.angularVelocity`는 기체 기준 좌표의 rad/s다(`D01_05` 전제). 크기만 쓰므로 좌표계와 상관없다. 단위가 짐작과 다르면 `T01_02`의 구르기 비행(각속도 300~600°/s로 계측됨, `D01_05` 전제)에서 `tumble_warning`의 `angular_rate_dps`가 그 범위와 크게 달라 알아챈다.
- `T01_02`·`T01_03`이 끝나기 전까지 `list_flight_fields`에는 `condition` 항목이 없다(tool-guide/`R01-R8`의 목록과 잠시 어긋남). 세 태스크를 모두 끝낸 뒤 push한다.

## 검증 방법

명령은 PowerShell로 저장소 루트에서 실행한다. 게임 확인은 실제 `mcp__kspbridge__*` 호출로 하며 화면 캡처나 키 입력을 쓰지 않는다. 장면을 바꾸기 전에는 늘 `get_status`로 다른 비행·실행 중인 계획이 없는지 보고, 있으면 멈춰 묻는다.

게임 공통 전제: 단계 4의 게시를 마치고 `get_status`가 `mod.ok` 참, 새 세대, `ready` 참. KSP가 떠 있지 않으면 게임 확인 기준은 미확인으로 두고 사용자에게 KSP를 띄워 달라고 알린다.

시험 기체는 무인 탐사 코어 기체 `sdd-hammer-orbiter-80`(세이브 VAB, 16부품)이다. 없으면 게임 확인 기준을 미확인으로 두고 멈춰 묻는다.

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R01-A1` | 단위 테스트 | `VesselConditionTests#Ratio_IsTheLargerOfInternalAndSkin` | 없음 | `dotnet test tests/KspBridge.Mod.Modules.Flight.Tests --filter "FullyQualifiedName~VesselConditionTests"` | 통과. (가) 0.5 내부, (나) 0.75 표면, (다) 0.5 내부 |
| `R01-A2` | 단위 테스트 | `VesselConditionTests#Ratio_LeavesOutTheSideWithoutALimit` | 없음 | 위와 같은 명령 | 통과. (가) 0.75 표면(내부 온도 5000은 들지 않음), (나) 0.5 내부 |
| `R01-A33` | 단위 테스트 + 직접 호출(MCP, 게임) | `VesselConditionTests#Hottest_PicksTheLargestRatio`, `FlightReportTests#Condition_HasItsFiveFields`, `DefaultAnswer_HasTheSummaryKeysOnly`; `get_flight` | 게임 공통 전제 | 1. `dotnet test tests/KspBridge.Mod.Modules.Flight.Tests`. 2. `get_status`로 실행 중 계획이 없음을 본다. 3. `debug_launch`(`craft` `sdd-hammer-orbiter-80`, `facility` `VAB`) → `wait_ready`. 4. `debug_set_orbit`(`apoapsis_m` 120000, `periapsis_m` 90000). 5. `get_flight`를 `time_warp.on_rails`가 거짓일 때까지 부른다(최대 5번, 그래도 참이면 미확인으로 두고 멈춰 묻는다). 6. 그 응답의 `condition`을 읽는다 | 1: 통과. 6: `condition`의 키가 `max_temp_ratio`, `max_temp_part`, `angular_rate_dps`, `aoa_deg`, `q_kpa` 다섯뿐이다. `max_temp_ratio`는 0보다 큰 수, `max_temp_part`는 빈 문자열이 아닌 문자열, `angular_rate_dps`는 0 이상의 수, `aoa_deg`는 수(궤도 속력이 1 m/s 이상), `q_kpa`는 0(대기 밖). 값은 보고서에 적는다 |
| `R01-A34` | 단위 테스트 + 직접 호출(MCP, 게임) | `FlightReportTests#Condition_IsAllNullOnRails`, `#Condition_KeepsTheOtherValuesWithoutAngleOfAttack`, `VesselConditionTests#AngleOfAttack_IsMissingBelow1MetrePerSecond`; `submit_plan`, `get_flight`, `get_plan` | `R01-A33`의 6번까지 마친 궤도 기체 | 1. 위와 같은 `dotnet test`. 2. `submit_plan`: `{"steps":[{"type":"warp","params":{"seconds":3000}}]}`. 3. 10~20초 간격으로 `get_flight`를 불러 `time_warp.on_rails`가 참인 응답을 하나 얻는다(계획이 끝날 때까지 못 얻으면 미확인). 4. `get_plan`으로 계획이 `completed`로 끝난 것을 본 뒤 `get_flight`를 부른다 | 1: 통과. 3: `on_rails` 참인 응답의 `condition` 다섯 값이 모두 `null`. 4: `on_rails` 거짓이고 다섯 값이 모두 `null`이 아니다. 지표 속력 1 m/s 미만의 `aoa_deg` `null`은 단위 테스트로만 본다(발사대 위 기체도 지구 자전으로 지표 속력이 0이 아닐 수 있어 게임에서 조건을 만들지 않는다) |
| `R01-A35` | 직접 호출(MCP, 게임) | `get_status`, `get_flight` | `R01-A34`를 마친 상태 | 1. `get_status`로 `plan`이 실행 중이 아님(`state`가 `running`·`pending`이 아님)을 본다. 2. `get_flight` | 2: 기본 응답에 `condition`이 있고 다섯 키가 있다 |

- 끝난 뒤 장면과 기체는 그대로 둔다. 보고서 "환경과 남긴 것"에 게시 전후의 Mod 세대와 남은 기체·궤도를 적는다.

## 원칙 점검

- 적용 규칙:
  - Bizadm MCP rule `workflow/spec-driven.md`와 하위 문서: 승인된 `R01-R1`·`R01-R23`·`C01-I5`만 구현하고, 수용 기준을 새로 만들지 않으며, 검증은 이 표대로 한다.
  - `workflow/code-naming.md`: 새 식별자(시험 메서드 포함)는 영어로 짓고, 규칙·절차를 이유로 드는 주석을 쓰지 않는다.
  - `workflow/ownership-design.md`: 셈은 상태가 없는 순수 함수로 두고 결과는 `readonly struct`로 돌려준다. 부품 반복문에서는 지역 변수로 세고 끝에 한 번 넣는다. 없는 값은 `double?`·`TemperatureRatio?`로 드러낸다. 이 저장소의 Mod 프로젝트는 `Nullable`을 끄고 있어(`Condition` csproj 등) 참조 형식의 없음은 타입에 드러나지 않는다. 기존 설정을 따른다.
  - `workflow/repository-content.md`: 문서·코드·보고서에 이 PC의 경로와 사용자 이름을 쓰지 않는다.
  - `git/commit-message.md`, `git/github-issue.md`: 커밋 제목은 `<type>: [flight-condition/T01_01] #51 <subject>`이고, 커밋에는 이 태스크만 담으며 사용자 승인 뒤에 한다.
  - `shell/powershell-windows.md`: 명령은 PowerShell로 실행한다.
  - 전역 사용자 규칙 `mcp-verification.md`: 게임 확인은 실제 `mcp__kspbridge__*` 호출로 하고 보고서에 기준마다 검증 경로를 적는다.
  - 전역 사용자 규칙 `explain-need.md`·`language-preference.md`: 검증 줄은 수용 기준 하나씩이고, 문서와 보고는 한국어, 코드는 영어다.
  - 이 저장소 작업의 메모 규칙: 장면 전환 전 `get_status`, 무인 시험 기체, 궤도는 `debug_set_orbit`으로 가장 단순한 상태에서 시작, 확인은 MCP 응답으로만, 짧은 시간 창 안에서 판정하지 않고 끝난 뒤 읽음, 장면 로드 직후 실패는 Mod 결함으로 봄.
- 충돌: 없음.
