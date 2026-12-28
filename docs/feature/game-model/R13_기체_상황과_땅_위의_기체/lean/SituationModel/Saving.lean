import SituationModel.Terrain
import WarpModel.Range

/-! 저장할 수 있는 조건, 기체 전환, 되돌리기, 저장에서 빠지는 잔해. -/

namespace SituationModel

open OrbitModel WarpModel

/-! ## 저장 -/

/-- 저장할 수 없는 까닭. -/
inductive SaveBlock where
  | onLadder
  | aboutToCrash
  | inAtmosphere
  | accelerating
  | movingOnSurface
  deriving DecidableEq, Repr

/-- 저장할 수 있는지 정하는 데 보는 활성 기체의 값. -/
structure SaveReading (α : Type) where
  isDestroyed : Bool
  /-- 활성 기체가 사다리에 매달린 승무원이다. -/
  isOnLadder : Bool
  /-- 장면에 사다리에 매달린 승무원이 있다. -/
  hasAnyOnLadder : Bool
  situation : Situation
  /-- `Heights.distance`. -/
  distance : α
  /-- 중력을 뺀 가속도를 9.80665 m/s²로 나눈 값(게임 `geeForce`). -/
  geeForce : α
  isLandedOrSplashed : Bool
  /-- 표면 속력의 제곱(m²/s²). -/
  surfaceSpeedSquared : α

variable {α : Type} [Num α] [LT α] [DecidableLT α]

/-- 저장할 수 없는 까닭 가운데 게임이 먼저 찾는 것. 저장할 수 있으면 `none`이다. -/
def SaveReading.block (x : SaveReading α) : Option SaveBlock :=
  if x.isDestroyed then none
  else if x.isOnLadder then some .onLadder
  else if (x.situation = .subOrbital ∨ x.situation = .flying) ∧ x.distance < Num.ofNat 500 ∧
      ¬IsMissing x.distance then some .aboutToCrash
  else if x.situation = .flying then some .inAtmosphere
  else if x.isLandedOrSplashed = false ∧ decimal 1 1 < x.geeForce then some .accelerating
  else if x.isLandedOrSplashed ∧ decimal 9 2 < x.surfaceSpeedSquared then some .movingOnSurface
  else if x.hasAnyOnLadder then some .onLadder
  else none

/-- 빠른 저장이 이 까닭에도 된다. -/
def SaveBlock.allowsQuickSave : SaveBlock → Bool
  | .inAtmosphere | .accelerating => true
  | .onLadder | .aboutToCrash | .movingOnSurface => false

/-- 빠른 저장을 할 수 있다. `isPermitted`는 난이도 설정이 빠른 저장을 허용하는 것이고, `isAlwaysAllowed`는 게임 설정
`CAN_ALWAYS_QUICKSAVE`다. -/
def SaveReading.canQuickSave (isPermitted isAlwaysAllowed : Bool) (x : SaveReading α) : Bool :=
  isPermitted && !x.isDestroyed && (isAlwaysAllowed || x.block.all SaveBlock.allowsQuickSave)

/-! ## 기체 전환 -/

/-- 활성으로 바꾸려는 기체. -/
structure SwitchTarget where
  isActive : Bool
  /-- 플레이어의 기체다. 추적만 하는 소행성 등은 아니다. -/
  isOwned : Bool
  isLoaded : Bool
  isPacked : Bool

/-- 활성 기체를 바꾸려 할 때 일어나는 일. -/
inductive SwitchOutcome where
  | refused
  /-- 비행 장면을 다시 열어 그 기체를 활성으로 한다. -/
  | reopened
  /-- 장면을 두고 바꾼다. `putsAllOnRails`면 먼저 모든 기체를 레일로 바꾼다. -/
  | inScene (putsAllOnRails : Bool)
  deriving DecidableEq, Repr

/-- 활성 기체 전환. `block`은 지금 활성 기체를 저장할 수 없는 까닭이다. -/
def switchVessel (isForced : Bool) (block : Option SaveBlock) (target : SwitchTarget) :
    SwitchOutcome :=
  if target.isActive then .refused
  else if !isForced && (block.isSome || !target.isOwned) then .refused
  else if !target.isLoaded then .reopened
  else .inScene target.isPacked

/-! ## 되돌리기 -/

/-- 게임 전체를 저장한 것. `World`는 시각, 기체, 진행 등 되돌리면 함께 돌아가는 것이다. -/
structure Snapshot (World Settings : Type) where
  world : World
  /-- 활성 기체. -/
  active : Nat
  /-- 난이도 설정(게임 `GameParameters`). -/
  settings : Settings

/-- 되돌리려고 게임이 들고 있는 저장. -/
structure RevertStore (World Settings : Type) where
  /-- 발사로 되돌릴 때 쓴다(게임 `PostInitState`). -/
  atStart : Option (Snapshot World Settings)
  /-- 조립 화면으로 되돌릴 때 쓴다(게임 `PreLaunchState`). -/
  beforeLaunch : Option (Snapshot World Settings)

/-- 비행 장면이 시작하고 15렌더 프레임이 지난 뒤의 저장. `loaded`는 장면을 열며 읽은 것이고, `now`는 그때의 게임이다. -/
def RevertStore.afterStart {World Settings : Type} (isNewVessel : Bool)
    (loaded now : Snapshot World Settings) (s : RevertStore World Settings) :
    RevertStore World Settings :=
  ⟨some now, if isNewVessel then some loaded else s.beforeLaunch⟩

/-- 발사로 되돌린 뒤 비행 장면이 여는 게임. 난이도 설정만 되돌리기 직전 비행의 것이다. -/
def RevertStore.toLaunch {World Settings : Type} (current : Settings)
    (s : RevertStore World Settings) : Option (Snapshot World Settings) :=
  s.atStart.map fun saved => { saved with settings := current }

/-- 조립 화면으로 되돌린 뒤의 게임. -/
def RevertStore.toEditor {World Settings : Type} (s : RevertStore World Settings) :
    Option (Snapshot World Settings) := s.beforeLaunch

/-- 비행 장면을 열 때 되돌릴 수 있는지 정하는 데 보는 것. -/
structure RevertCheck where
  /-- 새로 조립한 기체를 발사하며 열었다. -/
  isNewVessel : Bool
  /-- 활성으로 할 기체의 상황. -/
  situation : Situation
  /-- 앞서 연 비행 장면에서 만든 `RevertStore.atStart`가 있고, 그 활성 기체가 이번에 활성으로 할 기체다. -/
  isSameVessel : Bool
  /-- 조립한 기체의 설계가 남아 있다(게임 `ShipConfig`). -/
  hasDesign : Bool
  hasBeforeLaunch : Bool

/-- 발사로 되돌릴 수 있다. -/
def RevertCheck.allowsLaunch (x : RevertCheck) : Bool :=
  x.isNewVessel || decide (x.situation = .prelaunch)

/-- 조립 화면으로 되돌릴 수 있다. -/
def RevertCheck.allowsEditor (x : RevertCheck) : Bool :=
  x.isNewVessel || (decide (x.situation = .prelaunch) && x.isSameVessel && x.hasDesign &&
    x.hasBeforeLaunch)

/-! ## 저장에서 빠지는 잔해 -/

/-- 저장할 기체 하나. -/
structure StoredVessel where
  id : Nat
  /-- 잔해가 아니다. -/
  isCommandable : Bool
  /-- 지우지 말라고 적힌 부품이 있다(게임 `isPersistent`). -/
  isPersistent : Bool
  deriving DecidableEq, Repr

/-- 기체 수가 넘치면 저장에서 빠질 수 있다. -/
def StoredVessel.isExpendable (v : StoredVessel) : Bool := !v.isCommandable && !v.isPersistent

/-- 앞에서부터, 빠질 수 있는 기체를 많아야 `excess`개 뺀 목록. -/
def dropExpendable : Nat → List StoredVessel → List StoredVessel
  | 0, vessels => vessels
  | _ + 1, [] => []
  | excess + 1, v :: rest =>
    if v.isExpendable then dropExpendable excess rest else v :: dropExpendable (excess + 1) rest

/-- 저장에 남는 기체. `vessels`는 부서지지 않은 기체를 게임에 먼저 더해진 것부터 적은 것이고, `limit`은 기체 수
상한(게임 `MAX_VESSELS_BUDGET`)이며 상한이 없으면 `none`이다. -/
def savedVessels (limit : Option Nat) (vessels : List StoredVessel) : List StoredVessel :=
  match limit with
  | some limit => dropExpendable (vessels.length - limit) vessels
  | none => vessels

end SituationModel
