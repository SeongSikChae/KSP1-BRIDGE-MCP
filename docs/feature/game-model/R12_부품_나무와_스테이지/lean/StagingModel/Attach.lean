module

public import StagingModel.Tree

/-! 부품을 노드로 붙일 수 있는 조건. -/

@[expose] public section

namespace StagingModel

open OrbitModel AeroModel

/-- 부품마다 노드의 이름으로 찾는, 그 노드에 붙은 부품. 노드 하나에는 부품이 하나까지다. -/
abbrev NodeHolds := Nat → String → Option Nat

/-- 부품 하나의 노드 하나. -/
structure NodeRef where
  part : Nat
  node : String
  deriving DecidableEq

/-- 두 노드에 서로의 부품을 적는다. -/
def NodeHolds.join (holds : NodeHolds) (one other : NodeRef) : NodeHolds := fun part node =>
  if part = one.part ∧ node = one.node then some other.part
  else if part = other.part ∧ node = other.node then some one.part
  else holds part node

/-- 부품의 붙임 규칙(게임 `attachRules`) 가운데 노드로 붙이는 데 쓰는 것. -/
structure AttachRules where
  /-- 자기 노드로 다른 부품에 붙을 수 있다(게임 `stack`). -/
  joinsByNode : Bool
  /-- 다른 부품이 자기 노드에 붙는 것을 허용한다(게임 `allowStack`). -/
  allowsNode : Bool
  /-- 다른 부품이 도킹하듯 붙는 것을 허용한다(게임 `allowDock`). -/
  allowsDock : Bool

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 붙이려는 노드의 종류와 방향. -/
structure NodeShape (α : Type) where
  /-- 게임 `nodeType`. -/
  kind : String
  /-- 노드가 바라보는 쪽의 단위 벡터. 붙이려는 자세에서 잰다. -/
  facing : V3 α

/-- 게임이 치트 없이 붙이는, 두 노드가 마주 보는 정도의 한계. 정확히 이 값이면 붙지 않는다. -/
def facingLimit : α := -0.7

/-- 떼어 든 가지 `held`의 뿌리를 그 노드 `own`으로 기체 `c`의 노드 `target`에 붙일 수 있다. 화면에서 두 노드가 겹쳤는지는
보지 않는다. -/
def canJoinNodes (c held : Craft) (holds : NodeHolds) (rules : Nat → AttachRules)
    (own target : NodeRef) (ownShape targetShape : NodeShape α) : Bool :=
  own.part == held.root && c.parts.contains target.part && !held.parts.contains target.part &&
    (rules own.part).joinsByNode &&
    ((rules target.part).allowsNode || (rules target.part).allowsDock) &&
    (holds own.part own.node).isNone && (holds target.part target.node).isNone &&
    ownShape.kind == targetShape.kind &&
    OrderedNum.lt (ownShape.facing.dot targetShape.facing) facingLimit

end StagingModel
