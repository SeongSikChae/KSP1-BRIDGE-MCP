/-
R01 목표 지정과 상대 관측 — 형식 명제 `R01-R7`(지정할 수 없는 대상의 거절과 그 이유).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델(`model`)이다. C# 구현이나 게임 동작을
증명하지 않는다. 구현이 이 관계(`rel`)를 지키는지는 오라클 실행 파일 `oracle-R01-R7`
(`Oracles/R01R7.lean`)로 판정한다. Lean 기본 라이브러리만 쓴다.

모델로 옮긴 것과 출처:
* 입력은 `C01-I2`의 입력 규칙에 맞는 `set_target` 요청 하나가 가리킨 대상에 대한 사실이다.
  요청이 가리키는 것(기체 id, 부품 id와 모듈 번호, 천체 이름)마다, `R01-R7` 괄호 안의 경우와
  `R01` 용어 "지정할 수 있는 기체·포트·천체"를 가르는 사실만 둔다.
  이 사실들은 활성 기체가 있는 비행 장면을 전제로 한다(`R01` 용어가 활성 기체로 정의된다).
* 이유는 `R01-R7` 괄호 안의 경우를 그대로 묶은 여섯이다. 이유를 알리는 문구는 정하지 않는다
  (`C01` 호환 규칙). 출력의 이유는 구현의 오류 메시지가 알리는 이유다.
* 출력은 응답이 `bad_request`인지, 그 메시지가 알리는 이유, 그 처리로 목표가 바뀌었는지다.
* 대상이 지정할 수 있는 것이면 `R01-R7`은 응답을 정하지 않는다.
* 한 대상에 이유가 둘 이상 맞으면(활성 기체의 부품이면서 도킹 포트 모듈이 아닌 모듈 번호, 활성 기체의 부품이면서 거리보다 먼 도킹 포트 모듈) 그 가운데
  하나를 알리면 된다. 계획이 실행되는 동안(`R01-R10`)과 겹칠 때 두 이유를 함께 알리는지는 이 관계가 다루지
  않는다(입력에 계획 상태가 없다).
-/

namespace Designation

/-- 기체 id가 가리키는 기체. -/
inductive VesselFact where
  /-- 그 기체 id의 기체가 게임 기체 목록에 없다. -/
  | missing
  /-- 활성 기체다. -/
  | active
  /-- 활성 기체가 아닌 기체다(지정할 수 있는 기체). -/
  | other

/-- 부품 id와 모듈 번호가 가리키는 것. -/
inductive PartFact where
  /-- 그 부품 id의 부품이 어느 기체에도 없다. -/
  | missing
  /-- 불러오지 않은 기체에 있던 부품이다. -/
  | unloaded
  /-- 불러온 기체의 부품이다. `active`는 그 기체가 활성 기체인지, `dockingPort`는 그 모듈 번호의 모듈이
  도킹 포트 모듈인지(그 번호의 모듈이 없으면 거짓)다. `far`는 그 모듈이 도킹 포트 모듈이고 그 노드 변환이
  `R01` 용어 "지정할 수 있는 포트"의 거리보다 먼지다(도킹 포트 모듈이 아니면 거짓). -/
  | loaded (active : Bool) (dockingPort : Bool) (far : Bool)

/-- 천체 이름이 가리키는 천체. -/
inductive BodyFact where
  /-- 그 이름의 천체가 없다. -/
  | missing
  /-- 활성 기체 궤도의 천체다. -/
  | main
  /-- 활성 기체 궤도의 천체의 조상 천체 가운데 궤도를 가진 천체(천체 계층의 뿌리 천체가 아닌 것)다. -/
  | ancestor
  /-- 그 밖의 천체다(지정할 수 있는 천체). 조상 천체이더라도 천체 계층의 뿌리 천체는 여기 든다. -/
  | other

/-- 요청이 가리킨 대상. -/
inductive Target where
  | vessel (f : VesselFact)
  | port (f : PartFact)
  | body (f : BodyFact)

/-- `R01-R7` 괄호 안의 경우. -/
inductive Reason where
  /-- 없는 기체 id·부품 id·천체 이름. -/
  | missing
  /-- 활성 기체나 그 부품. -/
  | active
  /-- 불러오지 않은 기체의 부품. -/
  | unloaded
  /-- 도킹 포트 모듈이 아닌 모듈 번호. -/
  | notDockingPort
  /-- `R01` 용어 "지정할 수 있는 포트"의 거리보다 먼 도킹 포트 모듈. -/
  | tooFar
  /-- 지정할 수 있는 천체가 아닌 천체. -/
  | notTargetableBody

/-- 이유의 번호(같은 이유인지 가르는 데 쓴다). -/
def Reason.idx : Reason → Nat
  | .missing => 0
  | .active => 1
  | .unloaded => 2
  | .notDockingPort => 3
  | .notTargetableBody => 4
  | .tooFar => 5

/-- 대상에 맞는 이유 전부. 빈 목록이면 지정할 수 있는 대상이다(`R01` 용어). -/
def reasons : Target → List Reason
  | .vessel .missing => [.missing]
  | .vessel .active => [.active]
  | .vessel .other => []
  | .port .missing => [.missing]
  | .port .unloaded => [.unloaded]
  | .port (.loaded a d f) =>
    (if a then [Reason.active] else []) ++ (if d then [] else [Reason.notDockingPort]) ++
      (if f then [Reason.tooFar] else [])
  | .body .missing => [.missing]
  | .body .main => [.notTargetableBody]
  | .body .ancestor => [.notTargetableBody]
  | .body .other => []

/-- 응답. -/
inductive Out where
  /-- `bad_request`. `reason`은 오류 메시지가 알리는 이유(알 수 없으면 `none`), `targetChanged`는 그 처리로
  목표가 바뀌었는지다. -/
  | badRequest (reason : Option Reason) (targetChanged : Bool)
  /-- `bad_request`가 아닌 응답. -/
  | other

/-- 목표를 바꾸지 않은 `bad_request`이고, 알린 이유가 `rs` 가운데 하나다. -/
def Out.reportsOneOf (o : Out) (rs : List Reason) : Bool :=
  match o with
  | .badRequest (some r) changed => !changed && rs.any fun x => x.idx == r.idx
  | .badRequest none _ => false
  | .other => false

/-! ## 요구의 문장 -/

/-- `R01-R7`의 문장: 가리킨 대상이 지정할 수 있는 기체·포트·천체가 아니면(맞는 이유가 있으면),
`bad_request`로 그 이유와 함께 거절하고 목표를 바꾸지 않는다. -/
def rel (t : Target) (o : Out) : Prop :=
  (reasons t).isEmpty = false → o.reportsOneOf (reasons t) = true

instance (t : Target) (o : Out) : Decidable (rel t o) := by
  unfold rel; infer_instance

/-! ## 규칙 -/

/-- 맞는 이유가 있으면 첫 이유로 거절하고, 없으면 지정으로 넘긴다(이 모델에서는 `other`). -/
def model (t : Target) : Out :=
  match reasons t with
  | [] => .other
  | r :: _ => .badRequest (some r) false

/-! ## 오라클 입력 생성 -/

/-- 64비트 선형 합동 수열의 한 걸음. -/
def lcg (s : Nat) : Nat := (s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64

def targetOf (n : Nat) : Target :=
  match n % 14 with
  | 0 => .vessel .missing
  | 1 => .vessel .active
  | 2 => .vessel .other
  | 3 => .port .missing
  | 4 => .port .unloaded
  | 5 => .port (.loaded false false false)
  | 6 => .port (.loaded false true false)
  | 7 => .port (.loaded false true true)
  | 8 => .port (.loaded true false false)
  | 9 => .port (.loaded true true false)
  | 10 => .port (.loaded true true true)
  | 11 => .body .missing
  | 12 => .body .main
  | _ => if n / 14 % 2 == 0 then .body .ancestor else .body .other

/-- 시드로 정해지는 입력. 입력의 크기가 정해져 있어 크기 상한은 쓰지 않는다. -/
def gen (seed _size : Nat) : Target := targetOf (lcg seed / 65536)

end Designation

open Designation

/-- `R01-R7`: 대상 판정 규칙은 어떤 대상에서든 `R01-R7`의 관계를 채운다. -/
theorem «R01-R7» : ∀ t : Target, rel t (model t) := by
  intro t h
  unfold model
  cases hr : reasons t with
  | nil => simp [hr] at h
  | cons r rs => simp [Out.reportsOneOf]
