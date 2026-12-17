---
출처: R01-R1, R01-R2, R01-R3, R01-R4, R01-R5, D01_01, D01_02, D01_03, C01-I1
상태: 끝남
태스크 검토: 끝남(2회차, 2026-12-16)
구현 후 검토: 끝남(4회차, 2026-12-17)
---

# T01_01 통신 상태 묶음 `comm`

이 태스크가 하는 일: MCP 도구 `get_flight`의 `include`에 항목 `comm`을 더한다(`C01-I1`). `include`에 `comm`이 있으면 응답에 활성 기체의 통신 상태 `comm`(`C01-I1`)을 넣고, 없으면 넣지 않는다(`R01-R1`, `R01-R2`). 꺼진 게임과 연결 객체가 없는 기체는 `R01-R3`·`D01_02`대로, 경로의 노드 이름은 `D01_03`대로 낸다. `list_flight_fields`에 새 필드 이름 10개와 뜻을 더하고(`R01-R4`, tool-guide `C01-I1`의 "바뀔 것"), `get_flight`의 `include` 매개변수 설명에 `comm`을 적는다(`R01-R5`).

이 태스크가 끝나면 Planner가 무인 기체의 연결 여부·신호 세기·제어 수준·중계 경로를 `get_flight` 한 번으로 읽을 수 있다. 부품 조회·실행·자원 전달(`flight-parts`)은 하지 않는다. tool-guide 이름 목록의 82개 이름 변경은 이 태스크가 한 곳에서만 한다(`flight-parts` 태스크는 `list_flight_fields`를 건드리지 않는다).

## 읽을 것

- 요구사항: `R01-R1`~`R01-R5`
- 수용 기준: `R01-A1`~`R01-A13`
- 결정: `D01_01`(`include` 항목으로 둠), `D01_02`(꺼진 게임과 연결 객체 없음), `D01_03`(노드 이름)
- 계약: `C01-I1`
- `R01` "전제" 표(게임 코드 읽음 결과 전부. 특히 제어 수준·제어 원천·`requireSignalForControl` 줄은 `R01-A2`·`R01-A13`의 시험 준비에 쓴다)
- tool-guide: `docs/feature/tool-guide/R01_도구_설명_기준과_목록_조회/C01_계약.md`의 "바뀔 것"(이름 10개를 더해 82개로) 줄과 `list_flight_fields` 이름 목록 줄, 같은 폴더 `R01`의 `R01-R8`·`R01-A10`(`get_flight` 도구 설명에는 `include` 선택지를 적지 않고 매개변수 설명에만 적는다)
- 게임 코드(`ilspycmd -p`로 디컴파일한 형식별 파일. `R01` 전제 표가 줄 번호를 적었다): `CommNet/CommNetScenario.cs`(`CommNetEnabled`), `CommNet/CommNetVessel.cs`(`IsConnected`·`IsConnectedHome`·`SignalStrength`·`ControlPath`), `CommNet/CommPath.cs`, `CommNet/CommLink.cs`, `CommNet/CommNode.cs`(`displayName`·`isHome`), `Vessel.cs`(`Connection`, `CurrentControlLevel`), `KSP.Localization/Localizer.cs`(`Format`)
- 같은 이슈의 다른 스펙 태스크: `flight-parts/R01_부품_동작과_상태/T01_01_부품_조회_도구.md`의 단계 4 1·2번, 확인 순서 0, 위험 8(게시, 시작 상태 확인, 도구 목록 갱신 절차를 이 태스크가 가리킨다. 그 가운데 `parts` 모듈과 `get_parts`에 관한 확인은 이 태스크가 하지 않는다)
- 기존 코드
  - `src/KspBridge.Mod.Modules.Flight/FlightReport.cs`: `FlightInclude`(Stages=1, Resources=2, Body=4), `ParseInclude`(모르는 항목은 `bad_request`, 메시지 "use stages, resources or body"), `Build`가 `include` 비트마다 응답 맨 위 필드를 더하는 방식
  - `src/KspBridge.Mod.Modules.Flight/FlightModule.cs`의 `Get`, `FlightData.cs`(public 필드 클래스. `Build`는 이 값만 읽는 순수 함수), `FlightSnapshot.cs`(`Take`와 물리 프레임마다 다른 모듈이 부르는 `TakeBasic`)
  - `src/KspBridge.Server.Modules.Flight/FlightTools.cs`의 `get_flight`(`include` 매개변수 설명), `FlightFieldItems.cs`(`All` 목록. 두 곳에 나오는 이름은 "Appears in two places" 식으로 한 항목에 쓴다)
  - 시험: `tests/KspBridge.Mod.Modules.Flight.Tests/FlightReportTests.cs`의 `ParseInclude_KnownNames_AndBadInput`, `Include_AddsOnlyTheAskedParts_AndKeepsTheSummary`

## 고칠 파일

- `src/KspBridge.Mod.Modules.Flight/CommFacts.cs`(새 파일): 게임을 부르지 않는 값 묶음. 이름·모양은 예다.
  - `CommFacts`: `Enabled`(CommNet 켜짐), 통신 연결 객체가 있을 때만 채우는 `Connection`(없으면 null).
  - `CommConnectionFacts`: `Connected`, `ConnectedHome`, `SignalStrength`, `ControlLevel`(문자열), `Path`(`CommLinkFacts` 목록).
  - `CommLinkFacts`: `From`, `To`, `ToHome`, `SignalStrength`.
- `src/KspBridge.Mod.Modules.Flight/CommReport.cs`(새 파일): `C01-I1`의 `comm` 값을 만드는 순수 함수 `Build(CommFacts)`. `Enabled`가 거짓이거나 `Connection`이 없으면 `R01-R3`대로, 있으면 `C01-I1`의 필드 표대로 채운다(`path` 줄과 빈 경로 포함).
- `src/KspBridge.Mod.Modules.Flight/CommSnapshot.cs`(새 파일): 게임과 닿는 부분 `Take(Vessel)`. `CommNet.CommNetScenario.CommNetEnabled`가 거짓이면 `Enabled=false`, `vessel.Connection`이 null이면 `Connection`을 비운다. 아니면 `IsConnected`, `IsConnectedHome`, `SignalStrength`, `vessel.CurrentControlLevel.ToString()`, `ControlPath`의 링크마다 `Localizer.Format(link.a.displayName)`·`Localizer.Format(link.b.displayName)`·`link.b.isHome`·`link.signalStrength`를 읽는다(`D01_03`). 경로는 게임이 놓은 순서(기체 쪽부터)대로 둔다. 물리 프레임마다 도는 `FlightSnapshot.TakeBasic`에는 넣지 않고 `get_flight`가 `comm`을 물었을 때만 부른다.
- `src/KspBridge.Mod.Modules.Flight/FlightData.cs`: 필드 `Comm`(`CommFacts`, 기본 null)을 더한다. `Build`의 매개변수는 바꾸지 않는다(`Condition`·시험의 기존 호출이 그대로 맞는다).
- `src/KspBridge.Mod.Modules.Flight/FlightReport.cs`: `FlightInclude.Comm = 8`, `IncludeComm = "comm"`, `ParseInclude`의 `comm` 분기, 오류 메시지의 선택지를 `stages, resources, body or comm`으로 고친다(`ParseInclude`의 두 메시지). `Build`가 `Comm` 비트가 있을 때 `answer["comm"] = CommReport.Build(d.Comm)`을 더한다. 비트가 없으면 넣지 않는다(`R01-R2`).
- `src/KspBridge.Mod.Modules.Flight/FlightModule.cs`: `Get`에서 `include`에 `Comm`이 있으면 `FlightSnapshot.Take(vessel)`로 받은 값에 `Comm = CommSnapshot.Take(vessel)`을 채운 뒤 `Build`에 넘긴다.
- `src/KspBridge.Server.Modules.Flight/FlightTools.cs`: `get_flight`의 `include` 매개변수 설명을 "Extra parts: any of stages, resources, body, comm"으로 고친다(`R01-R5`). `get_flight` 도구 설명에는 선택지를 적지 않는다(tool-guide `R01-A10`).
- `src/KspBridge.Server.Modules.Flight/FlightFieldItems.cs`: `comm`, `enabled`, `connected`, `connected_home`, `signal_strength`, `control_level`, `path`, `from`, `to`, `to_home` 10개 항목을 `body_info` 항목들 뒤에 더한다. 설명은 영어로, `C01-I1`의 뜻 그대로 쓰고 다음을 넣는다: `comm`은 `include`로 더하는 부분이고 CommNet이 꺼졌거나 연결 객체가 없으면 `enabled` 말고 모두 `null`; `signal_strength`는 두 곳(`comm` 맨 위와 `path` 줄)에 나오므로 "Appears in two places"로 쓴다; `from`·`to`는 게임이 링크를 글로 보일 때와 같게 지역화한 노드 이름. 이 10개는 기존 목록에 없는 이름이므로 전체 이름 수가 72개에서 82개가 된다(tool-guide `C01-I1` "바뀔 것").
- `tests/KspBridge.Mod.Modules.Flight.Tests/CommReportTests.cs`(새 파일)와 `FlightReportTests.cs`: 아래 "단위 시험"의 값을 본다.
- 검증 뒤 맞출 문서(단계 4): `R01_통신_상태.md`(요구사항 상태, 수용 기준 "최신 검증", "지금 동작"의 `comm` 문장, "파일" 절, 번호 대장 `T01_01` 줄), `C01_계약.md`의 "코드" 칸과 상태, `D01_01`~`D01_03`의 "코드" 절, tool-guide `C01_계약.md`(이름 목록의 `list_flight_fields` 줄에 이름 10개를 더하고 출력 설명에 그 근거가 이 영역 `C01-I1`에 있다고 적고, "바뀔 것" 줄을 반영 상태로 맞춘다), 검증 보고서 `V01_01_통신_상태_묶음_comm.html`. 번호 대장의 `T01_01` 줄은 이 태스크를 쓰며 먼저 더했다.

바꾸지 않는 것: `ReadMe.md` 도구 표(`R01` "범위 밖"), 비활성 기체의 통신, 신호 지연·플라스마 차단 같은 그 밖의 값, 기존 `get_flight` 필드의 이름·형·뜻.

## 할 일

### 단계 1: 순수 부분과 단위 시험(`R01-R1`~`R01-R3`, `D01_02`)

1. `CommFacts.cs`, `CommReport.cs`를 위 "고칠 파일"대로 쓰고, `FlightInclude.Comm`·`ParseInclude`·`Build`·`FlightData.Comm`을 고친다.
2. 시험을 더하고 고친다(이름은 하는 일을 말하는 영어 이름). 값은 아래 검증 방법의 "단위 시험" 줄과 같다.

확인: `dotnet test tests/KspBridge.Mod.Modules.Flight.Tests`가 통과한다(지금 50건. 새 시험과 기존 시험 모두).

### 단계 2: 게임과 닿는 읽기(`R01-R1`, `R01-R3`, `D01_03`)

1. `CommSnapshot.cs`를 위 "고칠 파일"대로 쓰고 `FlightModule.Get`에서 부른다.

확인: `dotnet build KspBridge.slnx`가 오류 0으로 끝난다.

### 단계 3: 서버 설명과 필드 목록(`R01-R4`, `R01-R5`)

1. `FlightTools.cs`의 `include` 매개변수 설명과 `FlightFieldItems.cs`의 10개 항목을 위 "고칠 파일"대로 쓴다.

확인: `dotnet build KspBridge.slnx`가 오류 0으로 끝난다. 설명의 실제 문구는 단계 4에서 MCP 클라이언트의 도구 목록과 `list_flight_fields` 호출로 확인한다.

### 단계 4: 게시와 게임 확인, 문서 맞춤

1. 시험과 게시, 게시 뒤 확인은 `flight-parts/T01_01` 단계 4의 1·2번과 같다(게시하는 서버 모듈은 `src/KspBridge.Server.Modules.Flight`). 단 `modules`에 `parts`가 있는지 보는 것은 하지 않는다(이 태스크는 새 Mod 모듈을 만들지 않고 `src/KspBridge.Mod.Modules.Flight`를 고친다). 이 태스크가 바꾼 것이 올라왔는지는 `list_flight_fields`에 `comm` 이름이 보이는 것(순서 7, `R01-A7`)과 `include` 매개변수 설명에 `comm`이 보이는 것(순서 8, `R01-A8`)으로 판정한다.
2. 아래 "게임 확인 순서"를 실제 `mcp__kspbridge__*` 호출로 한다.
3. 도구 설명과 매개변수 설명(`R01-A8`), 필드 목록(`R01-A7`)을 아래 검증 방법대로 읽는다.
4. 문서를 맞춘다(spec-driven 4절): 위 "고칠 파일"의 문서들.

확인: 검증 보고서 `V01_01`에 수용 기준마다 판정이 있다.

## 위험

1. 구현이 없어 `comm`은 돌려 보지 못했다. 아래 "게임 확인 순서"의 기대 값(특히 `path`의 줄 수, `to`의 글자)은 아직 실행하지 않았다(미확인). 기대와 다르면 응답 그대로 보고서에 적어 원인을 나눈다(spec-driven 3절 3번).
2. 게임 언어에 따라 지상국 노드 이름이 바뀐다(KSC는 사전 값 `Kerbin: KSC`가 언어마다 다르다). 시험은 `to`의 글자를 견주지 않고 `#autoLOC`로 시작하지 않는지(`R01-A9`)와 같은 응답의 `vessel`과 `path`의 첫 `from`이 같은지(`R01-A4`)만 본다.
3. 지금 게임(`saves/Test`)은 CommNet이 켜져 있어(`EnableCommNet = True`, `requireSignalForControl = True`) 꺼진 게임(`R01-A6`)은 이 세이브로 볼 수 없다. 설정을 바꾸려면 사용자가 게임에서 난이도 설정을 바꿔야 한다(MCP 도구에는 그것이 없다). 단위 시험이 꺼진 값의 모양을 본다. 실제 게임에서의 확인은 미확인으로 남긴다.
4. 중계 기체가 없어 경로는 지상국까지 링크 하나다. 링크가 하나면 신호 세기의 곱은 그 링크의 값 하나이고, "앞 링크의 `to`가 뒤 링크의 `from`과 같다"(`R01-A3`)는 볼 이웃이 없다. 이 둘은 단위 시험이 링크 여럿으로 값과 순서를 보는 데까지만 확인하고, 실제 중계 경로는 미확인으로 남긴다.
5. `R01-A10`(통신 연결 객체 없음)은 게임이 `Flag`, `Debris`·`SpaceObject`·`Unknown`, `DeployedSciencePart` 종류 기체에서만 `Vessel.Connection`을 null로 둔다(`D01_02` 전제 3). 아래 순서 5가 만드는 분리된 탱크가 `Debris`가 되는지, 그 기체로 `debug_switch_vessel`이 되는지는 해 보기 전에는 모른다. 안 되면 `R01-A10`은 미확인이고 이유(기체 종류 또는 전환 거절 메시지)를 보고서에 적는다.
6. 연결이 끊긴 기체(`R01-A12`, `R01-A13`)는 `debug_set_orbit`으로 지상국이 닿지 않는 궤도로 옮겨 만든다. 어느 고도에서 끊기는지는 모르므로 `comm.connected`가 거짓이 될 때까지 고도를 키운다. 그래도 끊기지 않거나 궤도를 만들 수 없으면 두 기준은 미확인이다. 이 호출은 게임 상태를 바꾸므로 확인 순서의 마지막에 한다.
7. 시험용 craft 파일은 세이브 `Test`의 `Ships/VAB`에 `sdd52-comm`이라는 이름으로 쓰고 확인이 끝나면 지운다(같은 이름의 `thumbs` 사진도 지운다). 기본 제공 craft와 기존 파일은 덮어쓰지 않는다. 확인이 끝나면 우주센터로 돌아온다.
8. 게시한 서버 도구의 설명이 MCP 클라이언트 목록에 늦게 보일 때의 처리는 `flight-parts/T01_01` 위험 8과 같다(`select:mcp__kspbridge__get_flight`).

## 검증 방법

### 게임 확인 순서

모두 실제 `mcp__kspbridge__*` 호출로 한다(직접 HTTP 호출로 대신하지 않는다). 장면을 바꾸는 호출(`editor_enter`, `editor_leave`, `debug_launch`, `debug_space_center`) 뒤에는 `wait_ready`로 준비를 기다린 뒤 다음 호출을 한다.

0. `flight-parts/T01_01` 순서 0 가운데 `get_status`로 시작 상태를 보는 것과 같게 본다. 그 순서의 `get_parts` 도구 확인은 하지 않는다(이 태스크는 새 도구를 만들지 않는다).
1. 시험 기체를 만든다(`saves/Test`에는 소유 기체와 craft가 없다). `editor_enter` VAB, `wait_ready`, `editor_new`, `editor_place_root` part=`probeCoreOcto_v2`(승무원을 태울 수 없는 탐사선 코어), `editor_attach_node` target=그 부품 target_node=`bottom` part=`Decoupler_1`, 이어 `editor_attach_node`로 그 분리기의 `bottom`에 `fuelTank`를 붙인다. `editor_save` name=`sdd52-comm`. (부품 이름은 게임 설치 폴더 `GameData/Squad/Parts`의 설정에서 읽은 내부 이름이다. 에디터가 부품을 받지 않으면 `editor_list_parts`로 이름을 찾아 바꾸고 보고서에 적는다.) `editor_leave`, `wait_ready`.
2. `debug_launch` craft=`sdd52-comm` facility=`VAB`, `wait_ready`(`scene=FLIGHT`). 발사대에서 지상국과 연결되어 있는지는 순서 3의 `connected_home`으로 본다.
3. `get_flight` include=`["comm"]`를 부르고 응답을 적는다. 이어 `get_flight`를 include 없이, `["stages"]`로, `["comm","stages"]`로 부른다.
4. `get_flight` include=`["orbit"]`와 `["comm", 3]`을 부른다(모르는 항목과 문자열이 아닌 항목).
5. `Debris` 기체 만들기: `submit_plan`으로 `stage` 단계 하나를 실행해 분리기를 작동시키고(`list_step_types`, `list_plan_fields`로 계획 입력 모양을 읽는다), 계획이 끝난 뒤 `debug_list_vessels`로 분리된 `fuelTank` 기체(종류가 `Debris`인 것)의 id를 찾아 `debug_switch_vessel`로 옮기고 `wait_ready`, `get_flight` include=`["comm"]`를 부른다. 그 기체가 `Debris`가 아니거나 전환이 거절되면 그 사실을 적고 다음으로 간다.
6. `debug_switch_vessel`로 탐사선 쪽 기체(코어가 있는 기체)로 돌아온다. `debug_set_orbit`으로 케르빈 둘레에서 지상국이 닿지 않을 만큼 높은 원궤도(도구 설명의 입력 모양대로. 예: 고도 수천만 m)로 옮기고 `get_flight` include=`["comm"]`를 부른다. `connected`가 참이면 고도를 키워 다시 한다.
7. `list_flight_fields`를 인자 없이, 그리고 names=`["comm","enabled","connected","connected_home","signal_strength","control_level","path","from","to","to_home"]`로 부른다.
8. `ToolSearch` query=`select:mcp__kspbridge__get_flight`로 도구 목록의 `get_flight` 설명과 `include` 매개변수 설명을 읽는다.
9. 확인이 끝나면 `debug_space_center`, `wait_ready`(`scene=SPACECENTER`). 시험 craft `sdd52-comm.craft`와 `thumbs/Test_VAB_sdd52-comm.png`를 지운다.

### 표

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R01-A1` | 직접 호출(MCP, 인게임) | `get_flight`의 `comm` | CommNet이 켜진 `saves/Test`. 발사대의 `sdd52-comm`이 지상국과 연결됨(`connected_home` 참) | 순서 3 | `comm`이 있고 `enabled` 참, `connected`·`connected_home` 불리언, `signal_strength` 수, `control_level` 문자열, `path` 배열이며 `path` 줄마다 `from`·`to` 문자열, `to_home` 불리언, `signal_strength` 수다. 연결이 안 되어 있으면 전제를 못 채운 것이므로 미확인으로 보고한다 |
| `R01-A2` | 직접 호출(MCP, 인게임) | `get_flight`의 `comm.control_level` | `R01-A1`의 상태. 활성 기체는 EVA 대원이 아니고 `probeCoreOcto_v2`(`Part.CrewCapacity` 0, `minimumCrew` 0, 입력 자원 `ElectricCharge`)를 가진다. 입력 자원 `ElectricCharge`가 남아 있다(`get_flight` include=`["resources"]`의 `resources`로 본다) | 순서 3, 이어 `get_flight` include=`["resources"]` | `control_level`이 `FULL`이다. 이 값이 `NONE`·`PARTIAL_UNMANNED`·`PARTIAL_MANNED`·`FULL` 가운데 하나인 것도 본다. `PARTIAL_UNMANNED`와 `PARTIAL_MANNED`를 서로 바꿔 읽는 구현은 이 기준으로 잡히지 않는다(스펙에 적힌 한계) |
| `R01-A3` | 직접 호출(MCP, 인게임) + 단위 시험 | 순서 3의 `comm.path`, `CommReport.Build` | `R01-A1`의 상태 | 순서 3, 단위 시험 | 실제 응답에서 `path`가 비어 있지 않으면 `comm.signal_strength`가 `path` 줄들의 `signal_strength`를 모두 곱한 값과 같다(차이 0.001 안). 링크가 하나뿐이라 "앞 링크의 `to`가 뒤 링크의 `from`과 같다"는 인게임에서 판정할 수 없다(위험 4). 단위 시험은 링크 셋을 준 입력에서 출력 `path`가 같은 순서·같은 값임을 본다 |
| `R01-A4` | 직접 호출(MCP, 인게임) | `comm.path[0].from`, 같은 응답의 `vessel` | `R01-A1`의 상태 | 순서 3 | `path`가 비어 있지 않고 그 첫 줄의 `from`이 같은 응답의 `vessel`과 같다. `get_flight`를 `comm`과 함께 한 번만 부른 응답으로 견준다(`comm`과 `vessel`이 같은 응답에 있다) |
| `R01-A5` | 직접 호출(MCP, 인게임) | `get_flight` | 발사대의 `sdd52-comm` | 순서 3(include 없이, `["stages"]`로) | 응답에 `comm`이 없다. `["comm","stages"]`의 응답에는 `comm`과 `stages`가 모두 있다 |
| `R01-A6` | 단위 시험 | `CommReport.Build` | `Enabled`가 거짓인 `CommFacts` | 단위 시험 | `enabled`가 거짓이고 `connected`·`connected_home`·`signal_strength`·`control_level`·`path`가 모두 null이다. CommNet이 꺼진 실제 게임에서의 확인은 이 세이브로 할 수 없어 미확인이다(위험 3) |
| `R01-A7` | 직접 호출(MCP) | `list_flight_fields` | 단계 4 1번의 게시를 마침 | 순서 7 | 인자 없는 호출의 결과에 10개 이름이 모두 있고 항목마다 `description`이 비어 있지 않다. 이름 목록 전체 수가 82개이고 같은 이름이 두 번 나오지 않는다. names에 10개를 준 호출은 10개 항목을 돌려준다. `signal_strength` 항목의 설명이 두 곳에 나온다는 것을 말한다 |
| `R01-A8` | 직접 호출(MCP 클라이언트 도구 목록) | `mcp__kspbridge__get_flight`의 `include` 매개변수 설명 | 단계 4 1번의 게시를 마침 | 순서 8 | 매개변수 설명에 `comm`이 있다. 도구 설명에는 `include`의 선택지 나열이 없다(tool-guide `R01-A10`) |
| `R01-A9` | 직접 호출(MCP, 인게임) | `comm.path`의 `from`·`to` | `R01-A1`의 상태 | 순서 3 | 모든 줄의 `from`·`to`가 `#autoLOC`로 시작하지 않는다 |
| `R01-A10` | 직접 호출(MCP, 인게임) | `comm` | CommNet이 켜진 게임에서 `Vessel.Connection`이 null인 기체(`Debris` 등)가 활성(위험 5) | 순서 5 | `enabled`가 참이고 나머지 필드가 모두 null이다. 그 기체를 만들 수 없으면 미확인이다. 단위 시험이 `Connection`이 비었을 때의 모양을 본다 |
| `R01-A11` | 직접 호출(MCP, 인게임) | `comm` | `R01-A1`의 상태 | 순서 3 | `connected`와 `connected_home`이 참이고 `path`의 마지막 줄의 `to_home`이 참이다 |
| `R01-A12` | 직접 호출(MCP, 인게임) | `comm` | CommNet이 켜진 게임에서 연결이 끊긴 `sdd52-comm`(통신 연결 객체는 있음, 위험 6) | 순서 6 | `enabled`가 참이고 `connected`가 거짓이며 `connected_home`·`signal_strength`·`control_level`·`path`가 모두 null이 아니다(`path`는 빈 배열도 null이 아니다) |
| `R01-A13` | 직접 호출(MCP, 인게임) | `comm.control_level` | `R01-A12`의 상태에서 승무원이 없고 지상 실험 제어 모듈이 없으며 명령 모듈이 `probeCoreOcto_v2` 하나뿐(승무원을 태울 수 없는 부품). `requireSignalForControl`이 켜짐(`saves/Test`의 값) | 순서 6 | `control_level`이 `NONE`이다. 끊기지 않으면 전제를 못 채운 것이므로 미확인이다 |

단위 시험(구현 확인용, 수용 기준 판정에는 `R01-A3`·`R01-A6`·`R01-A10`의 보조로만 쓴다): `CommReportTests`는 다음을 본다. `Enabled`가 거짓이면 다섯 필드가 null이고 `enabled`가 거짓. `Enabled`가 참이고 `Connection`이 없으면 `enabled`가 참이고 다섯 필드가 null. 연결 객체가 있으면 다섯 필드가 채워지고 경로가 비어 있어도 `path`가 빈 목록(null 아님). 링크 셋을 주면 `path`가 같은 순서의 셋이고 줄마다 `from`·`to`·`to_home`·`signal_strength`가 입력과 같다. `FlightReportTests`는 `ParseInclude(["comm"])`가 `Comm`이고 `["stages","comm"]`가 둘 다이며 모르는 항목의 오류 메시지가 `comm`을 선택지로 든다는 것, `Build`가 `Comm` 비트 없이는 `comm` 키를 내지 않고 있을 때는 낸다는 것을 본다.

## 원칙 점검

- 적용 규칙: Bizadm MCP rule `workflow/spec-driven.md`와 하위 문서(태스크 양식, 외부 동작 출처, 일관성 점검), `workflow/code-naming.md`(식별자는 영어로 하는 일을 말하게, 규칙·절차를 이유로 드는 주석은 쓰지 않음), `workflow/ownership-design.md`(통신 값은 읽는 순간 불변 값 묶음으로 만들어 넘기고 새 공유 상태를 만들지 않는다. 물리 프레임마다 도는 `TakeBasic`에는 읽기를 더하지 않아 늘어나는 할당이 없다), `workflow/repository-content.md`(이 문서는 저장소 기준 상대 경로와 게임 설치 폴더 기준 상대 경로만 씀), `git/commit-message.md`(커밋 때 `feat: [flight-observation/T01_01] #52 …`), 저장소 `ReadMe.md`의 빌드·게시 절차, 전역 규칙 `mcp-verification.md`(게임 확인은 실제 `mcp__kspbridge__*` 호출로, 항목마다 검증 경로를 보고서에 적음)
- 충돌: 없음. `ReadMe.md` 도구 표를 고치지 않는 것은 `R01` "범위 밖"을 따른 것이다.
