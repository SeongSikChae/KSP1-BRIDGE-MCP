/-
R03 근접 접근과 도킹 — 형식 명제 `R03-R1`(단계 `approach`가 시작될 때의 실패).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델(`model`)이다. C# 구현이나 게임 동작을
증명하지 않는다. 구현이 이 관계(`rel`)를 지키는지는 오라클 실행 파일 `oracle-R03-R1`
(`Oracles/R03R1.lean`)로 판정한다. Lean 기본 라이브러리만 쓴다.

모델로 옮긴 것과 출처:
* 입력은 단계 `approach`가 시작될 때의 사실 가운데 `R03-R1`이 말하는 것이다: 목표(없음, 천체, 기체·포트),
  목표 기체가 불러온 기체인지, 목표 기체의 궤도 천체가 활성 기체의 지금 궤도의 천체와 같은지(같은 영향권,
  `R03` 용어), 활성 기체·목표 기체가 지상 상황인지, 조종 불가인지, 켜진 엔진이 있는지(모두 `R03` 용어).
* 출력은 그 단계가 시작될 때 실패로 끝났는지와, 그 처리로 스로틀·SAS·자세 유지 가운데 하나라도 바뀌었는지다.
* 실패 조건이 하나도 아니면 `R03-R1`은 단계의 처리를 정하지 않는다(`R03-R2`~`R03-R8`이 정한다).
-/

namespace ApproachStart

/-- 목표. -/
inductive Tgt where
  /-- 목표가 없다. -/
  | none
  /-- 목표 종류가 `body`다. -/
  | body
  /-- 목표 종류가 `vessel`이나 `port`다. `loaded`는 목표 기체가 불러온 기체인지, `sameBody`는 목표 기체의
  지금 궤도의 천체가 활성 기체의 지금 궤도의 천체와 같은지, `surface`는 목표 기체가 지상 상황인지다. -/
  | craft (loaded : Bool) (sameBody : Bool) (surface : Bool)

/-- 단계가 시작될 때의 사실. -/
structure Input where
  target : Tgt
  /-- 활성 기체가 지상 상황이다. -/
  activeSurface : Bool
  /-- 조종 불가다. -/
  uncontrollable : Bool
  /-- 켜진 엔진이 있다. -/
  engineOn : Bool

/-- 단계가 시작될 때의 처리. -/
structure Out where
  /-- 단계를 실패로 끝냈다. -/
  failed : Bool
  /-- 스로틀·SAS·자세 유지 가운데 하나라도 바뀌었다. -/
  changed : Bool

/-- 목표에서 나오는 실패 조건. -/
def targetFails : Tgt → Bool
  | .none => true
  | .body => true
  | .craft loaded same surface => !loaded || !same || surface

/-- `R03-R1`의 실패 조건 가운데 하나라도 성립한다. -/
def fails (x : Input) : Bool :=
  targetFails x.target || x.activeSurface || x.uncontrollable || !x.engineOn

/-! ## 요구의 문장 -/

/-- `R03-R1`의 문장: 단계 `approach`가 시작될 때, 목표가 없거나, 목표 종류가 `body`이거나, 목표 기체가
불러온 기체가 아니거나, 같은 영향권이 아니거나, 활성 기체나 목표 기체가 지상 상황이거나, 조종 불가이거나,
켜진 엔진이 없으면, 그 단계를 실패로 끝내고 스로틀·SAS·자세 유지를 바꾸지 않는다. -/
def rel (x : Input) (o : Out) : Prop :=
  fails x = true → o.failed = true ∧ o.changed = false

instance (x : Input) (o : Out) : Decidable (rel x o) := by
  unfold rel; infer_instance

/-! ## 규칙 -/

/-- 실패 조건이면 아무것도 바꾸지 않고 실패로 끝내고, 아니면 단계를 시작한다(이 모델에서는 SAS를 끄므로
`changed`가 참). -/
def model (x : Input) : Out :=
  if fails x then { failed := true, changed := false } else { failed := false, changed := true }

/-! ## 오라클 입력 생성 -/

/-- 64비트 선형 합동 수열의 한 걸음. -/
def lcg (s : Nat) : Nat := (s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64

/-- 실패 조건이 아닌 쪽을 자주 내도록 치우친 참·거짓. -/
def mostly (n : Nat) : Bool := n % 4 != 0

def tgtOf (n : Nat) : Tgt :=
  match n % 8 with
  | 0 => .none
  | 1 => .body
  | _ => .craft (mostly (n / 8)) (mostly (n / 32)) (!mostly (n / 128))

/-- 시드로 정해지는 입력. 입력의 크기가 정해져 있어 크기 상한은 쓰지 않는다. -/
def gen (seed _size : Nat) : Input :=
  let n := lcg seed / 65536
  let m := lcg (lcg seed) / 65536
  { target := tgtOf n, activeSurface := !mostly m, uncontrollable := !mostly (m / 4),
    engineOn := mostly (m / 16) }

end ApproachStart

open ApproachStart

/-- `R03-R1`: 시작 판정 규칙은 어떤 사실에서든 `R03-R1`의 관계를 채운다. -/
theorem «R03-R1» : ∀ x : Input, rel x (model x) := by
  intro x h
  simp [model, h]
