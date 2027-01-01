module

public import AeroModel

/-! 공사에서 들 수 있는 무게, 보관함에 넣는 조건, 기체 밖으로 나가고 부품 사이를 옮기는 조건. -/

@[expose] public section

namespace KerbalModel

open OrbitModel AeroModel

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-! ## 공사 -/

/-- 공사하는 우주인 곁의 다른 우주인. -/
structure Helper (α : Type) where
  /-- 공사하는 우주인까지의 거리(m). -/
  distance : α
  isSeated : Bool

def Helper.assists (h : Helper α) : Bool := !OrderedNum.lt 7 h.distance && !h.isSeated

/-- 공사에서 들 수 있는 가장 큰 무게(N). -/
def constructionWeightLimit (others : List (Helper α)) : α :=
  588.399 + 588.399 * Num.ofNat (others.countP Helper.assists)

/-- 공사 무게를 재는 중력가속도(m/s²). 기체는 부품이 든 기체이고, 기체가 없는 부품이면 공사하는 우주인이다.
`localGravity`는 기체 자리의 중력가속도, `geeForce`는 기체의 가속도계 값(G)이다. -/
def constructionGravity (isLandedOrSplashed : Bool) (localGravity geeForce : α) : α :=
  if isLandedOrSplashed then localGravity else geeForce * 9.80665

/-- `mass`는 자원까지 더한 부품의 질량(t)이다. -/
def canLift (others : List (Helper α)) (mass gravity : α) : Bool :=
  !OrderedNum.lt (constructionWeightLimit others) (mass * 1000 * gravity)

/-! ## 보관함 -/

/-- 보관함의 한도(L, t)와 지금 든 것의 합. 한도가 0 이하이면 한도가 없다. -/
structure Storage (α : Type) where
  volumeLimit : α
  massLimit : α
  storedVolume : α
  storedMass : α

/-- 한 칸에 쌓인 물건. -/
structure Stack where
  /-- 넣으려는 물건과 부품이 같고 변형도 같다. -/
  isSameItem : Bool
  count : Nat
  /-- 한 칸에 쌓을 수 있는 수. -/
  capacity : Nat

/-- 한도 `limit` 안이다. -/
def isWithinLimit (limit amount : α) : Bool :=
  !OrderedNum.lt 0 limit || !OrderedNum.lt limit amount

/-- 물건 하나를 `slot`에 넣을 수 있다. 빈 칸은 `none`이다. 부피가 0보다 작은 물건은 넣지 못한다. -/
def Storage.accepts (s : Storage α) (slot : Option Stack) (volume mass : α) : Bool :=
  !OrderedNum.lt volume 0 &&
    isWithinLimit s.volumeLimit (s.storedVolume + volume) &&
    isWithinLimit s.massLimit (s.storedMass + mass) &&
    slot.all fun stack => stack.isSameItem && stack.count < stack.capacity

/-! ## 나가기와 옮기기 -/

/-- 기체 밖으로 나가려는 승무원과 그 기체의 지금. -/
structure ExitRequest (α : Type) where
  /-- 우주 비행사 단지의 수준(0과 1 사이). -/
  complexLevel : α
  isAtHomeBody : Bool
  isLandedOrSplashed : Bool
  warpRate : α
  isOnRails : Bool
  isTourist : Bool
  isUnconscious : Bool
  /-- 난이도 설정이 나가는 것을 허용한다. -/
  isExitEnabled : Bool
  /-- 탄 부품이 화면 단추로 나가는 것을 막는다(게임 `NoAutoEVA`). -/
  isExitBlockedByPart : Bool
  /-- 탄 부품의 해치마다, 막혔거나 페어링 안에 있는지. -/
  hatchesBlocked : List Bool

def ExitRequest.isAllowed (r : ExitRequest α) : Bool :=
  (OrderedNum.lt 0.2 r.complexLevel || (r.isAtHomeBody && r.isLandedOrSplashed)) &&
    !OrderedNum.lt 1 r.warpRate && !r.isOnRails && !r.isTourist && !r.isUnconscious &&
    r.isExitEnabled && !r.isExitBlockedByPart && r.hatchesBlocked.any (!·)

/-- 승무원이 타는 부품. -/
structure Cabin where
  seatCount : Nat
  crewCount : Nat
  /-- 승무원을 옮길 수 있는 부품이다(게임 `crewTransferAvailable`). -/
  isTransferAvailable : Bool

/-- 승무원을 `cabin`으로 옮길 수 있다. `isSameVessel`과 `isSamePart`는 `cabin`이 지금 탄 기체의 것인지, 지금 탄 부품
그대로인지다. -/
def Cabin.accepts (cabin : Cabin) (isUnconscious isSameVessel isSamePart : Bool) : Bool :=
  !isUnconscious && isSameVessel && !isSamePart && cabin.crewCount < cabin.seatCount &&
    cabin.isTransferAvailable

end KerbalModel
