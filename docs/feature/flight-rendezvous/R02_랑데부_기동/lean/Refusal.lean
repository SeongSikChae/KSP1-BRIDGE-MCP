/-
R02 랑데부 기동 — 형식 명제 `R02-R9`(목표를 보는 노드 목표의 거절과 그 이유).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델(`model`)이다. C# 구현이나 게임 동작을
증명하지 않는다. 구현이 이 관계(`rel`)를 지키는지는 오라클 실행 파일 `oracle-R02-R9`
(`Oracles/R02R9.lean`)로 판정한다. Lean 기본 라이브러리만 쓴다.

모델로 옮긴 것과 출처:
* 입력은 `goal`이 `intercept`나 `closest`인 `create_node` 요청 하나를 처리할 때의 사실 가운데
  `R02-R9`가 말하는 것이다: 어느 목표인지, 목표(없음, 천체, 기체·포트), 목표 기체의 궤도 천체가 기준 궤도의
  천체와 같은지, 목표 기체가 지상 상황인지, 기준 궤도가 없는지·닫혔는지·열렸는지(모두 `R01`·`R02` 용어).
* 같은 영향권은 기준 궤도가 있을 때만 성립한다(`R01` 용어 "같은 영향권").
* 이유는 `R02-R9`가 늘어놓은 다섯 경우다. 이유를 알리는 문구는 정하지 않는다(`C02` 호환 규칙).
  출력의 이유는 구현의 오류 메시지가 알리는 이유다.
* 출력은 응답이 `bad_request`인지, 그 메시지가 알리는 이유, 그 처리로 노드 목록이 바뀌었는지다.
* 다섯 경우가 하나도 아니면 `R02-R9`는 응답을 정하지 않는다. 둘 이상이면 그 가운데 하나를 알리면 된다.
  `R02-R11`(`docs/features/flight-maneuver.md` R2의 오류)의 거절과 겹칠 때 이유를 함께 알리는지는 이 관계가
  다루지 않는다(입력에 그 사실이 없다).
-/

namespace Refusal

/-- `goal`의 키. -/
inductive Goal where
  | intercept
  | closest

/-- 목표. -/
inductive Tgt where
  /-- 목표가 없다. -/
  | none
  /-- 목표 종류가 `body`다. -/
  | body
  /-- 목표 종류가 `vessel`이나 `port`다. `sameBody`는 목표 기체의 지금 궤도의 천체가 기준 궤도의 천체와
  같은지다(기준 궤도가 없으면 같은 영향권이 아니다). `surface`는 목표 기체가 지상 상황인지다. -/
  | craft (sameBody : Bool) (surface : Bool)

/-- 기준 궤도. -/
inductive Ref where
  /-- 기준 궤도가 없다. -/
  | none
  /-- 닫힌 궤도(이심률 1 미만). -/
  | closed
  /-- 열린 궤도(이심률 1 이상). -/
  | opened

/-- 요청 하나를 처리할 때의 사실. -/
structure Input where
  goal : Goal
  target : Tgt
  ref : Ref

/-- `R02-R9`가 늘어놓은 경우. -/
inductive Reason where
  /-- 목표가 없다. -/
  | noTarget
  /-- 목표 종류가 `body`다. -/
  | bodyTarget
  /-- 같은 영향권이 아니다. -/
  | otherBody
  /-- 기준 궤도가 열린 궤도다. -/
  | openOrbit
  /-- 목표 기체가 지상 상황이다. -/
  | targetSurface

/-- 이유의 번호(같은 이유인지 가르는 데 쓴다). -/
def Reason.idx : Reason → Nat
  | .noTarget => 0
  | .bodyTarget => 1
  | .otherBody => 2
  | .openOrbit => 3
  | .targetSurface => 4

def Ref.isNone : Ref → Bool
  | .none => true
  | .closed => false
  | .opened => false

def Ref.isOpened : Ref → Bool
  | .none => false
  | .closed => false
  | .opened => true

/-- 목표에서 나오는 이유. -/
def targetReasons (ref : Ref) : Tgt → List Reason
  | .none => [.noTarget]
  | .body => [.bodyTarget]
  | .craft same surface =>
    (if !ref.isNone && same then [] else [Reason.otherBody]) ++
      (if surface then [Reason.targetSurface] else [])

/-- 요청에 맞는 이유 전부. 빈 목록이면 `R02-R9`의 거절 조건이 아니다. -/
def reasons (x : Input) : List Reason :=
  targetReasons x.ref x.target ++ (if x.ref.isOpened then [Reason.openOrbit] else [])

/-- 응답. -/
inductive Out where
  /-- `bad_request`. `reason`은 오류 메시지가 알리는 이유(알 수 없으면 `none`), `nodesChanged`는 그 처리로
  노드 목록이 바뀌었는지다. -/
  | badRequest (reason : Option Reason) (nodesChanged : Bool)
  /-- `bad_request`가 아닌 응답. -/
  | other

/-- 노드 목록을 바꾸지 않은 `bad_request`이고, 알린 이유가 `rs` 가운데 하나다. -/
def Out.reportsOneOf (o : Out) (rs : List Reason) : Bool :=
  match o with
  | .badRequest (some r) changed => !changed && rs.any fun x => x.idx == r.idx
  | .badRequest none _ => false
  | .other => false

/-! ## 요구의 문장 -/

/-- `R02-R9`의 문장: `goal`이 `intercept`나 `closest`이고, 목표가 없거나, 목표 종류가 `body`이거나,
같은 영향권이 아니거나, 기준 궤도가 열린 궤도이거나, 목표 기체가 지상 상황이면, 노드를 만들지 않고
`bad_request`로 그 이유를 담아 거절한다. -/
def rel (x : Input) (o : Out) : Prop :=
  (reasons x).isEmpty = false → o.reportsOneOf (reasons x) = true

instance (x : Input) (o : Out) : Decidable (rel x o) := by
  unfold rel; infer_instance

/-! ## 규칙 -/

/-- 맞는 이유가 있으면 첫 이유로 거절하고, 없으면 노드 계산으로 넘긴다(이 모델에서는 `other`). -/
def model (x : Input) : Out :=
  match reasons x with
  | [] => .other
  | r :: _ => .badRequest (some r) false

/-! ## 오라클 입력 생성 -/

/-- 64비트 선형 합동 수열의 한 걸음. -/
def lcg (s : Nat) : Nat := (s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64

def tgtOf (n : Nat) : Tgt :=
  match n % 6 with
  | 0 => .none
  | 1 => .body
  | _ => .craft (n / 6 % 3 != 0) (n / 18 % 3 == 0)

def refOf (n : Nat) : Ref :=
  match n % 5 with
  | 0 => .none
  | 1 => .opened
  | _ => .closed

/-- 시드로 정해지는 입력. 입력의 크기가 정해져 있어 크기 상한은 쓰지 않는다. -/
def gen (seed _size : Nat) : Input :=
  let n := lcg seed / 65536
  { goal := if n % 2 == 0 then .intercept else .closest, target := tgtOf (n / 2),
    ref := refOf (n / 128) }

end Refusal

open Refusal

/-- `R02-R9`: 거절 규칙은 어떤 요청에서든 `R02-R9`의 관계를 채운다. -/
theorem «R02-R9» : ∀ x : Input, rel x (model x) := by
  intro x h
  unfold model
  cases hr : reasons x with
  | nil => simp [hr] at h
  | cons r rs => simp [Out.reportsOneOf]
