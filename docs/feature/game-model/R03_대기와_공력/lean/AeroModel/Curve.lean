module

public import OrbitModel

/-! 게임의 식이 쓰는 크기 비교와 곡선. -/

@[expose] public section

namespace AeroModel

open OrbitModel

class OrderedNum (α : Type) extends Num α where
  lt : α → α → Bool

instance : OrderedNum Float where
  lt := fun a b => a < b

variable {α : Type} [OrderedNum α]

/-- 정수 표기를 모델의 수로 읽는다. -/
@[reducible] def wholeLiteral (n : Nat) : OfNat α n := ⟨Num.ofNat n⟩

/-- 십진 표기를 모델의 수로 읽는다. -/
@[reducible] def decimalLiteral : OfScientific α :=
  ⟨fun digits negativeExponent exponent =>
    if negativeExponent then decimal digits exponent else Num.ofNat (digits * 10 ^ exponent)⟩

attribute [local instance] wholeLiteral

def least (a b : α) : α := if OrderedNum.lt b a then b else a

def greatest (a b : α) : α := if OrderedNum.lt a b then b else a

/-- `x`를 0과 1 사이로 자른 값. -/
def clampUnit (x : α) : α := greatest 0 (least 1 x)

def isSame (a b : α) : Bool := !OrderedNum.lt a b && !OrderedNum.lt b a

/-- 곡선이 지나는 점과 그 점의 양쪽 기울기. -/
structure Key (α : Type) where
  position : α
  value : α
  inSlope : α
  outSlope : α

/-- 두 점과 그 사이의 두 기울기로 정한 3차 에르미트 곡선. -/
def hermite (a b : Key α) (x : α) : α :=
  let width := b.position - a.position
  let s := (x - a.position) / width
  let s2 := s * s
  let s3 := s2 * s
  (2 * s3 - 3 * s2 + 1) * a.value + (s3 - 2 * s2 + s) * (width * a.outSlope) +
    (3 * s2 - 2 * s3) * b.value + (s3 - s2) * (width * b.inSlope)

def evaluateAfter (a : Key α) : List (Key α) → α → α
  | [], _ => a.value
  | b :: rest, x => if OrderedNum.lt x b.position then hermite a b x else evaluateAfter b rest x

/-- `position`이 커지는 차례로 적은 점들의 곡선. 양 끝 밖에서는 끝 점의 값이다. -/
def evaluate : List (Key α) → α → α
  | [], _ => 0
  | a :: rest, x => if OrderedNum.lt x a.position then a.value else evaluateAfter a rest x

def zeroVector : V3 α := ⟨0, 0, 0⟩

/-- 길이가 1인 같은 방향의 벡터. 영 벡터는 그대로다. -/
def unit (v : V3 α) : V3 α := if OrderedNum.lt 0 v.norm then (1 / v.norm) • v else zeroVector

/-- `force`에서 방향 `flow`에 나란한 성분을 뺀 것. -/
def perpendicular (force flow : V3 α) : V3 α := force - (force.dot flow) • flow

end AeroModel
