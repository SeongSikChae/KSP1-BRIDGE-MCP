module

public import Mathlib.Analysis.SpecialFunctions.Trigonometric.Arctan
public import OrbitModel.Real

/-! 게임이 같은 천체를 도는 두 천체 사이의 전이에 쓰는 람베르트 풀이: 두 위치를 정한 시간에 잇는 궤도의 두 끝 속도. -/

@[expose] public section

namespace OrbitModel

/-- 람베르트 풀이의 식이 더 쓰는 수 연산. -/
class LambertNum (α : Type) extends Num α where
  arctan : α → α
  /-- `withSignOf s x`는 `s`가 음수이면 `-x`, 아니면 `x`다. -/
  withSignOf : α → α → α

instance : LambertNum Float where
  toNum := inferInstance
  arctan := Float.atan
  withSignOf s x := if s < 0 then -x else x

open Classical in
noncomputable instance : LambertNum ℝ where
  toNum := inferInstance
  arctan := Real.arctan
  withSignOf s x := if s < 0 then -x else x

/-- 람베르트 풀이가 받는 값. 게임은 출발 천체와 목표 천체의 중심 위치를 넣는다. 영향권의 크기는 보지 않고, 두 천체의
속도도 받지만 풀이에 쓰지 않는다. -/
structure Lambert (α : Type) where
  /-- 두 천체가 함께 도는 천체의 중력 상수. -/
  mu : α
  /-- 떠나는 시각의 출발 천체 위치. -/
  departure : V3 α
  /-- 닿는 시각의 목표 천체 위치. -/
  arrival : V3 α
  /-- 전이 시간(s). -/
  duration : α

variable {α : Type} [LambertNum α]

/-- 두 위치 사이 거리. -/
def Lambert.chord (p : Lambert α) : α := (p.arrival - p.departure).norm

/-- 두 위치까지의 거리와 `chord`의 합. -/
def Lambert.outer (p : Lambert α) : α := p.departure.norm + p.arrival.norm + p.chord

/-- 두 위치까지의 거리의 합에서 `chord`를 뺀 값. -/
def Lambert.inner (p : Lambert α) : α := p.departure.norm + p.arrival.norm - p.chord

/-- 두 위치가 이루는 각을 나타내는 값. 북쪽에서 보아 반시계 방향으로 도는 궤도를 고르므로, 그쪽으로 잰 각이 180°를
넘으면 음수다. -/
def Lambert.angleParameter (p : Lambert α) : α :=
  LambertNum.withSignOf (p.departure.cross p.arrival).z (Num.sqrt (p.inner / p.outer))

/-- 풀이가 찾는 값 `x`에 짝이 되는 값. -/
def Lambert.partner (p : Lambert α) (x : α) : α :=
  LambertNum.withSignOf p.angleParameter
    (Num.sqrt (Num.ofNat 1 - p.angleParameter * p.angleParameter * (Num.ofNat 1 - x * x)))

/-- 단위를 없앤 전이 시간. -/
def Lambert.normalizedTime (p : Lambert α) : α :=
  Num.ofNat 4 * p.duration * Num.sqrt (p.mu / (p.outer * p.outer * p.outer))

/-- 포물선으로 갈 때의 단위 없는 전이 시간. -/
def Lambert.parabolaTime (p : Lambert α) : α :=
  Num.ofNat 2 / Num.ofNat 3 *
    (Num.ofNat 1 - p.angleParameter * p.angleParameter * p.angleParameter)

/-- 타원으로 갈 때 `x`의 단위 없는 전이 시간. `x`는 −1과 1 사이다. -/
def Lambert.ellipseTime (p : Lambert α) (x : α) : α :=
  let y := p.partner x
  let g := Num.sqrt (Num.ofNat 1 - x * x)
  let h := Num.sqrt (Num.ofNat 1 - y * y)
  (Num.pi / Num.ofNat 2 - LambertNum.arctan (x / g) - LambertNum.arctan (h / y) - x * g + y * h) /
    (g * g * g)

/-- 게임이 쌍곡선으로 갈 때 쓰는 `x`의 단위 없는 전이 시간. `x`는 1보다 크다.

이 식은 쌍곡선의 전이 시간이 아니다. 역쌍곡코탄젠트가 들어갈 두 자리에 역코탄젠트가 들어 있다. 그래서 이 식을 채우는
`x`로 구한 속도로 떠나면 `arrival`에 닿는다고 쓰면 안 된다. `angleParameter`가 양수이면 게임은 `x`를 찾는 과정에서도
구간의 아래 끝 `x = 1`에서 0/0을 계산할 수 있고, 그때 부호를 견주지 못해 근을 지나칠 수 있다. 두 가지 모두 게임을
실행해서가 아니라 게임의 식을 옮겨 계산해서 확인했다. -/
def Lambert.hyperbolaTime (p : Lambert α) (x : α) : α :=
  let y := p.partner x
  let g := Num.sqrt (x * x - Num.ofNat 1)
  let h := Num.sqrt (y * y - Num.ofNat 1)
  let arccot := fun u : α => Num.pi / Num.ofNat 2 - LambertNum.arctan u
  (arccot (y / h) - arccot (x / g) + x * g - y * h) / (g * g * g)

/-- `x`로 구한, 두 위치를 잇는 방향의 속력. -/
def Lambert.chordSpeed (p : Lambert α) (x : α) : α :=
  Num.sqrt p.mu * (p.partner x / Num.sqrt p.inner + x / Num.sqrt p.outer)

/-- `x`로 구한, 천체 중심에서 멀어지는 방향의 속력. -/
def Lambert.radialSpeed (p : Lambert α) (x : α) : α :=
  Num.sqrt p.mu * (p.partner x / Num.sqrt p.inner - x / Num.sqrt p.outer)

/-- `x`로 구한, `departure`를 떠나는 속도. 두 천체가 함께 도는 천체에서 본 값이다. -/
def Lambert.departureVelocity (p : Lambert α) (x : α) : V3 α :=
  (p.chordSpeed x / p.chord) • (p.arrival - p.departure) +
    (p.radialSpeed x / p.departure.norm) • p.departure

/-- `x`로 구한, `arrival`에 닿는 속도. 두 천체가 함께 도는 천체에서 본 값이다. -/
def Lambert.arrivalVelocity (p : Lambert α) (x : α) : V3 α :=
  (p.chordSpeed x / p.chord) • (p.arrival - p.departure) -
    (p.radialSpeed x / p.arrival.norm) • p.arrival

/-- 게임이 두 끝의 속도를 구할 때 쓰는 `x`. 전이 시간이 포물선 시간과 거의 같으면 1이고, 짧으면 쌍곡선 식을, 길면
타원 식을 채우는 값이다. 0이 타원 식을 거의 채우면 0이다. 게임은 그 밖의 `x`를 반복해 찾아 허용 오차 안에서만 채우고,
쌍곡선 식에서는 근을 지나칠 수도 있지만(`hyperbolaTime`의 설명), 여기서는 꼭 채우는 값으로 둔다.

두 위치가 천체 중심을 지나는 한 직선 위에 있으면 게임의 식은 0으로 나눌 수 있어 이 정의로 말하지 않는다. -/
def Lambert.IsSolution (p : Lambert ℝ) (x : ℝ) : Prop :=
  if |p.normalizedTime - p.parabolaTime| < 1 / 1000000 then x = 1
  else if p.normalizedTime < p.parabolaTime then 1 < x ∧ p.hyperbolaTime x = p.normalizedTime
  else if |p.normalizedTime - p.ellipseTime 0| < 1 / 1000000 then x = 0
  else -1 < x ∧ x < 1 ∧ p.ellipseTime x = p.normalizedTime

end OrbitModel
