/-
R03 근접 접근과 도킹 — 형식 명제 `R03-R9`(단계 `dock`이 시작될 때의 실패).

이 파일의 정리가 증명하는 것은 아래에 Lean으로 쓴 규칙 모델(`model`)이다. C# 구현이나 게임 동작을
증명하지 않는다. 구현이 이 관계(`rel`)를 지키는지는 오라클 실행 파일 `oracle-R03-R9`
(`Oracles/R03R9.lean`)로 판정한다. Lean 기본 라이브러리만 쓴다.

모델로 옮긴 것과 출처:
* 입력은 단계 `dock`이 시작될 때의 사실 가운데 `R03-R9`가 말하는 것이다: 목표(없음, 천체, 기체, 불러오지 않은
  기체의 포트, 불러온 기체의 포트), 목표 기체의 궤도 천체가 활성 기체의 지금 궤도의 천체와 같은지(같은 영향권,
  `R03` 용어), 제어 포트(활성 기체의 도킹 포트 모듈이 아니면 없음), 두 포트의 결합 가능한 짝 판정에 쓰는 값,
  활성 기체가 지상 상황인지, 조종 불가인지, 제어 포트를 자기 기준점으로 본 축 방향 거리(모두 `R03` 용어).
* 결합 가능한 짝은 `R03` 용어 "결합 가능한 짝"이다. `snapOffset`과 축 방향 거리는 십진수(`Dec`)로 받는다.
* 축 방향 거리는 제어 포트와 목표 포트(불러온 기체의 포트)가 함께 있을 때만 쓰인다.
* 출력은 그 단계가 시작될 때 실패로 끝났는지와, 그 처리로 조종 기준 부품·SAS·RCS 그룹·자세 유지 가운데
  하나라도 바뀌었는지다.
* 실패 조건이 하나도 아니면 `R03-R9`는 단계의 처리를 정하지 않는다(`R03-R10`~`R03-R17`이 정한다).
-/

namespace DockStart

/-- 십진수 `m × 10^(-e)`. -/
structure Dec where
  m : Int
  e : Nat

/-- 두 십진수의 값이 같다. -/
def Dec.same (a b : Dec) : Bool :=
  a.m * (10 : Int) ^ b.e == b.m * (10 : Int) ^ a.e

/-- 0 이하다. -/
def Dec.nonpos (a : Dec) : Bool := decide (a.m ≤ 0)

/-- 결합 가능한 짝 판정에 쓰는 도킹 포트 모듈의 값(`R03` 용어). -/
structure Port where
  /-- 상태가 `Ready`다. -/
  ready : Bool
  /-- 크기 종류(`nodeTypes`). -/
  nodeTypes : List String
  gendered : Bool
  genderFemale : Bool
  snapRotation : Bool
  snapOffset : Dec

/-- 목표. -/
inductive Tgt where
  /-- 목표가 없다. -/
  | none
  /-- 목표 종류가 `body`다. -/
  | body
  /-- 목표 종류가 `vessel`이다. -/
  | vessel
  /-- 목표 종류가 `port`이고 목표 기체가 불러온 기체가 아니다. -/
  | portUnloaded
  /-- 목표 종류가 `port`이고 목표 기체가 불러온 기체다. `sameBody`는 목표 기체의 지금 궤도의 천체가 활성
  기체의 지금 궤도의 천체와 같은지, `p`는 목표 포트다. -/
  | port (sameBody : Bool) (p : Port)

/-- 단계가 시작될 때의 사실. -/
structure Input where
  target : Tgt
  /-- 제어 포트. 단계 입력이 가리킨 것이 활성 기체의 도킹 포트 모듈이 아니면 `none`. -/
  control : Option Port
  /-- 활성 기체가 지상 상황이다. -/
  activeSurface : Bool
  /-- 조종 불가다. -/
  uncontrollable : Bool
  /-- 제어 포트를 자기 기준점으로 본 축 방향 거리(m). -/
  axial : Dec

/-- 단계가 시작될 때의 처리. -/
structure Out where
  /-- 단계를 실패로 끝냈다. -/
  failed : Bool
  /-- 조종 기준 부품·SAS·RCS 그룹·자세 유지 가운데 하나라도 바뀌었다. -/
  changed : Bool

/-- 결합 가능한 짝(`R03` 용어): 둘 다 상태가 `Ready`이고, 크기 종류가 하나 이상 같고, `gendered`가 같고
참이면 `genderFemale`이 다르고, `snapRotation`이 같고 참이면 `snapOffset`이 같다. -/
def compatible (c t : Port) : Bool :=
  c.ready && t.ready &&
    c.nodeTypes.any (fun n => t.nodeTypes.contains n) &&
    c.gendered == t.gendered && (!c.gendered || c.genderFemale != t.genderFemale) &&
    c.snapRotation == t.snapRotation && (!c.snapRotation || c.snapOffset.same t.snapOffset)

/-- 목표와 제어 포트에서 나오는 실패 조건. -/
def portFails (x : Input) : Bool :=
  match x.target with
  | .none => true
  | .body => true
  | .vessel => true
  | .portUnloaded => true
  | .port same p =>
    match x.control with
    | .none => true
    | .some c => !same || !compatible c p || x.axial.nonpos

/-- `R03-R9`의 실패 조건 가운데 하나라도 성립한다. -/
def fails (x : Input) : Bool :=
  portFails x || x.activeSurface || x.uncontrollable

/-! ## 요구의 문장 -/

/-- `R03-R9`의 문장: 단계 `dock`이 시작될 때, 목표가 없거나, 목표 종류가 `port`가 아니거나, 목표 기체가
불러온 기체가 아니거나, 제어 포트가 활성 기체의 도킹 포트 모듈이 아니거나, 제어 포트와 목표 포트가 결합 가능한
짝이 아니거나, 같은 영향권이 아니거나, 활성 기체가 지상 상황이거나, 조종 불가이거나, 제어 포트를 자기 기준점으로
본 축 방향 거리가 0 이하이면, 그 단계를 실패로 끝내고 조종 기준 부품·SAS·RCS 그룹·자세 유지를 바꾸지 않는다. -/
def rel (x : Input) (o : Out) : Prop :=
  fails x = true → o.failed = true ∧ o.changed = false

instance (x : Input) (o : Out) : Decidable (rel x o) := by
  unfold rel; infer_instance

/-! ## 규칙 -/

/-- 실패 조건이면 아무것도 바꾸지 않고 실패로 끝내고, 아니면 단계를 시작한다(이 모델에서는 조종 기준 부품을
바꾸므로 `changed`가 참). -/
def model (x : Input) : Out :=
  if fails x then { failed := true, changed := false } else { failed := false, changed := true }

/-! ## 오라클 입력 생성 -/

/-- 64비트 선형 합동 수열의 한 걸음. -/
def lcg (s : Nat) : Nat := (s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64

def decOf (n : Nat) : Dec :=
  match n % 9 with
  | 0 => { m := 0, e := 0 }
  | 1 => { m := 0, e := 1 }
  | 2 => { m := -15, e := 1 }
  | 3 => { m := 25, e := 2 }
  | 4 => { m := 3, e := 0 }
  | 5 => { m := 90, e := 0 }
  | 6 => { m := 900, e := 1 }
  | 7 => { m := 45, e := 0 }
  | _ => { m := -2, e := 0 }

/-- 크기 종류 목록. 길이는 `size` 이하다. -/
def typesOf (n size : Nat) : List String :=
  let all := [("size0", n % 2 == 0), ("size1", n / 2 % 2 == 0), ("size2", n / 4 % 4 == 0)]
  ((all.filter (·.2)).map (·.1)).take size

def portOf (n size : Nat) : Port :=
  { ready := n % 5 != 0, nodeTypes := typesOf (n / 5) size, gendered := n / 40 % 2 == 0,
    genderFemale := n / 80 % 2 == 0, snapRotation := n / 160 % 2 == 0, snapOffset := decOf (n / 320) }

/-- 제어 포트와 짝이 되기 쉬운 목표 포트: `genderFemale`을 뒤집고 `snapOffset`을 같은 값의 다른 꼴로 쓴다. -/
def mate (p : Port) : Port :=
  { p with genderFemale := !p.genderFemale,
           snapOffset := { m := p.snapOffset.m * 10, e := p.snapOffset.e + 1 } }

/-- 시드와 크기 상한으로 정해지는 입력. 크기 종류 목록의 길이는 크기 상한 이하다. -/
def gen (seed size : Nat) : Input :=
  let s1 := lcg seed
  let s2 := lcg s1
  let s3 := lcg s2
  let s4 := lcg s3
  let a := s1 / 65536
  let b := s2 / 65536
  let c := s3 / 65536
  let d := s4 / 65536
  let ctrl := portOf b size
  let tport := if c % 3 == 0 then portOf c size else mate ctrl
  let target : Tgt :=
    match a % 10 with
    | 0 => .none
    | 1 => .body
    | 2 => .vessel
    | 3 => .portUnloaded
    | _ => .port (a / 10 % 6 != 0) tport
  { target := target, control := if d % 8 == 0 then none else some ctrl,
    activeSurface := d / 8 % 8 == 0, uncontrollable := d / 64 % 8 == 0, axial := decOf (d / 512) }

end DockStart

open DockStart

/-- `R03-R9`: 시작 판정 규칙은 어떤 사실에서든 `R03-R9`의 관계를 채운다. -/
theorem «R03-R9» : ∀ x : Input, rel x (model x) := by
  intro x h
  simp [model, h]
