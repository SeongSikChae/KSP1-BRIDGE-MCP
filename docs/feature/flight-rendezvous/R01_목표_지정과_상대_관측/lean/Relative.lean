/-
R01 목표 지정과 상대 관측 — 형식 명제 `R01-R14`·`R01-R15`(상대 관측 값)의 관계와 오라클 입력 생성기.

이 파일과 `RelativeReal.lean`의 정리가 증명하는 것은 Lean으로 쓴 규칙 모델이다. C# 구현이나 게임 동작을 증명하지
않는다. 구현이 관계(`rel14`·`rel15`)를 지키는지는 오라클 실행 파일 `oracle-R01-R14`·`oracle-R01-R15`로 판정한다.

Lean 기본 라이브러리(코어 `Rat`)만 쓴다(오라클 실행 파일이 Mathlib 없이 빌드되도록). 관계는 유리수 연산으로 판정한다.
관계가 요구 문장이 말하는 실수 값과 같은 것을 말한다는 증명은 Mathlib을 쓰는 `RelativeReal.lean`에 있다.

모델로 옮긴 것과 출처:
* 입력은 `R01` 용어 "자기 기준점·자기 기준 축"을 정하는 사실, 목표 위치, 활성 기체와 목표의 절대 속도, 목표 축이다.
  목표 종류에 따라 목표 위치를 고르는 것과 절대 속도를 더하는 것은 입력을 만드는 쪽(어댑터)이 한다.
* 허용 오차 `epsAbs`·`epsRel`은 `R01-R14`, `tolAngle`은 `R01-R15`의 값이다. 축 사이 각의 판정은 건전하지만(통과하면
  허용 안) 허용보다 `slackAngle`(`RelativeReal.lean`)만큼 안쪽까지만 완전하다(`D01_05`).
* 거리가 0일 때의 다가가는 속도와, 자기 기준 축이나 목표 축이 영벡터일 때의 포트 값은 판정하지 않는다(`R01` 범위 밖).
-/
module

@[expose] public section

namespace Relative

/-! ## 벡터 -/

structure V3 where
  x : Rat
  y : Rat
  z : Rat

def V3.sub (a b : V3) : V3 := ⟨a.x - b.x, a.y - b.y, a.z - b.z⟩
def V3.dot (a b : V3) : Rat := a.x * b.x + a.y * b.y + a.z * b.z

/-! ## 입력 -/

/-- 자기 기준점·자기 기준 축을 정하는 사실(`R01` 용어 "자기 기준점·자기 기준 축"). -/
structure Self where
  /-- 조종 기준 부품에 도킹 포트 모듈이 있으면 그 가운데 모듈 번호가 가장 작은 것의 노드 변환 위치와 앞 방향. -/
  port : Option (V3 × V3)
  /-- 조종 기준 변환의 위치. -/
  refPos : V3
  /-- 조종 기준 변환의 기수 방향(`up`). -/
  refUp : V3

def Self.point (s : Self) : V3 :=
  match s.port with
  | some (p, _) => p
  | none => s.refPos

def Self.axis (s : Self) : V3 :=
  match s.port with
  | some (_, f) => f
  | none => s.refUp

/-- 목표가 있을 때 `get_target`을 부른 때의 사실(`R01-R14`). -/
structure Obs where
  self : Self
  /-- 목표 위치. -/
  targetPos : V3
  /-- 활성 기체의 절대 속도. -/
  activeVel : V3
  /-- 목표의 절대 속도. -/
  targetVel : V3

/-- `R01-R14`의 입력: 목표가 없으면 `none`. -/
abbrev In14 := Option Obs

/-- `distance_m`·`relative_speed_mps`·`closing_speed_mps`. -/
structure Vals where
  dist : Rat
  speed : Rat
  closing : Rat

/-- `R01-R14`의 출력: 세 필드가 모두 null이면 `none`. -/
abbrev Out14 := Option Vals

inductive Kind where
  | vessel
  | port
  | body

/-- `R01-R15`의 입력. `targetAxis`는 목표 종류가 `port`일 때만 쓰인다. -/
structure In15 where
  kind : Kind
  self : Self
  targetPos : V3
  targetAxis : V3

/-- `port`의 `axial_distance_m`·`lateral_offset_m`·`axis_angle_deg`. -/
structure PortVals where
  axial : Rat
  lateral : Rat
  angle : Rat

/-- `R01-R15`의 출력: `port`가 null이면 `none`. -/
abbrev Out15 := Option PortVals

/-! ## 허용 오차(`R01-R14`, `R01-R15`) -/

def epsAbs : Rat := 1 / 1000000
def epsRel : Rat := 1 / 1000000000
def absQ (q : Rat) : Rat := if q < 0 then -q else q
/-- 값 `o`에 대한 허용: `epsAbs + epsRel·|o|`. -/
def tol (o : Rat) : Rat := epsAbs + epsRel * absQ o
/-- 축 사이 각의 허용(°). -/
def tolAngle : Rat := 1 / 1000

/-! ## 제곱근 비교(유리수로 정확히 판정) -/

/-- `a ≤ b·√n` (n ≥ 0일 때의 뜻). -/
def LeMulSqrt (a b n : Rat) : Prop :=
  (b ≤ 0 ∧ a ≤ 0 ∧ b * b * n ≤ a * a) ∨ (0 < b ∧ (a ≤ 0 ∨ a * a ≤ b * b * n))

instance (a b n : Rat) : Decidable (LeMulSqrt a b n) := by unfold LeMulSqrt; infer_instance

/-- `b·√n ≤ a`. -/
def MulSqrtLe (b n a : Rat) : Prop := LeMulSqrt (-a) (-b) n

instance (b n a : Rat) : Decidable (MulSqrtLe b n a) := by unfold MulSqrtLe; infer_instance

/-- `|o − √n| ≤ tol o`. -/
def SqrtOk (o n : Rat) : Prop := LeMulSqrt (o - tol o) 1 n ∧ MulSqrtLe 1 n (o + tol o)

instance (o n : Rat) : Decidable (SqrtOk o n) := by unfold SqrtOk; infer_instance

/-- `n > 0`이면 `|o − k/√n| ≤ tol o`. `n = 0`이면 값이 정해지지 않아 판정하지 않는다. -/
def RatioOk (o k n : Rat) : Prop :=
  n = 0 ∨ (MulSqrtLe (o - tol o) n k ∧ LeMulSqrt k (o + tol o) n)

instance (o k n : Rat) : Decidable (RatioOk o k n) := by unfold RatioOk; infer_instance

/-! ## R01-R14 -/

/-- 상대 위치(목표 위치 − 자기 기준점). -/
def Obs.rpos (x : Obs) : V3 := x.targetPos.sub x.self.point
/-- 상대 속도(활성 기체의 절대 속도 − 목표의 절대 속도). -/
def Obs.rvel (x : Obs) : V3 := x.activeVel.sub x.targetVel

/-- 세 값이 입력(시스템이 그 응답을 만들 때 읽은 게임 값)으로 용어의 정의대로 계산한 값과 허용 안에서 같다. -/
def ValsOk (x : Obs) (v : Vals) : Prop :=
  SqrtOk v.dist (x.rpos.dot x.rpos) ∧ SqrtOk v.speed (x.rvel.dot x.rvel) ∧
    RatioOk v.closing (x.rvel.dot x.rpos) (x.rpos.dot x.rpos)

instance (x : Obs) (v : Vals) : Decidable (ValsOk x v) := by unfold ValsOk; infer_instance

/-- `R01-R14`의 문장(목표가 없으면 세 값이 null이라는 `C01-E2`의 필드 뜻을 함께 본다). -/
def rel14 : In14 → Out14 → Prop
  | none, none => True
  | none, some _ => False
  | some _, none => False
  | some x, some v => ValsOk x v

instance (i : In14) (o : Out14) : Decidable (rel14 i o) :=
  match i, o with
  | none, none => isTrue trivial
  | none, some _ => isFalse id
  | some _, none => isFalse id
  | some x, some v => inferInstanceAs (Decidable (ValsOk x v))

/-! ## R01-R15 -/

/-- 자기 기준점 − 목표 위치. -/
def In15.dpos (x : In15) : V3 := x.self.point.sub x.targetPos

/-- 옆 오차의 제곱: `‖d‖² − (d·a)²/‖a‖²`. -/
def In15.latSq (x : In15) : Rat :=
  x.dpos.dot x.dpos - x.dpos.dot x.targetAxis * x.dpos.dot x.targetAxis / x.targetAxis.dot x.targetAxis

/-- 축 방향 거리·옆 오차가 허용 안에서 같다. 목표 축이 영벡터이면 판정하지 않는다. -/
def AxLatOk (x : In15) (v : PortVals) : Prop :=
  x.targetAxis.dot x.targetAxis = 0 ∨
    (RatioOk v.axial (x.dpos.dot x.targetAxis) (x.targetAxis.dot x.targetAxis) ∧ SqrtOk v.lateral x.latSq)

instance (x : In15) (v : PortVals) : Decidable (AxLatOk x v) := by unfold AxLatOk; infer_instance

/-! ## 축 사이 각 -/

def fact : Nat → Nat
  | 0 => 1
  | n + 1 => (n + 1) * fact n

/-- `∑_{i<n} (−1)^i x^(2i)/(2i)!`. -/
def cosSum (x : Rat) : Nat → Rat
  | 0 => 0
  | n + 1 => cosSum x n + (-1) ^ n * x ^ (2 * n) / (fact (2 * n) : Rat)

def piLo : Rat := 314159265358979323846 / 100000000000000000000
def piHi : Rat := 314159265358979323847 / 100000000000000000000

/-- `cos(q·π)`의 아래 한계(0 < q ≤ 1에서 쓰인다). -/
def cosLo (q : Rat) : Rat :=
  if q * piHi ≤ piLo then cosSum (q * piHi) 30 else -1

/-- `cos(q·π)`의 위 한계(0 ≤ q ≤ 1에서 쓰인다). -/
def cosHi (q : Rat) : Rat :=
  let t := cosSum (q * piLo) 31
  if 1 ≤ t then 1 else t

/-- 축 사이 각 `θ`(°)가, 자기 기준 축 `s`와 목표 축 `a`의 반대 방향 사이 각과 `tolAngle` 안에서 같다는 것을
안전하게(통과하면 참) 판정한다. 두 축 가운데 영벡터가 있으면 판정하지 않는다. -/
def AngleOk (s a : V3) (θ : Rat) : Prop :=
  let n := s.dot s * a.dot a
  let k := -(s.dot a)
  let qlo := (θ - tolAngle) / 180
  let qhi := (θ + tolAngle) / 180
  n = 0 ∨
    ((qlo ≤ 0 ∨ (qlo ≤ 1 ∧ LeMulSqrt k (cosLo qlo) n)) ∧
     (1 ≤ qhi ∨ (0 ≤ qhi ∧ qhi ≤ 1 ∧ MulSqrtLe (cosHi qhi) n k)))

instance (s a : V3) (θ : Rat) : Decidable (AngleOk s a θ) := by unfold AngleOk; infer_instance

/-- `R01-R15`의 `port` 값(축 사이 각 포함). -/
def PortOk (x : In15) (v : PortVals) : Prop :=
  AxLatOk x v ∧ AngleOk x.self.axis x.targetAxis v.angle

instance (x : In15) (v : PortVals) : Decidable (PortOk x v) := by unfold PortOk; infer_instance

/-- `R01-R15`의 문장. -/
def rel15 (x : In15) (o : Out15) : Prop :=
  match x.kind, o with
  | .port, some v => PortOk x v
  | .port, none => False
  | .vessel, none => True
  | .body, none => True
  | .vessel, some _ => False
  | .body, some _ => False

instance (x : In15) (o : Out15) : Decidable (rel15 x o) := by
  unfold rel15
  split <;> infer_instance

/-! ## 입력 생성 -/

def lcg (s : Nat) : Nat := (s * 6364136223846793005 + 1442695040888963407) % 2 ^ 64

/-- 시드에서 n개의 수를 뽑는다. -/
def draws (seed : Nat) : Nat → List Nat
  | 0 => []
  | n + 1 => let s := lcg seed; (s / 65536) :: draws s n

/-- 정수 부분 크기 `r`, 소수 자릿수 `d`의 십진수. -/
def decOf (m r d : Nat) : Rat :=
  let span := 2 * r * 10 ^ d + 1
  ((m % span : Nat) : Int) - ((r * 10 ^ d : Nat) : Int) |> fun z => (z : Rat) / ((10 ^ d : Nat) : Rat)

def vecOf (a b c r d : Nat) : V3 := ⟨decOf a r d, decOf b r d, decOf c r d⟩

def scaleV (k : Rat) (v : V3) : V3 := ⟨k * v.x, k * v.y, k * v.z⟩

def nonzero (v : V3) : V3 := if v.dot v = 0 then ⟨1, 0, 0⟩ else v

/-- 범위: 크기 상한 `size`로 정수 부분 크기를 정한다(0이면 1). 경계: 같은 점, 0 속도, 평행·반평행 축, 큰 값. -/
def genSelf (ns : List Nat) (r : Nat) : Self :=
  match ns with
  | m :: a :: b :: c :: e :: f :: g :: h :: i :: _ =>
    let pos := vecOf a b c r 3
    let ax := nonzero (vecOf e f g 1 2)
    let up := nonzero (vecOf h i a 1 2)
    if m % 2 == 0 then { port := some (pos, ax), refPos := vecOf b c e r 3, refUp := up }
    else { port := none, refPos := pos, refUp := up }
  | _ => { port := none, refPos := ⟨0, 0, 0⟩, refUp := ⟨0, 1, 0⟩ }

def gen14 (seed size : Nat) : In14 :=
  let r := if size == 0 then 1 else size
  let ns := draws seed 20
  match ns with
  | m :: a :: b :: c :: e :: f :: g :: h :: i :: j :: rest =>
    if m % 8 == 0 then none
    else
      let self := genSelf rest r
      let big : Rat := if m / 8 % 5 == 0 then 1000000000 else 1
      let tp := scaleV big (vecOf a b c r 3)
      let tp := if m / 8 % 7 == 1 then self.point else tp
      let va := vecOf e f g r 3
      let vt := if m / 8 % 6 == 2 then va else vecOf h i j r 3
      some { self := self, targetPos := tp, activeVel := va, targetVel := vt }
  | _ => none

def gen15 (seed size : Nat) : In15 :=
  let r := if size == 0 then 1 else size
  let ns := draws seed 20
  match ns with
  | m :: a :: b :: c :: e :: f :: g :: h :: rest =>
    let kind := if m % 4 == 0 then Kind.vessel else if m % 4 == 1 then Kind.body else Kind.port
    let self := genSelf rest r
    let ax := nonzero (vecOf e f g 1 2)
    let mode := m / 4 % 8
    -- 축: 0 마주 봄(θ=0), 1 같은 방향(θ=180), 2 수직, 그 밖은 임의
    let self :=
      match mode with
      | 0 => { self with port := self.port.map (fun (p, _) => (p, scaleV (-1) ax)), refUp := scaleV (-2) ax }
      | 1 => { self with port := self.port.map (fun (p, _) => (p, scaleV 3 ax)), refUp := scaleV (1/2) ax }
      | 2 =>
        let perp : V3 := ⟨ax.y, -ax.x, 0⟩
        let perp := if perp.dot perp = 0 then ⟨0, ax.z, -ax.y⟩ else perp
        { self with port := self.port.map (fun (p, _) => (p, perp)), refUp := perp }
      | _ => self
    -- 위치: 3 같은 점, 4 축 위, 그 밖은 임의
    let tp :=
      match m / 32 % 8 with
      | 3 => self.point
      | 4 => self.point.sub (scaleV (decOf h r 2) ax)
      | _ => vecOf a b c r 3
    { kind := kind, self := self, targetPos := tp, targetAxis := ax }
  | _ => { kind := .vessel, self := genSelf [] 1, targetPos := ⟨0, 0, 0⟩, targetAxis := ⟨0, 0, 1⟩ }

end Relative
