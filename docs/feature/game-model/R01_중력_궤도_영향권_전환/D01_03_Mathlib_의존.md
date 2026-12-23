---
상태: 유효
---

# D01_03 Mathlib 의존

## 상황

궤도의 정의와 정리에는 제곱근·삼각함수·미분이 필요한데 Lean 기본 라이브러리에는 이것들의 정리가 없어, Mathlib에 기댈지 정해야 했다(2026-12-23). 태스크를 쓰면서는 새 워크트리에 없는 패키지를 빌드할 `lean/`에 어떻게 둘지도 정해야 했다(2026-12-23). 관련 항목: `R01` "파일"의 `lean/`. 자동 결정 모드의 Orchestrator가 골랐다.

## 전제

| 전제 | 출처 | 확인 |
| --- | --- | --- |
| 1. Mathlib 태그 `v4.37.1`이 이 저장소가 쓰는 Lean 4.37.1에서 빌드에 쓰이고, 제곱근·삼각함수·쌍곡선 함수·미분의 정리가 있다 | `R01`의 `lean/`에서 `lake build OrbitModel OrbitRequirements`(종료 0) | 실행 |
| 2. Mathlib과 그 의존 패키지의 폴더는 약 7.6 GB다 | 이 PC에 받아 둔 패키지 폴더의 크기를 잼 | 실행 |
| 3. 같은 저장소의 작업 트리 가운데 `R01`의 `lake-manifest.json`과 패키지 리비전이 모두 같은 패키지 폴더를 가진 것이 있다 | `git worktree list`의 작업 트리마다 `docs/feature/*/*/lean/.lake/packages`를 찾아 패키지별 `.git/HEAD`를 비교 | 실행 |
| 4. 패키지 폴더를 복사하면 원격에서 받지 않고 `R01`의 `lean/`이 빌드된다 | `lean/` 사본에 패키지를 복사하고 원격 git과 프록시를 막은 채 `lake build OrbitModel OrbitRequirements`(종료 0) | 실행 |
| 5. 복사할 작업 트리의 드라이브에 전제 2의 크기가 들어갈 빈 공간이 있다 | 이 작업 트리가 있는 드라이브의 빈 공간을 잼 | 실행 |
| 6. 복사한 패키지 폴더는 git이 추적하지 않는다 | `R01`의 `lean/.gitignore`의 `/.lake/` | 읽음 |

## 결정

- `R01`의 `lean/`만 Mathlib 태그 `v4.37.1`에 기댄다. `R02`의 `lean/`은 기본 라이브러리만 쓴다. Orchestrator가 고름(자동)
- 그래서 `R01`이나 `R01`을 의존하는 스펙을 새 clone이나 새 워크트리에서 처음 빌드하려면 전제 2의 패키지가 있어야 한다.
- 이번 작업에서는 새로 내려받지 않고 이 PC에 받아 둔 것을 쓴다. Orchestrator가 고름(자동)
- 받아 둔 패키지 폴더는 `R01`의 `lean/.lake/packages`로 복사해서 쓰고, 원본 폴더는 읽기만 한다. Orchestrator가 고름(자동)

## 이유

아래는 Orchestrator의 자동 결정 기록(작업 문서, 2026-12-23)에 적힌 이유이며, 사용자가 말한 이유가 아니다.

- 제곱근·삼각함수·미분이 필요하다.
- flight-rendezvous 영역의 Lean 프로젝트와 같은 버전이다.
- 내려받기에는 사람의 허락이 필요하다.
- 패키지 폴더를 복사하는 것은 작성 역할이 추천했고, 접합하는 안과 목적이 같다.

## 버린 안

- 기본 라이브러리만 쓰는 안.
- 패키지 폴더를 복사하지 않고 `lean/.lake/packages`를 원본 폴더를 가리키는 접합(junction)으로 만드는 안.

## 경위

- 없음

## 코드

- `lean/lakefile.toml`의 `[[require]]` `mathlib`, `lean/lake-manifest.json`
