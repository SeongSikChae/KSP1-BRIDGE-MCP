/-
R01 목표 지정과 상대 관측 — 형식 명제 `R01-R6`(`set_target` 입력 규칙 위반의 거절).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델(`model`)이다. C# 구현이나 게임 동작을
증명하지 않는다. 구현이 이 관계(`rel`)를 지키는지는 오라클 실행 파일 `oracle-R01-R6`
(`Oracles/R01R6.lean`)로 판정한다. Lean 기본 라이브러리만 쓴다.

모델로 옮긴 것과 출처:
* 입력은 `set_target` 요청 하나의 입력 사실이다: `C01-I2`의 네 입력(`vessel_id`, `part_id`,
  `module_index`, `body`)마다 주었는지와 준 값의 JSON 형, 그리고 네 이름 밖의 입력 이름이 있는지.
  JSON `null`을 준 것은 주지 않은 것으로 본다(`C01` 머리말).
* 입력 규칙은 `C01-I2`의 입력 표(형과 범위)와 "입력 규칙" 줄(조합, 모르는 입력 이름)이다.
* 출력은 그 요청에 대한 응답이 `bad_request`인지와, `bad_request`이면 목표가 바뀌었는지다.
* `R01-R6`은 입력 규칙에 맞지 않는 요청만 정한다. 입력 규칙에 맞는 요청의 응답은 이 관계가 정하지 않는다
  (`R01-R3`~`R01-R5`, `R01-R7`, `R01-R10`, `R01-R11`이 정한다).
-/

namespace Request

/-- 입력 하나에 준 값(`C01-I2`). -/
inductive Val where
  /-- 주지 않았거나 JSON `null`을 줌. -/
  | absent
  /-- 정수인 JSON 수. -/
  | int (n : Int)
  /-- 정수가 아닌 JSON 수. -/
  | frac
  /-- JSON 문자열. -/
  | str
  /-- 참·거짓, 객체, 배열. -/
  | other

/-- `set_target` 요청 하나의 입력 사실. -/
structure Req where
  vesselId : Val
  partId : Val
  moduleIndex : Val
  body : Val
  /-- 네 이름 밖의 입력 이름이 있음. -/
  unknown : Bool

/-- 주지 않음. -/
def Val.isAbsent : Val → Bool
  | .absent => true
  | .int _ => false
  | .frac => false
  | .str => false
  | .other => false

/-- 0 이상 4294967295 이하의 정수(`C01-I2`의 `vessel_id`·`part_id`). -/
def Val.isId : Val → Bool
  | .int n => decide (0 ≤ n) && decide (n ≤ 4294967295)
  | .absent => false
  | .frac => false
  | .str => false
  | .other => false

/-- 0 이상의 정수(`C01-I2`의 `module_index`). -/
def Val.isIndex : Val → Bool
  | .int n => decide (0 ≤ n)
  | .absent => false
  | .frac => false
  | .str => false
  | .other => false

/-- 문자열(`C01-I2`의 `body`). -/
def Val.isStr : Val → Bool
  | .str => true
  | .absent => false
  | .int _ => false
  | .frac => false
  | .other => false

/-- `C01-I2`의 입력 규칙: 모르는 입력 이름이 없고, `vessel_id`만 주거나, `part_id`와 `module_index`를
함께 주거나, `body`만 주며, 준 값이 그 입력의 형과 범위에 맞는다. -/
def valid (r : Req) : Bool :=
  !r.unknown &&
    ((r.vesselId.isId && r.partId.isAbsent && r.moduleIndex.isAbsent && r.body.isAbsent) ||
     (r.vesselId.isAbsent && r.partId.isId && r.moduleIndex.isIndex && r.body.isAbsent) ||
     (r.vesselId.isAbsent && r.partId.isAbsent && r.moduleIndex.isAbsent && r.body.isStr))

/-- 응답. -/
inductive Out where
  /-- `bad_request`. `targetChanged`는 그 처리로 목표가 바뀌었는지다. -/
  | badRequest (targetChanged : Bool)
  /-- `bad_request`가 아닌 응답(성공, `not_ready`). -/
  | other

/-- 목표를 바꾸지 않은 `bad_request`다. -/
def Out.isCleanBadRequest : Out → Bool
  | .badRequest changed => !changed
  | .other => false

/-! ## 요구의 문장 -/

/-- `R01-R6`의 문장: 입력이 `C01-I2`의 입력 규칙에 맞지 않으면, `bad_request`로 거절하고 목표를
바꾸지 않는다. -/
def rel (r : Req) (o : Out) : Prop :=
  valid r = false → o.isCleanBadRequest = true

instance (r : Req) (o : Out) : Decidable (rel r o) := by
  unfold rel; infer_instance

/-! ## 규칙 -/

/-- 입력 규칙 검사. 맞지 않으면 목표를 건드리지 않고 `bad_request`, 맞으면 다음 검사로 넘긴다
(이 모델에서는 `other`). -/
def model (r : Req) : Out :=
  if valid r then .other else .badRequest false

/-! ## 오라클 입력 생성 -/

/-- 64비트 선형 합동 수열의 한 걸음. -/
def lcg (s : Nat) : Nat := (s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64

/-- 경계 값을 자주 내는 정수. -/
def intOf (n : Nat) : Int :=
  match n % 8 with
  | 0 => 0
  | 1 => -1
  | 2 => 4294967295
  | 3 => 4294967296
  | 4 => 7
  | 5 => 123456
  | 6 => -4294967296
  | _ => 1

/-- 주지 않음을 가장 자주, 정수를 그다음으로 낸다. -/
def valOf (n : Nat) : Val :=
  match n % 8 with
  | 0 | 1 | 2 => .absent
  | 3 | 4 => .int (intOf (n / 8))
  | 5 => .str
  | 6 => .frac
  | _ => .other

/-- 시드로 정해지는 입력. 입력의 크기가 정해져 있어 크기 상한은 쓰지 않는다. -/
def gen (seed _size : Nat) : Req :=
  let s1 := lcg seed
  let s2 := lcg s1
  let s3 := lcg s2
  let s4 := lcg s3
  let s5 := lcg s4
  { vesselId := valOf (s1 / 65536), partId := valOf (s2 / 65536),
    moduleIndex := valOf (s3 / 65536), body := valOf (s4 / 65536),
    unknown := s5 / 65536 % 6 == 0 }

end Request

open Request

/-- `R01-R6`: 입력 규칙 검사는 어떤 요청에서든 `R01-R6`의 관계를 채운다. -/
theorem «R01-R6» : ∀ r : Req, rel r (model r) := by
  intro r h
  simp [model, h, Out.isCleanBadRequest]
