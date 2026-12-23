module

public import AeroModel.Curve

/-! 화물칸·서비스 베이·페어링이 안의 부품을 공기 흐름에서 가리는 규칙. -/

@[expose] public section

namespace AeroModel

open OrbitModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 좌표축에 나란한 상자. -/
structure Box (α : Type) where
  low : V3 α
  high : V3 α

def Box.diagonal (b : Box α) : V3 α := b.high - b.low

def Box.contains (b : Box α) (p : V3 α) : Bool :=
  !OrderedNum.lt p.x b.low.x && !OrderedNum.lt b.high.x p.x &&
    !OrderedNum.lt p.y b.low.y && !OrderedNum.lt b.high.y p.y &&
    !OrderedNum.lt p.z b.low.z && !OrderedNum.lt b.high.z p.z

/-- 화물칸 바깥쪽 노드. 크기는 게임의 노드 크기 번호다. -/
structure EndNode where
  size : Int
  /-- 붙은 부품에서 이 노드와 마주 보는 노드의 크기. 붙은 부품이나 마주 보는 노드가 없으면 `none`. -/
  facingSize : Option Int

def EndNode.isCapped (n : EndNode) : Bool :=
  match n.facingSize with
  | none => false
  | some size => decide (n.size ≤ size)

/-- 화물칸의 덮개. -/
structure Door (α : Type) where
  position : α
  closedPosition : α
  isMoving : Bool

/-- 화물칸이 스스로 닫혔는지를 정하는 값. -/
structure Closure (α : Type) where
  door : Option (Door α)
  /-- 덮여야 하는 바깥쪽 노드. -/
  endNodes : List EndNode

def Closure.isClosed (c : Closure α) : Bool :=
  match c.door with
  | none => false
  | some door => isSame door.position door.closedPosition && !door.isMoving &&
      c.endNodes.all EndNode.isCapped

structure CargoBay (α : Type) where
  closure : Closure α
  /-- 이어져 한 칸을 이루는 다른 화물칸들. -/
  connected : List (Closure α)
  bounds : Box α
  searchCenter : V3 α
  searchRadius : α
  /-- 벽 전체를 충돌체 하나로 검사하는 칸이다. -/
  hasSingleWall : Bool

def CargoBay.isClosed (b : CargoBay α) : Bool :=
  b.closure.isClosed && b.connected.all Closure.isClosed

/-- 화물칸 하나에서 본 부품. 충돌체와 벽의 참/거짓 값은 게임의 3차원 모양에서만 나온다. -/
structure Cargo (α : Type) where
  center : V3 α
  /-- 부품 경계 상자의 세 변 길이. -/
  extent : V3 α
  isSameVessel : Bool
  /-- 그 화물칸 자신이다. -/
  isBay : Bool
  /-- 충돌체가 칸의 조회 구에 닿는다. -/
  touchesSearchSphere : Bool
  /-- 칸 벽의 충돌체를 가진 부품이다. -/
  ownsWall : Bool
  /-- 부품 중심에서 조회 중심까지의 선이 칸 벽에 막힌다. -/
  isSightBlocked : Bool

def CargoBay.encloses (b : CargoBay α) (c : Cargo α) : Bool :=
  let distance := (b.searchCenter - c.center).norm
  !c.isBay && !isSame b.searchRadius 0 && c.touchesSearchSphere &&
    !OrderedNum.lt (b.bounds.diagonal.dot b.bounds.diagonal) (c.extent.dot c.extent) &&
    b.bounds.contains c.center && !OrderedNum.lt b.searchRadius distance &&
    (!OrderedNum.lt 0 distance ||
      (!c.isSightBlocked && (b.hasSingleWall || !c.ownsWall)))

/-- 부품이 가려졌다. 화물칸마다 그 칸에서 본 부품을 함께 준다. -/
def isShielded (bays : List (CargoBay α × Cargo α)) : Bool :=
  bays.any fun (bay, cargo) => cargo.isSameVessel && bay.isClosed && bay.encloses cargo

end AeroModel
