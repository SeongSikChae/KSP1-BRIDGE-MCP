/-
R01 목표 지정과 상대 관측 — 형식 명제 `R01-R17`(다음 최근접을 주지 못할 때의 이유 코드).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델(`model`)이다. C# 구현이나 게임 동작을
증명하지 않는다. 구현이 이 관계(`rel`)를 지키는지는 오라클 실행 파일 `oracle-R01-R17`
(`Oracles/R01R17.lean`)로 판정한다. Lean 기본 라이브러리만 쓴다.

모델로 옮긴 것과 출처:
* 입력은 목표가 있을 때 `get_target`을 부른 때의 사실 가운데 `R01-R16`의 조건과 `C01-E2` 이유 코드 표의
  경우를 가르는 것이다: 목표 종류, 기준 궤도가 있는지와 닫힌 궤도인지, 목표 기체의 궤도 천체가 기준 궤도의
  천체와 같은지, 활성 기체와 목표 기체가 지상 상황인지(모두 `R01` 용어).
* 같은 영향권은 기준 궤도가 있을 때만 성립한다(`R01` 용어 "같은 영향권").
* 이유 코드와 여러 경우에 들 때의 우선순위는 `C01-E2` "이유 코드" 표다.
* 출력은 `get_target` 응답에서 `closest`가 null이 아닌지와 `closest_unavailable`의 값이다.
* `R01-R16`의 조건을 채우면 `R01-R17`은 응답을 정하지 않는다(`R01-R16`이 정한다).
-/

namespace Closest

/-- 목표 종류 가운데 목표 기체가 있는 것. -/
inductive Kind where
  | vessel
  | port

/-- 기준 궤도. -/
inductive Ref where
  /-- 마지막 노드의 노드 뒤 궤도가 없어 기준 궤도가 없다. -/
  | none
  /-- 닫힌 궤도(이심률 1 미만). -/
  | closed
  /-- 열린 궤도(이심률 1 이상). -/
  | opened

/-- 목표와 부른 때의 사실. -/
inductive Target where
  /-- 목표 종류가 `body`다. -/
  | body
  /-- 목표 종류가 `vessel`이나 `port`다. `sameBody`는 목표 기체의 지금 궤도의 천체가 기준 궤도의 천체와
  같은지다(기준 궤도가 없으면 쓰이지 않는다). `activeSurface`·`targetSurface`는 활성 기체·목표 기체가
  지상 상황인지다. -/
  | craft (k : Kind) (ref : Ref) (sameBody : Bool) (activeSurface : Bool) (targetSurface : Bool)

/-- `C01-E2`의 이유 코드. -/
inductive Code where
  | bodyTarget
  | noOrbit
  | otherBody
  | openOrbit
  | surface

def Ref.isNone : Ref → Bool
  | .none => true
  | .closed => false
  | .opened => false

def Ref.isClosed : Ref → Bool
  | .none => false
  | .closed => true
  | .opened => false

def Ref.isOpened : Ref → Bool
  | .none => false
  | .closed => false
  | .opened => true

/-- 같은 영향권(`R01` 용어): 기준 궤도가 있고 그 천체와 목표 기체 궤도의 천체가 같다. -/
def sameSoi (ref : Ref) (sameBody : Bool) : Bool :=
  !ref.isNone && sameBody

/-- `R01-R16`의 조건. -/
def cond : Target → Bool
  | .body => false
  | .craft _ ref same as ts => sameSoi ref same && ref.isClosed && !as && !ts

/-- `C01-E2` 이유 코드 표에서 맞는 경우 가운데 표에서 먼저 나오는 것. 맞는 것이 없으면 `none`. -/
def code : Target → Option Code
  | .body => some .bodyTarget
  | .craft _ ref same as ts =>
    if ref.isNone then some .noOrbit
    else if !sameSoi ref same then some .otherBody
    else if ref.isOpened then some .openOrbit
    else if as || ts then some .surface
    else none

/-- 이유 코드의 번호(같은 코드인지 가르는 데 쓴다). -/
def Code.idx : Code → Nat
  | .bodyTarget => 0
  | .noOrbit => 1
  | .otherBody => 2
  | .openOrbit => 3
  | .surface => 4

/-- 두 `closest_unavailable` 값(null이면 `none`)이 같다. -/
def sameCode : Option Code → Option Code → Bool
  | some a, some b => a.idx == b.idx
  | none, none => true
  | _, _ => false

/-- `get_target` 응답의 두 필드. -/
structure Out where
  /-- `closest`가 null이 아니다. -/
  closestPresent : Bool
  /-- `closest_unavailable`의 값(null이면 `none`). -/
  code : Option Code

/-! ## 요구의 문장 -/

/-- `R01-R17`의 문장: 목표가 있고 `R01-R16`의 조건을 채우지 않으면, `closest`를 null로 두고
`closest_unavailable`에 `C01-E2`가 정한 이유 코드 가운데 맞는 것을 담는다. -/
def rel (t : Target) (o : Out) : Prop :=
  cond t = false → o.closestPresent = false ∧ sameCode o.code (code t) = true

instance (t : Target) (o : Out) : Decidable (rel t o) := by
  unfold rel; infer_instance

/-! ## 규칙 -/

/-- 조건을 채우면 다음 최근접을 담고(이 모델에서는 이유 코드 없음), 아니면 이유 코드를 담는다. -/
def model (t : Target) : Out :=
  if cond t then { closestPresent := true, code := none }
  else { closestPresent := false, code := code t }

/-! ## 오라클 입력 생성 -/

/-- 64비트 선형 합동 수열의 한 걸음. -/
def lcg (s : Nat) : Nat := (s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64

def refOf (n : Nat) : Ref :=
  match n % 4 with
  | 0 => .none
  | 1 => .opened
  | _ => .closed

/-- 시드로 정해지는 입력. 입력의 크기가 정해져 있어 크기 상한은 쓰지 않는다. -/
def gen (seed _size : Nat) : Target :=
  let n := lcg seed / 65536
  if n % 8 == 0 then .body
  else
    let k := if n / 8 % 2 == 0 then Kind.vessel else Kind.port
    let m := n / 16
    .craft k (refOf m) (m / 4 % 4 != 0) (m / 16 % 4 == 0) (m / 64 % 4 == 0)

/-! ## 증명 -/

/-- 조건을 채우지 않으면 맞는 이유 코드가 늘 있다(`C01-E2` 표가 모든 경우를 덮는다). -/
theorem code_isSome (t : Target) (h : cond t = false) : (code t).isSome = true := by
  cases t with
  | body => rfl
  | craft k ref same as ts =>
    cases ref <;> cases same <;> cases as <;> cases ts <;> simp_all [cond, code, sameSoi, Ref.isNone, Ref.isClosed, Ref.isOpened]

end Closest

open Closest

/-- `R01-R17`: 이유 코드 규칙은 어떤 목표·사실에서든 `R01-R17`의 관계를 채운다. -/
theorem «R01-R17» : ∀ t : Target, rel t (model t) := by
  intro t h
  simp only [model, h]
  refine ⟨rfl, ?_⟩
  cases code t <;> simp [sameCode]
