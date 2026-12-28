import WarpModel.Range
import OrbitModel.Sphere

/-! 접지와 착수, 기체의 상황, 상황 판정에 쓰는 기압. -/

namespace SituationModel

open OrbitModel WarpModel

/-! ## 접지와 착수 -/

/-- 부품 하나가 닿아 있는 것. -/
structure PartContact where
  /-- 지면에 닿아 있다(게임 `GroundContact`). -/
  ground : Bool
  /-- 지면에 고정되어 있다(게임 `PermanentGroundContact`). -/
  anchored : Bool
  /-- 물에 잠겨 있다(게임 `WaterContact`). -/
  water : Bool
  deriving DecidableEq, Repr

/-- 게임이 기체마다 적어 두는 접지와 착수. -/
structure Contact where
  landed : Bool
  splashed : Bool
  deriving DecidableEq, Repr

/-- 부품 하나가 지면에 닿는 순간. -/
def Contact.touchGround (c : Contact) : Contact := { c with landed := true }

/-- 부품 하나가 물에 잠기는 순간. -/
def Contact.touchWater (c : Contact) : Contact := { c with splashed := true }

/-- 접지만 다시 정한 것. 물리 상태가 아니거나 중력 완화 중이면 있던 값을 둔다. -/
def Contact.recheckLanded (isLoaded isPacked isEasing : Bool) (parts : List PartContact)
    (c : Contact) : Contact :=
  if isLoaded && !isPacked && !isEasing then
    { c with landed := parts.any fun p => p.ground || p.anchored }
  else c

/-- 착수만 다시 정한 것. 물에 잠긴 부품이 있으면 접지를 지운다. -/
def Contact.recheckSplashed (isLoaded : Bool) (parts : List PartContact) (c : Contact) : Contact :=
  if !isLoaded then c
  else if parts.any fun p => p.water then ⟨false, true⟩
  else { c with splashed := false }

/-- 접지에 이어 착수를 다시 정한 것. -/
def Contact.recheck (isLoaded isPacked isEasing : Bool) (parts : List PartContact) (c : Contact) :
    Contact :=
  (c.recheckLanded isLoaded isPacked isEasing parts).recheckSplashed isLoaded parts

/-! ## 상황 -/

variable {α : Type} [Num α]

/-- 상황 판정이 보는 값. -/
structure Reading (α : Type) where
  contact : Contact
  /-- 표면 속력(m/s). -/
  surfaceSpeed : α
  /-- 중력 완화 중이다. -/
  isEasing : Bool
  /-- 아직 물리로 바뀌려 한 적이 없다(게임 `vesselSpawning`). -/
  isSpawning : Bool
  /-- 기체에 적혀 있는 기압(kPa). -/
  pressure : α
  eccentricity : α
  /-- 원점 반지름(m). -/
  apoapsisRadius : α
  /-- 근점 고도(m). -/
  periapsisAltitude : α
  /-- 대기 상한의 고도(m). 대기가 없으면 `none`. -/
  airTop : Option α
  /-- 기준 천체의 영향권 반지름(m). 끝이 없으면 `none`. -/
  soi : Option α

/-- 궤도 요소에서 읽은 값으로 바꾼 것. `radius`는 기준 천체의 반지름이다. -/
def Reading.withOrbit (x : Reading α) (radius : α) (el : Elements α) : Reading α :=
  { x with
    eccentricity := el.eccentricity
    apoapsisRadius := (Num.ofNat 1 + el.eccentricity) * el.semiMajorAxis
    periapsisAltitude := (Num.ofNat 1 - el.eccentricity) * el.semiMajorAxis - radius }

variable [LT α] [DecidableLT α]

/-- 발사 전에서 벗어날 만큼 움직였다. -/
def Reading.hasMoved (x : Reading α) : Bool :=
  decide (decimal 25 1 < x.surfaceSpeed) && !x.isEasing && !x.isSpawning

/-- 닫힌 궤도이고 원점이 영향권 안이다. -/
def Reading.staysInside (x : Reading α) : Bool :=
  decide (x.eccentricity < Num.ofNat 1) &&
    match x.soi with
    | some soi => decide (x.apoapsisRadius < soi)
    | none => true

/-- 근점이 이 고도보다 낮으면 준궤도다. -/
def Reading.orbitFloor (x : Reading α) : α := x.airTop.getD (Num.ofNat 0)

/-- 사다리에 매달리지 않은 기체의 상황. `previous`는 판정하기 전의 상황이다. -/
def Reading.judge (x : Reading α) (previous : Situation) : Situation :=
  if x.contact.landed then
    if previous = .prelaunch ∧ x.hasMoved = false then .prelaunch else .landed
  else if x.contact.splashed then .splashed
  else if Num.ofNat 0 < x.pressure then .flying
  else if x.staysInside then
    if x.periapsisAltitude < x.orbitFloor then .subOrbital else .orbiting
  else .escaping

/-- 기체의 상황. `ladder`는 사다리에 매달린 승무원이면 그 사다리가 달린 다른 기체의 상황이다. -/
def judgeVessel (ladder : Option Situation) (x : Reading α) (previous : Situation) : Situation :=
  ladder.getD (x.judge previous)

/-- 기체에 적히는 기압. `isRefreshed`는 기체가 불러온 상태이거나, 장면에 막 만들어졌거나, 막 불러오는 것이고,
`pressureAt`은 고도의 기압이다. -/
def nextPressure (isRefreshed : Bool) (airTop : Option α) (pressureAt : α → α) (altitude old : α) :
    α :=
  if isRefreshed then
    match airTop with
    | some top => if altitude < top then pressureAt altitude else Num.ofNat 0
    | none => Num.ofNat 0
  else old

end SituationModel
