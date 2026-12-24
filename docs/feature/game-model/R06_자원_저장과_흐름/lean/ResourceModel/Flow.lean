module

public import PropulsionModel.Propellant

/-! 한 번의 요구를 탱크에 나누는 규칙. -/

@[expose] public section

namespace ResourceModel

open OrbitModel AeroModel PropulsionModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral

/-- 부품 하나에 든 자원 하나. -/
structure Tank (α : Type) where
  /-- 든 부품의 번호. -/
  part : Nat
  /-- 자원의 이름(게임 `RESOURCE_DEFINITION`의 `name`). -/
  resource : String
  /-- 우선순위. 큰 것부터 쓴다. -/
  priority : Int
  /-- 1단위의 질량(t). -/
  density : α
  amount : α
  capacity : α
  /-- 플레이어가 잠갔다(게임 `flowState`가 거짓). -/
  isLocked : Bool

/-- 부품의 우선순위. `followedStage`는 부모의 스테이지 번호를 따르는 부품(게임
`resourcePriorityUseParentInverseStage`)이 부모에 붙어 있을 때의 그 번호다. -/
def partPriority (stage offset : Int) (followedStage : Option Int) : Int :=
  followedStage.getD stage * 10 + offset

/-- 요구 하나가 쓸 수 있는 탱크와 쓰는 차례. -/
structure Supply where
  resource : String
  /-- 뽑을 수 있는 부품. -/
  reaches : Nat → Bool
  /-- 거짓이면 우선순위를 보지 않고 쓸 수 있는 탱크를 모두 한 묶음으로 쓴다. -/
  isByPriority : Bool

def Supply.uses (s : Supply) (t : Tank α) : Bool :=
  t.resource == s.resource && s.reaches t.part && !t.isLocked

/-- 탱크가 드는 묶음. 큰 묶음부터 쓴다. -/
def Supply.rank (s : Supply) (t : Tank α) : Int := if s.isByPriority then t.priority else 0

/-- 쓸 수 있는 탱크에 든 양. -/
def Supply.stored (s : Supply) (tanks : List (Tank α)) : α :=
  total ((tanks.filter s.uses).map (·.amount))

/-- 묶음 `rank`에 든 양. -/
def Supply.heldAt (s : Supply) (tanks : List (Tank α)) (rank : Int) : α :=
  total ((tanks.filter fun t => s.uses t && s.rank t == rank).map (·.amount))

/-- `least` 이상인 묶음에 든 양. -/
def Supply.heldFrom (s : Supply) (tanks : List (Tank α)) (least : Int) : α :=
  total ((tanks.filter fun t => s.uses t && decide (least ≤ s.rank t)).map (·.amount))

/-- 큰 것부터 늘어놓은 `ranks`에 `rank`를 겹치지 않게 넣는다. -/
def insertRank (rank : Int) : List Int → List Int
  | [] => [rank]
  | first :: rest =>
    if first < rank then rank :: first :: rest
    else if first = rank then first :: rest
    else first :: insertRank rank rest

/-- 쓸 수 있는 탱크의 묶음. 큰 것부터다. -/
def Supply.ranks (s : Supply) (tanks : List (Tank α)) : List Int :=
  (tanks.filter s.uses).foldr (fun t ranks => insertRank (s.rank t) ranks) []

/-- `request`를 요구한 뒤 묶음 `rank`의 탱크마다 남는 비율. 앞 묶음부터, 묶음에 든 양이 남은 요구보다 많으면 든 양에
비례해 주고 끝나고, 아니면 묶음을 비우고 나머지를 다음 묶음에 요구한다. -/
def keptShare (held : Int → α) (rank : Int) : List Int → α → α
  | [], _ => 1
  | first :: rest, request =>
    if OrderedNum.lt request (held first) then
      if first = rank then 1 - request / held first else 1
    else if first = rank then 0
    else keptShare held rank rest (request - held first)

/-- `request`를 요구한 뒤의 탱크 `t`. -/
def Supply.drawTank (s : Supply) (request : α) (tanks : List (Tank α)) (t : Tank α) : Tank α :=
  if s.uses t then
    { t with amount := t.amount * keptShare (s.heldAt tanks) (s.rank t) (s.ranks tanks) request }
  else t

/-- `request`를 요구한 뒤의 탱크. -/
def Supply.draw (s : Supply) (request : α) (tanks : List (Tank α)) : List (Tank α) :=
  tanks.map (s.drawTank request tanks)

/-- `request`를 요구해 받은 양: 탱크에서 줄어든 양의 합. -/
def Supply.received (s : Supply) (request : α) (tanks : List (Tank α)) : α :=
  total ((tanks.filter s.uses).map fun t => t.amount - (s.drawTank request tanks t).amount)

/-- 요구를 차례로 한 뒤의 탱크. -/
def Supply.drawEach (s : Supply) (requests : List α) (tanks : List (Tank α)) : List (Tank α) :=
  requests.foldl (fun left request => s.draw request left) tanks

/-- 요구를 차례로 한 뒤의 탱크. 요구마다 쓸 수 있는 탱크가 다를 수 있다. -/
def drawInTurn (requests : List (Supply × α)) (tanks : List (Tank α)) : List (Tank α) :=
  requests.foldl (fun left e => e.1.draw e.2 left) tanks

end ResourceModel
