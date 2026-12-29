import WarpModel.Range

/-! 기체를 불러오고 내리는 거리와, 레일에 있는 기체가 물리로 바뀌지 못하게 붙드는 조건. -/

namespace SituationModel

open WarpModel

/-! ## 불러오기와 내리기 -/

/-- 활성 기체에서 이보다 가까우면 기체를 불러오는 거리(m). -/
def loadDistance : Situation → Nat
  | _ => 2250

variable {α : Type} [NatCast α] [LT α] [DecidableLT α]

/-- 다음에 불러온 상태인지. `n.distance`는 활성 기체까지의 거리이고, 활성 기체면 쓰지 않는다. -/
def nextLoaded (isActive : Bool) (n : Neighbor α) (isLoaded : Bool) : Bool :=
  isActive || (isLoaded && !decide (((unloadDistance n.situation : Nat) : α) < n.distance)) ||
    decide (n.distance < ((loadDistance n.situation : Nat) : α))

/-! ## 물리 붙들기 -/

/-- 기체가 장면에 만들어진 뒤 물리로 바뀌지 못하는 렌더 프레임 수. -/
def holdFrames (isLanded : Bool) : Nat := if isLanded then 75 else 25

/-- 기체가 장면에 만들어진 뒤 `frames` 렌더 프레임이 지나 붙들기가 끝났다. -/
def isHoldOver (isLanded : Bool) (frames : Nat) : Bool := decide (holdFrames isLanded ≤ frames)

/-- 기체를 바꾼 때의 기체 전환 붙들기. `nextSwitchHold`가 이것을 받아 이어 간다. -/
def initialSwitchHold : Option Nat := some 1

/-- 물리 프레임 하나가 지난 뒤 기체 전환이 붙드는 프레임. `none`이면 붙들지 않는다.
`isCounting`은 비행 장면이 준비됐고 게임 `overrideOrbit`이 거짓인 것이다. -/
def nextSwitchHold (isCounting : Bool) (hold : Option Nat) : Option Nat :=
  if isCounting then
    match hold with
    | some (n + 1) => some n
    | _ => none
  else hold

/-- 레일에 있는 기체를 물리로 바꾸기 전에 보는 것. -/
structure ReleaseCheck where
  isLoaded : Bool
  isLanded : Bool
  isSplashed : Bool
  /-- 기체가 장면에 만들어진 뒤 지난 렌더 프레임 수. -/
  frames : Nat
  /-- 지상 실험 부품(게임 `ModuleGroundPart`)이 있다. -/
  hasGroundPart : Bool
  /-- 기체 전환이 붙들고 있다. -/
  isSwitchHeld : Bool
  /-- 자전 좌표계를 쓰고 있다. -/
  usesRotatingFrame : Bool

/-- 기체 전환의 붙들기를 `isSwitchHeld`에 넣은 것. 붙들기는 모든 기체에 하나라서 어느 기체에도 같은 것을 넣는다. -/
def ReleaseCheck.withSwitchHold (x : ReleaseCheck) (hold : Option Nat) : ReleaseCheck :=
  { x with isSwitchHeld := hold.isSome }

/-- 물리로 바뀔 수 있다. -/
def ReleaseCheck.isFree (x : ReleaseCheck) : Bool :=
  !x.isSwitchHeld && x.isLoaded && (isHoldOver x.isLanded x.frames || x.hasGroundPart) &&
    (!(x.isLanded || x.isSplashed) || x.usesRotatingFrame)

/-- 붙드는 조건까지 본 다음 상태. `next`는 붙들지 않을 때의 다음 상태(`Neighbor.nextMode`, `activeMode`)다. -/
def heldMode (x : ReleaseCheck) (mode next : Mode) : Mode :=
  if mode = .rails ∧ x.isFree = false then .rails else next

end SituationModel
