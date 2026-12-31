module

public import HeatModel.Capacity
public import DescentModel.Breakage

/-! 과열로 터지는 조건과 확률. -/

@[expose] public section

namespace HeatModel

open OrbitModel AeroModel DescentModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 부품이 견디는 온도. -/
structure HeatLimits (α : Type) where
  inner : α
  skin : α

/-- 설정의 `maxTemp`와 `skinMaxTemp`에서 정한 한계. 표면의 한계를 적지 않은 부품은 `skinMax`가 0보다 작다. -/
def HeatLimits.ofSettings (max skinMax : α) : HeatLimits α :=
  ⟨max, if OrderedNum.lt skinMax 0 then max else skinMax⟩

/-- 한계에 가장 가까운 온도의 비율. -/
def HeatLimits.ratio (l : HeatLimits α) (t : Temperatures α) : α :=
  greatest (t.inner / l.inner) (t.skin / l.skin)

/-- 비율이 1을 넘으면 터질 수 있다. -/
def ratioLimit : LoadLimit α := ⟨true, 1⟩

/-- 길이 `dt`(s)인 물리 프레임에 과열로 터진다. `draw`는 게임이 0과 1 사이에서 뽑은 수다. -/
def HeatLimits.explodes (l : HeatLimits α) (dt : α) (t : Temperatures α) (draw : α) : Bool :=
  ratioLimit.breaks dt (l.ratio t) draw

/-- 물리 프레임 하나에 터질 확률. -/
def HeatLimits.chance (l : HeatLimits α) (dt : α) (t : Temperatures α) : α :=
  ratioLimit.chance dt (l.ratio t)

/-- 프레임마다의 길이와 온도에서, 그동안 터지지 않을 확률. -/
def HeatLimits.survival (l : HeatLimits α) (frames : List (α × Temperatures α)) : α :=
  ratioLimit.survival (frames.map fun frame => (frame.1, l.ratio frame.2))

end HeatModel
