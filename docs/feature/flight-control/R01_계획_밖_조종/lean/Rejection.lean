/-
R01 계획 밖 조종 — 형식 명제 `R01-R22`, `R01-R23`, `R01-R24`, `R01-R26`(거절 우선순위).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델이다. C# 구현이나 게임 동작을
증명하지 않는다. Lean 기본 라이브러리만 쓴다.

요구가 정하지 않은 갈래(`not_ready`일 때의 상태, 형식 오류로 거절된 호출의 처리(`D01_01`),
이 파일이 다루지 않는 요구의 처리, 거절 이유의 문구)는 매개변수로 열어 두었다.
정리는 그 매개변수가 무엇이든 성립한다. 이유 문구는 비어 있지 않다는 것만 가정한다
(요구가 "이유를 돌려준다"고 정하고, 문구는 `C01` 호환 규칙상 정하지 않는다).
-/

namespace Rejection

/-- 응답의 코드(`C01` 오류 표, `docs/features/flight-plan.md` R1·R7·R13). -/
inductive Code where
  | ok
  | notReady
  | badRequest
  deriving DecidableEq

/-- 응답: 코드와 이유. -/
structure Reply where
  code : Code
  reason : String

/-! ## `set_sas`·`set_rcs`·`set_time_warp` -/

/-- 계획 밖 조종 도구 셋. -/
inductive Tool where
  | setSas
  | setRcs
  | setTimeWarp
  deriving DecidableEq

/-- 세 도구의 호출을 판정하는 조건. `rest`는 이 파일이 다루지 않는 입력과 상태 전부다. -/
structure Call (ι : Type) where
  tool : Tool
  /-- `get_flight`가 `not_ready`를 돌려주는 조건(`R01-R23`, `docs/features/flight-observation.md` R7). -/
  notReady : Bool
  /-- 입력이 형식에 맞지 않음(`C01` 각 도구 오류 표의 `bad_request` 줄에 요구사항 ID 없이 적은 경우).
  규칙에는 쓰이지 않는다. 정리가 이 값에 상관없이 성립함을 보이려고 둔다. -/
  formatError : Bool
  /-- 계획 실행 중(`R01` 용어). -/
  planRunning : Bool
  /-- 병진 중(`R01` 용어). -/
  translating : Bool
  /-- `set_time_warp`에 레일 방식(`mode` `rails`이거나 생략)으로 1보다 큰 `rate`를 줌. -/
  railsAboveOne : Bool
  rest : ι

/-- `R01-R24`가 바꾸지 않는다고 정한 다섯 상태(`R01` 용어). -/
structure St (A B C D E : Type) where
  sas : A
  sasMode : B
  rcs : C
  translation : D
  warp : E

/-- 거절 이유 문구. -/
structure Reasons where
  notReady : String
  planRunning : String
  translatingRails : String

structure Reasons.Valid (r : Reasons) : Prop where
  notReady : r.notReady ≠ ""
  planRunning : r.planRunning ≠ ""
  translatingRails : r.translatingRails ≠ ""

/-- 세 도구의 판정 규칙. 순서는 `not_ready`(`R01-R23`, `D01_02`), 계획 실행 중(`R01-R24`),
병진 중 레일 방식 가속(`R01-R22`), 나머지(열어 둠)다.
* `openNR`: `not_ready`일 때의 상태. 요구가 정하지 않는다.
* `openWarp`: `R01-R22`로 거절할 때 배율 상태 밖의 상태. `R01-R22`는 배율 상태만 정한다.
* `openRest`: 형식 오류(`D01_01`)와 그 밖의 요구(`R01-R1`~`R01-R18`)의 처리. -/
def tools {ι A B C D E : Type} (rs : Reasons)
    (openNR : Call ι → St A B C D E → St A B C D E)
    (openWarp : Call ι → St A B C D E → St A B C D E)
    (openRest : Call ι → St A B C D E → Reply × St A B C D E)
    (c : Call ι) (s : St A B C D E) : Reply × St A B C D E :=
  if c.notReady = true then (⟨.notReady, rs.notReady⟩, openNR c s)
  else if c.planRunning = true then (⟨.badRequest, rs.planRunning⟩, s)
  else if c.tool = .setTimeWarp ∧ c.translating = true ∧ c.railsAboveOne = true then
    (⟨.badRequest, rs.translatingRails⟩, { openWarp c s with warp := s.warp })
  else openRest c s

variable {ι A B C D E : Type}

/-- `R01-R23`의 문장: `not_ready` 조건이면 입력이 형식에 맞지 않거나 다른 요구의 거절 조건이
함께 성립해도 `not_ready`와 이유를 돌려준다. -/
def ReqR23 (f : Call ι → St A B C D E → Reply × St A B C D E) : Prop :=
  ∀ c s, c.notReady = true → (f c s).1.code = .notReady ∧ (f c s).1.reason ≠ ""

/-- `R01-R24`의 문장: 계획 실행 중에 부르면 `bad_request`와 이유를 돌려주고 다섯 상태를
바꾸지 않는다. `c.notReady = false`는 `R01-R23`이 `not_ready`를 다른 거절보다 앞에 두는 데서 온다. -/
def ReqR24 (f : Call ι → St A B C D E → Reply × St A B C D E) : Prop :=
  ∀ c s, c.notReady = false → c.planRunning = true →
    (f c s).1.code = .badRequest ∧ (f c s).1.reason ≠ "" ∧ (f c s).2 = s

/-- `R01-R22`의 문장: 병진 중에 `set_time_warp`에 레일 방식으로 1보다 큰 `rate`를 주면
`bad_request`와 이유를 돌려주고 배율 상태를 바꾸지 않는다. `c.notReady = false`는 `R01-R23`에서 온다. -/
def ReqR22 (f : Call ι → St A B C D E → Reply × St A B C D E) : Prop :=
  ∀ c s, c.tool = .setTimeWarp → c.notReady = false → c.translating = true →
    c.railsAboveOne = true →
    (f c s).1.code = .badRequest ∧ (f c s).1.reason ≠ "" ∧ (f c s).2.warp = s.warp

/-! ## `submit_plan`·`submit_wait` -/

/-- 계획 제출을 판정하는 조건. `rest`는 이 파일이 다루지 않는 입력과 상태 전부다. -/
structure SubmitCall (ι : Type) where
  /-- 비행 장면이 준비되지 않음(`docs/features/flight-plan.md` R1의 `not_ready` 조건). -/
  sceneNotReady : Bool
  /-- 활성 기체가 이미 파괴됨(`docs/features/flight-plan.md` R13). -/
  destroyed : Bool
  /-- 병진 중(`R01` 용어). -/
  translating : Bool
  rest : ι

/-- 제출의 응답과 계획을 받았는지. -/
structure SubmitReply where
  reply : Reply
  accepted : Bool

/-- 제출 규칙. `not_ready`(`docs/features/flight-plan.md` R1·R13)를 먼저, 병진 중
거절(`R01-R26`)을 그 뒤에 둔다(`D01_02`). `openRest`는 그 밖의 처리(열어 둠)다. -/
def submit (whyNR whyTr : String) (openRest : SubmitCall ι → SubmitReply)
    (c : SubmitCall ι) : SubmitReply :=
  if c.sceneNotReady = true ∨ c.destroyed = true then ⟨⟨.notReady, whyNR⟩, false⟩
  else if c.translating = true then ⟨⟨.badRequest, whyTr⟩, false⟩
  else openRest c

/-- `docs/features/flight-plan.md` R1의 해당 부분: 비행 장면이 준비되지 않으면 제출을 받지 않고
`not_ready`다. -/
def ReqR1 (f : SubmitCall ι → SubmitReply) : Prop :=
  ∀ c, c.sceneNotReady = true → (f c).reply.code = .notReady ∧ (f c).accepted = false

/-- `docs/features/flight-plan.md` R13: 활성 기체가 이미 파괴된 상태이면 이유와 함께 `not_ready`다. -/
def ReqR13 (f : SubmitCall ι → SubmitReply) : Prop :=
  ∀ c, c.destroyed = true → (f c).reply.code = .notReady ∧ (f c).reply.reason ≠ ""

/-- `R01-R26`의 문장: R1·R13의 `not_ready` 조건이 아닌 병진 중에 제출하면 `bad_request`와
이유를 돌려주고 계획을 받지 않는다. -/
def ReqR26 (f : SubmitCall ι → SubmitReply) : Prop :=
  ∀ c, c.sceneNotReady = false → c.destroyed = false → c.translating = true →
    (f c).reply.code = .badRequest ∧ (f c).reply.reason ≠ "" ∧ (f c).accepted = false

end Rejection

open Rejection

/-- `R01-R23`: 세 도구의 규칙은 열어 둔 갈래가 무엇이든 `R01-R23`을 채운다. -/
theorem «R01-R23» {ι A B C D E : Type} (rs : Reasons) (hv : rs.Valid)
    (openNR : Call ι → St A B C D E → St A B C D E)
    (openWarp : Call ι → St A B C D E → St A B C D E)
    (openRest : Call ι → St A B C D E → Reply × St A B C D E) :
    ReqR23 (tools rs openNR openWarp openRest) := by
  intro c s h
  simp [tools, h, hv.notReady]

/-- `R01-R24`: 세 도구의 규칙은 열어 둔 갈래가 무엇이든 `R01-R24`를 채운다. -/
theorem «R01-R24» {ι A B C D E : Type} (rs : Reasons) (hv : rs.Valid)
    (openNR : Call ι → St A B C D E → St A B C D E)
    (openWarp : Call ι → St A B C D E → St A B C D E)
    (openRest : Call ι → St A B C D E → Reply × St A B C D E) :
    ReqR24 (tools rs openNR openWarp openRest) := by
  intro c s hn hp
  simp [tools, hn, hp, hv.planRunning]

/-- `R01-R22`: 세 도구의 규칙은 열어 둔 갈래가 무엇이든 `R01-R22`를 채운다. -/
theorem «R01-R22» {ι A B C D E : Type} (rs : Reasons) (hv : rs.Valid)
    (openNR : Call ι → St A B C D E → St A B C D E)
    (openWarp : Call ι → St A B C D E → St A B C D E)
    (openRest : Call ι → St A B C D E → Reply × St A B C D E) :
    ReqR22 (tools rs openNR openWarp openRest) := by
  intro c s ht hn htr hra
  cases hp : c.planRunning <;>
    simp [tools, hn, hp, ht, htr, hra, hv.planRunning, hv.translatingRails]

/-- `R01-R26`: 제출 규칙은 열어 둔 갈래가 무엇이든 `R01-R26`을 채우고, 같은 규칙이
`docs/features/flight-plan.md` R1·R13도 함께 채운다(세 요구가 함께 성립한다). -/
theorem «R01-R26» {ι : Type} (whyNR whyTr : String) (h1 : whyNR ≠ "") (h2 : whyTr ≠ "")
    (openRest : SubmitCall ι → SubmitReply) :
    ReqR1 (submit whyNR whyTr openRest) ∧ ReqR13 (submit whyNR whyTr openRest) ∧
      ReqR26 (submit whyNR whyTr openRest) := by
  refine ⟨?_, ?_, ?_⟩
  · intro c h; simp [submit, h]
  · intro c h; simp [submit, h, h1]
  · intro c hs hd ht; simp [submit, hs, hd, ht, h2]
