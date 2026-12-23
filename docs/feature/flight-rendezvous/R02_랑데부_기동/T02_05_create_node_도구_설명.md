---
출처: R02-R12
상태: 끝남
태스크 검토: 끝남(5회차, 2026-12-23)
---

# T02_05 `create_node` 도구 설명

이 태스크가 하는 일: `create_node` 도구 설명만 읽고 `goal.intercept`·`goal.closest`를 쓸 수 있게 설명을 고친다. 서버 모듈의 설명 문장만 바뀌고 동작은 바뀌지 않는다.

의존: `T02_02`, `T02_03`(설명하는 동작이 있어야 한다).

## 읽을 것

- 요구사항: `R02-R12`, `R02-R11`(`intercept`의 시각 입력은 검색 시작 시각)
- 수용 기준: `R02-A13`
- 계약: `C02-I1`
- 기존 코드: `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs`(`create_node`의 설명과 `goal` 매개변수 설명)
- 도구 설명 기준: `docs/feature/tool-guide`의 `D01_02`(응답 필드 이름 목록은 설명에 늘어놓지 않는다)

## 고칠 파일

- `src/KspBridge.Server.Modules.Maneuver/ManeuverTools.cs`: `create_node`의 설명과 `goal` 매개변수 설명.
- 검증 뒤 맞출 문서: `R02_랑데부_기동.md`(`R02-A13`의 "최신 검증", "파일" 절, 번호 대장 `T02_05` 줄), `C02_계약.md`의 `C02-I1` "코드", 검증 보고서 `V02_05_create_node_도구_설명.html`.

## 할 일

### 단계 1: 설명 고치기
1. 설명(영어)에 다음을 더한다.
   - `goal.intercept`: `true`. 지금 목표를 보고 계산한다. 진행 성분만 가진 노드로 목표 10 km 안을 지나게 한다. 두 궤도면이 1°보다 다르면 거절한다. 준 시각(`ut`·`in_s`·`at`)은 노드 시각이 아니라 노드를 찾기 시작하는 시각이다.
   - `goal.closest`: `{ distance_m }`. 지금 목표를 보고 계산한다. 준 시각의 노드로 다음 최근접 거리를 `distance_m`(기본 100 m)에 맞춘다.
   - 두 목표 모두 먼저 `set_target`으로 목표를 정해야 하고, 만든 뒤 `get_target`의 `closest`로 확인한다.
2. 기존 문장 가운데 새 목표에는 맞지 않는 것을 좁힌다: "A goal is met … within 1 m"는 원지점·근지점·원궤도 목표의 말로, "The time must be after now and after the last node"는 노드 시각의 말로(`intercept`는 검색 시작 시각) 읽히게 쓴다. `bad_request` 문장에는 목표가 필요한 두 목표의 거절(목표 없음·천체·다른 영향권·착륙 목표·열린 기준 궤도, 해를 찾지 못함)을 더한다.
3. `goal` 매개변수 설명에 `intercept`·`closest`를 더한다.

확인: `dotnet build KspBridge.slnx` 오류 0, `dotnet test KspBridge.slnx` 실패 0.

### 단계 2: 게시 확인과 문서 맞춤
1. 아래 "검증 방법"을 한다.
2. "고칠 파일"의 문서를 맞춘다.

확인: `V02_05`에 판정이 있다.

## 위험

없음

## 검증 방법

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R02-A13` | 직접 호출 | `create_node`의 도구 설명 | `dotnet publish src/KspBridge.Server.Modules.Maneuver`(게시 전에 Bizadm MCP rule `dotnet/self-contained-publish.md`를 읽는다). 세션의 설명이 옛것이면 사람이 `/mcp`로 다시 연결한다 | 세션의 도구 목록에서 `create_node` 설명과 `goal` 설명을 읽는다(ToolSearch) | `intercept`·`closest`가 목표를 보고 계산한다는 것, `intercept`는 진행 성분만 쓰고 궤도면이 1°보다 다르면 거절한다는 것, `closest.distance_m`의 기본값 100 m, 먼저 `set_target`, 만든 뒤 `get_target`의 `closest`로 확인하라는 것이 같은 뜻으로 있다 |

## 원칙 점검

- 적용 규칙: `workflow/spec-driven.md`와 하위 문서, `workflow/code-naming.md`, `dotnet/self-contained-publish.md`, `workflow/mcp-verification.md`, `workflow/repository-content.md`, `git/commit-message.md`(`feat: [flight-rendezvous/T02_05] #48 …`)
- 충돌: 없음
