module

/-! 모델의 식이 쓰는 수 연산. `Float` 인스턴스는 여기, `ℝ` 인스턴스는 `OrbitModel.Real`에 있다. -/

@[expose] public section

namespace OrbitModel

class Num (α : Type) extends Add α, Sub α, Mul α, Div α, Neg α where
  ofNat : Nat → α
  pi : α
  abs : α → α
  sqrt : α → α
  sin : α → α
  cos : α → α
  sinh : α → α
  cosh : α → α
  pow : α → α → α

instance : Num Float where
  ofNat := Float.ofNat
  pi := 3.141592653589793
  abs := Float.abs
  sqrt := Float.sqrt
  sin := Float.sin
  cos := Float.cos
  sinh := Float.sinh
  cosh := Float.cosh
  pow := Float.pow

/-- 십진수 `digits / 10 ^ places`. -/
def decimal {α : Type} [Num α] (digits places : Nat) : α :=
  Num.ofNat digits / Num.ofNat (10 ^ places)

end OrbitModel
