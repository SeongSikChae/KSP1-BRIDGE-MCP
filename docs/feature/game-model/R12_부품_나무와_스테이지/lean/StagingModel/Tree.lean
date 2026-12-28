module

public import ResourceModel

/-! 부품 나무와, 나무를 가르고 잇고 뒤집는 것. -/

@[expose] public section

namespace StagingModel

/-- 기체 하나의 부품 나무. 부품은 번호로 부른다. -/
structure Craft where
  root : Nat
  parts : List Nat
  /-- 붙어 있는 부모. 뿌리와 이 기체에 없는 부품에는 없다. -/
  parent : Nat → Option Nat

/-- `part`에서 부모를 따라 올라가며 만나는 부품. `limit`개에서 멈춘다. -/
def climb (parent : Nat → Option Nat) : Nat → Nat → List Nat
  | 0, _ => []
  | limit + 1, part => part :: match parent part with
    | none => []
    | some above => climb parent limit above

/-- `part`에서 뿌리까지의 부품. 앞이 `part`이고 끝이 뿌리다. -/
def Craft.path (c : Craft) (part : Nat) : List Nat := climb c.parent c.parts.length part

/-- 목록의 부품마다 바로 다음 부품이 부모이고, 마지막 부품에는 부모가 없다. -/
def IsPathUp (parent : Nat → Option Nat) : List Nat → Prop
  | [] => True
  | part :: above => parent part = above.head? ∧ IsPathUp parent above

/-- 기체의 부품이 뿌리 하나에서 갈라진 나무를 이룬다. -/
structure Craft.IsTree (c : Craft) : Prop where
  nodup : c.parts.Nodup
  root_mem : c.root ∈ c.parts
  outside : ∀ part, part ∉ c.parts → c.parent part = none
  /-- 어느 부품에서나 부모를 따라 올라가면 뿌리에 닿는다. -/
  reaches : ∀ part ∈ c.parts, ∃ up : List Nat, IsPathUp c.parent up ∧ up.head? = some part ∧
    up.getLast? = some c.root ∧ ∀ q ∈ up, q ∈ c.parts

def Craft.children (c : Craft) (part : Nat) : List Nat :=
  c.parts.filter fun q => c.parent q == some part

/-- 부품이 `branch`이거나 그 아래에 있다. -/
def Craft.isBelow (c : Craft) (branch part : Nat) : Bool := (c.path part).contains branch

/-- `keeps`가 고른 부품만 남긴, `root`가 뿌리인 기체. -/
def Craft.sub (c : Craft) (root : Nat) (keeps : Nat → Bool) : Craft where
  root := root
  parts := c.parts.filter keeps
  parent := fun part =>
    if part ∈ c.parts ∧ keeps part = true ∧ part ≠ root then c.parent part else none

/-- `part`와 그 아래 가지. -/
def Craft.branch (c : Craft) (part : Nat) : Craft := c.sub part (c.isBelow part)

/-- `part`와 그 아래 가지를 뺀 나머지. -/
def Craft.without (c : Craft) (part : Nat) : Craft := c.sub c.root fun q => !c.isBelow part q

/-- `part`를 부모에서 끊어 갈라진 기체들. 앞이 옛 뿌리가 있는 쪽이다. 부모가 없으면 갈라지지 않는다. -/
def Craft.cut (c : Craft) (part : Nat) : List Craft :=
  if (c.parent part).isSome then [c.without part, c.branch part] else [c]

/-- `cuts`의 부품을 차례로 부모에서 끊은 뒤의 기체들. -/
def cutEach (crafts : List Craft) (cuts : List Nat) : List Craft :=
  cuts.foldl (fun crafts part => crafts.flatMap (·.cut part)) crafts

/-- `cuts`의 부품을 차례로 부모에서 끊은 뒤 옛 뿌리가 있는 쪽에 남은 기체. -/
def Craft.trimEach (c : Craft) (cuts : List Nat) : Craft :=
  cuts.foldl (fun c part => if (c.parent part).isSome then c.without part else c) c

/-- 목록의 첫 부품의 부모를 `first`로, 그 뒤 부품의 부모를 저마다 바로 앞 부품으로 바꾼다. -/
def reverseLinks (first : Option Nat) : List Nat → (Nat → Option Nat) → Nat → Option Nat
  | [], parent => parent
  | part :: rest, parent => fun q =>
    if q = part then first else reverseLinks (some part) rest parent q

/-- `part`가 뿌리가 되게 뒤집은 기체. `part`에서 옛 뿌리까지의 부모와 자식만 뒤바뀐다. -/
def Craft.reroot (c : Craft) (part : Nat) : Craft :=
  { c with root := part, parent := reverseLinks none (c.path part) c.parent }

/-- 기체 `added`의 뿌리를 부품 `target`의 자식으로 붙인 기체. 옆면으로 붙이면 `target`의 노드는 그대로다. 노드로 붙이면 두 노드에도
서로의 부품을 적는다(`NodeHolds.join`). -/
def Craft.graft (c added : Craft) (target : Nat) : Craft where
  root := c.root
  parts := c.parts ++ added.parts
  parent := fun part =>
    if part = added.root then some target
    else if part ∈ added.parts then added.parent part else c.parent part

/-- 남는 기체 `stays`의 `stayingPart`와 사라지는 기체 `goes`의 `goingPart`가 결합한 기체. 이미 한 기체의 두 부품이면
나무가 바뀌지 않는다. -/
def Craft.couple (stays goes : Craft) (stayingPart goingPart : Nat) : Craft :=
  if goingPart ∈ stays.parts then stays else stays.graft (goes.reroot goingPart) stayingPart

/-- 결합한 두 부품 가운데 아래쪽. 떼면 이 부품이 부모에서 끊긴다. -/
def Craft.lowerOf (c : Craft) (one other : Nat) : Nat := if c.parent one = some other then one else other

/-- 결합한 두 부품을 뗀 뒤의 두 기체. 앞이 옛 뿌리가 있는 쪽이다. 떨어지는 쪽은 결합하기 전의 뿌리 `formerRoot`가 그 안에
있으면 그 부품이 다시 뿌리가 된다. -/
def Craft.uncouple (c : Craft) (one other formerRoot : Nat) : Craft × Craft :=
  let piece := c.branch (c.lowerOf one other)
  (c.without (c.lowerOf one other),
    if formerRoot ∈ piece.parts then piece.reroot formerRoot else piece)

end StagingModel
