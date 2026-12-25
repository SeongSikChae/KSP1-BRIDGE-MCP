module

public import AeroModel

/-! 빠른 부품이 물리 프레임 하나에 지면을 지나쳤을 때 게임이 하는 일. -/

@[expose] public section

namespace DescentModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 부품이 지난 프레임의 자리에서 지금 자리까지 오며 지나친 지면. -/
structure Crossing (α : Type) where
  /-- 처음 닿은 점. -/
  point : V3 α
  /-- 그 점의 지면 법선(길이 1). -/
  normal : V3 α
  /-- 그 점에서 위로 가는 방향(길이 1). -/
  up : V3 α
  /-- 지면에 강체가 있으면 그 속도와 질량(t). 지형은 `none`이다. -/
  body : Option (V3 α × α)

/-- 한 프레임 동안 움직인, 물리 비중이 온전하고 레일이 아니며 부서지지 않은 부품. -/
structure MovedPart (α : Type) where
  previous : V3 α
  position : V3 α
  /-- 지나친 것을 찾은 프레임의 강체 속도. -/
  velocity : V3 α
  /-- 게임이 강체의 속도에서 빼 둔 속도. 둘을 더하면 표면 속도다. -/
  frameVelocity : V3 α
  /-- 견디는 충돌 속력(m/s). -/
  tolerance : α

inductive CrossingResult (α : Type)
  /-- 게임이 아무것도 하지 않는다. -/
  | ignored
  | exploded
  /-- 지면 위로 되돌린 자리와 강체의 속도. -/
  | returned (position velocity : V3 α)

def MovedPart.surfaceVelocity (p : MovedPart α) : V3 α := p.velocity + p.frameVelocity

/-- 법선이 `normal`인 면에 튕긴 벡터. -/
def reflect (v normal : V3 α) : V3 α := v - (2 * v.dot normal) • normal

/-- 지면을 지나친 부품이 폭발한다. -/
def MovedPart.explodes (p : MovedPart α) (c : Crossing α) : Bool :=
  match c.body with
  | some (velocity, mass) => OrderedNum.lt p.tolerance ((p.velocity - velocity).norm * mass)
  | none => OrderedNum.lt (p.tolerance * p.tolerance) (p.velocity.dot p.velocity)

/-- 지면을 지나쳤는지를 본 결과. `crossing`은 지난 자리와 지금 자리 사이에 지면이 없으면 `none`이다. -/
def MovedPart.cross (p : MovedPart α) (crossing : Option (Crossing α)) : CrossingResult α :=
  let moved := p.previous - p.position
  match crossing with
  | none => .ignored
  | some c =>
    if !OrderedNum.lt 0.010000001 (moved.dot moved) then .ignored
    else if p.explodes c then .exploded
    else .returned (c.point + (0.25 : α) • c.up)
      ((p.surfaceVelocity.norm * 0.2) • reflect (unit p.surfaceVelocity) c.normal -
        p.frameVelocity)

end DescentModel
