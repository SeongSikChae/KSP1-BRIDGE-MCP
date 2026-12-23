module

public import AeroModel

/-! 추진의 식이 함께 쓰는 상수, 지수·로그, 곡선의 기울기. -/

@[expose] public section

namespace PropulsionModel

open OrbitModel AeroModel

class ExpNum (α : Type) extends OrderedNum α where
  exp : α → α
  log : α → α

instance : ExpNum Float where
  toOrderedNum := inferInstance
  exp := Float.exp
  log := Float.log

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 비추력 곡선의 가로축에 쓰는 기압(atm). -/
def inAtmospheres (kilopascals : α) : α := kilopascals * 0.009869232667160128

/-- `a`에서 `b`로 `share`만큼 옮겨 간 값. `share`는 0과 1 사이로 자른다. -/
def blend (a b share : α) : α := a + (b - a) * clampUnit share

def total (values : List α) : α := values.foldr (· + ·) 0

def chord (a b : α × α) : α := (b.2 - a.2) / (b.1 - a.1)

def averagedKeysFrom (incoming : α) : α × α → List (α × α) → List (Key α)
  | p, [] => [⟨p.1, p.2, incoming, incoming⟩]
  | p, q :: rest =>
    let slope := (incoming + chord p q) / 2
    ⟨p.1, p.2, slope, slope⟩ :: averagedKeysFrom (chord p q) q rest

/-- 설정 파일이 기울기를 적지 않은 곡선 `(가로, 값)`. 점의 기울기는 양옆 두 직선의 기울기의 평균이고, 양 끝 점은
하나뿐인 옆 직선의 기울기다. -/
def averagedKeys : List (α × α) → List (Key α)
  | [] => []
  | [p] => [⟨p.1, p.2, 0, 0⟩]
  | p :: q :: rest => ⟨p.1, p.2, chord p q, chord p q⟩ :: averagedKeysFrom (chord p q) q rest

end PropulsionModel
