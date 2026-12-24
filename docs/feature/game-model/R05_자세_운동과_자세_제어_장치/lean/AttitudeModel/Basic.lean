module

public import PropulsionModel

/-! 자세의 식이 함께 쓰는 각도, 행렬, 축마다의 계산. -/

@[expose] public section

namespace AttitudeModel

open OrbitModel AeroModel PropulsionModel

class AngleNum (α : Type) extends OrderedNum α where
  /-- `atan2 y x`는 점 `(x, y)`의 방향각(rad, −π~π). -/
  atan2 : α → α → α

instance : AngleNum Float where
  toOrderedNum := inferInstance
  atan2 := Float.atan2

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- `x`를 −`bound`와 `bound` 사이로 자른 값. -/
def clampTo (bound x : α) : α := greatest (-bound) (least bound x)

/-- 축마다 `f`를 계산한 벡터. -/
def onAxes (f : α → α) (v : V3 α) : V3 α := ⟨f v.x, f v.y, f v.z⟩

def onAxes₂ (f : α → α → α) (a b : V3 α) : V3 α := ⟨f a.x b.x, f a.y b.y, f a.z b.z⟩

/-- 줄마다 벡터 하나인 3×3 행렬. -/
structure Matrix3 (α : Type) where
  x : V3 α
  y : V3 α
  z : V3 α

instance : Add (Matrix3 α) := ⟨fun a b => ⟨a.x + b.x, a.y + b.y, a.z + b.z⟩⟩

def Matrix3.apply (m : Matrix3 α) (v : V3 α) : V3 α := ⟨m.x.dot v, m.y.dot v, m.z.dot v⟩

def Matrix3.diagonal (m : Matrix3 α) : V3 α := ⟨m.x.x, m.y.y, m.z.z⟩

/-- `m.apply w = v`인 `w`. -/
def Matrix3.solve (m : Matrix3 α) (v : V3 α) : V3 α :=
  let yz := m.y.cross m.z
  (1 / m.x.dot yz) • (v.x • yz + v.y • m.z.cross m.x + v.z • m.x.cross m.y)

/-- 성분이 `a`와 `b`의 성분의 곱인 행렬. -/
def outer (a b : V3 α) : Matrix3 α := ⟨a.x • b, a.y • b, a.z • b⟩

def zeroMatrix : Matrix3 α := ⟨zeroVector, zeroVector, zeroVector⟩

def sumMatrices (matrices : List (Matrix3 α)) : Matrix3 α := matrices.foldr (· + ·) zeroMatrix

def baseAxes : Axes α := ⟨⟨1, 0, 0⟩, ⟨0, 1, 0⟩, ⟨0, 0, 1⟩⟩

end AttitudeModel
