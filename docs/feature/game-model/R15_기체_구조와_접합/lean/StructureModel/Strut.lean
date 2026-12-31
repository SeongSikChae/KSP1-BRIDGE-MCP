module

public import StructureModel.Joint

/-! 스트럿과 자동 스트럿이 더하는 접합과, 자동 스트럿이 잇는 부품. 부품은 `StagingModel.Craft`의 번호로 부른다. -/

@[expose] public section

namespace StructureModel

open OrbitModel AeroModel StagingModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 스트럿이나 자동 스트럿이 만드는 접합. 게임은 이 접합에 한계를 걸지 않는다. -/
def strutJoint : Joint := ⟨.surface, 1, 1, true, false⟩

/-- 스트럿이 잇는 두 부품. `body`는 부품이 움직임을 함께하는 부품으로, 물리가 있으면 자신이고 없으면 부모다. 두 끝이 한 부품과
함께 움직이면 접합이 생기지 않는다. -/
def strutEnds (body : Nat → Nat) (start target : Nat) : Option (Nat × Nat) :=
  if body start = body target then none else some (body start, body target)

/-! ## 자동 스트럿 -/

/-- 자동 스트럿이 이을 부품을 고르는 방식. -/
inductive AutoStrut
  | root
  | grandparent
  | heaviest
  deriving DecidableEq

/-- 뿌리에 잇는 방식이 고르는 부품. 자신이 뿌리이거나 부모가 뿌리이면 없다. -/
def rootAnchor (c : Craft) (part : Nat) : Option Nat :=
  if part = c.root ∨ c.parent part = some c.root then none else some c.root

/-- 조부모에 잇는 방식이 고르는 부품. 조부모가 없으면 부모다. -/
def grandparentAnchor (c : Craft) (part : Nat) : Option Nat :=
  (c.parent part).map fun above => (c.parent above).getD above

/-- 가장 무거운 부품에 잇는 방식이 `anchor`를 고를 수 있다: 자신과 부모를 뺀 부품 가운데 더 무거운 것이 없고, 질량이 같은 것
가운데 0.05 m 이상 더 가까운 것이 없다. `mass`는 부품의 질량과 자원에, 그 부품에 붙은 물리가 없는 부품들의 것을 더한 질량이고,
`distance`는 `part`까지의 거리다. -/
def canAnchorHeaviest (c : Craft) (mass distance : Nat → α) (part anchor : Nat) : Bool :=
  let others := c.parts.filter fun q => q != part && c.parent part != some q
  others.contains anchor && others.all fun q =>
    !OrderedNum.lt (mass anchor) (mass q) &&
      (OrderedNum.lt (mass q) (mass anchor) || OrderedNum.lt (distance anchor - distance q) 0.05)

/-- `part`의 자동 스트럿이 `anchor`를 고를 수 있다. -/
def AutoStrut.canPick (mode : AutoStrut) (c : Craft) (mass distance : Nat → α)
    (part anchor : Nat) : Bool :=
  match mode with
  | .root => rootAnchor c part == some anchor
  | .grandparent => grandparentAnchor c part == some anchor
  | .heaviest => canAnchorHeaviest c mass distance part anchor

/-- 고른 부품이 `anchor`일 때 자동 스트럿이 접합을 하나씩 만드는 부품. `partners`는 부품마다 자신을 뺀 대칭 짝이다. `part`가 고른
부품의 짝이면 고른 부품에만 잇는다. -/
def autoStrutTargets (partners : Nat → List Nat) (part anchor : Nat) : List Nat :=
  if part ∈ partners anchor then [anchor] else anchor :: partners anchor

end StructureModel
