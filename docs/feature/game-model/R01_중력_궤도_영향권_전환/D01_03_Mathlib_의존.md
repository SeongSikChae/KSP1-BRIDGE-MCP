---
상태: 유효
---

# D01_03 Mathlib 의존

## 상황

궤도의 정의와 정리에는 제곱근·삼각함수·미분이 필요한데 Lean 기본 라이브러리에는 이것들의 정리가 없어, Mathlib에 기댈지 정해야 했다(2026-12-23). 새 워크트리에 없는 패키지를 빌드할 `lean/`에서 어떻게 쓸지도 정해야 했다(2026-12-23). 관련 항목: `R01` "파일"의 `lean/`. 자동 결정 모드의 Orchestrator가 골랐다.

사용자 말(2026-12-23): "Mathlib이 필요하면 Bizadm MCP Tool 쪽에 있음".

## 전제

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| 1. Mathlib 태그 `v4.37.1`이 이 저장소가 쓰는 Lean 4.37.1에서 빌드에 쓰이고, 제곱근·삼각함수·쌍곡선 함수·미분의 정리가 있다 | `R01`의 `lean/`에서 `lake build OrbitModel OrbitRequirements`(종료 0) | 실행 |
| 2. Mathlib과 그 의존 패키지의 폴더는 약 7.6 GB다 | 이 PC에 받아 둔 패키지 폴더의 크기를 잼 | 실행 |
| 6. `lean/.lake/` 아래는 git이 추적하지 않는다 | `R01`의 `lean/.gitignore`의 `/.lake/` | 읽음 |
| 7. MCP 도구 `mathlib-4.37.1`은 `R01`의 `lake-manifest.json`과 리비전이 같은 빌드된 패키지를 공유 폴더에 두고, `use-mathlib.ps1`로 Lake 프로젝트에 연결한다. 연결은 프로젝트의 `.lake/package-overrides.json`만 만들고 패키지를 복사하지 않는다 | MCP 도구 문서 `mathlib-4.37.1`, `lean/` 사본에서 `use-mathlib.ps1` 실행 | 실행 |
| 8. 그렇게 연결하면 `R01`의 `lean/`이 빌드되고 `lake-manifest.json`은 바뀌지 않는다 | `lean/` 사본에서 `lake build OrbitModel OrbitRequirements`(종료 0)와 매니페스트 해시 비교 | 실행 |

## 결정

- `R01`의 `lean/`만 Mathlib 태그 `v4.37.1`에 기댄다. `R02`의 `lean/`은 기본 라이브러리만 쓴다. Orchestrator가 고름(자동)
- 그래서 `R01`이나 `R01`을 의존하는 스펙을 새 clone이나 새 워크트리에서 처음 빌드하려면 전제 2의 패키지가 있어야 한다.
- 패키지는 새로 내려받거나 복사하지 않고, MCP 도구 `mathlib-4.37.1`의 공유 폴더에 연결해 쓴다. 그 도구 문서가 금지한 명령은 쓰지 않는다. Orchestrator가 고름(자동)

## 이유

아래는 Orchestrator의 자동 결정 기록(작업 문서, 2026-12-23)에 적힌 이유이며, 사용자가 말한 이유가 아니다.

- 제곱근·삼각함수·미분이 필요하다.
- flight-rendezvous 영역의 Lean 프로젝트와 같은 버전이다.
- 내려받기에는 사람의 허락이 필요하다.
- 공유 폴더에 연결하는 것: 사용자가 Mathlib이 있는 곳으로 알려 주었고, 네트워크 없이 빌드된다.

## 버린 안

- 기본 라이브러리만 쓰는 안.
- 패키지 폴더를 복사하지 않고 `lean/.lake/packages`를 원본 폴더를 가리키는 접합(junction)으로 만드는 안.
- 같은 저장소의 다른 작업 트리에 받아 둔 패키지 폴더를 `lean/.lake/packages`로 복사하는 안.

## 경위

- 2026-12-23: 처음에는 같은 저장소의 다른 작업 트리에 받아 둔 패키지 폴더를 복사해 쓰기로 했고, `T01_01`은 그렇게 적혀 있다. 사용자가 공유 Mathlib을 알려 주어 연결해 쓰는 것으로 바꿨다. Orchestrator가 고름(자동)

## 코드

- `lean/lakefile.toml`의 `[[require]]` `mathlib`, `lean/lake-manifest.json`
