module

public import StagingModel.Activation

/-! 발사한 기체의 스테이지 번호와, 분리와 도킹이 부품과 스테이지 번호를 나누고 합치는 규칙. -/

@[expose] public section

namespace StagingModel

open OrbitModel AeroModel

/-- 떼는 부품이 끊는 자리를 고르는 방식. -/
inductive SeparatorKind where
  /-- 모든 방향 분리기(게임 `isOmniDecoupler`): 자식 모두와 자신. -/
  | everySide
  /-- 정한 노드나 옆면에 붙은 부품을 떼는 분리기. 붙은 것이 없으면 떼지 않는다. -/
  | oneSide (neighbor : Option Nat)
  /-- 스테이지로 켜는 도킹 포트: 맞은편에 붙은 부품과의 사이. 붙은 것이 없으면 떼지 않는다. 비행 중에 도킹한 상대는 붙은
  부품이 아니어서 `none`이다. -/
  | dockingPort (neighbor : Option Nat)
  /-- 발사 고정대: 자신과 부모 사이. -/
  | launchClamp
  /-- 서비스 모듈: 껍데기 바깥에 붙어 껍데기와 함께 떨어지는 자식 `outer`. -/
  | serviceModule (outer : List Nat)

/-- 붙어 있는 두 부품 `part`와 `neighbor`의 사이를 끊을 때 부모에서 끊기는 부품. -/
def Craft.cutBetween (c : Craft) (part : Nat) : Option Nat → List Nat
  | none => []
  | some neighbor =>
    if c.parent part = some neighbor then [part]
    else if c.parent neighbor = some part then [neighbor] else []

/-- 부품 `part`가 뗄 때 부모에서 끊기는 부품. -/
def SeparatorKind.cutParts (kind : SeparatorKind) (c : Craft) (part : Nat) : List Nat :=
  match kind with
  | .everySide => c.children part ++ if (c.parent part).isSome then [part] else []
  | .oneSide neighbor => c.cutBetween part neighbor
  | .dockingPort neighbor => c.cutBetween part neighbor
  | .launchClamp => if (c.parent part).isSome then [part] else []
  | .serviceModule outer => (c.children part).filter outer.contains

/-- 동작하고 나면 스테이지가 꺼진다. 뗀 부품이 없어도 같다. 발사 고정대와 도킹 포트는 꺼지지 않는다. -/
def SeparatorKind.turnsOff : SeparatorKind → Bool
  | .launchClamp | .dockingPort _ => false
  | _ => true

/-- 떼는 부품. -/
structure Separator where
  part : Nat
  kind : SeparatorKind
  /-- 떼는 모듈의 스테이지 동작이 켜져 있다(게임 `stagingEnabled`). -/
  isStagingEnabled : Bool

/-- 다음 스테이지를 켤 때 부모에서 끊기는 부품. -/
def StagedCraft.cutsOnStage (v : StagedCraft) (separators : List Separator) (isBlocked : Bool) :
    List Nat :=
  (separators.filter fun s => v.runsModule isBlocked s.part s.isStagingEnabled).flatMap
    fun s => s.kind.cutParts v.craft s.part

/-- 다음 스테이지를 켤 때 동작해 스테이지가 꺼지는 분리 부품. 뗀 부품이 없는 것도 든다. -/
def StagedCraft.spentOnStage (v : StagedCraft) (separators : List Separator) (isBlocked : Bool) :
    List Nat :=
  (separators.filter fun s =>
    v.runsModule isBlocked s.part s.isStagingEnabled && s.kind.turnsOff).map (·.part)

/-- 부품의 번호 가운데 가장 큰 것. 0보다 작아지지 않는다. -/
def Craft.lastStage (c : Craft) (number : Nat → Int) : Int := (c.parts.map number).foldr max 0

/-- 새로 발사한 직후의 기체. 정해진 번호 `placed`로 번호를 매겨 빈 번호를 당기며, 지금 스테이지는 서로 다른 번호의 개수가 된다. -/
def Craft.launched (c : Craft) (settings : Nat → StageSettings) (placed : Nat → Option Int) :
    StagedCraft :=
  let number := c.stageOf settings placed
  StagedCraft.closeUp { craft := c, settings, number, current := c.lastStage number + 1 }

/-- `part`가 부모에서 끊겨 떨어진 새 기체. 지금 스테이지는 물려받기 전의 번호로 세고, 빈 번호를 당기지 않는다. -/
def StagedCraft.pieceAt (v : StagedCraft) (part : Nat) : StagedCraft where
  craft := v.craft.branch part
  settings := v.settings
  number := (v.craft.branch part).inherit v.settings v.number
  current := (v.craft.branch part).lastStage v.number

/-- 분리 부품이 `part`를 부모에서 끊은 뒤 옛 뿌리가 있는 쪽에 남은 기체. 활성 기체만 번호를 당긴다. 도킹을 푼 뒤에 남은 기체도
같다. -/
def StagedCraft.remaining (v : StagedCraft) (part : Nat) (isActive : Bool) : StagedCraft :=
  let rest := { v with craft := v.craft.without part }
  if isActive then rest.closeUp else rest

/-- 동작한 분리 부품 `spent`의 스테이지가 꺼진 뒤의 기체. 스테이지로 켜지 않고 동작했어도 같다. 활성 기체만 번호를 다시 당기고 물려받는다. -/
def StagedCraft.afterSpending (v : StagedCraft) (spent : List Nat) (isActive : Bool) :
    StagedCraft :=
  let turnedOff := { v with settings := fun part =>
    { v.settings part with isOn := (v.settings part).isOn && !spent.contains part } }
  if isActive then turnedOff.closeUp else turnedOff

/-- 기체의 종류. 뒤의 것이 크다(게임 `VesselType`의 차례). -/
inductive VesselKind where
  | debris | spaceObject | unknown | probe | relay | rover | lander | ship | plane | station | base
  | eva | flag | deployedScienceController | deployedSciencePart | droppedPart | deployedGroundPart
  deriving DecidableEq, Repr

/-- 도킹할 때 남는 기체를 고르는 데 쓰는 것. -/
structure DockingSide (α : Type) where
  kind : VesselKind
  /-- 질량(t). -/
  mass : α

section Survivor

variable {α : Type} [OrderedNum α]

attribute [local instance] wholeLiteral decimalLiteral

/-- 도킹한 두 기체 가운데 앞의 것이 남는다. `hasLargerId`는 앞의 것의 식별자(게임 `id`)가 더 큰지다.
한쪽만 승무원(`eva`)의 기체이면, 종류의 차례와 상관없이 그 기체는 남지 않는다. -/
def firstStays (one other : DockingSide α) (hasLargerId : Bool) : Bool :=
  if other.kind = .eva then true
  else if one.kind = .eva then false
  else if one.kind ≠ other.kind then other.kind.ctorIdx < one.kind.ctorIdx
  else if OrderedNum.lt (Num.abs (one.mass - other.mass)) 0.01 then hasLargerId
  else OrderedNum.lt other.mass one.mass

end Survivor

/-- 도킹한 기체. 남는 기체가 `stays`다. 빈 번호는 아직 당기지 않았다. 합쳐진 기체가 활성이면 `closeUp`까지 한 것이 도킹한 뒤의
기체다. -/
def StagedCraft.couple (stays goes : StagedCraft) (stayingPart goingPart : Nat) : StagedCraft :=
  if goingPart ∈ stays.craft.parts then stays else
    let craft := stays.craft.couple goes.craft stayingPart goingPart
    let settings := fun part =>
      if part ∈ goes.craft.parts then goes.settings part else stays.settings part
    let number := fun part =>
      if part ∈ goes.craft.parts then goes.number part else stays.number part
    { craft, settings, number := craft.inherit settings number
      current := craft.lastStage number + 1 }

/-- 결합한 두 부품을 떼어 떨어진 새 기체. 빈 번호를 당기지 않는다. -/
def StagedCraft.uncoupledPiece (v : StagedCraft) (one other formerRoot : Nat) : StagedCraft :=
  let craft := (v.craft.uncouple one other formerRoot).2
  { craft, settings := v.settings, number := craft.inherit v.settings v.number
    current := craft.lastStage v.number + 1 }

/-- 부모에서 끊기는 부품과, 그것을 끊는 스테이지의 번호. -/
structure CutPoint where
  part : Nat
  stage : Int

/-- 부품이 옛 뿌리에서 떨어지는 번호. 뿌리까지의 길에서 끊기는 번호 가운데 가장 크고, 없으면 -1이다. -/
def Craft.dropStage (c : Craft) (cuts : List CutPoint) (part : Nat) : Int :=
  ((cuts.filter fun k => c.isBelow k.part part).map (·.stage)).foldr max (-1)

/-- `cuts` 가운데 번호가 `stage` 이상인 것. 스테이지는 큰 번호부터 켜지므로 `stage`까지 켰을 때 끊긴 자리다. -/
def cutsThrough (cuts : List CutPoint) (stage : Int) : List Nat :=
  (cuts.filter fun k => decide (stage ≤ k.stage)).map (·.part)

end StagingModel
