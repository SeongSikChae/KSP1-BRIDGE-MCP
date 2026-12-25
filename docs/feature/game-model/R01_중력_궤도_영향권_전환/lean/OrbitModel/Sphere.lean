module

public import OrbitModel.Real

@[expose] public section

namespace OrbitModel

section
variable {α : Type} [Num α]

/-- 모천체(중력 상수 `parentMu`)를 긴반지름 `a`로 도는 천체(중력 상수 `mu`)의 영향권 반지름. 게임은 질량의 비를
쓰지만 질량은 중력 상수에 비례하므로 비가 같다. -/
def soiRadius (a mu parentMu : α) : α := a * Num.pow (mu / parentMu) (Num.ofNat 2 / Num.ofNat 5)

/-- 모천체 기준 위치·속도 `s`를, 모천체 기준 위치·속도가 `child`인 자식 천체 기준으로 바꾼 것. -/
def State.toChild (s child : State α) : State α := ⟨s.r - child.r, s.v - child.v⟩

/-- 자식 천체 기준 위치·속도 `s`를, 그 자식의 모천체 기준으로 바꾼 것. -/
def State.toParent (s child : State α) : State α := ⟨s.r + child.r, s.v + child.v⟩

end

/-! ## 속한 천체 -/

/-- 한 시각의 천체 계층. 맨 위 천체의 `soi`는 쓰이지 않는다. -/
inductive BodyTree where
  | node (id : Nat) (position : V3 ℝ) (soi : ℝ) (children : List BodyTree)

def BodyTree.position : BodyTree → V3 ℝ
  | .node _ p _ _ => p

def BodyTree.soi : BodyTree → ℝ
  | .node _ _ s _ => s

def BodyTree.children : BodyTree → List BodyTree
  | .node _ _ _ c => c

/-- 위치 `p`가 천체의 영향권 안이다. -/
def BodyTree.Contains (b : BodyTree) (p : V3 ℝ) : Prop :=
  (p - b.position).dot (p - b.position) < b.soi * b.soi

open Classical in
mutual
/-- 위치 `p`에 있는 기체가 속한 천체. 자식 가운데 `p`를 담는 첫 천체로 내려간다. -/
noncomputable def BodyTree.dominant : BodyTree → V3 ℝ → BodyTree
  | .node id q s children, p => (BodyTree.dominantAmong children p).getD (.node id q s children)

/-- 천체 목록에서 `p`를 담는 첫 천체로 내려가 찾은, 속한 천체. 담는 것이 없으면 `none`. -/
noncomputable def BodyTree.dominantAmong : List BodyTree → V3 ℝ → Option BodyTree
  | [], _ => none
  | b :: rest, p => if b.Contains p then some (b.dominant p) else BodyTree.dominantAmong rest p
end

/-- `p`를 담는 자식만 따라 `top`에서 `b`로 내려갈 수 있다. -/
inductive BodyTree.Reaches (p : V3 ℝ) : BodyTree → BodyTree → Prop
  | here (b : BodyTree) : BodyTree.Reaches p b b
  | down {top child b : BodyTree} : child ∈ top.children → child.Contains p →
      BodyTree.Reaches p child b → BodyTree.Reaches p top b

/-! ## 만남과 탈출 -/

/-- 근점까지의 거리. -/
def Elements.periapsisRadius (el : Elements ℝ) : ℝ := (1 - el.eccentricity) * el.semiMajorAxis

/-- 원지점까지의 거리. 이심률이 1 이상이면 게임 식 그대로의 값이고 거리의 뜻은 없다. -/
def Elements.apoapsisRadius (el : Elements ℝ) : ℝ := (1 + el.eccentricity) * el.semiMajorAxis

/-- 두 궤도가 차지하는 거리 범위가 `margin` 안으로 가깝다. -/
def RadiiOverlap (vessel body : Elements ℝ) (margin : ℝ) : Prop :=
  (1 ≤ vessel.eccentricity ∧ vessel.periapsisRadius < body.apoapsisRadius + margin) ∨
  (vessel.eccentricity < 1 ∧ 1 ≤ body.eccentricity ∧
    body.periapsisRadius < vessel.apoapsisRadius + margin) ∨
  (vessel.eccentricity < 1 ∧ body.eccentricity < 1 ∧
    max vessel.periapsisRadius body.periapsisRadius -
      min vessel.apoapsisRadius body.apoapsisRadius ≤ margin)

/-- 두 궤도 곡선이 서로 가장 가까워지는 곳. -/
structure NearPoint where
  /-- 기체가 그곳을 지나는 시각. -/
  time : ℝ
  /-- 그곳에서 두 곡선의 간격. 같은 시각의 두 물체 사이 거리가 아니다. -/
  gap : ℝ

/-- 기체 궤도 구간 하나와 천체 하나의 만남 판정에 쓰는 값. -/
structure Approach where
  vessel : Elements ℝ
  body : Elements ℝ
  /-- 기체와 천체가 같은 천체를 돈다. -/
  sameParent : Prop
  /-- 천체의 영향권 반지름. -/
  soi : ℝ
  /-- 구간이 시작하는 시각. -/
  windowStart : ℝ
  /-- 구간이 끝나는 시각. 끝이 없으면 `none`. -/
  windowEnd : Option ℝ
  /-- 게임이 찾은 곡선끼리 가까운 곳. 많아야 둘이다. -/
  nearPoints : List NearPoint
  /-- 게임이 천체와의 최근접 시각을 찾는 탐색에서 낸, 같은 시각의 두 물체 사이 거리. 탐색을 시작하지 못했으면
  `none`. -/
  closest : Option ℝ
  /-- 영향권 경계로 잡은 시각의 상대 위치와 상대 속도의 내적. 음수면 다가가는 중이다. -/
  approachRate : ℝ

/-- 시각 `t`가 구간 안이다. -/
def Approach.InWindow (a : Approach) (t : ℝ) : Prop :=
  a.windowStart ≤ t ∧ ∀ stop ∈ a.windowEnd, t ≤ stop

/-- 게임이 이 천체와의 만남으로 판정한다. -/
def Approach.IsEncounter (a : Approach) : Prop :=
  a.sameParent ∧ RadiiOverlap a.vessel a.body (a.soi * (11 / 10)) ∧
    (∃ q ∈ a.nearPoints, a.InWindow q.time) ∧ (∃ q ∈ a.nearPoints, q.gap ≤ a.soi) ∧
    (∃ d ∈ a.closest, d < a.soi) ∧ a.approachRate < 0

/-- 게임이 궤도 구간의 끝을 정한 까닭. -/
inductive PatchEnd where
  | encounter
  | escape
  | final

open Classical in
/-- 궤도 구간의 끝. `hit`은 만남으로 판정한 천체가 있는지, `soi`는 기준 천체의 영향권 반지름(끝이 없으면
`none`)이다. -/
noncomputable def patchEnd (hit : Prop) (soi : Option ℝ) (el : Elements ℝ) : PatchEnd :=
  if hit then .encounter
  else
    match soi with
    | none => .final
    | some s => if s < el.apoapsisRadius ∨ 1 ≤ el.eccentricity then .escape else .final

end OrbitModel
