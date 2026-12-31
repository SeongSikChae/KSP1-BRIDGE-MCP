module

public import StagingModel

/-! 두 부품을 잇는 접합 하나: 접점의 수와 자리, 강성, 끊어지는 한계. 길이는 m, 힘은 kN, 회전력은 kN·m, 각도는 rad다. -/

@[expose] public section

namespace StructureModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 붙은 방식. -/
inductive Attach
  | node
  | surface
  deriving DecidableEq

/-! ## 접합의 크기와 접점 -/

/-- 상대 부품에 이어진 노드. 자리와 방향은 두 부품의 것 모두 자식 부품의 좌표로 적는다. -/
structure JointNode (α : Type) where
  position : V3 α
  /-- 노드가 바라보는 쪽의 단위 벡터. -/
  facing : V3 α
  /-- 노드의 둘째 축(게임 `secondaryAxis`). 게임의 값이 0이면 `facing`에 수직인 단위 벡터다. -/
  second : V3 α
  size : Nat
  isRigid : Bool

/-- 접합의 크기와 자리를 정하는 노드. `own`은 자식의, `other`는 부모의 노드 가운데 상대에 이어진 것이고, 둘 다 없으면 부모의
표면 노드 `parentSurface`를 쓴다. -/
def jointNode (own other : Option (JointNode α)) (parentSurface : JointNode α) : JointNode α :=
  match own, other with
  | some a, some b => if a.size ≤ b.size then a else b
  | some a, none => a
  | none, some b => b
  | none, none => parentSurface

/-- 접합이 단단하다. `isPartRigid`는 자식 부품의 설정(게임 `rigidAttachment`)이다. -/
def isRigidJoint (isPartRigid : Bool) (own other : Option (JointNode α))
    (parentSurface : JointNode α) : Bool :=
  isPartRigid || match own, other with
    | some a, some b => a.isRigid || b.isRigid
    | some a, none => a.isRigid
    | none, some b => b.isRigid
    | none, none => parentSurface.isRigid

/-- 접점의 수. `hasPort`는 두 부품 가운데 도킹 포트가 있는지다. -/
def contactCount (size : Nat) (hasPort : Bool) : Nat :=
  if 2 ≤ size ∧ hasPort = false then 3 else 1

/-- 접점의 자리. 셋이면 노드의 자리에서 둘째 축 × (크기 − 1)만큼 옮긴 곳과, 그 옮김을 `facing` 둘레로 120도와 240도 돌린 곳이다. -/
def JointNode.contactPoints (n : JointNode α) (hasPort : Bool) : List (V3 α) :=
  if contactCount n.size hasPort = 1 then [n.position]
  else
    let arm : V3 α := (Num.ofNat (n.size - 1) : α) • n.second
    let side : V3 α := (Num.sqrt 3 / 2 : α) • n.facing.cross arm
    let back : V3 α := (-0.5 : α) • arm + (1.5 * n.facing.dot arm : α) • n.facing
    [n.position + arm, n.position + (back + side), n.position + (back - side)]

/-- 접점이 모두 한 곳에 있다: 하나이거나, 둘째 축이 `facing`과 나란해 돌려도 같은 곳이다. -/
def JointNode.isGathered (n : JointNode α) (hasPort : Bool) : Bool :=
  let off := n.facing.cross n.second
  contactCount n.size hasPort = 1 || !OrderedNum.lt 0 (off.dot off)

/-- 접합 하나의 값. -/
structure Joint where
  attach : Attach
  size : Nat
  contacts : Nat
  /-- 접점이 모두 한 곳에 있다. -/
  isGathered : Bool
  isRigid : Bool
  deriving DecidableEq

/-- 붙은 방식과 두 노드가 만드는 접합. -/
def makeJoint (attach : Attach) (isPartRigid hasPort : Bool) (own other : Option (JointNode α))
    (parentSurface : JointNode α) : Joint :=
  let node := jointNode own other parentSurface
  ⟨attach, node.size, contactCount node.size hasPort, node.isGathered hasPort,
    isRigidJoint isPartRigid own other parentSurface⟩

/-! ## 강성 -/

/-- 크기와 방식이 강성과 한계에 함께 곱하는 수. -/
def Joint.sizeFactor (j : Joint) : α :=
  (Num.ofNat j.size + 1) * match j.attach with
    | .node => 2
    | .surface => 0.8

/-- 움직임 하나를 붙드는 방식. -/
inductive Hold (α : Type)
  /-- 조금도 움직이지 않는다. -/
  | fixed
  /-- 움직인 만큼에 비례해 버틴다. -/
  | spring (stiffness : α)

/-- `push`를 받아 움직이는 만큼. -/
def Hold.give (h : Hold α) (push : α) : α :=
  match h with
  | .fixed => 0
  | .spring stiffness => push / stiffness

/-- 단단하지 않은 접합의 접점 하나가 회전에 버티는 강성(kN·m/rad). 세 회전 축이 같고 접점의 수로 나누지 않는다. -/
def Joint.turnStiffness (j : Joint) : α := 1500 * j.sizeFactor * 10

/-- 접점 하나가 회전을 붙드는 방식. -/
def Joint.contactTurn (j : Joint) : Hold α :=
  if j.isRigid then .fixed else .spring j.turnStiffness

/-- 접점 하나가 미는 방향을 붙드는 방식. -/
def Joint.contactSlide (_ : Joint) : Hold α := .fixed

/-- 접합 전체가 굽힘을 붙드는 방식. 접점은 밀리지 않으므로 셋이 떨어져 있으면 꺾이지 않고, 한 곳에 있으면 그곳에서 접점마다의 강성을
더한 만큼 버틴다. -/
def Joint.bend (j : Joint) : Hold α :=
  if j.isRigid || !j.isGathered then .fixed else .spring (Num.ofNat j.contacts * j.turnStiffness)

/-! ## 끊어지는 한계 -/

/-- 힘의 크기와 회전력의 크기. -/
structure Strength (α : Type) where
  force : α
  torque : α

/-- 접점 하나의 한계. `one`과 `other`는 두 부품의 게임 `breakingForce`와 `breakingTorque`다. -/
def Joint.contactLimit (j : Joint) (one other : Strength α) : Strength α :=
  let share : α := j.sizeFactor / Num.ofNat j.contacts * 50
  ⟨least one.force other.force * share, least one.torque other.torque * share⟩

/-- 접점이 받는 힘이나 회전력이 한계를 넘었다. -/
def Strength.isExceededBy (limit load : Strength α) : Bool :=
  OrderedNum.lt limit.force load.force || OrderedNum.lt limit.torque load.torque

/-- 접점마다 `loads`를 받는 접합이 끊어지는지. `limit`이 없는 것은 게임이 한계를 걸지 않은 접합이다. 답이 없으면 이 모델이 말하지
않는 것이다: 한계가 걸린 보통 접합은 한계를 넘지 않아도 넘어도 답이 없다. -/
def Joint.breaks (j : Joint) (limit : Option (Strength α)) (loads : List (Strength α)) :
    Option Bool :=
  match limit with
  | none => some false
  | some limit => if j.isRigid then some (loads.any limit.isExceededBy) else none

end StructureModel
