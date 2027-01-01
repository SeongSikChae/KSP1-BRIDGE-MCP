module

public import ControlModel
public import CommModel.Range
public import CommModel.Antenna
public import CommModel.Obstruction

/-! 링크와 경로의 세기, 기체가 조종 신호에 이어져 있는지. -/

@[expose] public section

namespace CommModel

open OrbitModel AeroModel

/-! ## 통신할 수 있는 기체 -/

section

open ControlModel

variable {α : Type} [Mul α] [LT α] [DecidableLT α] [OfScientific α]

/-- 조종원이 기체를 통신하게 한다. 조종 장치는 자원과 인원이 모자라지 않으면 된다. 그 둘은 신호보다 먼저 보므로 `report`에
넣는 신호는 결과를 바꾸지 않는다. -/
def allowsLinks : ControlSource α → Bool
  | .command part use =>
    match (part.report use ⟨false, false, false, false⟩).status with
    | .notEnoughResources | .notEnoughCrew | .touristCrew => false
    | _ => true
  | .seat occupant => occupant.any (!·.isInactive)
  | .ground device => device.isInCluster && device.isPowered && device.isEnabled && device.isDeployed

/-- 기체가 링크를 가질 수 있다. 아니면 중계도 하지 못한다. -/
def canLink (sources : List (ControlSource α)) : Bool := sources.any allowsLinks

end

/-! ## 통신망 -/

/-- 이어지면 조종 신호를 주는 곳인지. -/
inductive Authority where
  /-- 조종 신호를 주지 않는다. -/
  | none
  /-- 바로 이어진 기체에만 주는 조종 기지(게임 `multiHop`이 거짓). -/
  | adjacent
  /-- 중계를 거친 기체에도 주는 조종 기지와 지상국. -/
  | relayed
  deriving DecidableEq, Repr

/-- 통신망에 든 기체나 지상국. -/
structure Node (α : Type) where
  position : V3 α
  powers : Powers α
  /-- 기체이면 `canLink`, 지상국이면 참. -/
  canLink : Bool
  /-- 기체이면 `plasmaLevel`, 지상국이면 0. -/
  plasma : α
  /-- 지면에 대한 속도. 플라스마가 없으면 쓰이지 않는다. -/
  velocity : V3 α
  authority : Authority

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

def station (position : V3 α) (power : α) : Node α :=
  ⟨position, ⟨0, power⟩, true, 0, zeroVector, .relayed⟩

/-- `a`가 `b`와의 링크에 곱하는 배수. -/
def Node.share (a b : Node α) : α :=
  if a.canLink then plasmaShare a.plasma (b.position - a.position) a.velocity else 0

/-- `a`는 출력 `powerA`를, `b`는 출력 `powerB`를 쓸 때 두 곳 사이의 세기. -/
def strengthBetween (bodies : List (Blocker α)) (a b : Node α) (powerA powerB : α) : α :=
  if bodies.any (·.blocks a.position b.position) then 0
  else strength powerA powerB (b.position - a.position).norm * (a.share b * b.share a)

/-- 신호를 찾는 기체가 끝이 아닌 링크의 세기. 양쪽 다 중계 출력을 쓴다. -/
def relayLink (bodies : List (Blocker α)) (a b : Node α) : α :=
  strengthBetween bodies a b a.powers.relay b.powers.relay

/-- 신호를 찾는 기체 `seeker`와 `next` 사이의 세기. -/
def seekerLink (bodies : List (Blocker α)) (seeker next : Node α) : α :=
  let relays := relayLink bodies seeker next
  let direct := strengthBetween bodies seeker next seeker.powers.direct next.powers.relay
  if OrderedNum.lt direct relays then relays
  else if OrderedNum.lt 0 direct then direct
  else strengthBetween bodies seeker next seeker.powers.relay next.powers.direct

def relayLinks (bodies : List (Blocker α)) : Node α → List (Node α) → List α
  | _, [] => []
  | a, b :: rest => relayLink bodies a b :: relayLinks bodies b rest

/-- 신호를 찾는 기체 `seeker`에서 `route`를 차례로 거치는 경로의 링크마다의 세기. 경로는 같은 곳을 두 번 지나지 않는다. -/
def routeLinks (bodies : List (Blocker α)) (seeker : Node α) : List (Node α) → List α
  | [] => []
  | next :: rest => seekerLink bodies seeker next :: relayLinks bodies next rest

def routeStrength (bodies : List (Blocker α)) (seeker : Node α) (route : List (Node α)) : α :=
  (routeLinks bodies seeker route).foldr (· * ·) 1

/-! ## 연결 -/

/-- 경로의 끝이 그 경로로 이어진 기체에 조종 신호를 준다. -/
def reachesAuthority (route : List (Node α)) : Bool :=
  match route.getLast? with
  | none => false
  | some last =>
    match last.authority with
    | .none => false
    | .adjacent => route.length == 1
    | .relayed => true

/-- `routes` 가운데 쓸 수 있는 경로가 있다. 이어지지 않았다고 하려면 `routes`에 조종 신호를 주는 곳까지의 경로가 모두 들어 있어야
한다. -/
def isConnected (bodies : List (Blocker α)) (seeker : Node α) (routes : List (List (Node α))) :
    Bool :=
  routes.any fun route =>
    reachesAuthority route && OrderedNum.lt 0 (routeStrength bodies seeker route)

/-- 조종 상태를 정하는 데 넣는 기체의 통신. 앞의 세 값은 `ControlModel.Signal`의 것과 같다. -/
def craftSignal (usesNetwork isRequired hasNode : Bool) (bodies : List (Blocker α))
    (seeker : Node α) (routes : List (List (Node α))) : ControlModel.Signal :=
  ⟨usesNetwork, isRequired, hasNode, isConnected bodies seeker routes⟩

end CommModel
