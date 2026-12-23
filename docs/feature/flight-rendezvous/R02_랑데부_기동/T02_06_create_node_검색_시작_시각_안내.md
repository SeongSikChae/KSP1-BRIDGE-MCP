---
출처: R02-R14, D02_01
상태: 끝남
태스크 검토: 끝남(5회차, 2026-12-23)
---

# T02_06 `create_node` 검색 시작 시각 안내

이 태스크가 하는 일: `goal.intercept`의 검색 시작 시각이 마지막 노드보다 뒤가 아니면 실행하지 못할 수 있는 노드가 나온다는 것과 그것을 피하는 법을 `create_node` 도구 설명만 읽고 알 수 있게 한다. 서버 모듈의 설명 문장만 바뀌고 동작은 바뀌지 않는다.

의존: `T02_05`(고칠 설명 문장이 있어야 한다).

## 읽을 것

- 요구사항: `R02-R14`, `R02-R12`(같은 설명이 계속 채워야 한다), `R02-R11`(`intercept`의 시각 입력은 검색 시작 시각)
- 수용 기준: `R02-A18`, `R02-A13`
- 결정: `D02_01`(새 노드가 마지막 노드 바로 뒤에 놓이는 경우. 전제 13·14)
- 계약: 없음(입력·출력이 바뀌지 않는다)
- 기존 코드: `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs`(`create_node`의 설명과 매개변수 설명)
- 도구 설명 기준: `docs/feature/tool-guide`의 `R01-R1`·`D01_02`(설명에는 사용법을 적고, 응답 필드 이름은 사용법 문장이 쓰는 것만 든다)

## 고칠 파일

- `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs`: `create_node`의 설명 가운데 `goal.intercept`의 시각 입력을 말하는 문장.
- 검증 뒤 맞출 문서: `R02_랑데부_기동.md`(`R02-R14`의 상태, `R02-A18`·`R02-A13`의 "최신 검증", 번호 대장 `T02_06` 줄), `D02_01`의 "코드"(`ManeuverTools.cs`), 검증 보고서 `V02_06_create_node_검색_시작_시각_안내.html`.

## 할 일

### 단계 1: 설명 고치기
1. 설명에서 다음 문장을 찾는다(문자열이 여러 줄로 나뉘어 있다).

   > With goal.intercept the time given is not the node time but where the search for the node starts, and may be earlier than the last node.

2. 그 문장을 다음으로 바꾼다(`R02-R14`).

   > With goal.intercept the time given is not the node time but where the search for the node starts. When that start is not after the last node, the new node can be placed right after the last node and then may not be runnable, because the last node's burn can end after the new node's time (a burn starts half its estimated burn_time_s before its node's ut, see get_nodes, and runs past it). So when there is a node, give a start after it that leaves time to finish the last node's burn and to get ready for the new node's burn.

3. 설명의 다른 문장과 매개변수 설명(`ut`·`in_s`·`at`·`goal`)은 바꾸지 않는다.

확인: `dotnet build src/KspBridge.Server.Modules.Maneuver` 오류 0.

### 단계 2: 게시 확인과 문서 맞춤
1. 아래 "검증 방법"을 한다.
2. "고칠 파일"의 문서를 맞춘다.

확인: `V02_06`에 `R02-A18`·`R02-A13`의 판정이 있다.

## 위험

- `dotnet publish src/KspBridge.Server.Modules.Maneuver`는 서버 모듈 전부를 `ServerModulesDirs`에 다시 배포한다(`Directory.Build.targets`의 `KspPublishServerModules`). 실행 중인 서버가 새 세대를 읽으므로, 같은 서버로 다른 확인이 돌고 있으면 그것이 끝난 뒤에 게시한다.
- 게시한 뒤에도 세션의 도구 설명이 옛것일 수 있다. 읽은 설명을 `ManeuverTools.cs`와 견주어 알아채고, 다르면 사람이 `/mcp`로 다시 연결한다. 옛 설명으로는 판정하지 않는다.

## 검증 방법

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R02-A18` | 직접 호출 | `create_node`의 도구 설명과 매개변수 설명 | 단계 1을 마침. 실행 중인 `kspbridge` 서버 | 1. `get_status`로 `server.generation`을 적는다. 2. `dotnet publish src/KspBridge.Server.Modules.Maneuver`(게시 전에 Bizadm MCP rule `dotnet/self-contained-publish.md`를 읽는다). 3. `get_status`를 다시 읽는다. 4. ToolSearch `select:mcp__kspbridge__create_node`로 설명과 매개변수 설명을 읽는다. 세션의 설명이 옛것이면 사람이 `/mcp`로 다시 연결한 뒤 다시 읽는다 | `server.generation`이 1에서 적은 값보다 크고 `server.last_error`가 null이다. 설명에 다음이 같은 뜻으로 있다: 검색 시작 시각이 마지막 노드의 시각보다 뒤가 아니면 새 노드가 마지막 노드 바로 뒤에 놓일 수 있음, 그러면 마지막 노드의 연소가 새 노드의 시각을 지나 끝나 새 노드를 실행하지 못할 수 있음("실행할 수 없다"는 단정이면 미달), 노드가 있으면 마지막 노드의 연소를 끝내고 새 노드의 연소를 준비할 시간을 두고 검색 시작 시각을 주라는 것. 검색 시작 시각이 마지막 노드보다 일러도 된다는 문장은 이 주의 없이 남아 있지 않다 |
| `R02-A13` | 직접 호출 | `create_node`의 도구 설명 | `R02-A18` 행의 순서 1~4를 마침 | `R02-A18` 행에서 읽은 설명과 `goal` 설명을 본다 | `intercept`·`closest`가 목표를 보고 계산한다는 것, `intercept`는 진행 성분만 쓰고 궤도면이 1°보다 다르면 거절한다는 것, `closest.distance_m`의 기본값 100 m, 먼저 `set_target`, 만든 뒤 `get_target`의 `closest`로 확인하라는 것이 같은 뜻으로 있다 |

## 원칙 점검

- 적용 규칙: `workflow/spec-driven.md`와 하위 문서, `workflow/code-naming.md`, `dotnet/self-contained-publish.md`, `workflow/mcp-verification.md`(설명 판정은 MCP 도구 목록으로 읽은 것으로만), `workflow/repository-content.md`, `git/commit-message.md`(`feat: [flight-rendezvous/T02_06] #48 …`)
- 충돌: 없음
