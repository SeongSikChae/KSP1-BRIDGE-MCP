module

public import ResourceModel.Flow

/-! 부품이 뽑을 수 있는 부품과 자원마다의 흐름 방식. -/

@[expose] public section

namespace ResourceModel

open OrbitModel AeroModel PropulsionModel

/-- 부품을 붙이는 노드의 통과 설정. -/
structure NodeSetting where
  /-- 게임 `ResourceXFeed`. -/
  isOpen : Bool
  /-- 맞은편에서 이쪽을 뽑는 것은 허용한다(게임 `AllowOneWayXFeed`). -/
  allowsOneWay : Bool

/-- 부품 `part`가 자기 노드 `node`로 `other`와 붙은 것. 노드로 붙은 두 부품은 저마다 하나씩 적는다. -/
structure NodeLink where
  part : Nat
  other : Nat
  node : NodeSetting
  /-- `other`의 맞은편 노드. -/
  facing : Option NodeSetting

def NodeLink.isOpen (l : NodeLink) : Bool :=
  l.node.isOpen && match l.facing with
    | none => true
    | some facing => facing.isOpen || facing.allowsOneWay

structure FuelLine where
  start : Nat
  finish : Nat

/-- 기체의 부품을 잇는 것과 통과 설정. -/
structure Plumbing where
  /-- 부품이 자원을 통과시킨다(게임 `fuelCrossFeed`). -/
  crossfeeds : Nat → Bool
  nodes : List NodeLink
  /-- 표면으로 붙은 부품과 붙은 상대. -/
  surfaces : List (Nat × Nat)
  lines : List FuelLine
  /-- 비행 중에 서로 다른 기체 둘을 하나로 이은 두 포트. 이미 한 기체인 포트끼리의 도킹은 넣지 않는다. -/
  docks : List (Nat × Nat)

def bothWays (pair : Nat × Nat) : List (Nat × Nat) := [pair, pair.swap]

/-- 앞 부품이 뒤 부품에서 바로 뽑을 수 있는 쌍. -/
def Plumbing.edges (w : Plumbing) : List (Nat × Nat) :=
  w.lines.map (fun l => (l.finish, l.start)) ++ w.docks.flatMap bothWays ++
    (w.nodes.filter fun l => w.crossfeeds l.part && l.isOpen).map (fun l => (l.part, l.other)) ++
    (w.surfaces.filter fun s => w.crossfeeds s.1 && w.crossfeeds s.2).flatMap bothWays

/-- `reached`에서 한 번에 뽑을 수 있는 부품을 더한다. -/
def spread (edges : List (Nat × Nat)) (reached : List Nat) : List Nat :=
  reached ++ edges.filterMap fun e =>
    if reached.contains e.1 && !reached.contains e.2 then some e.2 else none

/-- `part`에서 이어 가며 뽑을 수 있는 부품. 자신도 든다. -/
def Plumbing.reachable (w : Plumbing) (part : Nat) : List Nat :=
  (spread w.edges)^[w.edges.length] [part]

/-- 자원이 흐르는 방식. 게임에서 이름에 `_BALANCE`가 붙은 방식은 붙지 않은 것과 같다. -/
inductive FlowMode where
  /-- 게임 `NO_FLOW`: 요구한 부품만. -/
  | ownPart
  /-- 게임 `ALL_VESSEL`: 기체 전체, 우선순위 없이. -/
  | wholeVessel
  /-- 게임 `STAGE_PRIORITY_FLOW`: 기체 전체, 우선순위대로. -/
  | wholeVesselByPriority
  /-- 게임 `STACK_PRIORITY_SEARCH`, `STAGE_STACK_FLOW`: 뽑을 수 있는 부품, 우선순위대로. -/
  | connectedByPriority

/-- 부품 `part`가 자원을 요구할 때 쓰는 탱크. 탱크의 목록은 기체의 모든 탱크다. -/
def FlowMode.supply (mode : FlowMode) (resource : String) (w : Plumbing) (part : Nat) : Supply :=
  match mode with
  | .ownPart => ⟨resource, fun other => other == part, false⟩
  | .wholeVessel => ⟨resource, fun _ => true, false⟩
  | .wholeVesselByPriority => ⟨resource, fun _ => true, true⟩
  | .connectedByPriority =>
    let parts := w.reachable part
    ⟨resource, fun other => parts.contains other, true⟩

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

structure ResourceKind (α : Type) where
  name : String
  /-- 1단위의 질량(t). -/
  density : α
  mode : FlowMode

def stockResources : List (ResourceKind α) :=
  [⟨"LiquidFuel", 0.005, .connectedByPriority⟩,
    ⟨"Oxidizer", 0.005, .connectedByPriority⟩,
    ⟨"SolidFuel", 0.0075, .ownPart⟩,
    ⟨"MonoPropellant", 0.004, .wholeVesselByPriority⟩,
    ⟨"XenonGas", 0.0001, .wholeVesselByPriority⟩,
    ⟨"ElectricCharge", 0, .wholeVesselByPriority⟩,
    ⟨"IntakeAir", 0.005, .wholeVessel⟩,
    ⟨"EVA Propellant", 0.005, .ownPart⟩,
    ⟨"Ore", 0.010, .wholeVessel⟩,
    ⟨"Ablator", 0.001, .ownPart⟩]

end ResourceModel
