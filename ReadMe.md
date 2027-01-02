# KSP1 Bridge MCP

LLM(MCP 클라이언트)이 Kerbal Space Program 1.12.5를 제어하는 브리지입니다.

## 구조

Planner – Coordinator – Controller 세 계층으로 나뉩니다.

| 계층 | 위치 | 역할 |
|---|---|---|
| Planner | MCP 클라이언트의 LLM | 상태를 보고 계획을 제출·교체·중단 |
| Coordinator | KSP 안 (`KspBridge.Mod.Core`) | 계획을 단계별로 물리 프레임마다 판정하고 다음 단계로 넘김 |
| Controller | KSP 안 (`KspBridge.Mod.Core`) | 계획 실행 중 계획의 기체마다 `OnFlyByWire`에서 단계가 그 기체를 제어 |

```
MCP 클라이언트 ── http://127.0.0.1:65531/mcp ── KspBridge.Server (상주, 콘솔 또는 Windows 서비스)
                                                 └ 모듈 세대: KspBridge.Server.Modules.*  (도구)
                                    http://127.0.0.1:65530
                                                KspBridge.Mod.Loader (KSP 플러그인, 고정)
                                                 └ 모듈 세대: KspBridge.Mod.Core, KspBridge.Mod.Modules.*  (단계 종류)
```

양쪽 모두 **고정 호스트**와 **모듈 세대**로 나뉩니다.

- 고정 호스트: 서버 프로세스, KSP Loader. 포트를 유지합니다.
- 모듈 세대: 게시할 때마다 통째로 다시 읽힙니다.
  - 서버: collectible `AssemblyLoadContext`로 읽고, 이전 세대는 언로드합니다. `subscriptions/listen`으로 구독한 클라이언트에 `notifications/tools/list_changed`가 갑니다.
  - KSP: `Assembly.Load(byte[])`로 읽습니다. Mono는 어셈블리를 내리지 못하므로 이전 세대는 메모리에 남습니다.
  - 실행 중이거나 대기 중인 계획은 모두 `end_reason=reload`로 끝나고, 조종 콜백도 해제됩니다.

## 요구 사항

- .NET SDK 10
- KSP 1.12.5

## 빌드와 게시

`KspBridge.user.props.example`을 `KspBridge.user.props`로 복사하고 경로를 적습니다(커밋하지 않습니다).

- `KspDir`: KSP 설치 폴더. 빌드 참조와 Mod 게시 대상에 씁니다.
- `ServerModulesDirs`: 서버 모듈을 게시할 폴더. 실행하는 서버의 모듈 폴더(`ContentRootPath` + `ModulesDir`)를 적고, 여러 개면 `;`로 나눕니다.
- `ModDeployDir`(선택): Mod를 게시할 `GameData/KspBridge` 폴더. 비우면 `<KspDir>/GameData/KspBridge`입니다.

빌드는 아무 데도 복사하지 않습니다. 배포는 게시(publish)로 합니다.

```powershell
dotnet build KspBridge.slnx
```

| 게시할 프로젝트 | 결과 |
|---|---|
| `KspBridge.Server` | 게시 폴더에 서버 호스트, 모든 서버 모듈(`modules/`, `manifest.json`), 설정 샘플 `kspbridge.sample.yaml` |
| `KspBridge.Server.Modules.*` 가운데 아무것 | 모든 서버 모듈과 `manifest.json`을 `ServerModulesDirs`의 폴더마다 둡니다. 목록에 없는 dll·pdb는 지웁니다 |
| `KspBridge.Mod.Core`, `KspBridge.Mod.Modules.*` 가운데 아무것 | 새 세대 표식으로 Mod 모듈 전체를 빌드해 `GameData/KspBridge/PluginData/modules/`에 두고 이전 세대를 지웁니다 |
| `KspBridge.Mod.Loader` | `GameData/KspBridge/Plugins/KspBridge.Mod.Loader.dll`, 없을 때만 `GameData/KspBridge/settings.cfg`(Mod HTTP 포트, 기본 65530) |

```powershell
dotnet publish src/KspBridge.Server.Modules.Wait
dotnet publish src/KspBridge.Mod.Core
dotnet publish src/KspBridge.Mod.Loader
dotnet publish src/KspBridge.Server -c Release -r win-x64 --self-contained -p:PublishSingleFile=true -o <게시 폴더>
```

- 모듈은 게시 순서대로 파일을 다 둔 뒤 `manifest.json`을 마지막에 씁니다. 실행 중인 서버와 KSP는 이 파일이 바뀌면 새 세대를 저절로 읽습니다. 서버나 KSP를 멈출 필요가 없습니다.
- Mod 모듈은 세대 이름으로 `KspBridge.Mod.Core`를 참조하므로 하나만 게시해도 늘 전체가 함께 나갑니다.
- 고정 호스트(서버 exe와 호스트 DLL, Mod Loader)는 실행 중이면 잠겨 있어 게시가 실패합니다. 서버나 KSP를 멈춘 뒤 게시하고 다시 시작합니다.
- Visual Studio 폴더 게시 프로필을 쓸 때는 기존 파일 삭제(`DeleteExistingFiles`)를 켜지 않습니다. 켜면 게시 폴더의 설정 파일·`modules`·로그가 지워집니다. CLI의 `dotnet publish -p:PublishProfile=...`는 프로필의 임시 폴더(`PublishDir`)까지만 쓰므로, 게시 폴더로 바로 보내려면 `-o`를 씁니다.

## 서버 실행과 MCP 등록

서버는 클라이언트가 띄우지 않습니다. 게시 폴더의 `kspbridge.sample.yaml`을 복사해 설정 파일(예: `kspbridge.yaml`)을 만들고 값을 맞춘 뒤 콘솔이나 Windows 서비스로 실행합니다.

```powershell
& "<게시 폴더>\KspBridge.Server.exe" --config "<게시 폴더>\kspbridge.yaml" --log "<게시 폴더>\logs"
```

- 콘솔: 위 명령으로 실행하고 Ctrl+C로 끝냅니다.
- Windows 서비스: 같은 exe와 인자로 서비스를 등록합니다. 서비스는 현재 폴더 `C:\Windows\System32`에서 시작하므로 `--config`·`--log`와 설정 파일의 `ContentRootPath`를 절대 경로로 적습니다. 실행 계정은 등록할 때 정합니다.
- 서비스로 실행 중일 때 서버 호스트를 바꾸려면 서비스를 멈추고, 서버를 게시한 뒤, 서비스를 다시 시작합니다. 서버 모듈은 서비스를 멈추지 않고 게시합니다.
- 설정 오류처럼 서버가 시작하기 전에 난 오류는 stderr와 함께 `<--log 폴더>/KspBridge.Server.startup.log`에도 남습니다. 서비스가 시작되지 않으면 이 파일을 봅니다.

Claude Code에는 한 번만 등록합니다.

```powershell
claude mcp add --transport http kspbridge http://127.0.0.1:65531/mcp
```

서버는 최신 MCP 프로토콜(`2026-07-28`)로 세션 없이 동작합니다. 서버 프로세스를 다시 실행한 뒤 모듈을 게시해도 도구 목록이 바뀌지 않으면 클라이언트에서 MCP를 다시 연결합니다(Claude Code: `/mcp`).

종료 코드는 다음과 같습니다.

| 코드 | 의미 |
|---|---|
| 0 | 정상 종료, `--help` |
| 1 | 인자 오류 |
| 2 | 설정 오류 |
| 3 | 호스트 실행 오류 |

## 도구

| 도구 | 모듈 | 설명 |
|---|---|---|
| `reload` | 호스트 | 서버나 Mod 모듈 세대를 강제로 다시 읽음 |
| `get_status` | core | 씬, 준비 여부, 버전·세대, 기체, 계획, Controller 상태 |
| `wait_ready` | core | 장면을 바꾼 뒤 게임이 준비될 때까지 기다리기(`timeout_s`, 기본 60초·최대 300초) |
| `submit_plan`, `get_plan`, `abort_plan` | core | 계획 제출·조회·중단 |
| `get_flight_events` | core | 단계·계획 이벤트(`since`로 새 이벤트만 읽기) |
| `list_event_types` | core | `get_flight_events`의 이벤트 종류와 이벤트 필드의 이름·뜻 |
| `wait_flight_events` | core | `get_flight_events`의 이벤트가 나올 때까지 기다리기(이벤트 종류·계획 번호를 고를 수 있음) |
| `list_plan_fields` | core | `get_plan`·`submit_plan`의 응답 필드, 계획 종료 사유, `abort_on` 키의 이름·뜻 |
| `list_step_types` | core | 로드된 단계 종류와 매개변수 |
| `submit_wait` | wait | `wait` 한 단계 계획 |
| `get_flight` | flight | 활성 기체(`part_id`를 주면 그 부품이 속한 기체)의 비행 상태: 위치·고도·속도·궤도 요소·자세·조종 상태·시간 가속·질량·추력·TWR·스테이지 Δv(`include`로 스테이지별 표·자원·천체 상수·통신 상태(`comm`)) |
| `list_flight_fields` | flight | `get_flight`의 응답 필드(`include`로 더하는 부분 포함)의 이름·뜻 |
| `set_sas`, `set_rcs` | control | 계획 없이 SAS 켜고 끄기(모드 지정), RCS 켜고 끄기·병진 |
| `set_time_warp` | warp | 계획 없이 시간 가속 바꾸기(레일·물리) |
| `get_parts`, `invoke_part_event`, `transfer_resource` | parts | 활성 기체의 부품 조회(실행할 수 있는 동작·자원·전개 상태·도킹 포트·낙하산), 부품 동작 실행(태양 전지판 펴기·도킹 해제 등), 부품 사이 자원 옮기기 |
| `list_targets`, `set_target`, `clear_target`, `get_target` | target | 다른 기체와 로드된 기체의 도킹 포트 목록, 게임의 목표를 기체·도킹 포트·천체로 정하기, 목표 해제, 목표와 상대 값·다음 최근접 조회 |
| `create_tower`, `delete_tower`, `get_tower`, `catch_vessel`, `release_vessel` | tower | 우주센터의 정한 두 곳에 포획탑을 만들고 없애고 조회(팔 상태·붙잡은 기체·한도), 부품을 준비해 한도를 채운 기체를 팔로 붙잡고(이벤트 `vessel_caught`·`catch_missed`) 놓기(`vessel_released`, 기체는 그 높이에서 떨어짐). 탑은 엔진을 끄지 않고, 비행 장면이 바뀌면 없어짐 |
| `debug_launch`, `debug_revert`, `debug_space_center` | debug | 검증용 발사·되돌리기·우주센터 이동(에디터 장면의 `debug_launch`는 에디터 승무원 배치를 이어받고, 그 밖의 장면에서는 게임 기본 채우기로 태움) |
| `debug_set_orbit` | debug | 검증용: 활성 기체를 지정 Ap·Pe·경사각 궤도로 옮김(게임의 궤도 설정 치트) |
| `debug_list_vessels` | debug | 검증용: 우주센터·비행 장면의 기체 목록(id·이름·종류·상황·천체·로드·소유·활성·거리. 우주센터에서는 활성이 늘 거짓, 거리는 `null`) |
| `debug_switch_vessel` | debug | 검증용: 로드된 소유 기체로 활성 기체 전환(장면 재로드 없음, `force`로 게임의 전환 금지 상태 무시, 실행 중·대기 중 계획은 이어짐) |
| `debug_fly_vessel` | debug | 검증용: 우주센터·비행 장면에서 먼 기체를 포함한 소유 기체로 비행 장면을 다시 열기(`persistent` 저장 뒤 열고 `wait_ready`로 기다림, `force`로 비행 장면의 저장 가능 검사 무시) |
| `debug_save` | debug | 검증용: 이름 있는 저장(생략하면 `quicksave`, `persistent`는 쓰지 않음) |
| `debug_load` | debug | 검증용: 비행 중 저장한 파일을 불러와 저장 때의 활성 기체로 비행 시작 |
| `editor_enter`, `editor_leave` | editor | VAB/SPH 에디터 진입·시설 전환·우주센터로 이탈 |
| `editor_list_parts` | editor | 쓸 수 있는 부품 목록(분류·검색·페이지) |
| `editor_get_ship` | editor | 조립 중인 기체(부품 트리, 부착, 스테이지, 대칭, 질량) |
| `editor_get_crew` | editor | 에디터 기체의 탑승 부품별 자리와 앉은 승무원(이름·직업·종류), 배치할 수 있는 승무원 |
| `editor_assign_crew`, `editor_remove_crew` | editor | 승무원을 부품 id·자리 번호로 앉히기(번호 생략 시 가장 작은 빈자리), 앉은 승무원 내리기(에디터 배치는 craft에 저장되지 않음) |
| `editor_save`, `editor_load`, `editor_new`, `editor_list_crafts` | editor | craft 저장·불러오기·새로 시작·목록 |
| `editor_place_root`, `editor_set_root` | editor | 빈 에디터에 루트 부품 놓기, 다른 부품을 루트로 |
| `editor_attach_node`, `editor_attach_surface` | editor | 노드 부착, 표면 부착(방사 대칭 1~8, 대칭 묶음에 붙이면 묶음 전체에) |
| `editor_attach_link` | editor | 스트럿·연료관 하나를 시작 부품 표면에 붙이고 끝 부품에 이음(붙일 자리는 `editor_attach_surface`와 같은 `height`·`angle`, 그 자리에서 끝 부품 쪽으로 쏜 10 m 레이가 처음 맞힌 부품이 끝 부품일 때만. 대칭·스테이지 없음) |
| `editor_remove`, `editor_replace`, `editor_move` | editor | 제거(대칭 짝·아래 부품 포함), 다른 부품으로 교체, 이동·회전 |
| `editor_get_part_settings`, `editor_set_part_settings` | editor | 에디터에서 바꿀 수 있는 자원 양·모듈 설정(추력 제한, 짐벌, 분리 힘 등) |
| `editor_get_actions`, `editor_set_action_groups` | editor | 액션 그룹에 넣을 수 있는 부품 동작과 그 동작이 든 그룹 조회, 동작을 액션 그룹에 넣고 빼기 |
| `editor_get_stages`, `editor_set_stage`, `editor_swap_stages` | editor | 스테이지 조회, 부품 옮기기, 두 스테이지 바꾸기 |
| `check_ship` | check | 발사 전 조립 점검: 지정 천체 기준 스테이지별 질량·Δv·TWR·연소 시간, 무게중심 어긋남, 구조 경고(종류는 `list_check_fields`에서 확인) |
| `list_check_fields` | check | `check_ship`의 응답 필드와 경고 코드의 이름·뜻 |
| `measure_start`, `measure_stop` | measure | 검증용 계측 시작·끝: 계측 중 물리 프레임마다 활성 기체의 값(조종 상태·입력, 질량·추력, 자세·각속도, 스테이지, 고도·속도)을 모음 |
| `get_measurement` | measure | 실행 중이거나 가장 최근에 끝난 계측의 항목별 요약(경과 시간 범위 지정 가능)과 표본 목록 |
| `list_measure_fields` | measure | `measure_start`·`get_measurement`의 측정 항목과 응답 필드의 이름·뜻 |
| `create_node`, `get_nodes`, `delete_node` | maneuver | 활성 기체의 기동 노드 생성(시각과 Δv 성분, 또는 `goal`: Ap·Pe·원궤도, 목표와 만나기, 목표와의 최근접 거리 맞추기)·조회(UT 순, 노드 뒤 궤도·예상 연소 시간)·삭제 |
| `list_node_fields` | maneuver | `create_node`·`get_nodes`의 응답 필드의 이름·뜻 |

`get_plan`의 `current`는 활성 기체에서 실행 중인 계획이고, `plans`에는 모든 기체의 실행 중이거나 대기 중인 계획이 나온다. 둘에는 진행 값이 붙는다. 계획 경과 시간(`elapsed_s`), 단계 경과 시간(`step_elapsed_s`), timeout까지 남은 시간(`step_timeout_remaining_s`), 단계가 보고한 목표까지 남은 양(`step_progress`, 예: `wait`의 `target_s`·`remaining_s`)이다. 단계가 아직 시작되지 않았으면(대기 계획 포함) 단계 값은 `null`이다. 같은 계획 요약을 돌려주는 `submit_plan`·`submit_wait` 응답에도 같은 값이 붙는다.

계획은 기체마다 하나씩 실행하고, 다른 기체의 계획은 함께 실행된다. 계획에 `part_id`(`get_parts`의 부품 번호)를 적으면 그 부품이 속한 기체의 계획이고, 적지 않으면 낼 때의 활성 기체의 계획이다. `part_id`와 함께 `start.separated_from`을 적으면, `part_id` 부품과 그 부품이 서로 다른 기체가 되고 계획의 기체가 조종 가능해질 때까지 대기한다.

```json
{ "part_id": 123456789, "start": { "separated_from": 987654321 },
  "steps": [ { "type": "attitude", "params": { "direction": "retrograde" } } ] }
```

`replace=true`는 바로 시작하는 계획이 자기 기체에서 실행 중인 계획을 끝내고 시작하게 한다. 다른 기체의 계획과 대기 계획은 끝내지 않는다. `abort_plan`은 `plan_id`를 주면 그 계획만, 생략하면 실행 중이거나 대기 중인 계획을 모두 끝낸다. `get_status`의 `plan`은 활성 기체에서 실행 중인 계획이고, 없으면 이번 비행에서 가장 최근에 끝난 계획이다.

기본 제어는 계획 단계로 쓴다. 인자는 `list_step_types`에 나온다. 계획 없이 조종할 때는 SAS는 `set_sas`, RCS는 `set_rcs`, 시간 가속은 `set_time_warp`를 쓴다.

| 단계 | 하는 일 |
|---|---|
| `throttle` | 스로틀을 바꾼다. 값은 뒤 단계와 계획 완료 뒤에도 남고, 계획이 중단·단계 실패·timeout·reload·부품 손실·추력 없음·`overheat`(과열)·`tumble`(구르기)·`flip`(뒤집힘)으로 끝나면 0으로 내린다. 조종 불가인 기체(승무원·전기·통신 등이 없음)에서는 단계가 실패한다 |
| `attitude` | 피치·헤딩(·롤)이나 기준 방향으로 기수를 돌리고, 정렬되면 완료하며, 뒤 단계 동안 자세를 계속 유지한다. SAS를 끈다. 조종 불가인 기체이거나 정렬을 기다리다 조종 불가가 되면 단계가 실패한다 |
| `attitude_off` | 유지 중인 자세를 푼다 |
| `stage` | 다음 스테이지를 작동한다. 활성 기체에서는 게임이 거절하면(작동 직후 약 0.6초) 단계가 실패하므로 두 번 잇는 사이에 `wait`를 둔다. 활성이 아닌 기체에는 이 재사용 대기가 없다 |
| `action_group` | 사용자 그룹 1~10, 기어·조명·브레이크·어보트, SAS·RCS를 켜고 끈다. SAS를 켜면 유지 중인 자세가 풀린다 |
| `switch_vessel` | `params.part_id`의 부품이 속한 기체를 장면을 다시 열지 않고 활성 기체로 만들고 바로 완료한다(이미 활성이면 아무것도 바꾸지 않는다). 로드된 기체에 그 부품이 없거나 플레이어의 기체가 아니면 단계가 실패한다. 착지한 기체를 두고 바꾸면 그 기체는 곧 언로드되므로 그 기체의 계획에서는 마지막 단계로 둔다. 아직 날고 있는 기체를 두고 바꾸면 그 기체 둘레에 지형이 없을 수 있다 |

단계는 계획의 기체에서 한다. `execute_node`·`approach`·`dock`·`warp`·`measure_start`·`measure_stop`은 활성 기체 전용이라, 계획의 기체가 활성 기체가 아니면 단계가 실패한다.

활성 기체가 바뀌어도(`switch_vessel`, `debug_switch_vessel`, 분리나 파괴 뒤 게임이 바꾸는 것) 실행 중이거나 대기 중인 계획은 끝나지 않고 이어지며, 앞 활성 기체의 스로틀은 새 활성 기체로 넘어가지 않는다(분리기로 나뉜 새 기체에 게임이 복사하는 스로틀은 뺀다). 결합 때문에 바뀐 것이면 결합한 기체에서 실행 중이던 계획만 `docked`로 끝난다.

계획을 가진 적이 있는 기체는 활성 기체가 아니어도 날고 있는 동안(비행·준궤도·궤도·탈출) 활성 기체에서 800 km까지 물리 상태로 남으며, 계획이 끝난 뒤에도 비행이 끝날 때까지 그렇다. 착지·착수·발사 전인 기체와 계획을 가진 적이 없는 기체는 게임 기본 범위를 따른다.

상태 조건까지 기다리는 단계는 `wait_until`이다. `params.all`(모두) 또는 `params.any`(하나라도)에 조건을 적고, 조건이 맞은 물리 프레임에 완료된다. 값은 계획의 기체의 것이다. 값 이름은 `get_flight`와 같고(고도·속도·Ap/Pe·자세·질량·추력·상황 등) `elapsed_s`(단계 경과 시간)와 `no_thrust`(켰던 엔진이 모두 꺼짐)를 더 쓸 수 있다. 조종 입력은 넣지 않으므로 앞 단계의 스로틀과 자세가 그대로 이어진다.

```json
{ "type": "wait_until", "params": { "all": [ { "value": "apoapsis_m", "op": ">=", "to": 80000 } ] }, "timeout_s": 300 }
```

시간 가속 단계는 `warp`이다. `params.seconds`(단계 시작부터 게임 시간), `params.ut`(게임 시각), `params.to`(`apoapsis`·`periapsis`·`node`, 몇 초 전은 `lead_s`. `node`는 맨 앞 기동 노드의 연소 시작 시각) 가운데 하나를 목표로 받아, 게임이 허용하는 만큼 레일 가속으로 가고 목표 전에 1배로 내려 완료한다. 대기권·추력 중처럼 레일 가속이 막힌 구간은 1배로 진행하며, `physics_rate`(2~4)를 적었을 때만 그 구간에서 물리 가속을 쓴다. 레일 배율의 상한은 `max_rate`이다. 실행되는 동안 배율은 단계가 정하고, 계획이 어떻게 끝나도 1배로 돌아온다. 레일 위에서는 스로틀이 0으로 보이고 단계가 완료될 때 되돌아온다. `warp`는 활성 기체 전용이다. 다른 기체의 계획이 실행 중이면 레일 가속을 쓰지 않고(걸려 있던 레일 가속은 1배로 내리며 `physics_rate`는 그대로 쓴다), 실행 중인 다른 계획이 없어지면 다시 레일 가속을 한다. `warp`가 레일 가속 중이면 다른 기체의 바로 시작하는 계획은 `replace=true`여도 거절한다.

계획을 가진 적이 있는 활성이 아닌 기체가 물리 범위 안에서 날면서 연소 중이거나 대기 속인 동안에는, `set_time_warp`와 `warp` 단계의 레일 가속을 막고, 걸려 있는 레일 가속은 1배로 내린다. `warp` 단계는 1배로 진행하고(`blocked`: `other_vessel_flight`), `set_time_warp`의 레일 가속은 1배만 된다.

```json
{ "type": "warp", "params": { "to": "apoapsis", "lead_s": 30 } }
```

도착 오차, 쓴 배율, 레일이 막혔던 이유는 이벤트 `warp_completed`에, 중간에 끝나 배율을 되돌린 것은 `warp_released`에 남는다. 지금 배율은 `get_flight`의 `time_warp`에 나온다.

궤도 진입 단계는 `ascend`(상승)와 `circularize`(원궤도화)이다. `ascend`는 발사대에서 `params.apoapsis_m`(대기권보다 높게)까지 중력 선회로 올라가 대기권 밖에서 끝나고, `circularize`는 다음 Ap에서 연소해 원궤도로 만든다. 두 단계는 계획의 기체가 활성 기체가 아니어도 실행된다. 그 사이의 시간 가속은 계획의 기체가 활성 기체일 때만 `warp`로 한다(아래 예). 활성 기체가 아니면 `warp`를 넣지 않으며, `circularize`가 1배로 Ap를 기다린다.

```json
{ "steps": [
  { "type": "ascend", "params": { "apoapsis_m": 80000 } },
  { "type": "warp", "params": { "to": "apoapsis", "lead_s": 60 } },
  { "type": "circularize" } ] }
```

- 기수는 고도와 Ap 가운데 덜 진행된 쪽에 맞춰 눕혀, Ap가 대기권 밖으로 나가기 전에는 수평이 되지 않는다. 대기 안에서는 동압이 1 kPa를 넘으면 목표 방향을 지표 속도에서 받음각 상한(`max_aoa_deg`(기본 5°) × max(1, 10 ÷ 동압)) 안으로 당기고, 받음각이 그 상한을 넘는 동안은 목표 방향을 지표 속도 방향에 두며, 동압이 `max_q_kpa`(기본 20 kPa)의 80%를 넘으면 스로틀을 줄인다.
- 방향은 `heading`(기본 90°)이나 `inclination_deg`(`launch` `north`·`south`)로 준다. 경사각을 주면 자전이 준 속도를 빼고 방위를 계속 고친다. `ascend`는 원궤도 속도에 닿기 전에 끝나므로 경사각은 `circularize`에도 같은 `inclination_deg`를 주어 원궤도화 연소에서 맞춘다(예: 두 단계에 `"inclination_deg": 45`). 그 위도에서 낼 수 없는 경사각이면 정동이나 정서로 향한다.
- 두 단계는 자동 스테이징을 한다(`auto_stage`, 기본 켬). 다음 스테이지가 버릴 엔진이 모두 꺼졌는데 다른 엔진이 돌면(`boosters_out`, 병렬 부스터), 또는 켜진 엔진이 없으면(`no_running_engine`, 첫 점화 포함) 작동하며, 그 뒤에 쓸 엔진이 없으면 작동하지 않아 사령선 분리·낙하산은 건드리지 않는다.
- 고체 부스터는 스로틀을 따르지 않으므로 동압 제한을 받지 않는다. 조립할 때 `editor_set_part_settings`로 추력 제한을 맞춘다.
- `abort_on.no_thrust`와 함께 쓰지 않는다. 단이 다 탄 프레임에 자동 스테이징보다 먼저 계획이 끝난다.
- 대기 안에서 동압이 1 kPa 이상이거나 엔진이 추력을 내는 동안 기수가 목표에서 30°를 넘게 3초 벗어나면(조종 상실), 추력이 필요한데 쓸 엔진이 없으면(엔진 소진), 또는 자동 스테이징으로 작동한 스테이지의 부품이 하나도 작동하지 않으면 단계가 실패하고 스로틀이 0이 된다.
- 완료되면 이벤트 `ascend_completed`·`circularize_completed`에 궤도와 동압 최대 등이 남고, 자세는 궤도 프로그레이드로 이어진다.

궤도를 바꾸는 연소는 기동 노드로 한다. `create_node`로 노드를 만들고(계획이 실행 중이 아닐 때), 계획에서 `warp`(`to` `node`) → `execute_node`로 실행한다. 노드가 여럿이면 이 둘을 되풀이한다. 호만 전이(100 km → 300 km 원궤도)는 노드 둘로 만든다.

```text
create_node { "at": "periapsis", "goal": { "apoapsis_m": 300000 } }
create_node { "at": "apoapsis", "goal": { "circular": true } }
```

```json
{ "steps": [
  { "type": "warp", "params": { "to": "node", "lead_s": 60 } },
  { "type": "execute_node" },
  { "type": "warp", "params": { "to": "node", "lead_s": 60 } },
  { "type": "execute_node" } ] }
```

- 노드 시각은 `ut`·`in_s`·`at`(`apoapsis`·`periapsis`) 가운데 하나이고, 마지막 노드보다 뒤여야 한다. Δv는 성분(`prograde_mps`·`normal_mps`·`radial_mps`)이나 `goal`(`apoapsis_m`·`periapsis_m`은 진행 성분만, `circular`, `intercept`, `closest`)로 준다. `apoapsis_m`·`periapsis_m`·`circular`는 게임이 계산한 노드 뒤 궤도에서 1 m 안으로 맞춘다.
- `intercept`와 `closest`는 `set_target`으로 정한 기체나 도킹 포트를 보고 계산한다. `intercept`는 진행 성분만으로 노드 뒤 다음 최근접을 10 km 이내로, `closest`는 노드 뒤 다음 최근접을 준 거리(`distance_m`)로 맞춘다. `intercept`에 준 시각은 노드 시각이 아니라 노드를 찾기 시작하는 시각이다.
- `execute_node`는 연소의 가운데가 노드 시각에 오도록 시작해(예상 연소 시간의 절반 전), 남은 Δv 방향으로 연소하고 `tolerance_mps`(기본 0.5) 이하가 되면 끝내며 노드를 지운다. 판정·자동 스테이징은 `circularize`와 같다. 실행 정확도는 이벤트 `node_executed`에 남는다.
- 노드 사용은 경력 모드에서 추적소(궤도 예측)와 관제 센터(비행 계획) 등급이 필요하다. 모자라면 도구가 `not_ready`와 시설 이름을 돌려준다.
- `abort_on.no_thrust`와 함께 쓰지 않는다(위와 같은 이유).

랑데부·도킹 단계는 `approach`(접근)와 `dock`(도킹)이다. `approach`는 주 엔진으로 목표 기체나 목표 도킹 포트 가까이 다가가 멈추고, `dock`은 RCS로 활성 기체의 도킹 포트를 목표 도킹 포트에 맞대어 결합한다. 두 단계 모두 활성 기체 전용이고, 먼저 `set_target`으로 목표를 정해야 한다. 도킹 포트는 활성 기체에서 200 m 안에서만 목표로 정할 수 있으므로, 그보다 멀면 먼저 그 포트가 있는 기체를 목표로 `approach`를 한다.

계획은 이상이 생기면 스스로 끝난다. `abort_on`은 계획 전체에 하나 둔다(예: `{ "steps": [...], "abort_on": { "no_thrust": true } }`).

| 종료 사유 | 언제 | `abort_on` |
|---|---|---|
| `vessel_destroyed` | 계획의 기체가 파괴됨 | 늘 켜짐 |
| `part_loss` | 계획의 기체의 부품이 폭발하거나 관절이 부러져 떨어짐(스테이징 분리는 아님) | `part_loss`, 기본 켜짐 |
| `no_thrust` | 스로틀이 0보다 큰데 켰던 엔진이 모두 꺼짐 | `no_thrust`, 기본 꺼짐 |
| `overheat` | 계획의 기체 부품의 온도 비율이 0.95 이상이 됨 | `overheat`, 기본 켜짐 |
| `tumble` | 각속도 크기가 90°/s 이상인 상태가 0.5초 이어짐 | `tumble`, 기본 꺼짐 |
| `flip` | 추력이 있고 동압이 2 kPa 이상인 프레임에서 받음각이 30° 이상인 상태가 1초 이어짐 | `flip`, 기본 꺼짐 |
| `docked` | 계획이 실행되는 동안 계획의 기체의 도킹 포트가 다른 기체와 결합함 | 늘 켜짐 |
| `start_failed` | 대기 계획이 시작하지 못함: 분리되기 전에 `start.separated_from` 부품이 파괴됨, `part_id` 부품이 파괴됨, 시작하려는 때 그 기체에 이미 계획이 실행 중 | 늘 켜짐 |
| `out_of_range` | 계획의 기체가 물리 범위를 벗어남: 활성 기체에서 멀어 게임이 내렸거나 레일에 둠. 날고 있는 기체는 800 km까지 이어지고, 착지·착수·발사 전은 게임 기본 범위다 | 늘 켜짐 |

표에 없는 종료 사유도 있으며, `list_plan_fields`에서 본다.

손실된 부품과 원인은 이벤트 `parts_lost`에, 조건이 맞은 값은 이벤트 `condition_met`에 남는다. 파괴된 활성 기체에는 계획을 제출할 수 없다(`not_ready`).

계획을 가진 적이 있는 기체가 활성 기체에서 멀어 레일에 오르거나 언로드되거나, 물리 범위를 벗어난 뒤 게임에 지워지면, 계획이 끝났는지와 상관없이 이벤트 `physics_lost`가 남는다. `change`는 `on_rails`·`unloaded`·`removed` 가운데 하나이고, 그 기체의 `vessel_id`·`vessel`과 그때 활성 기체와의 거리 `distance_m`이 함께 담긴다. 시간 가속이나 활성 전환 때문에 활성 기체와 함께 레일에 오른 것은 남기지 않는다.

유지 중인 자세는 `get_plan`의 `current`와 `plans`의 `hold`에 나오고, 풀리면 이벤트 `hold_released`에 사유가 남는다. 계획이 끝나면 늘 풀린다.

`get_flight`는 기체를 바꾸지 않는다. Δv는 게임 Δv 계산기의 값이고, 스테이지의 연소 시간과 TWR은 지금 스로틀과 상관없이 스로틀 100% 기준이다(엔진의 추력 제한은 그대로). 계산기가 아직 값을 내지 않았으면 `delta_v_ready`가 `false`이고 그 값들은 `null`이다. 게임은 활성 기체의 Δv만 계산하므로 활성 기체가 아닌 기체도 `delta_v_ready`가 `false`다.

`check_ship`은 기체를 바꾸지 않는다. 스테이지 값은 게임 Δv 계산기의 값이며, 다른 천체를 지정하면 점검하는 동안만 게임 Δv 창의 천체가 그 천체로 잠깐 바뀌었다가 원래 천체로 돌아온다.

계측은 기체와 계획을 바꾸지 않으며 한 번에 하나만 실행된다. 구간 경계를 물리 프레임에 맞추려면 계획 단계 `measure_start`·`measure_stop`을 넣는다(예: `measure_start` → `wait` → `measure_stop`). 단계는 시작한 프레임에 완료되고, 계획이 끝나도 계측은 계속된다. 표본 상한(`sample_limit`)은 기본 30,000개, 최대 180,000개이며 이르면 계측이 사유 `sample_limit`로 끝난다. 새 비행·장면 전환·활성 기체 변경에서도 사유와 함께 끝나고, Mod를 다시 읽으면 계측 데이터가 사라진다.

조립 편집 도구는 기체를 craft로 다시 만들어 에디터에 다시 불러오는 방식이다. 편집할 때마다 아래 두 파일을 쓴다.

- `GameData/KspBridge/PluginData/editor/edit.craft`: 편집한 기체를 불러오기 위한 임시 craft(KSP는 `PluginData`를 읽지 않는다).
- `Ships/@thumbs/editor/edit.png`: 게임이 임시 craft의 썸네일을 편집마다 그리지 않도록 두는 작은 자리 표시 이미지. 이 파일 하나가 게임 폴더에 남는다.

편집하면 에디터의 카메라·선택이 초기화되고, 게임의 되돌리기(undo) 기록은 남지 않는다. 마우스에 들려 있던 부품은 버려지며 결과의 `dropped_held_part`로 알린다.

## 기능 모듈 추가

기능 하나는 서버 모듈과 Mod 모듈 한 쌍이며, 코어 코드는 고치지 않습니다.

1. **Mod 모듈**: `src/KspBridge.Mod.Modules.<이름>/`
   - `IBridgeModule`을 구현합니다.
   - `Register`에서 `context.AddStepType(...)`(Coordinator가 판정하고 Controller가 제어할 단계)와 `context.AddHandler(op, ...)`(`POST /api/<이름>/<op>`)를 등록합니다.
   - 단계가 끝난 뒤에도 계획이 끝날 때까지 이어질 입력은 `StepContext.Plan.SetHold(...)`(`IPlanHold`)로 걸고, 계획이 끝날 때 할 일은 `StepContext.Plan.AtEnd(...)`로 등록합니다. 계획이 어떤 사유로 끝나든 코어가 hold를 풀고 등록한 일을 부릅니다.
   - 단계와 상관없이 계획을 스스로 끝내는 판정은 `context.AddGuard(...)`(`IPlanGuard`)로 더합니다. 코어가 매 물리 프레임에 단계 판정보다 먼저 묻고, 감시가 알린 사유로 계획을 끝냅니다. 감시가 알리는 키는 계획의 `abort_on`이 됩니다.
   - GameEvents 같은 외부 구독은 `context.Subscriptions`에 등록합니다. 그래야 reload할 때 해제됩니다.
   - csproj는 `KspBridge.Mod.Modules.Wait`를 본뜹니다.
2. **서버 모듈**: `src/KspBridge.Server.Modules.<이름>/`
   - `[assembly: KspBridgeModule("<이름>")]`을 붙입니다.
   - `[McpServerToolType]` 클래스에 `[McpServerTool(Name = ...)]` 메서드를 만듭니다.
   - 생성자나 매개변수로 `IBridgeClient`를 받아 `CallAsync("<이름>", "<op>", args)`를 부릅니다.
   - csproj는 `KspBridge.Server.Modules.Wait`를 본뜹니다.
3. 두 프로젝트를 `KspBridge.slnx`에 추가하고 서버 모듈과 Mod 모듈을 게시합니다. 게시는 `src/KspBridge.Server.Modules.*`, `src/KspBridge.Mod.Modules.*` 폴더를 찾아 매니페스트에 넣습니다.

보정·튜닝 기능도 주 기능을 고치지 말고 별도 모듈로 추가합니다.

## 테스트

```powershell
dotnet test KspBridge.slnx
```
