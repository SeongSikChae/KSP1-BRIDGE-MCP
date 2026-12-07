---
출처: R01-R13, D01_01
상태: 끝남
태스크 검토: 건너뜀(2026-12-08, 사용자 요청: T01_03·T01_05 고침 뒤 4회차 없이 확인)
구현 후 검토: 중단(1회차, 2026-12-08, 사용자 요청)
---

# T01_06 ReadMe 도구 표에 조회 도구 더하기

이 태스크가 하는 일: `ReadMe.md` "도구" 절의 표에 여섯 조회 도구(`list_event_types`, `list_plan_fields`, `list_flight_fields`, `list_node_fields`, `list_check_fields`, `list_measure_fields`)를 더한다(`R01-R13`). 표 밖의 문장과 기존 줄은 바꾸지 않는다(`R01` "범위 밖").

이 태스크가 없으면: 사용자가 `ReadMe.md`의 도구 표만 봐서는 여섯 조회 도구가 있다는 것도, 어느 서버 모듈에 있는지도 알 수 없다.

## 읽을 것

- 요구사항: `R01-R13`. 조회 도구와 서버 모듈을 정한 `R01-R6`~`R01-R11`
- 수용 기준: `R01-A32`
- 결정: `D01_01`(표 판정은 이름만 본다: 줄이 하나든 여럿이든, 모듈 칸이 어떻든 도구 칸에 이름이 있으면 된다)
- `R01` "범위 밖"(`ReadMe.md`에서 도구 표에 조회 도구를 더하는 것 밖의 문장 변경)

## 고칠 파일

| 파일 | 바꾸는 것 |
| --- | --- |
| `ReadMe.md` | "도구" 절의 표에 아래 단계 1의 여섯 줄을 더한다. 기존 줄과 표 밖의 문장은 바꾸지 않는다. 줄바꿈과 인코딩은 파일 그대로 둔다 |
| `docs/feature/tool-guide/R01_도구_설명_기준과_목록_조회/V01_06_ReadMe_도구_표에_조회_도구_더하기.html` | 새로 만듦: 검증 결과 |
| `docs/feature/tool-guide/R01_도구_설명_기준과_목록_조회/R01_도구_설명_기준과_목록_조회.md` | 검증 뒤: 번호 대장(`T01_06` 끝남), `R01-A32`의 "최신 검증" 칸, `R01-R13`의 반영 |

## 할 일

### 단계 1: 표에 여섯 줄을 더한다(`R01-R13`)

표의 열은 도구, 모듈, 설명이다. 모듈 칸은 조회 도구를 정한 요구사항(`R01-R6`~`R01-R11`)이 적은 서버 모듈이다. 줄은 조회 도구마다 하나씩 두고, 아래 위치에 끼운다. 설명 칸의 문구는 `R01-A32`가 판정하지 않는다.

| 끼울 위치 | 도구 칸 | 모듈 칸 | 설명 칸 |
| --- | --- | --- | --- |
| `get_flight_events` 줄 바로 아래 | `list_event_types` | core | `get_flight_events`의 이벤트 종류와 이벤트 필드의 이름·뜻 |
| 위 줄 바로 아래 | `list_plan_fields` | core | `get_plan`·`submit_plan`의 응답 필드, 계획 종료 사유, `abort_on` 키의 이름·뜻 |
| `get_flight` 줄 바로 아래 | `list_flight_fields` | flight | `get_flight`의 응답 필드(`include`로 더하는 부분 포함)의 이름·뜻 |
| `check_ship` 줄 바로 아래 | `list_check_fields` | check | `check_ship`의 응답 필드와 경고 코드의 이름·뜻 |
| `get_measurement` 줄 바로 아래 | `list_measure_fields` | measure | `measure_start`·`get_measurement`의 측정 항목과 응답 필드의 이름·뜻 |
| `create_node`, `get_nodes`, `delete_node` 줄 바로 아래 | `list_node_fields` | maneuver | `create_node`·`get_nodes`의 응답 필드의 이름·뜻 |

`ReadMe.md`에는 기존 줄과 같은 모양(`| 도구 칸 | 모듈 칸 | 설명 칸 |`)으로 쓴다. 도구 칸의 이름은 백틱으로 감싼다.

확인: `git diff --numstat ReadMe.md`가 더한 줄 6, 지운 줄 0을 보인다(`6	0	ReadMe.md`). `git diff ReadMe.md`에서 바뀐 곳이 위 여섯 줄뿐이다.

### 단계 2: 확인하고 문서를 맞춘다

아래 검증 방법 표대로 확인하고, "고칠 파일"의 문서를 맞춘다.

확인: 검증 보고서 `V01_06`에 `R01-A32`의 판정이 있다.

## 위험

- 선행: 여섯 조회 도구를 만드는 `T01_07`~`T01_12`가 모두 끝나 여섯 도구가 서버 모듈로 게시된 뒤에 한다. 먼저 끝내면 `ReadMe.md`가 없는 도구를 소개한다. 번호는 실행 순서가 아니므로 이 확인이 순서를 지킨다. 단계 1 앞에서 대화를 보지 않은 새 서브에이전트가 ToolSearch `select:mcp__kspbridge__list_event_types,mcp__kspbridge__list_plan_fields,mcp__kspbridge__list_flight_fields,mcp__kspbridge__list_node_fields,mcp__kspbridge__list_check_fields,mcp__kspbridge__list_measure_fields`로 여섯 정의가 받아지는지 본다. 하나라도 없으면 같은 세션의 클라이언트 도구 목록이 갱신되지 않은 것일 수 있으므로 별도 Claude 세션(새 MCP 연결. `start_session`, 읽기 전용으로 같은 체크아웃을 쓴다)의 새 서브에이전트가 같은 방법으로 본다. 거기서도 없으면 시작하지 않고 멈춰 사용자에게 알린다. 사용자에게 다시 연결을 부탁하지 않는다.
- `ReadMe.md`는 줄바꿈이 CRLF인 작업 사본이다(저장소 안에서는 LF로 보관). 줄을 더하는 도구가 줄바꿈을 바꾸면 `git diff --numstat`의 건수가 6보다 커진다. 알아채는 방법은 단계 1의 확인이다.

## 검증 방법

명령은 PowerShell로 저장소 루트에서 실행한다.

| 수용 기준 | 종류 | 대상 | 전제 | 순서 | 기대 결과 |
| --- | --- | --- | --- | --- | --- |
| `R01-A32` | 실행 | `ReadMe.md` "도구" 절의 표 | 단계 1을 마침 | 아래 명령을 실행한다 | 여섯 이름 모두 `True`가 나온다 |

```powershell
$lines = Get-Content -Encoding utf8 ReadMe.md
$i = [array]::IndexOf($lines, '## 도구')
$table = @(); $started = $false
foreach ($l in $lines[($i+1)..($lines.Count-1)]) { if ($l -like '|*') { $started = $true; $table += $l } elseif ($started) { break } }
$cells = $table | ForEach-Object { ($_ -split '\|')[1] }
'list_event_types','list_plan_fields','list_flight_fields','list_node_fields','list_check_fields','list_measure_fields' | ForEach-Object { "$_ : " + [bool]($cells | Select-String -SimpleMatch ('`' + $_ + '`')) }
```

- 이 명령은 표의 첫 칸(도구 칸)에서 백틱으로 감싼 이름을 찾는다. 더하기 전의 `ReadMe.md`에서 돌리면 여섯 이름 모두 `False`가 나오고, 기존 이름(예: `get_plan`)은 `True`가 나온다(이 문서를 쓸 때 확인).

## 원칙 점검

- 적용 규칙:
  - Bizadm MCP rule `workflow/spec-driven.md`와 하위 문서(`spec-driven-documents.md`, `spec-driven-templates.md`, `spec-driven-review.md`): 승인된 `R01-R13`만 구현하고, 수용 기준을 새로 만들지 않으며, 검증은 이 표대로 한다.
  - `workflow/repository-content.md`: `ReadMe.md`와 이 문서에 이 PC의 경로·사용자 이름을 쓰지 않는다.
  - `git/commit-message.md`: 커밋 제목은 `<type>: [tool-guide/T01_06] #72 <subject>` 형식으로 쓴다(`<type>`은 커밋할 때 정한다. 커밋은 사용자 승인 뒤).
  - `shell/powershell-windows.md`: 명령은 PowerShell로 쓰고 파일을 읽을 때 인코딩을 `utf8`로 밝힌다.
  - 전역 사용자 규칙 `mcp-verification.md`: 조회 도구가 게시돼 있는지는 실제 `mcp__kspbridge__*` 도구 목록으로 본다.
  - 전역 사용자 규칙 `language-preference.md`: 문서와 보고는 한국어.
- 충돌: 없음. `R01` "범위 밖"에 따라 `ReadMe.md`의 다른 문장(예: 도구 표 밖의 `get_plan` 진행 값 안내)은 바꾸지 않는다.
